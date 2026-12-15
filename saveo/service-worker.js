/* ================================================================
   SAVEO service worker: offline support + silent background updates.

   HOW TO RELEASE AN UPDATE:
   1. Upload your new files to GitHub.
   2. Change the version below (v5 -> v6 -> v7 ...) and upload this file too.
   Installed apps download the new files in the background, delete the old cache
   and switch to the new version the NEXT time the app is opened.
   The screen that is open right now is never reloaded, so nothing flickers.
   ================================================================ */
const CACHE_NAME = 'saveo-cache-v5';          // <-- bump this on every update
const CACHE_PREFIX = 'saveo-cache-';          // only caches with this prefix are ever deleted

/* Must download successfully or the install fails (so a broken upload never replaces a working app). */
const CORE = ['./', './index.html', './manifest.json'];
/* Nice to have: a missing icon never blocks the install. */
const OPTIONAL = ['../icon-192.png', '../icon-512.png', '../icon-maskable-192.png', '../icon-maskable-512.png', '../badge-96.png'];

const abs = (p) => new URL(p, self.registration.scope).href;

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    /* cache:'reload' skips the browser's HTTP cache so we always store the newest files */
    await Promise.all(CORE.map(async (p) => {
      const res = await fetch(new Request(abs(p), { cache: 'reload' }));
      if (!res.ok) throw new Error('Could not cache ' + p + ' (' + res.status + ')');
      await cache.put(abs(p), res);
    }));
    await Promise.allSettled(OPTIONAL.map(async (p) => {
      const res = await fetch(new Request(abs(p), { cache: 'reload' }));
      if (res.ok) await cache.put(abs(p), res);
    }));
    await self.skipWaiting();                 // become the active worker right away (the open page is NOT reloaded)
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(
      keys.filter((k) => k.startsWith(CACHE_PREFIX) && k !== CACHE_NAME).map((k) => caches.delete(k))
    );
    await self.clients.claim();               // take control of open pages silently
  })());
});

/* ---------- Notifications: big icon on the right, clean white "S" badge in the status bar ----------
   Android draws the small badge from its ALPHA channel only, so it must be a transparent
   image with a white shape. A normal app icon (solid background) turns into a white square. */
const ICON_LARGE = '../icon-maskable-192.png';   // large icon shown on the right of the notification
const BADGE_FILE = '../badge-96.png';            // static fallback if canvas drawing is unavailable
let badgePromise = null;
function makeBadge() {
  if (badgePromise) return badgePromise;
  badgePromise = (async () => {
    try {
      const c = new OffscreenCanvas(96, 96), x = c.getContext('2d');
      x.clearRect(0, 0, 96, 96);
      x.fillStyle = '#fff';
      x.textAlign = 'center';
      x.textBaseline = 'middle';
      x.font = '800 78px "Segoe UI", Roboto, Arial, sans-serif';
      x.fillText('S', 48, 52);
      const bytes = new Uint8Array(await (await c.convertToBlob({ type: 'image/png' })).arrayBuffer());
      let bin = '';
      for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
      return 'data:image/png;base64,' + btoa(bin);
    } catch (e) {
      return abs(BADGE_FILE);
    }
  })();
  return badgePromise;
}
async function showNote(d) {
  d = d || {};
  await self.registration.showNotification(d.title || 'SAVEO', {
    body: d.body || '',
    icon: abs(ICON_LARGE),
    badge: await makeBadge(),
    tag: d.tag || 'saveo',
    renotify: true
  });
}

self.addEventListener('message', (event) => {
  const d = event.data;
  if (d === 'SKIP_WAITING') self.skipWaiting();
  else if (d && d.type === 'SHOW_NOTIFICATION') event.waitUntil(showNote(d));
});

/* Web Push (if you ever add a push server): same icon + badge. */
self.addEventListener('push', (event) => {
  let d = {};
  try { d = event.data ? event.data.json() : {}; }
  catch (e) { try { d = { body: event.data.text() }; } catch (e2) {} }
  event.waitUntil(showNote(d));
});

/* Tapping a reminder opens (or focuses) the app. */
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil((async () => {
    const wins = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const w of wins) { if ('focus' in w) return w.focus(); }
    if (self.clients.openWindow) return self.clients.openWindow(abs('./index.html'));
  })());
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;     // never touch other websites
  event.respondWith(req.mode === 'navigate' ? appShell(req) : cacheFirst(req));
});

/* Opening the app always serves the cached shell, so it starts instantly, online or offline. */
async function appShell(req) {
  const cache = await caches.open(CACHE_NAME);
  const hit = (await cache.match(abs('./index.html'))) || (await cache.match(abs('./')));
  if (hit) return hit;
  try { return await fetch(req); }
  catch (e) { return new Response('Offline', { status: 503, headers: { 'Content-Type': 'text/plain' } }); }
}

/* Everything else (icons, manifest, ...): cache first, then network, and remember what we fetched. */
async function cacheFirst(req) {
  const cache = await caches.open(CACHE_NAME);
  const hit = await cache.match(req, { ignoreSearch: true });
  if (hit) return hit;
  try {
    const res = await fetch(req);
    if (res && res.ok && res.type === 'basic') cache.put(req, res.clone());
    return res;
  } catch (e) {
    return Response.error();
  }
}
