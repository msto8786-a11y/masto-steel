import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;

/// شاشة إدارة ومسح بطاقات QR (مطابقة لـ `src/routes/_authenticated/qr.tsx`).
class QrScreen extends StatefulWidget {
  const QrScreen({super.key, required this.db});
  final AppDatabase db;

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final _searchCtrl = TextEditingController();
  bool _scanning = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'إدارة ومسح QR',
      subtitle: 'بحث فوري ومسح بالكاميرا',
      extraActions: [
        IconButton(
          tooltip: _scanning ? 'إغلاق الكاميرا' : 'مسح QR بالكاميرا',
          icon: Icon(_scanning ? Icons.close_rounded : Icons.qr_code_scanner_rounded, color: MastoColors.primary),
          onPressed: () => setState(() => _scanning = !_scanning),
        ),
      ],
      body: Column(
        children: [
          if (_scanning)
            SizedBox(
              height: 220,
              child: MobileScanner(
                onDetect: (capture) {
                  final code = capture.barcodes.firstOrNull?.rawValue;
                  if (code != null && code.isNotEmpty) {
                    setState(() {
                      _query = code;
                      _searchCtrl.text = code;
                      _scanning = false;
                    });
                  }
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث برمز QR أو اسم المادة أو المورّد...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner_rounded, color: MastoColors.primary),
                  onPressed: () => setState(() => _scanning = !_scanning),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Movement>>(
              stream: widget.db.select(widget.db.movements).watch(),
              builder: (_, snap) {
                final q = _query.trim().toLowerCase();
                final rows = (snap.data ?? []).where((m) {
                  if (m.qrCode == null || m.qrCode!.isEmpty) return false;
                  if (q.isEmpty) return true;
                  return [m.qrCode, m.material, m.partyName, m.driverName, m.vehicleNumber]
                      .whereType<String>()
                      .any((v) => v.toLowerCase().contains(q));
                }).toList();

                if (rows.isEmpty) {
                  return Center(
                    child: Text('لا توجد بطاقات QR مطابقة', style: TextStyle(color: context.mastoMutedFg)),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = rows[i];
                    return MastoPanel(
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: MastoColors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.qr_code_2_rounded, color: MastoColors.primary, size: 26),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.qrCode ?? '', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                Text('${m.material} · ${m.materialSpec ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text('${m.partyName ?? '—'} · ${DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal())}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                              ],
                            ),
                          ),
                          Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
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
