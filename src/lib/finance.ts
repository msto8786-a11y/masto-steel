export const currencies = ["SYP", "USD", "EUR"] as const;
export const documentLabels: Record<string, string> = {
  sale: "فاتورة مبيعات",
  purchase: "فاتورة مشتريات",
  receipt: "سند قبض",
  payment: "سند دفع",
  expense: "مصروف",
  payroll: "راتب",
  advance: "سلفة موظف",
  transfer: "تحويل صندوق / بنك",
  journal: "قيد يومية",
  opening: "رصيد افتتاحي",
  reversal: "قيد عكسي",
  confidential: "دفعة إدارية",
};
export type FinanceAccount = {
  id: string;
  code: string;
  name: string;
  kind: string;
  active: boolean;
};
export type FinanceParty = {
  id: string;
  warehouse_id: string;
  name: string;
  kind: string;
  phone: string;
  address: string;
  currency: string;
  credit_limit: number;
  active: boolean;
};
export type FinanceDocument = {
  id: string;
  code: number;
  warehouse_id: string;
  kind: string;
  document_day: string;
  currency: string;
  amount: number;
  party_id: string | null;
  invoice_id: string | null;
  reversal_of: string | null;
  notes: string;
  created_by_name: string;
};
export type FinanceLine = {
  document_id: string;
  account_id: string;
  party_id: string | null;
  debit: number;
  credit: number;
};
export type FinanceData = {
  role: string;
  warehouses: { id: string; name: string }[];
  accounts: FinanceAccount[];
  parties: FinanceParty[];
  documents: FinanceDocument[];
  lines: FinanceLine[];
  cashDocuments?: FinanceDocument[];
  cashLines?: FinanceLine[];
  periods: { id: string; warehouse_id: string; from_day: string; to_day: string; notes: string }[];
  invoices: {
    id: string;
    warehouse_id: string | null;
    invoice_number: string;
    customer_name: string;
    priced_total: number | null;
    priced: boolean;
    verified: boolean;
  }[];
};
export const money = (v: number) =>
  new Intl.NumberFormat("ar-SY", { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(v);
export function damascusDay() {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Damascus",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());
}
const cents = (v: number) => Math.round(v * 100);
export function journalBalanced(lines: { debit: number; credit: number }[]) {
  return (
    lines.length >= 2 &&
    lines.every(
      (l) =>
        Number.isFinite(l.debit) &&
        Number.isFinite(l.credit) &&
        l.debit >= 0 &&
        l.credit >= 0 &&
        l.debit > 0 !== l.credit > 0,
    ) &&
    lines.reduce((s, l) => s + cents(l.debit), 0) > 0 &&
    lines.reduce((s, l) => s + cents(l.debit) - cents(l.credit), 0) === 0
  );
}
export function canManageFinance(role: string) {
  return role === "admin" || role === "manager";
}
export function canReadFinance(role: string) {
  return ["admin", "manager", "accountant"].includes(role);
}
export function financeSummary(
  data: Pick<FinanceData, "accounts" | "documents" | "lines">,
  currency: string,
  warehouse: string,
  from: string,
  to: string,
) {
  const docs = data.documents.filter(
    (d) =>
      d.currency === currency &&
      (!warehouse || d.warehouse_id === warehouse) &&
      (!to || d.document_day <= to),
  );
  const byId = new Map(docs.map((d) => [d.id, d]));
  const rows = data.accounts.map((a) => {
    let opening = 0,
      debit = 0,
      credit = 0;
    for (const l of data.lines) {
      const d = byId.get(l.document_id);
      if (!d || l.account_id !== a.id) continue;
      if (from && d.document_day < from) opening += cents(l.debit) - cents(l.credit);
      else {
        debit += cents(l.debit);
        credit += cents(l.credit);
      }
    }
    return {
      ...a,
      opening: opening / 100,
      debit: debit / 100,
      credit: credit / 100,
      balance: (opening + debit - credit) / 100,
    };
  });
  const income = rows
    .filter((r) => r.kind === "income")
    .reduce((s, r) => s + r.credit - r.debit, 0);
  const expenses = rows
    .filter((r) => r.kind === "expense")
    .reduce((s, r) => s + r.debit - r.credit, 0);
  const assets = rows.filter((r) => r.kind === "asset").reduce((s, r) => s + r.balance, 0);
  const liabilities = rows.filter((r) => r.kind === "liability").reduce((s, r) => s - r.balance, 0);
  const equity = rows.filter((r) => r.kind === "equity").reduce((s, r) => s - r.balance, 0);
  const retained = rows
    .filter((r) => r.kind === "income" || r.kind === "expense")
    .reduce((s, r) => s - r.balance, 0);
  return {
    rows,
    income,
    expenses,
    profit: income - expenses,
    assets,
    liabilities,
    equity,
    retained,
  };
}
export function accountStatement(
  data: Pick<FinanceData, "documents" | "lines">,
  currency: string,
  warehouse: string,
  from: string,
  to: string,
  accountId?: string,
  partyId?: string,
) {
  const docs = data.documents
    .filter(
      (d) =>
        d.currency === currency &&
        (!warehouse || d.warehouse_id === warehouse) &&
        (!to || d.document_day <= to),
    )
    .sort((a, b) => a.document_day.localeCompare(b.document_day) || a.code - b.code);
  let balance = 0,
    opening = 0;
  const rows: { document: FinanceDocument; debit: number; credit: number; balance: number }[] = [];
  for (const d of docs) {
    const lines = data.lines.filter(
      (l) =>
        l.document_id === d.id &&
        (!accountId || l.account_id === accountId) &&
        (!partyId || l.party_id === partyId),
    );
    if (!lines.length) continue;
    const debit = lines.reduce((s, l) => s + cents(l.debit), 0),
      credit = lines.reduce((s, l) => s + cents(l.credit), 0);
    balance += debit - credit;
    if (from && d.document_day < from) {
      opening = balance;
      continue;
    }
    rows.push({ document: d, debit: debit / 100, credit: credit / 100, balance: balance / 100 });
  }
  return { opening: opening / 100, balance: balance / 100, rows };
}
