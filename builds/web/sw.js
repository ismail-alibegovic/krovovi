/* KROVOVI service worker: keeps one complete build in the Cache API so the
 * game starts offline and loads instantly on repeat visits. The cache name
 * carries the build stamp that tools/build_web.sh writes in, so a new deploy
 * replaces the old cache as a whole and an old page can never mix files from
 * two builds.
 *
 * Install only waits for the small shell so the worker activates at once.
 * The two engine files (index.wasm, index.pck) are warmed right after
 * activation without blocking anything; runtime caching catches them as well
 * whenever the page requests them through an active worker. */
const BUILD = '460c9b2a56a2';
const CACHE = 'krovovi-' + BUILD;
const SHELL = [
  './',
  './index.html',
  './index.js',
  './index.audio.worklet.js',
  './index.audio.position.worklet.js',
  './index.icon.png',
  './index.png',
  './index.apple-touch-icon.png',
  './manifest.webmanifest',
  './icon-192.png',
  './icon-512.png',
  './icon-maskable-512.png'
];
const ENGINE = [
  './index.wasm',
  './index.pck'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then((cache) => cache.addAll(SHELL))
      .then(() => self.skipWaiting())
  );
});

function warmEngine() {
  return caches.open(CACHE).then((cache) => Promise.all(ENGINE.map((url) =>
    cache.match(url).then((hit) => {
      if (hit) return true;
      return fetch(url, { cache: 'force-cache' }).then((response) => {
        if (response && response.ok) return cache.put(url, response).then(() => true);
        return false;
      }).catch(() => false);
    })
  )));
}

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys
        .filter((key) => key.indexOf('krovovi-') === 0 && key !== CACHE)
        .map((key) => caches.delete(key))))
      .then(() => self.clients.claim())
      .then(() => { warmEngine().catch(() => {}); })
  );
});

self.addEventListener('message', (event) => {
  if (event.data && event.data.type === 'warm') {
    event.waitUntil(warmEngine().catch(() => {}));
  }
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (url.pathname.indexOf('/api/') === 0) return;
  event.respondWith(
    caches.match(request, { ignoreSearch: true }).then((hit) => {
      if (hit) return hit;
      return fetch(request).then((response) => {
        if (response && response.ok && response.type === 'basic') {
          const copy = response.clone();
          caches.open(CACHE).then((cache) => cache.put(request, copy)).catch(() => {});
        }
        return response;
      }).catch(() => caches.match('./index.html'));
    })
  );
});
