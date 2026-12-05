# Implementation Plan — Social Features for Linka Web

## Project context

**Stack**: Vanilla HTML + CSS + ES modules, no build step. Supabase JS v2 via `esm.sh` CDN.
Each page has one `<script type="module">` block with its own inline `renderNavbar()`.
CSS variables are in `variables.css`; `--linka-pink`, `--surface`, `--border`, `--shadow-lg`, `--nav-h: 64px`, `--gradient-primary` are already defined.
`src/js/icons.js` already exports most Lucide icons; only `Bell` is missing.
`src/js/utils.js` exports: `avatarUrl`, `esc`, `timeAgo`, `toast`, `initTheme`, `toggleTheme`, `requireAuth`, `debounce`.
`src/js/supabase.js` exports: `supabase`, `getCurrentUser`, `getProfile`, `signOut`.
Supabase tables relevant to this plan: `notifications` (id, user_id, actor_id, type, title, subtitle, is_seen BOOLEAN, created_at), `stories` (joined with `profiles`), `ads` (id, title, image_url, target_url, type, is_active BOOL, start_date, end_date), `follows` (follower_id UUID, following_id UUID), `profiles` (id, username, full_name, profile_image, bio, location, followers_count, following_count, is_verified, role), `posts`.
**No test runner** — verification is opening pages in a browser/static server and confirming zero console errors plus the described visual outcome.

---

## Dependency order

1 → adds `Bell` to icons.js (items 2 and 4 import it)
2 → adds navbar CSS rules (item 3 depends on those classes existing)
3 → creates `notifications.js` (item 4 imports it)
4 → adds bell to all navbar templates (depends on 1, 2, 3)
5 → enhanced stories row on `index.html` (depends on `Bell` icon for the plus button shape; otherwise independent)
6 → chat ad slot (independent of 1–5)
7 → creates `userProfile.js` module (independent of 1–6)
8 → wires user profile modal into `index.html` and `marketplace.html` (depends on 7)

---

## Items

- [ ] 1. **Add `Bell` icon export to `src/js/icons.js`**

  Append one line to the existing exports using the same `svg()` helper already in the file.
  The body is exactly the two paths specified in the task brief.

  Files: `src/js/icons.js`

  Change: add after the last `export const` line:
  ```js
  export const Bell = svg(`<path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.73 21a2 2 0 0 1-3.46 0"/>`);
  ```

  Verify: Open any page in a browser. In the console, run:
  ```js
  import('./src/js/icons.js').then(m => console.log(m.Bell))
  ```
  It should log a non-empty SVG string containing `M18 8`. Zero console errors.

---

- [ ] 2. **Add notification-panel CSS rules to `src/css/navbar.css`**

  Append the following CSS blocks at the end of `navbar.css`. Each class is new — do not alter any existing rule.

  ```css
  /* ── Notification bell ─────────────────────── */
  .nav-bell {
    position: relative;
    width: 36px;
    height: 36px;
    border-radius: var(--r-sm);
    display: flex;
    align-items: center;
    justify-content: center;
    color: var(--text-secondary);
    background: none;
    border: none;
    cursor: pointer;
    transition: background .15s, color .15s;
  }
  .nav-bell:hover {
    background: var(--surface-2);
    color: var(--text-primary);
  }
  .nav-bell-badge {
    position: absolute;
    top: 4px;
    right: 4px;
    min-width: 16px;
    height: 16px;
    border-radius: var(--r-full);
    background: var(--linka-pink);
    color: #fff;
    font-size: 10px;
    font-weight: 900;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 0 3px;
    pointer-events: none;
    line-height: 1;
  }

  /* ── Notification dropdown panel ──────────── */
  #notif-panel {
    position: fixed;
    top: calc(var(--nav-h) + 8px);
    right: 24px;
    width: 360px;
    max-height: 480px;
    overflow-y: auto;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 20px;
    box-shadow: var(--shadow-lg);
    z-index: 950;
    display: none;
    flex-direction: column;
  }
  #notif-panel.open {
    display: flex;
  }
  .notif-panel-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 16px 20px 12px;
    border-bottom: 1px solid var(--border);
    font-size: 14px;
    font-weight: 900;
    flex-shrink: 0;
  }
  .notif-mark-all {
    font-size: 12px;
    font-weight: 700;
    color: var(--linka-pink);
    background: none;
    border: none;
    cursor: pointer;
  }
  .notif-item {
    display: flex;
    align-items: flex-start;
    gap: 12px;
    padding: 14px 20px;
    cursor: pointer;
    transition: background .15s;
    border-bottom: 1px solid var(--border);
  }
  .notif-item:last-child {
    border-bottom: none;
  }
  .notif-item:hover {
    background: var(--surface-2);
  }
  .notif-item.unseen {
    background: rgba(255, 0, 138, .04);
  }
  .notif-avatar {
    width: 40px;
    height: 40px;
    border-radius: 50%;
    object-fit: cover;
    flex-shrink: 0;
  }
  .notif-body {
    flex: 1;
    min-width: 0;
  }
  .notif-title {
    font-size: 13px;
    font-weight: 800;
    line-height: 1.3;
  }
  .notif-subtitle {
    font-size: 12px;
    color: var(--text-secondary);
    margin-top: 2px;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
  .notif-time {
    font-size: 11px;
    color: var(--text-muted);
    flex-shrink: 0;
    margin-top: 2px;
  }
  .notif-empty {
    padding: 40px 20px;
    text-align: center;
    font-size: 13px;
    color: var(--text-muted);
  }

  @media (max-width: 480px) {
    #notif-panel {
      right: 8px;
      left: 8px;
      width: auto;
    }
  }
  ```

  Files: `src/css/navbar.css`

  Verify: Open any page. Inspect the computed styles in DevTools. `.nav-bell` rule exists and has `width: 36px`. No existing navbar elements are visually broken.

---

- [ ] 3. **Create `src/js/notifications.js`** — the shared notification module

  Create this file from scratch. It exports two functions: `initNotifications` and a panel-close helper.

  ```js
  // ═══════════════════════════════════════════
  // Linka — Notifications panel
  // Import and call initNotifications(supabase, userId) after renderNavbar()
  // ═══════════════════════════════════════════
  import { avatarUrl, esc, timeAgo } from './utils.js';
  import { Bell } from './icons.js';

  /**
   * Inject the notification bell button into .nav-right and mount the panel.
   * Must be called AFTER renderNavbar() has run (so #navbar DOM exists).
   * @param {object} supabase  — the shared supabase client
   * @param {string} userId    — current user's UUID
   */
  export async function initNotifications(supabase, userId) {
    // ── 1. Inject bell button into .nav-right ──────────────────────────
    const navRight = document.querySelector('.nav-right');
    if (!navRight) return;

    const bellBtn = document.createElement('button');
    bellBtn.className = 'nav-bell';
    bellBtn.id = 'nav-bell-btn';
    bellBtn.setAttribute('aria-label', 'Notifications');
    bellBtn.innerHTML = Bell;
    // Insert before the first child of nav-right (before theme toggle)
    navRight.insertBefore(bellBtn, navRight.firstChild);

    // ── 2. Inject the panel into <body> ───────────────────────────────
    if (!document.getElementById('notif-panel')) {
      const panel = document.createElement('div');
      panel.id = 'notif-panel';
      panel.setAttribute('role', 'dialog');
      panel.setAttribute('aria-label', 'Notifications');
      document.body.appendChild(panel);
    }

    // ── 3. Toggle logic ───────────────────────────────────────────────
    bellBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      const panel = document.getElementById('notif-panel');
      const isOpen = panel.classList.toggle('open');
      if (isOpen) loadNotifications(supabase, userId);
    });
    document.addEventListener('click', (e) => {
      const panel = document.getElementById('notif-panel');
      if (panel && !panel.contains(e.target) && e.target !== bellBtn) {
        panel.classList.remove('open');
      }
    });

    // ── 4. Load unseen count for badge ────────────────────────────────
    await refreshBadge(supabase, userId);
  }

  async function refreshBadge(supabase, userId) {
    const { count } = await supabase
      .from('notifications')
      .select('id', { count: 'exact', head: true })
      .eq('user_id', userId)
      .eq('is_seen', false);
    renderBadge(count ?? 0);
  }

  function renderBadge(count) {
    const btn = document.getElementById('nav-bell-btn');
    if (!btn) return;
    const existing = btn.querySelector('.nav-bell-badge');
    if (existing) existing.remove();
    if (count > 0) {
      const badge = document.createElement('span');
      badge.className = 'nav-bell-badge';
      badge.textContent = count > 99 ? '99+' : String(count);
      btn.appendChild(badge);
    }
  }

  async function loadNotifications(supabase, userId) {
    const panel = document.getElementById('notif-panel');
    panel.innerHTML = `
      <div class="notif-panel-header">
        <span>Notifications</span>
        <button class="notif-mark-all" id="notif-mark-all-btn">Mark all read</button>
      </div>
      <div class="notif-empty">Loading…</div>`;

    const { data } = await supabase
      .from('notifications')
      .select('*, actor:profiles!notifications_actor_id_fkey(username, profile_image)')
      .eq('user_id', userId)
      .order('created_at', { ascending: false })
      .limit(10);

    // Re-render body
    if (!data?.length) {
      panel.innerHTML = `
        <div class="notif-panel-header">
          <span>Notifications</span>
          <button class="notif-mark-all" id="notif-mark-all-btn">Mark all read</button>
        </div>
        <div class="notif-empty">No notifications yet</div>`;
    } else {
      const items = data.map(n => `
        <div class="notif-item ${n.is_seen ? '' : 'unseen'}" data-id="${esc(n.id)}">
          <img class="notif-avatar"
               src="${avatarUrl(n.actor?.profile_image, n.actor?.username)}"
               alt="${esc(n.actor?.username ?? '?')}">
          <div class="notif-body">
            <div class="notif-title">${esc(n.title ?? '')}</div>
            ${n.subtitle ? `<div class="notif-subtitle">${esc(n.subtitle)}</div>` : ''}
          </div>
          <div class="notif-time">${timeAgo(n.created_at)}</div>
        </div>`).join('');
      panel.innerHTML = `
        <div class="notif-panel-header">
          <span>Notifications</span>
          <button class="notif-mark-all" id="notif-mark-all-btn">Mark all read</button>
        </div>
        ${items}`;
    }

    // Mark single notification read on click
    panel.querySelectorAll('.notif-item').forEach(el => {
      el.addEventListener('click', async () => {
        const id = el.dataset.id;
        el.classList.remove('unseen');
        await supabase.from('notifications').update({ is_seen: true }).eq('id', id);
        await refreshBadge(supabase, userId);
      });
    });

    // Mark all read
    document.getElementById('notif-mark-all-btn')?.addEventListener('click', async () => {
      await supabase.from('notifications')
        .update({ is_seen: true })
        .eq('user_id', userId)
        .eq('is_seen', false);
      panel.querySelectorAll('.notif-item').forEach(el => el.classList.remove('unseen'));
      renderBadge(0);
    });
  }
  ```

  Files: `src/js/notifications.js` (new file)

  Verify: No syntax errors — confirm by importing in browser console:
  ```js
  import('./src/js/notifications.js').then(m => console.log(typeof m.initNotifications))
  ```
  Should log `"function"`. Zero errors.

---

- [ ] 4. **Wire `initNotifications` into every page navbar**

  On each of the five pages (`index.html`, `marketplace.html`, `chat.html`, `profile.html`, `realestate.html`), make two changes inside the `<script type="module">` block:

  **A. Add the import at the top of the script block** (alongside existing imports):
  ```js
  import { initNotifications } from './src/js/notifications.js';
  ```

  **B. Call `initNotifications` immediately after `renderNavbar()` completes**, passing the shared `supabase` client and the current user's id. The variable holding the user id differs per page — map them:
  - `index.html` → `currentUser.id` (variable is `currentUser`)
  - `marketplace.html` → `user.id` (variable is `user`)
  - `chat.html` → `user.id` (variable is `user`)
  - `profile.html` → `user.id` (variable is `user`)
  - `realestate.html` → `user.id` (variable is `user`)

  For each page the call looks like:
  ```js
  renderNavbar();
  await initNotifications(supabase, user.id);  // or currentUser.id on index.html
  ```

  `initNotifications` is `async`, but the pages do not need to await it on the critical path — either form is acceptable. Using `await` ensures the badge count loads before the user sees the page; this is preferred.

  Files: `index.html`, `marketplace.html`, `chat.html`, `profile.html`, `realestate.html`

  Verify: Reload each page. The bell icon appears in the navbar between the theme toggle and the avatar button. Clicking it opens the `#notif-panel` dropdown. Clicking outside closes it. If notifications exist in the DB for the current user, the badge count appears. Zero console errors on all five pages.

---

- [ ] 5. **Replace `loadStories()` on `index.html` with the enhanced version**

  The existing `loadStories()` in `index.html` only fetches profiles and renders static rings. Replace the entire function (and add the story viewer overlay HTML) with the implementation below.

  **A. Add the story viewer overlay HTML** — insert this block immediately before the closing `</body>` tag in `index.html`, after `<div id="toast-container"></div>`:

  ```html
  <!-- Story viewer overlay -->
  <div id="story-viewer" style="display:none;position:fixed;inset:0;z-index:2000;background:#000;flex-direction:column;align-items:center;justify-content:center;">
    <div style="position:absolute;top:0;left:0;right:0;display:flex;gap:4px;padding:12px 16px;z-index:1;" id="story-progress-bars"></div>
    <button onclick="closeStoryViewer()" style="position:absolute;top:16px;right:16px;z-index:2;background:rgba(255,255,255,.15);border:none;border-radius:50%;width:36px;height:36px;display:flex;align-items:center;justify-content:center;color:#fff;cursor:pointer;font-size:20px;">×</button>
    <div style="position:absolute;top:52px;left:16px;z-index:1;display:flex;align-items:center;gap:10px;" id="story-user-info">
      <img id="story-avatar" style="width:40px;height:40px;border-radius:50%;object-fit:cover;border:2px solid #fff;" src="" alt="">
      <div>
        <div id="story-username" style="color:#fff;font-weight:800;font-size:14px;"></div>
        <div id="story-time" style="color:rgba(255,255,255,.7);font-size:12px;"></div>
      </div>
    </div>
    <img id="story-image" style="max-width:100%;max-height:100vh;object-fit:contain;" src="" alt="">
  </div>
  ```

  **B. Add required imports to the script block** — `Bell` is already imported for the notifications step. Also add `Camera` if not already imported (it is used for the add-story plus overlay). The import line to add or extend:
  ```js
  import { Bell, Camera } from './src/js/icons.js';
  // Bell was already imported via notifications.js — Camera may still be needed
  ```
  Actually `Camera` is already imported in `index.html`. No new import needed beyond what item 4 already added.

  **C. Replace the existing `loadStories()` function** (the entire function, found after the `// ── Stories ──` comment) with:

  ```js
  // ── Stories ──────────────────────────────────
  const SEEN_KEY = 'linka_seen_stories';
  function getSeenStories() {
    try { return new Set(JSON.parse(localStorage.getItem(SEEN_KEY) ?? '[]')); }
    catch { return new Set(); }
  }
  function markStorySeen(id) {
    const seen = getSeenStories();
    seen.add(id);
    localStorage.setItem(SEEN_KEY, JSON.stringify([...seen]));
  }

  async function loadStories() {
    const seen = getSeenStories();

    // Add Story button (current user)
    const addBtn = `
    <div class="story-item" onclick="openCreatePost()">
      <div class="story-ring" style="background:var(--gradient-primary);padding:2px;">
        <div style="width:56px;height:56px;border-radius:50%;border:2px solid var(--surface);background:var(--surface-2);display:flex;align-items:center;justify-content:center;position:relative;overflow:hidden;">
          <img src="${avatarUrl(currentProfile?.profile_image, currentProfile?.username)}"
               style="width:100%;height:100%;object-fit:cover;position:absolute;inset:0;border-radius:50%;" alt="">
          <div style="position:absolute;bottom:0;right:0;width:20px;height:20px;border-radius:50%;background:var(--linka-pink);display:flex;align-items:center;justify-content:center;">
            <svg xmlns="http://www.w3.org/2000/svg" width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>
          </div>
        </div>
      </div>
      <span class="story-name">Your Story</span>
    </div>`;

    // Fetch stories joined with profiles
    const { data } = await supabase
      .from('stories')
      .select('*, profiles(id, username, profile_image)')
      .order('created_at', { ascending: false })
      .limit(20);

    const storyItems = (data ?? []).map(s => {
      const p = s.profiles ?? {};
      const isSeen = seen.has(s.id);
      const ring = isSeen
        ? 'background:#94A3B8;padding:2px;'
        : 'background:var(--gradient-primary);padding:2px;';
      return `
      <div class="story-item" onclick="openStory('${esc(s.id)}','${esc(s.image_url ?? '')}','${esc(p.username ?? '')}','${esc(p.profile_image ?? '')}','${esc(s.created_at ?? '')}')">
        <div class="story-ring" style="${ring}">
          <img src="${avatarUrl(p.profile_image, p.username)}" alt="${esc(p.username)}">
        </div>
        <span class="story-name">${esc(p.username ?? 'User')}</span>
      </div>`;
    });

    document.getElementById('stories-row').innerHTML = addBtn + storyItems.join('');
  }

  // ── Story viewer ──────────────────────────────
  window.openStory = (id, imageUrl, username, profileImage, createdAt) => {
    markStorySeen(id);
    // Refresh ring to grey (find the story item by clicking target's parent chain is complex;
    // simplest: re-render stories after a short delay)
    setTimeout(loadStories, 400);

    document.getElementById('story-image').src    = imageUrl;
    document.getElementById('story-username').textContent = username;
    document.getElementById('story-time').textContent     = timeAgo(createdAt);
    document.getElementById('story-avatar').src           = avatarUrl(profileImage, username);

    // Progress bar (single story — just show a 5-second fill animation)
    document.getElementById('story-progress-bars').innerHTML =
      `<div style="flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,.3);overflow:hidden;">
         <div id="story-bar-fill" style="height:100%;background:#fff;width:0%;transition:width 5s linear;"></div>
       </div>`;

    const viewer = document.getElementById('story-viewer');
    viewer.style.display = 'flex';
    // Start progress
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        const fill = document.getElementById('story-bar-fill');
        if (fill) fill.style.width = '100%';
      });
    });
    // Auto-close after 5 s
    viewer._closeTimer = setTimeout(() => closeStoryViewer(), 5000);
  };

  window.closeStoryViewer = () => {
    const viewer = document.getElementById('story-viewer');
    viewer.style.display = 'none';
    clearTimeout(viewer._closeTimer);
    document.getElementById('story-image').src = '';
  };
  ```

  Files: `index.html`

  Verify: Reload the feed page. The stories row shows an "Add Story" button (current user avatar + plus icon) followed by stories from the `stories` table. Seen stories have a grey ring; unseen stories have the gradient ring. Clicking a story opens the fullscreen overlay with the image, username, time, and progress bar. Closing works. Zero console errors.

---

- [ ] 6. **Add ad slot to `chat.html` conversations list**

  **A. Add the HTML slot** — in `chat.html`, inside `.chat-list-col`, add `<div id="chat-ad-slot"></div>` immediately after the `.chat-search` div and before `<div id="convos-list">`:

  ```html
  <div class="chat-search">
    <input class="input" placeholder="Search conversations…" oninput="filterConvos(this.value)" id="convo-search">
  </div>
  <div id="chat-ad-slot"></div>   <!-- ← insert this line -->
  <div id="convos-list">
  ```

  **B. Add `loadChatAd()` function** to the `<script type="module">` block in `chat.html`, near the bottom of the script (before the closing `</script>` tag). Call it during init after `loadConversations()`:

  ```js
  async function loadChatAd() {
    const today = new Date().toISOString().slice(0, 10); // 'YYYY-MM-DD'
    const { data } = await supabase
      .from('ads')
      .select('id, title, image_url, target_url')
      .eq('is_active', true)
      .lte('start_date', today)
      .gte('end_date', today)
      .limit(1)
      .maybeSingle();

    const slot = document.getElementById('chat-ad-slot');
    if (!slot) return;
    if (!data) { slot.innerHTML = ''; return; }

    slot.innerHTML = `
    <div style="display:flex;align-items:center;gap:10px;padding:10px 14px;
                border-bottom:1px solid var(--border);cursor:pointer;
                transition:background .15s;"
         onmouseover="this.style.background='var(--surface-2)'"
         onmouseout="this.style.background=''"
         onclick="window.open('${esc(data.target_url ?? '#')}','_blank')">
      <img src="${esc(data.image_url ?? '')}"
           style="width:60px;height:60px;border-radius:12px;object-fit:cover;flex-shrink:0;"
           onerror="this.style.background='var(--surface-2)'">
      <div style="flex:1;min-width:0;">
        <div style="font-size:13px;font-weight:800;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">
          ${esc(data.title ?? '')}
        </div>
        <span style="font-size:10px;font-weight:700;color:var(--text-muted);text-transform:uppercase;letter-spacing:.5px;">
          Sponsored
        </span>
      </div>
    </div>`;
  }
  ```

  Also add the call in the init sequence:
  ```js
  renderNavbar();
  await initNotifications(supabase, user.id);
  loadConversations();
  loadChatAd();         // ← add this line
  ```

  Note: `chat.html` has a duplicate `import { Home, … } from './src/js/icons.js'` line (the file currently imports the same line twice — a pre-existing bug). Remove the duplicate import while making this edit.

  Files: `chat.html`

  Verify: Open chat.html. If an active ad exists in the `ads` table for today's date, a compact 60×60 card appears below the search input with a "Sponsored" label. Clicking it opens `target_url` in a new tab. If no active ad, the slot is empty and no layout break occurs. Zero console errors.

---

- [ ] 7. **Create `src/js/userProfile.js`** — shared user profile modal module

  Create this file from scratch. It renders and manages a `#modal-user-profile` overlay that shows another user's public profile with follow/unfollow.

  ```js
  // ═══════════════════════════════════════════
  // Linka — User Profile Modal
  // openUserProfile(supabase, userId, currentUserId)
  // ═══════════════════════════════════════════
  import { avatarUrl, esc, timeAgo } from './utils.js';
  import { MapPin, Heart, MessageCircle } from './icons.js';

  // ── Inject modal HTML once into the page ────
  function ensureModal() {
    if (document.getElementById('modal-user-profile')) return;
    const el = document.createElement('div');
    el.className = 'modal-backdrop';
    el.id = 'modal-user-profile';
    el.innerHTML = `
    <div class="modal" style="max-width:600px;padding:0;overflow:hidden;" onclick="event.stopPropagation()">
      <!-- Banner -->
      <div id="up-banner" style="height:120px;background:var(--gradient-primary);position:relative;flex-shrink:0;">
        <button onclick="document.getElementById('modal-user-profile').classList.remove('open')"
                class="modal-close"
                style="position:absolute;top:12px;right:12px;background:rgba(0,0,0,.3);color:#fff;">
          <svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24"
               fill="none" stroke="currentColor" stroke-width="2"
               stroke-linecap="round" stroke-linejoin="round">
            <line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/>
          </svg>
        </button>
      </div>
      <!-- Avatar row -->
      <div style="padding:0 24px;display:flex;align-items:flex-end;justify-content:space-between;margin-top:-32px;position:relative;z-index:1;">
        <img id="up-avatar" class="avatar avatar-lg"
             style="border:3px solid var(--surface);box-shadow:0 4px 12px rgba(0,0,0,.2);" src="" alt="">
        <div style="display:flex;gap:8px;padding-bottom:4px;">
          <span id="up-friends-label"
                style="display:none;font-size:12px;font-weight:700;color:#10B981;
                       background:rgba(16,185,129,.1);padding:6px 12px;border-radius:var(--r-full);">
            Friends
          </span>
          <button id="up-follow-btn" class="btn btn-primary btn-sm" onclick="window._upToggleFollow()">
            Follow
          </button>
        </div>
      </div>
      <!-- Info -->
      <div style="padding:12px 24px 0;">
        <div id="up-name" style="font-size:18px;font-weight:900;"></div>
        <div id="up-username" style="font-size:13px;color:var(--text-secondary);margin-top:2px;"></div>
        <div id="up-bio" style="font-size:13px;color:var(--text-secondary);margin-top:8px;line-height:1.5;"></div>
        <div id="up-location" style="font-size:12px;color:var(--text-muted);margin-top:6px;display:flex;align-items:center;gap:4px;"></div>
      </div>
      <!-- Stats -->
      <div id="up-stats"
           style="display:flex;gap:0;border-top:1px solid var(--border);
                  border-bottom:1px solid var(--border);margin:16px 0;padding:12px 24px;">
      </div>
      <!-- Tabs -->
      <div style="padding:0 24px;">
        <div style="font-size:13px;font-weight:900;margin-bottom:12px;color:var(--text-secondary);">
          Recent Posts
        </div>
        <div id="up-posts-grid"
             style="display:grid;grid-template-columns:repeat(3,1fr);gap:4px;margin-bottom:16px;">
        </div>
        <div style="font-size:13px;font-weight:900;margin-bottom:12px;color:var(--text-secondary);">
          Products
        </div>
        <div id="up-products-grid"
             style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-bottom:24px;">
        </div>
      </div>
    </div>`;
    // Close on backdrop click
    el.addEventListener('click', (e) => {
      if (e.target === el) el.classList.remove('open');
    });
    document.body.appendChild(el);
  }

  // ── Public API ────────────────────────────────
  export async function openUserProfile(supabase, userId, currentUserId) {
    ensureModal();
    const modal = document.getElementById('modal-user-profile');
    modal.classList.add('open');

    // Render loading state
    document.getElementById('up-name').textContent     = 'Loading…';
    document.getElementById('up-username').textContent = '';
    document.getElementById('up-bio').textContent      = '';
    document.getElementById('up-location').innerHTML   = '';
    document.getElementById('up-posts-grid').innerHTML =
      '<div style="grid-column:1/-1;padding:20px;text-align:center;color:var(--text-muted);">Loading…</div>';
    document.getElementById('up-products-grid').innerHTML = '';

    // Parallel fetches
    const [
      { data: profile },
      { data: followRow },
      { data: reverseFollowRow },
      { data: posts },
      { data: products },
    ] = await Promise.all([
      supabase.from('profiles').select('*').eq('id', userId).single(),
      supabase.from('follows')
        .select('follower_id')
        .eq('follower_id', currentUserId)
        .eq('following_id', userId)
        .maybeSingle(),
      supabase.from('follows')
        .select('follower_id')
        .eq('follower_id', userId)
        .eq('following_id', currentUserId)
        .maybeSingle(),
      supabase.from('posts')
        .select('id, media_urls, content, created_at')
        .eq('user_id', userId)
        .order('created_at', { ascending: false })
        .limit(9),
      supabase.from('products')
        .select('id, name, price, images')
        .eq('seller_id', userId)
        .order('created_at', { ascending: false })
        .limit(6),
    ]);

    if (!profile) {
      modal.classList.remove('open');
      return;
    }

    const isFollowing = !!followRow;
    const isMutual    = isFollowing && !!reverseFollowRow;

    // Store state for toggle
    window._upState = { supabase, userId, currentUserId, isFollowing };

    // Render
    document.getElementById('up-avatar').src             = avatarUrl(profile.profile_image, profile.username);
    document.getElementById('up-name').textContent       = profile.full_name ?? profile.username ?? 'User';
    document.getElementById('up-username').textContent   = '@' + (profile.username ?? '');
    document.getElementById('up-bio').textContent        = profile.bio ?? '';
    document.getElementById('up-location').innerHTML     =
      profile.location ? `${MapPin} ${esc(profile.location)}` : '';

    // Stats
    document.getElementById('up-stats').innerHTML = [
      { label: 'Posts',     value: posts?.length ?? 0 },
      { label: 'Followers', value: profile.followers_count ?? 0 },
      { label: 'Following', value: profile.following_count ?? 0 },
    ].map((s, i) => `
      <div style="flex:1;text-align:center;${i > 0 ? 'border-left:1px solid var(--border);' : ''}">
        <div style="font-size:18px;font-weight:900;">${s.value}</div>
        <div style="font-size:11px;color:var(--text-secondary);font-weight:600;">${s.label}</div>
      </div>`).join('');

    // Follow button
    const followBtn = document.getElementById('up-follow-btn');
    followBtn.textContent = isFollowing ? 'Unfollow' : 'Follow';
    followBtn.style.background = isFollowing ? 'var(--surface-2)' : '';
    followBtn.style.color      = isFollowing ? 'var(--text-primary)' : '';

    // Friends label
    document.getElementById('up-friends-label').style.display = isMutual ? 'inline-flex' : 'none';

    // Posts grid (3-col thumbnails)
    document.getElementById('up-posts-grid').innerHTML = (posts ?? []).length
      ? (posts ?? []).map(p => {
          const img = p.media_urls?.[0];
          return img
            ? `<img src="${esc(img)}" loading="lazy"
                    style="width:100%;aspect-ratio:1/1;object-fit:cover;border-radius:8px;"
                    onerror="this.style.background='var(--surface-2)'">`
            : `<div style="aspect-ratio:1/1;background:var(--surface-2);border-radius:8px;
                           padding:8px;font-size:11px;color:var(--text-muted);overflow:hidden;">
                 ${esc(p.content?.slice(0, 60) ?? '')}
               </div>`;
        }).join('')
      : '<div style="grid-column:1/-1;padding:12px;color:var(--text-muted);font-size:13px;">No posts yet</div>';

    // Products mini-grid
    document.getElementById('up-products-grid').innerHTML = (products ?? []).length
      ? (products ?? []).map(p => `
          <div style="cursor:pointer;border-radius:12px;overflow:hidden;border:1px solid var(--border);">
            <img src="${esc(p.images?.[0] ?? '')}" loading="lazy"
                 style="width:100%;aspect-ratio:1/1;object-fit:cover;"
                 onerror="this.style.background='var(--surface-2)'">
            <div style="padding:6px 8px;">
              <div style="font-size:11px;font-weight:800;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">
                ${esc(p.name)}
              </div>
              <div style="font-size:11px;color:var(--linka-pink);font-weight:900;">
                ${Number(p.price).toLocaleString()} RWF
              </div>
            </div>
          </div>`).join('')
      : '<div style="grid-column:1/-1;padding:12px;color:var(--text-muted);font-size:13px;">No products yet</div>';
  }

  export async function toggleFollow(supabase, targetUserId, currentUserId, isFollowing) {
    if (isFollowing) {
      await supabase.from('follows')
        .delete()
        .eq('follower_id', currentUserId)
        .eq('following_id', targetUserId);
      // Decrement counts
      await supabase.rpc('decrement_followers', { target_id: targetUserId }).catch(() => {
        // RPC may not exist — do a manual update as fallback
        supabase.from('profiles')
          .select('followers_count').eq('id', targetUserId).single()
          .then(({ data }) => {
            if (data) supabase.from('profiles')
              .update({ followers_count: Math.max(0, (data.followers_count ?? 1) - 1) })
              .eq('id', targetUserId);
          });
        supabase.from('profiles')
          .select('following_count').eq('id', currentUserId).single()
          .then(({ data }) => {
            if (data) supabase.from('profiles')
              .update({ following_count: Math.max(0, (data.following_count ?? 1) - 1) })
              .eq('id', currentUserId);
          });
      });
    } else {
      await supabase.from('follows').insert({
        follower_id: currentUserId,
        following_id: targetUserId,
      });
      // Increment counts
      await supabase.rpc('increment_followers', { target_id: targetUserId }).catch(() => {
        supabase.from('profiles')
          .select('followers_count').eq('id', targetUserId).single()
          .then(({ data }) => {
            if (data) supabase.from('profiles')
              .update({ followers_count: (data.followers_count ?? 0) + 1 })
              .eq('id', targetUserId);
          });
        supabase.from('profiles')
          .select('following_count').eq('id', currentUserId).single()
          .then(({ data }) => {
            if (data) supabase.from('profiles')
              .update({ following_count: (data.following_count ?? 0) + 1 })
              .eq('id', currentUserId);
          });
      });
    }
  }

  // Window-level toggle handler (called by the Follow button in the modal)
  window._upToggleFollow = async () => {
    const { supabase, userId, currentUserId, isFollowing } = window._upState ?? {};
    if (!supabase || !userId) return;
    const btn = document.getElementById('up-follow-btn');
    btn.disabled = true;
    btn.textContent = '…';
    await toggleFollow(supabase, userId, currentUserId, isFollowing);
    // Re-open to refresh state
    await openUserProfile(supabase, userId, currentUserId);
    btn.disabled = false;
  };
  ```

  Files: `src/js/userProfile.js` (new file)

  Verify: Import in browser console:
  ```js
  import('./src/js/userProfile.js').then(m => console.log(typeof m.openUserProfile))
  ```
  Should log `"function"`. Zero errors.

---

- [ ] 8. **Wire user profile modal into `index.html` and `marketplace.html`**

  **A. `index.html` — make post-card usernames/avatars clickable**

  Add the import to the script block:
  ```js
  import { openUserProfile } from './src/js/userProfile.js';
  ```

  In the `renderPost(post)` function, wrap the avatar `<img>` and the username `<div class="post-username">` in a clickable element that calls `openUserProfile`. Change:

  ```js
  // existing avatar img and username div
  <img class="avatar avatar-md avatar-circle" src="${avatarUrl(profile.profile_image, profile.username)}" alt="${esc(profile.username)}">
  <div class="post-header-info">
    <div class="post-username">${esc(profile.username ?? 'User')} ...
  ```

  To (wrap avatar in a button, make username a button):
  ```js
  <button onclick="window._openProfile('${esc(post.user_id ?? '')}')"
          style="background:none;border:none;cursor:pointer;padding:0;border-radius:50%;">
    <img class="avatar avatar-md avatar-circle"
         src="${avatarUrl(profile.profile_image, profile.username)}"
         alt="${esc(profile.username)}">
  </button>
  <div class="post-header-info">
    <div class="post-username" style="cursor:pointer;"
         onclick="window._openProfile('${esc(post.user_id ?? '')}')">
      ${esc(profile.username ?? 'User')} ...
  ```

  Add the window-level handler below `renderPost`:
  ```js
  window._openProfile = (userId) => {
    if (!userId || userId === currentUser.id) {
      window.location.href = 'profile.html';
      return;
    }
    openUserProfile(supabase, userId, currentUser.id);
  };
  ```

  Also wire the "Follow" buttons in the `loadSuggested()` section — change the static `<button class="btn btn-secondary btn-sm">Follow</button>` to:
  ```js
  <button class="btn btn-secondary btn-sm" onclick="window._openProfile('${esc(p.id)}')">View</button>
  ```

  **B. `marketplace.html` — make product card seller avatar/name clickable**

  Add the import:
  ```js
  import { openUserProfile } from './src/js/userProfile.js';
  ```

  In `renderProductCard(p)`, the card currently has no seller avatar. Add a seller row above the WhatsApp button (data must be fetched — see note below). Since `products` rows do not currently join `profiles` in `loadProducts()`, the simplest approach that avoids a schema change is to show a "View Seller" button that uses `p.seller_id` (already in the products row). Change the query in `loadProducts()` to also select `seller_id`:
  ```js
  let query = supabase.from('products')
    .select('*, profiles:profiles!products_seller_id_fkey(id, username, profile_image)')
    ...
  ```
  If the foreign-key alias does not match the actual FK name in Supabase, fall back to selecting `seller_id` and opening the profile by id directly (no avatar shown in card, just a button).

  Regardless of FK alias availability, add a "Seller" button in `renderProductCard`:
  ```js
  ${p.seller_id ? `
  <button class="btn btn-secondary btn-sm" style="margin-top:8px;width:100%;justify-content:center;"
          onclick="event.stopPropagation();window._openSellerProfile('${esc(p.seller_id)}')">
    View Seller
  </button>` : ''}
  ```

  Add the handler:
  ```js
  window._openSellerProfile = (sellerId) => {
    openUserProfile(supabase, sellerId, user.id);
  };
  ```

  Files: `index.html`, `marketplace.html`

  Verify: On the feed page, clicking any post avatar or username opens the profile modal — not a page navigation. The modal shows the user's name, @username, bio, stats, follow button, their last-9 posts grid, and their last-6 products grid. Clicking "Follow" / "Unfollow" updates the button label. If mutual follow, the "Friends" label appears. Clicking outside the modal or the × button closes it. On marketplace, clicking "View Seller" on any product card opens the same modal. Zero console errors.

---

## Summary of files changed / created

| Action | File |
|--------|------|
| Edit   | `src/js/icons.js` — add `Bell` export |
| Edit   | `src/css/navbar.css` — add bell + panel CSS |
| Create | `src/js/notifications.js` — notification panel module |
| Edit   | `index.html` — import + call `initNotifications`, enhanced stories, story viewer overlay, user profile click handlers |
| Edit   | `marketplace.html` — import + call `initNotifications`, seller profile button |
| Edit   | `chat.html` — import + call `initNotifications`, `#chat-ad-slot` HTML + `loadChatAd()`, fix duplicate import |
| Edit   | `profile.html` — import + call `initNotifications` |
| Edit   | `realestate.html` — import + call `initNotifications` |
| Create | `src/js/userProfile.js` — user profile modal module |

## Assumption log

- **`stories` table schema**: assumed to have columns `id`, `image_url`, `created_at`, and a `profiles` foreign key (via `user_id`). If the FK column is named differently, the `.select('*, profiles(…)')` join syntax must be adjusted to match.
- **`follows` table**: assumed `follower_id` and `following_id` are UUIDs matching `profiles.id`. If the FK names differ in Supabase, the `maybeSingle()` queries in `userProfile.js` need updating.
- **Follow count RPCs**: `decrement_followers` / `increment_followers` RPC functions may not exist. The code falls back to manual read-then-write updates. Ideally the Supabase project adds these RPCs or uses DB triggers for atomic increments.
- **`notifications` actor join**: the join alias `profiles!notifications_actor_id_fkey` assumes a FK from `notifications.actor_id` → `profiles.id`. If the FK name differs, replace the alias with the actual FK name or use a separate `profiles` lookup.
- **Products seller FK**: the alias `profiles!products_seller_id_fkey` in item 8's marketplace join is a best-guess. If the FK constraint name differs, the join may return null. The fallback (using `seller_id` directly without joining profile data for the card) is already built into the plan.
