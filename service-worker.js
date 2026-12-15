/* SAVEO moved to /saveo/ — this root worker only cleans up the old root-scope cache. */
self.addEventListener('install', (e) => { e.waitUntil(self.skipWaiting()); });
self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter((k) => k.startsWith('saveo-cache-')).map((k) => caches.delete(k)));
    await self.clients.claim();
    await self.registration.unregister();
  })());
});
self.addEventListener('fetch', () => {});
