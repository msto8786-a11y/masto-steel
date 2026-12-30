import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;

/// كشف حساب عميل / مورّد (`Party Statement`) — يقرأ من SQLite المحلية فوراً:
/// يعرض جميع حركات وفواتير أي عميل أو مورّد مع الأوزان والإجماليات وتصدير Excel.
class PartyStatementScreen extends StatefulWidget {
  const PartyStatementScreen({super.key, required this.db, this.initialParty});
  final AppDatabase db;
  final String? initialParty;

  @override
  State<PartyStatementScreen> createState() => _PartyStatementScreenState();
}

class _PartyStatementScreenState extends State<PartyStatementScreen> {
  String _query = '';
  String? _selectedParty;
  MastoDateRange _dateRange = const MastoDateRange();

  @override
  void initState() {
    super.initState();
    _selectedParty = widget.initialParty;
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, mSnap) => StreamBuilder<List<Invoice>>(
        stream: widget.db.select(widget.db.invoices).watch(),
        builder: (_, iSnap) {
          final allMoves = (mSnap.data ?? []).where(isOperationalMovement).toList();
          final allInvoices = iSnap.data ?? [];

          // تجميع أسماء العملاء والمورّدين الفريدة
          final partySet = <String>{};
          for (final m in allMoves) {
            final p = m.partyName?.trim() ?? '';
            if (p.isNotEmpty) partySet.add(p);
          }
          for (final inv in allInvoices) {
            final p = inv.customerName.trim();
            if (p.isNotEmpty) partySet.add(p);
          }
          final q = _query.trim().toLowerCase();
          final parties = partySet.where((p) => q.isEmpty || p.toLowerCase().contains(q)).toList()..sort();

          if (_selectedParty == null) {
            return MastoAppShell(
              title: 'كشف حساب عميل / مورّد',
              subtitle: '${parties.length} جهة مسجّلة محلياً',
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        hintText: 'ابحث باسم العميل أو المورّد...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                  Expanded(
                    child: parties.isEmpty
                        ? Center(child: Text('لا توجد جهات مسجّلة بعد', style: TextStyle(color: context.mastoMutedFg)))
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                            itemCount: parties.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final name = parties[i];
                              final count = allMoves.where((m) => (m.partyName ?? '').trim() == name).length;
                              return MastoPanel(
                                onTap: () => setState(() => _selectedParty = name),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: MastoColors.primary.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.person_outline_rounded, color: MastoColors.primary),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
                                          Text('$count حركة', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.chevron_left_rounded, color: context.mastoMutedFg),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          }

          final party = _selectedParty!;
          final partyMoves = allMoves
              .where((m) => (m.partyName ?? '').trim() == party && _dateRange.contains(m.createdAt))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          final partyInvoices = allInvoices
              .where((inv) => inv.customerName.trim() == party && _dateRange.contains(inv.createdAt))
              .toList();

          final impW = partyMoves.where((m) => m.kind == 'import' && (m.returnOf ?? '').isEmpty).fold<double>(0, (s, m) => s + m.weight);
          final expW = partyMoves.where((m) => m.kind == 'export').fold<double>(0, (s, m) => s + m.weight);
          final retW = partyMoves.where((m) => (m.returnOf ?? '').isNotEmpty).fold<double>(0, (s, m) => s + m.weight);
          final invTotal = partyInvoices.where((i) => i.priced).fold<double>(0, (s, i) => s + (i.pricedTotal ?? 0));

          return MastoAppShell(
            title: party,
            subtitle: 'كشف حساب (${partyMoves.length} حركة · ${partyInvoices.length} فاتورة)',
            extraActions: [
              IconButton(
                tooltip: 'تغيير الجهة',
                onPressed: () => setState(() => _selectedParty = null),
                icon: const Icon(Icons.swap_horiz_rounded),
              ),
              IconButton(
                tooltip: 'تصدير Excel',
                onPressed: partyMoves.isEmpty
                    ? null
                    : () => MastoExcelExporter.exportAndShare(
                          fileName: 'statement_$party.xlsx',
                          sheetName: 'كشف حساب',
                          headers: ['النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'السائق', 'المركبة', 'الفاتورة', 'التاريخ'],
                          rows: partyMoves
                              .map((m) => [
                                    (m.returnOf ?? '').isNotEmpty ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر'),
                                    m.material,
                                    m.materialSpec ?? '',
                                    m.weight,
                                    m.driverName ?? '',
                                    m.vehicleNumber ?? '',
                                    m.invoiceNumber ?? '',
                                    DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal()),
                                  ])
                              .toList(),
                        ),
                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
              ),
            ],
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: MastoDateRangeBar(range: _dateRange, onChanged: (r) => setState(() => _dateRange = r)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(child: _MiniBox(label: 'وارد', value: '${fmt.format(impW)} كغ', color: MastoColors.primary)),
                      const SizedBox(width: 6),
                      Expanded(child: _MiniBox(label: 'صادر', value: '${fmt.format(expW)} كغ', color: MastoColors.accent)),
                      const SizedBox(width: 6),
                      Expanded(child: _MiniBox(label: 'مرتجع', value: '${fmt.format(retW)} كغ', color: MastoColors.returnAmber)),
                    ],
                  ),
                ),
                if (invTotal > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: MastoPanel(
                      borderColor: MastoColors.success.withValues(alpha: 0.4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('إجمالي الفواتير المسعّرة', style: TextStyle(fontWeight: FontWeight.w800)),
                          Text(fmt.format(invTotal), style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.success, fontSize: 15)),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: partyMoves.isEmpty
                      ? Center(child: Text('لا توجد حركات ضمن الفترة المحددة', style: TextStyle(color: context.mastoMutedFg)))
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                          itemCount: partyMoves.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final m = partyMoves[i];
                            final isRet = (m.returnOf ?? '').isNotEmpty;
                            final kind = isRet ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
                            final color = isRet ? MastoColors.returnAmber : (m.kind == 'import' ? MastoColors.primary : MastoColors.accent);
                            return MastoPanel(
                              onTap: () => MastoMovementDetailsSheet.show(context, m),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(6)),
                                    child: Text(kind, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${m.material} · ${m.materialSpec ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                        Text(DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal()), style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                                      ],
                                    ),
                                  ),
                                  Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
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
      ),
    );
  }
}

class _MiniBox extends StatelessWidget {
  const _MiniBox({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MastoPanel(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.mastoMutedFg)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
