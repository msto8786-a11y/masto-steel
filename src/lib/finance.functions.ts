import { createServerFn } from "@tanstack/react-start";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";
import { z } from "zod";
import { canReadFinance, type FinanceDocument, type FinanceLine } from "./finance";

export const financeQueryKey = ["finance-data"] as const;
export const getFinanceData = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    const { data: roles, error: rolesError } = await context.supabase
      .from("user_roles")
      .select("role")
      .eq("user_id", context.userId);
    if (rolesError) throw new Error("تعذر التحقق من الصلاحيات");
    const role = ["admin", "manager", "accountant"].find((r) =>
      roles?.some((row) => row.role === r),
    );
    if (!role || !canReadFinance(role)) throw new Error("غير مصرح بالوصول إلى الحسابات");
    // Every read is paginated; RLS scopes warehouse and sensitive payroll rows.
    async function readAll<T>(
      fetchPage: (
        start: number,
        end: number,
      ) => PromiseLike<{ data: T[] | null; error: { message: string } | null }>,
    ) {
      const rows: T[] = [];
      for (let start = 0; ; start += 500) {
        const { data, error } = await fetchPage(start, start + 499);
        if (error) throw new Error("تعذر تحميل البيانات المالية");
        rows.push(...(data ?? []));
        if (!data || data.length < 500) return rows;
      }
    }
    const db = context.supabase;
    const [warehouses, accounts, parties, documents, lines, periods, invoices] = await Promise.all([
      readAll((s, e) => db.from("warehouses").select("id,name").order("id").range(s, e)),
      readAll((s, e) => db.from("finance_accounts").select("*").order("code").range(s, e)),
      readAll((s, e) => db.from("finance_parties").select("*").order("id").range(s, e)),
      readAll((s, e) =>
        db
          .from("finance_documents")
          .select(
            "id,code,warehouse_id,kind,document_day,currency,amount,party_id,invoice_id,reversal_of,notes,created_by_name",
          )
          .order("code")
          .range(s, e),
      ),
      readAll((s, e) =>
        db
          .from("finance_lines")
          .select("document_id,account_id,party_id,debit,credit")
          .order("id")
          .range(s, e),
      ),
      readAll((s, e) =>
        db
          .from("finance_periods")
          .select("id,warehouse_id,from_day,to_day,notes")
          .order("id")
          .range(s, e),
      ),
      readAll((s, e) =>
        db
          .from("invoices")
          .select("id,warehouse_id,invoice_number,customer_name,priced_total,priced,verified")
          .eq("priced", true)
          .eq("verified", true)
          .order("id")
          .range(s, e),
      ),
    ]);
    const { data: redacted, error: redactedError } = await db.rpc("finance_redacted_cash");
    if (redactedError) throw new Error("تعذر تحميل حركة الصندوق");
    const safeCash = (Array.isArray(redacted) ? redacted : []) as unknown as (FinanceDocument & {
      lines: FinanceLine[];
    })[];
    return {
      role,
      warehouses,
      accounts,
      parties,
      documents,
      lines,
      periods,
      invoices,
      cashDocuments: safeCash.map(({ lines: _, ...d }) => d),
      cashLines: safeCash.flatMap((d) => d.lines ?? []),
    };
  });

const actionSchema = z.object({
  action: z.enum(["setup", "party", "credit", "account", "lock", "post", "reverse"]),
  payload: z.record(z.unknown()),
});
export const saveFinance = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((input) => actionSchema.parse(input))
  .handler(async ({ data, context }) => {
    const { data: result, error } = await context.supabase.rpc("finance_action", {
      p_action: data.action,
      p_data: data.payload as import("@/integrations/supabase/types").Json,
    });
    if (error) throw new Error(error.message);
    return result;
  });
