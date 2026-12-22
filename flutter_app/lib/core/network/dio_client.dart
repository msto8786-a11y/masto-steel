import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_config.dart';

/// عميل الشبكة المبني على Dio للاتصال بـ Supabase REST / RPC / Storage.
/// يدعم: مهلة زمنية، JWT تلقائي، إعادة المحاولة، ورفع الصور عبر MultipartFile.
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

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'access_token');
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final shouldRetry = err.type == DioExceptionType.connectionTimeout ||
              err.type == DioExceptionType.receiveTimeout ||
              err.type == DioExceptionType.connectionError;
          final attempt = (err.requestOptions.extra['retry'] as int?) ?? 0;
          if (shouldRetry && attempt < 2) {
            await Future<void>.delayed(Duration(milliseconds: 600 * (attempt + 1)));
            final req = err.requestOptions..extra['retry'] = attempt + 1;
            try {
              final res = await dio.fetch<dynamic>(req);
              handler.resolve(res);
              return;
            } catch (_) {
              // يتابع بالخطأ الأصلي
            }
          }
          handler.next(err);
        },
      ),
    );
  }

  late final Dio dio;
  final FlutterSecureStorage _storage;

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
}
