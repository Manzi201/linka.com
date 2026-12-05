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

  // Remove existing bell if re-initialised
  document.getElementById('nav-bell-btn')?.remove();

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
    if (panel && !panel.contains(e.target) && e.target !== bellBtn && !bellBtn.contains(e.target)) {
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
