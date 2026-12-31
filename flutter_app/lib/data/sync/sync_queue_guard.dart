import 'package:intl/intl.dart';
import '../../core/inventory/coil_stock.dart';
import '../../core/inventory/inventory_math.dart';
import '../local/app_database.dart';

/// استثناء تحقق واضح للمستخدم يُرمى قبل إدراج عملية غير صالحة في طابور المزامنة.
class SyncValidationException implements Exception {
  const SyncValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// نتيجة فحص عملية في طابور المزامنة قبل إدراجها أو قبل إرسالها للسيرفر.
class SyncCheckResult {
  const SyncCheckResult.ok()
      : ok = true,
        isBlocked = false,
        message = null;

  const SyncCheckResult.invalid(this.message)
      : ok = false,
        isBlocked = false;

  const SyncCheckResult.blocked(this.message)
      : ok = false,
        isBlocked = true;

  final bool ok;
  final bool isBlocked;
  final String? message;
}

/// حارس طابور المزامنة:
/// 1) يستخرج مفاتيح الاعتمادية لمنع الفشل المتسلسل عند وجود عملية معلّقة أو فاشلة سابقة.
/// 2) يتحقق مسبقاً من الرصيد المتوفر (باستخدام InventoryMath) ومن حالة الأمانة قبل الإدراج وقبل الإرسال.
class SyncQueueGuard {
  SyncQueueGuard._();

  static final _numFmt = NumberFormat('#,##0.##');

  static String _stockKey(String? whId, String material, String? spec, String stockClass) {
    final wh = (whId ?? '').trim();
    return 'stock:$wh|${InventoryMath.bucketKey(material, spec, stockClass)}';
  }

  static String _coilKey(String orderId) => 'coil:${orderId.trim()}';
  static String _movementKey(String movId) => 'movement:${movId.trim()}';

  /// المفاتيح التي تعتمد عليها هذه العملية (إذا كان أي منها معلّقاً/فاشلاً، تُؤجَّل هذه العملية).
  static Set<String> dependencyKeys(String entityType, String id, Map<String, dynamic> payload) {
    switch (entityType) {
      case 'movements':
        final kind = payload['kind']?.toString() ?? '';
        final wh = payload['warehouse_id']?.toString() ?? '';
        final mat = payload['material']?.toString() ?? '';
        final spec = payload['material_spec']?.toString();
        final cls = payload['stock_class']?.toString() ?? 'standard';
        final keys = <String>{
          _stockKey(wh, mat, spec, cls),
        };
        if (kind == 'export' && cls == 'sheets') {
          // صادر الألواح قد يعتمد على عملية درفلة سابقة في نفس المستودع
          keys.add('rolling_wh:$wh');
        }
        return keys;
      case 'rolling_job':
        final src = payload['p_source']?.toString() ?? '';
        return {if (src.isNotEmpty) _movementKey(src)};
      case 'return':
        final src = payload['p_source']?.toString() ?? '';
        return {if (src.isNotEmpty) _movementKey(src)};
      case 'invoice_from_exports':
      case 'attachment_batch':
        final ids = (payload['p_ids'] as List?)?.map((e) => e.toString()).where((s) => s.isNotEmpty) ?? const [];
        return ids.map(_movementKey).toSet();
      case 'customer_coil_action':
        final data = payload['_data'];
        if (data is Map && data['id'] != null) {
          return {_coilKey(data['id'].toString())};
        }
        return const {};
      default:
        return const {};
    }
  }

  /// المفاتيح التي تُنتجها أو تعدّلها هذه العملية (تُضاف لقائمة الحجب إذا كانت العملية معلّقة أو فاشلة).
  static Set<String> producedKeys(String entityType, String id, Map<String, dynamic> payload) {
    switch (entityType) {
      case 'movements':
        final wh = payload['warehouse_id']?.toString() ?? '';
        final mat = payload['material']?.toString() ?? '';
        final spec = payload['material_spec']?.toString();
        final cls = payload['stock_class']?.toString() ?? 'standard';
        return {
          _movementKey(id),
          _stockKey(wh, mat, spec, cls),
        };
      case 'rolling_job':
        final src = payload['p_source']?.toString() ?? '';
        final wh = payload['warehouse_id']?.toString() ?? '';
        return {
          if (src.isNotEmpty) _movementKey(src),
          if (wh.isNotEmpty) 'rolling_wh:$wh',
        };
      case 'return':
        final src = payload['p_source']?.toString() ?? '';
        return {
          _movementKey(id),
          if (src.isNotEmpty) _movementKey(src),
        };
      case 'customer_coil':
        return {_coilKey(id)};
      case 'customer_coil_action':
        final data = payload['_data'];
        if (data is Map && data['id'] != null) {
          return {_coilKey(data['id'].toString())};
        }
        return const {};
      default:
        return const {};
    }
  }

  /// رسالة تأجيل واضحة للمستخدم حسب نوع العملية التابعة.
  static String deferMessageFor(String entityType) => switch (entityType) {
        'customer_coil_action' => 'مؤجّل: بانتظار إتمام عملية سابقة على نفس الأمانة',
        'movements' => 'مؤجّل: بانتظار إتمام حركة مخزون سابقة',
        'rolling_job' => 'مؤجّل: بانتظار إتمام حركة الرول المصدر أولاً',
        'return' => 'مؤجّل: بانتظار مزامنة الصادر الأصلي أولاً',
        'invoice_from_exports' => 'مؤجّل: بانتظار مزامنة الصادرات المرتبطة بالفاتورة',
        'attachment_batch' => 'مؤجّل: بانتظار مزامنة الواردات المرتبطة بالمرفقات',
        _ => 'مؤجّل: بانتظار إتمام عملية سابقة معتمد عليها',
      };

  /// هل العملية تُعتبر تابعة يجب تأجيلها عند وجود خطأ/تعليق سابق في نفس النطاق؟
  static bool hasBlockedDependency(
    String entityType,
    String id,
    Map<String, dynamic> payload,
    Set<String> blockedKeys,
  ) {
    final deps = dependencyKeys(entityType, id, payload);
    return deps.any(blockedKeys.contains);
  }

  /// التحقق من توفر رصيد صادر قبل الإدراج أو قبل الإرسال للسيرفر.
  static Future<SyncCheckResult> validateExportStock(
    AppDatabase db, {
    required String warehouseId,
    required String material,
    required String? materialSpec,
    required String stockClass,
    required double weight,
    String? sourceMovementId,
    String? excludeMovementId,
    Set<String> excludeQueueIds = const {},
  }) async {
    if (weight <= 0) {
      return const SyncCheckResult.invalid('الوزن يجب أن يكون أكبر من 0');
    }
    final all = await db.select(db.movements).get();
    final filtered = all.where((m) {
      if (excludeMovementId != null && m.id == excludeMovementId) return false;
      if (excludeQueueIds.contains(m.id)) return false;
      return true;
    }).toList();

    // إذا كان الصادر مرتبطاً برولة محددة، نتحقق أولاً من المتبقي الفعلي على هذه الرولة
    if (sourceMovementId != null && sourceMovementId.trim().isNotEmpty) {
      final liveCoils = CoilStock.liveCoils(
        filtered,
        filtered,
        warehouseId: warehouseId.isEmpty ? null : warehouseId,
      );
      final target = liveCoils.where((c) => c.movement.id == sourceMovementId.trim()).firstOrNull;
      if (target == null) {
        return const SyncCheckResult.invalid('الرولة المختارة غير متوفرة أو تم استنفاد وزنها بالكامل');
      }
      if (weight > target.remaining + 0.001) {
        return SyncCheckResult.invalid(
          'الوزن أكبر من المتبقي على الرولة (${_numFmt.format(target.remaining)} كغ)',
        );
      }
      return const SyncCheckResult.ok();
    }

    final buckets = InventoryMath.availableExportStock(
      filtered,
      warehouseId: warehouseId.isEmpty ? null : warehouseId,
    );
    final wantedKey = InventoryMath.bucketKey(material, materialSpec, stockClass);
    double available = 0;
    for (final b in buckets) {
      if (b.key == wantedKey) {
        available = b.balance;
        break;
      }
    }

    if (weight > available + 0.001) {
      return SyncCheckResult.invalid(
        'الوزن أكبر من الرصيد الحالي (المتوفر: ${_numFmt.format(available)} كغ)',
      );
    }
    return const SyncCheckResult.ok();
  }

  /// التحقق من توفر الأمانة وصلاحية الانتقال المطلوب (`flatten` / `deliver` / `release`).
  static Future<SyncCheckResult> validateCustomerCoilAction(
    AppDatabase db, {
    required String action,
    required String orderId,
    required bool isBeforeEnqueue,
  }) async {
    if (orderId.trim().isEmpty) {
      return const SyncCheckResult.invalid('الأمانة غير متاحة');
    }
    final order = await (db.select(db.customerCoilOrders)..where((t) => t.id.equals(orderId))).getSingleOrNull();
    if (order == null) {
      return const SyncCheckResult.invalid('الأمانة غير متاحة');
    }

    String statusAr(String s) => switch (s) {
          'received' => 'مستلمة',
          'ready' => 'مفردة',
          'delivered' => 'تم الإخراج',
          _ => s,
        };

    // قبل الإدراج: الحالة المحلية تمثل الحالة الحالية الحقيقية قبل التعديل المتفائل
    // قبل الإرسال: إذا كانت الأمانة مزامَنة من السيرفر فحالتها تمثل الحقيقة السيرفرية؛
    // أما إذا كانت pending محلياً بسبب نفس الإجراء فنقبل الانتقال المتطابق فقط ونمنع التناقض (مثل تفريد أمانة مُخرَجة)
    final checkStrict = isBeforeEnqueue || order.syncStatus == 'synced';

    if (action == 'flatten') {
      if (checkStrict && order.status != 'received') {
        return SyncCheckResult.invalid('الأمانة غير متاحة للتفريد (الحالة الحالية: ${statusAr(order.status)})');
      }
      if (!checkStrict && order.status == 'delivered') {
        return const SyncCheckResult.invalid('الأمانة غير متاحة — تم إخراجها مسبقاً');
      }
    } else if (action == 'deliver') {
      if (checkStrict && order.status != 'ready') {
        return SyncCheckResult.invalid('الأمانة غير متاحة للتسليم (الحالة الحالية: ${statusAr(order.status)})');
      }
      if (!checkStrict && order.status == 'received') {
        return const SyncCheckResult.invalid('الأمانة غير متاحة للتسليم قبل التفريد');
      }
    } else if (action == 'release') {
      if (checkStrict && order.status != 'received') {
        return SyncCheckResult.invalid('الأمانة غير متاحة للإخراج المباشر (الحالة الحالية: ${statusAr(order.status)})');
      }
    }
    return const SyncCheckResult.ok();
  }

  /// التحقق الشامل لأي عملية قبل إدراجها في الطابور أو قبل إرسالها للسيرفر.
  static Future<SyncCheckResult> validateOperation(
    AppDatabase db, {
    required String entityType,
    required String id,
    required Map<String, dynamic> payload,
    required bool isBeforeEnqueue,
    Set<String> excludedFailedOrNeedsReviewIds = const {},
  }) async {
    switch (entityType) {
      case 'movements':
        if (payload['kind']?.toString() == 'export') {
          return validateExportStock(
            db,
            warehouseId: payload['warehouse_id']?.toString() ?? '',
            material: payload['material']?.toString() ?? '',
            materialSpec: payload['material_spec']?.toString(),
            stockClass: payload['stock_class']?.toString() ?? 'standard',
            weight: (payload['weight'] as num?)?.toDouble() ?? 0,
            sourceMovementId: payload['source_movement_id']?.toString(),
            excludeMovementId: id,
            excludeQueueIds: excludedFailedOrNeedsReviewIds,
          );
        }
        return const SyncCheckResult.ok();

      case 'customer_coil_action':
        final action = payload['_action']?.toString() ?? '';
        final data = payload['_data'];
        final orderId = (data is Map ? data['id']?.toString() : null) ?? '';
        return validateCustomerCoilAction(
          db,
          action: action,
          orderId: orderId,
          isBeforeEnqueue: isBeforeEnqueue,
        );

      case 'return':
        final srcId = payload['p_source']?.toString() ?? '';
        final weight = (payload['p_weight'] as num?)?.toDouble() ?? 0;
        if (srcId.isEmpty || weight <= 0) {
          return const SyncCheckResult.invalid('بيانات المرتجع غير صالحة');
        }
        final all = await db.select(db.movements).get();
        final src = all.where((m) => m.id == srcId).firstOrNull;
        if (src == null || src.kind != 'export' || src.stockClass == 'scrap') {
          return const SyncCheckResult.invalid('الصادر الأصلي غير متاح للإرجاع');
        }
        final returned = all
            .where((m) => m.returnOf == src.id && m.id != id && !excludedFailedOrNeedsReviewIds.contains(m.id))
            .fold<double>(0, (s, m) => s + m.weight);
        final remaining = (src.weight - returned).clamp(0.0, double.infinity);
        if (weight > remaining + 0.001) {
          return SyncCheckResult.invalid(
            'الوزن المرتجع أكبر من المتبقي على الصادر (${_numFmt.format(remaining)} كغ)',
          );
        }
        return const SyncCheckResult.ok();

      case 'rolling_job':
        final srcId = payload['p_source']?.toString() ?? '';
        final consumed = (payload['p_consumed'] as num?)?.toDouble() ?? 0;
        if (srcId.isEmpty || consumed <= 0) {
          return const SyncCheckResult.invalid('بيانات الدرفلة غير صالحة');
        }
        final allMoves = (await db.select(db.movements).get())
            .where((m) =>
                !excludedFailedOrNeedsReviewIds.contains(m.id) &&
                m.rollingJobId != id &&
                !excludedFailedOrNeedsReviewIds.contains(m.rollingJobId))
            .toList();
        final src = allMoves.where((m) => m.id == srcId).firstOrNull;
        if (src == null || src.kind != 'import') {
          return const SyncCheckResult.invalid('الرول المصدر غير متاح للدرفلة');
        }
        final jobs = await db.select(db.rollingJobs).get();
        final avail = CoilStock.availableForCoil(
          src,
          allMoves,
          jobs,
          excludeJobIds: {id, ...excludedFailedOrNeedsReviewIds},
        );
        if (consumed > avail + 0.01) {
          return SyncCheckResult.invalid(
            'الوزن المستخدم أكبر من رصيد الرول الحالي (${_numFmt.format(avail)} كغ)',
          );
        }
        return const SyncCheckResult.ok();

      default:
        return const SyncCheckResult.ok();
    }
  }
}
