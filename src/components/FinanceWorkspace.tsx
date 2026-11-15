import { useMemo, useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import {
  BookOpen,
  Users,
  Receipt,
  Wallet,
  BarChart3,
  Settings,
  Printer,
  Plus,
  RotateCcw,
  Save,
  Trash2,
} from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { financeQueryKey, saveFinance } from "@/lib/finance.functions";
import {
  accountStatement,
  canManageFinance,
  currencies,
  damascusDay,
  documentLabels,
  financeSummary,
  journalBalanced,
  money,
  type FinanceData,
} from "@/lib/finance";

const kinds = {
  asset: "أصول",
  liability: "التزامات",
  equity: "حقوق ملكية",
  income: "إيرادات",
  expense: "مصاريف",
};
const partyKinds = { customer: "زبون", supplier: "مورد", employee: "موظف" };
const selectClass = "h-10 w-full min-w-0 rounded-md border border-input bg-secondary px-3 text-sm";
function Field({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <label className="grid min-w-0 gap-1.5 text-sm">
      <span className="text-muted-foreground">{title}</span>
      {children}
    </label>
  );
}
function GridTable({ headers, children }: { headers: string[]; children: React.ReactNode }) {
  return (
    <div className="overflow-x-auto border-y border-border">
      <table className="w-full text-sm">
        <thead className="bg-secondary">
          <tr>
            {headers.map((h) => (
              <th className="whitespace-nowrap p-3 text-start" key={h}>
                {h}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>{children}</tbody>
      </table>
    </div>
  );
}
const cell = "border-b border-border p-3";

export function FinanceWorkspace({ data }: { data: FinanceData }) {
  const manage = canManageFinance(data.role),
    write = data.role === "admin" || data.role === "accountant";
  const [tab, setTab] = useState("overview");
  const [warehouse, setWarehouse] = useState(
    data.warehouses.length === 1 ? (data.warehouses[0]?.id ?? "") : "",
  );
  const [currency, setCurrency] = useState("SYP");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [term, setTerm] = useState("");
  const [selectedParty, setSelectedParty] = useState("");
  const [selectedAccount, setSelectedAccount] = useState("1001");
  const [detail, setDetail] = useState("");
  const [reverseId, setReverseId] = useState("");
  const [reverseReason, setReverseReason] = useState("");
  const [party, setParty] = useState({
    name: "",
    kind: "customer",
    phone: "",
    address: "",
    credit_limit: "0",
  });
  const [account, setAccount] = useState({ code: "", name: "", kind: "asset" });
  const [lock, setLock] = useState({ from_day: "", to_day: "", notes: "" });
  const [creditLimit, setCreditLimit] = useState("0");
  const [form, setForm] = useState({
    kind: write ? "receipt" : "payroll",
    document_day: damascusDay(),
    amount: "",
    cost: "",
    party_id: "",
    invoice_id: "",
    cash_code: "1001",
    notes: "",
  });
  const [journal, setJournal] = useState([
    { code: "1001", party_id: "", debit: "", credit: "" },
    { code: "3000", party_id: "", debit: "", credit: "" },
  ]);
  // Keep the exact request for retries after an interrupted response.
  const [retry, setRetry] = useState<{ action: "post"; payload: Record<string, unknown> } | null>(
    null,
  );
  const qc = useQueryClient(),
    save = useServerFn(saveFinance);
  const mutation = useMutation({
    mutationFn: save,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: financeQueryKey });
      toast.success("تم حفظ العملية المالية");
      setRetry(null);
      setReverseId("");
      setForm((f) => ({ ...f, amount: "", cost: "", notes: "", invoice_id: "" }));
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "تعذر الحفظ"),
  });
  const combined = useMemo(
    () => ({
      ...data,
      documents: [...data.documents, ...(data.cashDocuments ?? [])],
      lines: [...data.lines, ...(data.cashLines ?? [])],
    }),
    [data],
  );
  const summary = useMemo(
    () => financeSummary(combined, currency, warehouse, from, to),
    [combined, currency, warehouse, from, to],
  );
  const parties = data.parties.filter(
    (p) => p.currency === currency && (!warehouse || p.warehouse_id === warehouse),
  );
  const docs = data.documents
    .filter(
      (d) =>
        d.currency === currency &&
        (!warehouse || d.warehouse_id === warehouse) &&
        (!from || d.document_day >= from) &&
        (!to || d.document_day <= to) &&
        (!term ||
          [String(d.code), d.notes, parties.find((p) => p.id === d.party_id)?.name].some((v) =>
            v?.includes(term),
          )),
    )
    .sort((a, b) => b.code - a.code);
  const ledgerAccount = data.accounts.find((a) => a.code === selectedAccount);
  const statement = accountStatement(
    tab === "cash" ? combined : data,
    currency,
    warehouse,
    from,
    to,
    tab === "cash" ? ledgerAccount?.id : undefined,
    tab === "parties" ? selectedParty : undefined,
  );
  const partyKind = ["sale", "receipt"].includes(form.kind)
    ? "customer"
    : ["purchase", "payment"].includes(form.kind)
      ? "supplier"
      : ["payroll", "advance"].includes(form.kind)
        ? "employee"
        : null;
  function action(
    a: "setup" | "party" | "account" | "credit" | "lock" | "reverse",
    payload: Record<string, unknown>,
  ) {
    if (!warehouse) {
      toast.error("اختر مستودعاً واحداً للحفظ");
      return;
    }
    mutation.mutate({ data: { action: a, payload: { warehouse_id: warehouse, ...payload } } });
  }
  function post() {
    if (!warehouse) {
      toast.error("اختر مستودعاً واحداً للحفظ");
      return;
    }
    const lines = journal.map((l) => ({
      ...l,
      party_id: l.party_id || null,
      debit: Number(l.debit),
      credit: Number(l.credit),
    }));
    if (["journal", "opening"].includes(form.kind) && !journalBalanced(lines)) {
      toast.error("يجب أن يتساوى المدين والدائن");
      return;
    }
    const payload = {
      ...form,
      warehouse_id: warehouse,
      currency,
      amount: ["journal", "opening"].includes(form.kind)
        ? lines.reduce((s, l) => s + l.debit, 0)
        : Number(form.amount),
      cost: Number(form.cost),
      party_id: form.party_id || null,
      invoice_id: form.invoice_id || null,
      lines,
      request_id: crypto.randomUUID(),
    };
    setRetry({ action: "post", payload });
    mutation.mutate({ data: { action: "post", payload } });
  }
  const tabs = [
    ["overview", "الملخص", BarChart3],
    ["parties", "الزبائن والموردون", Users],
    ["documents", "السندات والفواتير", Receipt],
    ["cash", "الصناديق والبنوك", Wallet],
    ...(manage
      ? [
          ["reports", "التقارير المالية", BookOpen],
          ["settings", "دليل الحسابات والإقفال", Settings],
        ]
      : []),
  ] as const;
  return (
    <div className="min-w-0 space-y-5">
      <div className="no-print grid grid-cols-2 gap-2 md:grid-cols-3 xl:grid-cols-6">
        {tabs.map(([id, title, Icon]) => (
          <Button
            key={String(id)}
            variant={tab === id ? "default" : "secondary"}
            className="h-auto min-h-12 whitespace-normal px-2"
            onClick={() => {
              setTab(String(id));
              setDetail("");
            }}
          >
            <Icon className="size-4 shrink-0" />
            {String(title)}
          </Button>
        ))}
      </div>
      <div className="no-print grid grid-cols-2 items-end gap-3 md:grid-cols-5">
        <Field title="المستودع">
          <select
            aria-label="المستودع المالي"
            className={selectClass}
            value={warehouse}
            onChange={(e) => {
              setWarehouse(e.target.value);
              setSelectedParty("");
            }}
          >
            <option value="">كل المستودعات</option>
            {data.warehouses.map((w) => (
              <option key={w.id} value={w.id}>
                {w.name}
              </option>
            ))}
          </select>
        </Field>
        <Field title="العملة">
          <select
            aria-label="العملة"
            className={selectClass}
            value={currency}
            onChange={(e) => {
              setCurrency(e.target.value);
              setSelectedParty("");
            }}
          >
            {currencies.map((c) => (
              <option key={c}>{c}</option>
            ))}
          </select>
        </Field>
        <Field title="من تاريخ">
          <Input
            aria-label="من تاريخ"
            type="date"
            value={from}
            onChange={(e) => setFrom(e.target.value)}
          />
        </Field>
        <Field title="إلى تاريخ">
          <Input
            aria-label="إلى تاريخ"
            type="date"
            value={to}
            onChange={(e) => setTo(e.target.value)}
          />
        </Field>
        <Button variant="outline" onClick={() => window.print()}>
          <Printer className="size-4" />
          طباعة / PDF
        </Button>
      </div>
      <div className="hidden print:block">
        <h2 className="text-xl font-bold">شركة مسطو لتجارة المعادن — الحسابات المالية</h2>
        <p>
          {currency} · {data.warehouses.find((w) => w.id === warehouse)?.name ?? "كل المستودعات"} ·{" "}
          {from || "البداية"} — {to || damascusDay()}
        </p>
      </div>
      {!data.accounts.length ? (
        <div className="border-y border-border py-8 text-center">
          <p className="mb-3">دليل الحسابات غير مجهز</p>
          <Button disabled={mutation.isPending} onClick={() => action("setup", {})}>
            <Plus className="size-4" />
            تجهيز دليل الحسابات
          </Button>
        </div>
      ) : null}
      {tab === "overview" && (
        <>
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            {[
              ["الصندوق", summary.rows.find((r) => r.code === "1001")?.balance ?? 0],
              ["البنك", summary.rows.find((r) => r.code === "1002")?.balance ?? 0],
              ["ذمم الزبائن", summary.rows.find((r) => r.code === "1100")?.balance ?? 0],
              ["ذمم الموردين", -(summary.rows.find((r) => r.code === "2000")?.balance ?? 0)],
            ].map(([title, value]) => (
              <div key={String(title)} className="rounded-md border border-border bg-card p-4">
                <p className="text-sm text-muted-foreground">{title}</p>
                <p className="mt-2 break-words text-xl font-bold text-primary">
                  {money(Number(value))}
                </p>
                <span className="text-xs text-muted-foreground">{currency}</span>
              </div>
            ))}
          </div>
          {manage ? (
            <div className="flex flex-wrap justify-between gap-4 border-y border-border py-4">
              <span>الإيرادات: {money(summary.income)}</span>
              <span>المصاريف: {money(summary.expenses)}</span>
              <strong>
                نتيجة الفترة: {money(summary.profit)} {currency}
              </strong>
            </div>
          ) : null}
          <h2 className="text-lg font-bold">آخر المستندات</h2>
          {documentTable(docs.slice(0, 10))}
        </>
      )}
      {tab === "parties" && (
        <>
          <div className="no-print grid gap-3 md:grid-cols-2">
            <Field title="الطرف">
              <select
                className={selectClass}
                value={selectedParty}
                onChange={(e) => {
                  setSelectedParty(e.target.value);
                  setCreditLimit(
                    String(parties.find((p) => p.id === e.target.value)?.credit_limit ?? 0),
                  );
                }}
              >
                <option value="">اختر طرفاً</option>
                {parties.map((p) => (
                  <option value={p.id} key={p.id}>
                    {p.name} · {partyKinds[p.kind as keyof typeof partyKinds]}
                  </option>
                ))}
              </select>
            </Field>
          </div>
          {selectedParty ? (
            <>
              <div className="flex flex-wrap gap-4 text-sm">
                <span>الهاتف: {parties.find((p) => p.id === selectedParty)?.phone || "—"}</span>
                <span>العنوان: {parties.find((p) => p.id === selectedParty)?.address || "—"}</span>
                <span>
                  سقف الائتمان:{" "}
                  {money(parties.find((p) => p.id === selectedParty)?.credit_limit ?? 0)}
                </span>
              </div>
              {statementTable()}
              {manage ? (
                <div className="no-print flex flex-wrap gap-2">
                  <Input
                    className="w-44"
                    aria-label="سقف الائتمان"
                    type="number"
                    min="0"
                    value={creditLimit}
                    onChange={(e) => setCreditLimit(e.target.value)}
                  />
                  <Button
                    variant="outline"
                    disabled={mutation.isPending}
                    onClick={() =>
                      action("credit", {
                        party_id: selectedParty,
                        credit_limit: Number(creditLimit),
                      })
                    }
                  >
                    تحديث سقف الائتمان
                  </Button>
                </div>
              ) : null}
            </>
          ) : (
            <p className="py-6 text-muted-foreground">اختر زبوناً أو مورداً لعرض كشف الحساب</p>
          )}
          {write || manage ? (
            <form
              className="no-print space-y-3 border-t border-border pt-5"
              onSubmit={(e) => {
                e.preventDefault();
                action("party", { ...party, currency, credit_limit: Number(party.credit_limit) });
              }}
            >
              <h2 className="font-bold">بطاقة طرف جديد</h2>
              <div className="grid grid-cols-2 gap-3 md:grid-cols-3">
                <Field title="الاسم">
                  <Input
                    aria-label="اسم الطرف"
                    required
                    minLength={2}
                    value={party.name}
                    onChange={(e) => setParty({ ...party, name: e.target.value })}
                  />
                </Field>
                <Field title="النوع">
                  <select
                    className={selectClass}
                    value={party.kind}
                    onChange={(e) => setParty({ ...party, kind: e.target.value })}
                  >
                    {Object.entries(partyKinds)
                      .filter(([k]) => k !== "employee" || manage)
                      .map(([k, v]) => (
                        <option key={k} value={k}>
                          {v}
                        </option>
                      ))}
                  </select>
                </Field>
                <Field title="الهاتف">
                  <Input
                    value={party.phone}
                    onChange={(e) => setParty({ ...party, phone: e.target.value })}
                  />
                </Field>
                <Field title="العنوان">
                  <Input
                    value={party.address}
                    onChange={(e) => setParty({ ...party, address: e.target.value })}
                  />
                </Field>
                {manage ? (
                  <Field title="سقف الائتمان">
                    <Input
                      type="number"
                      min="0"
                      value={party.credit_limit}
                      onChange={(e) => setParty({ ...party, credit_limit: e.target.value })}
                    />
                  </Field>
                ) : null}
              </div>
              <Button disabled={mutation.isPending || !warehouse}>
                <Save className="size-4" />
                حفظ البطاقة
              </Button>
            </form>
          ) : null}
        </>
      )}
      {tab === "documents" && (
        <>
          <Input
            className="no-print max-w-sm"
            placeholder="بحث برقم المستند أو اسم الطرف"
            value={term}
            onChange={(e) => setTerm(e.target.value)}
          />
          {documentTable(docs)}
          {write || manage ? (
            <form
              className="no-print space-y-4 border-t border-border pt-5"
              onSubmit={(e) => {
                e.preventDefault();
                post();
              }}
            >
              <h2 className="text-lg font-bold">مستند مالي جديد</h2>
              <div className="grid grid-cols-2 gap-3 md:grid-cols-3">
                <Field title="نوع المستند">
                  <select
                    aria-label="نوع المستند المالي"
                    className={selectClass}
                    value={form.kind}
                    onChange={(e) =>
                      setForm({ ...form, kind: e.target.value, party_id: "", invoice_id: "" })
                    }
                  >
                    {Object.entries(documentLabels)
                      .filter(
                        ([k]) =>
                          !["reversal", "confidential"].includes(k) &&
                          (write || ["payroll", "advance"].includes(k)) &&
                          (manage || !["payroll", "advance"].includes(k)),
                      )
                      .map(([k, v]) => (
                        <option value={k} key={k}>
                          {v}
                        </option>
                      ))}
                  </select>
                </Field>
                <Field title="تاريخ المستند">
                  <Input
                    aria-label="تاريخ المستند"
                    required
                    type="date"
                    max={damascusDay()}
                    value={form.document_day}
                    onChange={(e) => setForm({ ...form, document_day: e.target.value })}
                  />
                </Field>
                {partyKind ? (
                  <Field title={partyKinds[partyKind as keyof typeof partyKinds]}>
                    <select
                      aria-label="طرف المستند"
                      required
                      className={selectClass}
                      value={form.party_id}
                      onChange={(e) => setForm({ ...form, party_id: e.target.value })}
                    >
                      <option value="">اختر الطرف</option>
                      {parties
                        .filter((p) => p.kind === partyKind && p.warehouse_id === warehouse)
                        .map((p) => (
                          <option key={p.id} value={p.id}>
                            {p.name}
                          </option>
                        ))}
                    </select>
                  </Field>
                ) : null}
                {!["journal", "opening"].includes(form.kind) ? (
                  <Field title={`المبلغ (${currency})`}>
                    <Input
                      aria-label="المبلغ المالي"
                      required
                      type="number"
                      min="0.01"
                      step="0.01"
                      value={form.amount}
                      onChange={(e) => setForm({ ...form, amount: e.target.value })}
                    />
                  </Field>
                ) : null}
                {["receipt", "payment", "expense", "payroll", "advance", "transfer"].includes(
                  form.kind,
                ) ? (
                  <Field title={form.kind === "transfer" ? "التحويل من" : "الصندوق / البنك"}>
                    <select
                      className={selectClass}
                      value={form.cash_code}
                      onChange={(e) => setForm({ ...form, cash_code: e.target.value })}
                    >
                      <option value="1001">الصندوق</option>
                      <option value="1002">البنك</option>
                    </select>
                  </Field>
                ) : null}
                {form.kind === "sale" ? (
                  <>
                    <Field title="الفاتورة المؤكدة المرتبطة">
                      <select
                        className={selectClass}
                        value={form.invoice_id}
                        onChange={(e) => {
                          const i = data.invoices.find((i) => i.id === e.target.value);
                          setForm({
                            ...form,
                            invoice_id: e.target.value,
                            amount: i ? String(i.priced_total) : form.amount,
                          });
                        }}
                      >
                        <option value="">بدون ربط</option>
                        {data.invoices
                          .filter(
                            (i) =>
                              i.warehouse_id === warehouse &&
                              !data.documents.some((d) => d.invoice_id === i.id),
                          )
                          .map((i) => (
                            <option value={i.id} key={i.id}>
                              {i.invoice_number} · {i.customer_name}
                            </option>
                          ))}
                      </select>
                    </Field>
                    <Field title="تكلفة البضاعة الفعلية">
                      <Input
                        type="number"
                        min="0"
                        step="0.01"
                        value={form.cost}
                        onChange={(e) => setForm({ ...form, cost: e.target.value })}
                      />
                    </Field>
                  </>
                ) : null}
                <Field title="البيان / مرجع الورقة">
                  <Input
                    value={form.notes}
                    maxLength={500}
                    onChange={(e) => setForm({ ...form, notes: e.target.value })}
                  />
                </Field>
              </div>
              {["journal", "opening"].includes(form.kind) ? (
                <div className="space-y-2">
                  {journal.map((l, index) => (
                    <div
                      key={index}
                      className="grid grid-cols-2 gap-2 md:grid-cols-[2fr_2fr_1fr_1fr_auto]"
                    >
                      <select
                        aria-label={`حساب القيد ${index + 1}`}
                        className={selectClass}
                        value={l.code}
                        onChange={(e) =>
                          setJournal(
                            journal.map((r, i) =>
                              i === index ? { ...r, code: e.target.value } : r,
                            ),
                          )
                        }
                      >
                        {data.accounts.map((a) => (
                          <option value={a.code} key={a.id}>
                            {a.code} · {a.name}
                          </option>
                        ))}
                      </select>
                      <select
                        aria-label={`طرف القيد ${index + 1}`}
                        className={selectClass}
                        value={l.party_id}
                        onChange={(e) =>
                          setJournal(
                            journal.map((r, i) =>
                              i === index ? { ...r, party_id: e.target.value } : r,
                            ),
                          )
                        }
                      >
                        <option value="">بدون طرف</option>
                        {parties
                          .filter((p) => p.warehouse_id === warehouse)
                          .map((p) => (
                            <option key={p.id} value={p.id}>
                              {p.name}
                            </option>
                          ))}
                      </select>
                      {(["debit", "credit"] as const).map((k) => (
                        <Input
                          key={k}
                          aria-label={`${k === "debit" ? "مدين" : "دائن"} ${index + 1}`}
                          placeholder={k === "debit" ? "مدين" : "دائن"}
                          type="number"
                          min="0"
                          step="0.01"
                          value={l[k]}
                          onChange={(e) =>
                            setJournal(
                              journal.map((r, i) =>
                                i === index ? { ...r, [k]: e.target.value } : r,
                              ),
                            )
                          }
                        />
                      ))}
                      <Button
                        type="button"
                        aria-label="إزالة سطر غير محفوظ"
                        title="إزالة سطر غير محفوظ"
                        size="icon"
                        variant="ghost"
                        disabled={journal.length <= 2}
                        onClick={() => setJournal(journal.filter((_, i) => i !== index))}
                      >
                        <Trash2 className="size-4" />
                      </Button>
                    </div>
                  ))}
                  <Button
                    type="button"
                    variant="outline"
                    onClick={() =>
                      setJournal([
                        ...journal,
                        { code: "1001", party_id: "", debit: "", credit: "" },
                      ])
                    }
                  >
                    <Plus className="size-4" />
                    سطر
                  </Button>
                  <p className="text-sm">
                    مدين: {money(journal.reduce((s, l) => s + Number(l.debit), 0))} · دائن:{" "}
                    {money(journal.reduce((s, l) => s + Number(l.credit), 0))}
                  </p>
                </div>
              ) : null}
              <Button
                type="submit"
                disabled={
                  mutation.isPending || !warehouse || !data.accounts.length || retry !== null
                }
              >
                <Save className="size-4" />
                ترحيل المستند
              </Button>
              {retry && !mutation.isPending ? (
                <div className="flex flex-wrap gap-2">
                  <Button
                    type="button"
                    variant="outline"
                    onClick={() => mutation.mutate({ data: retry })}
                  >
                    إعادة إرسال نفس الطلب
                  </Button>
                  <Button
                    type="button"
                    variant="ghost"
                    onClick={() => {
                      qc.invalidateQueries({ queryKey: financeQueryKey });
                      setRetry(null);
                    }}
                  >
                    مراجعة السجل وإلغاء المحاولة
                  </Button>
                </div>
              ) : null}
            </form>
          ) : null}
        </>
      )}
      {tab === "cash" && (
        <>
          <Field title="الحساب">
            <select
              className={selectClass}
              value={selectedAccount}
              onChange={(e) => setSelectedAccount(e.target.value)}
            >
              {data.accounts
                .filter((a) => ["1001", "1002"].includes(a.code))
                .map((a) => (
                  <option key={a.id} value={a.code}>
                    {a.name}
                  </option>
                ))}
            </select>
          </Field>
          {statementTable()}
        </>
      )}
      {tab === "reports" && manage && (
        <>
          <h2 className="text-lg font-bold">ميزان المراجعة</h2>
          <GridTable
            headers={[
              "الحساب",
              "رصيد افتتاحي",
              "مدين الفترة",
              "دائن الفترة",
              "رصيد مدين",
              "رصيد دائن",
            ]}
          >
            {summary.rows
              .filter((r) => r.opening || r.debit || r.credit)
              .map((r) => (
                <tr key={r.id}>
                  <td className={cell}>
                    {r.code} · {r.name}
                  </td>
                  {[
                    r.opening,
                    r.debit,
                    r.credit,
                    Math.max(r.balance, 0),
                    Math.max(-r.balance, 0),
                  ].map((v, i) => (
                    <td className={cell} key={i}>
                      {money(v)}
                    </td>
                  ))}
                </tr>
              ))}
            <tr className="font-bold">
              <td className={cell}>الإجمالي</td>
              {[
                summary.rows.reduce((s, r) => s + r.opening, 0),
                summary.rows.reduce((s, r) => s + r.debit, 0),
                summary.rows.reduce((s, r) => s + r.credit, 0),
                summary.rows.reduce((s, r) => s + Math.max(r.balance, 0), 0),
                summary.rows.reduce((s, r) => s + Math.max(-r.balance, 0), 0),
              ].map((v, i) => (
                <td className={cell} key={i}>
                  {money(v)}
                </td>
              ))}
            </tr>
          </GridTable>
          <h2 className="text-lg font-bold">الأرباح والخسائر — الفترة</h2>
          <GridTable headers={["البند", "المبلغ"]}>
            {[
              ["الإيرادات", summary.income],
              ["المصاريف والتكلفة المسجلة", summary.expenses],
              ["صافي النتيجة", summary.profit],
            ].map(([k, v]) => (
              <tr key={String(k)}>
                <td className={cell}>{k}</td>
                <td className={cell}>{money(Number(v))}</td>
              </tr>
            ))}
          </GridTable>
          <h2 className="text-lg font-bold">المركز المالي — حتى {to || damascusDay()}</h2>
          <GridTable headers={["البند", "المبلغ"]}>
            {[
              ["الأصول", summary.assets],
              ["الالتزامات", summary.liabilities],
              ["رأس المال", summary.equity],
              ["الأرباح المتراكمة", summary.retained],
              [
                "فرق التوازن",
                summary.assets - summary.liabilities - summary.equity - summary.retained,
              ],
            ].map(([k, v]) => (
              <tr key={String(k)}>
                <td className={cell}>{k}</td>
                <td className={cell}>{money(Number(v))}</td>
              </tr>
            ))}
          </GridTable>
        </>
      )}
      {tab === "settings" && manage && (
        <>
          <h2 className="text-lg font-bold">دليل الحسابات</h2>
          <GridTable headers={["الرمز", "اسم الحساب", "التصنيف"]}>
            {data.accounts.map((a) => (
              <tr key={a.id}>
                <td className={cell}>{a.code}</td>
                <td className={cell}>{a.name}</td>
                <td className={cell}>{kinds[a.kind as keyof typeof kinds]}</td>
              </tr>
            ))}
          </GridTable>
          <form
            className="no-print grid grid-cols-2 gap-3 md:grid-cols-4"
            onSubmit={(e) => {
              e.preventDefault();
              action("account", account);
            }}
          >
            <Input
              required
              placeholder="رمز الحساب"
              value={account.code}
              onChange={(e) => setAccount({ ...account, code: e.target.value })}
            />
            <Input
              required
              placeholder="اسم الحساب"
              value={account.name}
              onChange={(e) => setAccount({ ...account, name: e.target.value })}
            />
            <select
              className={selectClass}
              value={account.kind}
              onChange={(e) => setAccount({ ...account, kind: e.target.value })}
            >
              {Object.entries(kinds).map(([k, v]) => (
                <option value={k} key={k}>
                  {v}
                </option>
              ))}
            </select>
            <Button disabled={mutation.isPending || !warehouse}>
              <Plus className="size-4" />
              إضافة حساب
            </Button>
          </form>
          <h2 className="text-lg font-bold">الفترات المقفلة</h2>
          <GridTable headers={["المستودع", "من", "إلى", "البيان"]}>
            {data.periods
              .filter((p) => !warehouse || p.warehouse_id === warehouse)
              .map((p) => (
                <tr key={p.id}>
                  <td className={cell}>
                    {data.warehouses.find((w) => w.id === p.warehouse_id)?.name}
                  </td>
                  <td className={cell}>{p.from_day}</td>
                  <td className={cell}>{p.to_day}</td>
                  <td className={cell}>{p.notes}</td>
                </tr>
              ))}
          </GridTable>
          <form
            className="no-print grid grid-cols-2 gap-3 md:grid-cols-4"
            onSubmit={(e) => {
              e.preventDefault();
              if (window.confirm("إقفال هذه الفترة نهائي ومنع إضافة قيود إليها؟"))
                action("lock", lock);
            }}
          >
            <Field title="بداية الإقفال">
              <Input
                required
                type="date"
                value={lock.from_day}
                onChange={(e) => setLock({ ...lock, from_day: e.target.value })}
              />
            </Field>
            <Field title="نهاية الإقفال">
              <Input
                required
                type="date"
                min={lock.from_day}
                max={damascusDay()}
                value={lock.to_day}
                onChange={(e) => setLock({ ...lock, to_day: e.target.value })}
              />
            </Field>
            <Field title="البيان">
              <Input
                value={lock.notes}
                onChange={(e) => setLock({ ...lock, notes: e.target.value })}
              />
            </Field>
            <Button className="self-end" disabled={mutation.isPending || !warehouse}>
              إقفال الفترة
            </Button>
          </form>
        </>
      )}
      {reverseId ? (
        <form
          className="no-print flex flex-wrap gap-2 border border-destructive p-4"
          onSubmit={(e) => {
            e.preventDefault();
            const d = data.documents.find((d) => d.id === reverseId);
            if (d)
              action("reverse", {
                warehouse_id: d.warehouse_id,
                document_id: d.id,
                document_day: damascusDay(),
                notes: reverseReason,
                request_id: crypto.randomUUID(),
              });
          }}
        >
          <Input
            required
            minLength={3}
            aria-label="سبب عكس القيد"
            placeholder="سبب عكس القيد"
            value={reverseReason}
            onChange={(e) => setReverseReason(e.target.value)}
          />
          <Button disabled={mutation.isPending} variant="destructive">
            تأكيد العكس
          </Button>
          <Button type="button" variant="ghost" onClick={() => setReverseId("")}>
            إلغاء
          </Button>
        </form>
      ) : null}
    </div>
  );
  function documentTable(list: FinanceData["documents"]) {
    return (
      <GridTable headers={["المستند", "التاريخ", "الطرف / البيان", "المبلغ", "التفاصيل"]}>
        {!list.length ? (
          <tr>
            <td colSpan={5} className="p-8 text-center text-muted-foreground">
              لا توجد مستندات مالية
            </td>
          </tr>
        ) : (
          list.map((d) => (
            <tr key={d.id}>
              <td className={cell}>
                <span className="font-mono text-primary">J{d.code}</span>
                <p className="text-xs text-muted-foreground">{documentLabels[d.kind]}</p>
              </td>
              <td className={`${cell} whitespace-nowrap`}>{d.document_day}</td>
              <td className={cell}>
                {data.parties.find((p) => p.id === d.party_id)?.name || "—"}
                <p className="text-xs text-muted-foreground">{d.notes}</p>
                {data.invoices.find((i) => i.id === d.invoice_id)?.invoice_number}
              </td>
              <td className={`${cell} whitespace-nowrap`}>{money(d.amount)}</td>
              <td className={cell}>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => setDetail(detail === d.id ? "" : d.id)}
                >
                  تفاصيل
                </Button>
                {manage &&
                d.kind !== "reversal" &&
                !data.documents.some((r) => r.reversal_of === d.id) ? (
                  <Button
                    className="no-print"
                    size="icon"
                    variant="ghost"
                    aria-label={`عكس J${d.code}`}
                    title="عكس القيد"
                    onClick={() => {
                      setReverseId(d.id);
                      setReverseReason("");
                    }}
                  >
                    <RotateCcw className="size-4" />
                  </Button>
                ) : null}
                {detail === d.id ? (
                  <div className="mt-3 space-y-2">
                    {data.lines
                      .filter((l) => l.document_id === d.id)
                      .map((l, i) => (
                        <p className="whitespace-nowrap text-xs" key={i}>
                          {data.accounts.find((a) => a.id === l.account_id)?.name} · مدين{" "}
                          {money(l.debit)} · دائن {money(l.credit)}
                        </p>
                      ))}
                  </div>
                ) : null}
              </td>
            </tr>
          ))
        )}
      </GridTable>
    );
  }
  function statementTable() {
    return (
      <>
        <div className="flex flex-wrap gap-6 border-y border-border py-4">
          <span>الرصيد الافتتاحي: {money(statement.opening)}</span>
          <strong>
            الرصيد: {money(statement.balance)} {currency}
          </strong>
        </div>
        <GridTable headers={["التاريخ", "المستند", "البيان", "مدين", "دائن", "الرصيد"]}>
          {statement.rows.map((r) => (
            <tr key={r.document.id}>
              <td className={`${cell} whitespace-nowrap`}>{r.document.document_day}</td>
              <td className={cell}>J{r.document.code}</td>
              <td className={cell}>
                {documentLabels[r.document.kind]} · {r.document.notes}
              </td>
              <td className={cell}>{money(r.debit)}</td>
              <td className={cell}>{money(r.credit)}</td>
              <td className={cell}>{money(r.balance)}</td>
            </tr>
          ))}
        </GridTable>
      </>
    );
  }
}
