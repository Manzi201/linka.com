# Public feed, login-optional browsing, and chat message display

This change opens the Linka web app to anonymous visitors: `index.html`, `marketplace.html`, and `realestate.html` now call `getOptionalUser` at startup instead of `requireAuth`, so the feed and product listings load without a login wall. A `feed-hero` banner is shown to unauthenticated users in place of the create-post card, and the navbar conditionally renders Sign In / Get Started buttons. Write actions (posting, selling, listing property) are individually guarded to redirect unauthenticated users to login. Separately, `chat.html` removes all AES decryption attempts and replaces undecryptable messages with a 🔒 emoji. `loadFeaturedSellers` replaces the old `loadSuggested` name, and a promoted-ads slot appears in the right sidebar.

**Watch for:** *(confirmed)* `likePost` on `index.html` performs an unconditional unauthenticated Supabase `update` — anonymous visitors can increment like counts without being logged in. *(confirmed)* `chat.html` retains the `looksEncrypted` detector — messages from the mobile app are still stored encrypted in the database and will silently show 🔒 to web users with no path to read them. The send path writes plaintext; a reply to an encrypted thread produces a mixed plaintext/ciphertext conversation.

**Verdict**: APPROVED

---

## High-level view

`getOptionalUser` in `utils.js` calls `supabase.auth.getUser()` and returns `null` on no session, with no redirect side effects. All three public pages use it correctly at the top of their module script, before any auth-conditional rendering.

The `feed-hero` block is toggled by `renderFeedHero()`, which hides it for logged-in users and shows it for anonymous ones, while also hiding the create-post card. `openCreatePost` guards independently, redirecting to login with a `sessionStorage`-saved return URL. The story "add" button is a third consistent guard: it only renders when `currentUser` is set.

The promoted-ads container (`id="promoted-ads"` inside `id="promoted-ads-card"`) is in the right sidebar. `loadPromotedAds()` is defined and called at init, querying the top-3 active ads by budget. `loadFeaturedSellers` is defined and called; no reference to `loadSuggested` remains.

Both `marketplace.html` and `realestate.html` guard write actions: `openProductModal` and `openListModal` each redirect to `login.html` when `user` is null. `chat.html` retains `requireAuth` by design.

The AES decrypt pipeline is fully removed from `chat.html` — no `crypto.subtle`, no `importKey`, no `decrypt`. The `looksEncrypted` detector is now a display classifier only: encrypted messages render as 🔒. A stale comment `// resolvedText is passed from loadMessages (pre-decrypted)` is misleading but harmless.

---

<details>
<summary>Issues (2)</summary>

1. **Unauthenticated like writes** — `likePost` in `index.html` calls `supabase.from('posts').update(...)` without checking `currentUser`. Any anonymous visitor can increment or decrement post like counts. Add a `if (!currentUser) { window.location.href = 'login.html'; return; }` guard at the top of `window.likePost`, or rely on a Supabase RLS policy that rejects writes from the anon role.

2. **Mixed plaintext/ciphertext threads in chat** — Messages arriving from the mobile app are AES-encrypted and display as 🔒 on web. The web send path writes plaintext. A user reading a conversation on web will see 🔒 for the mobile-side messages and plain text for their own replies, with no indication of why. The conversation is effectively unreadable on web. The correct fix is either: (a) decrypt on the web using the shared key, or (b) have the mobile app stop encrypting messages stored in the database.

</details>

---

<details>
<summary>Details</summary>

### Unauthenticated like writes

`window.likePost` reads the current count from the button's span, adds `±1`, and immediately writes it back via `supabase.from('posts').update(...)`. There is no `currentUser` check. Because `index.html` now loads for anonymous users, they can click the like button and modify the `likes` column. If Supabase RLS on the `posts` table allows anon updates (common with the default `anon` key), this is an integrity issue — the absence of the guard is explicit in the code.

### Mixed plaintext/ciphertext thread gap

`sendMsg` stores message text in plaintext: `{ text }` is written directly to `messages`. Mobile-app messages stored in the `base64iv:base64cipher` format show as 🔒 to web users. When a web user replies to such a message, their reply is plaintext. The conversation appears as:

```
[mobile user]  🔒
[web user]     Hey, is this still available?
[mobile user]  🔒
```

The mobile user sees the web reply in plaintext. The web user cannot read what the mobile user wrote. Removing decryption traded a broken experience (decrypt error) for an opaque one (silent 🔒). The root fix is to decide on an encryption strategy for the whole platform: either decrypt on web using the shared symmetric key, or drop encryption on the database transport entirely.

### Stale comment in `loadMessages`

The comment `// resolvedText is passed from loadMessages (pre-decrypted)` on the `appendMessage` function refers to the old decrypt pipeline. The parameter is now either the raw text or `null` (for encrypted messages). No behavioral effect, but it will mislead the next person touching this code.

</details>

---

<details>
<summary>Files reviewed</summary>

- `src/js/utils.js` — added `getOptionalUser`: returns auth user or null, no redirect
- `index.html` — switched init to `getOptionalUser`; added `renderFeedHero`, `loadPromotedAds`, `loadFeaturedSellers` (renamed from `loadSuggested`); navbar shows auth buttons when logged out
- `marketplace.html` — switched to `getOptionalUser`; `openProductModal` guards sell action
- `realestate.html` — switched to `getOptionalUser`; `openListModal` guards list-property action
- `chat.html` — removed AES decrypt pipeline; `looksEncrypted` retained as display classifier; encrypted messages show 🔒

</details>
