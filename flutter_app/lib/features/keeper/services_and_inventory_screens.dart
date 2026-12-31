import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/inventory/inventory_math.dart';
import '../../core/inventory/coil_stock.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/qr/spec_qr.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../invoices/invoice_pdf_builder.dart';

/// قسم الخدمات (المرتجعات، الدرفلة الخاصة بالشركة، كشف الحساب، حاسبة الحديد، QR، والأرشيف).
class KeeperServicesScreen extends StatelessWidget {
  const KeeperServicesScreen({
    super.key,
    required this.onOpenReturns,
    required this.onOpenInvoices,
    required this.onOpenRolling,
    required this.onOpenQr,
    this.onOpenStatement,
    this.onOpenCalculator,
    this.onOpenArchive,
  });

  final VoidCallback onOpenReturns;
  final VoidCallback onOpenInvoices;
  final VoidCallback onOpenRolling;
  final VoidCallback onOpenQr;
  final VoidCallback? onOpenStatement;
  final VoidCallback? onOpenCalculator;
  final VoidCallback? onOpenArchive;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('المرتجعات', 'إرجاع صادر من عميل للمخزون', Icons.undo_rounded, onOpenReturns),
      ('سجل مذكرات الإخراج', 'مراجعة وطباعة مذكرات الإخراج', Icons.receipt_long_outlined, onOpenInvoices),
      ('الدرفلة (خاص بنا)', 'تحويل رولات الشركة إلى ألواح وهالك', Icons.layers_outlined, onOpenRolling),
      if (onOpenStatement != null)
        ('كشف حساب', 'حركات المورّد أو العميل وتصدير PDF/Excel', Icons.account_balance_wallet_outlined, onOpenStatement!),
      if (onOpenCalculator != null)
        ('حاسبة الحديد', 'حساب وزن الرول، اللوح، الجسور والزوايا', Icons.calculate_outlined, onOpenCalculator!),
      ('إدارة QR', 'مسح، بحث وطباعة البطاقات', Icons.qr_code_2_rounded, onOpenQr),
      if (onOpenArchive != null) ('الأرشيف الداخلي', 'أرشفة ذكية وبحث سريع بدون ذاكرة', Icons.archive_outlined, onOpenArchive!),
    ];

    return MastoAppShell(
      title: 'الخدمات',
      subtitle: 'كشف الحساب، حاسبة الحديد، الدرفلة، مذكرات الإخراج وQR',
      body: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.18,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final (title, desc, icon, onTap) = items[i];
          return MastoPanel(
            onTap: onTap,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: MastoColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 24, color: MastoColors.primary),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// شاشة المخزون (Read-Local-First):
/// - تستخدم `InventoryMath.groupInventory` لاحتساب الرصيد التراكمي بدقة (مطابق للموقع).
/// - مقسّمة حسب الأصناف (رول، لوح، والأصناف المضافة يدوياً).
/// - الضغط على أي صنف يفتح حركاته (الوارد، الصادر، المرتجع) ثم تفاصيل كل حركة.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({
    super.key,
    required this.db,
    this.warehouseId,
    this.dio,
    this.currentUserId,
    this.currentRole,
  });

  final AppDatabase db;
  final String? warehouseId;
  final DioClient? dio;
  final String? currentUserId;
  final String? currentRole;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _query = '';
  String _categoryFilter = 'all';
  MastoDateRange _dateRange = const MastoDateRange();

  List<Movement> _allMovements = const [];

  void _openCoilStock(InventoryBucket bucket) {
    final fmt = NumberFormat('#,##0.##');
    final coils = CoilStock.liveCoils(
      bucket.movements,
      _allMovements,
      warehouseId: widget.warehouseId,
      toDate: _dateRange.to,
    );
    final total = coils.fold<double>(0, (s, c) => s + c.remaining);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(bucket.displayLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 4),
              Text('${coils.length} رولة متاحة · المجموع ${fmt.format(total)} كغ',
                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
              const SizedBox(height: 10),
              if (coils.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('لا توجد رولات متاحة', textAlign: TextAlign.center, style: TextStyle(color: context.mastoMutedFg)),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: coils.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                  itemBuilder: (_, i) {
                    final c = coils[i];
                    final m = c.movement;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onTap: () {
                        Navigator.pop(ctx);
                        MastoMovementDetailsSheet.show(context, m,
                            db: widget.db, dio: widget.dio, currentUserId: widget.currentUserId, currentRole: widget.currentRole);
                      },
                      leading: Icon(Icons.circle, size: 12, color: c.isPartial ? MastoColors.returnAmber : MastoColors.success),
                      title: Text('${m.qrCode ?? 'محلي'} · ${c.statusLabel}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        c.isPartial
                            ? 'من أصل ${fmt.format(c.original)} كغ · استُهلك ${fmt.format(c.consumed)} كغ'
                            : 'وارد ${DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal())}${m.partyName != null ? ' · ${m.partyName}' : ''}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Text('${fmt.format(c.remaining)} كغ',
                          style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openStockHistory(InventoryBucket bucket) {
    if (bucket.category == SteelCatalog.coilCategory) return _openCoilStock(bucket);
    final fmt = NumberFormat('#,##0.##');
    final related = bucket.movements;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(bucket.displayLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'طباعة QR الصنف (بالوزن الإجمالي)',
                    onPressed: () {
                      Navigator.pop(ctx);
                      SpecQrPrinter.printLabel(context, bucket);
                    },
                    icon: const Icon(Icons.qr_code_2_rounded, size: 20, color: MastoColors.primary),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'الرصيد المتبقي: ${fmt.format(bucket.balance)} كغ · ${related.length} حركة — اضغط على أي حركة للتفاصيل',
                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: related.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                  itemBuilder: (_, i) {
                    final m = related[i];
                    final isImp = m.kind == 'import';
                    final isRet = (m.returnOf ?? '').isNotEmpty;
                    final label = isRet ? 'مرتجع' : (isImp ? 'وارد' : 'صادر');
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onTap: () {
                        Navigator.pop(ctx);
                        MastoMovementDetailsSheet.show(
                          context,
                          m,
                          db: widget.db,
                          dio: widget.dio,
                          currentUserId: widget.currentUserId,
                          currentRole: widget.currentRole,
                        );
                      },
                      leading: Icon(
                        isRet ? Icons.undo_rounded : (isImp ? Icons.south_rounded : Icons.north_rounded),
                        color: isRet ? MastoColors.returnAmber : (isImp ? MastoColors.primary : MastoColors.accent),
                      ),
                      title: Text('$label · ${m.partyName ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${m.qrCode ?? 'محلي'} · ${DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal())}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Text(
                        '${isImp ? '+' : '-'}${fmt.format(m.weight)} كغ',
                        style: TextStyle(fontWeight: FontWeight.w900, color: isImp ? MastoColors.success : MastoColors.accent),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, snap) {
        final allMovements = snap.data ?? [];
        _allMovements = allMovements;
        final buckets = InventoryMath.groupInventory(
          allMovements,
          warehouseId: widget.warehouseId,
          fromDate: _dateRange.from,
          toDate: _dateRange.to,
          query: _query,
          positiveOnly: true,
        );

        final cleanGroups = <String, List<InventoryBucket>>{};
        for (final b in buckets) {
          cleanGroups.putIfAbsent(b.category, () => []).add(b);
        }

        final availableCategories = cleanGroups.keys.toList();
        final visibleGroups = _categoryFilter == 'all'
            ? cleanGroups.entries.toList()
            : cleanGroups.entries.where((e) => e.key == _categoryFilter).toList();

        final flatForExport = <List<dynamic>>[];
        double totalKg = 0;
        int totalItems = 0;
        for (final g in visibleGroups) {
          for (final it in g.value) {
            totalKg += it.balance;
            totalItems++;
            final shortTitle = SteelCatalog.shortMaterialTitle(
              it.material,
              it.spec,
              stockClass: it.stockClass,
              isRolled: it.movements.any((m) => (m.rollingJobId ?? '').isNotEmpty),
            );
            final dimsSpec = SteelCatalog.dimensionsOnlySpec(it.material, it.spec, stockClass: it.stockClass);
            flatForExport.add([
              g.key,
              shortTitle,
              dimsSpec.isEmpty ? (it.spec.isEmpty ? '-' : it.spec) : dimsSpec,
              it.inWeight,
              it.outWeight,
              it.balance,
            ]);
          }
        }

        final pdfGroups = visibleGroups
            .map((g) => (
                  category: g.key,
                  items: g.value
                      .map((b) {
                        final shortTitle = SteelCatalog.shortMaterialTitle(
                          b.material,
                          b.spec,
                          stockClass: b.stockClass,
                          isRolled: b.movements.any((m) => (m.rollingJobId ?? '').isNotEmpty),
                        );
                        final dimsSpec = SteelCatalog.dimensionsOnlySpec(b.material, b.spec, stockClass: b.stockClass);
                        return (
                          material: shortTitle,
                          spec: dimsSpec.isEmpty ? (b.spec.isEmpty ? '-' : b.spec) : dimsSpec,
                          movesCount: b.movements.length,
                          importKg: b.inWeight,
                          exportKg: b.outWeight,
                          balanceKg: b.balance,
                        );
                      })
                      .toList(),
                ))
            .toList();

        final dateLabel = (_dateRange.from != null || _dateRange.to != null)
            ? '${_dateRange.from != null ? DateFormat('dd/MM/yyyy').format(_dateRange.from!) : '...'} - ${_dateRange.to != null ? DateFormat('dd/MM/yyyy').format(_dateRange.to!) : '...'}'
            : '';

        return MastoAppShell(
          title: 'المخزون',
          subtitle: 'الإجمالي: ${fmt.format(totalKg)} كغ ($totalItems صنف)',
          extraActions: [
            IconButton(
              tooltip: _categoryFilter == 'all' ? 'تحميل PDF كامل للمخزون' : 'تحميل PDF ($_categoryFilter)',
              onPressed: pdfGroups.isEmpty
                  ? null
                  : () => MastoPdfActions.showOptionsSheet(
                        context: context,
                        title: _categoryFilter == 'all' ? 'تقرير المخزون الكامل' : 'تقرير مخزون: $_categoryFilter',
                        fileName: _categoryFilter == 'all' ? 'inventory_full.pdf' : 'inventory_$_categoryFilter.pdf',
                        buildBytes: () => MastoInvoicePdfBuilder.buildInventoryReport(
                          selectedCategory: _categoryFilter,
                          groups: pdfGroups,
                          searchQuery: _query,
                          dateRangeLabel: dateLabel,
                        ),
                      ),
              icon: const Icon(Icons.picture_as_pdf_rounded, color: MastoColors.danger),
            ),
            IconButton(
              tooltip: 'تصدير Excel',
              onPressed: flatForExport.isEmpty
                  ? null
                  : () => MastoExcelExporter.exportAndShare(
                        fileName: _categoryFilter == 'all' ? 'inventory.xlsx' : 'inventory_$_categoryFilter.xlsx',
                        sheetName: 'المخزون',
                        headers: ['التصنيف', 'المادة', 'المواصفة', 'وارد (كغ)', 'صادر (كغ)', 'الرصيد (كغ)'],
                        rows: flatForExport,
                      ),
              icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
            ),
          ],
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(hintText: 'بحث بالمادة، التصنيف أو المواصفة...', prefixIcon: Icon(Icons.search)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: MastoDateRangeBar(
                  range: _dateRange,
                  onChanged: (r) => setState(() => _dateRange = r),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: const Text('الكل'),
                        selected: _categoryFilter == 'all',
                        onSelected: (_) => setState(() => _categoryFilter = 'all'),
                      ),
                    ),
                    for (final cat in availableCategories)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: _categoryFilter == cat,
                          onSelected: (_) => setState(() => _categoryFilter = cat),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: visibleGroups.isEmpty
                    ? Center(child: Text('لا توجد أصناف مطابقة', style: TextStyle(color: context.mastoMutedFg)))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        itemCount: visibleGroups.length,
                        itemBuilder: (_, gi) {
                          final group = visibleGroups[gi];
                          final catTotal = group.value.fold<double>(0, (s, e) => s + e.balance);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: MastoColors.primary.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: MastoColors.primary.withValues(alpha: 0.35)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${group.key} (${group.value.length})',
                                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: MastoColors.primary),
                                      ),
                                      Text(
                                        '${fmt.format(catTotal)} كغ',
                                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: MastoColors.primary),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (final item in group.value)
                                  if (item.category == SteelCatalog.coilCategory)
                                    Builder(builder: (_) {
                                      final liveCoils = CoilStock.liveCoils(
                                        item.movements,
                                        allMovements,
                                        warehouseId: widget.warehouseId,
                                        toDate: _dateRange.to,
                                      );
                                      final liveTotal = liveCoils.fold<double>(0, (s, c) => s + c.remaining);
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: MastoPanel(
                                          padding: EdgeInsets.zero,
                                          child: Material(
                                            type: MaterialType.transparency,
                                            child: Theme(
                                              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                              child: ExpansionTile(
                                              tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                                              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                                              title: Text(
                                                item.displayLabel,
                                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                              ),
                                              subtitle: Text(
                                                '${liveCoils.length} رولة متوفرة · اضغط لعرض كل رولة وما تبقى منها',
                                                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                              ),
                                              trailing: Text(
                                                '${fmt.format(liveCoils.isNotEmpty ? liveTotal : item.balance)} كغ',
                                                style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                                              ),
                                              children: [
                                                if (liveCoils.isEmpty)
                                                  Padding(
                                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                                    child: Text(
                                                      'لا توجد رولات متوفرة حالياً',
                                                      style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                                                    ),
                                                  )
                                                else
                                                  for (final c in liveCoils)
                                                    InkWell(
                                                      onTap: () => MastoMovementDetailsSheet.show(
                                                        context,
                                                        c.movement,
                                                        db: widget.db,
                                                        dio: widget.dio,
                                                        currentUserId: widget.currentUserId,
                                                        currentRole: widget.currentRole,
                                                      ),
                                                      borderRadius: BorderRadius.circular(8),
                                                      child: Container(
                                                        margin: const EdgeInsets.only(top: 6),
                                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                        decoration: BoxDecoration(
                                                          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                                          borderRadius: BorderRadius.circular(8),
                                                          border: Border.all(color: context.mastoBorder),
                                                        ),
                                                        child: Row(
                                                          children: [
                                                            Icon(
                                                              Icons.circle,
                                                              size: 10,
                                                              color: c.isPartial ? MastoColors.returnAmber : MastoColors.success,
                                                            ),
                                                            const SizedBox(width: 8),
                                                            Expanded(
                                                              child: Column(
                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                children: [
                                                                  Text(
                                                                    '${c.movement.qrCode ?? 'محلي'} · ${c.statusLabel}',
                                                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                                                  ),
                                                                  Text(
                                                                    c.isPartial
                                                                        ? 'من أصل ${fmt.format(c.original)} كغ · استُهلك ${fmt.format(c.consumed)} كغ'
                                                                        : 'وارد ${DateFormat('dd/MM/yyyy').format(c.movement.createdAt.toLocal())}${(c.movement.partyName ?? '').isNotEmpty ? ' · ${c.movement.partyName}' : ''}',
                                                                    style: TextStyle(fontSize: 10.5, color: context.mastoMutedFg),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                            Text(
                                                              '${fmt.format(c.remaining)} كغ',
                                                              style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary, fontSize: 13),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        ),
                                      );
                                    })
                                  else
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: MastoPanel(
                                        onTap: () => _openStockHistory(item),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(item.displayLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                            ),
                                            Text(
                                              '${fmt.format(item.balance)} كغ',
                                              style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                                            ),
                                            IconButton(
                                              tooltip: 'طباعة QR الصنف',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () => SpecQrPrinter.printLabel(context, item),
                                              icon: const Icon(Icons.qr_code_2_rounded, size: 20, color: MastoColors.primary),
                                            ),
                                            Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
                                          ],
                                        ),
                                      ),
                                    ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
