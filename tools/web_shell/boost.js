// Makes the web build start faster. Loaded in <head> before the engine.
// 1. The engine file (index.wasm) is about 4x smaller when gzipped. We ship
//    a pre-gzipped copy (index.wasm.gz) and unpack it in the browser while it
//    downloads, so the download is small no matter what the web host does.
// 2. A service worker (sw.js) keeps the engine files on the phone, so later
//    visits skip that download until the engine itself changes.
(function () {
	'use strict';
	const realFetch = window.fetch.bind(window);
	const canUnzip = typeof DecompressionStream === 'function' && typeof ReadableStream === 'function';

	if (canUnzip) {
		window.fetch = function (input, init) {
			const url = typeof input === 'string' ? input : (input && input.url) || '';
			const path = url.split('?')[0];
			if (!path.endsWith('.wasm')) {
				return realFetch(input, init);
			}
			return realFetch(`${path}.gz`, init).then((res) => {
				if (!res.ok || !res.body) {
					throw new Error(`no gz (${res.status})`);
				}
				// If the host already unpacked it for us, don't unpack twice.
				const enc = res.headers.get('content-encoding') || '';
				const body = enc.includes('gzip') ? res.body : res.body.pipeThrough(new DecompressionStream('gzip'));
				return new Response(body, { status: 200, headers: { 'content-type': 'application/wasm' } });
			}).catch(() => realFetch(input, init));
		};
	}

	if ('serviceWorker' in navigator && window.isSecureContext) {
		navigator.serviceWorker.register('sw.js', { updateViaCache: 'none' }).catch((e) => console.warn('Service worker not installed:', e));
	}
}());
