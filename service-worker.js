/* ================================================================
   SAVEO service worker: offline support + automatic updates.

   HOW TO RELEASE AN UPDATE:
   1. Upload your new files to GitHub.
   2. Change the version below (v1 -> v2 -> v3 ...) and upload this file too.
   Every installed app then downloads the new files, deletes the old cache
   and reloads itself on the next safe moment.
   ================================================================ */
const CACHE_NAME = 'saveo-cache-v3';          // <-- bump this on every update
const CACHE_PREFIX = 'saveo-cache-';          // only caches with this prefix are ever deleted

/* Must download successfully or the install fails (so a broken upload never replaces a working app). */
const CORE = ['./', './index.html', './manifest.json'];
/* Nice to have: a missing icon never blocks the install. */
const OPTIONAL = ['./icon-192.png', './icon-512.png', './icon-maskable-192.png', './icon-maskable-512.png'];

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
    await self.skipWaiting();                 // activate immediately, do not wait for old tabs to close
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(
      keys.filter((k) => k.startsWith(CACHE_PREFIX) && k !== CACHE_NAME).map((k) => caches.delete(k))
    );
    await self.clients.claim();               // take control of open pages right away
  })());
});

self.addEventListener('message', (event) => {
  if (event.data === 'SKIP_WAITING') self.skipWaiting();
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
