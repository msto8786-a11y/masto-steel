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
  static pw.Font? _cachedBoldFont;
  static pw.ThemeData? _cachedTheme;

  static const _arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  static const _persianDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

  /// تحميل خط Cairo الكامل الرسمي (Regular TTF — يشمل العربية والأرقام واللاتيني والرموز كاملة).
  static Future<pw.Font> loadArabicFont() async {
    if (_cachedFont != null) return _cachedFont!;
    try {
      final data = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
      _cachedFont = pw.Font.ttf(data);
    } catch (_) {
      final data = await rootBundle.load('assets/fonts/cairo-arabic.ttf');
      _cachedFont = pw.Font.ttf(data);
    }
    return _cachedFont!;
  }

  /// تحميل خط Cairo Bold الرسمي لعناوين الجداول والفواتير والتقارير بوزن عريض حقيقي.
  static Future<pw.Font> loadArabicBoldFont() async {
    if (_cachedBoldFont != null) return _cachedBoldFont!;
    try {
      final data = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
      _cachedBoldFont = pw.Font.ttf(data);
    } catch (_) {
      _cachedBoldFont = await loadArabicFont();
    }
    return _cachedBoldFont!;
  }

  /// بناء Theme موحّد لكل ملفات الـ PDF في التطبيق:
  /// - الخط الأساسي: Cairo-Regular.ttf الكامل + Cairo-Bold.ttf العريض الحقيقي
  ///   (يدعمان العربية والأرقام 0-9 والأحرف اللاتينية و × و — والرموز في خط واحد متناسق).
  /// - خطوط الاحتياط: Helvetica و HelveticaBold لأي رمز لاتيني نادر.
  static Future<pw.ThemeData> buildTheme() async {
    if (_cachedTheme != null) return _cachedTheme!;
    final regular = await loadArabicFont();
    final bold = await loadArabicBoldFont();
    _cachedTheme = pw.ThemeData.withFont(
      base: regular,
      bold: bold,
      fontFallback: [
        pw.Font.helvetica(),
        pw.Font.helveticaBold(),
      ],
    );
    return _cachedTheme!;
  }

  /// إنشاء مستند PDF موحّد بالخط وخطوط الاحتياط المركزية.
  static Future<pw.Document> createDocument({String? title, String author = 'Masto Steel'}) async {
    final theme = await buildTheme();
    return pw.Document(
      theme: theme,
      title: title != null ? sanitize(title) : null,
      author: author,
    );
  }

  /// دالة تنظيف مركزية للنصوص قبل إدخالها في أي PDF:
  /// - تزيل محارف التحكم المخفية ورموز BiDi و Zero-Width والإيموجي (التي تتحول لمربعات ☒/□).
  /// - تحوّل الأرقام العربية/الفارسية إلى 0-9 لثبات العرض والاصطفاف.
  /// - تُبقي على الرموز المدعومة بالكامل في خط Cairo الرسمي (مثل × و — و ، و ؟).
  static String sanitize(String? input, {String fallback = ''}) {
    if (input == null || input.isEmpty) return fallback;
    var out = input;

    out = out.replaceAll('\u00A0', ' ').replaceAll('\u202F', ' ');

    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(_arabicDigits[i], '$i').replaceAll(_persianDigits[i], '$i');
    }

    out = out
        .replaceAll('−', '-')
        .replaceAll('·', '|')
        .replaceAll('•', '-')
        .replaceAll('▪', '-')
        .replaceAll('…', '...')
        .replaceAll('✓', 'OK')
        .replaceAll('✔', 'OK')
        .replaceAll('✗', 'X')
        .replaceAll('✕', 'X')
        .replaceAll('″', '"')
        .replaceAll('′', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('←', '<-')
        .replaceAll('→', '->');

    out = out.replaceAll(
      RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFEFF\u00AD\uD800-\uDFFF]'),
      '',
    );

    out = out.replaceAll(
      RegExp(r'[^\n\r\t\u0020-\u007E\u00D7\u2013\u2014\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]'),
      '',
    );

    final trimmed = out.trim();
    return trimmed.isEmpty ? fallback : trimmed;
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
