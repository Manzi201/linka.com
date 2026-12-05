# Implementation Plan — Linka Web UI Overhaul

## Project context

- **Stack**: Vanilla HTML + CSS + JS ES modules, no build step. Supabase JS v2 via esm.sh CDN.
- **CSS architecture**: four files loaded in every page — `variables.css` → `base.css` → `navbar.css` → `pages.css`.
- **CSS variables** already define `--gradient-primary`, `--border`, `--surface`, `--shadow-sm/md`, `--r-lg (24px)`, `--nav-h: 64px`, `--green-wa`, etc. All new styles must use these variables.
- **JS pattern**: each page has one `<script type="module">` block; a shared `renderNavbar()` function inside it builds the navbar HTML from a template literal. Emoji icons live in those template literals today.
- **New shared module**: `src/js/icons.js` will export SVG strings; every `renderNavbar()` call and every dynamic card renderer will import and use it.
- **No build step**: verification is "open the page in a browser and confirm it renders correctly" for visual changes; for JS correctness, check the browser console for zero errors.
- **Verification command** (used throughout): open `Linka-Web/index.html` (and other pages) via a local static server or directly via `file://` and inspect the result. The project has no test runner — all items below specify what to check visually or in the DevTools console.

---

## Items

- [ ] 1. Create `src/js/icons.js` — the single source of truth for all Lucide SVG icon strings.
      Export named constants for every icon used anywhere in the app:
      `Home`, `ShoppingBag`, `Building2`, `MessageCircle`, `User`, `Heart`, `Share2`,
      `Sun`, `Moon`, `LogOut`, `ChevronDown`, `MapPin`, `Bed`, `Bath`, `Maximize2`,
      `Pencil`, `Trash2`, `Settings`, `Package`, `ShoppingCart`, `CheckCircle`,
      `Clock`, `AlertCircle`, `Camera`, `Grid`, `List`, `Phone`, `Mail`,
      `Instagram`, `Twitter`, `Facebook`, `Download`, `Star`.
      Each export is a plain SVG string with `width="18" height="18" viewBox="0 0 24 24"
      fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"
      stroke-linejoin="round"`. Use the canonical Lucide path data for each icon
      (copy paths exactly from https://lucide.dev — do NOT invent paths).
      Files: `src/js/icons.js` (new file).
      Verify: `import { Home } from './src/js/icons.js'` in browser console returns a
      non-empty string starting with `<svg`. Zero console errors on any page.

- [ ] 2. Fix `src/css/navbar.css` — ensure the existing rules are complete and correct.
      The file already has solid rules; add or correct only what is missing:
      (a) Center the `.nav-links` block: add `justify-content: center` to `.nav-links`
          and change `flex: 1` to `flex: 1; justify-content: center;` so links sit in the
          middle while logo stays left and nav-right stays right.
      (b) The theme-toggle button currently uses emoji text; it must be sized to hold an
          SVG: set `width:36px; height:36px; border-radius:var(--r-sm); display:flex;
          align-items:center; justify-content:center;` (already in file — confirm it is).
      (c) Add a `.nav-sign-out` rule identical to `.btn.btn-secondary.btn-sm` so the
          sign-out button in the right rail gets consistent styling without needing the
          full `.btn` class (some pages render it differently).
      (d) Confirm the mobile drawer already hides `.nav-right .btn` at ≤768px (it does —
          no change needed).
      Files: `src/css/navbar.css`.
      Verify: On desktop the logo is left, links are centered, theme+avatar+sign-out are
      right. On mobile (<768px) only hamburger+avatar show; drawer slides down.

- [ ] 3. Update `renderNavbar()` in **`index.html`** — replace all emoji with Lucide SVGs
      and add the sign-out button.
      Import `icons.js`: add `import { Home, ShoppingBag, Building2, MessageCircle, User, Sun, Moon, LogOut } from './src/js/icons.js';` at the top of the existing `<script type="module">` block.
      In the `renderNavbar()` template literal:
      - Nav links: replace `🏠 Feed` with `${Home} Feed`, `🛍️ Marketplace` with
        `${ShoppingBag} Marketplace`, `🏘️ Real Estate` with `${Building2} Real Estate`,
        `💬 Chat` with `${MessageCircle} Chat`.
      - Theme toggle `button.theme-toggle`: replace emoji text content with a JS variable
        `themeIcon` that holds `Sun` or `Moon` SVG depending on current theme; expose a
        `window._refreshThemeIcon()` that swaps the innerHTML after `toggleTheme()`.
      - Avatar button: keep existing structure; remove the separate `.btn.btn-secondary
        Sign out` and replace with `<button class="nav-sign-out" onclick="window._signOut()" title="Sign out">${LogOut}</button>`.
      - Drawer links: same SVG substitutions as desktop links; add Profile link with
        `${User} Profile`.
      Files: `index.html`.
      Verify: Feed page navbar shows SVG icons (no emoji), theme toggle works, sign-out
      button is present. No console errors.

- [ ] 4. Update `renderNavbar()` in **`marketplace.html`**, **`realestate.html`**,
      **`chat.html`**, and **`profile.html`** — identical SVG substitution as item 3.
      Each file already imports from `supabase.js` and `utils.js`; add the icons import.
      Apply the same template-literal substitutions: SVG nav links, SVG theme toggle,
      SVG sign-out, SVG drawer links. The active link differs per page — keep that logic.
      Files: `marketplace.html`, `realestate.html`, `chat.html`, `profile.html`.
      Verify: All five pages show consistent SVG-icon navbars. No emoji in nav on any page.

- [ ] 5. Replace emoji icons in **post cards** in `index.html` with Lucide SVGs.
      In the `renderPost()` function:
      - Like button: replace `❤️` with `${Heart}` (import `Heart` from icons.js).
      - Comment button: replace `💬` with `${MessageCircle}`.
      - Share button: replace `↗️ Share` with `${Share2} Share`.
      - Verified badge: replace `✓` blue span with the `CheckCircle` SVG in `color:#007AFF`.
      In the sidebar nav (`renderSidebarNav()`): replace `🛍️`, `🏘️`, `💬`, `👤` with the
      matching SVGs.
      In the create-post modal label: replace `📷 Photo` with `${Camera} Photo`.
      In empty-state fallback: replace `📭` with an SVG (use `Package` icon).
      Files: `index.html`.
      Verify: Feed page shows SVG icons in post action buttons and sidebar. No emoji
      icons outside of post text content. No console errors.

- [ ] 6. Replace emoji icons in **product cards** and **house cards** in `marketplace.html`
      and `realestate.html`.
      **marketplace.html**:
      - `renderProductCard()`: replace heart emoji `🤍` on like button with `Heart` SVG.
        Replace `💬 Order via WhatsApp` with `${MessageCircle} Order via WhatsApp`.
        Empty state `🛍️` → use `ShoppingBag` SVG.
      - `openProduct()` modal: replace `💬 Order via WhatsApp` with `${MessageCircle}`,
        `🛒 Place Order` with `${ShoppingCart}`, `💡 Price is negotiable` with `${Star}`.
      **realestate.html**:
      - `renderCard()`: replace `🛏` with `${Bed}`, `🚿` with `${Bath}`, `📐` with
        `${Maximize2}`, `📍` with `${MapPin}`.
        Replace category badge emoji if any. Empty state `🏘️` → `Building2` SVG.
      - `openHouse()` modal body: same icon substitutions for beds/baths/area/location.
        Replace `💬 Contact via WhatsApp` with `${MessageCircle} Contact via WhatsApp`.
      Files: `marketplace.html`, `realestate.html`.
      Verify: Product and house cards show SVG icons. WhatsApp buttons have MessageCircle
      icon. No emoji in card UI chrome.

- [ ] 7. Add **improved card CSS** to `src/css/pages.css`.
      Existing `.card` in `base.css` already has `border-radius: var(--r-lg)` (24px),
      `border: 1px solid var(--border)`, and `box-shadow: var(--shadow-sm)`. Confirm and
      add the following targeted improvements:
      - `.product-card`: set `border-radius: 20px; overflow:hidden;`. Image wrapper
        `border-radius: 20px 20px 0 0`.
      - `.product-price`: change `color: var(--linka-pink)` to use gradient text —
        add `background: var(--gradient-primary); -webkit-background-clip:text;
        -webkit-text-fill-color:transparent; background-clip:text;`.
      - `.product-whatsapp-btn`: add `border-radius: var(--r-md); font-weight:800;`
        (already partially present — verify/complete).
      - `.house-card`: set `border-radius:20px; overflow:hidden;`.
        `.house-img-wrap` becomes `position:relative` (already is). Add a price+badge
        overlay div class `.house-price-overlay`:
        `position:absolute; bottom:0; left:0; right:0; padding:12px 14px;
        background:linear-gradient(to top,rgba(0,0,0,.7),transparent);
        display:flex; align-items:flex-end; justify-content:space-between; color:#fff;`
      - `.post-card`: `border-radius:20px; overflow:hidden;`.
      - `.post-action-btn`: confirm hover background and transition are present.
      - Add `.house-price-overlay` rule.
      - `.card:hover`: confirm `translateY(-2px)` and `box-shadow: var(--shadow-md)` are
        in `base.css` (they are — no duplicate needed).
      Files: `src/css/pages.css`.
      Verify: Cards on marketplace and realestate pages have rounded corners, gradient
      price text, and house cards show price overlay on the image.

- [ ] 8. Update **house card HTML** in `realestate.html` to use the price overlay.
      In `renderCard(h)`, move the price and category badge into a `.house-price-overlay`
      div inside `.house-img-wrap`, so they appear over the image. Remove the separate
      `.house-info .house-price` div (keep title, location, and meta below the image).
      The overlay HTML:
      ```
      <div class="house-price-overlay">
        <span style="font-size:18px;font-weight:900;">${Number(h.price).toLocaleString()} RWF${h.category==='For Rent'?'/mo':''}</span>
        <span class="badge ${h.category==='For Sale'?'badge-pink':'badge-blue'}">${esc(h.category ?? 'For Rent')}</span>
      </div>
      ```
      Files: `realestate.html`.
      Verify: House cards show price and category badge overlaid on the image bottom.

- [ ] 9. Completely redesign **`profile.html`** layout and tab content.
      This is the largest single change. Work through it in sub-parts within one edit:

      **A. Banner + avatar section** (HTML structure in `<main>`):
      - Banner: `<div class="profile-banner">` already exists with gradient. Add a
        `<label>` overlay for banner photo change with a `Camera` SVG icon (top-right
        corner, 36×36px circle button `position:absolute;top:12px;right:12px`).
      - Avatar wrap: change the pencil overlay from `✏️` emoji to the `Pencil` SVG icon
        (the absolute-positioned circle div at `bottom:-4px; right:-4px`).
      - Stats row: keep the four `.stat-item` divs but add a wrapper
        `class="profile-stats-row"` with `display:flex; gap:0; border-top:1px solid
        var(--border); border-bottom:1px solid var(--border); padding:16px 32px;` so
        stats are on a full-width bar below the name/actions row.

      **B. Tab bar** (the `.profile-tabs` div):
      Add SVG icons to each tab label using imports from icons.js:
      - Posts → `${Grid} Posts`
      - My Products → `${ShoppingBag} My Products`
      - Orders → `${Package} Orders`
      - Settings → `${Settings} Settings`
      Tabs already use `.profile-tab` / `.profile-tab.active` with pink underline — keep.

      **C. Posts tab** (`loadPosts()`):
      Change the grid from `grid-template-columns:repeat(auto-fill,minmax(140px,1fr))`
      to a masonry-style grid using `columns: 3; gap:8px; column-gap:8px;` (CSS columns,
      not CSS Grid masonry which has no browser support). Each post tile is a `div` with
      `break-inside:avoid; margin-bottom:8px;`. Image tiles retain `border-radius:12px`.
      If a post has no image, render a text card with the content and `timeAgo`.

      **D. My Products tab** (`loadProducts()`):
      Keep `.grid-auto` grid. For each card:
      - Add gradient text to price (same as item 7).
      - Replace `🗑 Delete` button content with `${Trash2} Delete`.
      - Add a WhatsApp button if `p.seller_phone` exists:
        `<button class="product-whatsapp-btn btn-sm" onclick="...">
        ${MessageCircle} WhatsApp</button>`.

      **E. Orders tab** (`loadOrders()`):
      Keep the flex-column list. For each order row, replace the inline `statusColor`
      badge with the proper `.badge` classes:
      - `paid` → `<span class="badge badge-green">${CheckCircle} Paid</span>`
      - `failed` → `<span class="badge" style="background:rgba(239,68,68,.1);color:#EF4444;">${AlertCircle} Failed</span>`
      - default (pending) → `<span class="badge badge-orange">${Clock} Pending</span>`

      **F. Settings tab** (`renderSettings()`):
      - Account card: replace `✏️ Edit Profile` button content with `${Pencil} Edit Profile`.
      - Appearance card: replace emoji theme toggle with `${Sun}/${Moon}` SVG inside
        a proper toggle button.
      - Danger zone: replace plain red Sign Out with `${LogOut} Sign Out`.
      - Add a new "Notifications" card placeholder (static, no JS needed yet):
        `<div class="card" style="padding:20px;"><h3>Notifications</h3>
        <p style="font-size:14px;color:var(--text-secondary);margin-top:8px;">
        Coming soon</p></div>`.

      Add required imports to the script block:
      `import { Grid, ShoppingBag, Package, Settings, Pencil, Trash2, MessageCircle,
      Heart, Share2, CheckCircle, AlertCircle, Clock, Sun, Moon, LogOut, Camera }
      from './src/js/icons.js';`

      Files: `profile.html`.
      Verify: Profile page loads; banner shows pencil-style camera overlay; tabs show
      SVG icons; posts render in masonry columns; delete button shows Trash2 icon;
      orders show proper badge variants; settings show SVG buttons. No console errors.

- [ ] 10. Add **footer CSS** to `src/css/base.css`.
       Append a footer section at the end of `base.css`:
       ```css
       /* ── Site footer ───────────────────────────── */
       .site-footer {
         background: var(--surface);
         border-top: 1px solid var(--border);
         margin-top: 80px;
         padding: 60px 0 32px;
       }
       .footer-grid {
         display: grid;
         grid-template-columns: 2fr 1fr 1fr 1fr;
         gap: 40px;
         padding-bottom: 48px;
         border-bottom: 1px solid var(--border);
       }
       .footer-brand { display:flex; flex-direction:column; gap:12px; }
       .footer-logo  { font-family:var(--font-brand); font-size:24px; font-weight:900; }
       .footer-logo span { background:var(--gradient-primary); -webkit-background-clip:text; -webkit-text-fill-color:transparent; background-clip:text; }
       .footer-tagline { font-size:14px; color:var(--text-secondary); line-height:1.6; }
       .footer-col h4 { font-size:13px; font-weight:900; text-transform:uppercase; letter-spacing:.6px; color:var(--text-secondary); margin-bottom:16px; }
       .footer-links { display:flex; flex-direction:column; gap:10px; }
       .footer-links a { font-size:14px; color:var(--text-secondary); transition:color var(--fast); }
       .footer-links a:hover { color:var(--text-primary); }
       .footer-social { display:flex; gap:10px; margin-top:16px; }
       .footer-social a { width:36px; height:36px; border-radius:var(--r-sm); background:var(--surface-2); border:1px solid var(--border); display:flex; align-items:center; justify-content:center; color:var(--text-secondary); transition:background var(--fast),color var(--fast); }
       .footer-social a:hover { background:var(--gradient-primary); color:#fff; border-color:transparent; }
       .footer-app-badges { display:flex; flex-direction:column; gap:10px; margin-top:4px; }
       .footer-app-badge { display:inline-flex; align-items:center; gap:10px; padding:10px 16px; border-radius:var(--r-md); border:1.5px solid var(--border); background:var(--surface-2); font-size:13px; font-weight:700; color:var(--text-primary); transition:border-color var(--fast),box-shadow var(--fast); }
       .footer-app-badge:hover { border-color:var(--linka-pink); box-shadow:0 0 0 3px rgba(255,0,138,.1); }
       .footer-bottom { padding-top:24px; display:flex; align-items:center; justify-content:space-between; gap:16px; flex-wrap:wrap; }
       .footer-copy { font-size:13px; color:var(--text-muted); font-weight:600; }
       .footer-bottom-links { display:flex; gap:20px; }
       .footer-bottom-links a { font-size:13px; color:var(--text-muted); transition:color var(--fast); }
       .footer-bottom-links a:hover { color:var(--text-primary); }
       @media (max-width:1024px) { .footer-grid { grid-template-columns:1fr 1fr; } }
       @media (max-width:640px)  { .footer-grid { grid-template-columns:1fr; } .footer-bottom { flex-direction:column; text-align:center; } }
       ```
       Files: `src/css/base.css`.
       Verify: `.site-footer` class renders a 4-column grid on desktop. No existing rules
       are broken (run all pages through browser and confirm no layout regressions).

- [ ] 11. Add the **footer HTML block** to all five pages:
       `index.html`, `marketplace.html`, `realestate.html`, `chat.html`, `profile.html`.
       Insert the footer immediately before `<div id="toast-container">` in each file.
       Use this exact HTML structure (import `Instagram`, `Twitter`, `Facebook`, `Download`
       from `icons.js` in each page's script, then inject via a shared `renderFooter()`
       helper function defined once inside the script block):

       ```html
       <!-- injected by renderFooter() — do not write static HTML -->
       <footer class="site-footer" id="site-footer"></footer>
       ```

       Add a `renderFooter()` function to each page's `<script type="module">` block:
       ```js
       function renderFooter() {
         document.getElementById('site-footer').innerHTML = `
         <div class="container">
           <div class="footer-grid">
             <div class="footer-brand">
               <div class="footer-logo"><img src="assets/logo.png" style="width:36px;height:36px;border-radius:10px;vertical-align:middle;margin-right:8px;" onerror="this.style.display='none'"><span>Linka</span></div>
               <p class="footer-tagline">The Super App for Rwanda & Beyond.<br>Connect. Shop. Chat. Find your home.</p>
               <div class="footer-social">
                 <a href="#" title="Instagram">${Instagram}</a>
                 <a href="#" title="Twitter">${Twitter}</a>
                 <a href="#" title="Facebook">${Facebook}</a>
               </div>
             </div>
             <div class="footer-col">
               <h4>Explore</h4>
               <div class="footer-links">
                 <a href="index.html">Social Feed</a>
                 <a href="marketplace.html">Marketplace</a>
                 <a href="realestate.html">Real Estate</a>
                 <a href="chat.html">Messages</a>
               </div>
             </div>
             <div class="footer-col">
               <h4>Account</h4>
               <div class="footer-links">
                 <a href="profile.html">My Profile</a>
                 <a href="profile.html">My Products</a>
                 <a href="profile.html">Orders</a>
                 <a href="login.html">Sign In</a>
               </div>
             </div>
             <div class="footer-col">
               <h4>Get the App</h4>
               <div class="footer-app-badges">
                 <a class="footer-app-badge" href="#">${Download} App Store</a>
                 <a class="footer-app-badge" href="#">${Download} Google Play</a>
               </div>
             </div>
           </div>
           <div class="footer-bottom">
             <span class="footer-copy">© ${new Date().getFullYear()} Linka App Ltd. All rights reserved.</span>
             <div class="footer-bottom-links">
               <a href="#">Privacy Policy</a>
               <a href="#">Terms of Service</a>
               <a href="#">Contact</a>
             </div>
           </div>
         </div>`;
       }
       ```
       Call `renderFooter()` after `renderNavbar()` in each page's init sequence.
       **chat.html special case**: the chat layout is `height: calc(100vh - var(--nav-h))`,
       so the footer would be hidden. Wrap the chat `<main>` and footer in a flex-column
       container and remove the fixed-height constraint from chat's `<main>` — or simply
       skip the footer on chat.html and add a note in the HTML that it is intentionally
       omitted to preserve the full-viewport chat layout.
       Files: `index.html`, `marketplace.html`, `realestate.html`, `profile.html`
       (chat.html: add footer with a comment explaining the viewport constraint, test that
       chat still works).
       Verify: Footer appears on all pages above the toast container. Four columns on
       desktop, stacks on mobile. Social icons render SVGs. Copyright year is dynamic.

- [ ] 12. Fix the **`src/css/pages.css` profile section** to match the redesigned layout.
       Update the following existing rules:
       - `.profile-banner`: change `background: var(--gradient-dark)` to
         `background: var(--gradient-primary)` so the banner uses the brand orange→pink
         gradient. Keep height 200px.
       - `.profile-avatar-wrap img`: add `box-shadow: 0 8px 24px rgba(0,0,0,.2);`.
       - `.profile-stats`: rename selector to `.profile-stats-row` and update:
         `display:flex; gap:0; border-top:1px solid var(--border);
         border-bottom:1px solid var(--border); padding:16px 32px; margin:0;`
         Add `.stat-item + .stat-item { border-left:1px solid var(--border); padding-left:32px; }`.
       - `.profile-tabs`: add `overflow-x:auto; scrollbar-width:none;` and
         `position:sticky; top:var(--nav-h); background:var(--surface); z-index:10;`.
       - `.profile-tab`: add `white-space:nowrap; display:flex; align-items:center; gap:6px;`.
       - Add `.profile-tab svg { width:16px; height:16px; }`.
       Files: `src/css/pages.css`.
       Verify: Profile banner is orange-to-pink gradient. Stats row has dividers. Tabs are
       sticky and scrollable on mobile. Tab labels show icon + text side by side.

- [ ] 13. Final cross-page **emoji audit and cleanup**.
       Search every JS template literal in all five HTML files and the two JS files for
       any remaining emoji used as UI chrome (not inside `post.content` or user-typed
       data). Common remaining spots to check and fix:
       - Modal close buttons: `✕` — replace with an `✕` text node or an `X` SVG
         (Lucide `X` icon, 16×16). Add `import { X } from './src/js/icons.js'` to each
         page and use `${X}` as the close button content. Add `.modal-close` CSS:
         `width:32px;height:32px;border-radius:var(--r-sm);display:flex;
         align-items:center;justify-content:center;color:var(--text-muted);
         transition:background var(--fast);` and `.modal-close:hover{background:var(--surface-2);}`.
       - `toast()` in `utils.js`: replace `{ success: '✅', error: '❌', info: 'ℹ️' }`
         icon map with inline SVG strings. Import the SVGs at the top of utils.js using
         the same CDN-free inline approach (since utils.js itself can import from icons.js).
       - `realestate.html` header `h1`: `🏘️ Real Estate` → remove emoji, keep text.
       - `marketplace.html` header `h1`: `🛍️ Marketplace` → remove emoji, keep text.
       - `index.html` empty-state and "You've seen it all 🎉" text: keep the 🎉 — it is
         personality/content, not UI chrome.
       - `login.html` feat icons (`🛍️`, `💬`, `🎥`) and input icons (`✉️`, `🔒`, `👤`,
         `@`): replace feat icons with Lucide SVGs (ShoppingBag, MessageCircle, Video).
         Input field icon spans: replace with matching SVGs (Mail, Lock, User). Note:
         login.html has its own inline `<style>` block with `.feat-icon` and `.input-icon`
         — keep those CSS classes, just swap emoji content for SVGs.
       Files: `index.html`, `marketplace.html`, `realestate.html`, `chat.html`,
       `profile.html`, `login.html`, `src/js/utils.js`, `src/js/icons.js` (add `X`,
       `Video`, `Lock`, `Mail` exports if not already there).
       Verify: Open each page, search the rendered DOM in DevTools for any emoji
       characters outside of post/message content text nodes. There should be none.
       Toast notifications show SVG icons. Modal close buttons show the X SVG.

---

## Dependency order summary

Items must be completed in order:

1 → creates `icons.js` (all subsequent items depend on it)
2 → fixes navbar CSS (item 3/4 depend on the centered layout)
3 → updates index.html navbar (independent of 4 but share the same SVG pattern)
4 → updates remaining page navbars (can follow 3 as a batch)
5 → replaces post card emojis in index.html
6 → replaces product/house card emojis (independent of 5)
7 → adds improved card CSS (must precede 8 which uses the new `.house-price-overlay` class)
8 → updates house card HTML to use price overlay
9 → redesigns profile.html (depends on icons.js from item 1)
10 → adds footer CSS (must precede 11)
11 → adds footer HTML to all pages (depends on 10)
12 → fixes profile CSS rules (should accompany or follow item 9)
13 → final emoji audit (depends on all prior items; confirms completeness)

Items 5, 6, 8 are independent of each other and can be done in any order after their prerequisites. Items 10 and 12 are CSS-only and have no cross-dependencies beyond base.css.
