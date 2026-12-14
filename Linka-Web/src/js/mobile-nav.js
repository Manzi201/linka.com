// ═══════════════════════════════════════════════════════
// Linka — Mobile Bottom Navigation Bar
// activePage: 'feed' | 'marketplace' | 'realestate' | 'services' | 'chat' | 'profile'
// Order matches top navbar: Home · Market · Real Estate · Services · Profile
// ═══════════════════════════════════════════════════════

const _tabs = [
  {
    id:    'feed',
    href:  'index.html',
    label: 'Home',
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m3 9 9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><polyline points="9 22 9 12 15 12 15 22"/></svg>`,
  },
  {
    id:    'marketplace',
    href:  'marketplace.html',
    label: 'Market',
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 2 3 6v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6l-3-4z"/><line x1="3" y1="6" x2="21" y2="6"/><path d="M16 10a4 4 0 0 1-8 0"/></svg>`,
  },
  {
    id:    'realestate',
    href:  'realestate.html',
    label: 'Housing',
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 22V4a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v18z"/><path d="M6 12H4a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h2"/><path d="M18 9h2a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-2"/></svg>`,
  },
  {
    id:    'services',
    href:  'services.html',
    label: 'Services',
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="2" y="7" width="20" height="14" rx="2" ry="2"/><path d="M16 21V5a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v16"/></svg>`,
  },
  {
    id:    'profile',
    href:  'profile.html',
    label: 'Profile',
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/></svg>`,
  },
];

export function renderMobileNav(activePage, unreadCount = 0) {
  document.getElementById('mobile-nav')?.remove();

  const nav = document.createElement('nav');
  nav.id = 'mobile-nav';
  nav.setAttribute('aria-label', 'Main navigation');

  nav.innerHTML = _tabs.map(tab => {
    const isActive = tab.id === activePage;
    return `
    <a href="${tab.href}" class="mob-tab${isActive ? ' active' : ''}"
       aria-label="${tab.label}"${isActive ? ' aria-current="page"' : ''}>
      ${tab.icon}
      <span class="mob-tab-label">${tab.label}</span>
    </a>`;
  }).join('');

  document.body.appendChild(nav);
}

export function updateMobileNavBadge(count) {
  // No longer used for chat — kept for backward compat
}
