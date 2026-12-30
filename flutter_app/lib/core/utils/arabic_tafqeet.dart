/// تفقيط الأوزان والأرقام إلى كلمات عربية سليمة (مطابق لنموذج فاتورة مسطو ستيل).
class ArabicTafqeet {
  ArabicTafqeet._();

  static const _ones = [
    '',
    'واحد',
    'اثنان',
    'ثلاثة',
    'أربعة',
    'خمسة',
    'ستة',
    'سبعة',
    'ثمانية',
    'تسعة',
  ];

  static const _teens = [
    'عشرة',
    'أحد عشر',
    'اثنا عشر',
    'ثلاثة عشر',
    'أربعة عشر',
    'خمسة عشر',
    'ستة عشر',
    'سبعة عشر',
    'ثمانية عشر',
    'تسعة عشر',
  ];

  static const _tens = [
    '',
    'عشرة',
    'عشرون',
    'ثلاثون',
    'أربعون',
    'خمسون',
    'ستون',
    'سبعون',
    'ثمانون',
    'تسعون',
  ];

  static const _hundreds = [
    '',
    'مائة',
    'مائتان',
    'ثلاثمائة',
    'أربعمائة',
    'خمسمائة',
    'ستمائة',
    'سبعمائة',
    'ثمانمائة',
    'تسعمائة',
  ];

  static String _under1000(int n) {
    final parts = <String>[];
    final h = n ~/ 100;
    final rem = n % 100;
    if (h > 0) parts.add(_hundreds[h]);
    if (rem >= 10 && rem < 20) {
      parts.add(_teens[rem - 10]);
    } else {
      final o = rem % 10;
      final t = rem ~/ 10;
      if (o > 0) parts.add(_ones[o]);
      if (t > 0) parts.add(_tens[t]);
    }
    return parts.join(' و');
  }

  static String integerToWords(int value) {
    if (value == 0) return 'صفر';
    if (value < 0) return 'سالب ${integerToWords(-value)}';

    final parts = <String>[];
    final millions = value ~/ 1000000;
    final thousands = (value % 1000000) ~/ 1000;
    final rest = value % 1000;

    if (millions > 0) {
      if (millions == 1) {
        parts.add('مليون');
      } else if (millions == 2) {
        parts.add('مليونان');
      } else if (millions <= 10) {
        parts.add('${_under1000(millions)} ملايين');
      } else {
        parts.add('${_under1000(millions)} مليون');
      }
    }

    if (thousands > 0) {
      if (thousands == 1) {
        parts.add('ألف');
      } else if (thousands == 2) {
        parts.add('ألفان');
      } else if (thousands <= 10) {
        parts.add('${_under1000(thousands)} آلاف');
      } else {
        parts.add('${_under1000(thousands)} ألف');
      }
    }

    if (rest > 0) {
      parts.add(_under1000(rest));
    }

    return parts.join(' و');
  }

  static String weightInArabicWords(double weightKg) {
    final whole = weightKg.truncate();
    final frac = ((weightKg - whole) * 100).round();
    final base = integerToWords(whole);
    if (frac > 0) {
      return 'فقط $base كيلوغرام و${integerToWords(frac)} بالمئة لا غير';
    }
    return 'فقط $base كيلوغرام لا غير';
  }
}
