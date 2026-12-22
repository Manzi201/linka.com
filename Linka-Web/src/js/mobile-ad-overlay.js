import { supabase } from './supabase.js';

const MOBILE_QUERY = '(max-width: 767px)';
const DISPLAY_DURATION = 8000;
const FREQUENCY_LIMIT = 15 * 60 * 1000;
const RETRY_DELAY = 60 * 1000;
const STORAGE_KEY = 'linka_mobile_ad_last_shown';
const STYLE_ID = 'linka-mobile-ad-style';
const mobileMediaQuery = window.matchMedia(MOBILE_QUERY);
let nextAdTimer = 0;
let adRequestInProgress = false;

function addStyles() {
  if (document.getElementById(STYLE_ID)) return;

  const style = document.createElement('style');
  style.id = STYLE_ID;
  style.textContent = `
    .linka-mobile-ad {
      position: fixed;
      z-index: 1200;
      top: env(safe-area-inset-top, 0px);
      left: 10px;
      right: 10px;
      display: grid;
      grid-template-columns: 58px minmax(0, 1fr) 32px;
      align-items: center;
      gap: 10px;
      min-height: 78px;
      padding: 10px 8px 12px 10px;
      overflow: hidden;
      color: #172033;
      background: #fff;
      border: 1px solid rgba(255, 122, 0, .35);
      border-radius: 14px;
      box-shadow: 0 8px 28px rgba(15, 23, 42, .22);
      font: 500 13px/1.35 Inter, system-ui, sans-serif;
      animation: linka-mobile-ad-enter .35s ease-out both;
    }
    .linka-mobile-ad[hidden] { display: none; }
    .linka-mobile-ad__link {
      display: contents;
      color: inherit;
      text-decoration: none;
    }
    .linka-mobile-ad__media {
      width: 58px;
      height: 58px;
      overflow: hidden;
      border-radius: 10px;
      background: #fff2e5;
      object-fit: cover;
    }
    .linka-mobile-ad__media-fallback {
      display: grid;
      place-items: center;
      color: #f07800;
      font-size: 12px;
      font-weight: 900;
    }
    .linka-mobile-ad__copy { min-width: 0; }
    .linka-mobile-ad__label {
      display: block;
      margin-bottom: 3px;
      color: #f07800;
      font-size: 10px;
      font-weight: 800;
      letter-spacing: .06em;
      text-transform: uppercase;
    }
    .linka-mobile-ad__title {
      display: -webkit-box;
      overflow: hidden;
      color: inherit;
      font-size: 13px;
      font-weight: 750;
      -webkit-box-orient: vertical;
      -webkit-line-clamp: 2;
    }
    .linka-mobile-ad__close {
      align-self: start;
      display: grid;
      width: 30px;
      height: 30px;
      place-items: center;
      border: 0;
      border-radius: 50%;
      color: #475569;
      background: #f1f5f9;
      font: 700 20px/1 system-ui, sans-serif;
      cursor: pointer;
    }
    .linka-mobile-ad__progress {
      position: absolute;
      right: 0;
      bottom: 0;
      left: 0;
      height: 3px;
      transform-origin: left;
      background: #ff7a00;
      animation: linka-mobile-ad-progress ${DISPLAY_DURATION}ms linear forwards;
    }
    @keyframes linka-mobile-ad-enter {
      from { opacity: 0; transform: translateY(-12px); }
      to { opacity: 1; transform: translateY(0); }
    }
    @keyframes linka-mobile-ad-progress {
      from { transform: scaleX(1); }
      to { transform: scaleX(0); }
    }
    @media (prefers-reduced-motion: reduce) {
      .linka-mobile-ad, .linka-mobile-ad__progress { animation: none; }
    }
    [data-theme="dark"] .linka-mobile-ad {
      color: #f8fafc;
      background: #1e293b;
      border-color: rgba(255, 122, 0, .55);
    }
    [data-theme="dark"] .linka-mobile-ad__close {
      color: #e2e8f0;
      background: #334155;
    }
  `;
  document.head.append(style);
}

function getLastShown() {
  try {
    return Number(localStorage.getItem(STORAGE_KEY) || 0);
  } catch (error) {
    console.warn('Could not read mobile ad display time:', error);
    return 0;
  }
}

function saveLastShown(timestamp) {
  try {
    localStorage.setItem(STORAGE_KEY, String(timestamp));
  } catch (error) {
    console.warn('Could not save mobile ad display time:', error);
  }
}

function getSafeTargetUrl(value) {
  if (!value) return null;
  try {
    const url = new URL(value, window.location.href);
    return ['http:', 'https:'].includes(url.protocol) ? url.href : null;
  } catch {
    return null;
  }
}

function buildOverlay(ad) {
  addStyles();

  const overlay = document.createElement('aside');
  overlay.className = 'linka-mobile-ad';
  overlay.setAttribute('aria-label', 'Sponsored advertisement');
  overlay.setAttribute('role', 'complementary');

  const targetUrl = getSafeTargetUrl(ad.target_url);
  const link = document.createElement(targetUrl ? 'a' : 'div');
  link.className = 'linka-mobile-ad__link';
  if (targetUrl) {
    link.href = targetUrl;
    link.target = '_blank';
    link.rel = 'noopener noreferrer';
    link.setAttribute('aria-label', `Open advertisement: ${ad.title}`);
  }

  const mediaUrl = getSafeTargetUrl(ad.media_urls?.[0] || ad.image_url);
  if (mediaUrl) {
    const media = document.createElement(
      ad.type?.toLowerCase() === 'video' ? 'video' : 'img'
    );
    media.className = 'linka-mobile-ad__media';
    if (media instanceof HTMLVideoElement) {
      media.src = mediaUrl;
      media.muted = true;
      media.autoplay = true;
      media.loop = true;
      media.playsInline = true;
    } else {
      media.src = mediaUrl;
      media.alt = ad.title || 'Sponsored advertisement';
    }
    link.append(media);
  } else {
    const fallback = document.createElement('span');
    fallback.className = 'linka-mobile-ad__media linka-mobile-ad__media-fallback';
    fallback.textContent = 'AD';
    link.append(fallback);
  }

  const copy = document.createElement('span');
  copy.className = 'linka-mobile-ad__copy';
  const label = document.createElement('span');
  label.className = 'linka-mobile-ad__label';
  label.textContent = 'Sponsored';
  const title = document.createElement('span');
  title.className = 'linka-mobile-ad__title';
  title.textContent = ad.typing_text || ad.title || 'Promoted';
  copy.append(label, title);
  link.append(copy);

  const close = document.createElement('button');
  close.className = 'linka-mobile-ad__close';
  close.type = 'button';
  close.setAttribute('aria-label', 'Dismiss advertisement');
  close.textContent = '×';

  overlay.append(link, close);
  document.body.append(overlay);

  const dismiss = () => {
    window.clearTimeout(timeoutId);
    overlay.remove();
  };
  close.addEventListener('click', dismiss);
  const timeoutId = window.setTimeout(dismiss, DISPLAY_DURATION);
  requestAnimationFrame(() => {
    const progress = document.createElement('span');
    progress.className = 'linka-mobile-ad__progress';
    progress.setAttribute('aria-hidden', 'true');
    overlay.append(progress);
  });
}

async function showMobileAd() {
  if (!mobileMediaQuery.matches || adRequestInProgress) return;
  if (document.querySelector('.linka-mobile-ad')) {
    scheduleNextMobileAd(FREQUENCY_LIMIT);
    return;
  }

  const remainingTime = FREQUENCY_LIMIT - (Date.now() - getLastShown());
  if (remainingTime > 0) {
    scheduleNextMobileAd(remainingTime);
    return;
  }
  if (document.hidden) {
    scheduleNextMobileAd(RETRY_DELAY);
    return;
  }

  adRequestInProgress = true;
  try {
    const now = new Date().toISOString();
    const { data, error } = await supabase
      .from('ads')
      .select('title, type, image_url, media_urls, target_url, typing_text')
      .eq('is_active', true)
      .eq('status', 'active')
      .lte('start_date', now)
      .gte('end_date', now)
      .order('created_at', { ascending: false })
      .limit(1);

    if (error) throw error;
    if (!data?.length || !document.body) {
      scheduleNextMobileAd(FREQUENCY_LIMIT);
      return;
    }

    saveLastShown(Date.now());
    buildOverlay(data[0]);
    scheduleNextMobileAd(FREQUENCY_LIMIT);
  } finally {
    adRequestInProgress = false;
  }
}

function scheduleNextMobileAd(delay) {
  window.clearTimeout(nextAdTimer);
  if (!mobileMediaQuery.matches) return;
  nextAdTimer = window.setTimeout(requestMobileAd, Math.max(0, delay));
}

function requestMobileAd() {
  showMobileAd().catch(error => {
    console.warn('Mobile ad overlay failed:', error);
    scheduleNextMobileAd(RETRY_DELAY);
  });
}

if (document.body && !window.location.pathname.endsWith('/admin.html')) {
  requestMobileAd();
  document.addEventListener('visibilitychange', () => {
    if (!document.hidden) requestMobileAd();
  });
  mobileMediaQuery.addEventListener('change', event => {
    if (event.matches) requestMobileAd();
    else window.clearTimeout(nextAdTimer);
  });
}
