import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';

/// خدمة الطباعة المباشرة على الشبكة المحلية لتطبيق Flutter الأصلي:
/// 1) إذا كان العنوان يبدأ بـ http:// أو https:// ترسل الطلب عبر Dio إلى جسر الطباعة.
/// 2) إذا كان عنوان IP مباشر (مثل 192.168.1.50 أو 192.168.1.50:9100) ترسل البيانات مباشرة عبر TCP Socket.
class IpPrinterService {
  IpPrinterService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<void> printInvoicePayload({
    required String address,
    required Map<String, dynamic> invoiceJson,
  }) async {
    final clean = address.trim();
    if (clean.isEmpty) {
      throw Exception('لم يتم تحديد عنوان IP للطابعة');
    }

    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      await _dio.post<dynamic>(
        clean,
        data: invoiceJson,
        options: Options(sendTimeout: const Duration(seconds: 5), receiveTimeout: const Duration(seconds: 5)),
      );
      return;
    }

    final parts = clean.split(':');
    final host = parts.first;
    final port = parts.length > 1 ? int.tryParse(parts[1]) ?? 9100 : 9100;

    final socket = await Socket.connect(host, port, timeout: const Duration(seconds: 4));
    try {
      socket.add(utf8.encode(jsonEncode(invoiceJson)));
      await socket.flush();
    } finally {
      await socket.close();
    }
  }
}
