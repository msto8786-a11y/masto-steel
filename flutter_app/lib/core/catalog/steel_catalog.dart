/// كتالوج أصناف الحديد والمواصفات المطابق تماماً لـ `src/lib/catalog.ts`.
class CatalogField {
  const CatalogField({
    required this.key,
    required this.label,
    required this.options,
    this.numeric = false,
  });

  final String key;
  final String label;
  final List<String> options;
  final bool numeric;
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

const _lenField = CatalogField(key: 'len', label: 'الطول (م)', options: ['6', '12'], numeric: true);
const _barWeightField = CatalogField(
  key: 'weight',
  label: 'وزن القضيب (كغ)',
  options: ['5', '8', '10', '12', '15', '18', '20', '25', '30', '35', '40', '45', '50', '60', '75', '90', '100', '120', '150', '180', '200'],
  numeric: true,
);

CatalogField _thick(List<String> options) =>
    CatalogField(key: 't', label: 'السماكة (مم)', options: options, numeric: true);

class SteelCatalog {
  SteelCatalog._();

  static final List<CatalogCategory> categories = [
    CatalogCategory(
      name: 'رول حديد',
      join: 'dims',
      fields: [
        const CatalogField(key: 'type', label: 'النوع', options: ['أسود', 'مزيّت', 'محجّر']),
        _thick(['1', '1.5', '2', '2.5', '3', '4', '5', '6']),
        const CatalogField(key: 'w', label: 'العرض (مم)', options: ['1000', '1250', '1500'], numeric: true),
      ],
    ),
    CatalogCategory(
      name: 'لوح حديد',
      join: 'dims',
      fields: [
        const CatalogField(key: 'type', label: 'النوع', options: ['أسود', 'محجّر', 'مزيّت']),
        _thick(['1', '1.5', '2', '3', '4', '5', '6', '8', '10', '12']),
        const CatalogField(key: 'w', label: 'العرض (سم)', options: ['100', '125', '150'], numeric: true),
        const CatalogField(key: 'l', label: 'الطول (سم)', options: ['200', '250', '300', '600'], numeric: true),
      ],
    ),
    const CatalogCategory(
      name: 'جسر H',
      join: 'dot',
      fields: [
        CatalogField(key: 'size', label: 'المقاس', options: ['H10', 'H12', 'H14', 'H16', 'H18', 'H20', 'H24', 'H30', 'H40', 'H50']),
        _barWeightField,
        _lenField,
      ],
    ),
    const CatalogCategory(
      name: 'جسر',
      join: 'dot',
      fields: [
        CatalogField(key: 'size', label: 'المقاس', options: ['8', '10', '12', '14', '16', '18', '20', '24', '30']),
        _barWeightField,
        _lenField,
      ],
    ),
    const CatalogCategory(
      name: 'مجاري',
      join: 'dot',
      fields: [
        CatalogField(key: 'size', label: 'المقاس', options: ['6', '8', '10', '12', '14', '16', '20', '25']),
        _barWeightField,
        _lenField,
      ],
    ),
    const CatalogCategory(
      name: 'زوايا',
      join: 'dot',
      fields: [
        CatalogField(key: 'size', label: 'المقاس (سم)', options: ['3×3', '4×4', '5×5', '6×6', '7×7', '8×8', '10×10']),
        _barWeightField,
        _lenField,
      ],
    ),
    CatalogCategory(
      name: 'مبسط',
      join: 'dot',
      fields: [
        const CatalogField(key: 'w', label: 'العرض (مم)', options: ['20', '25', '30', '40', '50', '60', '80', '100'], numeric: true),
        _thick(['3', '4', '5', '6', '8', '10']),
        _lenField,
      ],
    ),
    const CatalogCategory(
      name: 'بروفيل',
      join: 'dot',
      fields: [
        CatalogField(key: 'type', label: 'النوع', options: ['مربع', 'مستطيل']),
        CatalogField(key: 'size', label: 'الأبعاد (مم)', options: ['20×20', '30×30', '40×40', '20×40', '40×80', '50×100']),
        _lenField,
        _barWeightField,
      ],
    ),
    const CatalogCategory(
      name: 'بواري',
      join: 'dot',
      fields: [
        CatalogField(key: 'type', label: 'النوع', options: ['أسود', 'مجلفن', 'صناعي']),
        CatalogField(key: 'd', label: 'القطر', options: ['1/2"', '3/4"', '1"', '1.25"', '1.5"', '2"', '3"', '4"']),
        _lenField,
        _barWeightField,
      ],
    ),
  ];

  static CatalogCategory? findCategory(String name) {
    for (final c in categories) {
      if (c.name == name) return c;
    }
    return null;
  }

  /// تصنيف المادة للعرض في المخزون (مطابق تماماً لـ `inventoryCategory` في `src/lib/catalog.ts`).
  static String inventoryCategory(String material, String stockClass) {
    if (stockClass == 'scrap') return 'هالك';
    if (stockClass == 'sheets') return 'لوح حديد';
    final name = material.trim();
    if (findCategory(name) != null) return name;
    if (RegExp(r'رول|روله|لفة|coil', caseSensitive: false).hasMatch(name)) return 'رول حديد';
    if (RegExp(r'لوح|ألواح|الواح|plate|sheet', caseSensitive: false).hasMatch(name)) return 'لوح حديد';
    if (RegExp(r'جسر\s*[hH]|[hH][ -]?\d|h.?beam', caseSensitive: false).hasMatch(name)) return 'جسر H';
    if (RegExp(r'جسر|جسور').hasMatch(name)) return 'جسر';
    if (RegExp(r'مجاري|مجراية|مجرى').hasMatch(name)) return 'مجاري';
    if (RegExp(r'زاوية|زوايا').hasMatch(name)) return 'زوايا';
    if (RegExp(r'مبسط').hasMatch(name)) return 'مبسط';
    if (RegExp(r'بروفيل|profile|(?:أنبوب|انبوب|أنابيب|انابيب)\s*(?:مربع|مستطيل)', caseSensitive: false).hasMatch(name)) return 'بروفيل';
    if (RegExp(r'بواري|بوري|أنبوب|انبوب|أنابيب|انابيب|pipe|tube', caseSensitive: false).hasMatch(name)) return 'بواري';
    return 'مواد أخرى';
  }

  static CatalogCategory customCategory(String name) => CatalogCategory(
        name: name,
        join: 'dot',
        fields: const [CatalogField(key: 'spec', label: 'المواصفة', options: [])],
      );

  static List<String> allCategoryNames(List<String> extraFromDb) {
    final fixed = categories.map((c) => c.name).toList();
    final set = <String>{...fixed};
    for (final n in extraFromDb) {
      final clean = n.replaceAll(RegExp(r'[|=]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.isNotEmpty) set.add(clean);
    }
    return set.toList();
  }

  static bool validValue(String category, CatalogField field, String value, Map<String, String> values) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return false;
    if (field.numeric) {
      final n = double.tryParse(trimmed);
      return n != null && n > 0;
    }
    if (category == 'بروفيل' && field.key == 'size') {
      final parts = trimmed.split(RegExp(r'[×xX*]')).map((s) => double.tryParse(s.trim())).toList();
      if (parts.length != 2 || parts[0] == null || parts[1] == null || parts[0]! <= 0 || parts[1]! <= 0) return false;
      final t = values['type'];
      if (t == 'مربع') return parts[0] == parts[1];
      if (t == 'مستطيل') return parts[0] != parts[1];
    }
    return true;
  }

  static List<String> optionsFor(CatalogCategory cat, CatalogField field, Map<String, String> values) {
    return field.options.where((v) => validValue(cat.name, field, v, values)).toList();
  }

  static String buildSpec(CatalogCategory cat, Map<String, String> values) {
    for (final f in cat.fields) {
      final val = values[f.key] ?? '';
      if (!validValue(cat.name, f, val, values)) return '';
    }
    if (cat.join == 'dims') {
      final dims = cat.fields.where((f) => f.key != 'type').map((f) => (values[f.key] ?? '').trim()).join('×');
      final type = (values['type'] ?? '').trim();
      return [if (type.isNotEmpty) type, dims].join(' · ');
    }
    return cat.fields.map((f) {
      final v = (values[f.key] ?? '').trim();
      if (f.key == 'len') return '$vم';
      if (f.key == 't') return '$vمم';
      if (f.key == 'weight' && f.numeric) return '$vكغ';
      return v;
    }).join(' · ');
  }

  /// تنسيق المواصفة للعرض مع الحفاظ على مفتاح الدفتر الأصلي دون تعديل (مطابق لـ `displaySpec` في الموقع).
  static String displaySpec(String material, String? rawSpec) {
    final spec = (rawSpec ?? '').trim();
    if (spec.isEmpty) return '';
    final cat = findCategory(material);
    if (cat == null) return spec;
    final parts = spec.split('·').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (cat.join == 'dims') {
      final last = parts.isNotEmpty ? parts.last : spec;
      final dims = last.split(RegExp(r'\s*[×xX*]\s*')).where((s) => s.isNotEmpty).toList();
      if (cat.name == 'لوح حديد' && dims.length == 3) {
        final prefix = parts.length > 1 ? '${parts.first} · ' : '';
        return '${prefix}سماكة ${dims[0]} مم × عرض ${dims[1]} سم × طول ${dims[2]} سم';
      }
      if (cat.name == 'رول حديد' && dims.length == 2) {
        final prefix = parts.length > 1 ? '${parts.first} · ' : '';
        return '${prefix}سماكة ${dims[0]} مم × عرض ${dims[1]} سم';
      }
    }
    return spec;
  }
}
