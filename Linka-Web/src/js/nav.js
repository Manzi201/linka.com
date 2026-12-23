// ═══════════════════════════════════════════════════════
// Linka — Shared Navbar + Footer renderer
// Import this in every page script
// ═══════════════════════════════════════════════════════
import { Home, ShoppingBag, Building2, MessageCircle, User,
         Sun, Moon, LogOut, Menu, X,
         Instagram, Twitter, Facebook, Download } from './icons.js';
import { avatarUrl, esc, toggleTheme, initTheme } from './utils.js';

/** Render the top navbar.
 * @param {string} activePage  'feed'|'marketplace'|'realestate'|'chat'|'profile'
 * @param {object} profile     Supabase profile row (may be null while loading)
 * @param {Function} signOutFn callback
 */
export function renderNavbar(activePage, profile, signOutFn) {
  const links = [
    { id: 'feed',        href: 'index.html',       icon: Home,           label: 'Feed'        },
    { id: 'marketplace', href: 'marketplace.html',  icon: ShoppingBag,    label: 'Marketplace' },
    { id: 'realestate',  href: 'realestate.html',   icon: Building2,      label: 'Real Estate' },
    { id: 'chat',        href: 'chat.html',          icon: MessageCircle,  label: 'Chat'        },
  ];

  const theme = document.documentElement.getAttribute('data-theme') || 'light';

  document.getElementById('navbar').innerHTML = `
  <div class="container">
    <a href="index.html" class="nav-logo" aria-label="Linka home">
      <img src="assets/logo.png" alt="" width="36" height="36" onerror="this.style.display='none'">
      <span>Linka</span>
    </a>

    <nav class="nav-links" aria-label="Main navigation">
      ${links.map(l => `
      <a href="${l.href}" class="nav-link${activePage === l.id ? ' active' : ''}" aria-current="${activePage === l.id ? 'page' : 'false'}">
        ${l.icon}<span>${l.label}</span>
      </a>`).join('')}
    </nav>

    <div class="nav-right">
      <button class="theme-toggle" id="theme-btn" onclick="window._navToggleTheme()" title="Toggle theme" aria-label="Toggle dark mode">
        ${theme === 'dark' ? Sun : Moon}
      </button>
      ${profile ? `
      <button class="nav-avatar-btn" onclick="location.href='profile.html'" aria-label="My profile">
        <img src="${avatarUrl(profile.profile_image, profile.username)}" alt="" width="28" height="28">
        <span>${esc(profile.username ?? 'Me')}</span>
      </button>` : ''}
      <button class="nav-sign-out" onclick="window._navSignOut()" title="Sign out" aria-label="Sign out">
        ${LogOut}
      </button>
    </div>

    <button class="nav-hamburger" id="nav-hamburger" aria-label="Open menu" aria-expanded="false" onclick="window._navToggleDrawer()">
      <span></span><span></span><span></span>
    </button>
  </div>

  <div class="nav-drawer" id="nav-drawer" aria-hidden="true">
    ${links.map(l => `
    <a href="${l.href}" class="nav-link${activePage === l.id ? ' active' : ''}">
      ${l.icon}<span>${l.label}</span>
    </a>`).join('')}
    <a href="profile.html" class="nav-link${activePage === 'profile' ? ' active' : ''}">
      ${User}<span>Profile</span>
    </a>
    <hr style="border:none;border-top:1px solid var(--border);margin:8px 0;">
    <button class="nav-link" style="text-align:left;width:100%;color:#EF4444;" onclick="window._navSignOut()">
      ${LogOut}<span>Sign Out</span>
    </button>
  </div>`;

  window._navSignOut = signOutFn;
  window._navToggleTheme = () => {
    const t = toggleTheme();
    const btn = document.getElementById('theme-btn');
    if (btn) btn.innerHTML = t === 'dark' ? Sun : Moon;
  };
  window._navToggleDrawer = () => {
    const btn = document.getElementById('nav-hamburger');
    const drawer = document.getElementById('nav-drawer');
    const open = drawer.classList.toggle('open');
    btn.classList.toggle('open', open);
    btn.setAttribute('aria-expanded', open);
    drawer.setAttribute('aria-hidden', !open);
  };
}

/** Render site footer into #site-footer */
export function renderFooter() {
  const el = document.getElementById('site-footer');
  if (!el) return;
  el.innerHTML = `
  <div class="container">
    <div class="footer-grid">
      <div class="footer-brand">
        <div class="footer-logo">
          <img src="assets/logo.png" alt="Linka" onerror="this.style.display='none'">
          <span>Linka</span>
        </div>
        <p class="footer-tagline">The Super App for Rwanda & Beyond.<br>Connect. Shop. Chat. Find your home.</p>
        <div class="footer-social">
          <a href="#" title="Instagram" aria-label="Instagram">${Instagram}</a>
          <a href="#" title="Twitter / X" aria-label="Twitter">${Twitter}</a>
          <a href="#" title="Facebook" aria-label="Facebook">${Facebook}</a>
        </div>
      </div>

      <div class="footer-col">
        <h4>Explore</h4>
        <div class="footer-links">
          <a href="index.html">Social Feed</a>
          <a href="marketplace.html">Marketplace</a>
          <a href="realestate.html">Real Estate</a>
          <a href="chat.html">Messages</a>
        </div>
      </div>

      <div class="footer-col">
        <h4>Account</h4>
        <div class="footer-links">
          <a href="profile.html">My Profile</a>
          <a href="profile.html">My Products</a>
          <a href="profile.html">My Orders</a>
          <a href="login.html">Sign In</a>
        </div>
      </div>

      <div class="footer-col">
        <h4>Get the App</h4>
        <div class="footer-app-badges">
          <a class="footer-app-badge" href="#">
            ${Download}
            <span><span style="font-size:10px;display:block;opacity:.6;font-weight:500;">Download on the</span>App Store</span>
          </a>
          <a class="footer-app-badge" href="#">
            ${Download}
            <span><span style="font-size:10px;display:block;opacity:.6;font-weight:500;">Get it on</span>Google Play</span>
          </a>
        </div>
      </div>
    </div>

    <div class="footer-bottom">
      <span class="footer-copy">© ${new Date().getFullYear()} Linkamarket. All rights reserved. · Rwanda</span>
      <div class="footer-bottom-links">
        <a href="privacy.html">Privacy Policy</a>
        <a href="terms.html">Terms of Service</a>
        <a href="about.html">About Us</a>
        <a href="contact.html">Contact Us</a>
      </div>
    </div>
  </div>`;
}
