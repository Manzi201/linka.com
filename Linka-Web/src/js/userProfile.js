// ═══════════════════════════════════════════
// Linka — User Profile Modal
// openUserProfile(supabase, userId, currentUserId)
// ═══════════════════════════════════════════
import { avatarUrl, esc, timeAgo } from './utils.js';
import { MapPin } from './icons.js';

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
    <!-- Content -->
    <div style="padding:0 24px;max-height:300px;overflow-y:auto;">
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
  document.getElementById('up-stats').innerHTML      = '';
  document.getElementById('up-posts-grid').innerHTML =
    '<div style="grid-column:1/-1;padding:20px;text-align:center;color:var(--text-muted);">Loading…</div>';
  document.getElementById('up-products-grid').innerHTML = '';

  // Hide follow button while loading
  const followBtn = document.getElementById('up-follow-btn');
  const friendsLabel = document.getElementById('up-friends-label');
  if (followBtn) followBtn.style.display = 'none';
  if (friendsLabel) friendsLabel.style.display = 'none';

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
    profile.location ? `${MapPin} <span>${esc(profile.location)}</span>` : '';

  // Stats
  document.getElementById('up-stats').innerHTML = [
    { label: 'Posts',     value: posts?.length ?? 0 },
    { label: 'Followers', value: profile.followers_count ?? 0 },
    { label: 'Following', value: profile.following_count ?? 0 },
  ].map(s => `<div style="flex:1;text-align:center;">
    <div style="font-weight:900;font-size:18px;">${s.value}</div>
    <div style="font-size:11px;color:var(--text-muted);margin-top:2px;">${s.label}</div>
  </div>`).join('');

  // Follow button (only for other users)
  if (userId !== currentUserId) {
    if (followBtn) {
      followBtn.style.display = '';
      followBtn.textContent = isFollowing ? 'Unfollow' : 'Follow';
      followBtn.className = isFollowing ? 'btn btn-secondary btn-sm' : 'btn btn-primary btn-sm';
    }
    if (friendsLabel) {
      friendsLabel.style.display = isMutual ? '' : 'none';
    }
  }

  // Posts grid
  const postsGrid = document.getElementById('up-posts-grid');
  if (!posts?.length) {
    postsGrid.innerHTML = '<div style="grid-column:1/-1;padding:12px;text-align:center;color:var(--text-muted);font-size:12px;">No posts yet</div>';
  } else {
    postsGrid.innerHTML = posts.map(p => {
      const img = Array.isArray(p.media_urls) && p.media_urls.length ? p.media_urls[0] : null;
      return img
        ? `<div style="aspect-ratio:1;border-radius:8px;overflow:hidden;"><img src="${esc(img)}" style="width:100%;height:100%;object-fit:cover;" loading="lazy"></div>`
        : `<div style="aspect-ratio:1;border-radius:8px;background:var(--surface-2);display:flex;align-items:center;justify-content:center;font-size:11px;color:var(--text-muted);padding:4px;text-align:center;">${esc((p.content ?? '').slice(0, 40))}</div>`;
    }).join('');
  }

  // Products grid
  const productsGrid = document.getElementById('up-products-grid');
  if (!products?.length) {
    productsGrid.innerHTML = '<div style="grid-column:1/-1;padding:12px;text-align:center;color:var(--text-muted);font-size:12px;">No products</div>';
  } else {
    productsGrid.innerHTML = products.map(pr => {
      const img = Array.isArray(pr.images) && pr.images.length ? pr.images[0] : null;
      return `<div style="border-radius:10px;overflow:hidden;border:1px solid var(--border);">
        ${img ? `<img src="${esc(img)}" style="width:100%;height:80px;object-fit:cover;" loading="lazy">` : `<div style="height:80px;background:var(--surface-2);"></div>`}
        <div style="padding:6px 8px;"><div style="font-size:12px;font-weight:700;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(pr.name ?? pr.title ?? '')}</div><div style="font-size:11px;color:var(--linka-pink);">${Number(pr.price ?? 0).toLocaleString()} RWF</div></div>
      </div>`;
    }).join('');
  }
}

export async function toggleFollow(supabase, targetUserId, currentUserId, isFollowing) {
  const btn = document.getElementById('up-follow-btn');
  if (!isFollowing) {
    await supabase.from('follows').insert({ follower_id: currentUserId, following_id: targetUserId });
    await supabase.rpc('increment_follower_count', { target_id: targetUserId }).catch(() => {});
    await supabase.rpc('increment_following_count', { target_id: currentUserId }).catch(() => {});
    if (btn) { btn.textContent = 'Unfollow'; btn.className = 'btn btn-secondary btn-sm'; }
    if (window._upState) window._upState.isFollowing = true;
  } else {
    await supabase.from('follows').delete().eq('follower_id', currentUserId).eq('following_id', targetUserId);
    await supabase.rpc('decrement_follower_count', { target_id: targetUserId }).catch(() => {});
    await supabase.rpc('decrement_following_count', { target_id: currentUserId }).catch(() => {});
    if (btn) { btn.textContent = 'Follow'; btn.className = 'btn btn-primary btn-sm'; }
    if (window._upState) window._upState.isFollowing = false;
  }
}

// Global toggle follow handler (called by button in modal)
window._upToggleFollow = () => {
  const s = window._upState;
  if (!s) return;
  toggleFollow(s.supabase, s.userId, s.currentUserId, s.isFollowing);
};
