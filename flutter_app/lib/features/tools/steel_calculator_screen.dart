import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_animations.dart';
import '../../core/widgets/masto_shell.dart';

/// حاسبة وزن الحديد المدمجة (كثافة الحديد 7.85 غ/سم³):
/// - لوح / رول حديد
/// - بروفيل مربع / مستطيل
/// - بوري / أنبوب دائري
/// - قضيب دائري مصمت
class SteelCalculatorScreen extends StatefulWidget {
  const SteelCalculatorScreen({super.key});

  @override
  State<SteelCalculatorScreen> createState() => _SteelCalculatorScreenState();
}

class _SteelCalculatorScreenState extends State<SteelCalculatorScreen> {
  String _mode = 'sheet'; // sheet | profile | pipe | bar
  final _tCtrl = TextEditingController(text: '2');
  final _wCtrl = TextEditingController(text: '1000');
  final _hCtrl = TextEditingController(text: '40');
  final _lCtrl = TextEditingController(text: '2');
  final _qtyCtrl = TextEditingController(text: '1');

  @override
  void dispose() {
    _tCtrl.dispose();
    _wCtrl.dispose();
    _hCtrl.dispose();
    _lCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  double _val(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  double get _unitWeightKg {
    final t = _val(_tCtrl); // mm
    final w = _val(_wCtrl); // mm
    final h = _val(_hCtrl); // mm
    final l = _val(_lCtrl); // m
    if (l <= 0) return 0;

    return switch (_mode) {
      // لوح / رول: سماكة(مم) × عرض(مم) × طول(م) × 7.85 / 1000
      'sheet' => (t > 0 && w > 0) ? (t * w * l * 7.85) / 1000.0 : 0,
      // بروفيل: محيط خارجي تقريبي ((w + h) * 2 - 4*t) * t * 0.00785 * l
      'profile' => (t > 0 && w > 0 && h > 0) ? (((w + h) * 2 - 4 * t).clamp(0, 1e9) * t * 0.00785 * l) : 0,
      // بوري دائري: (القطر الخارجي - السماكة) × السماكة × 0.02466 × الطول
      'pipe' => (t > 0 && w > t) ? ((w - t) * t * 0.02466 * l) : 0,
      // قضيب دائري مصمت: القطر² × 0.00617 × الطول
      'bar' => (w > 0) ? (w * w * 0.00617 * l) : 0,
      _ => 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final qty = (_val(_qtyCtrl) <= 0) ? 1.0 : _val(_qtyCtrl);
    final unitKg = _unitWeightKg;
    final totalKg = unitKg * qty;
    final fmt = NumberFormat('#,##0.##');

    return MastoAppShell(
      title: 'حاسبة وزن الحديد',
      subtitle: 'حساب الوزن النظري ومقارنته بالقبان (7.85)',
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (k, l) in [
                  ('sheet', 'لوح / رول'),
                  ('profile', 'بروفيل'),
                  ('pipe', 'بوري دائري'),
                  ('bar', 'قضيب مصمت'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(l),
                      selected: _mode == k,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _mode = k;
                          if (k == 'sheet') {
                            _tCtrl.text = '2';
                            _wCtrl.text = '1000';
                            _lCtrl.text = '2';
                          } else if (k == 'profile') {
                            _tCtrl.text = '2';
                            _wCtrl.text = '40';
                            _hCtrl.text = '40';
                            _lCtrl.text = '6';
                          } else if (k == 'pipe') {
                            _tCtrl.text = '2';
                            _wCtrl.text = '48';
                            _lCtrl.text = '6';
                          } else {
                            _wCtrl.text = '16';
                            _lCtrl.text = '6';
                          }
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MastoPanel(
            child: Column(
              children: [
                if (_mode != 'bar') ...[
                  TextField(
                    controller: _tCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'السماكة (مم)'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: _wCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: switch (_mode) {
                      'sheet' => 'العرض (مم)',
                      'profile' => 'العرض (مم)',
                      'pipe' => 'القطر الخارجي (مم)',
                      _ => 'قطر القضيب (مم)',
                    },
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (_mode == 'profile') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _hCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'الارتفاع (مم)'),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _lCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'الطول (متر)'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'العدد'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          MastoPanel(
            borderColor: MastoColors.primary.withValues(alpha: 0.5),
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Text('الوزن الإجمالي النظري', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                const SizedBox(height: 4),
                MastoAnimatedNumber(
                  value: totalKg,
                  formatter: (v) => '${fmt.format(v)} كغ',
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: MastoColors.primary),
                ),
                const SizedBox(height: 4),
                Text(
                  '${fmt.format(totalKg / 1000)} طن  ·  وزن القطعة الواحدة: ${fmt.format(unitKg)} كغ',
                  style: TextStyle(fontSize: 12, color: context.mastoMutedFg, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: totalKg <= 0
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: totalKg.toStringAsFixed(2)));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم نسخ الوزن الإجمالي'), duration: Duration(seconds: 1)),
                          );
                        },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('نسخ الوزن'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
