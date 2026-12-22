import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// شاشة متابعة طابور المزامنة (`SyncQueue`):
/// تعرض العمليات المعلّقة والفاشلة والمُرسَلة مع زر إعادة المحاولة ومزامنة فورية.
class SyncQueueScreen extends StatelessWidget {
  const SyncQueueScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.syncState,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;

  Future<void> _retryOne(SyncQueueData item) async {
    await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
      SyncQueueCompanion(
        status: const Value('pending'),
        retryCount: const Value(0),
        lastError: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await syncEngine.syncNow();
  }

  Future<void> _retryAllFailed() async {
    await (db.update(db.syncQueue)..where((t) => t.status.equals('failed'))).write(
      SyncQueueCompanion(
        status: const Value('pending'),
        retryCount: const Value(0),
        lastError: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await syncEngine.syncNow();
  }

  Future<void> _clearSynced() async {
    await (db.delete(db.syncQueue)..where((t) => t.status.equals('synced'))).go();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM HH:mm:ss');
    return MastoAppShell(
      title: 'طابور المزامنة',
      subtitle: 'متابعة العمليات المعلّقة وحالة الإرسال للسيرفر',
      extraActions: [
        IconButton(
          tooltip: 'مزامنة الآن',
          onPressed: () => syncEngine.syncNow(),
          icon: const Icon(Icons.sync_rounded, color: MastoColors.primary),
        ),
        IconButton(
          tooltip: 'مسح المكتملة',
          onPressed: _clearSynced,
          icon: const Icon(Icons.cleaning_services_outlined, size: 20),
        ),
      ],
      body: StreamBuilder<List<SyncQueueData>>(
        stream: (db.select(db.syncQueue)
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .watch(),
        builder: (_, snap) {
          final items = snap.data ?? [];
          final pendingCount = items.where((i) => i.status == 'pending' || i.status == 'syncing').length;
          final failedCount = items.where((i) => i.status == 'failed').length;
          final syncedCount = items.where((i) => i.status == 'synced').length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(child: _CountBox(label: 'معلّقة', value: pendingCount, color: MastoColors.accent)),
                    const SizedBox(width: 8),
                    Expanded(child: _CountBox(label: 'فاشلة', value: failedCount, color: MastoColors.danger)),
                    const SizedBox(width: 8),
                    Expanded(child: _CountBox(label: 'مكتملة', value: syncedCount, color: MastoColors.success)),
                  ],
                ),
              ),
              if (failedCount > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: ElevatedButton.icon(
                    onPressed: _retryAllFailed,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text('إعادة محاولة الكل ($failedCount)'),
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
                            'failed' => ('فشل (${it.retryCount})', MastoColors.danger),
                            'syncing' => ('جاري الإرسال', MastoColors.primary),
                            _ => ('معلّق', MastoColors.accent),
                          };
                          return MastoPanel(
                            padding: const EdgeInsets.all(12),
                            child: Row(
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
                                        it.rpcName ?? it.entityType,
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                      ),
                                      Text(
                                        fmt.format(it.updatedAt.toLocal()),
                                        style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                      ),
                                      if (it.lastError != null && it.lastError!.isNotEmpty)
                                        Text(
                                          it.lastError!,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 11, color: MastoColors.danger),
                                        ),
                                    ],
                                  ),
                                ),
                                if (it.status == 'failed' || it.status == 'pending')
                                  IconButton(
                                    tooltip: 'إعادة الإرسال',
                                    onPressed: () => _retryOne(it),
                                    icon: const Icon(Icons.refresh_rounded, color: MastoColors.primary),
                                  ),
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
