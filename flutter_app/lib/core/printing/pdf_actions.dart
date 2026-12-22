import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../theme/masto_theme.dart';

/// أداة موحّدة لتحميل خط عربي TrueType آمن للـ PDF وإظهار خيارات الطباعة/الحفظ/المشاركة/IP.
class MastoPdfActions {
  MastoPdfActions._();

  static pw.Font? _cachedFont;

  /// تحميل خط Cairo العربي بصيغة TTF (مدعوم بالكامل في مكتبة pdf بدون أخطاء OTF).
  static Future<pw.Font> loadArabicFont() async {
    if (_cachedFont != null) return _cachedFont!;
    final data = await rootBundle.load('assets/fonts/cairo-arabic.ttf');
    _cachedFont = pw.Font.ttf(data);
    return _cachedFont!;
  }

  /// حفظ ملف PDF فعلياً على الجهاز (مجلد Downloads على Android أو مجلد المستندات كبديل آمن).
  static Future<File> savePdfToDevice(Uint8List bytes, String fileName) async {
    final safeName = fileName.replaceAll(RegExp(r'[^\w\-\.\u0600-\u06FF]'), '_');
    final finalName = safeName.endsWith('.pdf') ? safeName : '$safeName.pdf';

    Directory? targetDir;
    if (Platform.isAndroid) {
      final downloads = Directory('/storage/emulated/0/Download');
      try {
        if (await downloads.exists()) {
          final probe = File(p.join(downloads.path, '.masto_write_test'));
          await probe.writeAsString('ok');
          await probe.delete();
          targetDir = downloads;
        }
      } catch (_) {
        targetDir = await getExternalStorageDirectory();
      }
    }
    targetDir ??= await getApplicationDocumentsDirectory();
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final file = File(p.join(targetDir.path, finalName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// مشاركة ملف PDF عبر واتساب أو تطبيقات الجهاز.
  static Future<void> sharePdf(Uint8List bytes, String fileName, {String? subject}) async {
    final tmpDir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^\w\-\.\u0600-\u06FF]'), '_');
    final finalName = safeName.endsWith('.pdf') ? safeName : '$safeName.pdf';
    final file = File(p.join(tmpDir.path, finalName));
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: subject ?? finalName,
    );
  }

  /// نافذة خيارات الطباعة الموحّدة:
  /// 1) معاينة وطباعة مباشرة
  /// 2) حفظ كملف PDF في الجهاز
  /// 3) مشاركة PDF (واتساب / تيليغرام / ملفات)
  /// 4) طباعة عبر IP الطابعة (اختياري)
  static Future<void> showOptionsSheet({
    required BuildContext context,
    required String title,
    required String fileName,
    required Future<Uint8List> Function() buildBytes,
    Future<void> Function()? onIpPrint,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.print_rounded, color: MastoColors.primary),
                title: const Text('معاينة وطباعة مباشرة', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('فتح نافذة الطباعة للنظام'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final bytes = await buildBytes();
                    await Printing.layoutPdf(name: fileName, onLayout: (_) async => bytes);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذّر تجهيز الطباعة: $e'), backgroundColor: MastoColors.danger),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.save_alt_rounded, color: MastoColors.success),
                title: const Text('حفظ كملف PDF في الجهاز', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('حفظ نسخة جاهزة في مجلد التنزيلات/المستندات'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final bytes = await buildBytes();
                    final file = await savePdfToDevice(bytes, fileName);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('تم حفظ الملف بنجاح:\n${file.path}'),
                          backgroundColor: MastoColors.success,
                          duration: const Duration(seconds: 5),
                          action: SnackBarAction(
                            label: 'مشاركة',
                            textColor: Colors.white,
                            onPressed: () => sharePdf(bytes, fileName),
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذّر حفظ ملف PDF: $e'), backgroundColor: MastoColors.danger),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_rounded, color: MastoColors.accent),
                title: const Text('مشاركة ملف PDF', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('إرسال عبر واتساب أو تيليغرام أو تطبيق الملفات'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final bytes = await buildBytes();
                    await sharePdf(bytes, fileName, subject: title);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذّرت المشاركة: $e'), backgroundColor: MastoColors.danger),
                      );
                    }
                  }
                },
              ),
              if (onIpPrint != null)
                ListTile(
                  leading: const Icon(Icons.router_outlined, color: MastoColors.primary),
                  title: const Text('طباعة عبر طابعة الشبكة (IP)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('إرسال مباشر لعنوان IP الطابعة'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await onIpPrint();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
