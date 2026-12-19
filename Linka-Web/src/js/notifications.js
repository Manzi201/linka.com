// ═══════════════════════════════════════════════════════
// Linka — Notifications panel module
// Call initNotifications(supabase, userId) for logged-in users
// Call initNotificationsBell() for guests — shows sign-in prompt
// ═══════════════════════════════════════════════════════
import { avatarUrl, esc, timeAgo } from './utils.js';
import { Bell } from './icons.js';

function _mountBell() {
  let navRight = document.querySelector('.nav-right');
  const floating = !navRight;
  if (!navRight) {
    navRight = document.createElement('div');
    navRight.className = 'nav-right';
    navRight.style.cssText = 'position:fixed;top:16px;right:16px;z-index:1000;';
    document.body.appendChild(navRight);
  }

  const bellBtn = document.createElement('button');
  bellBtn.className = 'nav-bell';
  bellBtn.id = 'nav-bell-btn';
  bellBtn.setAttribute('aria-label', 'Notifications');
  bellBtn.setAttribute('title', 'Notifications');
  bellBtn.innerHTML = Bell;
  if (floating) bellBtn.style.cssText = 'width:40px;height:40px;border:1px solid rgba(255,255,255,.2);border-radius:10px;background:rgba(255,255,255,.1);color:#fff;cursor:pointer;';
  navRight.insertBefore(bellBtn, navRight.firstChild);

  let panel = document.getElementById('notif-panel');
  if (!panel) {
    panel = document.createElement('div');
    panel.id = 'notif-panel';
    document.body.appendChild(panel);
  }
  if (floating) {
    panel.style.cssText = 'position:fixed;top:64px;right:16px;width:min(360px,calc(100vw - 32px));max-height:calc(100dvh - 80px);overflow-y:auto;background:#fff;color:#172033;border:1px solid #dfe4ec;border-radius:14px;box-shadow:0 12px 40px rgba(0,0,0,.25);z-index:1000;display:none;flex-direction:column;font:14px/1.45 system-ui,sans-serif;';
    if (!document.getElementById('notif-floating-style')) {
      const style = document.createElement('style');
      style.id = 'notif-floating-style';
      style.textContent = '#notif-panel.open{display:flex}.notif-panel-header{display:flex;justify-content:space-between;align-items:center;padding:14px 16px;border-bottom:1px solid #e5e7eb;font-weight:800}.notif-mark-all{border:0;background:none;color:#db2777;font-weight:700;cursor:pointer}.notif-empty{padding:28px 16px;color:#64748b;text-align:center}.notif-item{display:flex;gap:10px;padding:12px 14px;border-bottom:1px solid #eef0f4;cursor:pointer}.notif-avatar{width:36px;height:36px;border-radius:50%;object-fit:cover}.notif-body{flex:1;min-width:0}.notif-title{font-weight:700}.notif-sub,.notif-time{font-size:12px;color:#64748b}';
      document.head.appendChild(style);
    }
  }
  return { bellBtn, panel, floating };
}

// Mount the bell for guests (no userId) — clicking shows sign-in prompt
export function initNotificationsBell() {
  if (document.getElementById('nav-bell-btn')) return;
  const { bellBtn, panel, floating } = _mountBell();

  bellBtn.addEventListener('click', (e) => {
    e.stopPropagation();
    const open = panel.classList.toggle('open');
    if (floating) panel.style.display = open ? 'flex' : 'none';
    if (open) {
      panel.innerHTML = `
        <div class="notif-panel-header">
          <span>Notifications</span>
        </div>
        <div class="notif-empty" style="text-align:center;padding:32px 20px;">
          <svg xmlns="http://www.w3.org/2000/svg" width="40" height="40" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" style="opacity:.3;margin:0 auto 12px;display:block;"><path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.73 21a2 2 0 0 1-3.46 0"/></svg>
          <div style="font-weight:800;margin-bottom:6px;">Sign in to see notifications</div>
          <a href="login.html" class="btn btn-primary btn-sm" style="margin-top:8px;">Sign In</a>
        </div>`;
    }
  });
  document.addEventListener('click', () => {
    panel.classList.remove('open');
    if (floating) panel.style.display = 'none';
  });
  panel.addEventListener('click', e => e.stopPropagation());
}

export async function initNotifications(supabase, userId) {
  if (document.getElementById('nav-bell-btn')) return;
  const { bellBtn, panel, floating } = _mountBell();

  bellBtn.addEventListener('click', (e) => {
    e.stopPropagation();
    const open = panel.classList.toggle('open');
    if (floating) panel.style.display = open ? 'flex' : 'none';
    if (open) _loadNotifications(supabase, userId);
  });
  document.addEventListener('click', () => {
    panel.classList.remove('open');
    if (floating) panel.style.display = 'none';
  });
  panel.addEventListener('click', e => e.stopPropagation());

  await _refreshBadge(supabase, userId);

  supabase.channel('notifs_' + userId)
    .on('postgres_changes', {
      event: 'INSERT', schema: 'public', table: 'notifications',
      filter: `user_id=eq.${userId}`,
    }, () => _refreshBadge(supabase, userId))
    .subscribe();
}

async function _refreshBadge(supabase, userId) {
  const { count } = await supabase
    .from('notifications')
    .select('id', { count: 'exact', head: true })
    .eq('user_id', userId)
    .eq('is_seen', false);
  _renderBadge(count ?? 0);
}

function _renderBadge(count) {
  const btn = document.getElementById('nav-bell-btn');
  if (!btn) return;
  btn.querySelector('.nav-bell-badge')?.remove();
  if (count > 0) {
    const b = document.createElement('span');
    b.className = 'nav-bell-badge';
    b.textContent = count > 99 ? '99+' : String(count);
    btn.appendChild(b);
  }
}

async function _loadNotifications(supabase, userId) {
  const panel = document.getElementById('notif-panel');
  panel.innerHTML = `
    <div class="notif-panel-header">
      <span>Notifications</span>
      <button class="notif-mark-all" id="notif-mark-all-btn">Mark all read</button>
    </div>
    <div class="notif-empty">Loading...</div>`;

  // Try fetching with actor join — fallback if FK alias fails
  let data;
  try {
    const res = await supabase
      .from('notifications')
      .select('*, actor:profiles!notifications_actor_id_fkey(username, profile_image)')
      .eq('user_id', userId)
      .order('created_at', { ascending: false })
      .limit(20);
    data = res.data;
  } catch {
    const res = await supabase
      .from('notifications')
      .select('*')
      .eq('user_id', userId)
      .order('created_at', { ascending: false })
      .limit(20);
    data = res.data;
  }

  if (!data?.length) {
    panel.innerHTML = `
      <div class="notif-panel-header">
        <span>Notifications</span>
        <button class="notif-mark-all" id="notif-mark-all-btn">Mark all read</button>
      </div>
      <div class="notif-empty">No notifications yet</div>`;
    return;
  }

  const items = data.map(n => {
    const actor = n.actor ?? {};
    return `
    <div class="notif-item ${n.is_seen ? '' : 'unseen'}" data-id="${esc(n.id)}">
      <img class="notif-avatar" src="${avatarUrl(actor.profile_image, actor.username)}" alt="">
      <div class="notif-body">
        <div class="notif-title">${esc(n.title ?? '')}</div>
        ${n.subtitle ? `<div class="notif-sub">${esc(n.subtitle)}</div>` : ''}
      </div>
      <div class="notif-time">${timeAgo(n.created_at)}</div>
    </div>`;
  }).join('');

  panel.innerHTML = `
    <div class="notif-panel-header">
      <span>Notifications</span>
      <button class="notif-mark-all" id="notif-mark-all-btn">Mark all read</button>
    </div>
    ${items}`;

  panel.querySelectorAll('.notif-item').forEach(el => {
    el.addEventListener('click', async () => {
      const id = el.dataset.id;
      el.classList.remove('unseen');
      await supabase.from('notifications').update({ is_seen: true }).eq('id', id);
      _refreshBadge(supabase, userId);
    });
  });

  document.getElementById('notif-mark-all-btn')?.addEventListener('click', async () => {
    await supabase.from('notifications')
      .update({ is_seen: true })
      .eq('user_id', userId)
      .eq('is_seen', false);
    panel.querySelectorAll('.notif-item').forEach(el => el.classList.remove('unseen'));
    _renderBadge(0);
  });
}
