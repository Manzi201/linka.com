# Implementation Plan — Web Chat Messaging, Home Ads, Friends Sidebar

## Project context
- **Stack**: Vanilla HTML + CSS + JS ES modules, no build step. Supabase JS v2 via jsdelivr ESM CDN.
- **Web root**: `e:\Project\Linka\Linka-Web` (repo root `e:\Project\Linka`, branch `master`). Linka-App (Flutter) is reference only — DO NOT MODIFY.
- **Schema facts (from Flutter app, authoritative)**:
  - `messages`: `id, sender_id, receiver_id, conversation_id, text (AES-encrypted by app), message (encrypted), media_url, media_type, file_name, reply_to, reply_text, is_seen BOOL, timestamp TIMESTAMPTZ, is_deleted BOOL` — there is **no `created_at`**; the current chat.html orders by `created_at`, which is a bug (silent empty/broken list).
  - `conversation_id` format: `[uid1, uid2].sort().join('_')` (confirmed in `Linka-App/lib/features/chat/data/chat_repository.dart`, `_getConversationId`).
  - Flutter `sendMessage` inserts: `id (uuid), sender_id, receiver_id, conversation_id, message (encrypted), text (encrypted), media_url, media_type, file_name, reply_to, reply_text, is_seen: false`. Web sends **plain** text (web cannot decrypt; app-encrypted text is rendered as `🔒 Message`).
  - `ads`: `id, title, image_url, target_url, type, is_active, start_date, end_date, budget`.
  - `profiles`: `id, username, profile_image, is_verified` (+ `full_name`, `role`).
  - `follows`: `follower_id, following_id`. Mutual follow = friend.
- **Existing exports**: `src/js/supabase.js` → `supabase, getProfile, signOut, getCurrentUser, onAuthChange`; `src/js/utils.js` → `fmtPrice, timeAgo, toast, whatsappLink, detectProvider, avatarUrl, esc, initTheme, toggleTheme, requireAuth, debounce`; `src/js/icons.js` → many (incl. `MessageCircle, Users, Lock`); `src/js/notifications.js` → `initNotifications`.
- **Key existing code**: chat.html has a single ad-slot (`#chat-ad-slot`) with correct active-window logic — keep it, wrapped in try/catch. `pages.css` already has `.chat-layout/.chat-item/.chat-bubble/.bubble-out/.bubble-in/.chat-input-row`.

---

- [ ] 1. Add shared CSS: `.ads-card` and `.chat-item-badge` to `src/css/pages.css`.
      Append after the `/* ── Chat ── */` block. `.ads-card { background: var(--surface); border: 1px solid var(--border); border-radius: 16px; overflow: hidden; cursor: pointer; transition: transform .2s var(--ease), box-shadow .2s var(--ease); margin-bottom: 12px; }`, `.ads-card:hover { transform: translateY(-2px); box-shadow: var(--shadow-md); }`, `.ads-card img { width: 100%; height: 120px; object-fit: cover; display: block; }`, `.ads-card-info { padding: 10px 12px; }`, `.ads-card-title { font-size: 13px; font-weight: 800; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }`, `.ads-card-badge { display:inline-block; margin-top:4px; font-size:10px; font-weight:700; color: var(--text-muted); text-transform:uppercase; letter-spacing:.5px; }`.
      Unread pill: `.chat-item-badge { flex-shrink:0; background: var(--gradient-primary); color:#fff; font-size:11px; font-weight:800; min-width:20px; height:20px; border-radius:10px; display:flex; align-items:center; justify-content:center; padding:0 6px; margin-left:6px; }`.
      Files: `Linka-Web/src/css/pages.css`
      Verify: `node --check`-style syntax not applicable to CSS; run the inline-script check from item 3 plus visual: no page loses existing styling (cards unaffected).

- [ ] 2. Rework `loadConversations()` in `chat.html` — two-step fetch, no FK join, correct `timestamp` column.
      Replace the current join-based fetch (which also wrongly orders by `created_at`):
      a) `const { data: msgs } = await supabase.from('messages').select('id,sender_id,receiver_id,conversation_id,text,media_url,is_seen,timestamp').or(\`sender_id.eq.${user.id},receiver_id.eq.${user.id}\`).order('timestamp', { ascending: false }).limit(300);` inside try/catch.
      b) Build `Map<partnerId, lastMsg>` (first occurrence = latest). Collect unique partner ids.
      c) `const { data: profiles } = await supabase.from('profiles').select('id,username,profile_image').in('id', partnerIds);` inside its own try/catch (fallback: username = id.slice(0,8)).
      d) Unread counts: one extra fetch `messages` `.select('sender_id').eq('receiver_id', user.id).eq('is_seen', false).limit(500)`; count per sender; store `unread` per conversation.
      e) `renderConvos` shows: avatar, username, preview = `media_url ? '📎 Media' : (looksEncrypted(text) ? '🔒 Message' : esc(text))`, `timeAgo(lastMsg.timestamp)`, and unread badge element when count > 0. `looksEncrypted(t)` = `/^[A-Za-z0-9+\/=\s]{24,}$/.test(t)`.
      f) Empty-list and error states replace the spinner (never leave the spinner spinning).
      Files: `Linka-Web/chat.html`
      Verify: extract the module script to a temp `.mjs` and `node --check` it (command in item 6). With test data, conversations render with last-message previews and unread badges.

- [ ] 3. Rework thread view + send + realtime in `chat.html`.
      a) `conversationId(uid1, uid2) = [uid1, uid2].sort().join('_')`.
      b) `loadMessages(partnerId)`: `supabase.from('messages').select('*').eq('conversation_id', conversationId(user.id, partnerId)).order('timestamp', { ascending: true }).limit(200)` in try/catch. Sent (sender_id === user.id) = `.bubble-out` (gradient, right); received = `.bubble-in` (surface-2, left). If `media_url` render `<img>` (image types) or a file link (use `media_type`/`file_name`); text body: `looksEncrypted(msg.text) ? '🔒 Message' : esc(msg.text)`. `div.title = new Date(msg.timestamp).toLocaleTimeString()`.
      c) Mark seen on open: `supabase.from('messages').update({ is_seen: true }).eq('receiver_id', user.id).eq('sender_id', partnerId).eq('is_seen', false)` then clear that conversation's badge.
      d) `sendMsg()`: insert `{ conversation_id: conversationId(user.id, activeConvoId), sender_id: user.id, receiver_id: activeConvoId, text (plain), is_seen: false, timestamp: new Date().toISOString() }`; on success append bubble + refresh conversation list ordering; on error `toast`.
      e) Realtime: single channel `chat_inbox_<uid>` with `.on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'messages', filter: \`receiver_id=eq.${user.id}\` })` → if sender === activeConvoId append + mark seen, else bump badge and re-run `loadConversations()`. Replace the current per-thread subscription; unsubscribe on back navigation.
      f) `?to=<uid>` support: on init, if `URLSearchParams` has `to`, call `getProfile(to)` and `openConvo(to, profile.username, profile.profile_image)` (wrapped in try/catch).
      Files: `Linka-Web/chat.html`
      Verify: temp `.mjs` + `node --check` passes; opening `chat.html?to=<a-uid>` opens the thread with that user; sending a message inserts a row with the right `conversation_id` (verifiable via Supabase REST: `GET /rest/v1/messages?conversation_id=eq.<cid>`).

- [ ] 4. Keep the chat ad slot single and safe.
      `#chat-ad-slot` already exists once with active-window logic (`is_active=true, start_date<=today, end_date>=today`); ensure it stays exactly one call (`loadChatAd()`), stays wrapped in try/catch, uses `.maybeSingle()` and renders nothing when no ad. No duplicate definitions.
      Files: `Linka-Web/chat.html`
      Verify: only one `loadChatAd` definition and one `#chat-ad-slot` occurrence; page renders even when the ads fetch fails.

- [ ] 5. `index.html` — home ads in the right sidebar.
      a) HTML: after the Trending Products card `</div>`, add `<div id="home-ads"></div>` inside `aside.feed-right-col`.
      b) JS `loadHomeAds()`: try/catch; fetch `supabase.from('ads').select('id,title,image_url,target_url').eq('is_active', true).lte('start_date', today).gte('end_date', today).order('start_date', { ascending: false }).limit(2)`; for each render:
      ```html
      <div class="ads-card" onclick="window.open('${esc(ad.target_url ?? '#')}', '_blank')">
        <img src="${esc(ad.image_url ?? '')}" alt="" loading="lazy" onerror="this.style.display='none'">
        <div class="ads-card-info">
          <div class="ads-card-title">${esc(ad.title ?? '')}</div>
          <span class="ads-card-badge">Sponsored</span>
        </div>
      </div>
      ```
      If no ads → leave `#home-ads` empty (no empty card). Call `loadHomeAds()` inside the init try block.
      Files: `Linka-Web/index.html`
      Verify: temp `.mjs` + `node --check` passes; with an active ad row in `ads`, two compact sponsored cards appear under Trending Products; without ads, no empty card and no layout break.

- [ ] 6. `index.html` — Friends section in the left sidebar + resilient loaders.
      a) HTML: inside `aside.feed-left-col`, after `<div id="sidebar-nav">`, add:
      ```html
      <div class="card" style="padding:20px;margin-top:16px;">
        <h3 style="font-size:14px;font-weight:900;margin-bottom:12px;">Friends</h3>
        <div id="friends-list" style="display:flex;flex-direction:column;gap:12px;"><div class="skeleton" style="height:40px;"></div></div>
      </div>
      ```
      b) `loadFriends()`: try/catch. Fetch `follows` `.select('following_id').eq('follower_id', user.id)` → set A; fetch `follows` `.select('follower_id').eq('following_id', user.id)` → set B; `friends = [...A ∩ B]`. If empty → `#friends-list` = `<p style="font-size:13px;color:var(--text-muted);">Find people on the Feed to follow</p>`. Else fetch `profiles` `.select('id,username,profile_image').in('id', ids).limit(5)` and render rows: avatar (`avatarUrl`), username (`esc`), Message button `<a class="btn btn-secondary btn-sm" href="chat.html?to=${esc(p.id)}">Message</a>` (or icon button with `MessageCircle`).
      c) Isolate loader failures: wrap each of `loadStories/loadPosts/loadSuggested/loadTrending/loadFriends/loadHomeAds` call sites so one throwing fetch cannot abort the rest (e.g. `loadSuggested().catch(e => console.warn(e))` plus internal try/catch); `renderFooter()` runs unconditionally.
      Files: `Linka-Web/index.html`
      Verify: temp `.mjs` + `node --check`; with mutual follows in `follows`, up to 5 friends render and the Message button opens `chat.html?to=<uid>` in the thread; with none, the fallback text shows; killing any single table fetch never leaves the page stuck on skeletons/spinners.

- [ ] 7. Final cross-page verification.
      Extract each page's inline module script and `node --check` all of them:
      ```powershell
      node -e "const fs=require('fs');for(const f of ['index.html','chat.html','marketplace.html','profile.html','realestate.html']){const s=fs.readFileSync('Linka-Web/'+f,'utf8').match(/<script type=\"module\">([\s\S]*?)<\/script>/);if(s){fs.writeFileSync('_chk_'+f.split('.')[0]+'.mjs',s[1]);console.log(f,'extracted')}}" 
      node --check _chk_index.mjs; node --check _chk_chat.mjs; ...
      ```
      Then smoke-test Supabase REST reachability with the anon key (in `Linka-Web/src/js/supabase.js`): `GET https://xspvldealkcmxxmsomil.supabase.co/rest/v1/ads?select=id&is_active=eq.true` returns JSON, and the same for `/rest/v1/messages?select=id&conversation_id=eq.<test-cid>`.
      Files: —
      Verify: all module scripts parse; index, chat, marketplace pages are not stuck loading (no eternal spinner) even when a fetch fails.
