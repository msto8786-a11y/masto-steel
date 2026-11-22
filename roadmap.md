# Restore warehouse-only application
- [ ] Restore the pre-finance application and operational accountant review screen; retain hosted warehouse data and current dependencies.
- [ ] Retire financial access and manager finance bot without deleting historical records.
- [ ] Address material catalog access findings while preserving legitimate warehouse use.
- [ ] Run relevant tests and verify signed-in accountant navigation on phone/tablet.

# Simplified warehouse entry
- [x] Manager Telegram conversation memory: persistent last-20-message context, isolated account/warehouse/conversation, reset and scoped confirmation. Nine tests pass; real AI multi-message clarification → 137000 cash supplier payment → confirmation verified with mocked storage/Telegram and no hosted writes.
- [ ] Published Telegram memory flow — requires publication, then a real Telegram follow-up and confirmation check; real Telegram delivery/storage were not exercised by the isolated test.
- [x] Correct invoice header compression; actual header verified with sample invoice at 360px/820px and A4 PDF, without hosted writes. Signed-in invoice issuance and Android print dialog remain unverified (requester has no matching auth account).
- [x] Remove movement invoice numbers, unify dimension inputs, compact notes.
- [x] Fit invoicing to phone and tablet screens.
- [x] Remove scrap options and simplify rolling while preserving atomic conversion.
- [x] Reset operational data, preserving accounts, warehouses and settings; confirmed all operational tables empty.
- [x] Five calculation tests passed; preview build OK; phone/tablet login screens checked.
- [x] Authenticated screen and save-flow checks — signed in as pin-2000@masto.local in the preview; inventory, export and admin screens verified.

# Inventory accuracy and history
- [x] Inventory date filter (من/إلى) with balance carried to the last day of the period; verified in preview.
- [x] Movement history cannot be deleted — delete privilege removed and blocked in the database; signed-in admin delete attempt affected 0 rows.
- [x] Coil entry hides the piece count; counted materials keep an optional count shown as "-" when unknown.
- [x] Export weight suggested from average piece weight when a count is entered, and stays editable.
- [x] Fourteen calculation tests passed (inventory + rolling); TypeScript and preview build clean.

# Arabic codes
- [x] QR codes: R coil, L sheets, M other, F invoices; rolled sheets named "لوح مدرفل"; code shown under material in stock.
- [x] Invoice rows in movement log open a details popup; sheet names shown without suffix.

# Accountant types and rolling scrap
- [x] Accountant log: each movement is one type (وارد / صادر / أمانة / هالك) with a type filter.
- [x] Rolling: optional scrap weight and note; sheets + scrap must equal the used coil weight.

# Retire consignments
- [x] Remove consignment entry, reports, filters and special rolling/export flows.
- [x] Delete only consignment records and linked rolling data; prevent new consignments. Zero owners/consignment movements remain; six accounts and two warehouses preserved.
- [x] Verify calculations and database cleanup: 16 tests passed and preview build OK.
- [ ] Signed-in screen checks — session minting could not match the requesting user's account; requires preview sign-in.

# Separate warehouse logs
- [x] Show scrap per rolling job and a dedicated scrap log.
- [x] Movement logs contain only ordinary imports/exports, not invoices or rolling entries.
- [x] Add invoice history and invoice details under Services.
- [x] All 21 calculation/filter tests pass and preview build OK.
- [ ] Signed-in end-to-end checks — no auth account matches requesting user; requires preview sign-in.

# Consistent logs and assistant data
- [x] Align admin, manager, checks and daily statistics with separate operational, invoice, rolling and scrap logs; exclude scrap from export availability and current-stock reports.
- [x] Give the assistant explicit rolling scrap and correctly classified current stock; all 26 calculation/filter tests pass, preview build OK.
- [x] Live AI prompt check with the existing scrap sample returned R12 = 499 kg, R17 = 1 kg, total = 500 kg; public mobile page has no overflow.
- [ ] Authenticated admin/manager end-to-end verification — session minting cannot match the requesting user; requires signing into the preview. Public-page hydration recovery warnings were observed; private screens were not verified.

# Complete daily PDF
- [x] Build an 11-section paginated Arabic PDF with daily receipts, dispatches, invoice items, rolling, scrap, end-of-day stock, corrections and available archive images.
- [x] Add admin/manager download/send, retained daily snapshots and a managed 00:10 Damascus delivery (01:10/02:10 retry runs; successful reports are skipped). Preserve legacy image archive schedule/authentication.
- [x] Visually checked all sample and actual PDF pages; fixed reversed Arabic, unsupported Latin glyphs and reversed specs. Real 2026-11-12 report sent to archive bot and stored (11 pages); second run skipped it, unauthenticated call returned 401.
- [ ] Automatic published delivery — publish the new app version so the configured schedule reaches the new callback.
- [ ] Signed-in button checks — no auth account matches requester; scheduled real-data flow is verified, admin/manager buttons await preview sign-in.

# Role-safe navigation
- [x] Shared movement/detail return links resolve to the manager/accountant home, not keeper tools.
- [x] Guard role homes and keeper entry/services pages; preserve admin operational access and reject missing roles rather than defaulting to keeper. Clear old account queries before login.
- [x] All 36 tests pass; preview build OK; signed-out protected routes redirect correctly and mobile login has no overflow.
- [ ] Signed-in manager detail/return check — session minting found no account matching requester; requires preview sign-in.

# Isolated customer coil service
- [x] Add isolated receipt, flattening, delivery and accountant confirmation without pricing or company ledger writes.
- [x] Add keeper service access and read views for accountant, admin and manager; include a separate daily PDF section.
- [x] All 39 tests pass; verified isolated schema, RPC-only writes, no anonymous RPC access and protected mobile/tablet navigation; preview build OK.
- [ ] Signed-in receipt → flatten → delivery → accountant UI check — no auth account matches requester; requires preview sign-in or approval for a chosen test account.

# Full offline operation
- [x] Enroll an online-verified device/account and persist encrypted local data; real keeper enrollment, wrong-code rejection and reopen verified.
- [x] Local receipts, dispatches, partial rolling, isolated customer receipt/flatten/delivery, invoices and archive drafts; all seven flows saved offline and synchronized with real keeper account.
- [x] Role-scoped accounting confirmation and append-only conflict corrections; pure count/weight/isolation rules tested.
- [x] Authenticated atomic sync receipts, dependency resolution, warehouse stock locks, original dates and searchable temporary-code aliases. Nine exact replays created no duplicate receipts; altered replay and foreign warehouse rejected.
- [x] Guarded generated service worker targets local opening and bundled font/assets; remove legacy unscoped API caches. Arabic local PDF and encrypted backup generated; phone/tablet overflow checks passed.
- [x] Delayed invoice pricing notification verified (F2 has a bot message); retained offline report delivery added with retry visibility.
- [ ] Published cold-start/offline relaunch and app-cache update test — requires publishing this version; preview intentionally does not register the worker.
- [ ] Published multi-day archive-bot report delivery check — awaits publication and successful external delivery; invoice-bot send verified.

# Invoice presentation
- [x] Remove stamp/signature block and "القطاع الرابع" from the address; add total weight in Arabic words under the total. Tafqeet rules tested (62 lib tests pass), TypeScript and preview build clean, sheet layout checked at A4 and phone widths.

# Integrated accounting
- [x] Add protected double-entry accounts, customer/supplier cards, credit limits and currency-separated balances.
- [x] Add receipts, payments, financial sales/purchases, expenses, payroll/advances, opening/manual journals, invoice linking and reversals.
- [x] Add cash/bank ledgers, party statements, trial balance, income statement, balance sheet and period locking; connect accountant/manager/admin navigation.
- [x] Verify pure accounting rules and usable sample phone/tablet screens; 68 tests pass and signed-out route protection works.
- [ ] Authenticated posting and reversal end-to-end — session minting has no matching requester account; needs preview sign-in.
- [x] Document scope and limitations: financial purchase posting does not receive stock; new financial entries are online-only; financial daily archive/assistant, FX, tax, depreciation and automated payroll remain outside this delivered foundation.
