// ═══════════════════════════════════════════════════════
// Linka — Notifications panel module
// Call initNotifications(supabase, userId) for logged-in users
// Call initNotificationsBell() for guests — shows sign-in prompt
// ═══════════════════════════════════════════════════════
import { avatarUrl, esc, timeAgo } from './utils.js';
import { Bell } from './icons.js';

// Mount the bell for guests (no userId) — clicking shows sign-in prompt
export function initNotificationsBell() {
  const navRight = document.querySelector('.nav-right');
  if (!navRight || document.getElementById('nav-bell-btn')) return;

  const bellBtn = document.createElement('button');
  bellBtn.className = 'nav-bell';
  bellBtn.id = 'nav-bell-btn';
  bellBtn.setAttribute('aria-label', 'Notifications');
  bellBtn.setAttribute('title', 'Notifications');
  bellBtn.innerHTML = Bell;
  navRight.insertBefore(bellBtn, navRight.firstChild);

  if (!document.getElementById('notif-panel')) {
    const panel = document.createElement('div');
    panel.id = 'notif-panel';
    document.body.appendChild(panel);
  }

  bellBtn.addEventListener('click', (e) => {
    e.stopPropagation();
    const panel = document.getElementById('notif-panel');
    const open = panel.classList.toggle('open');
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
    document.getElementById('notif-panel')?.classList.remove('open');
  });
  document.getElementById('notif-panel')?.addEventListener('click', e => e.stopPropagation());
}

export async function initNotifications(supabase, userId) {
  // 1. Inject bell into .nav-right
  const navRight = document.querySelector('.nav-right');
  if (!navRight || document.getElementById('nav-bell-btn')) return; // already mounted

  const bellBtn = document.createElement('button');
  bellBtn.className = 'nav-bell';
  bellBtn.id = 'nav-bell-btn';
  bellBtn.setAttribute('aria-label', 'Notifications');
  bellBtn.setAttribute('title', 'Notifications');
  bellBtn.innerHTML = Bell;
  navRight.insertBefore(bellBtn, navRight.firstChild);

  // 2. Inject panel into body
  if (!document.getElementById('notif-panel')) {
    const panel = document.createElement('div');
    panel.id = 'notif-panel';
    document.body.appendChild(panel);
  }

  // 3. Toggle
  bellBtn.addEventListener('click', (e) => {
    e.stopPropagation();
    const panel = document.getElementById('notif-panel');
    const open = panel.classList.toggle('open');
    if (open) _loadNotifications(supabase, userId);
  });
  document.addEventListener('click', () => {
    document.getElementById('notif-panel')?.classList.remove('open');
  });
  document.getElementById('notif-panel')?.addEventListener('click', e => e.stopPropagation());

  // 4. Badge count
  await _refreshBadge(supabase, userId);

  // 5. Realtime — new notification → update badge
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
