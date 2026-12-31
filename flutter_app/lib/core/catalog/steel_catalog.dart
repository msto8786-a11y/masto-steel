/// كتالوج أصناف الحديد والمواصفات في تطبيق Flutter:
/// - الصنفان الأساسيان الثابتان فقط: «رول» و«لوح» (بدون سماكات أو مقاسات ثابتة مسبقاً).
/// - حقل «النوع» يبدأ بالقيم الأساسية (أسود، محجّر، زيات) مع دعم الإضافة والحفظ في `material_specs`.
/// - السماكة والعرض والطول حقول رقمية حرة.
/// - صيغة العرض المختصرة والواضحة تدمج الشكل والنوع مباشرة: «رول زيات»، «لوح محجّر»، «لوح مدرفل محجّر».
class CatalogField {
  const CatalogField({
    required this.key,
    required this.label,
    required this.options,
    this.numeric = false,
    this.allowCustomAdd = false,
  });

  final String key;
  final String label;
  final List<String> options;
  final bool numeric;
  final bool allowCustomAdd;
}

class CatalogCategory {
  const CatalogCategory({
    required this.name,
    required this.join, // dims | dot
    required this.fields,
  });

  final String name;
  final String join;
  final List<CatalogField> fields;
}

class SteelCatalog {
  SteelCatalog._();

  static const String coilCategory = 'رول';
  static const String sheetCategory = 'لوح';

  /// جميع القوائم المنسدلة فارغة افتراضياً (بدون مسميات أو مقاسات جاهزة) ليقوم المستخدم بتعبئتها وحفظها بنفسه.
  static const List<String> defaultTypes = <String>[];

  /// الصنفان الأساسيان فقط (رول) و(لوح)، وجميع حقولهما قوائم منسدلة فارغة مع زر (+) للإضافة والحفظ.
  static final List<CatalogCategory> categories = [
    const CatalogCategory(
      name: coilCategory,
      join: 'dims',
      fields: [
        CatalogField(key: 'type', label: 'النوع', options: defaultTypes, allowCustomAdd: true),
        CatalogField(key: 't', label: 'السماكة (مم)', options: [], numeric: true, allowCustomAdd: true),
        CatalogField(key: 'w', label: 'العرض (مم)', options: [], numeric: true, allowCustomAdd: true),
      ],
    ),
    const CatalogCategory(
      name: sheetCategory,
      join: 'dims',
      fields: [
        CatalogField(key: 'type', label: 'النوع', options: defaultTypes, allowCustomAdd: true),
        CatalogField(key: 't', label: 'السماكة (مم)', options: [], numeric: true, allowCustomAdd: true),
        CatalogField(key: 'w', label: 'العرض (سم)', options: [], numeric: true, allowCustomAdd: true),
        CatalogField(key: 'l', label: 'الطول (سم)', options: [], numeric: true, allowCustomAdd: true),
      ],
    ),
  ];

  /// البحث عن الصنف مع التوافق الكامل مع التسميات السابقة («رول حديد» ≡ «رول»، «لوح حديد» ≡ «لوح»).
  static CatalogCategory? findCategory(String name) {
    final clean = name.trim();
    if (clean == coilCategory || clean == 'رول حديد') return categories[0];
    if (clean == sheetCategory || clean == 'لوح حديد') return categories[1];
    for (final c in categories) {
      if (c.name == clean) return c;
    }
    return null;
  }

  /// توحيد اسم المادة في مفتاح التجميع لضمان عدم انكسار الأرصدة القديمة (رول حديد ≡ رول، لوح حديد ≡ لوح).
  static String canonicalLedgerMaterial(String material, String stockClass) {
    final clean = material.trim();
    if (stockClass == 'sheets' || stockClass == 'sheet') {
      if (clean == 'لوح حديد' || clean == 'لوح' || clean == 'رول حديد' || clean == 'رول') {
        return clean == 'رول حديد' || clean == 'رول' ? 'رول' : 'لوح';
      }
      return clean;
    }
    if (clean == 'رول حديد' || clean == 'رول') return coilCategory;
    if (clean == 'لوح حديد' || clean == 'لوح') return sheetCategory;
    return clean;
  }

  /// تصنيف المادة للعرض في المخزون والفلاتر.
  static String inventoryCategory(String material, String stockClass) {
    if (stockClass.trim().toLowerCase() == 'scrap') return 'هالك';
    if (stockClass == 'sheets' || stockClass == 'sheet') return sheetCategory;
    final name = material.trim();
    if (name.isEmpty) return 'مواد أخرى';
    if (name == coilCategory || name == 'رول حديد') return coilCategory;
    if (name == sheetCategory || name == 'لوح حديد') return sheetCategory;
    if (RegExp(r'رول|روله|لفة|coil', caseSensitive: false).hasMatch(name)) return coilCategory;
    if (RegExp(r'لوح|ألواح|الواح|plate|sheet', caseSensitive: false).hasMatch(name)) return sheetCategory;
    if (RegExp(r'جسر\s*[hH]|[hH][ -]?\d|h.?beam', caseSensitive: false).hasMatch(name)) return 'جسر H';
    if (RegExp(r'جسر|جسور').hasMatch(name)) return 'جسر';
    if (RegExp(r'مجاري|مجراية|مجرى').hasMatch(name)) return 'مجاري';
    if (RegExp(r'زاوية|زوايا').hasMatch(name)) return 'زوايا';
    if (RegExp(r'مبسط').hasMatch(name)) return 'مبسط';
    if (RegExp(r'بروفيل|profile|(?:أنبوب|انبوب|أنابيب|انابيب)\s*(?:مربع|مستطيل)', caseSensitive: false).hasMatch(name)) {
      return 'بروفيل';
    }
    if (RegExp(r'بواري|بوري|أنبوب|انبوب|أنابيب|انابيب|pipe|tube', caseSensitive: false).hasMatch(name)) return 'بواري';
    return name;
  }

  static bool isCoilCategory(String material, String stockClass) =>
      inventoryCategory(material, stockClass) == coilCategory;

  static bool isSheetCategory(String material, String stockClass) =>
      inventoryCategory(material, stockClass) == sheetCategory;

  static CatalogCategory customCategory(String name) => CatalogCategory(
        name: name,
        join: 'dot',
        fields: const [CatalogField(key: 'spec', label: 'المواصفة', options: [], allowCustomAdd: true)],
      );

  /// استخراج القيم المخصّصة المخزّنة في `material_specs` بصيغة `catalog|<cat>|<field>=<value>`.
  static List<String> customFieldValues(
    Iterable<String> specRows,
    String categoryName,
    String fieldKey,
  ) {
    final aliases = <String>{
      categoryName.trim(),
      if (categoryName.trim() == coilCategory) 'رول حديد',
      if (categoryName.trim() == sheetCategory) 'لوح حديد',
    };
    final out = <String>[];
    for (final raw in specRows) {
      final s = raw.trim();
      if (!s.startsWith('catalog|')) continue;
      final parts = s.split('|');
      if (parts.length < 3) continue;
      if (!aliases.contains(parts[1].trim())) continue;
      final kv = parts.sublist(2).join('|');
      final eq = kv.indexOf('=');
      if (eq <= 0) continue;
      if (kv.substring(0, eq).trim() != fieldKey) continue;
      final val = normalizeTypeLabel(kv.substring(eq + 1).trim());
      if (val.isNotEmpty && !out.contains(val)) out.add(val);
    }
    return out;
  }

  static String encodeCustomFieldValue(String categoryName, String fieldKey, String value) {
    final cleanVal = value.replaceAll(RegExp(r'[|=]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return 'catalog|${categoryName.trim()}|${fieldKey.trim()}=$cleanVal';
  }

  /// توحيد مسمّى النوع (مزيّت -> زيات) للعرض المختصر الواضح.
  static String normalizeTypeLabel(String raw) {
    final clean = raw.trim();
    if (clean == 'مزيّت' || clean == 'مزيت') return 'زيات';
    if (clean == 'محجر') return 'محجّر';
    return clean;
  }

  static List<String> allCategoryNames(List<String> extraFromDb) {
    final fixed = categories.map((c) => c.name).toList();
    final set = <String>{...fixed};
    for (final n in extraFromDb) {
      final clean = n.replaceAll(RegExp(r'[|=]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.isEmpty) continue;
      if (clean == 'رول حديد' || clean == 'لوح حديد') continue; // دمج مع الصنفين الأساسيين (رول / لوح)
      set.add(clean);
    }
    return set.toList();
  }

  static String _normalizeDigits(String input) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final ai = arabic.indexOf(ch);
      if (ai >= 0) {
        buf.write(ai);
        continue;
      }
      final pi = persian.indexOf(ch);
      if (pi >= 0) {
        buf.write(pi);
        continue;
      }
      if (ch == '٫' || ch == ',') {
        buf.write('.');
        continue;
      }
      buf.write(ch);
    }
    return buf.toString();
  }

  static bool validValue(String category, CatalogField field, String value, Map<String, String> values) {
    final trimmed = _normalizeDigits(value).trim();
    if (trimmed.isEmpty) return false;
    if (field.numeric) {
      final n = double.tryParse(trimmed);
      return n != null && n > 0;
    }
    return true;
  }

  static List<String> optionsFor(
    CatalogCategory cat,
    CatalogField field,
    Map<String, String> values, {
    List<String> extraOptions = const [],
  }) {
    final merged = <String>[];
    for (final v in [...field.options, ...extraOptions]) {
      final clean = field.key == 'type' ? normalizeTypeLabel(v) : v.trim();
      if (clean.isNotEmpty && !merged.contains(clean) && validValue(cat.name, field, clean, values)) {
        merged.add(clean);
      }
    }
    return merged;
  }

  static String buildSpec(CatalogCategory cat, Map<String, String> values) {
    for (final f in cat.fields) {
      final val = values[f.key] ?? '';
      if (!validValue(cat.name, f, val, values)) return '';
    }
    if (cat.join == 'dims') {
      final dims = cat.fields
          .where((f) => f.key != 'type')
          .map((f) => _normalizeDigits(values[f.key] ?? '').trim())
          .join('×');
      final type = normalizeTypeLabel(values['type'] ?? '');
      return [if (type.isNotEmpty) type, dims].join(' · ');
    }
    return cat.fields.map((f) {
      final v = _normalizeDigits(values[f.key] ?? '').trim();
      if (f.key == 'len') return '$vم';
      if (f.key == 't') return '$vمم';
      if (f.key == 'weight' && f.numeric) return '$vكغ';
      return v;
    }).join(' · ');
  }

  static String _fmtNum(double v) => v == v.roundToDouble() ? v.round().toString() : v.toString();

  /// توحيد العرض بالسنتيمتر للألواح (مثلاً 1250 مم تُعرض 125 سم لتطابق صيغة الألواح).
  static String normalizeSheetWidthCm(String rawWidth) {
    final clean = _normalizeDigits(rawWidth).trim();
    final n = double.tryParse(clean);
    if (n == null) return clean;
    if (n >= 500) return _fmtNum(n / 10.0);
    return _fmtNum(n);
  }

  /// استخراج النوع (أسود / محجّر / زيات / مخصّص) من نص المواصفة إن وُجد.
  static String? extractMaterialType(String? rawSpec) {
    final spec = (rawSpec ?? '').trim();
    if (spec.isEmpty) return null;
    final parts = spec.split('·').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (parts.length > 1) {
      final first = parts.first;
      // إذا كان الجزء الأول ليس أبعاداً رقمية، فهو النوع (مثل محجّر، زيات، أسود)
      if (!RegExp(r'^\d+(?:\.\d+)?\s*[×xX*]').hasMatch(first)) {
        return normalizeTypeLabel(first);
      }
    }
    return null;
  }

  /// الاسم المختصر المدمج الذي يجمع الشكل والنوع مباشرة:
  /// - «رول زيات»، «رول محجّر»، «رول أسود»
  /// - «لوح محجّر»، «لوح زيات»، «لوح أسود»
  /// - «لوح مدرفل محجّر»، «لوح مدرفل زيات»، «لوح مدرفل أسود»
  static String shortMaterialTitle(
    String material,
    String? rawSpec, {
    String stockClass = 'standard',
    bool? isRolled,
  }) {
    final catName = inventoryCategory(material, stockClass);
    final type = extractMaterialType(rawSpec);
    final rolled = isRolled ??
        ((stockClass == 'sheets' || stockClass == 'sheet') &&
            (material.contains('رول') || material.contains('مدرفل')));

    if (catName == coilCategory) {
      return type != null && type.isNotEmpty ? 'رول $type' : 'رول';
    }
    if (catName == sheetCategory) {
      final base = rolled ? 'لوح مدرفل' : 'لوح';
      return type != null && type.isNotEmpty ? '$base $type' : base;
    }
    return material.trim();
  }

  /// تنسيق الأبعاد فقط بدون تكرار النوع (للعرض بجانب `shortMaterialTitle`).
  static String dimensionsOnlySpec(
    String material,
    String? rawSpec, {
    String stockClass = 'standard',
  }) {
    final spec = (rawSpec ?? '').trim();
    if (spec.isEmpty) return '';

    final catName = inventoryCategory(material, stockClass);
    final parts = spec.split('·').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final last = parts.isNotEmpty ? parts.last : spec;
    final dims = _normalizeDigits(last)
        .split(RegExp(r'\s*[×xX*]\s*'))
        .map((s) => s.replaceAll(RegExp(r'(?:مم|سم|م|mm|cm)$', caseSensitive: false), '').trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (catName == sheetCategory && dims.length == 3) {
      final t = dims[0];
      final wCm = normalizeSheetWidthCm(dims[1]);
      final lCm = dims[2];
      return 'سماكة $t مم × عرض $wCm سم × طول $lCm سم';
    }

    if (catName == coilCategory && dims.length == 2) {
      final wNum = double.tryParse(dims[1]);
      final wUnit = (wNum != null && wNum >= 500) ? 'مم' : 'سم';
      return 'سماكة ${dims[0]} مم × عرض ${dims[1]} $wUnit';
    }

    return spec;
  }

  /// تنسيق المواصفة الكاملة (النوع + الأبعاد) بصيغة موحّدة بين اللوح اليدوي والمدرفل.
  static String displaySpec(
    String material,
    String? rawSpec, {
    String stockClass = 'standard',
  }) {
    final dimsOnly = dimensionsOnlySpec(material, rawSpec, stockClass: stockClass);
    if (dimsOnly.isEmpty) return '';
    final catName = inventoryCategory(material, stockClass);
    if (catName == sheetCategory || catName == coilCategory) {
      final type = extractMaterialType(rawSpec);
      if (type != null && type.isNotEmpty && !dimsOnly.startsWith(type)) {
        return '$type · $dimsOnly';
      }
    }
    return dimsOnly;
  }

  /// عنوان مختصر كامل لعرضه في بطاقات المخزون والفواتير والـ QR:
  /// مثال: «لوح محجّر · سماكة 2 مم × عرض 125 سم × طول 250 سم»
  /// أو «لوح مدرفل محجّر · سماكة 2 مم × عرض 125 سم × طول 250 سم»
  /// أو «رول زيات · سماكة 2 مم × عرض 1250 مم»
  static String fullShortLabel(
    String material,
    String? rawSpec, {
    String stockClass = 'standard',
    bool? isRolled,
  }) {
    final title = shortMaterialTitle(material, rawSpec, stockClass: stockClass, isRolled: isRolled);
    final dims = dimensionsOnlySpec(material, rawSpec, stockClass: stockClass);
    if (dims.isEmpty) return title;
    return '$title · $dims';
  }
}
