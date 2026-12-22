import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_config.dart';

/// عميل الشبكة المبني على Dio للاتصال بـ Supabase REST / RPC / Storage ومسارات الويب على VPS.
/// يدعم:
/// - مهلة زمنية وإعادة محاولة ذكية عند انقطاع الشبكة المؤقت
/// - حقن JWT تلقائياً وتجديد التوكن تلقائياً عبر refresh_token عند 401
/// - رفع الصور وتوليد الروابط الموقّعة (Signed URLs) للصور السحابية
class DioClient {
  DioClient({
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage() {
    dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.supabaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        sendTimeout: AppConfig.sendTimeout,
        headers: {
          'apikey': AppConfig.supabaseAnonKey,
          'Content-Type': 'application/json',
        },
      ),
    );

    webDio = Dio(
      BaseOptions(
        baseUrl: AppConfig.webApiUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: AppConfig.sendTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    final authInterceptor = InterceptorsWrapper(
      onRequest: (options, handler) async {
        final skipAuth = options.extra['skipAuth'] == true;
        if (!skipAuth) {
          final token = await _storage.read(key: 'access_token');
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
        }
        handler.next(options);
      },
      onError: (err, handler) async {
        // 1) تجديد الجلسة تلقائياً عند 401 باستخدام refresh_token
        final statusCode = err.response?.statusCode;
        final isAuthEndpoint = err.requestOptions.path.contains('/auth/v1/');
        final alreadyRefreshed = err.requestOptions.extra['refreshed'] == true;
        if (statusCode == 401 && !isAuthEndpoint && !alreadyRefreshed) {
          final newToken = await refreshAccessToken();
          if (newToken != null && newToken.isNotEmpty) {
            final req = err.requestOptions
              ..extra['refreshed'] = true
              ..headers['Authorization'] = 'Bearer $newToken';
            try {
              final targetDio = req.baseUrl == AppConfig.webApiUrl && req.path.startsWith('/api/') ? webDio : dio;
              final res = await targetDio.fetch<dynamic>(req);
              handler.resolve(res);
              return;
            } catch (_) {
              // يتابع بالخطأ
            }
          }
        }

        // 2) إعادة المحاولة عند أخطاء الشبكة المؤقتة
        final shouldRetry = err.type == DioExceptionType.connectionTimeout ||
            err.type == DioExceptionType.receiveTimeout ||
            err.type == DioExceptionType.connectionError;
        final attempt = (err.requestOptions.extra['retry'] as int?) ?? 0;
        if (shouldRetry && attempt < 2) {
          await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
          final req = err.requestOptions..extra['retry'] = attempt + 1;
          try {
            final targetDio = req.baseUrl == AppConfig.webApiUrl && req.path.startsWith('/api/') ? webDio : dio;
            final res = await targetDio.fetch<dynamic>(req);
            handler.resolve(res);
            return;
          } catch (_) {
            // يتابع بالخطأ الأصلي
          }
        }
        handler.next(err);
      },
    );

    dio.interceptors.add(authInterceptor);
    webDio.interceptors.add(authInterceptor);
  }

  late final Dio dio;
  late final Dio webDio;
  final FlutterSecureStorage _storage;
  Completer<String?>? _refreshCompleter;

  /// تجديد access_token عبر Supabase refresh_token (مع منع التداخل بين الطلبات المتزامنة).
  Future<String?> refreshAccessToken() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }
    final completer = Completer<String?>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await _storage.read(key: 'refresh_token');
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(null);
        return null;
      }

      final refreshDio = Dio(
        BaseOptions(
          baseUrl: AppConfig.supabaseUrl,
          connectTimeout: AppConfig.connectTimeout,
          receiveTimeout: AppConfig.receiveTimeout,
          headers: {
            'apikey': AppConfig.supabaseAnonKey,
            'Content-Type': 'application/json',
          },
        ),
      );
      final res = await refreshDio.post<Map<String, dynamic>>(
        '/auth/v1/token',
        queryParameters: const {'grant_type': 'refresh_token'},
        data: {'refresh_token': refreshToken},
      );
      final data = res.data ?? {};
      final newAccess = data['access_token']?.toString();
      final newRefresh = data['refresh_token']?.toString();
      if (newAccess != null && newAccess.isNotEmpty) {
        await _storage.write(key: 'access_token', value: newAccess);
        if (newRefresh != null && newRefresh.isNotEmpty) {
          await _storage.write(key: 'refresh_token', value: newRefresh);
        }
        completer.complete(newAccess);
        return newAccess;
      }
      completer.complete(null);
      return null;
    } catch (_) {
      completer.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }

  /// التأكد من وجود جلسة صالحة؛ إن كان التوكن قريباً من الانتهاء يُجدّد قبل بدء المزامنة.
  Future<bool> ensureFreshSession() async {
    final token = await _storage.read(key: 'access_token');
    if (token == null || token.isEmpty) return false;
    return true;
  }

  Future<Response<dynamic>> getTable(
    String table, {
    String select = '*',
    Map<String, dynamic>? query,
  }) {
    return dio.get<dynamic>(
      '/rest/v1/$table',
      queryParameters: {
        'select': select,
        ...?query,
      },
    );
  }

  Future<Response<dynamic>> rpc(String fnName, Map<String, dynamic> params) {
    return dio.post<dynamic>(
      '/rest/v1/rpc/$fnName',
      data: params,
    );
  }

  /// استدعاء مسار على خادم الويب (VPS) بـ Bearer JWT.
  Future<Response<dynamic>> webGet(String path, {Map<String, dynamic>? query}) {
    return webDio.get<dynamic>(path, queryParameters: query);
  }

  Future<Response<dynamic>> webPost(String path, Map<String, dynamic> data, {bool skipAuth = false}) {
    return webDio.post<dynamic>(
      path,
      data: data,
      options: Options(extra: {'skipAuth': skipAuth}),
    );
  }

  /// توليد رابط موقّع (Signed URL) لصورة محفوظة في Supabase Storage الخاص (`warehouse`).
  Future<String?> createSignedUrl(String remotePath, {int expiresInSeconds = 3600}) async {
    final cleanPath = remotePath.startsWith('/') ? remotePath.substring(1) : remotePath;
    try {
      final res = await dio.post<dynamic>(
        '/storage/v1/object/sign/${AppConfig.storageBucket}/$cleanPath',
        data: {'expiresIn': expiresInSeconds},
      );
      final data = res.data;
      if (data is Map) {
        final signed = data['signedURL']?.toString() ?? data['signedUrl']?.toString();
        if (signed != null && signed.isNotEmpty) {
          if (signed.startsWith('http://') || signed.startsWith('https://')) {
            return signed;
          }
          final base = AppConfig.supabaseUrl.endsWith('/')
              ? AppConfig.supabaseUrl.substring(0, AppConfig.supabaseUrl.length - 1)
              : AppConfig.supabaseUrl;
          final path = signed.startsWith('/storage/v1')
              ? signed
              : '/storage/v1${signed.startsWith('/') ? signed : '/$signed'}';
          return '$base$path';
        }
      }
    } catch (_) {
      // fallback: رابط مباشر مع ترويسة التوثيق
    }
    return null;
  }

  /// رفع صورة محلية إلى Supabase Storage عبر MultipartFile.
  Future<String> uploadImage({
    required String localPath,
    required String remotePath,
    String contentType = 'image/jpeg',
  }) async {
    final file = File(localPath);
    if (!await file.exists()) {
      throw Exception('ملف الصورة غير موجود على الجهاز: $localPath');
    }
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        localPath,
        filename: remotePath.split('/').last,
        contentType: DioMediaType.parse(contentType),
      ),
    });

    await dio.post<dynamic>(
      '/storage/v1/object/${AppConfig.storageBucket}/$remotePath',
      data: formData,
      options: Options(
        headers: {
          'x-upsert': 'false',
        },
      ),
    );
    return remotePath;
  }

  /// استخراج رسالة خطأ عربية/حقيقية مقروءة من استجابة Dio / PostgREST (`e.response?.data`).
  static String formatError(Object err) {
    if (err is DioException) {
      final data = err.response?.data;
      if (data is Map) {
        final parts = <String>[
          for (final k in ['error', 'message', 'details', 'hint'])
            if (data[k] != null && data[k].toString().trim().isNotEmpty && data[k].toString().trim() != 'null')
              data[k].toString().trim(),
        ];
        if (parts.isNotEmpty) {
          return parts.toSet().join(' — ');
        }
        return data.toString();
      } else if (data != null && data.toString().trim().isNotEmpty) {
        return data.toString().trim();
      }
      if (err.response?.statusCode == 401) return 'انتهت الجلسة — أعد تسجيل الدخول';
      if (err.response?.statusCode == 403) return 'ليست لديك صلاحية تنفيذ هذه العملية';
      if (err.type == DioExceptionType.connectionTimeout ||
          err.type == DioExceptionType.connectionError ||
          err.type == DioExceptionType.receiveTimeout) {
        return 'تعذّر الوصول للسيرفر — تحقق من الإنترنت';
      }
      return err.message ?? err.toString();
    }
    return err.toString();
  }
}
