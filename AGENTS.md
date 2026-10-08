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
- Keep coil remainder on its original QR and record sheets and scrap as separately classified incoming movements, so existing stock and accounting views retain a single ledger.
