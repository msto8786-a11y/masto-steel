import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// أداة تصدير Excel (.xlsx) مشتركة باتجاه RTL (مطابقة لـ `src/lib/excel.ts`).
class MastoExcelExporter {
  MastoExcelExporter._();

  static Future<File> exportAndShare({
    required String fileName,
    required String sheetName,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) async {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    final safeName = sheetName.length > 30 ? sheetName.substring(0, 30) : sheetName;
    final sheet = excel[safeName];
    if (defaultSheet != null && defaultSheet != safeName) {
      excel.delete(defaultSheet);
    }

    sheet.isRTL = true;
    sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());

    for (final row in rows) {
      sheet.appendRow(row.map(_toCell).toList());
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw Exception('تعذّر إنشاء ملف Excel');
    }

    final dir = await getTemporaryDirectory();
    final cleanFile = fileName.endsWith('.xlsx') ? fileName : '$fileName.xlsx';
    final file = File(p.join(dir.path, cleanFile));
    await file.writeAsBytes(bytes, flush: true);

    await Share.shareXFiles([XFile(file.path)], text: sheetName);
    return file;
  }

  static CellValue _toCell(dynamic v) {
    if (v == null) return TextCellValue('');
    if (v is int) return IntCellValue(v);
    if (v is double) return DoubleCellValue(v);
    if (v is bool) return BoolCellValue(v);
    return TextCellValue(v.toString());
  }
}
