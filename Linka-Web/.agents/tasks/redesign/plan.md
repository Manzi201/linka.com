# Implementation Plan — Linka-Web CSS Redesign (premium, human-crafted feel)

Scope: CSS only. Files: `src/css/variables.css`, `src/css/base.css`, `src/css/navbar.css`, `src/css/pages.css` (all under `e:/Project/Linka/Linka-Web/`). No HTML edits. No class names removed — only rule modifications and additions. Load order confirmed in every page head: variables → base → navbar → pages, so `pages.css` wins equal-specificity ties (used to neutralize `.card:hover` on post cards).

Selector existence verified against HTML (admin/chat/index/login/marketplace/profile/realestate.html):
- Confirmed in markup/JS: `.card`, `.post-card`, `.post-action-btn` (+ `.liked` toggled by `likePost` in index.html), `.stories-row`, `.story-item`, `.story-name`, `.product-card`, `.product-img-wrap`, `.product-like-btn`, `.product-name`, `.product-price`, `.product-whatsapp-btn`, `.house-card`, `.house-img-wrap`, `.house-price-overlay` (contains inline-styled price `<span>` and a `.badge`), `.house-title`, `.house-meta-item`, `.marketplace-title`, `.filter-chip` (+ `.active`), `.profile-banner`, `.stat-num`, `.profile-tab` (+ `.active`), `.chat-input-row`, `.bubble-out`/`.bubble-in` (set in chat.html JS), `.nav-logo`, `.nav-right`, `.nav-link.active` (present on chat.html nav).
- `.story-ring` class is NOT used in markup (index.html renders the ring as an inline-styled `div` inside `.story-item`); plan styles `.story-ring` anyway AND applies the same hover via `.story-item > div:first-child` so the effect actually shows.
- `.display`, `.headline`, `.body-lg`, `.label` utilities are not yet used in HTML; they are added as new utilities per spec (harmless, additive).
- The house overlay price span in realestate.html has inline `font-size:18px`, so the new 1.2rem needs `!important` to win (only way without editing HTML).

Verification for every step: open the pages in a browser (or Netlify preview) — `https://linkmarket.netlify.app/` is the live deploy target — and confirm each page renders with no layout break: index (feed, stories, posts), marketplace, chat, profile, realestate, login, admin. Also run a quick CSS syntax sanity check: each edited file parses (e.g. open DevTools, no "could not parse" rules), and grep each file for unbalanced braces via `npx` or a lint pass if available. No build system exists (static site), so visual verification in the browser is the real test.

---

## File 1 — `src/css/variables.css`

- [ ] 1.1. Replace the three shadow tokens and add the glow + spring easing tokens.
      - `--shadow-sm: 0 1px 2px rgba(0,0,0,.04), 0 2px 8px rgba(0,0,0,.04);`
      - `--shadow-md: 0 4px 12px rgba(0,0,0,.06), 0 12px 32px rgba(0,0,0,.08);`
      - `--shadow-lg: 0 8px 24px rgba(0,0,0,.08), 0 24px 64px rgba(0,0,0,.12);`
      - Add new token after `--shadow-pink`: `--shadow-glow-pink: 0 0 0 3px rgba(255,0,138,.12), 0 8px 32px rgba(255,0,138,.2);`
      - `--ease: cubic-bezier(.22,.68,0,1.2);` (replace current value)
      - Add: `--ease-spring: cubic-bezier(.34,1.56,.64,1);`
      Files: src/css/variables.css
      Verify: reload any page in browser; cards/shadows still render, no console CSS errors. Grep `--ease-spring` exists once.

## File 2 — `src/css/base.css`

- [ ] 2.1. Cards: remove the hover lift, keep border, glow instead.
      - Change `.card:hover { box-shadow: var(--shadow-md); transform: translateY(-2px); }` to
        `.card:hover { box-shadow: 0 0 0 2px rgba(255,0,138,.15), 0 8px 32px rgba(0,0,0,.12); }` (no transform).
      - In `.card`'s transition, drop `transform var(--mid)` (no longer animated): `transition: box-shadow var(--mid), border-color var(--mid);`
      Files: src/css/base.css
      Verify: hover a `.post-card` / feed card on index.html — no upward movement, subtle pink-tinted glow.

- [ ] 2.2. Buttons: shimmer on primary, pink-tinted hover on secondary.
      - `.btn-primary`: keep `background: var(--gradient-primary); color: #fff;`, add `letter-spacing: 0.3px; font-weight: 800; position: relative; overflow: hidden;`, remove `box-shadow: var(--shadow-pink);` (set `box-shadow: none;`).
      - Delete `.btn-primary:hover { box-shadow: ... }` (replace with nothing, or `.btn-primary:hover { filter: brightness(1.05); }` — chosen: keep it minimal, just remove).
      - Add shimmer pseudo-element:
        `.btn-primary::after { content:''; position:absolute; top:-50%; left:-60%; width:40%; height:200%; background:rgba(255,255,255,.15); transform:skewX(-20deg); transition:left .5s; }`
        `.btn-primary:hover::after { left:120%; }`
      - `.btn-secondary`: change border to `1.5px solid var(--border);`
      - `.btn-secondary:hover`: replace `background: var(--surface);` with `border-color: var(--linka-pink); color: var(--linka-pink); background: rgba(255,0,138,.04);`
      - Note `.btn:hover { transform: translateY(-1px); }` stays (generic micro-interaction, not the removed card lift).
      Files: src/css/base.css
      Verify: marketplace.html "+ Sell" button sweeps a highlight on hover; login/auth secondary buttons turn pink-bordered on hover.

- [ ] 2.3. Typography utilities: append after `.gradient-text`:
      - `.display { font-size: clamp(2rem, 5vw, 3.5rem); font-weight: 900; letter-spacing: -2px; line-height: 1.05; }`
      - `.headline { font-size: clamp(1.4rem, 3vw, 2rem); font-weight: 800; letter-spacing: -1px; line-height: 1.2; }`
      - `.body-lg { font-size: 1.0625rem; line-height: 1.65; color: var(--text-secondary); }`
      - `.label { font-size: 0.6875rem; font-weight: 800; letter-spacing: 0.08em; text-transform: uppercase; color: var(--text-muted); }`
      Files: src/css/base.css
      Verify: pages render unchanged (utilities currently unused); DevTools shows the classes defined.

- [ ] 2.4. Input focus: soften ring, smooth transition.
      - `.input` transition becomes `all .2s cubic-bezier(.4,0,.2,1);`
      - `.input:focus` box-shadow becomes `0 0 0 4px rgba(255,0,138,.08);` (keep border-color pink).
      Files: src/css/base.css
      Verify: focus marketplace search input — wider, fainter pink ring, smooth fade-in.

- [ ] 2.5. Skeleton + fade-up timing.
      - `.skeleton` animation: `shimmer 2s infinite linear;` (was 1.4s).
      - `@keyframes fadeUp` from `translateY(16px)` → `translateY(10px)`.
      Files: src/css/base.css
      Verify: reload index.html — skeleton loaders shimmer noticeably slower; cards fade up with a smaller rise.

## File 3 — `src/css/navbar.css`

- [ ] 3.1. Logo, active link, right-side spacing.
      - `.nav-logo`: `font-size: 1.5rem;` (was 20px), `letter-spacing: -1px;` (was -.5px).
      - `.nav-link.active`: add `font-weight: 800;` to the existing rule (keep pink color + tinted bg).
      - `.nav-right`: change `gap: 6px;` → `gap: 4px;` (desktop rule; the 768px media query already has 4px — make them consistent, can delete the now-redundant override or leave it; leave it, harmless).
      Files: src/css/navbar.css
      Verify: navbar on any page — bigger tighter "Linka" wordmark, active page's nav item bold, icon buttons sit closer.

## File 4 — `src/css/pages.css`

- [ ] 4.1. Product cards.
      - `.product-img-wrap`: `border-radius: 16px 16px 0 0;` (was 20px 20px 0 0).
      - `.product-img-wrap img`: `transition: transform .6s ease;` (was var(--slow)).
      - `.product-card:hover .product-img-wrap img`: `transform: scale(1.06);` (was 1.04).
      - `.product-price`: add `font-size: 1.1rem; font-weight: 900;` (keep existing gradient-text properties).
      - `.product-name`: `font-size: 0.9375rem; font-weight: 700; line-height: 1.3; letter-spacing: -0.2px;`
      - Add `.product-card:hover { border-left: 3px solid var(--linka-pink); }`
      - Like button: in BOTH existing blocks (`.product-img-wrap .product-like-btn` and the later `.product-like-btn:hover`), set `transition: transform .2s var(--ease-spring);` and hover `transform: scale(1.3);` (was 1.15).
      - `.product-whatsapp-btn:hover`: `background: #25D366; color: #fff; border: none;` (replaces the rgba(.2) lighten; transition becomes `all var(--fast)`).
      Files: src/css/pages.css
      Verify: marketplace.html — hover a product: image zooms, pink left border appears, heart pops at 1.3×, WA button goes solid green.

- [ ] 4.2. House cards.
      - Add after `.house-price-overlay`: `.house-price-overlay span { font-size: 1.2rem !important; font-weight: 900; text-shadow: 0 2px 8px rgba(0,0,0,.4); }` (!important needed: realestate.html has inline `font-size:18px` on that span; this is the only way to win without touching HTML).
      - Add `.house-price-overlay .badge { background: var(--linka-pink); color: #fff; }` (two-class selector outspecifies the single `.badge-pink`/`.badge-blue`, so no !important).
      - `.house-title`: `font-size: 1rem; font-weight: 700; letter-spacing: -0.3px; line-height: 1.35;`
      - `.house-meta-item`: `font-size: 0.75rem; gap: 5px;`
      Files: src/css/pages.css
      Verify: realestate.html — overlay price larger with shadow, badge solid pink, tighter title/meta.

- [ ] 4.3. Post cards.
      - Add/modify: `.post-card { transition: none; }` and `.post-card:hover { box-shadow: none; transform: none; }` (pages.css loads after base.css, so this beats `.card:hover`'s new glow — feeds post cards must stay still).
      - `.post-action-btn:hover`: replace `background: var(--surface-2); color: var(--text-primary);` with `background: rgba(255,0,138,.06); color: var(--linka-pink); border-radius: 8px;`
      - `.post-action-btn.liked { color: var(--linka-pink); }` already exists — add filled heart: `.post-action-btn.liked svg { fill: var(--linka-pink); stroke: var(--linka-pink); }` (SVGs in index.html use `fill="none"` inline on the svg element, so a CSS `fill` on the path is overridden — instead target `path`: `.post-action-btn.liked svg path { fill: var(--linka-pink); }`).
      Files: src/css/pages.css
      Verify: index.html — post cards don't lift/glow on hover; like button turns pink with pink background tint; liking fills the heart.

- [ ] 4.4. Stories row (note: `.story-ring` class absent in markup — style both).
      - `.story-ring { transition: transform .2s var(--ease-spring); } .story-ring:hover { transform: scale(1.08); }` (for future markup).
      - Add for the actual markup: `.story-item > div:first-child { transition: transform .2s var(--ease-spring); } .story-item:hover > div:first-child { transform: scale(1.08); }`
      - `.story-name`: `font-size: 0.6875rem; font-weight: 600; color: var(--text-secondary); letter-spacing: 0.01em;`
      Files: src/css/pages.css
      Verify: index.html — hovering a story avatar springs it to 1.08×; names render smaller/softer.

- [ ] 4.5. Profile page.
      - `.profile-banner`: background already `var(--gradient-primary)` — confirm, no change needed.
      - `.stat-num`: add `font-variant-numeric: tabular-nums;`
      - `.profile-tab.active`: add gradient underline — `border-bottom: 2px solid; border-image: var(--gradient-primary) 1;` (keep color pink; replace `border-bottom-color: var(--linka-pink)` since border-image supersedes the color).
      Files: src/css/pages.css
      Verify: profile.html — stats numbers align in columns; active tab underline shows the orange→pink gradient.

- [ ] 4.6. Chat.
      - `.bubble-out`: add `border-radius: 18px 18px 4px 18px; box-shadow: 0 1px 4px rgba(0,0,0,.12);` (remove the `border-bottom-right-radius: 4px;` shorthand override, keep gradient bg + white text).
      - `.bubble-in`: `border-radius: 18px 18px 18px 4px;` + same box-shadow (replaces `border-bottom-left-radius: 4px;`).
      - Add `.chat-input-row:focus-within { border-top-color: var(--linka-pink); }`
      Files: src/css/pages.css
      Verify: chat.html — send a message: outgoing bubble has gradient, asymmetric tail bottom-right, soft shadow; incoming mirrored; clicking into the message box turns the divider line pink.

- [ ] 4.7. Marketplace header.
      - `.marketplace-title`: `font-size: clamp(1.6rem, 4vw, 2.4rem); font-weight: 900; letter-spacing: -1.5px;`
      - Add `.filter-chip.active::before { content: ''; display: inline-block; width: 5px; height: 5px; border-radius: 50%; background: #fff; margin-right: 5px; vertical-align: middle; }`
      Files: src/css/pages.css
      Verify: marketplace.html — title scales fluidly; active category chip shows a white dot before its label.

## Final check

- [ ] 5. Walk every page (index, marketplace, chat, profile, realestate, login, admin) in the browser; confirm no layout break, no missing styles, no console errors. Confirm admin.html and login.html (which have their own inline styles) are visually unaffected. Confirm no HTML file was modified (`git status` in e:/Project/Linka/Linka-Web shows only the 4 CSS files changed).
      Verify: `git status` — only src/css/*.css modified; all pages render correctly.
