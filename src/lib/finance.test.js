import { test, expect } from "bun:test";
import {
  journalBalanced,
  financeSummary,
  accountStatement,
  canManageFinance,
  canReadFinance,
} from "./finance";
const accounts = [
  { id: "cash", code: "1001", kind: "asset" },
  { id: "ar", code: "1100", kind: "asset" },
  { id: "capital", code: "3000", kind: "equity" },
  { id: "sales", code: "4000", kind: "income" },
  { id: "expense", code: "5100", kind: "expense" },
];
const documents = [
  { id: "o", code: 1, currency: "USD", warehouse_id: "w", document_day: "2026-11-01" },
  { id: "s", code: 2, currency: "USD", warehouse_id: "w", document_day: "2026-11-15" },
  { id: "r", code: 3, currency: "USD", warehouse_id: "w", document_day: "2026-11-15" },
  { id: "foreign", code: 4, currency: "SYP", warehouse_id: "w", document_day: "2026-11-15" },
];
const lines = [
  { document_id: "o", account_id: "cash", debit: 1000, credit: 0 },
  { document_id: "o", account_id: "capital", debit: 0, credit: 1000 },
  { document_id: "s", account_id: "ar", party_id: "p", debit: 500, credit: 0 },
  { document_id: "s", account_id: "sales", debit: 0, credit: 500 },
  { document_id: "r", account_id: "cash", debit: 200, credit: 0 },
  { document_id: "r", account_id: "ar", party_id: "p", debit: 0, credit: 200 },
  { document_id: "foreign", account_id: "cash", debit: 999999, credit: 0 },
];
test("double-entry rejects imbalance and two-sided lines", () => {
  expect(
    journalBalanced([
      { debit: 50, credit: 0 },
      { debit: 0, credit: 20 },
    ]),
  ).toBe(false);
  expect(
    journalBalanced([
      { debit: 50, credit: 50 },
      { debit: 0, credit: 10 },
    ]),
  ).toBe(false);
  expect(
    journalBalanced([
      { debit: 50, credit: 0 },
      { debit: 0, credit: 50 },
    ]),
  ).toBe(true);
});
test("receipt decreases customer debt from 500 to 300", () => {
  expect(accountStatement({ documents, lines }, "USD", "w", "", "", "ar", "p").balance).toBe(300);
});
test("period carries opening balance and isolates currencies", () => {
  const s = financeSummary({ accounts, documents, lines }, "USD", "w", "2026-11-15", "2026-11-15");
  expect(s.rows.find((r) => r.id === "cash").opening).toBe(1000);
  expect(s.rows.find((r) => r.id === "cash").balance).toBe(1200);
  expect(s.profit).toBe(500);
  expect(s.assets).toBe(s.liabilities + s.equity + s.retained);
});
test("warehouse filter prevents mixing company branches", () => {
  expect(financeSummary({ accounts, documents, lines }, "USD", "other", "", "").assets).toBe(0);
});
test("reversing a sale cancels customer debt and revenue", () => {
  const rev = {
    id: "rev",
    code: 5,
    currency: "USD",
    warehouse_id: "w",
    document_day: "2026-11-15",
  };
  const result = financeSummary(
    {
      accounts,
      documents: [...documents, rev],
      lines: [
        ...lines,
        { document_id: "rev", account_id: "ar", party_id: "p", debit: 0, credit: 500 },
        { document_id: "rev", account_id: "sales", debit: 500, credit: 0 },
      ],
    },
    "USD",
    "w",
    "",
    "",
  );
  expect(result.profit).toBe(0);
  expect(result.rows.find((r) => r.id === "ar").balance).toBe(-200);
});
test("keeper has no financial access and accountant cannot manage controls", () => {
  expect(canReadFinance("keeper")).toBe(false);
  expect(canManageFinance("accountant")).toBe(false);
  expect(canManageFinance("manager")).toBe(true);
});
