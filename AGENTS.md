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
- Complete daily PDF delivery uses a dedicated managed schedule, a database claim and retained PDF snapshots; preserve the legacy unmanaged image-archive callback authentication.
- Resolve account roles from protected user_roles rows without a keeper fallback; use shared role-home guards and role-aware return links so shared detail pages never send managers or accountants to the keeper home. Preserve existing admin operational access and server/RLS authorization.
- Customer coil service uses isolated orders and immutable event snapshots via a role-checked, row-locked RPC; never write company ledger/rolling records, and use event snapshots for daily reporting so later transitions cannot rewrite past reports.
- Offline work lives in a separate local route with AES-GCM encrypted IndexedDB vaults; local identity never authorizes hosted writes, which use authenticated idempotent RPC receipts, original occurrence times and stock locks.
- Persist resolved sync requests before dispatch and retain acknowledged operations until a complete snapshot includes them, so lost responses and interrupted refreshes cannot duplicate inventory or erase local balance.
- Keep offline report snapshots separate from scheduled daily snapshots and preserve operation-day timestamps, so late multi-day synchronization does not overwrite previously delivered daily archives.
- Invoice printing uses explicit A4 layout rules and a separate full-width contact row; never let screen breakpoints squeeze the company name beside unbroken phone numbers.
- Financial transactions use authenticated warehouse-scoped RPCs with immutable balanced journal lines, idempotent request IDs, per-currency ledgers, period locks and linked reversals; financial posting never changes physical stock.
- Accounting reports derive from the shared pure finance module; sales cost is explicitly recorded rather than inferred from kilogram inventory, so missing cost cannot masquerade as a verified margin.
- Manager Telegram bot posts finance documents only after inline confirmation, via a service-only RPC that impersonates the linked admin/manager, so AI misreads cannot silently change the ledger.
- Manager bot context is persisted in service-only conversation rows scoped by linked actor, warehouse and chat; reset/relink rotates the conversation and confirmation drafts are bound to that scope, so follow-ups cannot leak context or authorize stale postings.
