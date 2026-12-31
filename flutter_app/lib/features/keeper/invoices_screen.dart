import 'package:drift/drift.dart' show InsertMode, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../invoices/invoice_pdf_builder.dart';

/// شاشة سجل الفواتير:
/// - لأمين المستودع (`canViewPrices = false`): عرض سجل الفواتير والبنود والطباعة والحفظ فقط
///   دون أي أسعار أو فلاتر تسعير أو تعديل (مطابقة تماماً لسياسة الموقع).
/// - للمدير/المحاسب/الإدارة (`canViewPrices = true`): يعرض أيضاً حالة التسعير والمبلغ.
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({
    super.key,
    required this.db,
    required this.warehouseName,
    this.dio,
    this.canViewPrices = false,
    this.warehouseAddress = 'سوريا - ريف دمشق - مدينة عدرا الصناعية',
    this.warehousePhones = const ['+963 944 862 113', '+963 962 551 000', '+963 969 357 763'],
    this.warehouseFooterNote = '',
  });

  final AppDatabase db;
  final DioClient? dio;
  final bool canViewPrices;
  final String warehouseName;
  final String warehouseAddress;
  final List<String> warehousePhones;
  final String warehouseFooterNote;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  String _query = '';
  String _filter = 'all'; // all | priced | unpriced | verified (لغير أمين المستودع فقط)
  MastoDateRange _dateRange = const MastoDateRange();

  Future<List<InvoiceItem>> _loadInvoiceItems(Invoice inv) async {
    var items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
    if (items.isEmpty && widget.dio != null) {
      try {
        final res = await widget.dio!.getTable(
          'invoice_items',
          select: widget.canViewPrices
              ? 'id,invoice_id,material,material_spec,weight,quantity,unit_price,line_total'
              : 'id,invoice_id,material,material_spec,weight,quantity',
          query: {'invoice_id': 'eq.${inv.id}'},
        );
        final list = (res.data as List?) ?? [];
        if (list.isNotEmpty) {
          await widget.db.batch((b) {
            for (final raw in list) {
              final it = raw as Map<String, dynamic>;
              b.insert(
                widget.db.invoiceItems,
                InvoiceItemsCompanion.insert(
                  id: it['id'].toString(),
                  invoiceId: inv.id,
                  material: it['material']?.toString() ?? '',
                  materialSpec: Value(it['material_spec']?.toString()),
                  weight: Value((it['weight'] as num?)?.toDouble()),
                  quantity: Value((it['quantity'] as num?)?.toDouble()),
                  unitPrice: Value(widget.canViewPrices ? (it['unit_price'] as num?)?.toDouble() : null),
                  lineTotal: Value(widget.canViewPrices ? (it['line_total'] as num?)?.toDouble() : null),
                ),
                mode: InsertMode.insertOrReplace,
              );
            }
          });
          items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
        }
      } catch (_) {
        // أوفلاين
      }
    }
    return items;
  }

  Future<void> _printInvoice(Invoice inv) async {
    final items = await _loadInvoiceItems(inv);
    final fmt = NumberFormat('#,##0.##');
    if (!mounted) return;
    await MastoPdfActions.showOptionsSheet(
      context: context,
      title: 'طباعة / حفظ مذكرة إخراج ${inv.invoiceNumber ?? 'محلي'}',
      fileName: 'dispatch_${inv.invoiceNumber ?? inv.id.substring(0, 6)}.pdf',
      buildBytes: () => MastoInvoicePdfBuilder.buildA4(
        invoiceNumber: inv.invoiceNumber ?? 'محلي',
        createdAt: inv.createdAt,
        customerName: inv.customerName,
        driverName: inv.driverName ?? '',
        vehicleNumber: inv.vehicleNumber ?? '',
        totalWeight: inv.total,
        totalInArabicWords: 'فقط ${fmt.format(inv.total)} كيلوغرام لا غير',
        items: items
            .map((it) => (
                  material: SteelCatalog.shortMaterialTitle(it.material, it.materialSpec),
                  spec: SteelCatalog.dimensionsOnlySpec(it.material, it.materialSpec),
                  weight: fmt.format(it.weight ?? 0),
                ))
            .toList(),
        footerAddress: widget.warehouseAddress,
        footerPhones: widget.warehousePhones,
        footerNote: widget.warehouseFooterNote,
      ),
    );
  }

  Future<void> _showDetails(Invoice inv) async {
    final items = await _loadInvoiceItems(inv);
    final fmt = NumberFormat('#,##0.##');
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'مذكرة إخراج ${inv.invoiceNumber ?? 'محلي'}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: MastoColors.primary),
                    ),
                  ),
                  Text(
                    DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal()),
                    style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              MastoPanel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('السيد: ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      'السائق: ${inv.driverName ?? '—'}  ·  المركبة: ${inv.vehicleNumber ?? '—'}',
                      style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('لا توجد بنود متوفرة لهذه الفاتورة حالياً', style: TextStyle(color: context.mastoMutedFg)),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                    itemBuilder: (_, i) {
                      final it = items[i];
                      final shortTitle = SteelCatalog.shortMaterialTitle(it.material, it.materialSpec);
                      final spec = SteelCatalog.dimensionsOnlySpec(it.material, it.materialSpec);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${i + 1}. $shortTitle', style: const TextStyle(fontWeight: FontWeight.w800)),
                                  if (spec.isNotEmpty)
                                    Text(spec, style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                                  if (it.quantity != null && it.quantity! > 0)
                                    Text('العدد: ${fmt.format(it.quantity)}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                                  if (widget.canViewPrices && it.unitPrice != null)
                                    Text(
                                      'سعر الطن: ${fmt.format(it.unitPrice)} · المبلغ: ${fmt.format(it.lineTotal ?? 0)}',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MastoColors.primary),
                                    ),
                                ],
                              ),
                            ),
                            Text('${fmt.format(it.weight ?? 0)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: MastoColors.navy, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الوزن الإجمالي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text('${fmt.format(inv.total)} كغ', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              if (widget.canViewPrices && inv.priced) ...[
                const SizedBox(height: 8),
                MastoPanel(
                  borderColor: MastoColors.primary.withValues(alpha: 0.4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('الإجمالي المسعّر', style: TextStyle(fontWeight: FontWeight.w800)),
                      Text(fmt.format(inv.pricedTotal ?? 0), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _printInvoice(inv);
                },
                icon: const Icon(Icons.print_rounded),
                label: const Text('طباعة / حفظ / مشاركة PDF'),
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
    return MastoAppShell(
      title: 'سجل الفواتير',
      subtitle: widget.canViewPrices ? widget.warehouseName : '${widget.warehouseName} · عرض وطباعة فقط',
      extraActions: [
        IconButton(
          tooltip: 'تصدير Excel',
          onPressed: () async {
            final all = await (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).get();
            final filtered = all.where((inv) => _dateRange.contains(inv.createdAt)).toList();
            if (filtered.isEmpty) return;
            await MastoExcelExporter.exportAndShare(
              fileName: 'invoices.xlsx',
              sheetName: 'سجل الفواتير',
              headers: widget.canViewPrices
                  ? ['رقم الفاتورة', 'العميل', 'السائق', 'المركبة', 'الوزن (كغ)', 'الإجمالي المسعّر', 'التاريخ']
                  : ['رقم الفاتورة', 'العميل', 'السائق', 'المركبة', 'الوزن (كغ)', 'التاريخ'],
              rows: filtered
                  .map((inv) => widget.canViewPrices
                      ? [
                          inv.invoiceNumber ?? 'محلي',
                          inv.customerName,
                          inv.driverName ?? '',
                          inv.vehicleNumber ?? '',
                          inv.total,
                          inv.priced ? (inv.pricedTotal ?? 0) : 'غير مسعّرة',
                          DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal()),
                        ]
                      : [
                          inv.invoiceNumber ?? 'محلي',
                          inv.customerName,
                          inv.driverName ?? '',
                          inv.vehicleNumber ?? '',
                          inv.total,
                          DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal()),
                        ])
                  .toList(),
            );
          },
          icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'بحث برقم الفاتورة، العميل، السائق، المركبة...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: MastoDateRangeBar(range: _dateRange, onChanged: (r) => setState(() => _dateRange = r)),
          ),
          if (widget.canViewPrices)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  for (final (k, l) in [
                    ('all', 'الكل'),
                    ('unpriced', 'بانتظار التسعير'),
                    ('priced', 'مسعّرة'),
                    ('verified', 'مؤكدة'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(l),
                        selected: _filter == k,
                        onSelected: (_) => setState(() => _filter = k),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: StreamBuilder<List<Invoice>>(
              stream: (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
              builder: (_, snap) {
                final q = _query.trim().toLowerCase();
                final rows = (snap.data ?? []).where((inv) {
                  if (!_dateRange.contains(inv.createdAt)) return false;
                  if (widget.canViewPrices) {
                    if (_filter == 'priced' && !inv.priced) return false;
                    if (_filter == 'unpriced' && inv.priced) return false;
                    if (_filter == 'verified' && !inv.verified) return false;
                  }
                  if (q.isEmpty) return true;
                  return [inv.invoiceNumber, inv.customerName, inv.driverName, inv.vehicleNumber]
                      .whereType<String>()
                      .any((s) => s.toLowerCase().contains(q));
                }).toList();

                if (rows.isEmpty) {
                  return Center(child: Text('لا توجد فواتير مطابقة', style: TextStyle(color: context.mastoMutedFg)));
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final inv = rows[i];
                    final subtitle = widget.canViewPrices
                        ? '${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${fmt.format(inv.pricedTotal ?? 0)})' : 'غير مسعّرة'} · ${DateFormat('dd/MM/yyyy').format(inv.createdAt.toLocal())}'
                        : '${fmt.format(inv.total)} كغ · ${DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal())}';
                    return MastoPanel(
                      onTap: () => _showDetails(inv),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: MastoColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.receipt_long_rounded, color: MastoColors.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'طباعة / حفظ PDF',
                            onPressed: () => _printInvoice(inv),
                            icon: const Icon(Icons.print_outlined, color: MastoColors.primary),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
