// Makes the web build start faster. Loaded in <head> before the engine.
// 1. The engine and game data start downloading right away, instead of after
//    the page and index.js have loaded.
// 2. The browser gets the engine straight from its own download. Then it can
//    keep the engine on the phone in compiled, ready-to-run form, so later
//    visits start much faster. (Godot's loader wraps the download in a way
//    that switches this off. A service worker made it unreliable too.)
// 3. The engine's address includes a hash of its contents (data-engine, filled
//    in by the build), so the copy on the phone is used until it changes.
(function () {
	'use strict';
	const version = document.currentScript.dataset.engine || '';
	const hasVersion = /^[0-9a-f]+$/.test(version); // Not set in local exports.
	const realFetch = window.fetch.bind(window);
	const early = {
		'index.wasm': hasVersion
			? realFetch(`index.wasm?v=${version}`, { cache: 'force-cache' })
			: realFetch('index.wasm'),
		'index.pck': realFetch('index.pck'),
	};
	// If one fails, the engine asks again itself. This only avoids a warning.
	Object.values(early).forEach((p) => p.catch(() => {}));

	const canStream = typeof WebAssembly === 'object' && typeof WebAssembly.instantiateStreaming === 'function';
	let engine = null;

	window.fetch = function (input, init) {
		const download = typeof input === 'string' ? early[input] : null;
		if (!download) {
			return realFetch(input, init);
		}
		delete early[input]; // A retry downloads again.
		return download.then((res) => {
			if (!res.ok) {
				return realFetch(input, init);
			}
			if (input === 'index.wasm' && canStream) {
				engine = res;
				return res.clone(); // The loader reads this one for the progress bar.
			}
			return res;
		}, () => realFetch(input, init));
	};

	if (canStream) {
		const realStreaming = WebAssembly.instantiateStreaming;
		WebAssembly.instantiateStreaming = function (source, imports) {
			const original = engine;
			engine = null;
			return realStreaming.call(WebAssembly, original || source, imports);
		};
	}

	// Earlier versions installed a service worker. The new sw.js removes it.
	if ('serviceWorker' in navigator && window.isSecureContext) {
		navigator.serviceWorker.getRegistrations()
			.then((all) => all.filter((r) => r.scope === new URL('./', location.href).href).forEach((r) => r.update()))
			.catch(() => {});
	}
}());
