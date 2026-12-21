// ═══════════════════════════════════════════════════════
// Linka — Notifications panel module
// Call initNotifications(supabase, userId) for logged-in users
// Call initNotificationsBell() for guests — shows sign-in prompt
// ═══════════════════════════════════════════════════════
import { avatarUrl, esc, timeAgo, toast } from './utils.js';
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
      style.textContent = `
        #notif-panel.open{display:flex}
        .notif-panel-header{display:flex;justify-content:space-between;align-items:center;gap:10px;padding:14px 16px;border-bottom:1px solid #e5e7eb;font-weight:800}
        .notif-header-actions{display:flex;align-items:center;gap:8px}
        .notif-mark-all,.notif-delete-all,.notif-detail-back{border:0;background:none;font-size:12px;font-weight:700;cursor:pointer}
        .notif-mark-all{color:#db2777}.notif-delete-all{color:#dc2626}.notif-detail-back{color:#475569}
        .notif-empty{padding:28px 16px;color:#64748b;text-align:center}
        .notif-item{display:flex;gap:10px;padding:12px 14px;border-bottom:1px solid #eef0f4;cursor:pointer}
        .notif-avatar{width:36px;height:36px;border-radius:50%;object-fit:cover}
        .notif-body{flex:1;min-width:0}.notif-title{font-weight:700}.notif-sub,.notif-time{font-size:12px;color:#64748b}
        .notif-detail{padding:16px}.notif-detail-heading{display:flex;align-items:center;gap:10px;margin-bottom:12px}
        .notif-order-detail{margin-top:16px;padding:14px;border:1px solid #e5e7eb;border-radius:12px}
        .notif-order-row{display:flex;justify-content:space-between;gap:14px;padding:7px 0;border-bottom:1px solid #eef0f4}
        .notif-order-row:last-child{border-bottom:0}.notif-order-label{color:#64748b}.notif-order-value{text-align:right;font-weight:600;overflow-wrap:anywhere}
      `;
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
  const { count, error } = await supabase
    .from('notifications')
    .select('id', { count: 'exact', head: true })
    .eq('user_id', userId)
    .eq('is_seen', false);
  if (error) {
    console.error('Could not refresh notification badge:', error.message);
    return;
  }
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
  panel.innerHTML = `${_listHeader()}<div class="notif-empty">Loading...</div>`;

  let { data, error } = await supabase
    .from('notifications')
    .select('*, actor:profiles!notifications_actor_id_fkey(username, profile_image)')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
    .limit(20);

  if (error) {
    const fallback = await supabase
      .from('notifications')
      .select('*')
      .eq('user_id', userId)
      .order('created_at', { ascending: false })
      .limit(20);
    data = fallback.data;
    error = fallback.error;
  }

  if (error) {
    console.error('Could not load notifications:', error.message);
    panel.innerHTML = `${_listHeader()}<div class="notif-empty">Could not load notifications. Please try again.</div>`;
    _bindListActions(supabase, userId, panel, []);
    return;
  }

  if (!data?.length) {
    panel.innerHTML = `${_listHeader(true)}<div class="notif-empty">No notifications yet</div>`;
    _bindListActions(supabase, userId, panel, []);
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

  panel.innerHTML = `${_listHeader()}${items}`;

  panel.querySelectorAll('.notif-item').forEach(el => {
    el.addEventListener('click', async () => {
      const notification = data.find(item => item.id === el.dataset.id);
      if (notification) await _openNotification(supabase, userId, notification);
    });
  });

  _bindListActions(supabase, userId, panel, data);
}

function _listHeader(disabled = false) {
  return `
    <div class="notif-panel-header">
      <span>Notifications</span>
      <div class="notif-header-actions">
        <button class="notif-mark-all" id="notif-mark-all-btn"${disabled ? ' disabled' : ''}>Mark all read</button>
        <button class="notif-delete-all" id="notif-delete-all-btn"${disabled ? ' disabled' : ''}>Delete all</button>
      </div>
    </div>`;
}

function _bindListActions(supabase, userId, panel, notifications) {
  panel.querySelector('#notif-mark-all-btn')?.addEventListener('click', async () => {
    const { error } = await supabase.from('notifications')
      .update({ is_seen: true })
      .eq('user_id', userId)
      .eq('is_seen', false);
    if (error) {
      console.error('Could not mark notifications as read:', error.message);
      toast('Could not mark notifications as read.', 'error');
      return;
    }
    notifications.forEach(notification => { notification.is_seen = true; });
    panel.querySelectorAll('.notif-item').forEach(el => el.classList.remove('unseen'));
    _renderBadge(0);
  });

  panel.querySelector('#notif-delete-all-btn')?.addEventListener('click', async () => {
    if (!window.confirm('Delete all your notifications?')) return;
    const { error } = await supabase.from('notifications').delete().eq('user_id', userId);
    if (error) {
      console.error('Could not delete notifications:', error.message);
      toast('Could not delete notifications.', 'error');
      return;
    }
    _renderBadge(0);
    toast('All notifications deleted.', 'success');
    await _loadNotifications(supabase, userId);
  });
}

function _isOrderNotification(notification) {
  return Boolean(notification.reference_id)
    && (notification.type === 'order_status' || /order/i.test(notification.title ?? ''));
}

async function _openNotification(supabase, userId, notification) {
  const panel = document.getElementById('notif-panel');
  panel.dataset.notificationId = String(notification.id);
  panel.innerHTML = `
    <div class="notif-panel-header">
      <button class="notif-detail-back" id="notif-detail-back-btn">← Back</button>
      <span>Notification</span>
    </div>
    <div class="notif-empty">Loading details...</div>`;
  panel.querySelector('#notif-detail-back-btn')?.addEventListener('click', () => {
    delete panel.dataset.notificationId;
    _loadNotifications(supabase, userId);
  });

  if (!notification.is_seen) {
    const { error } = await supabase.from('notifications')
      .update({ is_seen: true })
      .eq('id', notification.id)
      .eq('user_id', userId);
    if (error) {
      console.error('Could not mark notification as read:', error.message);
      toast('Could not mark notification as read.', 'error');
    } else {
      notification.is_seen = true;
      await _refreshBadge(supabase, userId);
    }
  }

  let order = null;
  let orderError = null;
  if (_isOrderNotification(notification)) {
    const result = await supabase.from('orders')
      .select('*, products(name, images, price)')
      .eq('id', notification.reference_id)
      .maybeSingle();
    order = result.data;
    orderError = result.error;
  }

  if (orderError) {
    console.error('Could not load notification order:', orderError.message);
    toast('Could not load order details.', 'error');
  }
  if (panel.dataset.notificationId !== String(notification.id)) return;
  _renderNotificationDetail(panel, notification, order, orderError);
  panel.querySelector('#notif-detail-back-btn')?.addEventListener('click', () => {
    delete panel.dataset.notificationId;
    _loadNotifications(supabase, userId);
  });
}

function _renderNotificationDetail(panel, notification, order, orderError) {
  const actor = notification.actor ?? {};
  const orderDetail = _isOrderNotification(notification)
    ? orderError
      ? '<div class="notif-order-detail">Order details could not be loaded.</div>'
      : order
        ? _orderDetailsMarkup(order)
        : '<div class="notif-order-detail">This order is unavailable to your account.</div>'
    : '';

  panel.innerHTML = `
    <div class="notif-panel-header">
      <button class="notif-detail-back" id="notif-detail-back-btn">← Back</button>
      <span>Notification</span>
    </div>
    <div class="notif-detail">
      <div class="notif-detail-heading">
        <img class="notif-avatar" src="${avatarUrl(actor.profile_image, actor.username ?? '?')}" alt="">
        <div>
          <div class="notif-title">${esc(notification.title ?? '')}</div>
          <div class="notif-time">${esc(actor.username ? `@${actor.username} · ` : '')}${timeAgo(notification.created_at)}</div>
        </div>
      </div>
      ${notification.subtitle ? `<div class="notif-detail-message">${esc(notification.subtitle)}</div>` : ''}
      ${orderDetail}
    </div>`;
}

function _orderDetailsMarkup(order) {
  const product = order.products?.name ?? 'Product';
  const fields = [
    ['Quantity', order.quantity],
    ['Size', order.size ?? order.selected_size],
    ['Total', order.total_price != null && Number.isFinite(Number(order.total_price)) ? `${Number(order.total_price).toLocaleString()} RWF` : null],
    ['Status', order.status],
    ['Buyer', order.buyer_name],
    ['Phone', order.buyer_phone],
    ['Delivery', order.delivery_option ?? order.delivery_choice],
    ['Address', order.delivery_address ?? order.buyer_address],
    ['Note', order.note ?? order.notes],
  ].filter(([, value]) => value !== null && value !== undefined && value !== '');
  const image = order.selected_image || order.products?.images?.[0];
  return `
    <div class="notif-order-detail">
      <div class="notif-detail-heading">
        ${image ? `<img class="notif-avatar" src="${esc(image)}" alt="">` : ''}
        <div class="notif-title">${esc(product)}</div>
      </div>
      ${fields.map(([label, value]) => `
        <div class="notif-order-row">
          <span class="notif-order-label">${esc(label)}</span>
          <span class="notif-order-value">${esc(value)}</span>
        </div>`).join('')}
    </div>`;
}
