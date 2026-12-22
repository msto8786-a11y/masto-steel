import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

/**
 * Dispatches a newly saved invoice directly to the warehouse's configured IP/network printer
 * (`warehouse_printers.address`, e.g. `http://192.168.1.50:9100` or `192.168.1.50`).
 * Never throws on unreachable LAN IPs so invoice saving always completes safely.
 */
export const sendInvoiceToIpPrinter = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((d) => z.object({ invoiceId: z.string().uuid() }).parse(d))
  .handler(async ({ data, context }) => {
    const { data: inv, error: invErr } = await context.supabase
      .from("invoices")
      .select("id, invoice_number, customer_name, driver_name, vehicle_number, total, created_at, warehouse_id, invoice_items(material, material_spec, weight)")
      .eq("id", data.invoiceId)
      .maybeSingle();
    if (invErr || !inv) return { sent: false as const, reason: "not_found" as const, address: null as string | null };

    const { data: printer } = await context.supabase
      .from("warehouse_printers")
      .select("id, name, address, connection, paper")
      .eq("warehouse_id", inv.warehouse_id ?? "")
      .eq("active", true)
      .in("purpose", ["invoice", "all"])
      .order("is_default", { ascending: false })
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();

    const rawAddr = printer?.address?.trim() ?? "";
    if (!printer || !rawAddr) {
      return { sent: false as const, reason: "no_printer" as const, address: null as string | null };
    }

    const url = /^https?:\/\//i.test(rawAddr) ? rawAddr : `http://${rawAddr}`;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 4500);
    try {
      const res = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          type: "masto_invoice",
          printer: { name: printer.name, paper: printer.paper },
          invoice: inv,
        }),
        signal: controller.signal,
      });
      if (!res.ok) {
        return { sent: false as const, reason: "http_error" as const, address: rawAddr };
      }
      return { sent: true as const, printerName: printer.name, address: rawAddr };
    } catch {
      return { sent: false as const, reason: "unreachable" as const, address: rawAddr };
    } finally {
      clearTimeout(timer);
    }
  });
