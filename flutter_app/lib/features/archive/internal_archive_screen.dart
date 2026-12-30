import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:uuid/uuid.dart';
import '../../core/archive/archive_meta.dart';
import '../../core/config/app_config.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;

class _ArchiveRecord {
  _ArchiveRecord({
    required this.id,
    required this.name,
    required this.rawNotes,
    required this.meta,
    required this.createdAt,
    required this.createdBy,
    required this.createdByName,
    required this.warehouseId,
    required this.warehouseName,
    this.storagePath,
    this.signedUrl,
    this.isLegacyBase64 = false,
  });

  final String id;
  final String name;
  final String rawNotes;
  final ArchiveMeta meta;
  final String createdAt;
  final String? createdBy;
  final String createdByName;
  final String? warehouseId;
  final String warehouseName;
  String? storagePath;
  String? signedUrl;
  bool isLegacyBase64;
}

/// شاشة الأرشيف الداخلي في تطبيق Flutter:
/// - متوافقة 100% مع الأرشيف الداخلي في الموقع (Supabase Storage + مسار `storage:` + وسوم `masto_archive|`).
/// - لا تسحب بيانات Base64 في القائمة، وتولّد Signed URLs للصفحة الحالية فقط (20 مستند/صفحة) حفاظاً على الذاكرة.
/// - تدعم البحث الفوري، الفلترة بالتصنيف والتاريخ والمستودع، التقاط/رفع صورة مضغوطة، العرض المكبّر، وتصدير PDF عند الطلب.
class InternalArchiveScreen extends StatefulWidget {
  const InternalArchiveScreen({
    super.key,
    required this.db,
    required this.dio,
    required this.currentUserId,
    required this.currentUserName,
    required this.currentRole,
    required this.currentWarehouseId,
  });

  final AppDatabase db;
  final DioClient dio;
  final String currentUserId;
  final String currentUserName;
  final String currentRole;
  final String currentWarehouseId;

  @override
  State<InternalArchiveScreen> createState() => _InternalArchiveScreenState();
}

class _InternalArchiveScreenState extends State<InternalArchiveScreen> {
  static const int _pageSize = 20;
  static const _uuid = Uuid();

  bool get _isGlobal => widget.currentRole == 'admin' || widget.currentRole == 'modifier';

  bool _loading = true;
  String? _error;
  List<_ArchiveRecord> _allMeta = [];
  List<Warehouse> _warehouses = [];
  final Map<String, String> _whNames = {};

  // Search & filter state
  String _query = '';
  String _categoryFilter = 'all';
  String _warehouseFilter = 'all';
  MastoDateRange _dateRange = const MastoDateRange();
  int _page = 1;

  // Per-page signed URL cache
  final Map<String, ({String? storagePath, String? signedUrl, bool isLegacy})> _mediaCache = {};
  bool _loadingPageMedia = false;

  @override
  void initState() {
    super.initState();
    _loadArchiveIndex();
  }

  Future<void> _loadArchiveIndex() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final whRows = await widget.db.select(widget.db.warehouses).get();
      _warehouses = whRows;
      _whNames
        ..clear()
        ..addEntries(whRows.map((w) => MapEntry(w.id, w.name)));

      final queryParams = <String, dynamic>{
        'order': 'created_at.desc',
        'limit': '1000',
      };
      if (!_isGlobal && widget.currentWarehouseId.isNotEmpty) {
        queryParams['warehouse_id'] = 'eq.${widget.currentWarehouseId}';
      }

      // جلب البيانات الوصفية فقط بدون image_base64 حفاظاً على الذاكرة وسرعة الاستجابة
      final res = await widget.dio.getTable(
        'archives',
        select: 'id,name,notes,created_at,created_by,created_by_name,warehouse_id',
        query: queryParams,
      );
      final list = (res.data is List) ? (res.data as List) : const [];
      final records = <_ArchiveRecord>[];
      for (final raw in list) {
        if (raw is! Map) continue;
        final m = Map<String, dynamic>.from(raw);
        final id = m['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final createdAt = m['created_at']?.toString() ?? DateTime.now().toUtc().toIso8601String();
        final rawNotes = m['notes']?.toString() ?? '';
        final whId = m['warehouse_id']?.toString();
        final cached = _mediaCache[id];
        records.add(
          _ArchiveRecord(
            id: id,
            name: (m['name']?.toString().trim().isNotEmpty ?? false) ? m['name'].toString().trim() : 'مستند بدون عنوان',
            rawNotes: rawNotes,
            meta: ArchiveMeta.decodeNotes(rawNotes, fallbackCreatedAt: createdAt),
            createdAt: createdAt,
            createdBy: m['created_by']?.toString(),
            createdByName: m['created_by_name']?.toString() ?? '—',
            warehouseId: whId,
            warehouseName: whId != null ? (_whNames[whId] ?? '—') : 'عام',
            storagePath: cached?.storagePath,
            signedUrl: cached?.signedUrl,
            isLegacyBase64: cached?.isLegacy ?? false,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _allMeta = records;
        _page = 1;
        _loading = false;
      });
      await _hydrateCurrentPageMedia();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = DioClient.formatError(e);
        _loading = false;
      });
    }
  }

  List<_ArchiveRecord> get _filtered {
    final fromDay = _dateRange.from != null ? DateFormat('yyyy-MM-dd').format(_dateRange.from!) : '';
    final toDay = _dateRange.to != null ? DateFormat('yyyy-MM-dd').format(_dateRange.to!) : '';
    return _allMeta
        .where(
          (r) => ArchiveMeta.matchesFilter(
            name: r.name,
            rawNotes: r.rawNotes,
            createdAt: r.createdAt,
            createdByName: r.createdByName,
            warehouseId: r.warehouseId,
            query: _query,
            categoryFilter: _categoryFilter,
            fromDay: fromDay,
            toDay: toDay,
            warehouseFilter: _isGlobal ? _warehouseFilter : 'all',
          ),
        )
        .toList();
  }

  List<_ArchiveRecord> _pageItems(List<_ArchiveRecord> filtered) {
    if (filtered.isEmpty) return const [];
    final totalPages = (filtered.length / _pageSize).ceil();
    final safePage = _page.clamp(1, totalPages);
    final start = (safePage - 1) * _pageSize;
    final end = (start + _pageSize).clamp(0, filtered.length);
    return filtered.sublist(start, end);
  }

  /// جلب مسارات Storage وتوليد Signed URLs لعناصر الصفحة الحالية فقط (حد أقصى 20 عنصر).
  Future<void> _hydrateCurrentPageMedia() async {
    final visible = _pageItems(_filtered);
    final missingIds = visible.where((r) => !_mediaCache.containsKey(r.id)).map((r) => r.id).toList();
    if (missingIds.isEmpty) return;

    setState(() => _loadingPageMedia = true);
    try {
      final res = await widget.dio.getTable(
        'archives',
        select: 'id,image_base64',
        query: {'id': 'in.(${missingIds.join(',')})'},
      );
      final rows = (res.data is List) ? (res.data as List) : const [];
      for (final raw in rows) {
        if (raw is! Map) continue;
        final id = raw['id']?.toString() ?? '';
        final ref = raw['image_base64']?.toString() ?? '';
        final storagePath = ArchiveMeta.extractStoragePath(ref);
        String? signedUrl;
        if (storagePath != null) {
          signedUrl = await widget.dio.createSignedUrl(storagePath, expiresInSeconds: 3600);
        }
        _mediaCache[id] = (
          storagePath: storagePath,
          signedUrl: signedUrl,
          isLegacy: storagePath == null && ref.isNotEmpty,
        );
      }

      if (!mounted) return;
      setState(() {
        for (final r in _allMeta) {
          final c = _mediaCache[r.id];
          if (c != null) {
            r.storagePath = c.storagePath;
            r.signedUrl = c.signedUrl;
            r.isLegacyBase64 = c.isLegacy;
          }
        }
        _loadingPageMedia = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPageMedia = false);
    }
  }

  Future<Uint8List?> _loadLegacyBytes(String id) async {
    final res = await widget.dio.getTable(
      'archives',
      select: 'image_base64',
      query: {'id': 'eq.$id', 'limit': '1'},
    );
    final list = (res.data is List) ? (res.data as List) : const [];
    if (list.isEmpty || list.first is! Map) return null;
    final raw = (list.first as Map)['image_base64']?.toString() ?? '';
    if (raw.isEmpty) return null;
    final clean = raw.contains(',') ? raw.split(',').last : raw;
    return base64Decode(clean);
  }

  Future<void> _openAddSheet() async {
    final picker = ImagePicker();
    final titleCtrl = TextEditingController();
    final partyCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String category = ArchiveMeta.categories.first;
    String docDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    String selectedWh = _isGlobal ? '' : widget.currentWarehouseId;
    XFile? pickedFile;
    int? sizeKb;
    bool saving = false;
    String? errMsg;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> pick(ImageSource source) async {
            final img = await picker.pickImage(
              source: source,
              maxWidth: 1400,
              maxHeight: 1800,
              imageQuality: 78,
            );
            if (img == null) return;
            final bytes = await File(img.path).length();
            setSheetState(() {
              pickedFile = img;
              sizeKb = (bytes / 1024).round().clamp(1, 99999);
              errMsg = null;
            });
          }

          Future<void> submit() async {
            if (pickedFile == null) {
              setSheetState(() => errMsg = 'التقط أو اختر صورة المستند أولاً');
              return;
            }
            if (titleCtrl.text.trim().isEmpty) {
              setSheetState(() => errMsg = 'أدخل عنوان المستند لسهولة البحث لاحقاً');
              return;
            }
            final targetWh = _isGlobal ? (selectedWh.isEmpty ? null : selectedWh) : widget.currentWarehouseId;
            if (!_isGlobal && (targetWh == null || targetWh.isEmpty)) {
              setSheetState(() => errMsg = 'الحساب غير مرتبط بمستودع');
              return;
            }

            setSheetState(() {
              saving = true;
              errMsg = null;
            });
            try {
              final ext = pickedFile!.path.toLowerCase().endsWith('.webp') ? 'webp' : 'jpg';
              final contentType = ext == 'webp' ? 'image/webp' : 'image/jpeg';
              final remotePath = ArchiveMeta.buildStoragePath(
                warehouseId: targetWh,
                docDate: docDate,
                id: _uuid.v4(),
                ext: ext,
              );

              await widget.dio.uploadImage(
                localPath: pickedFile!.path,
                remotePath: remotePath,
                contentType: contentType,
              );

              final encodedNotes = ArchiveMeta.encodeNotes(
                category: category,
                party: partyCtrl.text,
                refCode: refCtrl.text,
                docDate: docDate,
                sizeKb: sizeKb,
                notes: notesCtrl.text,
              );

              await widget.dio.dio.post<dynamic>(
                '/rest/v1/archives',
                data: {
                  'name': titleCtrl.text.trim(),
                  'notes': encodedNotes,
                  'image_base64': ArchiveMeta.toStorageRef(remotePath),
                  'warehouse_id': targetWh,
                  'created_by': widget.currentUserId,
                  'created_by_name': widget.currentUserName,
                },
                options: Options(headers: {'Prefer': 'return=minimal'}),
              );

              if (ctx.mounted) Navigator.pop(ctx, true);
            } catch (e) {
              setSheetState(() {
                saving = false;
                errMsg = DioClient.formatError(e);
              });
            }
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.archive_outlined, color: MastoColors.primary),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('أرشفة مستند جديد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                        ),
                        IconButton(onPressed: saving ? null : () => Navigator.pop(ctx, false), icon: const Icon(Icons.close)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: saving ? null : () => pick(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('الكاميرا'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: saving ? null : () => pick(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('من الاستوديو'),
                          ),
                        ),
                      ],
                    ),
                    if (pickedFile != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(File(pickedFile!.path), height: 150, width: double.infinity, fit: BoxFit.cover),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'صورة مضغوطة جاهزة للرفع · ${sizeKb ?? 0} KB',
                        style: const TextStyle(fontSize: 11, color: MastoColors.success, fontWeight: FontWeight.w700),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'عنوان المستند *', hintText: 'مثال: وصل قبان سيارة 5512'),
                    ),
                    const SizedBox(height: 10),
                    const Text('التصنيف', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ArchiveMeta.categories.map((c) {
                        final selected = category == c;
                        return ChoiceChip(
                          label: Text(c, style: const TextStyle(fontSize: 12)),
                          selected: selected,
                          onSelected: (_) => setSheetState(() => category = c),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: partyCtrl,
                            decoration: const InputDecoration(labelText: 'العميل / المورّد'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: refCtrl,
                            textDirection: TextDirection.ltr,
                            decoration: const InputDecoration(labelText: 'رقم المرجع'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: saving
                                ? null
                                : () async {
                                    final d = await showDatePicker(
                                      context: ctx,
                                      initialDate: DateTime.tryParse(docDate) ?? DateTime.now(),
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime.now().add(const Duration(days: 30)),
                                    );
                                    if (d != null) {
                                      setSheetState(() => docDate = DateFormat('yyyy-MM-dd').format(d));
                                    }
                                  },
                            icon: const Icon(Icons.calendar_today_outlined, size: 16),
                            label: Text('التاريخ: $docDate'),
                          ),
                        ),
                      ],
                    ),
                    if (_isGlobal && _warehouses.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: selectedWh,
                        decoration: const InputDecoration(labelText: 'المستودع (اختياري)'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('عام (كل الفروع)')),
                          ..._warehouses.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))),
                        ],
                        onChanged: (v) => setSheetState(() => selectedWh = v ?? ''),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'ملاحظات إضافية (اختياري)'),
                    ),
                    if (errMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(errMsg!, style: const TextStyle(color: MastoColors.danger, fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: saving ? null : submit,
                      icon: saving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(saving ? 'جارٍ الحفظ...' : 'حفظ في الأرشيف الداخلي'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ المستند في الأرشيف الداخلي بنجاح'), backgroundColor: MastoColors.success),
      );
      await _loadArchiveIndex();
    }
  }

  Future<void> _deleteRecord(_ArchiveRecord record) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد حذف المستند'),
        content: Text('سيتم حذف "${record.name}" وملف الصورة نهائياً من الأرشيف الداخلي.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MastoColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      if (record.storagePath != null && record.storagePath!.isNotEmpty) {
        try {
          await widget.dio.dio.delete<dynamic>('/storage/v1/object/${AppConfig.storageBucket}/${record.storagePath}');
        } catch (_) {
          // نستمر بحذف السجل حتى إن كان الملف محذوفاً مسبقاً
        }
      }
      await widget.dio.dio.delete<dynamic>(
        '/rest/v1/archives',
        queryParameters: {'id': 'eq.${record.id}'},
      );
      _mediaCache.remove(record.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف المستند من الأرشيف'), backgroundColor: MastoColors.success),
      );
      await _loadArchiveIndex();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر الحذف: ${DioClient.formatError(e)}'), backgroundColor: MastoColors.danger),
      );
    }
  }

  Future<void> _exportRecordPdf(_ArchiveRecord record, Uint8List? legacyBytes) async {
    try {
      Uint8List? imgBytes = legacyBytes;
      if (imgBytes == null && record.signedUrl != null) {
        final resp = await Dio().get<List<int>>(
          record.signedUrl!,
          options: Options(responseType: ResponseType.bytes),
        );
        if (resp.data != null) imgBytes = Uint8List.fromList(resp.data!);
      }
      if (imgBytes == null || !mounted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر تحميل الصورة لتصدير PDF'), backgroundColor: MastoColors.danger),
          );
        }
        return;
      }

      final bytes = imgBytes;
      await MastoPdfActions.showOptionsSheet(
        context: context,
        title: 'تصدير PDF — ${record.name}',
        fileName: 'archive_${record.meta.docDate}.pdf',
        buildBytes: () async {
          final pdf = pw.Document();
          final img = pw.MemoryImage(bytes);
          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(20),
              build: (_) => pw.Center(child: pw.Image(img, fit: pw.BoxFit.contain)),
            ),
          );
          return pdf.save();
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر التصدير: ${DioClient.formatError(e)}'), backgroundColor: MastoColors.danger),
      );
    }
  }

  void _openLightbox(_ArchiveRecord record) {
    final canDelete = widget.currentRole == 'admin' || record.createdBy == widget.currentUserId;
    Uint8List? loadedLegacy;

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(14),
        backgroundColor: context.mastoCard,
        child: FutureBuilder<Uint8List?>(
          future: (record.signedUrl == null && record.isLegacyBase64) ? _loadLegacyBytes(record.id) : Future.value(null),
          builder: (ctx, snap) {
            loadedLegacy = snap.data;
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 680),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(record.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                              Text(
                                '${record.meta.category} · ${record.meta.docDate}${_isGlobal ? ' · ${record.warehouseName}' : ''}',
                                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                              ),
                            ],
                          ),
                        ),
                        IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: Container(
                      color: Colors.black,
                      child: snap.connectionState == ConnectionState.waiting
                          ? const Center(child: CircularProgressIndicator())
                          : record.signedUrl != null
                              ? InteractiveViewer(
                                  child: Image.network(
                                    record.signedUrl!,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Center(
                                      child: Text('تعذر عرض الصورة', style: TextStyle(color: Colors.white70)),
                                    ),
                                  ),
                                )
                              : loadedLegacy != null
                                  ? InteractiveViewer(child: Image.memory(loadedLegacy!, fit: BoxFit.contain))
                                  : const Center(
                                      child: Text('لا توجد صورة متاحة', style: TextStyle(color: Colors.white70)),
                                    ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (record.meta.party.isNotEmpty) Text('الطرف: ${record.meta.party}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            if (record.meta.refCode.isNotEmpty) Text('مرجع: #${record.meta.refCode}', style: const TextStyle(fontSize: 12, color: MastoColors.primary)),
                            Text('بواسطة: ${record.createdByName}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                          ],
                        ),
                        if (record.meta.notes.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(record.meta.notes, style: const TextStyle(fontSize: 12)),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _exportRecordPdf(record, loadedLegacy),
                                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                                label: const Text('تصدير / طباعة PDF'),
                              ),
                            ),
                            if (canDelete) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'حذف المستند',
                                onPressed: () async {
                                  Navigator.pop(ctx);
                                  await _deleteRecord(record);
                                },
                                icon: const Icon(Icons.delete_outline, color: MastoColors.danger),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final totalPages = filtered.isEmpty ? 1 : (filtered.length / _pageSize).ceil();
    final currentPage = _page.clamp(1, totalPages);
    final pageItems = _pageItems(filtered);

    return MastoAppShell(
      title: 'الأرشيف الداخلي',
      subtitle: 'بحث سريع وتصنيف · تخزين سحابي خفيف بدون استهلاك الذاكرة',
      extraActions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: _loadArchiveIndex,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('أرشفة مستند'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'بحث بالعنوان، العميل، رقم المرجع، الملاحظات...',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              setState(() {
                                _query = '';
                                _page = 1;
                              });
                              _hydrateCurrentPageMedia();
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) {
                    setState(() {
                      _query = v;
                      _page = 1;
                    });
                    _hydrateCurrentPageMedia();
                  },
                ),
                const SizedBox(height: 8),
                MastoDateRangeBar(
                  range: _dateRange,
                  onChanged: (r) {
                    setState(() {
                      _dateRange = r;
                      _page = 1;
                    });
                    _hydrateCurrentPageMedia();
                  },
                ),
                if (_isGlobal && _warehouses.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _warehouseFilter,
                    isDense: true,
                    decoration: const InputDecoration(labelText: 'المستودع'),
                    items: [
                      const DropdownMenuItem(value: 'all', child: Text('كل المستودعات')),
                      ..._warehouses.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _warehouseFilter = v ?? 'all';
                        _page = 1;
                      });
                      _hydrateCurrentPageMedia();
                    },
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text('الكل (${filtered.length})', style: const TextStyle(fontSize: 12)),
                          selected: _categoryFilter == 'all',
                          onSelected: (_) {
                            setState(() {
                              _categoryFilter = 'all';
                              _page = 1;
                            });
                            _hydrateCurrentPageMedia();
                          },
                        ),
                      ),
                      ...ArchiveMeta.categories.map(
                        (cat) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text(cat, style: const TextStyle(fontSize: 12)),
                            selected: _categoryFilter == cat,
                            onSelected: (_) {
                              setState(() {
                                _categoryFilter = cat;
                                _page = 1;
                              });
                              _hydrateCurrentPageMedia();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_loadingPageMedia) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: MastoColors.danger)),
                              const SizedBox(height: 10),
                              ElevatedButton(onPressed: _loadArchiveIndex, child: const Text('إعادة المحاولة')),
                            ],
                          ),
                        ),
                      )
                    : pageItems.isEmpty
                        ? Center(
                            child: Text(
                              'لا توجد مستندات مطابقة للبحث حالياً',
                              style: TextStyle(color: context.mastoMutedFg),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadArchiveIndex,
                            child: GridView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 0.78,
                              ),
                              itemCount: pageItems.length,
                              itemBuilder: (_, i) {
                                final item = pageItems[i];
                                return MastoPanel(
                                  onTap: () => _openLightbox(item),
                                  padding: EdgeInsets.zero,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              Container(
                                                color: context.mastoBorder.withValues(alpha: 0.25),
                                                child: item.signedUrl != null
                                                    ? Image.network(
                                                        item.signedUrl!,
                                                        fit: BoxFit.cover,
                                                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined),
                                                      )
                                                    : Column(
                                                        mainAxisAlignment: MainAxisAlignment.center,
                                                        children: [
                                                          Icon(Icons.image_outlined, size: 28, color: context.mastoMutedFg),
                                                          const SizedBox(height: 4),
                                                          Text(
                                                            item.isLegacyBase64 ? 'اضغط للعرض' : 'جارٍ التحميل',
                                                            style: TextStyle(fontSize: 10, color: context.mastoMutedFg),
                                                          ),
                                                        ],
                                                      ),
                                              ),
                                              Positioned(
                                                top: 6,
                                                right: 6,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black.withValues(alpha: 0.72),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    item.meta.category,
                                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              [
                                                if (item.meta.party.isNotEmpty) item.meta.party,
                                                if (item.meta.refCode.isNotEmpty) '#${item.meta.refCode}',
                                                item.meta.docDate,
                                              ].join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 10.5, color: context.mastoMutedFg),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
          ),
          if (totalPages > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton(
                    onPressed: currentPage > 1
                        ? () {
                            setState(() => _page = currentPage - 1);
                            _hydrateCurrentPageMedia();
                          }
                        : null,
                    child: const Text('السابق'),
                  ),
                  Text('صفحة $currentPage من $totalPages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  OutlinedButton(
                    onPressed: currentPage < totalPages
                        ? () {
                            setState(() => _page = currentPage + 1);
                            _hydrateCurrentPageMedia();
                          }
                        : null,
                    child: const Text('التالي'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
