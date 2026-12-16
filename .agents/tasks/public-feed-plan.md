# Implementation Plan — Linka Web: Public Feed, Hero, Promoted Ads, Sidebar, Chat Fix

## Codebase Inventory (read before editing)

### `src/js/utils.js`
- **`requireAuth(supabase)`** — exists, lines 85-91. Calls `supabase.auth.getUser()`, redirects to `/login.html` and throws `'redirect'` if no user.
- **`getOptionalUser`** — does NOT exist yet. Must be added.
- All other exports present: `fmtPrice`, `timeAgo`, `toast`, `whatsappLink`, `detectProvider`, `avatarUrl`, `esc`, `initTheme`, `toggleTheme`, `debounce`.

### `index.html` — `<script type="module">`
Key functions that exist:
| Function | Status |
|---|---|
| `renderNavbar()` | exists |
| `renderSidebarProfile()` | exists |
| `renderSidebarNav()` | exists |
| `renderFooter()` | exists |
| `loadStories()` | exists |
| `loadPosts()` | exists |
| `loadSuggested()` | exists — queries `profiles` where `role='seller'`, renders into `#suggested-sellers` |
| `loadTrending()` | exists — queries `products`, renders into `#trending-products` |
| `loadFriends()` | exists |
| `loadHomeAds()` | exists — queries `ads`, renders into `#home-ads` |
| `openCreatePost()` | exists — opens `#modal-create-post` with NO auth check |
| `renderFeedHero()` | does NOT exist yet |
| `loadFeaturedSellers()` | does NOT exist yet |
| `loadPromotedAds()` | does NOT exist yet |

Key HTML IDs in `index.html`:
- `#navbar`, `#sidebar-profile-card`, `#sidebar-nav`, `#friends-list`
- `#create-post-card` — the "What's on your mind?" card (must be hidden for anonymous)
- `#create-post-avatar`, `#post-modal-avatar`
- `#stories-row`
- `#posts-feed`, `#posts-load-more`
- `#suggested-sellers` — inside right sidebar `.feed-right-col`
- `#trending-products` — inside right sidebar
- `#home-ads` — inside right sidebar
- `#modal-create-post` — create post modal
- `#site-footer`
- `#story-viewer` and children

Right sidebar structure:
```html
<aside class="feed-right-col">
  <div class="card" ...>  <!-- Suggested Sellers card -->
    <div id="suggested-sellers">...</div>
  </div>
  <div class="card" ...>  <!-- Trending Products card -->
    <div id="trending-products">...</div>
  </div>
  <div id="home-ads"></div>
</aside>
```
The hero `<div id="feed-hero">` does NOT exist yet — must be injected into the HTML above `#stories-row`.

### `marketplace.html` — `<script type="module">`
- `const user = await requireAuth(supabase)` — line after `initTheme()`. Must change to `getOptionalUser`.
- `window.openProductModal()` — exists, opens `#modal-sell` with NO auth check. Must add guard.
- `window.goToOrder(id)` — exists, shows toast. Must add auth guard.
- `window.openWhatsApp(id)` — exists, opens WhatsApp link. No guard needed (works for anyone).
- `renderNavbar()` — references `profile?.profile_image` and `profile?.username`. Must handle `profile` being null.
- `await initNotifications(supabase, user.id)` — will fail if `user` is null. Must guard.

### `realestate.html` — `<script type="module">`
- `const user = await requireAuth(supabase)` — line after `initTheme()`. Must change to `getOptionalUser`.
- `window.openListModal()` — exists, opens `#modal-list` with NO auth check. Must add guard.
- `renderNavbar()` — references `profile`. Must handle null profile.
- `await initNotifications(supabase, user.id)` — must guard.
- `window.handleList(e)` — inserts with `owner_id: user.id`. Already protected because form button calls `openListModal` which will redirect if not logged in; still safe to keep the `user.id` reference inside.

### `chat.html` — `<script type="module">`
- `requireAuth` stays — chat always requires login (keep unchanged).
- `batchDecrypt(msgs)` — exists. Must be REMOVED.
- `resolveTextFromMap(msg, decryptMap)` — exists. Must be REMOVED.
- `looksEncrypted(t)` — exists. KEEP (still needed for `previewOf` and display branch).
- `previewOf(msg)` — exists. Update: replace `'🔒 Encrypted'` text with `'🔒'`.
- `appendMessage(msg, isOwn, resolvedText)` — exists. Must simplify: remove decrypt map lookup; show `🔒` emoji only (not full "Encrypted message" label with SVG icon) for encrypted messages.
- `loadMessages(partnerId)` — exists. Remove `batchDecrypt` call and `decryptMap` usage; pass resolved text directly.
- Realtime handler (`.on('postgres_changes', ...)`) — calls `batchDecrypt`. Must simplify.

---

## Implementation Plan

- [ ] 1. Add `getOptionalUser` to `src/js/utils.js`.
      Append the new exported async function after `requireAuth`. Do NOT modify `requireAuth` — it remains for pages that still require auth (`chat.html`, `profile.html`, `admin.html`).
      ```js
      export async function getOptionalUser(supabase) {
        const { data: { user } } = await supabase.auth.getUser();
        return user; // null if not logged in — no redirect
      }
      ```
      **Files:** `Linka-Web/src/js/utils.js`
      **Verify:** Open browser DevTools console on any page that imports utils.js; confirm no syntax errors. Alternatively check with `node --input-type=module < src/js/utils.js` if Node is available. The file has no build step so visual inspection of no thrown errors is the check.

- [ ] 2. Rewrite `index.html` init to use `getOptionalUser`, update navbar, guard `openCreatePost`, and handle anonymous sidebar.
      This is the largest change. Do all of these together because they share `currentUser`:

      **2a. Import change** — in the `import` block at top of the `<script type="module">`:
      - Replace `requireAuth` import with `getOptionalUser` (keep all other imports identical).
      - Add `getOptionalUser` to the named import from `./src/js/utils.js`.

      **2b. Init block** — Replace the entire `try { currentUser = await requireAuth(...) ... } catch` block with:
      ```js
      currentUser = await getOptionalUser(supabase);
      if (currentUser) {
        currentProfile = await getProfile(currentUser.id).catch(() => null);
        window._openUserProfile = (uid) => openUserProfile(supabase, uid, currentUser.id);
        initNotifications(supabase, currentUser.id).catch(e => console.warn('notif:', e));
      }
      renderNavbar();
      renderSidebarProfile();
      renderSidebarNav();
      renderFooter();
      renderFeedHero();
      loadStories().catch(e => console.warn('stories', e));
      loadPosts().catch(e => console.warn('posts', e));
      loadFeaturedSellers().catch(e => console.warn('featured sellers', e));
      loadTrending().catch(e => console.warn('trending', e));
      if (currentUser) {
        loadFriends().catch(e => console.warn('friends', e));
      }
      loadHomeAds().catch(e => console.warn('ads', e));
      loadPromotedAds().catch(e => console.warn('promoted ads', e));
      ```

      **2c. `renderNavbar()`** — replace the `<div class="nav-right">` block to show auth buttons vs. avatar+signout based on `currentUser`:
      ```js
      const authSection = currentUser
        ? `<button class="nav-avatar-btn" onclick="location.href='profile.html'">
             <img src="${avatarUrl(currentProfile?.profile_image, currentProfile?.username)}" alt="">
             <span>${esc(currentProfile?.username ?? 'Me')}</span>
           </button>
           <button class="nav-sign-out" onclick="window._so()" title="Sign out">${LogOut}</button>`
        : `<a href="login.html" class="btn btn-secondary btn-sm">Sign In</a>
           <a href="login.html?tab=signup" class="btn btn-primary btn-sm">Get Started</a>`;
      // Replace the nav-right div content with authSection
      ```

      **2d. `renderSidebarProfile()`** — guard: if `!currentProfile` (anonymous), show a login-prompt card:
      ```js
      function renderSidebarProfile() {
        const p = currentProfile;
        if (!p) {
          document.getElementById('sidebar-profile-card').innerHTML = `
          <div style="text-align:center;padding:8px 0;">
            <div style="font-weight:900;font-size:15px;margin-bottom:8px;">Welcome to Linka</div>
            <p style="font-size:13px;color:var(--text-muted);margin-bottom:16px;">Sign in to post, follow sellers, and more.</p>
            <a href="login.html" class="btn btn-primary" style="width:100%;justify-content:center;">Sign In</a>
            <a href="login.html?tab=signup" class="btn btn-secondary" style="width:100%;justify-content:center;margin-top:8px;">Get Started Free</a>
          </div>`;
          document.getElementById('create-post-avatar').src = avatarUrl('', 'User');
          document.getElementById('post-modal-avatar').src  = avatarUrl('', 'User');
          return;
        }
        // ... existing logged-in content unchanged ...
      }
      ```

      **2e. `renderSidebarNav()`** — guard `isAdmin`/`isSeller` checks with `currentProfile` null-safe (they already use `currentProfile?.role` so they're safe; no change needed).

      **2f. `openCreatePost()`** — add auth guard:
      ```js
      window.openCreatePost = () => {
        if (!currentUser) { window.location.href = 'login.html'; return; }
        document.getElementById('modal-create-post').classList.add('open');
      };
      ```

      **2g. `renderPost()`** — fix the reference `post.user_id === currentUser.id` which will throw if `currentUser` is null:
      ```js
      const isMe = currentUser ? post.user_id === currentUser.id : false;
      ```

      **2h. `loadStories()` addBtn** — the add-story button references `currentProfile` for the avatar. Wrap it:
      ```js
      const addBtn = currentUser ? `...existing add story button HTML...` : '';
      ```

      **Files:** `Linka-Web/index.html`
      **Verify:** Open `index.html` in browser without being logged in. The feed posts and stories should load. Navbar shows "Sign In" / "Get Started" buttons. No JS errors in console. Clicking "What's on your mind?" redirects to `login.html`.

- [ ] 3. Add `<div id="feed-hero">` to `index.html` HTML and add `renderFeedHero()` function.

      **3a. HTML** — Insert this block immediately before the `<div class="stories-row" id="stories-row">` element in the center feed column:
      ```html
      <div id="feed-hero" style="display:none;">
        <div style="background:var(--gradient-primary);border-radius:24px;padding:32px;margin-bottom:24px;position:relative;overflow:hidden;">
          <div style="position:absolute;top:-40px;right:-40px;width:200px;height:200px;border-radius:50%;background:rgba(255,255,255,.1);pointer-events:none;"></div>
          <div style="position:absolute;bottom:-60px;left:-20px;width:160px;height:160px;border-radius:50%;background:rgba(255,255,255,.08);pointer-events:none;"></div>
          <div style="position:relative;z-index:1;">
            <div style="font-size:11px;font-weight:800;text-transform:uppercase;letter-spacing:.6px;color:rgba(255,255,255,.7);margin-bottom:8px;">Welcome to Linka</div>
            <h2 style="font-size:clamp(1.4rem,4vw,2rem);font-weight:900;color:#fff;letter-spacing:-1px;line-height:1.15;margin-bottom:12px;">Rwanda's Super App<br>for Buying, Selling &amp; Connecting</h2>
            <p style="font-size:14px;color:rgba(255,255,255,.8);margin-bottom:24px;max-width:380px;line-height:1.6;">Discover products, find your dream home, chat with sellers, and join a growing community.</p>
            <div style="display:flex;gap:10px;flex-wrap:wrap;">
              <a href="login.html?tab=signup" class="btn" style="background:#fff;color:var(--linka-pink);font-weight:900;border-radius:999px;">Get Started Free</a>
              <a href="marketplace.html" class="btn" style="background:rgba(255,255,255,.18);color:#fff;border:1.5px solid rgba(255,255,255,.3);border-radius:999px;backdrop-filter:blur(10px);">Browse Products</a>
            </div>
          </div>
        </div>
        <div style="display:flex;gap:8px;overflow-x:auto;padding-bottom:4px;margin-bottom:20px;scrollbar-width:none;">
          <div style="display:inline-flex;align-items:center;gap:6px;padding:7px 14px;background:var(--surface);border:1.5px solid var(--border);border-radius:999px;white-space:nowrap;font-size:12px;font-weight:700;">🛍️ Marketplace</div>
          <div style="display:inline-flex;align-items:center;gap:6px;padding:7px 14px;background:var(--surface);border:1.5px solid var(--border);border-radius:999px;white-space:nowrap;font-size:12px;font-weight:700;">🏘️ Real Estate</div>
          <div style="display:inline-flex;align-items:center;gap:6px;padding:7px 14px;background:var(--surface);border:1.5px solid var(--border);border-radius:999px;white-space:nowrap;font-size:12px;font-weight:700;">💬 Real-time Chat</div>
          <div style="display:inline-flex;align-items:center;gap:6px;padding:7px 14px;background:var(--surface);border:1.5px solid var(--border);border-radius:999px;white-space:nowrap;font-size:12px;font-weight:700;">📱 Mobile App</div>
        </div>
      </div>
      ```

      **3b. JS function** — add `renderFeedHero()` in the script, after `renderSidebarNav()`:
      ```js
      function renderFeedHero() {
        const hero = document.getElementById('feed-hero');
        if (!hero) return;
        hero.style.display = currentUser ? 'none' : 'block';
        const createCard = document.getElementById('create-post-card');
        if (createCard) createCard.style.display = currentUser ? 'flex' : 'none';
      }
      ```

      Call `renderFeedHero()` from the init block (already included in item 2b above).

      **Files:** `Linka-Web/index.html`
      **Verify:** Open `index.html` without login — hero banner is visible above stories. Log in and reload — hero is hidden, create-post card is visible.

- [ ] 4. Add `<div id="promoted-ads-card">` to `index.html` right sidebar and add `loadPromotedAds()`.

      **4a. HTML** — In the right sidebar `<aside class="feed-right-col">`, insert the promoted ads card BEFORE the existing "Suggested Sellers" card:
      ```html
      <div class="card" style="padding:20px;" id="promoted-ads-card">
        <h3 style="font-size:14px;font-weight:900;margin-bottom:14px;">Promoted</h3>
        <div id="promoted-ads" style="display:flex;flex-direction:column;gap:10px;"></div>
      </div>
      ```

      **4b. JS function** — add `loadPromotedAds()` in the script after `loadHomeAds()`:
      ```js
      async function loadPromotedAds() {
        try {
          const today = new Date().toISOString().slice(0, 10);
          const { data } = await supabase.from('ads')
            .select('id, title, image_url, target_url, budget')
            .eq('is_active', true)
            .lte('start_date', today)
            .gte('end_date', today)
            .order('budget', { ascending: false })
            .limit(3);

          const container = document.getElementById('promoted-ads');
          if (!container) return;
          if (!data?.length) { container.closest('.card')?.remove(); return; }

          container.innerHTML = data.map(ad => `
          <a href="${esc(ad.target_url ?? '#')}" target="_blank"
             style="display:block;border-radius:16px;overflow:hidden;cursor:pointer;text-decoration:none;border:1.5px solid var(--border);transition:transform .2s,box-shadow .2s;"
             onmouseover="this.style.transform='translateY(-2px)';this.style.boxShadow='var(--shadow-md)'"
             onmouseout="this.style.transform='';this.style.boxShadow=''">
            <div style="position:relative;">
              <img src="${esc(ad.image_url ?? '')}" alt="${esc(ad.title)}"
                   style="width:100%;height:90px;object-fit:cover;display:block;"
                   onerror="this.closest('a').remove()">
              <span style="position:absolute;top:6px;left:6px;background:rgba(0,0,0,.55);backdrop-filter:blur(6px);color:#fff;font-size:9px;font-weight:800;text-transform:uppercase;letter-spacing:.5px;padding:3px 7px;border-radius:999px;">Promoted</span>
            </div>
            <div style="padding:9px 12px;background:var(--surface);">
              <div style="font-size:13px;font-weight:800;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(ad.title)}</div>
            </div>
          </a>`).join('');
        } catch (e) { console.warn('promoted ads:', e); }
      }
      ```

      Note: `loadHomeAds()` already queries the `ads` table with `is_active/start_date/end_date` and renders into `#home-ads` at the bottom of the right sidebar. `loadPromotedAds()` is a separate slot at the top showing up to 3 ads ordered by `budget`. These are two distinct display placements; both can coexist.

      **Files:** `Linka-Web/index.html`
      **Verify:** With active rows in the `ads` table (or by temporarily hardcoding mock data), open `index.html` — a "Promoted" card appears at the top of the right sidebar. When no active ads exist, the card removes itself silently.

- [ ] 5. Replace `loadSuggested()` with `loadFeaturedSellers()` in `index.html`.

      The existing `loadSuggested()` queries `profiles` where `role='seller'` and renders into `#suggested-sellers`. Replace it entirely with `loadFeaturedSellers()` that keeps the same container ID so the existing HTML still works, but improves the content:

      - Query: `profiles` where `role='seller'`, select `id, username, full_name, profile_image, is_verified, followers_count`, order by `followers_count desc`, limit 5.
      - Each row: avatar (clickable → `window._openUserProfile`), display name + username, verified badge if `is_verified`, followers count, and a "Follow" button that guards login before acting.
      - Rename the function in the call site: replace `loadSuggested()` call in init with `loadFeaturedSellers()` (already done in item 2b).

      ```js
      async function loadFeaturedSellers() {
        let data = [];
        try {
          const res = await supabase.from('profiles')
            .select('id, username, full_name, profile_image, is_verified, followers_count')
            .eq('role', 'seller')
            .order('followers_count', { ascending: false })
            .limit(5);
          if (res.error) throw res.error;
          data = res.data ?? [];
        } catch (e) {
          console.warn('featured sellers fetch', e);
          document.getElementById('suggested-sellers').innerHTML =
            '<p style="font-size:13px;color:var(--text-muted);">Could not load sellers</p>';
          return;
        }
        document.getElementById('suggested-sellers').innerHTML = data.map(p => `
        <div style="display:flex;align-items:center;gap:10px;">
          <img class="avatar avatar-sm avatar-circle" src="${avatarUrl(p.profile_image, p.username)}" alt=""
               style="cursor:pointer;" onclick="window._openUserProfile && window._openUserProfile('${esc(p.id)}')">
          <div style="flex:1;min-width:0;">
            <div style="font-size:13px;font-weight:800;cursor:pointer;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;"
                 onclick="window._openUserProfile && window._openUserProfile('${esc(p.id)}')">${esc(p.full_name ?? p.username)}
              ${p.is_verified ? '<span style="color:#007AFF;font-size:11px;" title="Verified">✓</span>' : ''}
            </div>
            <div style="font-size:11px;color:var(--text-muted);">@${esc(p.username)} · ${p.followers_count ?? 0} followers</div>
          </div>
          <button class="btn btn-secondary btn-sm"
                  onclick="if(!window.__cu){window.location.href='login.html';return;}window._openUserProfile && window._openUserProfile('${esc(p.id)}')">
            Follow
          </button>
        </div>`).join('') || '<p style="font-size:13px;color:var(--text-muted);">No sellers yet</p>';

        // Expose current user flag for the follow button inline guard
        window.__cu = currentUser;
      }
      ```

      Note: `window.__cu` is a minimal workaround for inline onclick needing to know `currentUser`. An alternative is to use a named global function; either works. Choose the named function approach for clarity:

      ```js
      window._followGuard = (profileId) => {
        if (!currentUser) { window.location.href = 'login.html'; return; }
        window._openUserProfile && window._openUserProfile(profileId);
      };
      // In the button: onclick="window._followGuard('${esc(p.id)}')"
      ```

      **Files:** `Linka-Web/index.html`
      **Verify:** Open `index.html`. Right sidebar "Suggested Sellers" section shows seller avatars with follower counts. Clicking "Follow" while logged out redirects to `login.html`.

- [ ] 6. Make `marketplace.html` public (allow browse without login), guard sell and place-order actions.

      **6a. Import** — add `getOptionalUser` to the import from `./src/js/utils.js` (keep `requireAuth` imported in case it's needed elsewhere, or remove it — it's safe to remove since nothing else calls it in this file).

      **6b. Auth init** — replace:
      ```js
      const user = await requireAuth(supabase);
      const profile = await getProfile(user.id);
      ```
      with:
      ```js
      const user = await getOptionalUser(supabase);
      const profile = user ? await getProfile(user.id).catch(() => null) : null;
      ```

      **6c. `initNotifications` guard** — replace:
      ```js
      await initNotifications(supabase, user.id);
      ```
      with:
      ```js
      if (user) await initNotifications(supabase, user.id).catch(e => console.warn('notif:', e));
      ```

      **6d. `renderNavbar()`** — replace the `nav-right` div content to handle `user` being null:
      ```js
      const authSection = user
        ? `<button class="nav-avatar-btn" onclick="location.href='profile.html'">
             <img src="${avatarUrl(profile?.profile_image, profile?.username)}" alt="">
             <span>${esc(profile?.username ?? 'Me')}</span>
           </button>
           <button class="nav-sign-out" onclick="window._signOut()" title="Sign out">${LogOut}</button>`
        : `<a href="login.html" class="btn btn-secondary btn-sm">Sign In</a>
           <a href="login.html?tab=signup" class="btn btn-primary btn-sm">Get Started</a>`;
      // Use authSection in place of the hardcoded avatar+signout block
      ```

      **6e. Guard `openProductModal`** — replace:
      ```js
      window.openProductModal = () => document.getElementById('modal-sell').classList.add('open');
      ```
      with:
      ```js
      window.openProductModal = () => {
        if (!user) { window.location.href = 'login.html'; return; }
        document.getElementById('modal-sell').classList.add('open');
      };
      ```

      **6f. Guard `goToOrder`** — replace:
      ```js
      window.goToOrder = (id) => {
        toast('Order via app for secure payment 📱', 'info');
      };
      ```
      with:
      ```js
      window.goToOrder = (id) => {
        if (!user) { window.location.href = 'login.html'; return; }
        toast('Order via app for secure payment 📱', 'info');
      };
      ```

      **6g. `handleSell`** — the form uses `user.id`; it's already safe because `openProductModal` redirects before the form can be submitted by anonymous users. No change needed here.

      **Files:** `Linka-Web/marketplace.html`
      **Verify:** Open `marketplace.html` without login — products load, navbar shows "Sign In / Get Started". Click "+ Sell" — redirected to `login.html`. Click "Order via WhatsApp" — opens WhatsApp (no login required). Click "Place Order" — redirected to `login.html`.

- [ ] 7. Make `realestate.html` public (allow browse without login), guard list-property action.

      **7a. Import** — add `getOptionalUser` to the import from `./src/js/utils.js`.

      **7b. Auth init** — replace:
      ```js
      const user = await requireAuth(supabase);
      const profile = await getProfile(user.id);
      ```
      with:
      ```js
      const user = await getOptionalUser(supabase);
      const profile = user ? await getProfile(user.id).catch(() => null) : null;
      ```

      **7c. `initNotifications` guard** — replace:
      ```js
      await initNotifications(supabase, user.id);
      ```
      with:
      ```js
      if (user) await initNotifications(supabase, user.id).catch(e => console.warn('notif:', e));
      ```

      **7d. `renderNavbar()`** — same pattern as marketplace: show Sign In / Get Started when `user` is null.

      **7e. Guard `openListModal`** — replace:
      ```js
      window.openListModal = () => document.getElementById('modal-list').classList.add('open');
      ```
      with:
      ```js
      window.openListModal = () => {
        if (!user) { window.location.href = 'login.html'; return; }
        document.getElementById('modal-list').classList.add('open');
      };
      ```

      Note: `contactViaWA` opens a WhatsApp link — no login required, leave unchanged.

      **Files:** `Linka-Web/realestate.html`
      **Verify:** Open `realestate.html` without login — properties load, no redirect. Click "+ List Property" — redirected to `login.html`. Clicking the WhatsApp contact button on a listing opens WhatsApp normally.

- [ ] 8. Fix encrypted messages display in `chat.html` — remove all decrypt machinery, show `🔒` emoji.

      **8a. Remove `batchDecrypt(msgs)`** — delete the entire `async function batchDecrypt(msgs)` function (lines containing the `batchDecrypt` arrow/async function and its JSDoc comment block).

      **8b. Remove `resolveTextFromMap(msg, decryptMap)`** — delete the entire function.

      **8c. Update `previewOf(msg)`** — change the encrypted branch from `'🔒 Encrypted'` to just `'🔒'`:
      ```js
      function previewOf(msg) {
        if (msg?.media_url) return '📎 Attachment';
        if (looksEncrypted(msg?.text)) return '🔒';
        const t = msg?.text ?? '';
        return esc(t.length > 60 ? t.slice(0, 60) + '…' : t);
      }
      ```

      **8d. Simplify `loadMessages(partnerId)`** — remove `batchDecrypt` and `decryptMap` usage:
      ```js
      async function loadMessages(partnerId) {
        const container = document.getElementById('messages-container');
        if (!container) return;
        try {
          const { data, error } = await supabase.from('messages').select('*')
            .eq('conversation_id', conversationId(user.id, partnerId))
            .order('timestamp', { ascending: true }).limit(200);
          if (error) throw error;
          container.innerHTML = '';
          (data ?? []).forEach(m => {
            const isOwn = m.sender_id === user.id;
            const raw = m.text ?? '';
            const displayText = looksEncrypted(raw) ? null : raw;
            appendMessage(m, isOwn, displayText);
          });
          container.scrollTop = container.scrollHeight;
        } catch (e) {
          console.warn('loadMessages failed:', e);
          container.innerHTML = `<div class="empty-state" style="padding:32px;"><p>Couldn't load messages.</p></div>`;
        }
      }
      ```

      **8e. Update `appendMessage(msg, isOwn, resolvedText)`** — in the encrypted branch (where `displayText === null`), replace the elaborate SVG lock label with just the emoji:
      ```js
      } else if (displayText === null) {
        div.innerHTML = `<span style="opacity:.55;font-size:16px;">🔒</span>`;
      } else {
      ```

      **8f. Simplify the realtime handler** — remove `batchDecrypt` call:
      ```js
      supabase.channel(`chat_inbox_${user.id}`)
        .on('postgres_changes', {
          event: 'INSERT', schema: 'public', table: 'messages',
          filter: `receiver_id=eq.${user.id}`,
        }, (payload) => {
          const m = payload.new;
          const raw = m.text ?? '';
          const resolved = looksEncrypted(raw) ? null : raw;
          if (activeConvoId && m.sender_id === activeConvoId) {
            appendMessage(m, false, resolved);
            markSeen(m.sender_id);
          } else {
            loadConversations();
          }
        }).subscribe();
      ```
      Note: the handler was `async` only because of `batchDecrypt`; it becomes synchronous now.

      **Files:** `Linka-Web/chat.html`
      **Verify:** Log in and open `chat.html`. Open a conversation that has encrypted messages (the AES `IV:cipher` format). Those messages show only `🔒`. Plain text messages sent from the web app display normally. No console errors about edge functions or decryption. Conversation list previews of encrypted messages show `🔒` instead of the full "🔒 Encrypted" text.

---

## Execution order

Items 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8. Items 2–5 all touch `index.html` and must be done as one coherent edit pass (or sequentially with the file saved and buildable after each sub-item). Items 6, 7, 8 are independent of each other and of items 2–5; they can be done in any order after item 1.

## Pages that remain unchanged

- `chat.html` — `requireAuth` stays (login always required)
- `profile.html` — `requireAuth` stays (login always required)
- `admin.html` — `requireAuth` stays (login always required)
