import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

const schema = z.object({
  messages: z.array(z.object({ role: z.enum(["user", "assistant"]), content: z.string().max(4000) })).min(1).max(30),
});

/** Manager AI assistant: answers from a live stock + invoice snapshot read with the caller's own permissions. */
export const askAssistant = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((i: unknown) => schema.parse(i))
  .handler(async ({ data, context }) => {
    const sb = context.supabase;
    const { data: roles } = await sb.from("user_roles").select("role").eq("user_id", context.userId);
    if (!(roles ?? []).some((r) => ["admin", "manager"].includes(r.role as string))) return { ok: false as const, error: "غير مصرح" };

    const [{ data: mv }, { data: wh }, { data: inv }, { data: rj }] = await Promise.all([
      sb.from("movements").select("kind, weight, material, material_spec, ownership, party_name, stock_class, item_count, warehouse_id, source_movement_id, id, qr_code, created_at, created_by_name").order("created_at", { ascending: false }).limit(10000),
      sb.from("warehouses").select("id, name"),
      sb.from("invoices").select("invoice_number, customer_name, driver_name, vehicle_number, total, priced_total, priced, verified, created_at, warehouse_id, items:invoice_items(material, material_spec, weight, quantity, unit_price, line_total)").order("created_at", { ascending: false }).limit(150),
      sb.from("rolling_jobs").select("qr_code, created_at, created_by_name, warehouse_id, mode, consumed_weight, output_weight, remaining_weight, movement:movements!rolling_jobs_movement_id_fkey(material, material_spec), sheets:rolling_sheets!rolling_sheets_job_id_fkey(sheet_count, length_cm, width_cm, thickness_mm, weight_kg)").order("created_at", { ascending: false }).limit(150),
    ]);
    const whName = new Map((wh ?? []).map((w) => [w.id, w.name]));
    const groups = new Map<string, { w: number; c: number }>();
    for (const r of mv ?? []) {
      const key = [r.stock_class === "sheets" ? "ألواح" : "رول", r.material, r.material_spec ?? "", r.ownership === "trust" ? `أمانة ${r.party_name ?? ""}` : "ملك", whName.get(r.warehouse_id ?? "") ?? "-"].join(" | ");
      const g = groups.get(key) ?? { w: 0, c: 0 };
      const sign = r.kind === "import" ? 1 : -1;
      g.w += sign * Number(r.weight);
      if (r.stock_class === "sheets") g.c += sign * (r.item_count ?? 0);
      groups.set(key, g);
    }
    const stock = [...groups].filter(([, g]) => g.w > 0.001).map(([k, g]) => `${k} | ${g.w} كغ | عدد ${g.c > 0 ? g.c : "-"}`).join("\n");
    const invoices = (inv ?? []).map((i) => `${i.invoice_number} | ${i.customer_name} | ${i.total} كغ | ${i.priced ? `مسعرة ${i.priced_total}` : "غير مسعرة"} | ${i.verified ? "مؤكدة" : "غير مؤكدة"} | ${whName.get(i.warehouse_id ?? "") ?? "-"} | ${i.created_at.slice(0, 10)}`).join("\n");
    const invItems = (inv ?? []).map((i: any) => `${i.invoice_number}: ${(i.items ?? []).map((x: any) => `${x.material} ${x.material_spec ?? ""} ${x.weight ?? ""}كغ عدد ${x.quantity || "-"}${x.unit_price ? ` سعر/طن ${x.unit_price}` : ""}`).join("، ")} | سائق ${i.driver_name || "-"} ${i.vehicle_number || ""}`).join("\n");
    const rolling = (rj ?? []).map((j: any) => `${j.created_at.slice(0, 16).replace("T", " ")} | ${j.qr_code} | ${j.movement?.material ?? ""} ${j.movement?.material_spec ?? ""} | ${j.mode === "full" ? "كاملة" : "جزئية"} | مستهلك ${j.consumed_weight} | متبقي ${j.remaining_weight} | ${whName.get(j.warehouse_id ?? "") ?? "-"} | ${j.created_by_name ?? "-"} | ألواح: ${(j.sheets ?? []).map((x: any) => `${x.thickness_mm}×${x.width_cm}×${x.length_cm} عدد ${x.sheet_count > 0 ? x.sheet_count : "-"} وزن ${x.weight_kg}`).join("؛ ")}`).join("\n");
    const recent = (mv ?? []).slice(0, 400).map((r) => `${r.created_at.slice(0, 16).replace("T", " ")} | ${r.kind === "import" ? "وارد" : "صادر"} | ${r.qr_code} | ${r.material} ${r.material_spec ?? ""} | ${r.weight} كغ | عدد ${r.stock_class === "sheets" && r.item_count > 0 ? r.item_count : "-"} | ${r.ownership === "trust" ? `أمانة ${r.party_name ?? ""}` : "ملك"} | ${whName.get(r.warehouse_id ?? "") ?? "-"} | ${r.created_by_name ?? "-"}`).join("\n");
    const today = new Date().toISOString().slice(0, 10);

    const system = `أنت مساعد مدير شركة ماستو ستيل للحديد. أجب بالعربية باختصار ودقة اعتماداً فقط على البيانات أدناه، ولا تخترع أرقاماً.
المواصفات: للألواح سماكة×عرض×طول، وللرول سماكة×عرض. الأوزان بالكيلو (1000 كغ = 1 طن). "-" تعني عدد غير معروف.
المخزون الحالي (الصنف | المادة | المواصفة | الملكية | المستودع | الرصيد | العدد):
${stock || "لا يوجد مخزون"}

آخر الفواتير (الرقم | العميل | الوزن | التسعير | التأكيد | المستودع | التاريخ):
${invoices || "لا توجد فواتير"}

بنود الفواتير:
${invItems || "-"}

سجل الدرفلة (التاريخ | QR | الرول | النوع | مستهلك | متبقي | المستودع | المنفذ | الألواح الناتجة):
${rolling || "لا توجد عمليات درفلة"}

آخر الحركات (التاريخ | النوع | QR | المادة | الوزن | العدد | الملكية | المستودع | المستخدم):
${recent || "لا توجد حركات"}

تاريخ اليوم: ${today}.
قاعدة إلزامية: إذا طلب المستخدم جدولاً أو تقريراً أو كشفاً أو PDF أو قائمة بأكثر من 3 عناصر (مثل مخزون يومي، فواتير، سجل درفلة) فلا ترسم جدول Markdown أبداً، ولا تقل إنك لا تستطيع إنشاء PDF؛ النظام يحوّل الكتلة التالية تلقائياً إلى رابط PDF. اكتب جملة قصيرة ثم الكتلة بهذا الشكل بالضبط:
\`\`\`report
{"title":"عنوان التقرير","columns":["عمود1","عمود2"],"rows":[["قيمة","قيمة"]],"summary":"ملخص اختياري"}
\`\`\`
يجب أن تكون JSON صالحة في سطر أو عدة أسطر، وكل القيم نصوص.`;

    const apiKey = process.env['LOVABLE_API_KEY'];
    if (!apiKey) return { ok: false as const, error: "الذكاء الاصطناعي غير مهيأ" };
    const { createOpenAI } = await import("@ai-sdk/openai");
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
        messages: data.messages,
        maxRetries: 0,
        providerOptions: { openai: { store: false, forceReasoning: true, reasoningEffort: "low", include: ["reasoning.encrypted_content"] } },
      } as never);
      const text = await result.text;
      return { ok: true as const, text };
    } catch (e) {
      const status = (e as { statusCode?: number }).statusCode;
      return { ok: false as const, error: status === 402 ? "نفد رصيد الذكاء الاصطناعي" : status === 429 ? "ضغط مرتفع، حاول بعد قليل" : "تعذر الحصول على رد" };
    }
  });
