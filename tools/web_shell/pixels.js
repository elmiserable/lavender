// Draws fewer pixels on phones and tablets. Loaded in <head> before the engine.
// Phone screens pack 2 to 4 real pixels into each page pixel. The game's art
// is made of big pixels, so drawing every one of them costs a lot of time and
// changes almost nothing you can see. The browser stretches the smaller
// picture back to full size.
// Computers (main pointer is a mouse) are left alone.
// The speed readout (scripts/ui/speed_readout.gd) can switch it off to compare.
(function () {
	'use strict';
	const MOST = 1.5;
	const real = Object.getOwnPropertyDescriptor(window, 'devicePixelRatio').get.bind(window);
	const phone = window.matchMedia('(pointer: coarse)').matches;
	const pixels = {
		full: false,
		// Is there anything to save on this screen?
		canSwitch: () => phone && real() > MOST,
	};
	window.gamePixels = pixels;
	if (!phone) {
		return;
	}
	// The engine reads this every frame and resizes its picture to match.
	Object.defineProperty(window, 'devicePixelRatio', {
		configurable: true,
		enumerable: true,
		get: () => (pixels.full ? real() : Math.min(real(), MOST)),
	});
}());
