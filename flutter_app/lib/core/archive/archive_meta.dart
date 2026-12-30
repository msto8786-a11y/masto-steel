/// منطق نقي لترميز وفك بيانات الأرشيف الداخلي ومسارات التخزين السحابي،
/// مطابق 100% لوحدة الويب (`src/lib/archive-meta.ts`) لضمان التوافق الكامل بين الموقع والتطبيق.
class ArchiveMeta {
  const ArchiveMeta({
    required this.category,
    required this.party,
    required this.refCode,
    required this.docDate,
    required this.sizeKb,
    required this.notes,
  });

  static const String storagePrefix = 'storage:';
  static const String metaPrefix = 'masto_archive|';

  static const List<String> categories = [
    'فواتير',
    'قبان ووزن',
    'سندات تسليم',
    'مرتجعات',
    'صيانة',
    'أخرى',
  ];

  final String category;
  final String party;
  final String refCode;
  final String docDate;
  final int? sizeKb;
  final String notes;

  static bool isStorageRef(String? value) {
    return value != null && value.startsWith(storagePrefix) && value.length > storagePrefix.length;
  }

  static String? extractStoragePath(String? value) {
    if (!isStorageRef(value)) return null;
    final path = value!.substring(storagePrefix.length).trim();
    if (path.isEmpty || path.contains('..') || path.startsWith('/')) return null;
    return path;
  }

  static String toStorageRef(String path) {
    final clean = path.replaceFirst(RegExp(r'^/+'), '').trim();
    return '$storagePrefix$clean';
  }

  static String buildStoragePath({
    required String? warehouseId,
    required String docDate,
    required String id,
    String ext = 'jpg',
  }) {
    final folder = (warehouseId != null && RegExp(r'^[0-9a-f-]{8,}$', caseSensitive: false).hasMatch(warehouseId))
        ? warehouseId
        : 'general';
    final ym = RegExp(r'^\d{4}-\d{2}').hasMatch(docDate)
        ? docDate.substring(0, 7)
        : DateTime.now().toIso8601String().substring(0, 7);
    final safeId = id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final safeExt = ext == 'webp' ? 'webp' : 'jpg';
    return 'archives/$folder/$ym/$safeId.$safeExt';
  }

  static String _cleanField(String? value) {
    return (value ?? '').replaceAll(RegExp(r'[\r\n|]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String normalizeCategory(String? value) {
    final trimmed = (value ?? '').trim();
    if (categories.contains(trimmed)) return trimmed;
    return 'أخرى';
  }

  static String encodeNotes({
    String? category,
    String? party,
    String? refCode,
    String? docDate,
    int? sizeKb,
    String? notes,
  }) {
    final cat = normalizeCategory(category);
    final cleanParty = _cleanField(party);
    final cleanRef = _cleanField(refCode);
    final cleanDate = (docDate != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(docDate)) ? docDate : '';
    final cleanNotes = (notes ?? '').trim();

    final parts = <String>[
      'v=1',
      'cat=$cat',
      if (cleanParty.isNotEmpty) 'party=$cleanParty',
      if (cleanRef.isNotEmpty) 'ref=$cleanRef',
      if (cleanDate.isNotEmpty) 'date=$cleanDate',
      if (sizeKb != null && sizeKb > 0) 'kb=$sizeKb',
    ];
    return '$metaPrefix${parts.join('|')}||$cleanNotes';
  }

  static ArchiveMeta decodeNotes(String? raw, {String? fallbackCreatedAt}) {
    final fallbackDate = (fallbackCreatedAt != null && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(fallbackCreatedAt))
        ? fallbackCreatedAt.substring(0, 10)
        : '';
    if (raw == null || !raw.startsWith(metaPrefix)) {
      return ArchiveMeta(
        category: 'أخرى',
        party: '',
        refCode: '',
        docDate: fallbackDate,
        sizeKb: null,
        notes: (raw ?? '').trim(),
      );
    }

    final body = raw.substring(metaPrefix.length);
    final sep = body.indexOf('||');
    final header = sep >= 0 ? body.substring(0, sep) : body;
    final notes = sep >= 0 ? body.substring(sep + 2).trim() : '';

    String category = 'أخرى';
    String party = '';
    String refCode = '';
    String docDate = fallbackDate;
    int? sizeKb;

    for (final token in header.split('|')) {
      final eq = token.indexOf('=');
      if (eq <= 0) continue;
      final key = token.substring(0, eq).trim();
      final val = token.substring(eq + 1).trim();
      if (val.isEmpty) continue;
      if (key == 'cat') {
        category = normalizeCategory(val);
      } else if (key == 'party') {
        party = val;
      } else if (key == 'ref') {
        refCode = val;
      } else if (key == 'date' && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(val)) {
        docDate = val;
      } else if (key == 'kb') {
        final parsed = int.tryParse(val);
        if (parsed != null && parsed > 0) sizeKb = parsed;
      }
    }

    return ArchiveMeta(
      category: category,
      party: party,
      refCode: refCode,
      docDate: docDate,
      sizeKb: sizeKb,
      notes: notes,
    );
  }

  static bool matchesFilter({
    required String? name,
    required String? rawNotes,
    required String createdAt,
    required String? createdByName,
    required String? warehouseId,
    String query = '',
    String categoryFilter = 'all',
    String fromDay = '',
    String toDay = '',
    String warehouseFilter = 'all',
  }) {
    final meta = decodeNotes(rawNotes, fallbackCreatedAt: createdAt);

    if (warehouseFilter != 'all' && warehouseFilter.isNotEmpty && warehouseId != warehouseFilter) {
      return false;
    }
    if (categoryFilter != 'all' && categoryFilter.isNotEmpty && meta.category != categoryFilter) {
      return false;
    }
    final effectiveDay = meta.docDate.isNotEmpty
        ? meta.docDate
        : (createdAt.length >= 10 ? createdAt.substring(0, 10) : '');
    if (fromDay.isNotEmpty && effectiveDay.compareTo(fromDay) < 0) return false;
    if (toDay.isNotEmpty && effectiveDay.compareTo(toDay) > 0) return false;

    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final haystack = [
        name ?? '',
        meta.category,
        meta.party,
        meta.refCode,
        meta.docDate,
        meta.notes,
        createdByName ?? '',
      ].join(' ').toLowerCase();
      final terms = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
      for (final t in terms) {
        if (!haystack.contains(t)) return false;
      }
    }
    return true;
  }
}
