/* KROVOVI service worker: precaches one complete build so the game starts
 * offline and loads instantly on repeat visits. The cache name carries the
 * build stamp that tools/build_web.sh writes in, so a new deploy replaces the
 * old cache as a whole and an old page can never mix files from two builds. */
const BUILD = '460c9b2a56a2';
const CACHE = 'krovovi-' + BUILD;
const CORE = [
  './',
  './index.html',
  './index.js',
  './index.wasm',
  './index.pck',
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

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then((cache) => cache.addAll(CORE))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys
        .filter((key) => key.indexOf('krovovi-') === 0 && key !== CACHE)
        .map((key) => caches.delete(key))))
      .then(() => self.clients.claim())
  );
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
