// ═══════════════════════════════════════════════════════
// Linka — User Profile Modal
// openUserProfile(supabase, userId, currentUserId)
// ═══════════════════════════════════════════════════════
import { avatarUrl, esc, timeAgo } from './utils.js';
import { MapPin, Users, Heart, Package, CheckCircle } from './icons.js';

function _ensureModal() {
  if (document.getElementById('modal-user-profile')) return;
  const el = document.createElement('div');
  el.className = 'modal-backdrop';
  el.id = 'modal-user-profile';
  el.style.cssText = 'align-items:flex-start;padding-top:40px;overflow-y:auto;';
  el.innerHTML = `
  <div class="modal" id="up-modal-inner"
       style="max-width:600px;padding:0;overflow:hidden;position:relative;"
       onclick="event.stopPropagation()">
    <div id="up-banner" style="height:120px;background:linear-gradient(135deg,#FF7A00,#FF008A);position:relative;flex-shrink:0;">
      <button class="modal-close" id="up-close-btn"
              style="position:absolute;top:12px;right:12px;background:rgba(0,0,0,.35);color:#fff;border-radius:50%;">
        <svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24"
             fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
          <line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/>
        </svg>
      </button>
    </div>
    <div style="padding:0 24px;display:flex;align-items:flex-end;justify-content:space-between;margin-top:-36px;position:relative;z-index:1;">
      <img id="up-avatar" class="avatar avatar-xl"
           style="border:4px solid var(--surface);box-shadow:0 4px 16px rgba(0,0,0,.2);" src="" alt="">
      <div style="display:flex;gap:8px;padding-bottom:4px;">
        <span id="up-friends-badge"
              style="display:none;font-size:11px;font-weight:800;color:#10B981;
                     background:rgba(16,185,129,.1);border:1px solid rgba(16,185,129,.3);
                     padding:6px 12px;border-radius:999px;align-items:center;gap:4px;">
          ${CheckCircle} Friends
        </span>
        <button id="up-follow-btn" onclick="window._upToggleFollow()"
                class="btn btn-primary btn-sm"
                style="border-radius:999px;">Follow</button>
      </div>
    </div>
    <div style="padding:12px 24px 0;">
      <div id="up-name"     style="font-size:20px;font-weight:900;"></div>
      <div id="up-username" style="font-size:13px;color:var(--text-secondary);margin-top:2px;"></div>
      <div id="up-bio"      style="font-size:14px;color:var(--text-secondary);margin-top:8px;line-height:1.5;"></div>
      <div id="up-loc"      style="font-size:12px;color:var(--text-muted);margin-top:6px;display:none;align-items:center;gap:4px;"></div>
    </div>
    <div id="up-stats"
         style="display:flex;border-top:1px solid var(--border);border-bottom:1px solid var(--border);
                margin:16px 0;text-align:center;"></div>
    <div style="padding:0 24px 24px;">
      <div id="up-posts-label"
           style="font-size:13px;font-weight:800;color:var(--text-secondary);margin-bottom:10px;">Posts</div>
      <div id="up-posts-grid" style="columns:3;gap:4px;column-gap:4px;margin-bottom:20px;"></div>
      <div id="up-products-label"
           style="font-size:13px;font-weight:800;color:var(--text-secondary);margin-bottom:10px;"></div>
      <div id="up-products-grid"
           style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-bottom:4px;"></div>
    </div>
  </div>`;
  el.addEventListener('click', (e) => { if (e.target === el) el.classList.remove('open'); });
  document.getElementById('up-close-btn')?.addEventListener('click', () => el.classList.remove('open'));
  el.querySelector('#up-close-btn')?.addEventListener('click', () => el.classList.remove('open'));
  document.body.appendChild(el);
  // wire close after append
  document.getElementById('up-close-btn').addEventListener('click', () =>
    document.getElementById('modal-user-profile').classList.remove('open'));
}

export async function openUserProfile(supabase, userId, currentUserId) {
  _ensureModal();
  const modal = document.getElementById('modal-user-profile');
  modal.classList.add('open');

  // reset
  document.getElementById('up-name').textContent = 'Loading…';
  document.getElementById('up-username').textContent = '';
  document.getElementById('up-bio').textContent = '';
  document.getElementById('up-posts-grid').innerHTML =
    '<div style="color:var(--text-muted);font-size:13px;padding:12px 0;">Loading…</div>';
  document.getElementById('up-products-grid').innerHTML = '';
  document.getElementById('up-stats').innerHTML = '';

  if (userId === currentUserId) {
    window.location.href = 'profile.html';
    return;
  }

  const [
    { data: profile },
    { data: followRow },
    { data: reverseRow },
    { data: posts },
    { data: products },
  ] = await Promise.all([
    supabase.from('profiles').select('*').eq('id', userId).single(),
    supabase.from('follows').select('follower_id')
      .eq('follower_id', currentUserId).eq('following_id', userId).maybeSingle(),
    supabase.from('follows').select('follower_id')
      .eq('follower_id', userId).eq('following_id', currentUserId).maybeSingle(),
    supabase.from('posts').select('id,media_urls,content,created_at,likes')
      .eq('user_id', userId).order('created_at', { ascending: false }).limit(9),
    supabase.from('products').select('id,name,price,images')
      .eq('seller_id', userId).order('created_at', { ascending: false }).limit(6),
  ]);

  if (!profile) { modal.classList.remove('open'); return; }

  const isFollowing = !!followRow;
  const isMutual    = isFollowing && !!reverseRow;

  // Store for toggle
  window._upState = { supabase, userId, currentUserId, isFollowing, profile };

  // Render info
  document.getElementById('up-avatar').src           = avatarUrl(profile.profile_image, profile.username);
  document.getElementById('up-name').textContent     = profile.full_name ?? profile.username ?? 'User';
  document.getElementById('up-username').textContent = '@' + (profile.username ?? '');
  document.getElementById('up-bio').textContent      = profile.bio ?? '';
  if (profile.location) {
    const loc = document.getElementById('up-loc');
    loc.style.display = 'flex';
    loc.innerHTML = `${MapPin} ${esc(profile.location)}`;
  }

  // Banner accent
  if (profile.accent_color) {
    document.getElementById('up-banner').style.background =
      `linear-gradient(135deg, ${profile.accent_color}, #334155)`;
  }

  // Follow button
  _renderFollowBtn(isFollowing, isMutual);

  // Stats
  const stats = [
    { label: 'Posts',     value: posts?.length ?? 0 },
    { label: 'Followers', value: profile.followers_count ?? 0 },
    { label: 'Following', value: profile.following_count ?? 0 },
  ];
  document.getElementById('up-stats').innerHTML = stats.map((s, i) => `
  <div style="flex:1;padding:16px 0;${i > 0 ? 'border-left:1px solid var(--border);' : ''}">
    <div style="font-size:20px;font-weight:900;">${s.value}</div>
    <div style="font-size:11px;color:var(--text-muted);font-weight:600;margin-top:2px;">${s.label}</div>
  </div>`).join('');

  // Posts grid
  if (!posts?.length) {
    document.getElementById('up-posts-grid').innerHTML =
      '<div style="color:var(--text-muted);font-size:13px;padding:8px 0;">No posts yet</div>';
  } else {
    document.getElementById('up-posts-grid').innerHTML = posts.map(p => `
    <div style="break-inside:avoid;margin-bottom:4px;border-radius:8px;overflow:hidden;background:var(--surface-2);aspect-ratio:1/1;">
      ${p.media_urls?.[0]
        ? `<img src="${esc(p.media_urls[0])}" style="width:100%;height:100%;object-fit:cover;" loading="lazy">`
        : `<div style="padding:10px;font-size:11px;color:var(--text-secondary);height:100%;display:flex;align-items:center;">${esc(p.content?.slice(0,60) ?? '')}</div>`}
    </div>`).join('');
  }

  // Products grid
  if (products?.length) {
    document.getElementById('up-products-label').textContent = 'Products';
    document.getElementById('up-products-grid').innerHTML = products.map(p => `
    <a href="marketplace.html" style="display:block;text-decoration:none;">
      <div style="border-radius:12px;overflow:hidden;background:var(--surface-2);">
        <img src="${esc(p.images?.[0] ?? '')}" style="width:100%;aspect-ratio:1/1;object-fit:cover;"
             onerror="this.style.background='var(--surface-2)'" loading="lazy">
      </div>
      <div style="font-size:11px;font-weight:800;margin-top:4px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(p.name)}</div>
      <div style="font-size:11px;font-weight:900;color:var(--linka-pink);">${Number(p.price).toLocaleString()} RWF</div>
    </a>`).join('');
  }
}

function _renderFollowBtn(isFollowing, isMutual) {
  const btn = document.getElementById('up-follow-btn');
  const badge = document.getElementById('up-friends-badge');
  if (!btn) return;
  if (isMutual) {
    btn.textContent = 'Following';
    btn.style.background = 'var(--surface-2)';
    btn.style.color = 'var(--text-primary)';
    btn.style.boxShadow = 'none';
    badge.style.display = 'inline-flex';
  } else if (isFollowing) {
    btn.textContent = 'Following';
    btn.style.background = 'var(--surface-2)';
    btn.style.color = 'var(--text-primary)';
    btn.style.boxShadow = 'none';
    badge.style.display = 'none';
  } else {
    btn.textContent = 'Follow';
    btn.style.background = '';
    btn.style.color = '';
    btn.style.boxShadow = '';
    badge.style.display = 'none';
  }
}

window._upToggleFollow = async () => {
  const s = window._upState;
  if (!s) return;
  const { supabase, userId, currentUserId, isFollowing, profile } = s;
  const nowFollowing = !isFollowing;
  window._upState.isFollowing = nowFollowing;
  _renderFollowBtn(nowFollowing, nowFollowing && !!window._upState.reverseRow);

  if (isFollowing) {
    await supabase.from('follows').delete()
      .eq('follower_id', currentUserId).eq('following_id', userId);
    // decrement counts
    await supabase.rpc('decrement_followers', { uid: userId }).catch(() => {});
    await supabase.rpc('decrement_following', { uid: currentUserId }).catch(() => {});
  } else {
    await supabase.from('follows').insert({ follower_id: currentUserId, following_id: userId });
    // increment counts (best-effort)
    await supabase.from('profiles')
      .update({ followers_count: (profile.followers_count ?? 0) + 1 })
      .eq('id', userId).catch(() => {});
    await supabase.from('profiles')
      .update({ following_count: (profile.following_count ?? 0) + 1 })
      .eq('id', currentUserId).catch(() => {});
    // notify
    await supabase.from('notifications').insert({
      user_id: userId,
      actor_id: currentUserId,
      type: 'follow',
      title: 'New Follower',
      subtitle: 'started following you',
      is_seen: false,
    }).catch(() => {});
  }
};

/** Standalone follow/unfollow helper (exported for pages that need it directly) */
export async function toggleFollow(supabase, targetUserId, currentUserId, isCurrentlyFollowing) {
  if (isCurrentlyFollowing) {
    await supabase.from('follows').delete()
      .eq('follower_id', currentUserId).eq('following_id', targetUserId);
  } else {
    await supabase.from('follows').insert({ follower_id: currentUserId, following_id: targetUserId });
    await supabase.from('notifications').insert({
      user_id:  targetUserId,
      actor_id: currentUserId,
      type:     'follow',
      title:    'New Follower',
      subtitle: 'started following you',
      is_seen:  false,
    }).catch(() => {});
  }
  return !isCurrentlyFollowing;
}
