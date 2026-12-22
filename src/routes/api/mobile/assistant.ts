import { createFileRoute } from "@tanstack/react-router";
import { z } from "zod";
import { authenticateMobileRequest } from "@/lib/mobile-auth.server";
import { currentStock, scrapSnapshot } from "@/lib/manager-data";
import { isOperationalMovement } from "@/lib/movement-log";

const schema = z.object({
  messages: z.array(z.object({ role: z.enum(["user", "assistant"]), content: z.string().max(4000) })).min(1).max(30),
});

/**
 * Mobile Manager AI Assistant endpoint:
 * - Uses the same branch-scoped live data & AI provider stack as the web assistant
 *   (supports GEMINI_API_KEY, optional open-source OpenAI-compatible server via AI_BASE_URL/AI_MODEL, or LOVABLE_API_KEY).
 * - Emits structured ```action and ```report blocks so Flutter renders confirmation cards
 *   before executing commands (price_invoice, price_purchase, open_screen, export_excel, export_pdf).
 */
export const Route = createFileRoute("/api/mobile/assistant")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const auth = await authenticateMobileRequest(request);
        if (!auth.ok) return Response.json({ ok: false, error: auth.error }, { status: auth.status });

        const parsed = schema.safeParse(await request.json().catch(() => null));
        if (!parsed.success) {
          return Response.json({ ok: false, error: "صيغة الرسالة غير صالحة" }, { status: 400 });
        }

        const sb = auth.supabase;
        const { data: roles } = await sb.from("user_roles").select("role,warehouse_id").eq("user_id", auth.userId);
        if (!(roles ?? []).some((r) => ["admin", "manager"].includes(r.role as string))) {
          return Response.json({ ok: false, error: "غير مصرح — للمدير أو الإدارة فقط" }, { status: 403 });
        }

        const isAdmin = (roles ?? []).some((r) => r.role === "admin");
        const warehouseId = roles?.find((r) => r.role === "manager")?.warehouse_id;
        if (!isAdmin && !warehouseId) {
          return Response.json({ ok: false, error: "يجب ربط حساب مدير الفرع بمستودعه أولاً" }, { status: 403 });
        }

        const scope = isAdmin ? {} : { warehouse_id: warehouseId! };
        const results = await Promise.all([
          sb.from("movements").select("kind, weight, material, material_spec, ownership, party_name, stock_class, item_count, warehouse_id, source_movement_id, rolling_job_id, notes, id, qr_code, created_at, created_by_name, return_of, transfer_id").order("created_at", { ascending: false }).limit(5000).match(scope),
          sb.from("warehouses").select("id, name").match(isAdmin ? {} : { id: warehouseId! }),
          sb.from("invoices").select("id, invoice_number, customer_name, driver_name, vehicle_number, total, priced_total, priced, verified, created_at, warehouse_id, items:invoice_items(id, material, material_spec, weight, quantity, unit_price, line_total)").order("created_at", { ascending: false }).limit(150).match(scope),
          sb.from("rolling_jobs").select("qr_code, created_at, created_by_name, warehouse_id, mode, consumed_weight, output_weight, remaining_weight, scrap_weight, scrap_notes, movement:movements!rolling_jobs_movement_id_fkey(material, material_spec), sheets:rolling_sheets!rolling_sheets_job_id_fkey(sheet_count, length_cm, width_cm, thickness_mm, weight_kg)").order("created_at", { ascending: false }).limit(2000).match(scope),
        ]);

        if (results.some((r) => r.error)) {
          return Response.json({ ok: false, error: "تعذر قراءة بيانات السجلات؛ أعد المحاولة" }, { status: 500 });
        }

        const [{ data: mv }, { data: wh }, { data: inv }, { data: rj }] = results;
        const whName = new Map((wh ?? []).map((w) => [w.id, w.name]));
        const stock = currentStock(mv ?? []).map((g) => `${g.category} | ${g.material} | ${g.spec} | ${whName.get(g.warehouseId ?? "") ?? "-"} | ${g.balW} كغ`).join("\n");
        const scrap = scrapSnapshot(rj ?? []);
        const scrapText = scrap.rows.map((j) => `${j.created_at.slice(0, 16).replace("T", " ")} | ${j.qr_code} | ${j.movement?.material ?? "رول"} ${j.movement?.material_spec ?? ""} | ${j.scrap_weight} كغ | ${j.scrap_notes || "-"}`).join("\n");
        const invoices = (inv ?? []).map((i: any) => `${i.id} | ${i.invoice_number} | ${i.customer_name} | ${i.total} كغ | ${i.priced ? `مسعرة ${i.priced_total}` : "غير مسعرة"} | ${i.created_at.slice(0, 10)}`).join("\n");
        const invItems = (inv ?? []).slice(0, 80).map((i: any) => `${i.invoice_number} (${i.id}): ${(i.items ?? []).map((x: any) => `[${x.id}] ${x.material} ${x.material_spec ?? ""} ${x.weight ?? ""}كغ${x.unit_price != null ? ` سعر/طن ${x.unit_price}` : ""}`).join("، ")}`).join("\n");
        const recentImports = (mv ?? []).filter((r: any) => r.kind === "import" && isOperationalMovement(r) && !r.return_of && !r.transfer_id).slice(0, 80).map((r: any) => `${r.id} | ${r.qr_code} | ${r.material} ${r.material_spec ?? ""} | ${r.weight} كغ | ${r.party_name ?? "-"} | ${r.created_at.slice(0, 10)}`).join("\n");
        const today = new Date().toISOString().slice(0, 10);

        const system = `أنت المساعد الذكي لمدير فرع شركة مسطو ستيل للحديد. أجب بالعربية باختصار ودقة اعتماداً فقط على البيانات أدناه، ولا تخترع أرقاماً أو معرفات.
المواصفات: للألواح سماكة×عرض×طول، وللرول سماكة×عرض. الأوزان بالكيلو (1000 كغ = 1 طن).
الهالك ليس رولاً متبقياً ولا ألواحاً ولا يدخل في المخزون الحالي.

المخزون الحالي (الصنف | المادة | المواصفة | المستودع | الرصيد):
${stock || "لا يوجد مخزون"}

الفواتير (ID | الرقم | العميل | الوزن | التسعير | التاريخ):
${invoices || "لا توجد فواتير"}

بنود الفواتير (مع معرّف كل بند):
${invItems || "-"}

آخر الواردات القابلة لتسعير الشراء (ID | QR | المادة والمواصفة | الوزن | المورّد | التاريخ):
${recentImports || "لا توجد واردات"}

سجل الهالك (التاريخ | QR | المادة | وزن الهالك | الملاحظات):
${scrapText || "لا يوجد هالك"}
إجمالي الهالك: ${scrap.total} كغ (${scrap.rows.length} عملية).
تاريخ اليوم: ${today}.

قدرات تنفيذ الأوامر (مهم جداً):
1) إذا طلب المدير تقريراً أو جدولاً أو PDF أو Excel، أضف كتلة report صالحة بهذا الشكل:
\`\`\`report
{"title":"عنوان التقرير","columns":["عمود1","عمود2"],"rows":[["قيمة1","قيمة2"]],"summary":"ملخص اختياري"}
\`\`\`
2) إذا طلب المدير تنفيذ أمر عملي (تسعير فاتورة، تسعير وارد/بضاعة، أو فتح شاشة معينة)، أضف كتلة action صالحة بهذا الشكل ليؤكدها المدير بضغطة زر قبل الحفظ:
- لتسعير فاتورة:
\`\`\`action
{"type":"price_invoice","title":"تسعير فاتورة رقم ...","summary":"تفاصيل السعر والمبلغ الإجمالي","invoice_id":"UUID","invoice_number":"رقم الفاتورة","prices":[{"item_id":"UUID","unit_price":850}],"reason":"اختياري للتعديل"}
\`\`\`
- لتسعير بضاعة (وارد):
\`\`\`action
{"type":"price_purchase","title":"تسعير وارد ...","summary":"تفاصيل سعر الطن والتكلفة","movement_id":"UUID","qr_code":"M...","unit_price":750,"notes":""}
\`\`\`
- لفتح شاشة أو فلتر داخل التطبيق (inventory | invoice_pricing | purchase_pricing | rolling | scrap | daily | coils | ledger | returns):
\`\`\`action
{"type":"open_screen","title":"فتح شاشة ...","target":"invoice_pricing","filter":"pending"}
\`\`\`
اكتب دائماً رداً عربياً مختصراً وواضحاً قبل أي كتلة JSON.`;

        const { createOpenAI } = await import("@ai-sdk/openai");
        const { generateText } = await import("ai");

        // 1) Open-source OpenAI-compatible server on VPS (e.g., Ollama / vLLM / Groq / OpenRouter) if configured
        const openBase = process.env["OPEN_AI_BASE_URL"] || process.env["AI_BASE_URL"];
        const openKey = process.env["OPEN_AI_API_KEY"] || process.env["AI_API_KEY"] || "ollama";
        const openModel = process.env["OPEN_AI_MODEL"] || process.env["AI_MODEL"] || "qwen2.5:14b";
        if (openBase) {
          const provider = createOpenAI({ baseURL: openBase, apiKey: openKey });
          try {
            const result = await generateText({ model: provider.chat(openModel), system, messages: parsed.data.messages, maxRetries: 0 } as never);
            return Response.json({ ok: true, text: (result as { text: string }).text, provider: openModel });
          } catch (e) {
            console.error("OpenAI-compatible assistant failed:", e);
          }
        }

        // 2) Gemini API key (same preferred provider as web assistant)
        const geminiKey = process.env["GEMINI_API_KEY"];
        if (geminiKey) {
          const gemini = createOpenAI({ baseURL: "https://generativelanguage.googleapis.com/v1beta/openai/", apiKey: geminiKey });
          try {
            const result = await generateText({ model: gemini.chat("gemini-3.5-flash-lite"), system, messages: parsed.data.messages, maxRetries: 0 } as never);
            return Response.json({ ok: true, text: (result as { text: string }).text, provider: "gemini" });
          } catch (e) {
            const status = (e as { statusCode?: number }).statusCode;
            return Response.json(
              { ok: false, error: status === 429 ? "ضغط مرتفع على المساعد، حاول بعد قليل" : "تعذر الحصول على رد من المساعد الذكي" },
              { status: 502 },
            );
          }
        }

        // 3) Built-in Lovable gateway fallback
        const apiKey = process.env["LOVABLE_API_KEY"];
        if (!apiKey) return Response.json({ ok: false, error: "مفتاح الذكاء الاصطناعي غير مهيأ على السيرفر" }, { status: 503 });
        const { streamText } = await import("ai");
        const provider = createOpenAI({
          baseURL: "https://ai.gateway.lovable.dev/v1",
          apiKey,
          headers: { "Lovable-API-Key": apiKey, "X-Lovable-AIG-SDK": "vercel-ai-sdk" },
        });
        try {
          const result = streamText({
            model: provider.responses("openai/gpt-6-astra"),
            instructions: system,
            messages: parsed.data.messages,
            maxRetries: 0,
            providerOptions: { openai: { store: false, forceReasoning: true, reasoningEffort: "low", include: ["reasoning.encrypted_content"] } },
          } as never);
          return Response.json({ ok: true, text: await result.text, provider: "gateway" });
        } catch (e) {
          const status = (e as { statusCode?: number }).statusCode;
          return Response.json(
            { ok: false, error: status === 402 ? "نفد رصيد الذكاء الاصطناعي" : "تعذر الحصول على رد" },
            { status: 502 },
          );
        }
      },
    },
  },
});
