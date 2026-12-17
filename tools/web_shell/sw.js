// Keeps the big engine files on the phone between visits.
// ENGINE_VERSION is filled in by the build (a hash of the engine files), so
// when the engine changes, the old copy is dropped and the new one downloaded.
// Game data (index.pck) and the page itself always come fresh from the web.
'use strict';
const ENGINE_VERSION = '__ENGINE_VERSION__';
const CACHE_PREFIX = 'lavender-engine-';
const CACHE_NAME = CACHE_PREFIX + ENGINE_VERSION;
const ENGINE_FILES = ['index.wasm.gz', 'index.wasm', 'index.js', 'index.audio.worklet.js', 'index.audio.position.worklet.js'];

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
	event.waitUntil(caches.keys()
		.then((keys) => Promise.all(keys.filter((k) => k.startsWith(CACHE_PREFIX) && k !== CACHE_NAME).map((k) => caches.delete(k))))
		.then(() => self.clients.claim()));
});

self.addEventListener('fetch', (event) => {
	const req = event.request;
	if (req.method !== 'GET') {
		return;
	}
	const url = new URL(req.url);
	const scope = new URL(self.registration.scope);
	if (url.origin !== scope.origin || url.search || !url.pathname.startsWith(scope.pathname)) {
		return;
	}
	const name = url.pathname.slice(scope.pathname.length);
	if (!ENGINE_FILES.includes(name)) {
		return;
	}
	event.respondWith(caches.open(CACHE_NAME).then((cache) => cache.match(req).then((hit) => {
		if (hit) {
			return hit;
		}
		return fetch(req).then((res) => {
			if (res.ok) {
				cache.put(req, res.clone());
			}
			return res;
		});
	})));
});
