import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import '../../data/local/app_database.dart' hide Material;
import '../catalog/steel_catalog.dart';
import '../config/app_config.dart';

/// خدمة اتصال مباشر بـ Google Gemini API من داخل التطبيق:
/// - تحفظ مفتاح GEMINI_API_KEY والموديل المختار بشكل مشفّر في FlutterSecureStorage (لا يُرفع إلى GitHub).
/// - تجمع لقطة حية شاملة من قاعدة بيانات المستودع (المخزون التفصيلي، الفواتير وبنودها، الواردات، الصادرات، المرتجعات، الدرفلة، الهالك، أمانات التفريد).
/// - ترسل آخر 20 رسالة (متضمنة تقارير JSON السابقة) ليفهم Gemini أي تعديل أو تخصيص يطلبه المدير على أي PDF أو تقرير.
/// - بدون أي وضع محلي جامد (إذا فشل الاتصال يعرض رسالة الخطأ الحقيقية بوضوح).
class GeminiAssistantService {
  GeminiAssistantService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _apiKeyStorageKey = 'masto_gemini_api_key';
  static const _modelStorageKey = 'masto_gemini_model';
  static const String defaultModel = 'gemini-3-flash-preview';

  static const List<(String id, String label)> availableModels = [
    ('gemini-3-flash-preview', 'Gemini 3 Flash (ذكي ومتوازن — موصى به)'),
    ('gemini-3.5-flash-lite', 'Gemini 3.5 Flash Lite (سريع ومستقر)'),
    ('gemini-3.1-flash-lite', 'Gemini 3.1 Flash Lite (احتياطي سريع)'),
    ('gemini-3.1-pro-preview', 'Gemini 3.1 Pro (أقصى ذكاء للتحليل المعقّد)'),
  ];

  final FlutterSecureStorage _storage;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 90),
      sendTimeout: const Duration(seconds: 30),
      headers: const {'Content-Type': 'application/json'},
    ),
  );

  Future<String?> getApiKey() async {
    final k = await _storage.read(key: _apiKeyStorageKey);
    if (k != null && k.trim().isNotEmpty) return k.trim();
    if (AppConfig.geminiApiKey.trim().isNotEmpty) return AppConfig.geminiApiKey.trim();
    return null;
  }

  /// هل يوجد مفتاح مدمج افتراضياً من وقت البناء (GitHub Secrets)؟
  bool get hasBuiltInKey => AppConfig.geminiApiKey.trim().isNotEmpty;

  Future<void> saveApiKey(String key) async {
    final clean = key.trim();
    if (clean.isEmpty) {
      await _storage.delete(key: _apiKeyStorageKey);
    } else {
      await _storage.write(key: _apiKeyStorageKey, value: clean);
    }
  }

  Future<String> getModel() async {
    final m = await _storage.read(key: _modelStorageKey);
    return (m == null || m.trim().isEmpty) ? defaultModel : m.trim();
  }

  Future<void> saveModel(String model) async {
    await _storage.write(key: _modelStorageKey, value: model.trim());
  }

  /// بناء سياق حي كامل من قاعدة بيانات المستودع المحلية لتزويد Gemini بكافة الأرقام والتفاصيل الدقيقة.
  Future<String> _buildSystemPrompt({
    required AppDatabase db,
    required List<Movement> moves,
    required List<Invoice> invoices,
    required List<RollingJob> jobs,
  }) async {
    final fmt = NumberFormat('#,##0.##');
    final dFmt = DateFormat('yyyy-MM-dd');
    final allItems = await db.select(db.invoiceItems).get();
    final coils = await db.select(db.customerCoilOrders).get();
    final warehouses = await db.select(db.warehouses).get();
    final whMap = {for (final w in warehouses) w.id: w.name};

    // 1) المخزون التفصيلي حسب (التصنيف | المادة | المواصفة)
    final stockMap = <String, ({String cat, String mat, String spec, String wh, double imp, double exp, int count})>{};
    for (final m in moves) {
      if (m.stockClass == 'scrap') continue;
      final cat = SteelCatalog.inventoryCategory(m.material, m.stockClass);
      final spec = SteelCatalog.displaySpec(m.material, m.materialSpec);
      final wh = whMap[m.warehouseId ?? ''] ?? '-';
      final key = '$cat|${m.material}|$spec|$wh';
      final prev = stockMap[key];
      stockMap[key] = (
        cat: cat,
        mat: m.material,
        spec: spec.isEmpty ? '-' : spec,
        wh: wh,
        imp: (prev?.imp ?? 0) + (m.kind == 'import' ? m.weight : 0),
        exp: (prev?.exp ?? 0) + (m.kind == 'export' ? m.weight : 0),
        count: (prev?.count ?? 0) + 1,
      );
    }
    final positiveStock = stockMap.values.where((v) => (v.imp - v.exp) > 0.01).toList()
      ..sort((a, b) => (b.imp - b.exp).compareTo(a.imp - a.exp));

    final stockLines = positiveStock
        .map((s) => '${s.cat} | ${s.mat} | ${s.spec} | ${s.wh} | وارد ${fmt.format(s.imp)} | صادر ${fmt.format(s.exp)} | رصيد ${fmt.format(s.imp - s.exp)} كغ (${s.count} حركة)')
        .join('\n');

    // 2) الفواتير وبنودها
    final itemsByInv = <String, List<InvoiceItem>>{};
    for (final it in allItems) {
      itemsByInv.putIfAbsent(it.invoiceId, () => []).add(it);
    }
    final invLines = invoices.take(150).map((i) {
      final its = itemsByInv[i.id] ?? const [];
      final itsText = its
          .map((x) => '[${x.id}] ${x.material} ${x.materialSpec ?? ''} ${x.weight ?? 0}كغ${x.unitPrice != null ? ' سعر/طن ${x.unitPrice}' : ''}')
          .join('، ');
      return '${i.id} | ${i.invoiceNumber ?? 'محلي'} | ${i.customerName} | ${fmt.format(i.total)} كغ | ${i.priced ? 'مسعرة ${fmt.format(i.pricedTotal ?? 0)}' : 'غير مسعرة'} | ${dFmt.format(i.createdAt.toLocal())}${itsText.isNotEmpty ? ' | بنود: $itsText' : ''}';
    }).join('\n');

    // 3) الواردات والصادرات والمرتجعات
    bool isRolledImport(Movement m) =>
        (m.rollingJobId ?? '').isNotEmpty ||
        m.stockClass == 'scrap' ||
        (m.kind == 'import' && (m.stockClass == 'sheets' || m.stockClass == 'sheet'));

    final imports = moves
        .where((m) => m.kind == 'import' && !isRolledImport(m) && (m.returnOf ?? '').isEmpty)
        .take(120)
        .map((m) => '${m.id} | ${m.qrCode ?? '-'} | ${m.material} ${SteelCatalog.displaySpec(m.material, m.materialSpec)} | ${fmt.format(m.weight)} كغ | المورّد: ${m.partyName ?? '-'} | السائق: ${m.driverName ?? '-'} | ${dFmt.format(m.createdAt.toLocal())}')
        .join('\n');

    final exports = moves
        .where((m) => m.kind == 'export' && (m.rollingJobId ?? '').isEmpty && m.stockClass != 'scrap')
        .take(120)
        .map((m) => '${m.id} | ${m.qrCode ?? '-'} | ${m.material} ${SteelCatalog.displaySpec(m.material, m.materialSpec)} | ${fmt.format(m.weight)} كغ | العميل: ${m.partyName ?? '-'} | السائق: ${m.driverName ?? '-'} | ${dFmt.format(m.createdAt.toLocal())}')
        .join('\n');

    final returns = moves
        .where((m) => (m.returnOf ?? '').isNotEmpty)
        .take(60)
        .map((m) => '${m.qrCode ?? '-'} | ${m.material} ${SteelCatalog.displaySpec(m.material, m.materialSpec)} | ${fmt.format(m.weight)} كغ | ${m.partyName ?? '-'} | السبب: ${m.returnReason ?? '-'} | ${dFmt.format(m.createdAt.toLocal())}')
        .join('\n');

    // 4) الدرفلة والهالك
    final rollingLines = jobs
        .take(100)
        .map((j) => '${dFmt.format(j.createdAt.toLocal())} | ${j.qrCode} | ${j.material} ${j.materialSpec} | ${j.mode == 'full' ? 'كاملة' : 'جزئية'} | مستهلك ${fmt.format(j.consumedWeight)} | منتج ${fmt.format(j.outputWeight)} | متبقي ${fmt.format(j.remainingWeight)} | هالك ${fmt.format(j.scrapWeight)} | ${j.scrapNotes}')
        .join('\n');
    final totalScrap = jobs.fold<double>(0, (s, j) => s + j.scrapWeight);

    // 5) أمانات تفريد الغير
    final coilLines = coils
        .take(80)
        .map((c) => '${c.code ?? '-'} | ${c.ownerName} | ${fmt.format(c.weight)} كغ | ${c.thickness}×${c.width} | ${c.status} | المستلم: ${c.recipient.isEmpty ? '-' : c.recipient} | ${dFmt.format(c.createdAt.toLocal())}')
        .join('\n');

    final today = dFmt.format(DateTime.now());

    return '''
أنت المساعد الذكي الشامل والمتقدّم لمدير شركة مسطو ستيل لتجارة المعادن والحديد.
تعليمات الشخصية والذكاء:
- افهم اللهجة العربية العامية والسورية والفصحى بدقة ومرونة تامة، ونفّذ أي طلب يطلبه المدير بالتفصيل الكامل بدون جمود أو تقييد.
- إذا طلب المدير تعديل تقرير أو ملف PDF سابق (مثلاً: «عدّل الأعمدة»، «احذف الصادر»، «رتّب من الأكبر للأصغر»، «خلّي بس المجاري»، «أضف عمود الطن»، «فصّلهم أكثر»)، طبّق التعديل المطلوب بدقة تامة وأعد توليد كتلة ```report الجديدة المعدّلة!
- اعتمد فقط على الأرقام والبيانات الحية أدناه، ولا تخترع أرقاماً أو معرفات UUID.
- الأوزان بالكيلوغرام (1000 كغ = 1 طن). الهالك معزول تماماً عن المخزون الحالي.

=== المخزون الحالي التفصيلي (التصنيف | المادة | المواصفة | المستودع | الوارد | الصادر | الرصيد) ===
${stockLines.isEmpty ? 'لا يوجد مخزون' : stockLines}

=== الفواتير وبنودها ===
${invLines.isEmpty ? 'لا توجد فواتير' : invLines}

=== آخر الواردات ===
${imports.isEmpty ? 'لا توجد واردات' : imports}

=== آخر الصادرات ===
${exports.isEmpty ? 'لا توجد صادرات' : exports}

=== المرتجعات ===
${returns.isEmpty ? 'لا توجد مرتجعات' : returns}

=== عمليات الدرفلة والهالك (إجمالي الهالك: ${fmt.format(totalScrap)} كغ) ===
${rollingLines.isEmpty ? 'لا توجد عمليات درفلة' : rollingLines}

=== أمانات تفريد الغير ===
${coilLines.isEmpty ? 'لا توجد أمانات' : coilLines}

تاريخ اليوم: $today

=== قواعد إنشاء ملفات PDF/Excel وتنفيذ الأوامر ===
1) كلما طلب المدير تقريراً، جدولاً، جرداً، كشف حساب، مقارنة، تفاصيل صنف معيّن، أو طلب ملف PDF / Excel أو تعديل ملف سابق:
   لا ترسم جدول Markdown أبداً، بل أضف دائماً في نهاية ردك كتلة ```report JSON صالحة ومكتملة تحتوي على كل الصفوف والأعمدة التي طلبها المدير بالضبط (رتّب الأعمدة بشكل طبيعي من العمود الأول كـ "المادة" ثم "المواصفة" ثم "الوزن" — التطبيق سيعرضها تلقائياً من اليمين لليسار):
```report
{"title":"عنوان التقرير","columns":["المادة","المواصفة","الرصيد (كغ)"],"rows":[["مجرى","100×50","1,250"]],"summary":"ملخص الإجماليات"}
```
2) إذا طلب المدير تنفيذ أمر عملي (تسعير فاتورة، تسعير وارد، أو فتح شاشة داخل التطبيق)، أضف كتلة ```action صالحة:
- تسعير فاتورة:
```action
{"type":"price_invoice","title":"تسعير فاتورة رقم ...","summary":"التفاصيل","invoice_id":"UUID","invoice_number":"الرقم","prices":[{"item_id":"UUID","unit_price":850}]}
```
- تسعير بضاعة (وارد):
```action
{"type":"price_purchase","title":"تسعير وارد ...","summary":"التفاصيل","movement_id":"UUID","qr_code":"M...","unit_price":750,"notes":""}
```
- فتح شاشة (inventory | invoice_pricing | purchase_pricing | rolling | scrap | daily | coils | ledger | returns):
```action
{"type":"open_screen","title":"فتح شاشة ...","target":"inventory","filter":"pending"}
```
اكتب دائماً رداً عربياً مفيداً وواضحاً قبل أي كتلة JSON.
''';
  }

  /// إرسال المحادثة مباشرة إلى Google Gemini API مع انتقال تلقائي بين الموديلات عند الحاجة.
  Future<({String text, String usedModel})> sendMessage({
    required AppDatabase db,
    required List<Movement> moves,
    required List<Invoice> invoices,
    required List<RollingJob> jobs,
    required List<({bool isUser, String rawContent})> history,
  }) async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw const GeminiConfigException('لم يتم إدخال مفتاح Gemini API بعد. اضغط على أيقونة المفتاح 🔑 بالأعلى لإضافة مفتاحك.');
    }

    final preferred = await getModel();
    final modelsToTry = <String>[
      preferred,
      'gemini-3-flash-preview',
      'gemini-3.5-flash-lite',
      'gemini-3.1-flash-lite',
      'gemini-3.5-flash',
    ].fold<List<String>>([], (acc, m) {
      if (m.isNotEmpty && !acc.contains(m)) acc.add(m);
      return acc;
    });

    final systemPrompt = await _buildSystemPrompt(
      db: db,
      moves: moves,
      invoices: invoices,
      jobs: jobs,
    );

    // أخذ آخر 20 رسالة فقط للحفاظ على السياق الكامل لتعديلات التقارير
    final recentHistory = history.length > 20 ? history.sublist(history.length - 20) : history;
    final contents = recentHistory
        .map((m) => {
              'role': m.isUser ? 'user' : 'model',
              'parts': [
                {'text': m.rawContent},
              ],
            })
        .toList();

    DioException? lastDioError;
    for (final model in modelsToTry) {
      try {
        final res = await _dio.post<dynamic>(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
          queryParameters: {'key': apiKey},
          options: Options(
            headers: const {'Content-Type': 'application/json'},
          ),
          data: {
            'systemInstruction': {
              'parts': [
                {'text': systemPrompt},
              ],
            },
            'contents': contents,
            'generationConfig': {
              'temperature': 0.25,
              'maxOutputTokens': 8192,
            },
          },
        );

        final data = res.data;
        if (data is Map) {
          final candidates = data['candidates'];
          if (candidates is List && candidates.isNotEmpty) {
            final first = candidates.first;
            final content = first is Map ? first['content'] : null;
            final parts = content is Map ? content['parts'] : null;
            final buffer = StringBuffer();
            if (parts is List) {
              for (final p in parts) {
                if (p is Map && p['text'] != null) {
                  buffer.write(p['text'].toString());
                }
              }
            }
            final out = buffer.toString().trim();
            if (out.isNotEmpty) {
              return (text: out, usedModel: model);
            }
          }
        }
        throw Exception('لم يرجع Gemini نصاً صالحاً من الموديل $model');
      } on DioException catch (e) {
        lastDioError = e;
        final status = e.response?.statusCode;
        // إذا كان المفتاح نفسه مرفوضاً (400/401/403) لا فائدة من تجربة موديل آخر
        if (status == 400 || status == 401 || status == 403) {
          final apiMsg = _extractErrorMessage(e.response?.data);
          if (apiMsg.toLowerCase().contains('api key') || status == 401 || status == 403) {
            throw GeminiApiException('مفتاح Gemini API غير صالح أو لا يملك صلاحية:\n$apiMsg');
          }
        }
        // عند 404 (الموديل غير متاح) أو 429 (ضغط/حصة) أو 503، نجرّب الموديل التالي
        if (status == 404 || status == 429 || status == 500 || status == 503) {
          continue;
        }
        rethrow;
      }
    }

    if (lastDioError != null) {
      final status = lastDioError.response?.statusCode;
      final apiMsg = _extractErrorMessage(lastDioError.response?.data);
      if (status == 429) {
        throw GeminiApiException('تجاوزت حد الطلبات المجاني على مفتاح Gemini (429). انتظر دقيقة وحاول مجدداً.\n$apiMsg');
      }
      if (lastDioError.type == DioExceptionType.connectionError ||
          lastDioError.type == DioExceptionType.connectionTimeout ||
          lastDioError.type == DioExceptionType.receiveTimeout) {
        throw const GeminiApiException('تعذّر الاتصال بخوادم Google Gemini — تأكد من الإنترنت أو الـ VPN وحاول مجدداً.');
      }
      throw GeminiApiException('خطأ من Gemini (${status ?? 'شبكة'}): $apiMsg');
    }

    throw const GeminiApiException('تعذّر الحصول على رد من Gemini، حاول مرة أخرى.');
  }

  String _extractErrorMessage(dynamic body) {
    if (body is Map) {
      final err = body['error'];
      if (err is Map && err['message'] != null) return err['message'].toString();
      if (body['message'] != null) return body['message'].toString();
    }
    return body?.toString() ?? '';
  }
}

class GeminiConfigException implements Exception {
  const GeminiConfigException(this.message);
  final String message;
  @override
  String toString() => message;
}

class GeminiApiException implements Exception {
  const GeminiApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
