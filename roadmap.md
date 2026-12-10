# Restore warehouse-only application
- [ ] Update bar-weight and profile/pipe selectors, and split inventory and reports across all steel categories without rewriting movements.
- [ ] Run catalog, stock and report regression tests; check the updated selectors and inventory layout.
- [x] Restore the pre-finance application and operational accountant review screen; retain hosted warehouse data and current dependencies.
- [x] Retire financial access and manager finance bot without deleting historical records; 72 warehouse movements, 23 invoices and 40 archived financial documents retained.
- [x] Address material catalog access findings while preserving legitimate warehouse use; read/insert now require protected staff roles.
- [x] Run 65 calculation and live-access tests and verify public phone/tablet pages and protected accountant redirect; preview build OK.
- [ ] Signed-in accountant navigation — requester has no matching account and temporary test account creation was declined; requires preview sign-in. Publish restored pages for the live site.

