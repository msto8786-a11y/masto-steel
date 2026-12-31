import 'dart:convert';
import 'package:drift/drift.dart' show InsertMode, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../core/ai/gemini_assistant_service.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/inventory/coil_stock.dart';
import '../../core/inventory/inventory_math.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';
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
    String? rawContent,
    this.report,
    this.action,
    this.modelLabel,
    this.isError = false,
  }) : rawContent = rawContent ?? text;

  final bool isUser;
  final String text;
  final String rawContent;
  final DateTime time;
  final _AssistantReport? report;
  final _AssistantAction? action;
  final String? modelLabel;
  final bool isError;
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
    this.warehouseId,
    this.onOpenArchive,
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
  final String? warehouseId;
  final VoidCallback? onOpenArchive;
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

  // حالة المساعد الذكي (اتصال مباشر بـ Google Gemini API بدون وضع محلي جامد)
  final _gemini = GeminiAssistantService();
  final _askCtrl = TextEditingController();
  final _chatScrollCtrl = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _aiBusy = false;
  bool _hasGeminiKey = false;
  String _geminiModel = GeminiAssistantService.defaultModel;

  static const _suggestions = [
    'أعطني تقرير PDF كامل للمخزون',
    'حط لي المجاري بالتفصيل بملف PDF',
    'تقرير حركات اليوم PDF',
    'الفواتير بانتظار التسعير PDF',
    'حلل لي الواردات والصادرات هذا الشهر',
    'تقرير الهالك والدرفلة PDF',
  ];

  @override
  void initState() {
    super.initState();
    _loadGeminiConfig();
  }

  Future<void> _loadGeminiConfig() async {
    final key = await _gemini.getApiKey();
    final model = await _gemini.getModel();
    if (mounted) {
      setState(() {
        _hasGeminiKey = key != null && key.isNotEmpty;
        _geminiModel = model;
      });
    }
  }

  Future<void> _openGeminiSettingsDialog() async {
    final existingKey = await _gemini.getApiKey() ?? '';
    var selectedModel = await _gemini.getModel();
    final keyCtrl = TextEditingController(text: existingKey);
    var obscure = true;
    if (!mounted) {
      keyCtrl.dispose();
      return;
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.vpn_key_rounded, color: MastoColors.primary, size: 20),
              SizedBox(width: 8),
              Expanded(child: Text('إعداد مفتاح Gemini API', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'أدخل مفتاح Google Gemini API الخاص بك (يُحفظ مشفّراً على هذا الجهاز فقط ليعمل الذكاء الاصطناعي الحقيقي مباشرة دون قيود).',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keyCtrl,
                  obscureText: obscure,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'GEMINI_API_KEY',
                    hintText: 'AQ... أو AIza...',
                    suffixIcon: IconButton(
                      icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                      onPressed: () => setDlg(() => obscure = !obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: GeminiAssistantService.availableModels.any((m) => m.$1 == selectedModel)
                      ? selectedModel
                      : GeminiAssistantService.defaultModel,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'نموذج الذكاء الاصطناعي'),
                  items: GeminiAssistantService.availableModels
                      .map((m) => DropdownMenuItem(value: m.$1, child: Text(m.$2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedModel = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            if (existingKey.isNotEmpty)
              TextButton(
                onPressed: () async {
                  await _gemini.saveApiKey('');
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('حذف المفتاح', style: TextStyle(color: MastoColors.danger)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton.icon(
              onPressed: () async {
                await _gemini.saveApiKey(keyCtrl.text.trim());
                await _gemini.saveModel(selectedModel);
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              icon: const Icon(Icons.save_rounded, size: 16),
              label: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    keyCtrl.dispose();
    if (saved == true) {
      await _loadGeminiConfig();
      if (mounted) {
        _toast(_hasGeminiKey ? 'تم حفظ مفتاح Gemini بنجاح — جاهز للعمل!' : 'تم حذف المفتاح', _hasGeminiKey ? MastoColors.success : MastoColors.returnAmber);
      }
    }
  }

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

  // ==================== المساعد الذكي الحقيقي (Google Gemini API المباشر) ====================

  Future<void> _sendToAssistant(String text, List<Movement> moves, List<Invoice> invoices, List<RollingJob> jobs) async {
    final q = text.trim();
    if (q.isEmpty || _aiBusy) return;

    if (!_hasGeminiKey) {
      await _openGeminiSettingsDialog();
      if (!_hasGeminiKey) return;
    }

    setState(() {
      _messages.add(_ChatMessage(isUser: true, text: q, time: DateTime.now()));
      _askCtrl.clear();
      _aiBusy = true;
    });
    _scrollChatToBottom();

    try {
      // إرسال المحادثة الكاملة (باستثناء رسائل الخطأ) متضمنة تقارير JSON السابقة ليتمكّن Gemini من تعديلها بدقة
      final history = _messages
          .where((m) => !m.isError)
          .map((m) => (isUser: m.isUser, rawContent: m.rawContent))
          .toList();

      final reply = await _gemini.sendMessage(
        db: widget.db,
        moves: moves,
        invoices: invoices,
        jobs: jobs,
        history: history,
      );

      final parsed = _parseAssistantResponse(reply.text);
      if (mounted) {
        setState(() {
          _messages.add(_ChatMessage(
            isUser: false,
            text: parsed.cleanText,
            rawContent: reply.text,
            time: DateTime.now(),
            report: parsed.report,
            action: parsed.action,
            modelLabel: reply.usedModel,
          ));
        });
      }
    } on GeminiConfigException catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(_ChatMessage(
            isUser: false,
            isError: true,
            text: e.message,
            time: DateTime.now(),
          ));
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(_ChatMessage(
            isUser: false,
            isError: true,
            text: e.toString().replaceFirst('Exception: ', ''),
            time: DateTime.now(),
          ));
        });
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

  void _openStockHistory(InventoryBucket bucket) {
    final fmt = NumberFormat('#,##0.##');
    final related = bucket.movements;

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
              Text(bucket.displayLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 4),
              Text(
                'الرصيد المتبقي: ${fmt.format(bucket.balance)} كغ · ${related.length} حركة',
                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: related.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                  itemBuilder: (_, i) {
                    final m = related[i];
                    final isImp = m.kind == 'import';
                    final isRet = (m.returnOf ?? '').isNotEmpty;
                    final label = isRet ? 'مرتجع' : (isImp ? 'وارد' : 'صادر');
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onTap: () {
                        Navigator.pop(ctx);
                        MastoMovementDetailsSheet.show(context, m, db: widget.db, dio: widget.dio);
                      },
                      title: Text('$label · ${m.partyName ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${m.qrCode ?? 'محلي'} · ${DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal())}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Text(
                        '${isImp ? '+' : '-'}${fmt.format(m.weight)} كغ',
                        style: TextStyle(fontWeight: FontWeight.w900, color: isImp ? MastoColors.success : MastoColors.accent),
                      ),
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

  void _showRollingJobDetails(RollingJob j, {bool highlightScrap = false}) {
    final fmt = NumberFormat('#,##0.##');
    List<Map<String, dynamic>> sheets = const [];
    try {
      final decoded = jsonDecode(j.sheetsJson);
      if (decoded is List) {
        sheets = decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                highlightScrap ? 'تفاصيل هالك الدرفلة · ${j.qrCode}' : 'تفاصيل عملية الدرفلة · ${j.qrCode}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: highlightScrap ? MastoColors.danger : MastoColors.primary,
                ),
              ),
              const SizedBox(height: 12),
              _mgrInfoRow('المادة', j.material),
              _mgrInfoRow('المواصفة', j.materialSpec.isEmpty ? '—' : j.materialSpec),
              _mgrInfoRow('نوع الدرفلة', j.mode == 'full' ? 'كاملة' : 'جزئية'),
              _mgrInfoRow('المستهلك', '${fmt.format(j.consumedWeight)} كغ'),
              _mgrInfoRow('الألواح الناتجة', '${fmt.format(j.outputWeight)} كغ'),
              _mgrInfoRow('المتبقي', '${fmt.format(j.remainingWeight)} كغ'),
              _mgrInfoRow('الهالك', '${fmt.format(j.scrapWeight)} كغ'),
              if (j.scrapNotes.isNotEmpty) _mgrInfoRow('ملاحظة الهالك', j.scrapNotes),
              if (j.createdByName.isNotEmpty) _mgrInfoRow('المنفّذ', j.createdByName),
              _mgrInfoRow('التاريخ', DateFormat('dd/MM/yyyy HH:mm').format(j.createdAt.toLocal())),
              if (sheets.isNotEmpty) ...[
                const Divider(height: 18),
                Text('الألواح المنتجة (${sheets.length} بند)', style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.primary)),
                const SizedBox(height: 6),
                for (var k = 0; k < sheets.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• بند ${k + 1}: سماكة ${sheets[k]['thickness_mm'] ?? '—'} × عرض ${sheets[k]['width_cm'] ?? '—'} × طول ${sheets[k]['length_cm'] ?? '—'} — ${fmt.format((sheets[k]['weight_kg'] as num?) ?? 0)} كغ',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showCoilOrderDetails(CustomerCoilOrder c) {
    final fmt = NumberFormat('#,##0.##');
    final statusLabel = switch (c.status) {
      'received' => 'مستلمة',
      'ready' => 'مفردة (جاهزة للتسليم)',
      'delivered' => 'تم الإخراج / التسليم',
      _ => c.status,
    };
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('تفاصيل أمانة التفريد · ${c.code ?? '—'}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.accent)),
              const SizedBox(height: 12),
              _mgrInfoRow('اسم العميل', c.ownerName),
              _mgrInfoRow('الأبعاد', '${c.thickness} × ${c.width}'),
              _mgrInfoRow('الوزن', '${fmt.format(c.weight)} كغ'),
              _mgrInfoRow('الحالة', statusLabel),
              if (c.notes.isNotEmpty) _mgrInfoRow('الملاحظات', c.notes),
              _mgrInfoRow('تاريخ الاستلام', DateFormat('dd/MM/yyyy HH:mm').format(c.createdAt.toLocal())),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mgrInfoRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(k, style: TextStyle(fontSize: 12, color: context.mastoMutedFg))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }

  void _toast(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  void _openAssistantSettingsCard() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: MastoColors.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.settings_outlined, color: MastoColors.primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('إعدادات المساعد الذكي', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                        Text(
                          _hasGeminiKey ? 'متصل بـ $_geminiModel' : 'لم يتم إدخال مفتاح Gemini API بعد',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _hasGeminiKey ? MastoColors.success : MastoColors.returnAmber,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              MastoPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.vpn_key_rounded,
                          color: _hasGeminiKey ? MastoColors.primary : MastoColors.returnAmber,
                        ),
                        title: const Text('مفتاح Gemini API والنموذج', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        subtitle: Text(
                          _hasGeminiKey ? 'تعديل أو تغيير مفتاح الاتصال' : 'إدخال مفتاح الذكاء الاصطناعي',
                          style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                        ),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: () {
                          Navigator.pop(ctx);
                          _openGeminiSettingsDialog();
                        },
                      ),
                      Divider(height: 1, color: context.mastoBorder),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.refresh_rounded, color: MastoColors.accent),
                        title: const Text('بدء محادثة جديدة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        subtitle: Text(
                          _messages.isEmpty ? 'المحادثة الحالية فارغة' : 'مسح رسائل الجلسة الحالية (${_messages.length})',
                          style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                        ),
                        enabled: _messages.isNotEmpty,
                        onTap: _messages.isEmpty
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                setState(() => _messages.clear());
                              },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _matchesWarehouse(String? whId) {
    final scope = widget.warehouseId?.trim();
    if (scope == null || scope.isEmpty) return true;
    return whId == scope;
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_navIndex) {
      1 => 'المخزون',
      2 => 'تسعير الفواتير',
      3 => 'تسعير البضاعة',
      _ => 'مدير الفرع',
    };

    return StreamBuilder<List<Invoice>>(
      stream: widget.db.select(widget.db.invoices).watch(),
      builder: (_, invSnap) => StreamBuilder<List<Movement>>(
        stream: (widget.db.select(widget.db.movements)..where((t) => t.kind.equals('import'))).watch(),
        builder: (_, impSnap) => StreamBuilder<List<ImportPurchasePrice>>(
          stream: widget.db.select(widget.db.importPurchasePrices).watch(),
          builder: (_, priceSnap) {
            final unpricedInvCount = (invSnap.data ?? const <Invoice>[])
                .where((i) => !i.priced && _matchesWarehouse(i.warehouseId))
                .length;
            final pricedIds = (priceSnap.data ?? const <ImportPurchasePrice>[]).map((p) => p.movementId).toSet();
            final unpricedPurchaseCount = (impSnap.data ?? const <Movement>[])
                .where((m) =>
                    m.ownership == 'owned' &&
                    _matchesWarehouse(m.warehouseId) &&
                    (m.rollingJobId ?? '').isEmpty &&
                    (m.returnOf ?? '').isEmpty &&
                    (m.transferId ?? '').isEmpty &&
                    !isScrapMovement(m) &&
                    !pricedIds.contains(m.id))
                .length;

            return MastoAppShell(
              title: title,
              subtitle: 'المخزون والفواتير والتقارير والمساعد الذكي',
              syncState: widget.syncState,
              pendingCount: widget.pendingSyncCount,
              onSyncTap: () => widget.syncEngine.syncNow(force: true),
              onToggleTheme: widget.onToggleTheme,
              onLogout: widget.onLogout,
              extraActions: [
                if (_navIndex == 0 && _homeTab == 'assistant')
                  IconButton(
                    tooltip: 'إعدادات المساعد الذكي',
                    onPressed: _openAssistantSettingsCard,
                    icon: Icon(
                      Icons.settings_outlined,
                      color: _hasGeminiKey ? null : MastoColors.returnAmber,
                    ),
                  ),
              ],
              bottomNavItems: [
                MastoNavItem(label: 'الرئيسية', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, active: _navIndex == 0, onTap: () => setState(() => _navIndex = 0)),
                MastoNavItem(label: 'المخزون', icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2_rounded, active: _navIndex == 1, onTap: () => setState(() => _navIndex = 1)),
                MastoNavItem(
                  label: 'تسعير الفواتير',
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  active: _navIndex == 2,
                  badgeCount: unpricedInvCount,
                  onTap: () => setState(() => _navIndex = 2),
                ),
                MastoNavItem(
                  label: 'تسعير البضاعة',
                  icon: Icons.price_check_outlined,
                  activeIcon: Icons.price_check_rounded,
                  active: _navIndex == 3,
                  badgeCount: unpricedPurchaseCount,
                  onTap: () => setState(() => _navIndex = 3),
                ),
              ],
              body: switch (_navIndex) {
                1 => _buildInventory(),
                2 => _buildInvoicePricing(),
                3 => _buildPurchasePricing(),
                _ => _buildHome(unpricedInvCount: unpricedInvCount),
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildHome({int unpricedInvCount = 0}) {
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
                ('assistant', 'المساعد الذكي', Icons.auto_awesome_rounded, 0, () => setState(() => _homeTab = 'assistant')),
                ('invoices', 'الفواتير', Icons.receipt_long_outlined, unpricedInvCount, () => setState(() => _homeTab = 'invoices')),
                ('rolling', 'سجل الدرفلة', Icons.layers_outlined, 0, () => setState(() => _homeTab = 'rolling')),
                ('scrap', 'سجل الهالك', Icons.delete_sweep_outlined, 0, () => setState(() => _homeTab = 'scrap')),
                ('daily', 'التقرير اليومي', Icons.today_rounded, 0, () => setState(() => _homeTab = 'daily')),
                ('ledger', 'الوارد والصادر', Icons.table_chart_outlined, 0, widget.onOpenLedger),
                ('returns', 'المرتجعات', Icons.undo_rounded, 0, widget.onOpenReturns),
                ('coils', 'تفريد أمانات', Icons.inventory_outlined, 0, () => setState(() => _homeTab = 'coils')),
                if (widget.onOpenArchive != null) ('archive', 'الأرشيف الداخلي', Icons.archive_outlined, 0, widget.onOpenArchive!),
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
                        mainAxisExtent: 54,
                      ),
                      itemCount: topTabs.length,
                      itemBuilder: (_, i) {
                        final (key, label, icon, badge, onTap) = topTabs[i];
                        final active = _homeTab == key;
                        return Material(
                          color: active ? MastoColors.primary : context.mastoCard,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: active ? MastoColors.primary : context.mastoBorder),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: onTap,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Column(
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
                                if (badge > 0)
                                  Positioned(
                                    top: 4,
                                    left: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      constraints: const BoxConstraints(minWidth: 17),
                                      decoration: BoxDecoration(
                                        color: MastoColors.danger,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        badge > 99 ? '99+' : '$badge',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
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

  /// واجهة المساعد الذكي: نافذة المحادثة المباشرة بدون البطاقة العلوية، مع أيقونة الإعدادات بالزاوية.
  Widget _buildAssistant(List<Movement> moves, List<Invoice> invoices, List<RollingJob> jobs) {
    return Column(
      children: [
        // منطقة المحادثة
        Expanded(
          child: _messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  children: [
                    if (!_hasGeminiKey) ...[
                      MastoPanel(
                        borderColor: MastoColors.primary.withValues(alpha: 0.6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.vpn_key_rounded, color: MastoColors.primary, size: 20),
                                SizedBox(width: 8),
                                Expanded(child: Text('تفعيل الذكاء الاصطناعي (Gemini API)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13))),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'أدخل مفتاح Gemini API مرة واحدة ليتصل المساعد مباشرةً بـ Gemini 3 Flash ويفهم كل طلباتك وتعديلاتك على تقارير PDF و Excel.',
                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              onPressed: _openGeminiSettingsDialog,
                              icon: const Icon(Icons.key_rounded, size: 16),
                              label: const Text('إدخال مفتاح Gemini API الآن'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 4),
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
          border: msg.isUser
              ? null
              : Border.all(color: msg.isError ? MastoColors.danger.withValues(alpha: 0.7) : context.mastoBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  msg.isUser
                      ? 'أنت'
                      : (msg.isError
                          ? 'تنبيه الاتصال'
                          : 'المساعد الذكي${msg.modelLabel != null ? ' (${msg.modelLabel})' : ''}'),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: msg.isUser
                        ? const Color(0xFF14161A)
                        : (msg.isError ? MastoColors.danger : MastoColors.primary),
                  ),
                ),
                Text(
                  DateFormat('HH:mm').format(msg.time),
                  style: TextStyle(fontSize: 9, color: msg.isUser ? Colors.black54 : context.mastoMutedFg),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(msg.text, style: TextStyle(fontSize: 13, height: 1.45, color: fg)),

            if (msg.isError) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 32)),
                  onPressed: _openGeminiSettingsDialog,
                  icon: const Icon(Icons.vpn_key_rounded, size: 15),
                  label: const Text('تعديل مفتاح Gemini', style: TextStyle(fontSize: 11)),
                ),
              ),
            ],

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
            if (!msg.isUser && !msg.isError && msg.report == null) ...[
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
          onTap: () => _showRollingJobDetails(j),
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
              const SizedBox(width: 4),
              Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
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
                      onTap: () => _showRollingJobDetails(j, highlightScrap: true),
                      child: Row(
                        children: [
                          Expanded(child: Text('${j.qrCode} · ${j.material} · ${DateFormat('dd/MM/yyyy').format(j.createdAt.toLocal())}', style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('${fmt.format(j.scrapWeight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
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
      if (!isOperationalMovement(m)) return false;
      final d = m.createdAt.toLocal();
      return !d.isBefore(start) && !d.isAfter(end);
    }).toList();
    final impW = dayMoves.where((m) => m.kind == 'import').fold<double>(0, (s, m) => s + m.weight);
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
                      onTap: () => MastoMovementDetailsSheet.show(context, m, db: widget.db, dio: widget.dio),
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
          onTap: () => _showCoilOrderDetails(c),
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
              const SizedBox(width: 4),
              Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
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
        final allMovements = snap.data ?? [];
        final buckets = InventoryMath.groupInventory(
          allMovements,
          warehouseId: widget.warehouseId,
          fromDate: _invDateRange.from,
          toDate: _invDateRange.to,
          query: _query,
          positiveOnly: true,
        );
        final cleanGroups = <String, List<InventoryBucket>>{};
        for (final b in buckets) {
          cleanGroups.putIfAbsent(b.category, () => []).add(b);
        }
        final visibleGroups = _invCategory == 'all'
            ? cleanGroups.entries.toList()
            : cleanGroups.entries.where((e) => e.key == _invCategory).toList();

        final pdfGroups = visibleGroups
            .map((g) => (
                  category: g.key,
                  items: g.value.map((b) {
                    final shortTitle = SteelCatalog.shortMaterialTitle(
                      b.material,
                      b.spec,
                      stockClass: b.stockClass,
                      isRolled: b.movements.any((m) => (m.rollingJobId ?? '').isNotEmpty),
                    );
                    final dimsSpec = SteelCatalog.dimensionsOnlySpec(b.material, b.spec, stockClass: b.stockClass);
                    return (
                      material: shortTitle,
                      spec: dimsSpec.isEmpty ? (b.spec.isEmpty ? '-' : b.spec) : dimsSpec,
                      movesCount: b.movements.length,
                      importKg: b.inWeight,
                      exportKg: b.outWeight,
                      balanceKg: b.balance,
                    );
                  }).toList(),
                ))
            .toList();
        final flatExcel = <List<dynamic>>[
          for (final g in visibleGroups)
            for (final it in g.value)
              [
                g.key,
                SteelCatalog.shortMaterialTitle(
                  it.material,
                  it.spec,
                  stockClass: it.stockClass,
                  isRolled: it.movements.any((m) => (m.rollingJobId ?? '').isNotEmpty),
                ),
                SteelCatalog.dimensionsOnlySpec(it.material, it.spec, stockClass: it.stockClass).isEmpty
                    ? (it.spec.isEmpty ? '-' : it.spec)
                    : SteelCatalog.dimensionsOnlySpec(it.material, it.spec, stockClass: it.stockClass),
                it.inWeight,
                it.outWeight,
                it.balance,
              ],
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
                        final catTotal = g.value.fold<double>(0, (s, e) => s + e.balance);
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
                                if (it.category == SteelCatalog.coilCategory)
                                  Builder(builder: (_) {
                                    final liveCoils = CoilStock.liveCoils(
                                      it.movements,
                                      allMovements,
                                      warehouseId: widget.warehouseId,
                                      toDate: _invDateRange.to,
                                    );
                                    final liveTotal = liveCoils.fold<double>(0, (s, c) => s + c.remaining);
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: MastoPanel(
                                        padding: EdgeInsets.zero,
                                        child: Material(
                                          type: MaterialType.transparency,
                                          child: Theme(
                                            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                            child: ExpansionTile(
                                              tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                                              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                                              title: Text(it.displayLabel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                              subtitle: Text(
                                                '${liveCoils.length} رولة متوفرة · اضغط لعرض كل رولة وما تبقى منها',
                                                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                              ),
                                              trailing: Text(
                                                '${fmt.format(liveCoils.isNotEmpty ? liveTotal : it.balance)} كغ',
                                                style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                                              ),
                                              children: [
                                                for (final c in liveCoils)
                                                  InkWell(
                                                    onTap: () => MastoMovementDetailsSheet.show(context, c.movement, db: widget.db, dio: widget.dio),
                                                    borderRadius: BorderRadius.circular(8),
                                                    child: Container(
                                                      margin: const EdgeInsets.only(top: 6),
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                      decoration: BoxDecoration(
                                                        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                                        borderRadius: BorderRadius.circular(8),
                                                        border: Border.all(color: context.mastoBorder),
                                                      ),
                                                      child: Row(
                                                        children: [
                                                          Icon(
                                                            Icons.circle,
                                                            size: 10,
                                                            color: c.isPartial ? MastoColors.returnAmber : MastoColors.success,
                                                          ),
                                                          const SizedBox(width: 8),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                              children: [
                                                                Text(
                                                                  '${c.movement.qrCode ?? 'محلي'} · ${c.statusLabel}',
                                                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                                                ),
                                                                Text(
                                                                  c.isPartial
                                                                      ? 'من أصل ${fmt.format(c.original)} كغ · استُهلك ${fmt.format(c.consumed)} كغ'
                                                                      : 'وارد ${DateFormat('dd/MM/yyyy').format(c.movement.createdAt.toLocal())}${(c.movement.partyName ?? '').isNotEmpty ? ' · ${c.movement.partyName}' : ''}',
                                                                  style: TextStyle(fontSize: 10.5, color: context.mastoMutedFg),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          Text(
                                                            '${fmt.format(c.remaining)} كغ',
                                                            style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary, fontSize: 13),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  })
                                else
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: MastoPanel(
                                      onTap: () => _openStockHistory(it),
                                      child: Row(
                                        children: [
                                          Expanded(child: Text(it.displayLabel, style: const TextStyle(fontWeight: FontWeight.w700))),
                                          Text('${fmt.format(it.balance)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                          const SizedBox(width: 4),
                                          Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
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
        final all = (snap.data ?? []).where((i) => _matchesWarehouse(i.warehouseId)).toList();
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
              m.ownership == 'owned' &&
              _matchesWarehouse(m.warehouseId) &&
              (m.rollingJobId ?? '').isEmpty &&
              (m.returnOf ?? '').isEmpty &&
              (m.transferId ?? '').isEmpty &&
              !isScrapMovement(m) &&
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
                            onTap: () => MastoMovementDetailsSheet.show(context, m, db: widget.db, dio: widget.dio),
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
