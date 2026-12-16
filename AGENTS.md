<!-- LOVABLE:BEGIN -->
> [!IMPORTANT]
> This project is connected to [Lovable](https://lovable.dev). Avoid rewriting
> published git history — force pushing, or rebasing/amending/squashing commits
> that are already pushed — as it rewrites history on Lovable's side and the
> user will likely lose their project history.
>
> Commits you push to the connected branch sync back to Lovable and show up in
> the editor, so keep the branch in a working state.
<!-- LOVABLE:END -->

- Rolling stock transformations are committed atomically by an authenticated database RPC, with linked immutable ledger movements and row locking, so partial consumption cannot duplicate inventory.
- Keep coil remainder on its original QR and record sheets as separately classified incoming movements, so stock and accounting share a single ledger.
- Rolling entry derives partial consumption from total sheet weights plus scrap and calls the atomic RPC, avoiding redundant weight input while preserving balance checks.
- Movement history is append-only: no delete privilege is granted and a database trigger rejects deletions, so corrections go through recorded edits instead of removal.
- Inventory grouping, period filtering and balance math live in a pure module next to its tests, so screens stay presentational and the rules stay checkable.
- Retired workflows keep their legacy schema inaccessible; validated constraints reject retired record categories and RPC grants are revoked so stale clients cannot recreate them.
- Operational movement logs exclude rolling-linked and scrap entries through a shared pure predicate; separate invoice and scrap screens preserve history without changing the inventory ledger.
- Admin reports and manager assistant use the shared pure manager-data helpers for current stock, operational totals and rolling scrap, so scrap cannot be mistaken for remaining coil stock.
- Reuse the ScrapLog component in service, admin and manager views so warehouse/date filtering and totals stay consistent.
- Daily reports use a pure Damascus-day section builder and a bundled Arabic font with a Worker-safe PDF renderer; paginate all reads and keep ledger transformations separate from operational logs.
- Daily PDF delivery uses a managed schedule, database claim and retained snapshots; preserve legacy image-archive callback authentication.
- Resolve account roles from protected user_roles rows without a keeper fallback; use shared role-home guards and role-aware return links so shared detail pages never send managers or accountants to the keeper home. Preserve server/RLS authorization; central administration has only setup tools while corrections have a separate role.
- Customer coil service uses isolated orders and immutable event snapshots via a role-checked, row-locked RPC; never write company ledger/rolling records, and use event snapshots for daily reporting so later transitions cannot rewrite past reports.
- Offline UI is retired; keep /offline as a redirect and ship the same-path service-worker cleanup without deleting encrypted legacy vaults, so returning installations stop caching safely.
- Invoice printing uses explicit A4 layout rules and a separate full-width contact row; never let screen breakpoints squeeze the company name beside unbroken phone numbers.
- Retired finance and manager bookkeeping bot code must stay removed; preserve historical schema and records with revoked client grants and disabled financial RPC access, so old clients cannot post while warehouse accountant verification continues independently.
- Material catalogs are shared only by users with protected staff roles; require the same staff predicate for reads and inserts so legitimate warehouse dimensions remain usable without admitting unrelated authenticated accounts.
- Steel category fields live in src/lib/catalog.ts; custom values are material_specs rows named catalog|<category>|<field>=<value>, so no schema change is needed.
- Resolve inventory display categories and dependent catalog options through pure catalog helpers; keep ledger names unchanged so legacy balances remain intact and warehouse screens and reports agree.

- Invoice price visibility fails closed via a protected staff-role allowlist; keeper history queries omit price fields and shared details fetch prices only for allowed roles.
- MovementDetails is shared by ledger and inventory; catalog display helpers annotate stored specifications without rewriting ledger keys, and derive per-metre weight only from numeric whole-bar weight and length.

- Branch managers, accountants and keepers require an assigned warehouse; can_see_warehouse enforces this across RLS and verification RPCs, and manager reports/assistant scope every source before returning data.
- Modifier reads all warehouses; correct_record enforces optimistic locks and atomic audit. Never grant staff administration or bypass immutable rolling.
- CustomerCoilLog reads immutable trust events independently of company rolling; verification is follow-up, and corrections invalidate the follow-up check. Keep the event constraint compatible with both customer_coil_action and correct_record so audited corrections can commit.
- Use the shared ThemeProvider and ThemeToggle for appearance controls; apply light colors through semantic CSS tokens so all role screens stay consistent without changing warehouse logic.
- Date-range filters use src/lib/date-range.ts and DateRangeFields so every log filters by the same inclusive local-day bounds.
- Daily archive is one PDF per active warehouse, claimed per (day, warehouse) via claim_warehouse_daily_report, so a failed branch retries without resending others.
- Invoice footer and printers are per-warehouse rows editable by admin only (warehouse_printers, warehouses.invoice_*), so branches print their own contact details.
- Manager assistant prefers GEMINI_API_KEY (Gemini OpenAI-compatible endpoint) and falls back to the built-in gateway, keeping branch-scoped context either way.
- Returns are import movements with return_of/return_reason created only via record_return RPC (row lock, warehouse check, weight cap), so returns stay in the single ledger and cannot exceed the export.
- Theme persists in localStorage masto:theme via a boot script in __root, so it never flashes back.
- AppShell renders role-aware MobileNav on phones; main reserves bottom padding for it.
- Keeper-added types are materials rows listed after the fixed catalog; their one free spec reuses the catalog|<name>|spec=<value> tag.
- Login page forwards a saved session to its role home; signedInUser keeps it on network failure.
- Per-warehouse Telegram bots live in server-only warehouse_bots (no client grants); invoice/archive sends use the warehouse bot and fall back to the shared bot only when none exists, and each bot touches only its own warehouse invoices.
