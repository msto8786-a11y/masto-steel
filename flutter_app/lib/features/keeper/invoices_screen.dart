import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../invoices/invoice_pdf_builder.dart';

/// شاشة سجل الفواتير الكاملة (Offline-First) مع بحث وفلترة ومعاينة/طباعة فاتورة A4 الرسمية.
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({
    super.key,
    required this.db,
    required this.warehouseName,
    this.warehouseAddress = 'سوريا - ريف دمشق - مدينة عدرا الصناعية',
    this.warehousePhones = const ['+963 944 862 113', '+963 962 551 000', '+963 969 357 763'],
    this.warehouseFooterNote = '',
  });

  final AppDatabase db;
  final String warehouseName;
  final String warehouseAddress;
  final List<String> warehousePhones;
  final String warehouseFooterNote;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  String _query = '';
  String _filter = 'all'; // all | priced | unpriced | verified

  Future<void> _printInvoice(Invoice inv) async {
    final items = await (widget.db.select(widget.db.invoiceItems)
          ..where((t) => t.invoiceId.equals(inv.id)))
        .get();
    final fmt = NumberFormat('#,##0.##');
    final pdfBytes = await MastoInvoicePdfBuilder.buildA4(
      invoiceNumber: inv.invoiceNumber ?? 'محلي',
      createdAt: inv.createdAt,
      customerName: inv.customerName,
      driverName: inv.driverName ?? '',
      vehicleNumber: inv.vehicleNumber ?? '',
      totalWeight: inv.total,
      totalInArabicWords: 'فقط ${fmt.format(inv.total)} كيلوغرام لا غير',
      items: items
          .map((it) => (
                material: it.material,
                spec: it.materialSpec ?? '',
                weight: fmt.format(it.weight ?? 0),
              ))
          .toList(),
      footerAddress: widget.warehouseAddress,
      footerPhones: widget.warehousePhones,
      footerNote: widget.warehouseFooterNote,
    );
    await Printing.layoutPdf(onLayout: (_) async => pdfBytes);
  }

  Future<void> _showDetails(Invoice inv) async {
    final items = await (widget.db.select(widget.db.invoiceItems)
          ..where((t) => t.invoiceId.equals(inv.id)))
        .get();
    final fmt = NumberFormat('#,##0.##');
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'فاتورة ${inv.invoiceNumber ?? 'محلي'}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: MastoColors.primary),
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
                  Text('العميل: ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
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
                child: Text('لا توجد بنود محلية محفوظة لهذه الفاتورة بعد', style: TextStyle(color: context.mastoMutedFg)),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                  itemBuilder: (_, i) {
                    final it = items[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(it.material, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(it.materialSpec ?? '—', style: const TextStyle(fontSize: 11)),
                      trailing: Text('${fmt.format(it.weight ?? 0)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: MastoColors.navy,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('الوزن الإجمالي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text('${fmt.format(inv.total)} كغ', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _printInvoice(inv);
              },
              icon: const Icon(Icons.print_rounded),
              label: const Text('طباعة / معاينة A4 PDF'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'سجل الفواتير',
      subtitle: widget.warehouseName,
      extraActions: [
        IconButton(
          tooltip: 'تصدير Excel',
          onPressed: () async {
            final all = await (widget.db.select(widget.db.invoices)
                  ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
                .get();
            if (all.isEmpty) return;
            await MastoExcelExporter.exportAndShare(
              fileName: 'invoices.xlsx',
              sheetName: 'سجل الفواتير',
              headers: ['رقم الفاتورة', 'العميل', 'السائق', 'المركبة', 'الوزن (كغ)', 'الإجمالي المسعّر', 'التاريخ'],
              rows: all
                  .map((inv) => [
                        inv.invoiceNumber ?? 'محلي',
                        inv.customerName,
                        inv.driverName ?? '',
                        inv.vehicleNumber ?? '',
                        inv.total,
                        inv.pricedTotal ?? 0,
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
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'بحث برقم الفاتورة، العميل، السائق، المركبة...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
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
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<List<Invoice>>(
              stream: (widget.db.select(widget.db.invoices)
                    ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
                  .watch(),
              builder: (_, snap) {
                final q = _query.trim().toLowerCase();
                final rows = (snap.data ?? []).where((inv) {
                  if (_filter == 'priced' && !inv.priced) return false;
                  if (_filter == 'unpriced' && inv.priced) return false;
                  if (_filter == 'verified' && !inv.verified) return false;
                  if (q.isEmpty) return true;
                  return [inv.invoiceNumber, inv.customerName, inv.driverName, inv.vehicleNumber]
                      .whereType<String>()
                      .any((s) => s.toLowerCase().contains(q));
                }).toList();

                if (rows.isEmpty) {
                  return Center(
                    child: Text('لا توجد فواتير مطابقة', style: TextStyle(color: context.mastoMutedFg)),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final inv = rows[i];
                    return MastoPanel(
                      onTap: () => _showDetails(inv),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: (inv.verified ? MastoColors.success : MastoColors.primary).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              inv.verified ? Icons.verified_rounded : Icons.receipt_long_rounded,
                              color: inv.verified ? MastoColors.success : MastoColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة' : 'بدون سعر'} · ${DateFormat('dd/MM/yyyy').format(inv.createdAt.toLocal())}',
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'طباعة A4',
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
