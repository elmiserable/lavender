// Retired. This used to keep the engine files on the phone, but the browser
// does that better by itself now (see boost.js). Phones that still have the old
// version get this one, which deletes the old copies and removes itself.
'use strict';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
	event.waitUntil(caches.keys()
		.then((keys) => Promise.all(keys.filter((k) => k.startsWith('lavender-engine-')).map((k) => caches.delete(k))))
		.then(() => self.registration.unregister()));
});
