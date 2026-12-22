import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/masto_theme.dart';

/// فلتر مدى تاريخي شامل باليوم المحلي (مطابق لـ `src/lib/date-range.ts` و `DateRangeFields`).
class MastoDateRange {
  const MastoDateRange({this.from, this.to});
  final DateTime? from;
  final DateTime? to;

  bool get isEmpty => from == null && to == null;

  bool contains(DateTime dt) {
    final local = dt.toLocal();
    if (from != null) {
      final start = DateTime(from!.year, from!.month, from!.day);
      if (local.isBefore(start)) return false;
    }
    if (to != null) {
      final end = DateTime(to!.year, to!.month, to!.day, 23, 59, 59, 999);
      if (local.isAfter(end)) return false;
    }
    return true;
  }
}

class MastoDateRangeBar extends StatelessWidget {
  const MastoDateRangeBar({
    super.key,
    required this.range,
    required this.onChanged,
  });

  final MastoDateRange range;
  final ValueChanged<MastoDateRange> onChanged;

  Future<void> _pick(BuildContext context, {required bool isFrom}) async {
    final initial = (isFrom ? range.from : range.to) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    onChanged(
      isFrom
          ? MastoDateRange(from: picked, to: range.to)
          : MastoDateRange(from: range.from, to: picked),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy');
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pick(context, isFrom: true),
            icon: const Icon(Icons.date_range_rounded, size: 16),
            label: Text(
              range.from == null ? 'من تاريخ' : fmt.format(range.from!),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pick(context, isFrom: false),
            icon: const Icon(Icons.event_rounded, size: 16),
            label: Text(
              range.to == null ? 'إلى تاريخ' : fmt.format(range.to!),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        if (!range.isEmpty) ...[
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'مسح التاريخ',
            onPressed: () => onChanged(const MastoDateRange()),
            icon: Icon(Icons.close_rounded, size: 18, color: context.mastoMutedFg),
          ),
        ],
      ],
    );
  }
}
