import 'dart:async';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../data/local/app_database.dart';
import '../catalog/steel_catalog.dart';
import '../inventory/movement_log.dart';

/// خدمة إشعارات الهاتف الأصلية (Android NotificationManager عبر MethodChannel).
/// آمنة تماماً في بيئات الاختبار والمنصات التي لا تدعم القناة (تتجاهل MissingPluginException بأمان).
class MastoNotificationService {
  MastoNotificationService({this.onNotifyOverride});

  static const _channel = MethodChannel('com.mastosteel.app/notifications');

  /// دالة اختبارية اختيارية لالتقاط الإشعارات في الاختبارات الآلية.
  final void Function(String title, String body)? onNotifyOverride;

  int _nextId = 1000;

  Future<void> requestPermission() async {
    if (onNotifyOverride != null) return;
    try {
      await _channel.invokeMethod<bool>('requestPermission');
    } catch (_) {
      // تجاهل على المنصات غير الداعمة أو أثناء الاختبارات
    }
  }

  Future<void> show({required String title, required String body}) async {
    if (onNotifyOverride != null) {
      onNotifyOverride!(title, body);
      return;
    }
    try {
      _nextId = (_nextId + 1) % 100000;
      await _channel.invokeMethod<bool>('showNotification', {
        'id': _nextId,
        'title': title,
        'body': body,
      });
    } catch (_) {
      // تجاهل على المنصات غير الداعمة
    }
  }
}

/// مراقب حي لقاعدة البيانات المحلية يرسل إشعارات فورية على هاتف المدير والمحاسب
/// فور وصول أي فاتورة غير مسعّرة، وارد بانتظار التسعير، أو عملية جديدة بانتظار تدقيق المحاسب.
class MastoRoleAlertWatcher {
  MastoRoleAlertWatcher({
    required this.db,
    required this.notifications,
  });

  final AppDatabase db;
  final MastoNotificationService notifications;
  final _fmt = NumberFormat('#,##0.##');

  final List<StreamSubscription<dynamic>> _subs = [];
  String? _activeRole;
  String? _scopedWarehouseId;

  // حالات التمهيد حتى لا نرسل إشعارات قديمة لحظة تسجيل الدخول
  bool _seededInvoices = false;
  bool _seededMovements = false;
  bool _seededPurchases = false;
  bool _seededBatches = false;
  bool _seededCoils = false;

  final Set<String> _seenUnpricedInvoices = {};
  final Set<String> _seenUnpricedImports = {};
  final Set<String> _seenAccMovements = {};
  final Set<String> _seenAccInvoices = {};
  final Set<String> _seenAccBatches = {};
  final Set<String> _seenAccPurchases = {};
  final Set<String> _seenAccCoils = {};

  Map<String, ImportPurchasePrice> _latestPriceMap = {};

  bool _matchesWarehouse(String? whId) {
    final scope = _scopedWarehouseId;
    if (scope == null || scope.isEmpty) return true;
    return whId == scope;
  }

  /// بدء المراقبة للدور النشط (manager / admin / accountant).
  Future<void> start({required String role, String? warehouseId}) async {
    await stop();
    final cleanRole = role.trim().toLowerCase();
    if (cleanRole != 'manager' && cleanRole != 'admin' && cleanRole != 'accountant') {
      return;
    }
    _activeRole = cleanRole;
    final cleanWh = warehouseId?.trim();
    _scopedWarehouseId = (cleanRole == 'admin' || cleanWh == null || cleanWh.isEmpty) ? null : cleanWh;

    await notifications.requestPermission();

    if (cleanRole == 'manager' || cleanRole == 'admin') {
      _watchManagerAlerts();
    } else if (cleanRole == 'accountant') {
      _watchAccountantAlerts();
    }
  }

  void _watchManagerAlerts() {
    // 1) الفواتير غير المسعّرة للمدير
    _subs.add(
      db.select(db.invoices).watch().listen((rows) {
        final unpriced = rows.where((inv) => !inv.priced && _matchesWarehouse(inv.warehouseId)).toList();
        if (!_seededInvoices) {
          _seenUnpricedInvoices.addAll(unpriced.map((e) => e.id));
          _seededInvoices = true;
          return;
        }
        final fresh = unpriced.where((inv) => _seenUnpricedInvoices.add(inv.id)).toList();
        if (fresh.isEmpty) return;
        if (fresh.length == 1) {
          final inv = fresh.first;
          unawaited(notifications.show(
            title: 'فاتورة جديدة بانتظار التسعير',
            body: '${inv.invoiceNumber ?? 'مذكرة'} · ${inv.customerName} (${_fmt.format(inv.total)} كغ)',
          ));
        } else {
          unawaited(notifications.show(
            title: '${fresh.length} فواتير جديدة بانتظار التسعير',
            body: 'اضغط لفتح واجهة تسعير الفواتير في تطبيق مسطو ستيل',
          ));
        }
      }),
    );

    // 2) تسعير البضاعة (الواردات التشغيلية غير المسعّرة)
    _subs.add(
      db.select(db.importPurchasePrices).watch().listen((prices) {
        _latestPriceMap = {for (final p in prices) p.movementId: p};
      }),
    );

    _subs.add(
      db.select(db.movements).watch().listen((rows) {
        final unpricedImports = rows
            .where((m) =>
                m.kind == 'import' &&
                m.ownership == 'owned' &&
                _matchesWarehouse(m.warehouseId) &&
                (m.rollingJobId ?? '').isEmpty &&
                (m.returnOf ?? '').isEmpty &&
                (m.transferId ?? '').isEmpty &&
                !isScrapMovement(m) &&
                !_latestPriceMap.containsKey(m.id))
            .toList();
        if (!_seededMovements) {
          _seenUnpricedImports.addAll(unpricedImports.map((e) => e.id));
          _seededMovements = true;
          return;
        }
        final fresh = unpricedImports.where((m) => _seenUnpricedImports.add(m.id)).toList();
        if (fresh.isEmpty) return;
        if (fresh.length == 1) {
          final m = fresh.first;
          final label = SteelCatalog.shortMaterialTitle(m.material, m.materialSpec, stockClass: m.stockClass);
          unawaited(notifications.show(
            title: 'وارد جديد بانتظار تسعير البضاعة',
            body: '$label · ${_fmt.format(m.weight)} كغ${(m.partyName ?? '').isNotEmpty ? ' — ${m.partyName}' : ''}',
          ));
        } else {
          unawaited(notifications.show(
            title: '${fresh.length} واردات جديدة بانتظار تسعير البضاعة',
            body: 'توجد واردات جديدة جاهزة لتحديد سعر الشراء',
          ));
        }
      }),
    );
  }

  void _watchAccountantAlerts() {
    // 1) الحركات اليومية والمرتجعات الجديدة بانتظار التشييك
    _subs.add(
      db.select(db.movements).watch().listen((rows) {
        final pending = rows
            .where((m) =>
                !m.verified &&
                m.ownership == 'owned' &&
                _matchesWarehouse(m.warehouseId) &&
                isOperationalMovement(m))
            .toList();
        if (!_seededMovements) {
          _seenAccMovements.addAll(pending.map((e) => e.id));
          _seededMovements = true;
          return;
        }
        final fresh = pending.where((m) => _seenAccMovements.add(m.id)).toList();
        if (fresh.isEmpty) return;
        if (fresh.length == 1) {
          final m = fresh.first;
          final isRet = (m.returnOf ?? '').isNotEmpty;
          final kindLabel = isRet ? 'مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
          final label = SteelCatalog.shortMaterialTitle(m.material, m.materialSpec, stockClass: m.stockClass);
          unawaited(notifications.show(
            title: 'حركة $kindLabel جديدة للتدقيق',
            body: '$label · ${_fmt.format(m.weight)} كغ${(m.partyName ?? '').isNotEmpty ? ' — ${m.partyName}' : ''}',
          ));
        } else {
          unawaited(notifications.show(
            title: '${fresh.length} حركات جديدة بانتظار التشييك',
            body: 'توجد حركات وارد/صادر جديدة في واجهة المحاسب',
          ));
        }
      }),
    );

    // 2) الفواتير المسعّرة الجديدة بانتظار تأكيد المحاسب
    _subs.add(
      db.select(db.invoices).watch().listen((rows) {
        final pending = rows
            .where((inv) => inv.priced && !inv.verified && _matchesWarehouse(inv.warehouseId))
            .toList();
        if (!_seededInvoices) {
          _seenAccInvoices.addAll(pending.map((e) => e.id));
          _seededInvoices = true;
          return;
        }
        final fresh = pending.where((inv) => _seenAccInvoices.add(inv.id)).toList();
        if (fresh.isEmpty) return;
        if (fresh.length == 1) {
          final inv = fresh.first;
          unawaited(notifications.show(
            title: 'فاتورة مسعّرة بانتظار التأكيد',
            body: '${inv.invoiceNumber ?? 'فاتورة'} · ${inv.customerName} (${_fmt.format(inv.pricedTotal ?? 0)})',
          ));
        } else {
          unawaited(notifications.show(
            title: '${fresh.length} فواتير مسعّرة بانتظار التأكيد',
            body: 'اضغط لمراجعة وتأكيد الفواتير المسعّرة',
          ));
        }
      }),
    );

    // 3) دفعات مرفقات المركبات الجديدة للمراجعة
    _subs.add(
      db.select(db.importAttachmentBatches).watch().listen((rows) {
        final pending = rows.where((b) => !b.reviewed && _matchesWarehouse(b.warehouseId)).toList();
        if (!_seededBatches) {
          _seenAccBatches.addAll(pending.map((e) => e.id));
          _seededBatches = true;
          return;
        }
        final fresh = pending.where((b) => _seenAccBatches.add(b.id)).toList();
        if (fresh.isEmpty) return;
        if (fresh.length == 1) {
          final b = fresh.first;
          unawaited(notifications.show(
            title: 'تقرير مركبة / مرفقات جديدة للمراجعة',
            body: 'مركبة ${b.vehicleNumber.isEmpty ? '—' : b.vehicleNumber} · ${_fmt.format(b.totalWeight)} كغ',
          ));
        } else {
          unawaited(notifications.show(
            title: '${fresh.length} دفعات مرفقات جديدة للمراجعة',
            body: 'توجد صور ومرفقات مركبات جديدة بانتظار المراجعة',
          ));
        }
      }),
    );

    // 4) أسعار شراء جديدة بانتظار تأكيد المحاسب
    _subs.add(
      db.select(db.importPurchasePrices).watch().listen((rows) {
        final pending = rows.where((p) => !p.verified).toList();
        if (!_seededPurchases) {
          _seenAccPurchases.addAll(pending.map((e) => e.id));
          _seededPurchases = true;
          return;
        }
        final fresh = pending.where((p) => _seenAccPurchases.add(p.id)).toList();
        if (fresh.isEmpty) return;
        if (fresh.length == 1) {
          final p = fresh.first;
          unawaited(notifications.show(
            title: 'سعر شراء جديد بانتظار التأكيد',
            body: '${_fmt.format(p.unitPrice)} / طن · الإجمالي ${_fmt.format(p.totalCost)}',
          ));
        } else {
          unawaited(notifications.show(
            title: '${fresh.length} أسعار شراء جديدة للتأكيد',
            body: 'توجد أسعار شراء مسعّرة بانتظار تأكيد المحاسب',
          ));
        }
      }),
    );

    // 5) أمانات تفريد للغير بانتظار المتابعة
    _subs.add(
      db.select(db.customerCoilOrders).watch().listen((rows) {
        final pending = rows.where((c) => c.verifiedAt == null && _matchesWarehouse(c.warehouseId)).toList();
        if (!_seededCoils) {
          _seenAccCoils.addAll(pending.map((e) => '${e.id}:${e.status}'));
          _seededCoils = true;
          return;
        }
        final fresh = pending.where((c) => _seenAccCoils.add('${c.id}:${c.status}')).toList();
        if (fresh.isEmpty) return;
        if (fresh.length == 1) {
          final c = fresh.first;
          unawaited(notifications.show(
            title: 'أمانة تفريد للمتابعة',
            body: '${c.ownerName} · ${_fmt.format(c.weight)} كغ',
          ));
        } else {
          unawaited(notifications.show(
            title: '${fresh.length} أمانات تفريد جديدة للمتابعة',
            body: 'توجد تحديثات على أمانات التفريد بانتظار متابعة المحاسب',
          ));
        }
      }),
    );
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _activeRole = null;
    _scopedWarehouseId = null;
    _seededInvoices = false;
    _seededMovements = false;
    _seededPurchases = false;
    _seededBatches = false;
    _seededCoils = false;
    _seenUnpricedInvoices.clear();
    _seenUnpricedImports.clear();
    _seenAccMovements.clear();
    _seenAccInvoices.clear();
    _seenAccBatches.clear();
    _seenAccPurchases.clear();
    _seenAccCoils.clear();
    _latestPriceMap = {};
  }

  String? get activeRole => _activeRole;
}
