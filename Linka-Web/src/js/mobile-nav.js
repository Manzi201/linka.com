// ═══════════════════════════════════════════════════════
// Linka — Mobile Bottom Navigation Bar
// Call renderMobileNav(activePage) on every page after DOM ready
// activePage: 'feed' | 'marketplace' | 'realestate' | 'chat' | 'profile'
// ═══════════════════════════════════════════════════════

const _tabs = [
  {
    id:    'feed',
    href:  'index.html',
    label: 'Feed',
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
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 22V4a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v18z"/><path d="M6 12H4a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h2"/><path d="M18 9h2a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-2"/><path d="M10 6h4"/><path d="M10 10h4"/><path d="M10 14h4"/><path d="M10 18h4"/></svg>`,
  },
  {
    id:    'chat',
    href:  'chat.html',
    label: 'Chat',
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/></svg>`,
    badge: true, // shows unread count
  },
  {
    id:    'profile',
    href:  'profile.html',
    label: 'Profile',
    icon:  `<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/></svg>`,
  },
];

export function renderMobileNav(activePage, unreadCount = 0) {
  // Remove existing nav if any
  document.getElementById('mobile-nav')?.remove();

  const nav = document.createElement('nav');
  nav.id = 'mobile-nav';
  nav.setAttribute('aria-label', 'Main navigation');

  nav.innerHTML = _tabs.map(tab => {
    const isActive = tab.id === activePage;
    const badge = tab.badge && unreadCount > 0
      ? `<span class="mob-tab-badge">${unreadCount > 99 ? '99+' : unreadCount}</span>`
      : '';
    return `
    <a href="${tab.href}" class="mob-tab${isActive ? ' active' : ''}"
       aria-label="${tab.label}"${isActive ? ' aria-current="page"' : ''}>
      ${badge}
      ${tab.icon}
      <span class="mob-tab-label">${tab.label}</span>
    </a>`;
  }).join('');

  document.body.appendChild(nav);
}

/** Update the chat badge count without re-rendering the full nav */
export function updateMobileNavBadge(count) {
  const chatTab = document.querySelector('#mobile-nav a[href="chat.html"]');
  if (!chatTab) return;
  chatTab.querySelector('.mob-tab-badge')?.remove();
  if (count > 0) {
    const badge = document.createElement('span');
    badge.className = 'mob-tab-badge';
    badge.textContent = count > 99 ? '99+' : String(count);
    chatTab.appendChild(badge);
  }
}
