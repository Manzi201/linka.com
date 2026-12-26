// ═══════════════════════════════════════════
// Linka — Shared utilities
// ═══════════════════════════════════════════

/** Format RWF price */
export function fmtPrice(n) {
  return Number(n).toLocaleString('en-RW') + ' RWF';
}

const CLOUDINARY_CLOUD_NAME = 'jxltkos5';
const CLOUDINARY_UPLOAD_PRESET = 'linka_upload';

/** Upload an image or video directly to Cloudinary and return its public URL. */
export async function uploadToCloudinary(file, folder = 'linkamarket') {
  if (!(file instanceof Blob)) throw new Error('Invalid file.');
  const formData = new FormData();
  formData.append('file', file);
  formData.append('upload_preset', CLOUDINARY_UPLOAD_PRESET);
  formData.append('cloud_name', CLOUDINARY_CLOUD_NAME);
  formData.append('folder', folder);

  const response = await fetch(
    `https://api.cloudinary.com/v1_1/${CLOUDINARY_CLOUD_NAME}/auto/upload`,
    { method: 'POST', body: formData },
  );
  const data = await response.json();
  if (!response.ok || !data.secure_url) {
    throw new Error(data.error?.message || 'Could not upload file.');
  }

  if (file.type.startsWith('image/') && data.secure_url.includes('/upload/')) {
    return data.secure_url.replace('/upload/', '/upload/f_auto,q_auto,w_1600/');
  }
  return data.secure_url;
}

/** Time ago (simple) */
export function timeAgo(dateStr) {
  if (!dateStr) return '';
  const diff = Date.now() - new Date(dateStr).getTime();
  if (isNaN(diff) || diff < 0) return '';
  const locale = document.documentElement.lang === 'fr' ? 'fr-FR'
    : document.documentElement.lang === 'rw' ? 'rw-RW'
      : 'en-US';
  const s = Math.floor(diff / 1000);
  if (locale === 'rw-RW') {
    if (s < 60) return 'ubu';
    const m = Math.floor(s / 60);
    if (m < 60) return `iminota ${m}`;
    const h = Math.floor(m / 60);
    if (h < 24) return `amasaha ${h}`;
    const d = Math.floor(h / 24);
    if (d < 7) return `iminsi ${d}`;
    return new Date(dateStr).toLocaleDateString(locale);
  }
  if (locale === 'fr-FR') {
    if (s < 60) return 'à l'instant';
    const m = Math.floor(s / 60);
    if (m < 60) return `il y a ${m} min`;
    const h = Math.floor(m / 60);
    if (h < 24) return `il y a ${h} h`;
    const d = Math.floor(h / 24);
    if (d < 7) return `il y a ${d} j`;
    return new Date(dateStr).toLocaleDateString(locale);
  }
  if (s < 60) return 'just now';
  const m = Math.floor(s / 60);
  if (m < 60) return `${m}m ago`;
  const h = Math.floor(m / 60);
  if (h < 24) return `${h}h ago`;
  const d = Math.floor(h / 24);
  if (d < 7) return `${d}d ago`;
  return new Date(dateStr).toLocaleDateString();
}

/** Show toast notification */
export function toast(message, type = 'info') {
  let container = document.getElementById('toast-container');
  if (!container) {
    container = document.createElement('div');
    container.id = 'toast-container';
    document.body.appendChild(container);
  }
  const el = document.createElement('div');
  el.className = `toast toast-${type}`;
  const icons = {
    success: `<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#10B981" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M22 11.08V12a10 10 0 1 1-5.93-9.14"/><polyline points="22 4 12 14.01 9 11.01"/></svg>`,
    error:   `<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#EF4444" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><line x1="15" y1="9" x2="9" y2="15"/><line x1="9" y1="9" x2="15" y2="15"/></svg>`,
    info:    `<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#3B82F6" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/></svg>`,
  };
  el.innerHTML = `<span>${icons[type] ?? icons.info}</span><span>${message}</span>`;
  container.appendChild(el);
  setTimeout(() => { el.style.opacity = '0'; el.style.transform = 'translateY(8px)'; el.style.transition = '0.3s'; setTimeout(() => el.remove(), 300); }, 3500);
}

/** Build WhatsApp deep link */
export function whatsappLink(phone, message) {
  let raw = phone.replace(/\D/g, '');
  if (raw.startsWith('0')) raw = '250' + raw.slice(1);
  else if (!raw.startsWith('250')) raw = '250' + raw;
  return `https://wa.me/${raw}?text=${encodeURIComponent(message)}`;
}

/** Use Linka image routes in WhatsApp messages instead of exposing storage URLs. */
export function whatsappImageUrl(imageUrl, type) {
  if (typeof imageUrl !== 'string' || !imageUrl) return '';

  const storagePrefix = 'https://xspvldealkcmxxmsomil.supabase.co/storage/v1/object/public/';
  if (!imageUrl.startsWith(storagePrefix)) return imageUrl;

  const suffixIndex = imageUrl.search(/[?#]/);
  const storagePath = imageUrl.slice(
    storagePrefix.length,
    suffixIndex === -1 ? undefined : suffixIndex,
  );
  const suffix = suffixIndex === -1 ? '' : imageUrl.slice(suffixIndex);
  let linkaPath = '';

  if (type === 'product' && storagePath.startsWith('ads/products/')) {
    linkaPath = `product/image/${storagePath.slice('ads/products/'.length)}`;
  } else if (type === 'service' && storagePath.startsWith('ads/') && storagePath.includes('/services/')) {
    linkaPath = `service/image/${storagePath.slice('ads/'.length)}`;
  } else if (type === 'property' && storagePath.startsWith('ads/houses/')) {
    linkaPath = `property/image/${storagePath.slice('ads/'.length)}`;
  } else {
    return imageUrl;
  }

  return `https://linkamarket.store/${linkaPath}${suffix}`;
}

/** Detect MTN / Airtel from Rwanda phone */
export function detectProvider(phone) {
  const digits = phone.replace(/\D/g, '');
  const local = digits.startsWith('250') ? digits.slice(3) : digits.startsWith('0') ? digits.slice(1) : digits;
  if (local.startsWith('78') || local.startsWith('79')) return 'MTN';
  if (local.startsWith('72') || local.startsWith('73')) return 'AIRTEL';
  return null;
}

/** Avatar fallback */
export function avatarUrl(url, name = '?') {
  return url && url.startsWith('http') ? url : `https://ui-avatars.com/api/?name=${encodeURIComponent(name)}&background=1E293B&color=fff&bold=true&size=96`;
}

/** Safe escape HTML */
export function esc(str) {
  return String(str ?? '').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}

/** Theme toggle helper */
export function initTheme() {
  const saved = localStorage.getItem('linka-theme') || 'light';
  document.documentElement.setAttribute('data-theme', saved);
  return saved;
}
export function toggleTheme() {
  const current = document.documentElement.getAttribute('data-theme') || 'light';
  const next = current === 'dark' ? 'light' : 'dark';
  document.documentElement.setAttribute('data-theme', next);
  localStorage.setItem('linka-theme', next);
  return next;
}

/** Guard: redirect to login if not authenticated */
export async function requireAuth(supabase) {
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) {
    // small delay so the redirect doesn't race with module loading
    setTimeout(() => { window.location.href = '/login.html'; }, 100);
    throw new Error('redirect');
  }
  return user;
}

/** Soft auth: returns user or null — no redirect */
export async function getOptionalUser(supabase) {
  const { data: { user } } = await supabase.auth.getUser();
  return user; // null if not logged in — no redirect
}

/** Debounce */
export function debounce(fn, ms = 300) {
  let t;
  return (...args) => { clearTimeout(t); t = setTimeout(() => fn(...args), ms); };
}
