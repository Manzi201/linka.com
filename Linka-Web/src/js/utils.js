// ═══════════════════════════════════════════
// Linka — Shared utilities
// ═══════════════════════════════════════════

/** Format RWF price */
export function fmtPrice(n) {
  return Number(n).toLocaleString('en-RW') + ' RWF';
}

/** Time ago (simple) */
export function timeAgo(dateStr) {
  const diff = Date.now() - new Date(dateStr).getTime();
  const s = Math.floor(diff / 1000);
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
  const icons = { success: '✅', error: '❌', info: 'ℹ️' };
  el.innerHTML = `<span>${icons[type] ?? 'ℹ️'}</span><span>${message}</span>`;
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
    window.location.href = '/login.html';
    return null;
  }
  return user;
}

/** Debounce */
export function debounce(fn, ms = 300) {
  let t;
  return (...args) => { clearTimeout(t); t = setTimeout(() => fn(...args), ms); };
}
