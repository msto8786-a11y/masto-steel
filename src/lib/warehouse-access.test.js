import { test, expect } from "bun:test";
import { execFileSync } from "node:child_process";

function query(sql) {
  return JSON.parse(execFileSync("lovable", ["supabase", "query", sql], { encoding: "utf8" }));
}

test("retired finance denies reads and posting including manager bot", () => {
  const [row] = query("SELECT has_table_privilege('authenticated','public.finance_documents','SELECT') AS reads, has_function_privilege('authenticated','public.finance_action(text,jsonb)','EXECUTE') AS posts, has_function_privilege('service_role','public.finance_bot_action(uuid,text,jsonb)','EXECUTE') AS bot_posts;");
  expect(row).toEqual({ reads: false, posts: false, bot_posts: false });
});

test("operational accountant retains movement and invoice confirmation", () => {
  const [row] = query("SELECT has_function_privilege('authenticated','public.set_movement_verified(uuid,boolean)','EXECUTE') AS movements, has_function_privilege('authenticated','public.set_invoice_verified(uuid,boolean)','EXECUTE') AS invoices;");
  expect(row).toEqual({ movements: true, invoices: true });
});

test("shared material catalogs require protected staff roles for read and insert", () => {
  const rows = query("SELECT tablename, cmd, coalesce(qual,with_check) AS predicate FROM pg_policies WHERE schemaname='public' AND tablename IN ('materials','material_specs') AND cmd IN ('SELECT','INSERT') ORDER BY tablename,cmd;");
  expect(rows).toEqual([
    { tablename: "material_specs", cmd: "INSERT", predicate: "is_staff(auth.uid())" },
    { tablename: "material_specs", cmd: "SELECT", predicate: "is_staff(auth.uid())" },
    { tablename: "materials", cmd: "INSERT", predicate: "is_staff(auth.uid())" },
    { tablename: "materials", cmd: "SELECT", predicate: "is_staff(auth.uid())" },
  ]);
});