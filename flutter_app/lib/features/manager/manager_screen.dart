import 'dart:convert';
import 'package:drift/drift.dart' show InsertMode, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../core/ai/gemini_assistant_service.dart';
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

/// ظˆط§ط¬ظ‡ط© ظ…ط¯ظٹط± ط§ظ„ظپط±ط¹ ط§ظ„ظ…ط·ط§ط¨ظ‚ط© ظ„ظ„ظ…ظˆظ‚ط¹ ظˆط§ظ„ظ…ط·ظˆظ‘ط±ط©:
/// - ظپظ„طھط±ط© ط§ظ„ظپظˆط§طھظٹط± (ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط³ط¹ظٹط± / ظ…ط³ط¹ظ‘ط±ط© ظ„ظ„طھط¹ط¯ظٹظ„ / ط§ظ„ظƒظ„) + ظ†ظپط³ ط§ظ„ظپظ„ط§طھط± ظ„طھط³ط¹ظٹط± ط§ظ„ط¨ط¶ط§ط¹ط©.
/// - ط¥ط¸ظ‡ط§ط± ظƒط§ظ…ظ„ ظ…ظˆط§طµظپط§طھ ظˆظˆط²ظ† ظˆط¹ط¯ط¯ ظƒظ„ ط¨ظ†ط¯ ط¹ظ†ط¯ طھط³ط¹ظٹط± ط§ظ„ظپظˆط§طھظٹط± ظ…طھط¹ط¯ط¯ط© ط§ظ„ط¨ظ†ظˆط¯ (ط¨ط¯ظ„ط§ظ‹ ظ…ظ† ط§ظ„ظ…ظ„ط§ط­ط¸ط§طھ).
/// - ظ…ط³ط§ط¹ط¯ ط°ظƒظٹ ظ…ط±طھط¨ط· ط¨ط®ط§ط¯ظ… ط§ظ„ظ€ VPS ط¨طھطµظ…ظٹظ… ظ…ط­ط§ط¯ط«ط© ط­ط¯ظٹط« + طھظ†ظپظٹط° ط§ظ„ط£ظˆط§ظ…ط± ظ…ط¹ ط¨ط·ط§ظ‚ط© طھط£ظƒظٹط¯ ظپظˆط±ظٹط© + طھظˆظ„ظٹط¯ PDF/Excel.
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

  // ظپظ„ط§طھط± طھط³ط¹ظٹط± ط§ظ„ظپظˆط§طھظٹط± ظˆطھط³ط¹ظٹط± ط§ظ„ط¨ط¶ط§ط¹ط©
  String _invoicePriceFilter = 'pending'; // pending | priced | all
  String _invoiceSearch = '';
  String _purchasePriceFilter = 'pending'; // pending | priced | all
  String _purchaseSearch = '';
  MastoDateRange _purchaseDateRange = const MastoDateRange();

  // ط­ط§ظ„ط© ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ (ط§طھطµط§ظ„ ظ…ط¨ط§ط´ط± ط¨ظ€ Google Gemini API ط¨ط¯ظˆظ† ظˆط¶ط¹ ظ…ط­ظ„ظٹ ط¬ط§ظ…ط¯)
  final _gemini = GeminiAssistantService();
  final _askCtrl = TextEditingController();
  final _chatScrollCtrl = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _aiBusy = false;
  bool _hasGeminiKey = false;
  String _geminiModel = GeminiAssistantService.defaultModel;

  static const _suggestions = [
    'ط£ط¹ط·ظ†ظٹ طھظ‚ط±ظٹط± PDF ظƒط§ظ…ظ„ ظ„ظ„ظ…ط®ط²ظˆظ†',
    'ط­ط· ظ„ظٹ ط§ظ„ظ…ط¬ط§ط±ظٹ ط¨ط§ظ„طھظپطµظٹظ„ ط¨ظ…ظ„ظپ PDF',
    'طھظ‚ط±ظٹط± ط­ط±ظƒط§طھ ط§ظ„ظٹظˆظ… PDF',
    'ط§ظ„ظپظˆط§طھظٹط± ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط³ط¹ظٹط± PDF',
    'ط­ظ„ظ„ ظ„ظٹ ط§ظ„ظˆط§ط±ط¯ط§طھ ظˆط§ظ„طµط§ط¯ط±ط§طھ ظ‡ط°ط§ ط§ظ„ط´ظ‡ط±',
    'طھظ‚ط±ظٹط± ط§ظ„ظ‡ط§ظ„ظƒ ظˆط§ظ„ط¯ط±ظپظ„ط© PDF',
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
              Expanded(child: Text('ط¥ط¹ط¯ط§ط¯ ظ…ظپطھط§ط­ Gemini API', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'ط£ط¯ط®ظ„ ظ…ظپطھط§ط­ Google Gemini API ط§ظ„ط®ط§طµ ط¨ظƒ (ظٹظڈط­ظپط¸ ظ…ط´ظپظ‘ط±ط§ظ‹ ط¹ظ„ظ‰ ظ‡ط°ط§ ط§ظ„ط¬ظ‡ط§ط² ظپظ‚ط· ظ„ظٹط¹ظ…ظ„ ط§ظ„ط°ظƒط§ط، ط§ظ„ط§طµط·ظ†ط§ط¹ظٹ ط§ظ„ط­ظ‚ظٹظ‚ظٹ ظ…ط¨ط§ط´ط±ط© ط¯ظˆظ† ظ‚ظٹظˆط¯).',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keyCtrl,
                  obscureText: obscure,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'GEMINI_API_KEY',
                    hintText: 'AIzaSy...',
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
                  decoration: const InputDecoration(labelText: 'ظ†ظ…ظˆط°ط¬ ط§ظ„ط°ظƒط§ط، ط§ظ„ط§طµط·ظ†ط§ط¹ظٹ'),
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
                child: const Text('ط­ط°ظپ ط§ظ„ظ…ظپطھط§ط­', style: TextStyle(color: MastoColors.danger)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ط¥ظ„ط؛ط§ط،')),
            ElevatedButton.icon(
              onPressed: () async {
                await _gemini.saveApiKey(keyCtrl.text.trim());
                await _gemini.saveModel(selectedModel);
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              icon: const Icon(Icons.save_rounded, size: 16),
              label: const Text('ط­ظپط¸'),
            ),
          ],
        ),
      ),
    );
    keyCtrl.dispose();
    if (saved == true) {
      await _loadGeminiConfig();
      if (mounted) {
        _toast(_hasGeminiKey ? 'طھظ… ط­ظپط¸ ظ…ظپطھط§ط­ Gemini ط¨ظ†ط¬ط§ط­ â€” ط¬ط§ظ‡ط² ظ„ظ„ط¹ظ…ظ„!' : 'طھظ… ط­ط°ظپ ط§ظ„ظ…ظپطھط§ط­', _hasGeminiKey ? MastoColors.success : MastoColors.returnAmber);
      }
    }
  }

  @override
  void dispose() {
    _askCtrl.dispose();
    _chatScrollCtrl.dispose();
    super.dispose();
  }

  /// ط¬ظ„ط¨ ط¨ظ†ظˆط¯ ط§ظ„ظپط§طھظˆط±ط© ظ…ط­ظ„ظٹط§ظ‹ ظ…ط¹ ط³ط­ط¨ ظپظˆط±ظٹ ظ…ظ† ط§ظ„ط³ظٹط±ظپط± ط¥ظ† ظ„ظ… طھظƒظ† ظ…ظˆط¬ظˆط¯ط© ظپظٹ Drift.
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

  // ==================== ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ ط§ظ„ط­ظ‚ظٹظ‚ظٹ (Google Gemini API ط§ظ„ظ…ط¨ط§ط´ط±) ====================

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
      // ط¥ط±ط³ط§ظ„ ط§ظ„ظ…ط­ط§ط¯ط«ط© ط§ظ„ظƒط§ظ…ظ„ط© (ط¨ط§ط³طھط«ظ†ط§ط، ط±ط³ط§ط¦ظ„ ط§ظ„ط®ط·ط£) ظ…طھط¶ظ…ظ†ط© طھظ‚ط§ط±ظٹط± JSON ط§ظ„ط³ط§ط¨ظ‚ط© ظ„ظٹطھظ…ظƒظ‘ظ† Gemini ظ…ظ† طھط¹ط¯ظٹظ„ظ‡ط§ ط¨ط¯ظ‚ط©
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
              title: obj['title']?.toString() ?? 'طھظ‚ط±ظٹط± ظ…ط³ط·ظˆ ط³طھظٹظ„',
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
            title: map['title']?.toString() ?? 'طھظ†ظپظٹط° ط£ظ…ط±',
            summary: map['summary']?.toString() ?? '',
            raw: map,
          );
        }
      } catch (_) {}
      clean = clean.replaceFirst(actionMatch.group(0)!, '').trim();
    }

    if (clean.isEmpty) {
      clean = action != null ? 'ط¬ظ‡ظ‘ط²طھ ظ„ظƒ ط§ظ„ط£ظ…ط± ط§ظ„ظ…ط·ظ„ظˆط¨ ط£ط¯ظ†ط§ظ‡ â€” ط§ط¶ط؛ط· طھط£ظƒظٹط¯ ظ„ظ„طھظ†ظپظٹط°:' : 'ط¥ظ„ظٹظƒ ط§ظ„طھظ‚ط±ظٹط± ط§ظ„ظ…ط·ظ„ظˆط¨:';
    }
    return (cleanText: clean, report: report, action: action);
  }

  /// طھظ†ظپظٹط° ط£ظ…ط± ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ ط¨ط¹ط¯ ط¶ط؛ط· ط§ظ„ظ…ط¯ظٹط± ط¹ظ„ظ‰ ط²ط± "طھط£ظƒظٹط¯ ظˆطھظ†ظپظٹط° ط§ظ„ط¢ظ†".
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
            _toast('ط¨ظٹط§ظ†ط§طھ طھط³ط¹ظٹط± ط§ظ„ظپط§طھظˆط±ط© ط؛ظٹط± ظ…ظƒطھظ…ظ„ط©', MastoColors.danger);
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
          _toast('طھظ… ط§ط¹طھظ…ط§ط¯ ط£ظ…ط± طھط³ط¹ظٹط± ط§ظ„ظپط§طھظˆط±ط© ظˆظ…ط²ط§ظ…ظ†طھظ‡', MastoColors.success);
          return;

        case 'price_purchase':
          final movId = act.raw['movement_id']?.toString() ?? '';
          final unitPrice = (act.raw['unit_price'] as num?)?.toDouble() ?? -1;
          if (movId.isEmpty || unitPrice < 0) {
            _toast('ط¨ظٹط§ظ†ط§طھ طھط³ط¹ظٹط± ط§ظ„ظˆط§ط±ط¯ ط؛ظٹط± ظ…ظƒطھظ…ظ„ط©', MastoColors.danger);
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
          _toast('طھظ… ط§ط¹طھظ…ط§ط¯ طھط³ط¹ظٹط± ط§ظ„ط¨ط¶ط§ط¹ط© ظˆظ…ط²ط§ظ…ظ†طھظ‡', MastoColors.success);
          return;
      }
    } catch (e) {
      _toast('طھط¹ط°ظ‘ط± طھظ†ظپظٹط° ط§ظ„ط£ظ…ط±: ${DioClient.formatError(e)}', MastoColors.danger);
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

  // ==================== طھط³ط¹ظٹط± ط§ظ„ظپظˆط§طھظٹط± (ظ…ط¹ ط§ظ„ظ…ظˆط§طµظپط§طھ ط§ظ„ظƒط§ظ…ظ„ط© ظ„ظƒظ„ ط¨ظ†ط¯) ====================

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
              Text('ظپط§طھظˆط±ط© ${inv.invoiceNumber ?? 'ظ…ط­ظ„ظٹ'} â€” ${inv.customerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 8),
              Text('ط§ظ„ظˆط²ظ†: ${fmt.format(inv.total)} ظƒط؛ آ· ${inv.priced ? 'ظ…ط³ط¹ظ‘ط±ط© (${fmt.format(inv.pricedTotal ?? 0)})' : 'ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط³ط¹ظٹط±'}'),
              Text('ط§ظ„ط³ط§ط¦ظ‚: ${inv.driverName ?? 'â€”'} آ· ط§ظ„ظ…ط±ظƒط¨ط©: ${inv.vehicleNumber ?? 'â€”'}'),
              Text('ط§ظ„طھط§ط±ظٹط®: ${DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal())}'),
              const Divider(height: 18),
              if (items.isEmpty)
                Text('ظ„ط§ طھظˆط¬ط¯ ط¨ظ†ظˆط¯ ظ…ط­ظ…ظ‘ظ„ط© ظ„ظ‡ط°ظ‡ ط§ظ„ظپط§طھظˆط±ط© ط¨ط¹ط¯', style: TextStyle(color: context.mastoMutedFg))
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
                              Text('${fmt.format(items[idx].weight ?? 0)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900)),
                            ],
                          ),
                          if (SteelCatalog.displaySpec(items[idx].material, items[idx].materialSpec).isNotEmpty)
                            Text(
                              'ط§ظ„ظ…ظˆط§طµظپط©: ${SteelCatalog.displaySpec(items[idx].material, items[idx].materialSpec)}',
                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                            ),
                          if (items[idx].unitPrice != null)
                            Text(
                              'ط³ط¹ط± ط§ظ„ط·ظ†: ${fmt.format(items[idx].unitPrice)} آ· ط§ظ„ط¥ط¬ظ…ط§ظ„ظٹ: ${fmt.format(items[idx].lineTotal ?? 0)}',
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
                label: Text(inv.priced ? 'طھط¹ط¯ظٹظ„ ط§ظ„طھط³ط¹ظٹط±' : 'طھط³ط¹ظٹط± ط§ظ„ظپط§طھظˆط±ط© ط§ظ„ط¢ظ†'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// ظ†ط§ظپط°ط© طھط³ط¹ظٹط± ط§ظ„ظپط§طھظˆط±ط© â€” طھط¹ط±ط¶ ظƒظ„ ط¨ظ†ط¯ ظ…ط¹ ظ…ظˆط§طµظپط§طھظ‡ ط§ظ„ظƒط§ظ…ظ„ط© ظˆظˆط²ظ†ظ‡ ظˆط¹ط¯ط¯ظ‡ ظˆط¢ط®ط± ط³ط¹ط± ظˆط¥ط¬ظ…ط§ظ„ظٹ ط§ظ„ط³ط·ط± ظپظˆط±ظٹط§ظ‹.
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
                        '${inv.priced ? 'طھط¹ط¯ظٹظ„ طھط³ط¹ظٹط± ط§ظ„ظپط§طھظˆط±ط©' : 'طھط³ط¹ظٹط± ط§ظ„ظپط§طھظˆط±ط©'} ${inv.invoiceNumber ?? ''}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                      ),
                      Text(
                        'ط§ظ„ط¹ظ…ظٹظ„: ${inv.customerName} آ· ط§ظ„ظˆط²ظ† ط§ظ„ط¥ط¬ظ…ط§ظ„ظٹ: ${fmt.format(inv.total)} ظƒط؛ آ· ${items.length} ط¨ظ†ط¯',
                        style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                      ),
                      const SizedBox(height: 12),
                      if (items.isEmpty)
                        MastoPanel(
                          borderColor: MastoColors.returnAmber,
                          child: const Text(
                            'ظ„ظ… طھظڈط³ط­ظژط¨ ط¨ظ†ظˆط¯ ظ‡ط°ظ‡ ط§ظ„ظپط§طھظˆط±ط© ط¨ط¹ط¯ â€” ط§ط¶ط؛ط· ط²ط± ط§ظ„ظ…ط²ط§ظ…ظ†ط© ظپظٹ ط§ظ„ط£ط¹ظ„ظ‰ ط«ظ… ط£ط¹ط¯ ظپطھط­ ط§ظ„ظپط§طھظˆط±ط©.',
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
                                  decoration: const InputDecoration(labelText: 'ط³ط¹ط± ط·ظ† ظ…ظˆط­ظ‘ط¯ ظ„ط¬ظ…ظٹط¹ ط§ظ„ط¨ظ†ظˆط¯', isDense: true),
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
                                child: const Text('طھط·ط¨ظٹظ‚ ظ„ظ„ظƒظ„'),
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
                                              spec.isNotEmpty ? 'ط§ظ„ظ…ظˆط§طµظپط©: $spec' : 'ط§ظ„ظ…ظˆط§طµظپط©: â€”',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MastoColors.primary),
                                            ),
                                            Text(
                                              'ط§ظ„ظˆط²ظ†: ${fmt.format(weight)} ظƒط؛${it.quantity != null && it.quantity! > 0 ? ' آ· ط§ظ„ط¹ط¯ط¯: ${fmt.format(it.quantity)}' : ''}',
                                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (lastP != null)
                                        ActionChip(
                                          label: Text('ط¢ط®ط± ط³ط¹ط±: ${fmt.format(lastP)}', style: const TextStyle(fontSize: 11)),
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
                                          decoration: const InputDecoration(labelText: 'ط³ط¹ط± ط§ظ„ط·ظ† *', isDense: true),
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
                                              Text('ط§ظ„ط¥ط¬ظ…ط§ظ„ظٹ', style: TextStyle(fontSize: 10, color: context.mastoMutedFg)),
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
                              const Text('ط§ظ„ظ…ط¨ظ„ط؛ ط§ظ„ط¥ط¬ظ…ط§ظ„ظٹ ظ„ظ„ظپط§طھظˆط±ط©', style: TextStyle(fontWeight: FontWeight.w800)),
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
                            labelText: 'ط³ط¨ط¨ طھط¹ط¯ظٹظ„ ط§ظ„ط³ط¹ط± (3 ط£ط­ط±ظپ ط¹ظ„ظ‰ ط§ظ„ط£ظ‚ظ„) *',
                            hintText: 'ظ…ط«ط§ظ„: طھط¹ط¯ظٹظ„ ط³ط¹ط± ط§ظ„ط·ظ† ط­ط³ط¨ ط§ظ„ط§طھظپط§ظ‚ ط§ظ„ط¬ط¯ظٹط¯',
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
                                    _toast('ط£ط¯ط®ظ„ ط³ط¹ط± ط§ظ„ط·ظ† ظ„ظ„ط¨ظ†ط¯: ${it.material}', MastoColors.danger);
                                    return;
                                  }
                                }
                                if (inv.priced && reasonCtrl.text.trim().length < 3) {
                                  _toast('ط§ظƒطھط¨ ط³ط¨ط¨ طھط¹ط¯ظٹظ„ ط§ظ„ط³ط¹ط± (3 ط£ط­ط±ظپ ط¹ظ„ظ‰ ط§ظ„ط£ظ‚ظ„)', MastoColors.danger);
                                  return;
                                }
                                Navigator.pop(ctx, true);
                              },
                        icon: const Icon(Icons.check_rounded),
                        label: Text(inv.priced ? 'ط­ظپط¸ ط§ظ„طھط¹ط¯ظٹظ„ ظˆط¥ط±ط³ط§ظ„ظ‡ ظ„ظ„ظ…ط­ط§ط³ط¨' : 'ط§ط¹طھظ…ط§ط¯ ط§ظ„طھط³ط¹ظٹط± ظˆط¥ط±ط³ط§ظ„ظ‡ ظ„ظ„ظ…ط­ط§ط³ط¨'),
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
      _toast('طھظ… ط­ظپط¸ ط§ظ„طھط³ط¹ظٹط± ظˆط¥ط±ط³ط§ظ„ظ‡ ظ„ظ„ظ…ط­ط§ط³ط¨', MastoColors.success);
    }
    for (final c in controllers.values) {
      c.dispose();
    }
    bulkCtrl.dispose();
    reasonCtrl.dispose();
  }

  // ==================== طھط³ط¹ظٹط± ط§ظ„ط¨ط¶ط§ط¹ط© (ط§ظ„ظˆط§ط±ط¯ط§طھ) ====================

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
                      '${existing != null ? 'طھط¹ط¯ظٹظ„ ط³ط¹ط± ط´ط±ط§ط، ط§ظ„ظˆط§ط±ط¯' : 'طھط³ط¹ظٹط± ط´ط±ط§ط، ط§ظ„ظˆط§ط±ط¯'} ${m.qrCode ?? ''}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                    ),
                    const SizedBox(height: 8),
                    MastoPanel(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${m.material} آ· ${fmt.format(m.weight)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w800)),
                          if (spec.isNotEmpty) Text('ط§ظ„ظ…ظˆط§طµظپط©: $spec', style: const TextStyle(fontSize: 12, color: MastoColors.primary)),
                          Text('ط§ظ„ظ…ظˆط±ظ‘ط¯: ${m.partyName ?? 'â€”'} آ· ${m.driverName ?? 'â€”'} / ${m.vehicleNumber ?? 'â€”'}', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (lastPrice != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: ActionChip(
                          label: Text('ط¢ط®ط± ط³ط¹ط± ط´ط±ط§ط،: ${fmt.format(lastPrice)} / ط·ظ†'),
                          onPressed: () => setS(() => priceCtrl.text = lastPrice.toString()),
                        ),
                      ),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setS(() {}),
                      decoration: const InputDecoration(labelText: 'ط³ط¹ط± ط´ط±ط§ط، ط§ظ„ط·ظ† *'),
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
                          const Text('ط§ظ„طھظƒظ„ظپط© ط§ظ„ط¥ط¬ظ…ط§ظ„ظٹط© ظ„ظ„ظˆط§ط±ط¯', style: TextStyle(fontWeight: FontWeight.w800)),
                          Text(fmt.format(cost), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ظ…ظ„ط§ط­ط¸ط§طھ (ط§ط®طھظٹط§ط±ظٹ)')),
                    if (existing != null) ...[
                      const SizedBox(height: 10),
                      TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'ط³ط¨ط¨ طھط¹ط¯ظٹظ„ ط³ط¹ط± ط§ظ„ط´ط±ط§ط، (3 ط£ط­ط±ظپ ط¹ظ„ظ‰ ط§ظ„ط£ظ‚ظ„) *')),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: () {
                        final v = double.tryParse(priceCtrl.text.trim());
                        if (v == null || v < 0) {
                          _toast('ط£ط¯ط®ظ„ ط³ط¹ط± ط´ط±ط§ط، طµط­ظٹط­', MastoColors.danger);
                          return;
                        }
                        if (existing != null && reasonCtrl.text.trim().length < 3) {
                          _toast('ط§ظƒطھط¨ ط³ط¨ط¨ طھط¹ط¯ظٹظ„ ط§ظ„ط³ط¹ط± (3 ط£ط­ط±ظپ ط¹ظ„ظ‰ ط§ظ„ط£ظ‚ظ„)', MastoColors.danger);
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(existing != null ? 'ط­ظپط¸ طھط¹ط¯ظٹظ„ ط³ط¹ط± ط§ظ„ط´ط±ط§ط،' : 'ط§ط¹طھظ…ط§ط¯ ط³ط¹ط± ط§ظ„ط´ط±ط§ط،'),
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
      _toast('طھظ… ط­ظپط¸ ط³ط¹ط± ط§ظ„ط´ط±ط§ط، ظˆط¥ط¯ط±ط§ط¬ظ‡ ظ„ظ„ظ…ط²ط§ظ…ظ†ط©', MastoColors.success);
    }
    priceCtrl.dispose();
    notesCtrl.dispose();
    reasonCtrl.dispose();
  }

  void _openStockHistory(String key, List<Movement> filteredMovements) {
    final fmt = NumberFormat('#,##0.##');
    final related = filteredMovements
        .where((m) => m.stockClass != 'scrap' && '${m.material} آ· ${m.materialSpec ?? 'â€”'}' == key)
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
                      title: Text('${isImp ? 'ظˆط§ط±ط¯' : 'طµط§ط¯ط±'} آ· ${m.partyName ?? 'â€”'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal()), style: const TextStyle(fontSize: 11)),
                      trailing: Text('${isImp ? '+' : '-'}${fmt.format(m.weight)} ظƒط؛', style: TextStyle(fontWeight: FontWeight.w900, color: isImp ? MastoColors.success : MastoColors.accent)),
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
      1 => 'ط§ظ„ظ…ط®ط²ظˆظ†',
      2 => 'طھط³ط¹ظٹط± ط§ظ„ظپظˆط§طھظٹط±',
      3 => 'طھط³ط¹ظٹط± ط§ظ„ط¨ط¶ط§ط¹ط©',
      _ => 'ظ…ط¯ظٹط± ط§ظ„ظپط±ط¹',
    };

    return MastoAppShell(
      title: title,
      subtitle: 'ط§ظ„ظ…ط®ط²ظˆظ† ظˆط§ظ„ظپظˆط§طھظٹط± ظˆط§ظ„طھظ‚ط§ط±ظٹط± ظˆط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ',
      syncState: widget.syncState,
      pendingCount: widget.pendingSyncCount,
      onSyncTap: () => widget.syncEngine.syncNow(force: true),
      onToggleTheme: widget.onToggleTheme,
      onLogout: widget.onLogout,
      bottomNavItems: [
        MastoNavItem(label: 'ط§ظ„ط±ط¦ظٹط³ظٹط©', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, active: _navIndex == 0, onTap: () => setState(() => _navIndex = 0)),
        MastoNavItem(label: 'ط§ظ„ظ…ط®ط²ظˆظ†', icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2_rounded, active: _navIndex == 1, onTap: () => setState(() => _navIndex = 1)),
        MastoNavItem(label: 'طھط³ط¹ظٹط± ط§ظ„ظپظˆط§طھظٹط±', icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded, active: _navIndex == 2, onTap: () => setState(() => _navIndex = 2)),
        MastoNavItem(label: 'طھط³ط¹ظٹط± ط§ظ„ط¨ط¶ط§ط¹ط©', icon: Icons.price_check_outlined, activeIcon: Icons.price_check_rounded, active: _navIndex == 3, onTap: () => setState(() => _navIndex = 3)),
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
                ('assistant', 'ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ', Icons.auto_awesome_rounded, () => setState(() => _homeTab = 'assistant')),
                ('invoices', 'ط§ظ„ظپظˆط§طھظٹط±', Icons.receipt_long_outlined, () => setState(() => _homeTab = 'invoices')),
                ('rolling', 'ط³ط¬ظ„ ط§ظ„ط¯ط±ظپظ„ط©', Icons.layers_outlined, () => setState(() => _homeTab = 'rolling')),
                ('scrap', 'ط³ط¬ظ„ ط§ظ„ظ‡ط§ظ„ظƒ', Icons.delete_sweep_outlined, () => setState(() => _homeTab = 'scrap')),
                ('daily', 'ط§ظ„طھظ‚ط±ظٹط± ط§ظ„ظٹظˆظ…ظٹ', Icons.today_rounded, () => setState(() => _homeTab = 'daily')),
                ('ledger', 'ط§ظ„ظˆط§ط±ط¯ ظˆط§ظ„طµط§ط¯ط±', Icons.table_chart_outlined, widget.onOpenLedger),
                ('returns', 'ط§ظ„ظ…ط±طھط¬ط¹ط§طھ', Icons.undo_rounded, widget.onOpenReturns),
                ('coils', 'طھظپط±ظٹط¯ ط£ظ…ط§ظ†ط§طھ', Icons.inventory_outlined, () => setState(() => _homeTab = 'coils')),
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

  /// ظˆط§ط¬ظ‡ط© ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ ط§ظ„ظ…ط­ط³ظ‘ظ†ط© ط¨طµط±ظٹط§ظ‹ ظ…ط¹ ظپظ‚ط§ط¹ط§طھ ظ…ط­ط§ط¯ط«ط© + طھظ‚ط§ط±ظٹط± PDF/Excel + ط¨ط·ط§ظ‚ط§طھ طھط£ظƒظٹط¯ ط§ظ„ط£ظˆط§ظ…ط±.
  Widget _buildAssistant(List<Movement> moves, List<Invoice> invoices, List<RollingJob> jobs) {
    final fmt = NumberFormat('#,##0.##');
    final unpricedInv = invoices.where((i) => !i.priced).length;
    final totalStock = moves.where((m) => m.stockClass != 'scrap').fold<double>(0, (s, m) => s + (m.kind == 'import' ? m.weight : -m.weight));
    final totalScrap = jobs.fold<double>(0, (s, j) => s + j.scrapWeight);

    return Column(
      children: [
        // ط¨ط·ط§ظ‚ط© ط§ظ„ط±ط£ط³ ط§ظ„ط°ظƒظٹط© + ظ…ط¤ط´ط±ط§طھ ط³ط±ظٹط¹ط©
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('ظ…ط³ط§ط¹ط¯ ظ…ط³ط·ظˆ ط³طھظٹظ„ ط§ظ„ط°ظƒظٹ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
                          Text(
                            _hasGeminiKey ? 'ظ…طھطµظ„ ط¨ظ€ $_geminiModel â€¢ ط¬ط§ظ‡ط² ظ„ظ„طھظ‚ط§ط±ظٹط± ظˆط§ظ„طھط¹ط¯ظٹظ„' : 'ط£ط¯ط®ظ„ ظ…ظپطھط§ط­ Gemini API ظ„طھظپط¹ظٹظ„ ط§ظ„ط°ظƒط§ط، ط§ظ„ط­ظ‚ظٹظ‚ظٹ',
                            style: TextStyle(color: _hasGeminiKey ? const Color(0xFF86EFAC) : const Color(0xFFFDE047), fontSize: 10, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'ط¥ط¹ط¯ط§ط¯ ظ…ظپطھط§ط­ Gemini API',
                      visualDensity: VisualDensity.compact,
                      onPressed: _openGeminiSettingsDialog,
                      icon: Icon(
                        Icons.vpn_key_rounded,
                        color: _hasGeminiKey ? MastoColors.primary : const Color(0xFFFDE047),
                        size: 19,
                      ),
                    ),
                    if (_messages.isNotEmpty)
                      IconButton(
                        tooltip: 'ظ…ط­ط§ط¯ط«ط© ط¬ط¯ظٹط¯ط©',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _messages.clear()),
                        icon: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 18),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _AiKpiPill(label: 'ط§ظ„ظ…ط®ط²ظˆظ†', value: '${fmt.format(totalStock)} ظƒط؛', color: MastoColors.primary),
                    const SizedBox(width: 6),
                    _AiKpiPill(label: 'ظ„ظ„طھط³ط¹ظٹط±', value: '$unpricedInv ظپط§طھظˆط±ط©', color: MastoColors.accent),
                    const SizedBox(width: 6),
                    _AiKpiPill(label: 'ط§ظ„ظ‡ط§ظ„ظƒ', value: '${fmt.format(totalScrap)} ظƒط؛', color: MastoColors.danger),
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
                                  const Text('ط§ظ„ط±ط³ظˆظ… ط§ظ„ط¨ظٹط§ظ†ظٹط© ظˆطھظ†ط¨ظٹظ‡ط§طھ ط§ظ„ظ…ط®ط²ظˆظ†', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                  const SizedBox(height: 12),
                                  ManagerChartsSection(movements: moves),
                                ],
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.bar_chart_rounded, size: 15, color: MastoColors.primary),
                        label: const Text('ط§ظ„ط±ط³ظˆظ… ط§ظ„ط¨ظٹط§ظ†ظٹط©', style: TextStyle(fontSize: 11)),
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
                        label: const Text('ظƒط´ظپ ط­ط³ط§ط¨', style: TextStyle(fontSize: 11)),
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
                        label: const Text('ط§ظ„ط­ط§ط³ط¨ط©', style: TextStyle(fontSize: 11)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // ظ…ظ†ط·ظ‚ط© ط§ظ„ظ…ط­ط§ط¯ط«ط©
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
                                Expanded(child: Text('طھظپط¹ظٹظ„ ط§ظ„ط°ظƒط§ط، ط§ظ„ط§طµط·ظ†ط§ط¹ظٹ (Gemini API)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13))),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'ط£ط¯ط®ظ„ ظ…ظپطھط§ط­ Gemini API ظ…ط±ط© ظˆط§ط­ط¯ط© ظ„ظٹطھطµظ„ ط§ظ„ظ…ط³ط§ط¹ط¯ ظ…ط¨ط§ط´ط±ط©ظ‹ ط¨ظ€ Gemini 2.5 Flash ظˆظٹظپظ‡ظ… ظƒظ„ ط·ظ„ط¨ط§طھظƒ ظˆطھط¹ط¯ظٹظ„ط§طھظƒ ط¹ظ„ظ‰ طھظ‚ط§ط±ظٹط± PDF ظˆ Excel.',
                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              onPressed: _openGeminiSettingsDialog,
                              icon: const Icon(Icons.key_rounded, size: 16),
                              label: const Text('ط¥ط¯ط®ط§ظ„ ظ…ظپطھط§ط­ Gemini API ط§ظ„ط¢ظ†'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 4),
                    Center(
                      child: Text(
                        'ط¬ط±ظ‘ط¨ ط£ط­ط¯ ط§ظ„ط£ظˆط§ظ…ط± ط§ظ„ط³ط±ظٹط¹ط© ط£ظˆ ط§ظƒطھط¨ ط·ظ„ط¨ظƒ ظ…ط¨ط§ط´ط±ط©ظ‹:',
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
                              Text('ط¬ط§ط±ظٹ ط§ظ„طھط­ظ„ظٹظ„ ظˆطھط¬ظ‡ظٹط² ط§ظ„ط±ط¯...', style: TextStyle(fontSize: 12)),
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

        // ط´ط±ظٹط· ط§ظ„ط¥ط¯ط®ط§ظ„ ط§ظ„ط³ظپظ„ظٹ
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
                    hintText: 'ط§ط³ط£ظ„ ط£ظˆ ط§ط·ظ„ط¨ ط£ظ…ط±ط§ظ‹ (ظ…ط«ظ„: ط³ط¹ظ‘ط± ظپط§طھظˆط±ط© ط£ظˆ ط£ظ†ط´ط¦ طھظ‚ط±ظٹط± PDF)...',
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
                      ? 'ط£ظ†طھ'
                      : (msg.isError
                          ? 'طھظ†ط¨ظٹظ‡ ط§ظ„ط§طھطµط§ظ„'
                          : 'ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ${msg.modelLabel != null ? ' (${msg.modelLabel})' : ''}'),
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
                  label: const Text('طھط¹ط¯ظٹظ„ ظ…ظپطھط§ط­ Gemini', style: TextStyle(fontSize: 11)),
                ),
              ),
            ],

            // ط¨ط·ط§ظ‚ط© ط§ظ„طھظ‚ط±ظٹط± (PDF / Excel)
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
                    Text('${msg.report!.rows.length} طµظپ ط¬ط§ظ‡ط² ظ„ظ„طھطµط¯ظٹط± ظˆط§ظ„ط·ط¨ط§ط¹ط©', style: const TextStyle(fontSize: 11)),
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

            // ط®ظٹط§ط± طھطµط¯ظٹط± ط£ظٹ ط±ط¯ ظ†طµظٹ ط¥ظ„ظ‰ PDF ط¨ط¶ط؛ط·ط© ظˆط§ط­ط¯ط©
            if (!msg.isUser && !msg.isError && msg.report == null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                  onPressed: () => MastoPdfActions.showOptionsSheet(
                    context: context,
                    title: 'طھظ‚ط±ظٹط± ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ',
                    fileName: 'assistant_${DateTime.now().millisecondsSinceEpoch}.pdf',
                    buildBytes: () => MastoInvoicePdfBuilder.buildTextDocument(
                      title: 'طھظ‚ط±ظٹط± ط§ظ„ظ…ط³ط§ط¹ط¯ ط§ظ„ط°ظƒظٹ',
                      body: msg.text,
                    ),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 14),
                  label: const Text('ط­ظپط¸ ط§ظ„ط±ط¯ PDF', style: TextStyle(fontSize: 11)),
                ),
              ),
            ],

            // ط¨ط·ط§ظ‚ط© طھط£ظƒظٹط¯ طھظ†ظپظٹط° ط§ظ„ط£ظ…ط±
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
                      const Text('طھظ… ط§ظ„طھظ†ظپظٹط° ط¨ظ†ط¬ط§ط­ âœ“', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: MastoColors.success))
                    else
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 34)),
                              onPressed: () => _executeAssistantAction(msg.action!),
                              icon: const Icon(Icons.play_arrow_rounded, size: 16),
                              label: const Text('طھط£ظƒظٹط¯ ظˆطھظ†ظپظٹط° ط§ظ„ط¢ظ†', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => setState(() => msg.action!.dismissed = true),
                            child: const Text('ط¥ظ„ط؛ط§ط،', style: TextStyle(fontSize: 12)),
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
    if (invoices.isEmpty) return Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ظپظˆط§طھظٹط±', style: TextStyle(color: context.mastoMutedFg)));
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
                    Text('${inv.invoiceNumber ?? 'ظ…ط­ظ„ظٹ'} آ· ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${fmt.format(inv.total)} ظƒط؛ آ· ${inv.priced ? 'ظ…ط³ط¹ظ‘ط±ط© (${fmt.format(inv.pricedTotal ?? 0)})' : 'ط؛ظٹط± ظ…ط³ط¹ظ‘ط±ط©'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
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
    if (jobs.isEmpty) return Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ط¹ظ…ظ„ظٹط§طھ ط¯ط±ظپظ„ط© ظ…ط³ط¬ظ„ط©', style: TextStyle(color: context.mastoMutedFg)));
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
                    Text('${j.qrCode} آ· ${j.material} ${j.materialSpec}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                      '${j.mode == 'full' ? 'ظƒط§ظ…ظ„ط©' : 'ط¬ط²ط¦ظٹط©'} آ· ظ…ط³طھظ‡ظ„ظƒ ${fmt.format(j.consumedWeight)} ظƒط؛ آ· ${DateFormat('dd/MM/yyyy').format(j.createdAt.toLocal())}',
                      style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                    ),
                  ],
                ),
              ),
              Text('${fmt.format(j.outputWeight)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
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
                Text('ط¥ط¬ظ…ط§ظ„ظٹ ط§ظ„ظ‡ط§ظ„ظƒ (${rows.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${fmt.format(total)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
              ],
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text('ظ„ط§ ظٹظˆط¬ط¯ ظ‡ط§ظ„ظƒ ظ…ط³ط¬ظ‘ظ„', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final j = rows[i];
                    return MastoPanel(
                      child: Row(
                        children: [
                          Expanded(child: Text('${j.qrCode} آ· ${j.material} آ· ${DateFormat('dd/MM/yyyy').format(j.createdAt.toLocal())}', style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('${fmt.format(j.scrapWeight)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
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
                  label: Text('ظٹظˆظ… ط§ظ„طھظ‚ط±ظٹط±: ${DateFormat('dd/MM/yyyy').format(_reportDay)}'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'طھطµط¯ظٹط± Excel',
                onPressed: dayMoves.isEmpty
                    ? null
                    : () => MastoExcelExporter.exportAndShare(
                          fileName: 'daily_report_${DateFormat('yyyy-MM-dd').format(_reportDay)}.xlsx',
                          sheetName: 'ط§ظ„طھظ‚ط±ظٹط± ط§ظ„ظٹظˆظ…ظٹ',
                          headers: ['ط§ظ„ظ†ظˆط¹', 'ط§ظ„ظ…ط§ط¯ط©', 'ط§ظ„ظ…ظˆط§طµظپط©', 'ط§ظ„ظˆط²ظ† (ظƒط؛)', 'ط§ظ„ط·ط±ظپ', 'ط§ظ„ظˆظ‚طھ'],
                          rows: dayMoves
                              .map((m) => [m.kind == 'import' ? 'ظˆط§ط±ط¯' : 'طµط§ط¯ط±', m.material, m.materialSpec ?? '', m.weight, m.partyName ?? '', DateFormat('HH:mm').format(m.createdAt.toLocal())])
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
                Text('ط­ط±ظƒط§طھ ط§ظ„ظٹظˆظ…: ${dayMoves.length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                Text('ظˆط§ط±ط¯: ${fmt.format(impW)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.primary)),
                Text('طµط§ط¯ط±: ${fmt.format(expW)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.accent)),
              ],
            ),
          ),
        ),
        Expanded(
          child: dayMoves.isEmpty
              ? Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ط­ط±ظƒط§طھ ظپظٹ ظ‡ط°ط§ ط§ظ„ظٹظˆظ…', style: TextStyle(color: context.mastoMutedFg)))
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
                          Expanded(child: Text('${m.kind == 'import' ? 'ظˆط§ط±ط¯' : 'طµط§ط¯ط±'} آ· ${m.material} (${m.partyName ?? 'â€”'})', style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('${fmt.format(m.weight)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900)),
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
    if (coils.isEmpty) return Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ط£ظ…ط§ظ†ط§طھ طھظپط±ظٹط¯', style: TextStyle(color: context.mastoMutedFg)));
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
                    Text('${c.code ?? ''} آ· ${c.ownerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${c.thickness}أ—${c.width} آ· ${c.status == 'received' ? 'ظ…ط³طھظ„ظ…ط©' : (c.status == 'ready' ? 'ظ…ظپط±ط¯ط©' : 'طھظ… ط§ظ„ط¥ط®ط±ط§ط¬')}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Text('${fmt.format(c.weight)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.accent)),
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
          final key = '${m.material} آ· ${spec.isEmpty ? 'â€”' : spec}';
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
                decoration: const InputDecoration(hintText: 'ط¨ط­ط« ط¨ط§ظ„ظ…ط§ط¯ط©طŒ ط§ظ„طھطµظ†ظٹظپ ط£ظˆ ط§ظ„ظ…ظˆط§طµظپط©...', prefixIcon: Icon(Icons.search)),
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
                    child: ChoiceChip(label: const Text('ط§ظ„ظƒظ„'), selected: _invCategory == 'all', onSelected: (_) => setState(() => _invCategory = 'all')),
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
                                title: _invCategory == 'all' ? 'طھظ‚ط±ظٹط± ط§ظ„ظ…ط®ط²ظˆظ† ط§ظ„ظƒط§ظ…ظ„' : 'طھظ‚ط±ظٹط± ظ…ط®ط²ظˆظ†: $_invCategory',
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
                        _invCategory == 'all' ? 'طھط­ظ…ظٹظ„ PDF ط§ظ„ظƒط§ظ…ظ„' : 'طھط­ظ…ظٹظ„ PDF ($_invCategory)',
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
                              sheetName: 'ط§ظ„ظ…ط®ط²ظˆظ†',
                              headers: ['ط§ظ„طھطµظ†ظٹظپ', 'ط§ظ„ظ…ط§ط¯ط©', 'ط§ظ„ظ…ظˆط§طµظپط©', 'ظˆط§ط±ط¯ (ظƒط؛)', 'طµط§ط¯ط± (ظƒط؛)', 'ط§ظ„ط±طµظٹط¯ (ظƒط؛)'],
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
                  ? Center(child: Text('ظ„ط§ ظٹظˆط¬ط¯ ظ…ط®ط²ظˆظ† ظ…ط·ط§ط¨ظ‚', style: TextStyle(color: context.mastoMutedFg)))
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
                                    Text('${fmt.format(catTotal)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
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
                                        Text('${fmt.format(it.value.balanceKg)} ظƒط؛', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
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

  /// طھط¨ظˆظٹط¨ طھط³ط¹ظٹط± ط§ظ„ظپظˆط§طھظٹط± ظ…ط¹ ظپظ„طھط±ط© (ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط³ط¹ظٹط± / ظ…ط³ط¹ظ‘ط±ط© ظˆطھط­طھط§ط¬ طھط¹ط¯ظٹظ„ / ط§ظ„ظƒظ„) + ط¨ط­ط«.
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
                decoration: const InputDecoration(hintText: 'ط¨ط­ط« ط¨ط±ظ‚ظ… ط§ظ„ظپط§طھظˆط±ط©طŒ ط§ظ„ط¹ظ…ظٹظ„ ط£ظˆ ط§ظ„ط³ط§ط¦ظ‚...', prefixIcon: Icon(Icons.search_rounded)),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  for (final (k, l) in [
                    ('pending', 'طھط­طھط§ط¬ طھط³ط¹ظٹط± ($pendingCount)'),
                    ('priced', 'ظ…ط³ط¹ظ‘ط±ط© / طھط¹ط¯ظٹظ„ ($pricedCount)'),
                    ('all', 'ط§ظ„ظƒظ„ (${all.length})'),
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
                  ? Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ظپظˆط§طھظٹط± ظ…ط·ط§ط¨ظ‚ط© ظ„ظ„ظپظ„طھط±', style: TextStyle(color: context.mastoMutedFg)))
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
                                    Text('${inv.invoiceNumber ?? 'ظ…ط­ظ„ظٹ'} آ· ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(
                                      'ط§ظ„ظˆط²ظ†: ${fmt.format(inv.total)} ظƒط؛ آ· ${inv.priced ? 'ظ…ط³ط¹ظ‘ط±ط© (${fmt.format(inv.pricedTotal ?? 0)})' : 'ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط³ط¹ظٹط±'}',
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
                                  child: Text(inv.priced ? 'طھط¹ط¯ظٹظ„' : 'طھط³ط¹ظٹط±', style: const TextStyle(fontSize: 12)),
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

  /// طھط¨ظˆظٹط¨ طھط³ط¹ظٹط± ط§ظ„ط¨ط¶ط§ط¹ط© (ط§ظ„ظˆط§ط±ط¯ط§طھ) ط¨ظ†ظپط³ ظپظ„ط§طھط± ط§ظ„ظپظˆط§طھظٹط± (طھط­طھط§ط¬ طھط³ط¹ظٹط± / ظ…ط³ط¹ظ‘ط±ط© ظ„ظ„طھط¹ط¯ظٹظ„ / ط§ظ„ظƒظ„).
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
                  decoration: const InputDecoration(hintText: 'ط¨ط­ط« ط¨ط§ظ„ظ…ط§ط¯ط©طŒ ط§ظ„ظ…ظˆط±ظ‘ط¯طŒ QR ط£ظˆ ط§ظ„ظ…ط±ظƒط¨ط©...', prefixIcon: Icon(Icons.search_rounded)),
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
                      ('pending', 'طھط­طھط§ط¬ طھط³ط¹ظٹط± ($pendingCount)'),
                      ('priced', 'ظ…ط³ط¹ظ‘ط±ط© / طھط¹ط¯ظٹظ„ ($pricedCount)'),
                      ('all', 'ط§ظ„ظƒظ„ (${allMoves.length})'),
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
                    ? Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ظˆط§ط±ط¯ط§طھ ظ…ط·ط§ط¨ظ‚ط© ظ„ظ„ظپظ„طھط±', style: TextStyle(color: context.mastoMutedFg)))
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
                                        '${m.material}${spec.isNotEmpty ? ' آ· $spec' : ''}',
                                        style: const TextStyle(fontWeight: FontWeight.w800),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${fmt.format(m.weight)} ظƒط؛ آ· ${m.partyName ?? 'â€”'}',
                                        style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                      ),
                                      if (existing != null)
                                        Text(
                                          'ظ…ط³ط¹ظ‘ط±: ${fmt.format(existing.unitPrice)} / ط·ظ† (ط§ظ„ط¥ط¬ظ…ط§ظ„ظٹ ${fmt.format(existing.totalCost)})',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MastoColors.success),
                                        )
                                      else
                                        const Text('ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط³ط¹ظٹط±', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MastoColors.accent)),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 86,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(minimumSize: const Size(86, 36), padding: EdgeInsets.zero),
                                    onPressed: () => _pricePurchaseDialog(m, existing, lastByMat[m.material.trim().toLowerCase()]),
                                    child: Text(existing != null ? 'طھط¹ط¯ظٹظ„' : 'طھط³ط¹ظٹط±', style: const TextStyle(fontSize: 12)),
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
