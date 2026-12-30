import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// شاشة متابعة طابور المزامنة (`SyncQueue`):
/// - تعرض العمليات حسب ترتيبها الزمني مع حالات واضحة:
///   (معلّق / مؤجّل / يحتاج مراجعة / فشل / جاري الإرسال / مكتمل).
/// - زر «إعادة محاولة» يحدّث الحالة من السيرفر أولاً ثم يعيد التحقق والإرسال.
/// - زر «إلغاء وحذف» ينظّف العملية من الطابور ويتراجع عن السجل المحلي غير المتزامن.
class SyncQueueScreen extends StatefulWidget {
  const SyncQueueScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.syncState,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;

  @override
  State<SyncQueueScreen> createState() => _SyncQueueScreenState();
}

class _SyncQueueScreenState extends State<SyncQueueScreen> {
  bool _busy = false;

  Future<void> _retryOne(SyncQueueData item) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.syncEngine.retryItem(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الحالة من السيرفر وإعادة محاولة الإرسال')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retryAll() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.syncEngine.retryFailed();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الحالة من السيرفر وإعادة فحص وإرسال الطابور')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelOne(SyncQueueData item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء وحذف العملية؟'),
        content: Text(
          'سيتم إلغاء العملية (${item.rpcName ?? item.entityType}) من الطابور وحذف السجل المحلي غير المتزامن المرتبط بها.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MastoColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إلغاء وحذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.syncEngine.cancelQueueItem(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إلغاء العملية وتنظيف السجل المحلي'), backgroundColor: MastoColors.success),
        );
      }
    }
  }

  Future<void> _clearSynced() async {
    await (widget.db.delete(widget.db.syncQueue)..where((t) => t.status.equals('synced'))).go();
  }

  static String _labelForEntity(SyncQueueData it) {
    return switch (it.entityType) {
      'movements' => 'حركة مخزون (movements)',
      'customer_coil' => 'استلام أمانة تفريد',
      'customer_coil_action' => 'إجراء أمانة (customer_coil_action)',
      'rolling_job' => 'عملية درفلة (commit_rolling)',
      'return' => 'مرتجع (record_return)',
      'invoice_from_exports' => 'إنشاء فاتورة',
      'attachment_batch' => 'مرفقات وارد',
      _ => it.rpcName ?? it.entityType,
    };
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM HH:mm:ss');
    return MastoAppShell(
      title: 'طابور المزامنة',
      subtitle: 'تنفيذ متسلسل مع تحقق مسبق ومنع الفشل المتكرر',
      extraActions: [
        IconButton(
          tooltip: 'مزامنة الآن',
          onPressed: _busy ? null : () => widget.syncEngine.syncNow(force: true),
          icon: const Icon(Icons.sync_rounded, color: MastoColors.primary),
        ),
        IconButton(
          tooltip: 'مسح المكتملة',
          onPressed: _clearSynced,
          icon: const Icon(Icons.cleaning_services_outlined, size: 20),
        ),
      ],
      body: StreamBuilder<List<SyncQueueData>>(
        stream: (widget.db.select(widget.db.syncQueue)
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt), (t) => OrderingTerm.asc(t.id)]))
            .watch(),
        builder: (_, snap) {
          final items = snap.data ?? [];
          final pendingCount = items.where((i) => i.status == 'pending' || i.status == 'syncing' || i.status == 'blocked').length;
          final issueCount = items.where((i) => i.status == 'failed' || i.status == 'needs_review').length;
          final syncedCount = items.where((i) => i.status == 'synced').length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(child: _CountBox(label: 'معلّقة / مؤجّلة', value: pendingCount, color: MastoColors.accent)),
                    const SizedBox(width: 8),
                    Expanded(child: _CountBox(label: 'مراجعة / فشل', value: issueCount, color: MastoColors.danger)),
                    const SizedBox(width: 8),
                    Expanded(child: _CountBox(label: 'مكتملة', value: syncedCount, color: MastoColors.success)),
                  ],
                ),
              ),
              if (issueCount > 0 || items.any((i) => i.status == 'blocked'))
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : _retryAll,
                    icon: _busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh_rounded),
                    label: Text('تحديث من السيرفر وإعادة المحاولة (${issueCount + items.where((i) => i.status == 'blocked').length})'),
                  ),
                ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text('لا توجد عمليات في طابور المزامنة', style: TextStyle(color: context.mastoMutedFg)),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final it = items[i];
                          final (badge, color) = switch (it.status) {
                            'synced' => ('تم الإرسال', MastoColors.success),
                            'needs_review' => ('يحتاج مراجعة', MastoColors.returnAmber),
                            'blocked' => ('مؤجّل', MastoColors.accent),
                            'failed' => ('فشل (${it.retryCount})', MastoColors.danger),
                            'syncing' => ('جاري الإرسال', MastoColors.primary),
                            _ => ('معلّق', MastoColors.accent),
                          };
                          return MastoPanel(
                            padding: const EdgeInsets.all(12),
                            borderColor: it.status == 'needs_review'
                                ? MastoColors.returnAmber.withValues(alpha: 0.6)
                                : (it.status == 'failed' ? MastoColors.danger.withValues(alpha: 0.5) : null),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(badge, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _labelForEntity(it),
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                      ),
                                      Text(
                                        'الترتيب: #${i + 1} · ${fmt.format(it.createdAt.toLocal())}',
                                        style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                      ),
                                      if (it.lastError != null && it.lastError!.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 3),
                                          child: Text(
                                            it.lastError!,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: it.status == 'blocked' ? MastoColors.accent : MastoColors.danger,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (it.status != 'synced' && it.status != 'syncing') ...[
                                  IconButton(
                                    tooltip: 'تحديث من السيرفر وإعادة المحاولة',
                                    onPressed: _busy ? null : () => _retryOne(it),
                                    icon: const Icon(Icons.refresh_rounded, color: MastoColors.primary, size: 20),
                                  ),
                                  IconButton(
                                    tooltip: 'إلغاء وحذف',
                                    onPressed: _busy ? null : () => _cancelOne(it),
                                    icon: const Icon(Icons.delete_outline_rounded, color: MastoColors.danger, size: 20),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CountBox extends StatelessWidget {
  const _CountBox({required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MastoPanel(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Text('$value', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
          Text(label, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
        ],
      ),
    );
  }
}
