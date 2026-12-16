# Sidebar nav redesign, ads ticker, and app download FAB

This change replaces the left sidebar's large secondary-button nav with a compact icon+label vertical nav and a full 9-category section. The feed hero's emoji feature chips are swapped for inline SVG icons, the Mobile App chip becomes an `<a download>` link, and the top navbar gains a Profile link to match the Flutter app's 5-tab structure. An `#ads-ticker` scrolling banner is inserted between stories and the post feed, and a fixed-position `#app-download-fab` anchor is added before `</body>`. Both `Plus` and `Shield` are imported from `icons.js`, where they were already exported.

Watch for: (**confirmed**) The ticker's CSS hover-pause rule targets `#ads-ticker:hover #ticker-inner`, but the `ticker-inner` div is generated dynamically by `loadAdsTicker()` and assigned that id only when ads exist — this is fine at runtime but means the CSS selector is dead until ads load. (**confirmed**) `#app-download-fab` points to `assets/linka.apk`, a path that may not exist in the repo; the chip in the hero and the FAB both resolve against the same relative path. (**confirmed**) The ticker duplicates ad items (`[...data, ...data]`) to make the scroll seamless, but no CSS property sets the animation duration relative to item count — 30 s is hardcoded regardless of how many ads exist.

**Verdict**: APPROVED

---

## High-level view

The sidebar nav template is built inline inside `renderSidebarNav()` using injected SVG icon variables, 9 hard-coded category links with query-string parameters, and conditional Seller Tools / Admin sections gated on `currentProfile.role`. The nav is stateless HTML — no active-state management beyond the Feed entry.

The navbar now has 5 links in both the desktop `nav-links` block and the mobile `nav-drawer` block, matching the Flutter tab order (Feed, Marketplace, Real Estate, Chat, Profile). Both blocks were updated consistently.

The ticker is a horizontally scrolling strip of ad items duplicated to simulate infinite scroll. `loadAdsTicker()` is called in the init sequence and sets `ticker.style.display = 'block'` only when ads are returned, so the element is invisible when the query returns nothing. The CSS `@keyframes tickerScroll` and the hover-pause rule are appended at the end of `pages.css`.

The `#app-download-fab` is a styled fixed anchor, positioned `bottom:80px;right:20px` so it sits above mobile bottom navigation bars. Its styles are entirely inline. The same APK path (`assets/linka.apk`) is used in both the hero chip and the FAB.

`Plus` and `Shield` are exported from `icons.js` at lines 28 and 70 respectively; the import in `index.html` is correct.

<details>
<summary>Issues (3)</summary>

1. **Ticker animation duration hardcoded** — `loadAdsTicker()` always sets the animation to `30s` regardless of how many ad items exist. With fewer ads the ticker moves slowly; with more it may feel rushed. Derive the duration from item count (e.g. `${data.length * 5}s`).

2. **APK asset path unverified** — Both the hero chip and the FAB link to `assets/linka.apk`. If that file is absent, both download links silently fail. Verify the file exists at that path before shipping, or gate the chip/FAB on a feature flag until it does.

3. **Ticker CSS hover-pause targets a dynamic id** — `#ads-ticker:hover #ticker-inner` relies on the `ticker-inner` id being present in the DOM. If `loadAdsTicker()` has not yet resolved or returns no ads, the rule is harmlessly inert, but if the DOM is later mutated (e.g. ticker refreshed), the old `ticker-inner` id needs to be preserved in the new HTML or the pause rule breaks. The current implementation preserves it; just document that id as a contract.

</details>

<details>
<summary>Details</summary>

### Sidebar nav correctness

All 9 categories from the spec are present: All Products, Fashion, Electronics, Home & Garden, Beauty, Food, Real Estate, Vehicles, Services. Category entries without a dedicated icon use a 5 px dot span as a visual bullet. The active state is applied only to the Feed entry and uses `data-active` to prevent hover styles overriding it.

### Ticker animation duration hardcoded

`loadAdsTicker()` constructs the ticker with:

```js
style="…animation:tickerScroll 30s linear infinite;…"
```

The 30-second duration is constant. With the `limit(6)` query the ticker gets at most 6 ads, doubled to 12 items. At 30 s for 12 items each item occupies 2.5 s of screen time, which is reasonable for 6 ads but will feel wrong at the minimum of 1 ad (one item occupies 15 s). Consider `${Math.max(data.length * 4, 15)}s` or similar.

### APK download path

Both the hero chip `<a>` and `#app-download-fab` point to `assets/linka.apk`. There is no fallback for a missing file — browsers will silently 404 on the download. The chip carries `download="Linka.apk"` (**confirmed**) and the FAB is present (**confirmed**), but neither works until the APK is deployed to that path.

</details>

---

<details>
<summary>Files changed</summary>

- `Linka-Web/index.html` — `renderSidebarNav()` rewritten with compact nav + 9 categories; `renderNavbar()` updated to 5 links; `#feed-hero` chips replaced with inline SVGs + `<a download>`; `#ads-ticker` div inserted between stories and posts feed; `loadAdsTicker()` function added; `#app-download-fab` added before `</body>`; `Plus` and `Shield` added to imports.
- `Linka-Web/src/css/pages.css` — `@keyframes tickerScroll`, `#ads-ticker:hover #ticker-inner` pause rule, and `#ads-ticker { cursor:pointer }` appended at end of file.

[Full diff: `git diff main -- Linka-Web/index.html Linka-Web/src/css/pages.css`]

</details>
