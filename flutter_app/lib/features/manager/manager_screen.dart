import 'dart:convert';
import 'package:drift/drift.dart' show InsertMode, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';
import '../tools/manager_charts_widget.dart';
import '../tools/party_statement_screen.dart';
import '../tools/steel_calculator_screen.dart';
import '../invoices/invoice_pdf_builder.dart';

class _AssistantReport {
  const _AssistantReport({required this.title, required this.columns, required this.rows, this.summary});
  final String title;
  final List<String> columns;
  final List<List<String>> rows;
  final String? summary;
}

class _AssistantAction {
  _AssistantAction({required this.type, required this.title, required this.summary, required this.raw});
  final String type; // price_invoice | price_purchase | open_screen
  final String title;
  final String summary;
  final Map<String, dynamic> raw;
  bool executed = false;
  bool dismissed = false;
}

class _ChatMessage {
  _ChatMessage({
    required this.isUser,
    required this.text,
    required this.time,
    this.report,
    this.action,
    this.isOffline = false,
  });

  final bool isUser;
  final String text;
  final DateTime time;
  final _AssistantReport? report;
  final _AssistantAction? action;
  final bool isOffline;
}

/// واجهة مدير الفرع المطابقة للموقع والمطوّرة:
/// - فلترة الفواتير (بانتظار التسعير / مسعّرة للتعديل / الكل) + نفس الفلاتر لتسعير البضاعة.
/// - إظهار كامل مواصفات ووزن وعدد كل بند عند تسعير الفواتير متعددة البنود (بدلاً من الملاحظات).
/// - مساعد ذكي مرتبط بخادم الـ VPS بتصميم محادثة حديث + تنفيذ الأوامر مع بطاقة تأكيد فورية + توليد PDF/Excel.
class ManagerScreen extends StatefulWidget {
  const ManagerScreen({
    super.key,
    required this.db,
    required this.dio,
    required this.syncEngine,
    required this.syncState,
    required this.pendingSyncCount,
    required this.onOpenReturns,
    required this.onOpenLedger,
    this.onToggleTheme,
    this.onLogout,
  });

  final AppDatabase db;
  final DioClient dio;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;
  final int pendingSyncCount;
  final VoidCallback onOpenReturns;
  final VoidCallback onOpenLedger;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onLogout;

  @override
  State<ManagerScreen> createState() => _ManagerScreenState();
}

class _ManagerScreenState extends State<ManagerScreen> {
  int _navIndex = 0; // 0 home | 1 inventory | 2 invoice pricing | 3 purchase pricing
  String _homeTab = 'assistant'; // assistant | invoices | rolling | scrap | daily | coils
  String _query = '';
  String _invCategory = 'all';
  MastoDateRange _invDateRange = const MastoDateRange();
  DateTime _reportDay = DateTime.now();

  // فلاتر تسعير الفواتير وتسعير البضاعة
  String _invoicePriceFilter = 'pending'; // pending | priced | all
  String _invoiceSearch = '';
  String _purchasePriceFilter = 'pending'; // pending | priced | all
  String _purchaseSearch = '';
  MastoDateRange _purchaseDateRange = const MastoDateRange();

  // حالة المساعد الذكي
  final _askCtrl = TextEditingController();
  final _chatScrollCtrl = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _aiBusy = false;

  static const _suggestions = [
    'أعطني تقرير PDF كامل للمخزون',
    'تفاصيل المجاري PDF',
    'تقرير حركات اليوم PDF',
    'الفواتير بانتظار التسعير PDF',
    'تقرير الواردات والصادرات PDF',
    'تقرير الهالك والدرفلة PDF',
  ];

  @override
  void dispose() {
    _askCtrl.dispose();
    _chatScrollCtrl.dispose();
    super.dispose();
  }

  /// جلب بنود الفاتورة محلياً مع سحب فوري من السيرفر إن لم تكن موجودة في Drift.
  Future<List<InvoiceItem>> _ensureInvoiceItems(Invoice inv) async {
    var items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
    if (items.isEmpty) {
      try {
        final res = await widget.dio.getTable(
          'invoice_items',
          select: 'id,invoice_id,material,material_spec,weight,quantity,unit_price,line_total',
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
                  unitPrice: Value((it['unit_price'] as num?)?.toDouble()),
                  lineTotal: Value((it['line_total'] as num?)?.toDouble()),
                ),
                mode: InsertMode.insertOrReplace,
              );
            }
          });
          items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
        }
      } catch (_) {}
    }
    return items;
  }

  // ==================== المساعد الذكي (خادم الـ VPS + أوامر قابلة للتنفيذ) ====================

  Future<void> _sendToAssistant(String text, List<Movement> moves, List<Invoice> invoices, List<RollingJob> jobs) async {
    final q = text.trim();
    if (q.isEmpty || _aiBusy) return;

    setState(() {
      _messages.add(_ChatMessage(isUser: true, text: q, time: DateTime.now()));
      _askCtrl.clear();
      _aiBusy = true;
    });
    _scrollChatToBottom();

    try {
      final history = _messages
          .take(16)
          .map((m) => {'role': m.isUser ? 'user' : 'assistant', 'content': m.text})
          .toList();
      final res = await widget.dio.webPost('/api/mobile/assistant', {'messages': history});
      final body = res.data;
      if (body is Map && body['ok'] == true && body['text'] != null) {
        final rawText = body['text'].toString();
        final parsed = _parseAssistantResponse(rawText);
        if (mounted) {
          setState(() {
            _messages.add(_ChatMessage(
              isUser: false,
              text: parsed.cleanText,
              time: DateTime.now(),
              report: parsed.report,
              action: parsed.action,
            ));
          });
        }
      } else {
        throw Exception(body is Map ? (body['error'] ?? 'تعذر الاتصال بالمساعد') : 'تعذر الاتصال بالمساعد');
      }
    } catch (_) {
      // وضع احتياطي ذكي محلي (أوفلاين) يدعم الأوامر الأساسية والتقارير أيضاً
      final fallback = _buildOfflineAssistantReply(q, moves, invoices, jobs);
      if (mounted) {
        setState(() => _messages.add(fallback));
      }
    } finally {
      if (mounted) {
        setState(() => _aiBusy = false);
        _scrollChatToBottom();
      }
    }
  }

  ({String cleanText, _AssistantReport? report, _AssistantAction? action}) _parseAssistantResponse(String raw) {
    String clean = raw;
    _AssistantReport? report;
    _AssistantAction? action;

    final reportRegex = RegExp(r'```report\s*([\s\S]*?)```', multiLine: true);
    final reportMatch = reportRegex.firstMatch(clean);
    if (reportMatch != null) {
      try {
        final obj = jsonDecode(reportMatch.group(1)!.trim());
        if (obj is Map) {
          final cols = ((obj['columns'] as List?) ?? []).map((e) => e.toString()).toList();
          final rows = ((obj['rows'] as List?) ?? [])
              .whereType<List>()
              .map((r) => r.map((c) => c.toString()).toList())
              .toList();
          if (cols.isNotEmpty) {
            report = _AssistantReport(
              title: obj['title']?.toString() ?? 'تقرير مسطو ستيل',
              columns: cols,
              rows: rows,
              summary: obj['summary']?.toString(),
            );
          }
        }
      } catch (_) {}
      clean = clean.replaceFirst(reportMatch.group(0)!, '').trim();
    }

    final actionRegex = RegExp(r'```action\s*([\s\S]*?)```', multiLine: true);
    final actionMatch = actionRegex.firstMatch(clean);
    if (actionMatch != null) {
      try {
        final obj = jsonDecode(actionMatch.group(1)!.trim());
        if (obj is Map && obj['type'] != null) {
          final map = Map<String, dynamic>.from(obj);
          action = _AssistantAction(
            type: map['type'].toString(),
            title: map['title']?.toString() ?? 'تنفيذ أمر',
            summary: map['summary']?.toString() ?? '',
            raw: map,
          );
        }
      } catch (_) {}
      clean = clean.replaceFirst(actionMatch.group(0)!, '').trim();
    }

    if (clean.isEmpty) {
      clean = action != null ? 'جهّزت لك الأمر المطلوب أدناه — اضغط تأكيد للتنفيذ:' : 'إليك التقرير المطلوب:';
    }
    return (cleanText: clean, report: report, action: action);
  }

  /// تطبيع النص العربي لتسهيل فهم الطلبات بمختلف الصيغ (أ/إ/آ -> ا، ة -> ه، ى -> ي، حذف ال التعريف).
  static String _normAr(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .trim();
  }

  _ChatMessage _buildOfflineAssistantReply(String q, List<Movement> moves, List<Invoice> invoices, List<RollingJob> jobs) {
    final fmt = NumberFormat('#,##0.##');
    final normQ = _normAr(q);
    final now = DateTime.now();

    // 1) تحديد الفترة الزمنية إن ذُكرت في السؤال
    DateTime? fromDate;
    DateTime? toDate;
    String periodLabel = '';
    if (normQ.contains('اليوم') || normQ.contains('يومي')) {
      fromDate = DateTime(now.year, now.month, now.day);
      toDate = fromDate.add(const Duration(days: 1));
      periodLabel = 'اليوم (${DateFormat('dd/MM/yyyy').format(now)})';
    } else if (normQ.contains('امس') || normQ.contains('البارحه')) {
      final y = now.subtract(const Duration(days: 1));
      fromDate = DateTime(y.year, y.month, y.day);
      toDate = fromDate.add(const Duration(days: 1));
      periodLabel = 'أمس (${DateFormat('dd/MM/yyyy').format(y)})';
    } else if (normQ.contains('اسبوع')) {
      fromDate = now.subtract(const Duration(days: 7));
      periodLabel = 'آخر 7 أيام';
    } else if (normQ.contains('شهر')) {
      fromDate = DateTime(now.year, now.month, 1);
      periodLabel = 'هذا الشهر (${DateFormat('MM/yyyy').format(now)})';
    }

    bool inPeriod(DateTime dt) {
      final local = dt.toLocal();
      if (fromDate != null && local.isBefore(fromDate)) return false;
      if (toDate != null && !local.isBefore(toDate)) return false;
      return true;
    }

    // 2) أوامر فتح الشاشات المباشرة
    if (normQ.contains('افتح')) {
      if (normQ.contains('مخزون') || normQ.contains('جرد')) {
        return _ChatMessage(
          isUser: false,
          isOffline: true,
          time: now,
          text: 'جاهز لفتح شاشة المخزون.',
          action: _AssistantAction(
            type: 'open_screen',
            title: 'فتح شاشة المخزون',
            summary: 'الانتقال مباشرةً لتبويب المخزون',
            raw: {'type': 'open_screen', 'target': 'inventory'},
          ),
        );
      }
      if (normQ.contains('فاتور') || normQ.contains('تسعير') || normQ.contains('بضاع')) {
        final isPurchase = normQ.contains('بضاع') || normQ.contains('شراء') || normQ.contains('وارد');
        return _ChatMessage(
          isUser: false,
          isOffline: true,
          time: now,
          text: isPurchase ? 'جاهز لفتح شاشة تسعير البضاعة.' : 'جاهز لفتح شاشة تسعير الفواتير.',
          action: _AssistantAction(
            type: 'open_screen',
            title: isPurchase ? 'فتح تسعير البضاعة' : 'فتح تسعير الفواتير',
            summary: 'تصفية تلقائية على العناصر بانتظار التسعير',
            raw: {'type': 'open_screen', 'target': isPurchase ? 'purchase_pricing' : 'invoice_pricing', 'filter': 'pending'},
          ),
        );
      }
    }

    // 3) التحقق من طلب الهالك / السكراب
    if (normQ.contains('هالك') || normQ.contains('سكراب')) {
      final rows = jobs.where((j) => j.scrapWeight > 0 && inPeriod(j.createdAt)).toList();
      final total = rows.fold<double>(0, (s, j) => s + j.scrapWeight);
      return _ChatMessage(
        isUser: false,
        isOffline: true,
        time: now,
        text: 'إجمالي الهالك${periodLabel.isNotEmpty ? ' ($periodLabel)' : ''} هو ${fmt.format(total)} كغ عبر ${rows.length} عملية درفلة (معزول عن المخزون).',
        report: _AssistantReport(
          title: 'تقرير الهالك${periodLabel.isNotEmpty ? ' - $periodLabel' : ''}',
          columns: const ['التاريخ', 'QR', 'المادة والمواصفة', 'الهالك (كغ)', 'ملاحظات'],
          rows: rows
              .map((j) => [
                    DateFormat('dd/MM/yyyy').format(j.createdAt.toLocal()),
                    j.qrCode,
                    '${j.material} ${j.materialSpec}'.trim(),
                    fmt.format(j.scrapWeight),
                    j.scrapNotes.isEmpty ? '-' : j.scrapNotes,
                  ])
              .toList(),
          summary: 'إجمالي الهالك: ${fmt.format(total)} كغ (${rows.length} عملية)',
        ),
      );
    }

    // 4) التحقق من طلب الدرفلة
    if (normQ.contains('درفل') || normQ.contains('قص')) {
      final rows = jobs.where((j) => inPeriod(j.createdAt)).toList();
      final totalOut = rows.fold<double>(0, (s, j) => s + j.outputWeight);
      final totalConsumed = rows.fold<double>(0, (s, j) => s + j.consumedWeight);
      final totalScrap = rows.fold<double>(0, (s, j) => s + j.scrapWeight);
      return _ChatMessage(
        isUser: false,
        isOffline: true,
        time: now,
        text: 'عمليات الدرفلة${periodLabel.isNotEmpty ? ' ($periodLabel)' : ''}: ${rows.length} عملية — مستهلك ${fmt.format(totalConsumed)} كغ، ألواح منتجة ${fmt.format(totalOut)} كغ، هالك ${fmt.format(totalScrap)} كغ.',
        report: _AssistantReport(
          title: 'تقرير عمليات الدرفلة${periodLabel.isNotEmpty ? ' - $periodLabel' : ''}',
          columns: const ['التاريخ', 'QR', 'الرول', 'النوع', 'المستهلك (كغ)', 'المنتج (كغ)', 'الهالك (كغ)'],
          rows: rows
              .map((j) => [
                    DateFormat('dd/MM/yyyy').format(j.createdAt.toLocal()),
                    j.qrCode,
                    '${j.material} ${j.materialSpec}'.trim(),
                    j.mode == 'full' ? 'كاملة' : 'جزئية',
                    fmt.format(j.consumedWeight),
                    fmt.format(j.outputWeight),
                    fmt.format(j.scrapWeight),
                  ])
              .toList(),
          summary: 'العمليات: ${rows.length} | المستهلك: ${fmt.format(totalConsumed)} كغ | المنتج: ${fmt.format(totalOut)} كغ | الهالك: ${fmt.format(totalScrap)} كغ',
        ),
      );
    }

    // 5) التحقق من طلب الفواتير أو التسعير
    if (normQ.contains('فاتور') || normQ.contains('فواتير') || normQ.contains('تسعير')) {
      final onlyPending = normQ.contains('بانتظار') || normQ.contains('غير مسعر') || normQ.contains('معلق');
      final onlyPriced = !onlyPending && (normQ.contains('مسعر'));
      final filtered = invoices.where((i) {
        if (!inPeriod(i.createdAt)) return false;
        if (onlyPending) return !i.priced;
        if (onlyPriced) return i.priced;
        return true;
      }).toList();
      final totalW = filtered.fold<double>(0, (s, i) => s + i.total);
      final totalAmt = filtered.where((i) => i.priced).fold<double>(0, (s, i) => s + (i.pricedTotal ?? 0));
      final pendingCount = filtered.where((i) => !i.priced).length;
      final label = onlyPending
          ? 'الفواتير بانتظار التسعير'
          : (onlyPriced ? 'الفواتير المسعّرة' : 'تقرير الفواتير');
      return _ChatMessage(
        isUser: false,
        isOffline: true,
        time: now,
        text: '$label${periodLabel.isNotEmpty ? ' ($periodLabel)' : ''}: ${filtered.length} فاتورة بإجمالي وزن ${fmt.format(totalW)} كغ (بانتظار التسعير: $pendingCount، إجمالي المسعّر: ${fmt.format(totalAmt)}).',
        report: _AssistantReport(
          title: '$label${periodLabel.isNotEmpty ? ' - $periodLabel' : ''}',
          columns: const ['رقم الفاتورة', 'العميل', 'الوزن (كغ)', 'الحالة', 'المبلغ', 'التاريخ'],
          rows: filtered
              .map((i) => [
                    i.invoiceNumber ?? 'محلي',
                    i.customerName,
                    fmt.format(i.total),
                    i.priced ? 'مسعرة' : 'بانتظار التسعير',
                    i.priced ? fmt.format(i.pricedTotal ?? 0) : '-',
                    DateFormat('dd/MM/yyyy').format(i.createdAt.toLocal()),
                  ])
              .toList(),
          summary: 'العدد: ${filtered.length} | الوزن الكلي: ${fmt.format(totalW)} كغ | إجمالي المسعّر: ${fmt.format(totalAmt)}',
        ),
        action: pendingCount > 0
            ? _AssistantAction(
                type: 'open_screen',
                title: 'فتح الفواتير بانتظار التسعير ($pendingCount)',
                summary: 'الانتقال مباشرةً لتسعير الفواتير المعلّقة',
                raw: {'type': 'open_screen', 'target': 'invoice_pricing', 'filter': 'pending'},
              )
            : null,
      );
    }

    // 6) التحقق من المرتجعات
    if (normQ.contains('مرتجع') || normQ.contains('مرجع')) {
      final rows = moves.where((m) => (m.returnOf ?? '').isNotEmpty && inPeriod(m.createdAt)).toList();
      final totalW = rows.fold<double>(0, (s, m) => s + m.weight);
      return _ChatMessage(
        isUser: false,
        isOffline: true,
        time: now,
        text: 'المرتجعات${periodLabel.isNotEmpty ? ' ($periodLabel)' : ''}: ${rows.length} حركة بإجمالي ${fmt.format(totalW)} كغ.',
        report: _AssistantReport(
          title: 'تقرير المرتجعات${periodLabel.isNotEmpty ? ' - $periodLabel' : ''}',
          columns: const ['التاريخ', 'المادة', 'المواصفة', 'الوزن (كغ)', 'الجهة', 'السبب'],
          rows: rows
              .map((m) => [
                    DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal()),
                    m.material,
                    SteelCatalog.displaySpec(m.material, m.materialSpec),
                    fmt.format(m.weight),
                    m.partyName ?? '-',
                    m.returnReason ?? '-',
                  ])
              .toList(),
          summary: 'إجمالي المرتجعات: ${fmt.format(totalW)} كغ (${rows.length} حركة)',
        ),
      );
    }

    // 7) التحقق من الواردات أو الصادرات أو الحركات اليومية
    final wantsImports = normQ.contains('وارد') || normQ.contains('شراء') || normQ.contains('مشتري');
    final wantsExports = normQ.contains('صادر') || normQ.contains('مبيع') || normQ.contains('خروج');
    if (wantsImports || wantsExports || (normQ.contains('حرك') && periodLabel.isNotEmpty)) {
      final rows = moves.where((m) {
        if (m.stockClass == 'scrap') return false;
        if (!inPeriod(m.createdAt)) return false;
        if (wantsImports && !wantsExports) return m.kind == 'import';
        if (wantsExports && !wantsImports) return m.kind == 'export';
        return true;
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final impW = rows.where((m) => m.kind == 'import').fold<double>(0, (s, m) => s + m.weight);
      final expW = rows.where((m) => m.kind == 'export').fold<double>(0, (s, m) => s + m.weight);
      final title = wantsImports && !wantsExports
          ? 'تقرير الواردات'
          : (wantsExports && !wantsImports ? 'تقرير الصادرات' : 'تقرير الحركات (وارد وصادر)');
      return _ChatMessage(
        isUser: false,
        isOffline: true,
        time: now,
        text: '$title${periodLabel.isNotEmpty ? ' ($periodLabel)' : ''}: ${rows.length} حركة — وارد ${fmt.format(impW)} كغ | صادر ${fmt.format(expW)} كغ.',
        report: _AssistantReport(
          title: '$title${periodLabel.isNotEmpty ? ' - $periodLabel' : ''}',
          columns: const ['التاريخ', 'النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'المورد/العميل'],
          rows: rows
              .take(150)
              .map((m) => [
                    DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal()),
                    m.kind == 'import' ? 'وارد' : 'صادر',
                    m.material,
                    SteelCatalog.displaySpec(m.material, m.materialSpec),
                    fmt.format(m.weight),
                    m.partyName ?? '-',
                  ])
              .toList(),
          summary: 'الحركات: ${rows.length} | إجمالي الوارد: ${fmt.format(impW)} كغ | إجمالي الصادر: ${fmt.format(expW)} كغ',
        ),
      );
    }

    // 8) التحقق التلقائي من ذكر اسم عميل أو مورّد (كشف حساب فوري PDF)
    final parties = <String>{
      ...moves.map((m) => m.partyName ?? '').where((p) => p.trim().length >= 3),
      ...invoices.map((i) => i.customerName).where((p) => p.trim().length >= 3),
    };
    final matchedParty = parties.where((p) => normQ.contains(_normAr(p))).firstOrNull;
    if (matchedParty != null) {
      final pMoves = moves.where((m) => (m.partyName ?? '') == matchedParty && inPeriod(m.createdAt)).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final pInvs = invoices.where((i) => i.customerName == matchedParty && inPeriod(i.createdAt)).toList();
      final impW = pMoves.where((m) => m.kind == 'import').fold<double>(0, (s, m) => s + m.weight);
      final expW = pMoves.where((m) => m.kind == 'export').fold<double>(0, (s, m) => s + m.weight);
      return _ChatMessage(
        isUser: false,
        isOffline: true,
        time: now,
        text: 'كشف حساب "$matchedParty": ${pMoves.length} حركة (وارد ${fmt.format(impW)} كغ، صادر ${fmt.format(expW)} كغ) و ${pInvs.length} فاتورة.',
        report: _AssistantReport(
          title: 'كشف حساب: $matchedParty',
          columns: const ['التاريخ', 'النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'السائق/المركبة'],
          rows: pMoves
              .map((m) => [
                    DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal()),
                    m.kind == 'import' ? 'وارد' : 'صادر',
                    m.material,
                    SteelCatalog.displaySpec(m.material, m.materialSpec),
                    fmt.format(m.weight),
                    [m.driverName, m.vehicleNumber].whereType<String>().where((x) => x.isNotEmpty).join(' - '),
                  ])
              .toList(),
          summary: 'وارد: ${fmt.format(impW)} كغ | صادر: ${fmt.format(expW)} كغ | الفواتير: ${pInvs.length}',
        ),
      );
    }

    // 9) حساب المخزون التفصيلي والبحث عن تصنيف/مادة معينة (مثل مجاري، جسور، رول، ألواح، بروفيل، زوايا...)
    final stockMap = <String, ({String cat, String material, String spec, double imp, double exp, int count})>{};
    for (final m in moves) {
      if (m.stockClass == 'scrap' || !inPeriod(m.createdAt)) continue;
      final cat = SteelCatalog.inventoryCategory(m.material, m.stockClass);
      final spec = SteelCatalog.displaySpec(m.material, m.materialSpec);
      final key = '$cat|${m.material}|$spec';
      final prev = stockMap[key];
      stockMap[key] = (
        cat: cat,
        material: m.material,
        spec: spec.isEmpty ? '-' : spec,
        imp: (prev?.imp ?? 0) + (m.kind == 'import' ? m.weight : 0),
        exp: (prev?.exp ?? 0) + (m.kind == 'export' ? m.weight : 0),
        count: (prev?.count ?? 0) + 1,
      );
    }
    final allPositive = stockMap.values.where((v) => (v.imp - v.exp) > 0.01).toList()
      ..sort((a, b) => (b.imp - b.exp).compareTo(a.imp - a.exp));

    // مطابقة مرنة لأسماء الأصناف والمواد (مفرد/جمع + جذر الكلمة)
    final catAliases = <String, List<String>>{
      'مجاري': ['مجار', 'مجري', 'u-channel', 'channel'],
      'جسور': ['جسر', 'جسور', 'ipe', 'ipn', 'heb', 'hea'],
      'رول': ['رول', 'لفه', 'لفات', 'coil'],
      'ألواح': ['لوح', 'الواح', 'صاج', 'صفايح', 'sheet'],
      'زوايا': ['زاوي', 'زوايا', 'angle'],
      'بروفيل': ['بروفيل', 'تيوب', 'مواسير', 'ماسور', 'tube'],
      'مربع': ['مربع', 'مبسط', 'شريط', 'قضيب', 'قضبان', 'سيخ'],
    };

    final matchedStock = allPositive.where((item) {
      final catN = _normAr(item.cat);
      final matN = _normAr(item.material);
      final specN = _normAr(item.spec);
      if (normQ.contains(catN) || normQ.contains(matN)) return true;
      for (final entry in catAliases.entries) {
        final keyHit = entry.value.any((alias) => normQ.contains(alias));
        if (keyHit && (catN.contains(_normAr(entry.key)) || entry.value.any((a) => catN.contains(a) || matN.contains(a)))) {
          return true;
        }
      }
      // مطابقة أي كلمة مفيدة (>= 3 أحرف) مع اسم المادة أو المواصفة
      final tokens = normQ.split(RegExp(r'\s+')).where((w) => w.length >= 3 && !const {'تقرير', 'اعطني', 'ملف', 'بدي', 'عندي', 'كامل', 'تفاصيل', 'مخزون', 'pdf', 'excel'}.contains(w));
      return tokens.any((t) => catN.contains(t) || matN.contains(t) || specN.contains(t));
    }).toList();

    final isFullStockQuery = normQ.contains('مخزون') || normQ.contains('جرد') || normQ.contains('كل شي') || normQ.contains('كامل') || matchedStock.isEmpty;
    final targetStock = (!isFullStockQuery && matchedStock.isNotEmpty) ? matchedStock : allPositive;
    final totalBal = targetStock.fold<double>(0, (s, e) => s + (e.imp - e.exp));
    final title = (!isFullStockQuery && matchedStock.isNotEmpty)
        ? 'تقرير مخزون تفصيلي (${matchedStock.first.cat})'
        : 'تقرير المخزون الكامل';

    return _ChatMessage(
      isUser: false,
      isOffline: true,
      time: now,
      text: '$title: ${targetStock.length} صنف بإجمالي ${fmt.format(totalBal)} كغ (${fmt.format(totalBal / 1000)} طن).\nيمكنك تحميله مباشرة كملف PDF أو Excel من البطاقة أدناه:',
      report: _AssistantReport(
        title: title,
        columns: const ['التصنيف', 'المادة', 'المواصفة', 'وارد (كغ)', 'صادر (كغ)', 'الرصيد (كغ)', 'الرصيد (طن)'],
        rows: targetStock
            .map((e) {
              final bal = e.imp - e.exp;
              return [e.cat, e.material, e.spec, fmt.format(e.imp), fmt.format(e.exp), fmt.format(bal), fmt.format(bal / 1000)];
            })
            .toList(),
        summary: 'الأصناف: ${targetStock.length} | الإجمالي: ${fmt.format(totalBal)} كغ (${fmt.format(totalBal / 1000)} طن)',
      ),
    );
  }

  /// تنفيذ أمر المساعد الذكي بعد ضغط المدير على زر "تأكيد وتنفيذ الآن".
  Future<void> _executeAssistantAction(_AssistantAction act) async {
    try {
      switch (act.type) {
        case 'open_screen':
          final target = act.raw['target']?.toString() ?? '';
          final filter = act.raw['filter']?.toString();
          setState(() {
            act.executed = true;
            if (target == 'inventory') {
              _navIndex = 1;
            } else if (target == 'invoice_pricing') {
              _navIndex = 2;
              if (filter != null) _invoicePriceFilter = filter;
            } else if (target == 'purchase_pricing') {
              _navIndex = 3;
              if (filter != null) _purchasePriceFilter = filter;
            } else if (target == 'rolling' || target == 'scrap' || target == 'daily' || target == 'coils' || target == 'invoices') {
              _navIndex = 0;
              _homeTab = target;
            }
          });
          if (target == 'ledger') widget.onOpenLedger();
          if (target == 'returns') widget.onOpenReturns();
          return;

        case 'price_invoice':
          final invId = act.raw['invoice_id']?.toString() ?? '';
          final prices = (act.raw['prices'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
          if (invId.isEmpty || prices.isEmpty) {
            _toast('بيانات تسعير الفاتورة غير مكتملة', MastoColors.danger);
            return;
          }
          await widget.syncEngine.enqueue(
            entityType: 'price_invoice',
            operation: 'rpc',
            rpcName: 'price_invoice',
            payload: {
              'p_invoice_id': invId,
              'p_prices': prices,
              'p_reason': act.raw['reason']?.toString(),
            },
          );
          setState(() => act.executed = true);
          _toast('تم اعتماد أمر تسعير الفاتورة ومزامنته', MastoColors.success);
          return;

        case 'price_purchase':
          final movId = act.raw['movement_id']?.toString() ?? '';
          final unitPrice = (act.raw['unit_price'] as num?)?.toDouble() ?? -1;
          if (movId.isEmpty || unitPrice < 0) {
            _toast('بيانات تسعير الوارد غير مكتملة', MastoColors.danger);
            return;
          }
          await widget.syncEngine.enqueue(
            entityType: 'price_purchase',
            operation: 'rpc',
            rpcName: 'price_import_purchase',
            payload: {
              'p_movement_id': movId,
              'p_unit_price': unitPrice,
              'p_notes': act.raw['notes']?.toString() ?? '',
              'p_reason': act.raw['reason']?.toString(),
            },
          );
          setState(() => act.executed = true);
          _toast('تم اعتماد تسعير البضاعة ومزامنته', MastoColors.success);
          return;
      }
    } catch (e) {
      _toast('تعذّر تنفيذ الأمر: ${DioClient.formatError(e)}', MastoColors.danger);
    }
  }

  void _scrollChatToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScrollCtrl.hasClients) {
        _chatScrollCtrl.animateTo(
          _chatScrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ==================== تسعير الفواتير (مع المواصفات الكاملة لكل بند) ====================

  Future<void> _showInvoiceDetails(Invoice inv) async {
    final items = await _ensureInvoiceItems(inv);
    final fmt = NumberFormat('#,##0.##');
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('فاتورة ${inv.invoiceNumber ?? 'محلي'} — ${inv.customerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 8),
              Text('الوزن: ${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${fmt.format(inv.pricedTotal ?? 0)})' : 'بانتظار التسعير'}'),
              Text('السائق: ${inv.driverName ?? '—'} · المركبة: ${inv.vehicleNumber ?? '—'}'),
              Text('التاريخ: ${DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal())}'),
              const Divider(height: 18),
              if (items.isEmpty)
                Text('لا توجد بنود محمّلة لهذه الفاتورة بعد', style: TextStyle(color: context.mastoMutedFg))
              else
                for (var idx = 0; idx < items.length; idx++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: MastoPanel(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(child: Text('${idx + 1}. ${items[idx].material}', style: const TextStyle(fontWeight: FontWeight.w800))),
                              Text('${fmt.format(items[idx].weight ?? 0)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
                            ],
                          ),
                          if (SteelCatalog.displaySpec(items[idx].material, items[idx].materialSpec).isNotEmpty)
                            Text(
                              'المواصفة: ${SteelCatalog.displaySpec(items[idx].material, items[idx].materialSpec)}',
                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                            ),
                          if (items[idx].unitPrice != null)
                            Text(
                              'سعر الطن: ${fmt.format(items[idx].unitPrice)} · الإجمالي: ${fmt.format(items[idx].lineTotal ?? 0)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MastoColors.primary),
                            ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _priceInvoiceDialog(inv);
                },
                icon: const Icon(Icons.price_check_rounded),
                label: Text(inv.priced ? 'تعديل التسعير' : 'تسعير الفاتورة الآن'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// نافذة تسعير الفاتورة — تعرض كل بند مع مواصفاته الكاملة ووزنه وعدده وآخر سعر وإجمالي السطر فورياً.
  Future<void> _priceInvoiceDialog(Invoice inv) async {
    final items = await _ensureInvoiceItems(inv);
    final allPricedItems = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.unitPrice.isNotNull())).get();
    final lastPriceByMaterial = <String, double>{};
    for (final it in allPricedItems) {
      if (it.unitPrice != null && it.unitPrice! > 0) {
        lastPriceByMaterial[it.material.trim().toLowerCase()] = it.unitPrice!;
      }
    }

    final controllers = {for (final it in items) it.id: TextEditingController(text: it.unitPrice?.toString() ?? '')};
    final bulkCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final fmt = NumberFormat('#,##0.##');
    if (!mounted) return;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          double grandTotal = 0;
          for (final it in items) {
            final p = double.tryParse(controllers[it.id]!.text.trim()) ?? 0;
            if (p >= 0) grandTotal += ((it.weight ?? 0) / 1000.0) * p;
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(left: 16, right: 16, top: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.86),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${inv.priced ? 'تعديل تسعير الفاتورة' : 'تسعير الفاتورة'} ${inv.invoiceNumber ?? ''}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                      ),
                      Text(
                        'العميل: ${inv.customerName} · الوزن الإجمالي: ${fmt.format(inv.total)} كغ · ${items.length} بند',
                        style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                      ),
                      const SizedBox(height: 12),
                      if (items.isEmpty)
                        MastoPanel(
                          borderColor: MastoColors.returnAmber,
                          child: const Text(
                            'لم تُسحَب بنود هذه الفاتورة بعد — اضغط زر المزامنة في الأعلى ثم أعد فتح الفاتورة.',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      if (items.length > 1) ...[
                        MastoPanel(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: bulkCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'سعر طن موحّد لجميع البنود', isDense: true),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () {
                                  final v = bulkCtrl.text.trim();
                                  if (v.isEmpty) return;
                                  setS(() {
                                    for (final c in controllers.values) {
                                      c.text = v;
                                    }
                                  });
                                },
                                child: const Text('تطبيق للكل'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      for (var idx = 0; idx < items.length; idx++) ...[
                        Builder(builder: (_) {
                          final it = items[idx];
                          final spec = SteelCatalog.displaySpec(it.material, it.materialSpec);
                          final weight = it.weight ?? 0;
                          final priceVal = double.tryParse(controllers[it.id]!.text.trim()) ?? 0;
                          final lineTotal = (weight / 1000.0) * priceVal;
                          final lastP = lastPriceByMaterial[it.material.trim().toLowerCase()];

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: MastoPanel(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('${idx + 1}. ${it.material}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                                            const SizedBox(height: 2),
                                            Text(
                                              spec.isNotEmpty ? 'المواصفة: $spec' : 'المواصفة: —',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MastoColors.primary),
                                            ),
                                            Text(
                                              'الوزن: ${fmt.format(weight)} كغ${it.quantity != null && it.quantity! > 0 ? ' · العدد: ${fmt.format(it.quantity)}' : ''}',
                                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (lastP != null)
                                        ActionChip(
                                          label: Text('آخر سعر: ${fmt.format(lastP)}', style: const TextStyle(fontSize: 11)),
                                          onPressed: () => setS(() => controllers[it.id]!.text = lastP.toString()),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: TextField(
                                          controller: controllers[it.id],
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          onChanged: (_) => setS(() {}),
                                          decoration: const InputDecoration(labelText: 'سعر الطن *', isDense: true),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: MastoColors.primary.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text('الإجمالي', style: TextStyle(fontSize: 10, color: context.mastoMutedFg)),
                                              Text(fmt.format(lineTotal), style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                      if (items.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: MastoColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: MastoColors.primary.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('المبلغ الإجمالي للفاتورة', style: TextStyle(fontWeight: FontWeight.w800)),
                              Text(fmt.format(grandTotal), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (inv.priced)
                        TextField(
                          controller: reasonCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'سبب تعديل السعر (3 أحرف على الأقل) *',
                            hintText: 'مثال: تعديل سعر الطن حسب الاتفاق الجديد',
                          ),
                        ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: items.isEmpty
                            ? null
                            : () {
                                for (final it in items) {
                                  final raw = controllers[it.id]!.text.trim();
                                  final val = double.tryParse(raw);
                                  if (raw.isEmpty || val == null || val < 0) {
                                    _toast('أدخل سعر الطن للبند: ${it.material}', MastoColors.danger);
                                    return;
                                  }
                                }
                                if (inv.priced && reasonCtrl.text.trim().length < 3) {
                                  _toast('اكتب سبب تعديل السعر (3 أحرف على الأقل)', MastoColors.danger);
                                  return;
                                }
                                Navigator.pop(ctx, true);
                              },
                        icon: const Icon(Icons.check_rounded),
                        label: Text(inv.priced ? 'حفظ التعديل وإرساله للمحاسب' : 'اعتماد التسعير وإرساله للمحاسب'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    if (ok == true) {
      double total = 0;
      final pricesPayload = <Map<String, dynamic>>[];
      for (final it in items) {
        final p = double.parse(controllers[it.id]!.text.trim());
        final lineTotal = ((it.weight ?? 0) / 1000.0) * p;
        total += lineTotal;
        pricesPayload.add({'item_id': it.id, 'unit_price': p});
        await (widget.db.update(widget.db.invoiceItems)..where((t) => t.id.equals(it.id))).write(
          InvoiceItemsCompanion(unitPrice: Value(p), lineTotal: Value(lineTotal)),
        );
      }
      await (widget.db.update(widget.db.invoices)..where((t) => t.id.equals(inv.id))).write(
        InvoicesCompanion(priced: const Value(true), pricedTotal: Value(total), verified: const Value(false)),
      );
      await widget.syncEngine.enqueue(
        entityType: 'price_invoice',
        operation: 'rpc',
        rpcName: 'price_invoice',
        payload: {
          'p_invoice_id': inv.id,
          'p_prices': pricesPayload,
          'p_reason': inv.priced ? reasonCtrl.text.trim() : null,
        },
      );
      _toast('تم حفظ التسعير وإرساله للمحاسب', MastoColors.success);
    }
    for (final c in controllers.values) {
      c.dispose();
    }
    bulkCtrl.dispose();
    reasonCtrl.dispose();
  }

  // ==================== تسعير البضاعة (الواردات) ====================

  Future<void> _pricePurchaseDialog(Movement m, ImportPurchasePrice? existing, double? lastPrice) async {
    final priceCtrl = TextEditingController(text: existing != null ? existing.unitPrice.toString() : '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    final reasonCtrl = TextEditingController();
    final fmt = NumberFormat('#,##0.##');
    final spec = SteelCatalog.displaySpec(m.material, m.materialSpec);

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final p = double.tryParse(priceCtrl.text.trim()) ?? 0;
          final cost = (m.weight / 1000.0) * p;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(left: 16, right: 16, top: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${existing != null ? 'تعديل سعر شراء الوارد' : 'تسعير شراء الوارد'} ${m.qrCode ?? ''}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                    ),
                    const SizedBox(height: 8),
                    MastoPanel(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${m.material} · ${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                          if (spec.isNotEmpty) Text('المواصفة: $spec', style: const TextStyle(fontSize: 12, color: MastoColors.primary)),
                          Text('المورّد: ${m.partyName ?? '—'} · ${m.driverName ?? '—'} / ${m.vehicleNumber ?? '—'}', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (lastPrice != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: ActionChip(
                          label: Text('آخر سعر شراء: ${fmt.format(lastPrice)} / طن'),
                          onPressed: () => setS(() => priceCtrl.text = lastPrice.toString()),
                        ),
                      ),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setS(() {}),
                      decoration: const InputDecoration(labelText: 'سعر شراء الطن *'),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: MastoColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('التكلفة الإجمالية للوارد', style: TextStyle(fontWeight: FontWeight.w800)),
                          Text(fmt.format(cost), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)')),
                    if (existing != null) ...[
                      const SizedBox(height: 10),
                      TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'سبب تعديل سعر الشراء (3 أحرف على الأقل) *')),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: () {
                        final v = double.tryParse(priceCtrl.text.trim());
                        if (v == null || v < 0) {
                          _toast('أدخل سعر شراء صحيح', MastoColors.danger);
                          return;
                        }
                        if (existing != null && reasonCtrl.text.trim().length < 3) {
                          _toast('اكتب سبب تعديل السعر (3 أحرف على الأقل)', MastoColors.danger);
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(existing != null ? 'حفظ تعديل سعر الشراء' : 'اعتماد سعر الشراء'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (ok == true) {
      final p = double.parse(priceCtrl.text.trim());
      final totalCost = (m.weight / 1000.0) * p;
      final now = DateTime.now().toUtc();
      await widget.db.into(widget.db.importPurchasePrices).insertOnConflictUpdate(
            ImportPurchasePricesCompanion.insert(
              id: m.id,
              movementId: m.id,
              unitPrice: Value(p),
              totalCost: Value(totalCost),
              notes: Value(notesCtrl.text.trim()),
              pricedAt: Value(now),
              verified: const Value(false),
              syncStatus: const Value('pending'),
              updatedAt: Value(now),
            ),
          );
      await widget.syncEngine.enqueue(
        entityType: 'price_purchase',
        operation: 'rpc',
        rpcName: 'price_import_purchase',
        payload: {
          'p_movement_id': m.id,
          'p_unit_price': p,
          'p_notes': notesCtrl.text.trim(),
          'p_reason': existing != null ? reasonCtrl.text.trim() : null,
        },
      );
      _toast('تم حفظ سعر الشراء وإدراجه للمزامنة', MastoColors.success);
    }
    priceCtrl.dispose();
    notesCtrl.dispose();
    reasonCtrl.dispose();
  }

  void _openStockHistory(String key, List<Movement> filteredMovements) {
    final fmt = NumberFormat('#,##0.##');
    final related = filteredMovements
        .where((m) => m.stockClass != 'scrap' && '${m.material} · ${m.materialSpec ?? '—'}' == key)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(key, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: related.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                  itemBuilder: (_, i) {
                    final m = related[i];
                    final isImp = m.kind == 'import';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onTap: () {
                        Navigator.pop(ctx);
                        MastoMovementDetailsSheet.show(context, m);
                      },
                      title: Text('${isImp ? 'وارد' : 'صادر'} · ${m.partyName ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal()), style: const TextStyle(fontSize: 11)),
                      trailing: Text('${isImp ? '+' : '-'}${fmt.format(m.weight)} كغ', style: TextStyle(fontWeight: FontWeight.w900, color: isImp ? MastoColors.success : MastoColors.accent)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_navIndex) {
      1 => 'المخزون',
      2 => 'تسعير الفواتير',
      3 => 'تسعير البضاعة',
      _ => 'مدير الفرع',
    };

    return MastoAppShell(
      title: title,
      subtitle: 'المخزون والفواتير والتقارير والمساعد الذكي',
      syncState: widget.syncState,
      pendingCount: widget.pendingSyncCount,
      onSyncTap: () => widget.syncEngine.syncNow(force: true),
      onToggleTheme: widget.onToggleTheme,
      onLogout: widget.onLogout,
      bottomNavItems: [
        MastoNavItem(label: 'الرئيسية', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, active: _navIndex == 0, onTap: () => setState(() => _navIndex = 0)),
        MastoNavItem(label: 'المخزون', icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2_rounded, active: _navIndex == 1, onTap: () => setState(() => _navIndex = 1)),
        MastoNavItem(label: 'تسعير الفواتير', icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded, active: _navIndex == 2, onTap: () => setState(() => _navIndex = 2)),
        MastoNavItem(label: 'تسعير البضاعة', icon: Icons.price_check_outlined, activeIcon: Icons.price_check_rounded, active: _navIndex == 3, onTap: () => setState(() => _navIndex = 3)),
      ],
      body: switch (_navIndex) {
        1 => _buildInventory(),
        2 => _buildInvoicePricing(),
        3 => _buildPurchasePricing(),
        _ => _buildHome(),
      },
    );
  }

  Widget _buildHome() {
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, mSnap) => StreamBuilder<List<Invoice>>(
        stream: (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
        builder: (_, iSnap) => StreamBuilder<List<CustomerCoilOrder>>(
          stream: (widget.db.select(widget.db.customerCoilOrders)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
          builder: (_, cSnap) => StreamBuilder<List<RollingJob>>(
            stream: (widget.db.select(widget.db.rollingJobs)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
            builder: (_, rSnap) {
              final moves = mSnap.data ?? [];
              final invoices = iSnap.data ?? [];
              final coils = cSnap.data ?? [];
              final jobs = rSnap.data ?? [];

              final topTabs = [
                ('assistant', 'المساعد الذكي', Icons.auto_awesome_rounded, () => setState(() => _homeTab = 'assistant')),
                ('invoices', 'الفواتير', Icons.receipt_long_outlined, () => setState(() => _homeTab = 'invoices')),
                ('rolling', 'سجل الدرفلة', Icons.layers_outlined, () => setState(() => _homeTab = 'rolling')),
                ('scrap', 'سجل الهالك', Icons.delete_sweep_outlined, () => setState(() => _homeTab = 'scrap')),
                ('daily', 'التقرير اليومي', Icons.today_rounded, () => setState(() => _homeTab = 'daily')),
                ('ledger', 'الوارد والصادر', Icons.table_chart_outlined, widget.onOpenLedger),
                ('returns', 'المرتجعات', Icons.undo_rounded, widget.onOpenReturns),
                ('coils', 'تفريد أمانات', Icons.inventory_outlined, () => setState(() => _homeTab = 'coils')),
              ];

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                        childAspectRatio: 1.45,
                      ),
                      itemCount: topTabs.length,
                      itemBuilder: (_, i) {
                        final (key, label, icon, onTap) = topTabs[i];
                        final active = _homeTab == key;
                        return Material(
                          color: active ? MastoColors.primary : context.mastoCard,
                          borderRadius: BorderRadius.circular(10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: active ? MastoColors.primary : context.mastoBorder),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: onTap,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icon, size: 17, color: active ? const Color(0xFF14161A) : MastoColors.primary),
                                const SizedBox(height: 2),
                                Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: active ? const Color(0xFF14161A) : context.mastoFg,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: switch (_homeTab) {
                      'invoices' => _buildManagerInvoices(invoices),
                      'rolling' => _buildManagerRolling(jobs),
                      'scrap' => _buildManagerScrap(jobs),
                      'daily' => _buildManagerDailyReport(moves),
                      'coils' => _buildManagerCoils(coils),
                      _ => _buildAssistant(moves, invoices, jobs),
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// واجهة المساعد الذكي المحسّنة بصرياً مع فقاعات محادثة + تقارير PDF/Excel + بطاقات تأكيد الأوامر.
  Widget _buildAssistant(List<Movement> moves, List<Invoice> invoices, List<RollingJob> jobs) {
    final fmt = NumberFormat('#,##0.##');
    final unpricedInv = invoices.where((i) => !i.priced).length;
    final totalStock = moves.where((m) => m.stockClass != 'scrap').fold<double>(0, (s, m) => s + (m.kind == 'import' ? m.weight : -m.weight));
    final totalScrap = jobs.fold<double>(0, (s, j) => s + j.scrapWeight);

    return Column(
      children: [
        // بطاقة الرأس الذكية + مؤشرات سريعة
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  MastoColors.navy,
                  MastoColors.navy.withValues(alpha: 0.88),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: MastoColors.primary.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: MastoColors.primary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: MastoColors.primary, size: 18),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مساعد مسطو ستيل الذكي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
                          Text('تحليل فوري + تقارير PDF/Excel + تنفيذ الأوامر بتأكيدك', style: TextStyle(color: Colors.white70, fontSize: 10)),
                        ],
                      ),
                    ),
                    if (_messages.isNotEmpty)
                      IconButton(
                        tooltip: 'محادثة جديدة',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _messages.clear()),
                        icon: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 18),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _AiKpiPill(label: 'المخزون', value: '${fmt.format(totalStock)} كغ', color: MastoColors.primary),
                    const SizedBox(width: 6),
                    _AiKpiPill(label: 'للتسعير', value: '$unpricedInv فاتورة', color: MastoColors.accent),
                    const SizedBox(width: 6),
                    _AiKpiPill(label: 'الهالك', value: '${fmt.format(totalScrap)} كغ', color: MastoColors.danger),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: () {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: context.mastoCard,
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                            builder: (ctx) => DraggableScrollableSheet(
                              initialChildSize: 0.78,
                              minChildSize: 0.4,
                              maxChildSize: 0.94,
                              expand: false,
                              builder: (_, sc) => ListView(
                                controller: sc,
                                padding: const EdgeInsets.all(14),
                                children: [
                                  const Text('الرسوم البيانية وتنبيهات المخزون', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                  const SizedBox(height: 12),
                                  ManagerChartsSection(movements: moves),
                                ],
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.bar_chart_rounded, size: 15, color: MastoColors.primary),
                        label: const Text('الرسوم البيانية', style: TextStyle(fontSize: 11)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => PartyStatementScreen(db: widget.db))),
                        icon: const Icon(Icons.account_balance_wallet_outlined, size: 15, color: MastoColors.accent),
                        label: const Text('كشف حساب', style: TextStyle(fontSize: 11)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const SteelCalculatorScreen())),
                        icon: const Icon(Icons.calculate_outlined, size: 15, color: MastoColors.success),
                        label: const Text('الحاسبة', style: TextStyle(fontSize: 11)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // منطقة المحادثة
        Expanded(
          child: _messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'جرّب أحد الأوامر السريعة أو اكتب طلبك مباشرةً:',
                        style: TextStyle(fontSize: 12, color: context.mastoMutedFg, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: _suggestions
                          .map((s) => ActionChip(
                                avatar: const Icon(Icons.bolt_rounded, size: 14, color: MastoColors.primary),
                                label: Text(s, style: const TextStyle(fontSize: 12)),
                                onPressed: () => _sendToAssistant(s, moves, invoices, jobs),
                              ))
                          .toList(),
                    ),
                  ],
                )
              : ListView.builder(
                  controller: _chatScrollCtrl,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  itemCount: _messages.length + (_aiBusy ? 1 : 0),
                  itemBuilder: (_, idx) {
                    if (idx == _messages.length) {
                      return Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: context.mastoCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: context.mastoBorder),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                              SizedBox(width: 8),
                              Text('جاري التحليل وتجهيز الرد...', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      );
                    }
                    final msg = _messages[idx];
                    return _buildChatBubble(msg);
                  },
                ),
        ),

        // شريط الإدخال السفلي
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: context.mastoCard,
            border: Border(top: BorderSide(color: context.mastoBorder)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _askCtrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (v) => _sendToAssistant(v, moves, invoices, jobs),
                  decoration: InputDecoration(
                    hintText: 'اسأل أو اطلب أمراً (مثل: سعّر فاتورة أو أنشئ تقرير PDF)...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: MastoColors.primary,
                  foregroundColor: const Color(0xFF14161A),
                ),
                onPressed: _aiBusy ? null : () => _sendToAssistant(_askCtrl.text, moves, invoices, jobs),
                icon: const Icon(Icons.send_rounded, size: 19),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChatBubble(_ChatMessage msg) {
    final align = msg.isUser ? Alignment.centerLeft : Alignment.centerRight;
    final bg = msg.isUser ? MastoColors.primary : context.mastoCard;
    final fg = msg.isUser ? const Color(0xFF14161A) : context.mastoFg;

    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(msg.isUser ? 4 : 16),
            bottomRight: Radius.circular(msg.isUser ? 16 : 4),
          ),
          border: msg.isUser ? null : Border.all(color: context.mastoBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  msg.isUser ? 'أنت' : (msg.isOffline ? 'المساعد (وضع محلي)' : 'المساعد الذكي'),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: msg.isUser ? const Color(0xFF14161A) : MastoColors.primary),
                ),
                Text(
                  DateFormat('HH:mm').format(msg.time),
                  style: TextStyle(fontSize: 9, color: msg.isUser ? Colors.black54 : context.mastoMutedFg),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(msg.text, style: TextStyle(fontSize: 13, height: 1.45, color: fg)),

            // بطاقة التقرير (PDF / Excel)
            if (msg.report != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.mastoBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MastoColors.primary.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(msg.report!.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: MastoColors.primary)),
                    if (msg.report!.summary != null)
                      Text(msg.report!.summary!, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                    const SizedBox(height: 6),
                    Text('${msg.report!.rows.length} صف جاهز للتصدير والطباعة', style: const TextStyle(fontSize: 11)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 34)),
                            onPressed: () => MastoPdfActions.showOptionsSheet(
                              context: context,
                              title: msg.report!.title,
                              fileName: 'report_${DateTime.now().millisecondsSinceEpoch}.pdf',
                              buildBytes: () => MastoInvoicePdfBuilder.buildTableReport(
                                title: msg.report!.title,
                                columns: msg.report!.columns,
                                rows: msg.report!.rows,
                                summary: msg.report!.summary,
                              ),
                            ),
                            icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                            label: const Text('PDF', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34)),
                            onPressed: () => MastoExcelExporter.exportAndShare(
                              fileName: 'ai_report_${DateTime.now().millisecondsSinceEpoch}.xlsx',
                              sheetName: msg.report!.title.length > 25 ? msg.report!.title.substring(0, 25) : msg.report!.title,
                              headers: msg.report!.columns,
                              rows: msg.report!.rows,
                            ),
                            icon: const Icon(Icons.table_view_outlined, size: 15),
                            label: const Text('Excel', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            // خيار تصدير أي رد نصي إلى PDF بضغطة واحدة
            if (!msg.isUser && msg.report == null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                  onPressed: () => MastoPdfActions.showOptionsSheet(
                    context: context,
                    title: 'تقرير المساعد الذكي',
                    fileName: 'assistant_${DateTime.now().millisecondsSinceEpoch}.pdf',
                    buildBytes: () => MastoInvoicePdfBuilder.buildTextDocument(
                      title: 'تقرير المساعد الذكي',
                      body: msg.text,
                    ),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 14),
                  label: const Text('حفظ الرد PDF', style: TextStyle(fontSize: 11)),
                ),
              ),
            ],

            // بطاقة تأكيد تنفيذ الأمر
            if (msg.action != null && !msg.action!.dismissed) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (msg.action!.executed ? MastoColors.success : MastoColors.primary).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: (msg.action!.executed ? MastoColors.success : MastoColors.primary).withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          msg.action!.executed ? Icons.check_circle_rounded : Icons.bolt_rounded,
                          size: 16,
                          color: msg.action!.executed ? MastoColors.success : MastoColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(child: Text(msg.action!.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12))),
                      ],
                    ),
                    if (msg.action!.summary.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(msg.action!.summary, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                    ],
                    const SizedBox(height: 8),
                    if (msg.action!.executed)
                      const Text('تم التنفيذ بنجاح ✓', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: MastoColors.success))
                    else
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 34)),
                              onPressed: () => _executeAssistantAction(msg.action!),
                              icon: const Icon(Icons.play_arrow_rounded, size: 16),
                              label: const Text('تأكيد وتنفيذ الآن', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => setState(() => msg.action!.dismissed = true),
                            child: const Text('إلغاء', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildManagerInvoices(List<Invoice> invoices) {
    final fmt = NumberFormat('#,##0.##');
    if (invoices.isEmpty) return Center(child: Text('لا توجد فواتير', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: invoices.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final inv = invoices[i];
        return MastoPanel(
          onTap: () => _showInvoiceDetails(inv),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${fmt.format(inv.pricedTotal ?? 0)})' : 'غير مسعّرة'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: context.mastoMutedFg),
            ],
          ),
        );
      },
    );
  }

  Widget _buildManagerRolling(List<RollingJob> jobs) {
    final fmt = NumberFormat('#,##0.##');
    if (jobs.isEmpty) return Center(child: Text('لا توجد عمليات درفلة مسجلة', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: jobs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final j = jobs[i];
        return MastoPanel(
          child: Row(
            children: [
              const Icon(Icons.layers_outlined, color: MastoColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${j.qrCode} · ${j.material} ${j.materialSpec}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                      '${j.mode == 'full' ? 'كاملة' : 'جزئية'} · مستهلك ${fmt.format(j.consumedWeight)} كغ · ${DateFormat('dd/MM/yyyy').format(j.createdAt.toLocal())}',
                      style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                    ),
                  ],
                ),
              ),
              Text('${fmt.format(j.outputWeight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildManagerScrap(List<RollingJob> jobs) {
    final fmt = NumberFormat('#,##0.##');
    final rows = jobs.where((j) => j.scrapWeight > 0).toList();
    final total = rows.fold<double>(0, (s, j) => s + j.scrapWeight);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: MastoPanel(
            borderColor: MastoColors.danger.withValues(alpha: 0.4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('إجمالي الهالك (${rows.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${fmt.format(total)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
              ],
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text('لا يوجد هالك مسجّل', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final j = rows[i];
                    return MastoPanel(
                      child: Row(
                        children: [
                          Expanded(child: Text('${j.qrCode} · ${j.material} · ${DateFormat('dd/MM/yyyy').format(j.createdAt.toLocal())}', style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('${fmt.format(j.scrapWeight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildManagerDailyReport(List<Movement> moves) {
    final fmt = NumberFormat('#,##0.##');
    final start = DateTime(_reportDay.year, _reportDay.month, _reportDay.day);
    final end = DateTime(_reportDay.year, _reportDay.month, _reportDay.day, 23, 59, 59, 999);
    final dayMoves = moves.where((m) {
      final d = m.createdAt.toLocal();
      return !d.isBefore(start) && !d.isAfter(end);
    }).toList();
    final impW = dayMoves.where((m) => m.kind == 'import' && m.stockClass != 'scrap').fold<double>(0, (s, m) => s + m.weight);
    final expW = dayMoves.where((m) => m.kind == 'export').fold<double>(0, (s, m) => s + m.weight);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _reportDay,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => _reportDay = picked);
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text('يوم التقرير: ${DateFormat('dd/MM/yyyy').format(_reportDay)}'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'تصدير Excel',
                onPressed: dayMoves.isEmpty
                    ? null
                    : () => MastoExcelExporter.exportAndShare(
                          fileName: 'daily_report_${DateFormat('yyyy-MM-dd').format(_reportDay)}.xlsx',
                          sheetName: 'التقرير اليومي',
                          headers: ['النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'الطرف', 'الوقت'],
                          rows: dayMoves
                              .map((m) => [m.kind == 'import' ? 'وارد' : 'صادر', m.material, m.materialSpec ?? '', m.weight, m.partyName ?? '', DateFormat('HH:mm').format(m.createdAt.toLocal())])
                              .toList(),
                        ),
                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: MastoPanel(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text('حركات اليوم: ${dayMoves.length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                Text('وارد: ${fmt.format(impW)} كغ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.primary)),
                Text('صادر: ${fmt.format(expW)} كغ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.accent)),
              ],
            ),
          ),
        ),
        Expanded(
          child: dayMoves.isEmpty
              ? Center(child: Text('لا توجد حركات في هذا اليوم', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: dayMoves.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = dayMoves[i];
                    return MastoPanel(
                      onTap: () => MastoMovementDetailsSheet.show(context, m),
                      child: Row(
                        children: [
                          Expanded(child: Text('${m.kind == 'import' ? 'وارد' : 'صادر'} · ${m.material} (${m.partyName ?? '—'})', style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildManagerCoils(List<CustomerCoilOrder> coils) {
    final fmt = NumberFormat('#,##0.##');
    if (coils.isEmpty) return Center(child: Text('لا توجد أمانات تفريد', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: coils.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final c = coils[i];
        return MastoPanel(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${c.code ?? ''} · ${c.ownerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${c.thickness}×${c.width} · ${c.status == 'received' ? 'مستلمة' : (c.status == 'ready' ? 'مفردة' : 'تم الإخراج')}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Text('${fmt.format(c.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.accent)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInventory() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, snap) {
        final dateFiltered = (snap.data ?? []).where((m) => _invDateRange.contains(m.createdAt)).toList();
        final detailed = <String, Map<String, ({String material, String spec, int movesCount, double importKg, double exportKg})>>{};
        for (final m in dateFiltered) {
          if (m.stockClass == 'scrap') continue;
          final cat = SteelCatalog.inventoryCategory(m.material, m.stockClass);
          final spec = SteelCatalog.displaySpec(m.material, m.materialSpec);
          final key = '${m.material} · ${spec.isEmpty ? '—' : spec}';
          final bucket = detailed.putIfAbsent(cat, () => {});
          final prev = bucket[key];
          bucket[key] = (
            material: m.material,
            spec: spec.isEmpty ? '-' : spec,
            movesCount: (prev?.movesCount ?? 0) + 1,
            importKg: (prev?.importKg ?? 0) + (m.kind == 'import' ? m.weight : 0),
            exportKg: (prev?.exportKg ?? 0) + (m.kind == 'export' ? m.weight : 0),
          );
        }
        final q = _query.trim().toLowerCase();
        final cleanGroups = <String, List<MapEntry<String, ({String material, String spec, int movesCount, double importKg, double exportKg, double balanceKg})>>>{};
        for (final entry in detailed.entries) {
          final pos = entry.value.entries
              .map((e) => MapEntry(e.key, (
                    material: e.value.material,
                    spec: e.value.spec,
                    movesCount: e.value.movesCount,
                    importKg: e.value.importKg,
                    exportKg: e.value.exportKg,
                    balanceKg: e.value.importKg - e.value.exportKg,
                  )))
              .where((e) => e.value.balanceKg > 0.001 && (q.isEmpty || e.key.toLowerCase().contains(q) || entry.key.toLowerCase().contains(q)))
              .toList()
            ..sort((a, b) => b.value.balanceKg.compareTo(a.value.balanceKg));
          if (pos.isNotEmpty) cleanGroups[entry.key] = pos;
        }
        final visibleGroups = _invCategory == 'all'
            ? cleanGroups.entries.toList()
            : cleanGroups.entries.where((e) => e.key == _invCategory).toList();

        final pdfGroups = visibleGroups
            .map((g) => (
                  category: g.key,
                  items: g.value.map((e) => e.value).toList(),
                ))
            .toList();
        final flatExcel = <List<dynamic>>[
          for (final g in visibleGroups)
            for (final it in g.value) [g.key, it.value.material, it.value.spec, it.value.importKg, it.value.exportKg, it.value.balanceKg],
        ];
        final dateLabel = (_invDateRange.from != null || _invDateRange.to != null)
            ? '${_invDateRange.from != null ? DateFormat('dd/MM/yyyy').format(_invDateRange.from!) : '...'} - ${_invDateRange.to != null ? DateFormat('dd/MM/yyyy').format(_invDateRange.to!) : '...'}'
            : '';

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(hintText: 'بحث بالمادة، التصنيف أو المواصفة...', prefixIcon: Icon(Icons.search)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: MastoDateRangeBar(range: _invDateRange, onChanged: (r) => setState(() => _invDateRange = r)),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(label: const Text('الكل'), selected: _invCategory == 'all', onSelected: (_) => setState(() => _invCategory = 'all')),
                  ),
                  for (final cat in cleanGroups.keys)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(label: Text(cat), selected: _invCategory == cat, onSelected: (_) => setState(() => _invCategory = cat)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(minimumSize: const Size(0, 38)),
                      onPressed: pdfGroups.isEmpty
                          ? null
                          : () => MastoPdfActions.showOptionsSheet(
                                context: context,
                                title: _invCategory == 'all' ? 'تقرير المخزون الكامل' : 'تقرير مخزون: $_invCategory',
                                fileName: _invCategory == 'all' ? 'inventory_full.pdf' : 'inventory_$_invCategory.pdf',
                                buildBytes: () => MastoInvoicePdfBuilder.buildInventoryReport(
                                  selectedCategory: _invCategory,
                                  groups: pdfGroups,
                                  searchQuery: _query,
                                  dateRangeLabel: dateLabel,
                                ),
                              ),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                      label: Text(
                        _invCategory == 'all' ? 'تحميل PDF الكامل' : 'تحميل PDF ($_invCategory)',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                    onPressed: flatExcel.isEmpty
                        ? null
                        : () => MastoExcelExporter.exportAndShare(
                              fileName: _invCategory == 'all' ? 'inventory_full.xlsx' : 'inventory_$_invCategory.xlsx',
                              sheetName: 'المخزون',
                              headers: ['التصنيف', 'المادة', 'المواصفة', 'وارد (كغ)', 'صادر (كغ)', 'الرصيد (كغ)'],
                              rows: flatExcel,
                            ),
                    icon: const Icon(Icons.table_view_rounded, size: 17),
                    label: const Text('Excel', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: visibleGroups.isEmpty
                  ? Center(child: Text('لا يوجد مخزون مطابق', style: TextStyle(color: context.mastoMutedFg)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                      itemCount: visibleGroups.length,
                      itemBuilder: (_, gi) {
                        final g = visibleGroups[gi];
                        final catTotal = g.value.fold<double>(0, (s, e) => s + e.value.balanceKg);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(color: MastoColors.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${g.key} (${g.value.length})', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                    Text('${fmt.format(catTotal)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              for (final it in g.value)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: MastoPanel(
                                    onTap: () => _openStockHistory(it.key, dateFiltered),
                                    child: Row(
                                      children: [
                                        Expanded(child: Text(it.key, style: const TextStyle(fontWeight: FontWeight.w700))),
                                        Text('${fmt.format(it.value.balanceKg)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                      ],
                                    ),
                                  ),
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
    );
  }

  /// تبويب تسعير الفواتير مع فلترة (بانتظار التسعير / مسعّرة وتحتاج تعديل / الكل) + بحث.
  Widget _buildInvoicePricing() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Invoice>>(
      stream: (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
      builder: (_, snap) {
        final all = snap.data ?? [];
        final pendingCount = all.where((i) => !i.priced).length;
        final pricedCount = all.where((i) => i.priced).length;
        final q = _invoiceSearch.trim().toLowerCase();

        final list = all.where((inv) {
          if (_invoicePriceFilter == 'pending' && inv.priced) return false;
          if (_invoicePriceFilter == 'priced' && !inv.priced) return false;
          if (q.isEmpty) return true;
          return [inv.invoiceNumber, inv.customerName, inv.driverName, inv.vehicleNumber]
              .whereType<String>()
              .any((v) => v.toLowerCase().contains(q));
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                onChanged: (v) => setState(() => _invoiceSearch = v),
                decoration: const InputDecoration(hintText: 'بحث برقم الفاتورة، العميل أو السائق...', prefixIcon: Icon(Icons.search_rounded)),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  for (final (k, l) in [
                    ('pending', 'تحتاج تسعير ($pendingCount)'),
                    ('priced', 'مسعّرة / تعديل ($pricedCount)'),
                    ('all', 'الكل (${all.length})'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(l, style: const TextStyle(fontSize: 12)),
                        selected: _invoicePriceFilter == k,
                        onSelected: (_) => setState(() => _invoicePriceFilter = k),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text('لا توجد فواتير مطابقة للفلتر', style: TextStyle(color: context.mastoMutedFg)))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final inv = list[i];
                        return MastoPanel(
                          onTap: () => _showInvoiceDetails(inv),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(
                                      'الوزن: ${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${fmt.format(inv.pricedTotal ?? 0)})' : 'بانتظار التسعير'}',
                                      style: TextStyle(fontSize: 11, color: inv.priced ? MastoColors.success : MastoColors.accent),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 88,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(minimumSize: const Size(88, 36), padding: EdgeInsets.zero),
                                  onPressed: () => _priceInvoiceDialog(inv),
                                  child: Text(inv.priced ? 'تعديل' : 'تسعير', style: const TextStyle(fontSize: 12)),
                                ),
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
    );
  }

  /// تبويب تسعير البضاعة (الواردات) بنفس فلاتر الفواتير (تحتاج تسعير / مسعّرة للتعديل / الكل).
  Widget _buildPurchasePricing() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: (widget.db.select(widget.db.movements)
            ..where((t) => t.kind.equals('import'))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch(),
      builder: (_, movSnap) => StreamBuilder<List<ImportPurchasePrice>>(
        stream: widget.db.select(widget.db.importPurchasePrices).watch(),
        builder: (_, priceSnap) {
          final priceMap = {for (final p in (priceSnap.data ?? [])) p.movementId: p};
          final lastByMat = <String, double>{};
          final allMoves = (movSnap.data ?? []).where((m) =>
              (m.rollingJobId ?? '').isEmpty &&
              (m.returnOf ?? '').isEmpty &&
              (m.transferId ?? '').isEmpty &&
              m.stockClass != 'scrap' &&
              _purchaseDateRange.contains(m.createdAt)).toList();

          for (final m in allMoves) {
            final p = priceMap[m.id];
            if (p != null && p.unitPrice > 0) {
              lastByMat.putIfAbsent(m.material.trim().toLowerCase(), () => p.unitPrice);
            }
          }

          final pendingCount = allMoves.where((m) => !priceMap.containsKey(m.id)).length;
          final pricedCount = allMoves.where((m) => priceMap.containsKey(m.id)).length;
          final q = _purchaseSearch.trim().toLowerCase();

          final list = allMoves.where((m) {
            final isPriced = priceMap.containsKey(m.id);
            if (_purchasePriceFilter == 'pending' && isPriced) return false;
            if (_purchasePriceFilter == 'priced' && !isPriced) return false;
            if (q.isEmpty) return true;
            return [m.material, m.materialSpec, m.partyName, m.driverName, m.vehicleNumber, m.qrCode]
                .whereType<String>()
                .any((v) => v.toLowerCase().contains(q));
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: TextField(
                  onChanged: (v) => setState(() => _purchaseSearch = v),
                  decoration: const InputDecoration(hintText: 'بحث بالمادة، المورّد، QR أو المركبة...', prefixIcon: Icon(Icons.search_rounded)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: MastoDateRangeBar(range: _purchaseDateRange, onChanged: (r) => setState(() => _purchaseDateRange = r)),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  children: [
                    for (final (k, l) in [
                      ('pending', 'تحتاج تسعير ($pendingCount)'),
                      ('priced', 'مسعّرة / تعديل ($pricedCount)'),
                      ('all', 'الكل (${allMoves.length})'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(l, style: const TextStyle(fontSize: 12)),
                          selected: _purchasePriceFilter == k,
                          onSelected: (_) => setState(() => _purchasePriceFilter = k),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(child: Text('لا توجد واردات مطابقة للفلتر', style: TextStyle(color: context.mastoMutedFg)))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final m = list[i];
                          final existing = priceMap[m.id];
                          final spec = SteelCatalog.displaySpec(m.material, m.materialSpec);
                          return MastoPanel(
                            onTap: () => MastoMovementDetailsSheet.show(context, m),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${m.material}${spec.isNotEmpty ? ' · $spec' : ''}',
                                        style: const TextStyle(fontWeight: FontWeight.w800),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${fmt.format(m.weight)} كغ · ${m.partyName ?? '—'}',
                                        style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                      ),
                                      if (existing != null)
                                        Text(
                                          'مسعّر: ${fmt.format(existing.unitPrice)} / طن (الإجمالي ${fmt.format(existing.totalCost)})',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MastoColors.success),
                                        )
                                      else
                                        const Text('بانتظار التسعير', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MastoColors.accent)),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 86,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(minimumSize: const Size(86, 36), padding: EdgeInsets.zero),
                                    onPressed: () => _pricePurchaseDialog(m, existing, lastByMat[m.material.trim().toLowerCase()]),
                                    child: Text(existing != null ? 'تعديل' : 'تسعير', style: const TextStyle(fontSize: 12)),
                                  ),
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

class _AiKpiPill extends StatelessWidget {
  const _AiKpiPill({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
