// Keeps the game in landscape on phones and tablets. Loaded in <head> before
// the engine.
// 1. While the phone is held upright, the whole page is turned a quarter turn,
//    so the game is always wide. This needs no permission, so it also works on
//    iPhones and when the phone's own rotation is locked.
// 2. Where the browser allows it (Android), the first tap also goes fullscreen
//    and locks the screen to landscape. iPhones don't offer that to websites.
// Computers (main pointer is a mouse) are left alone.
(function () {
	'use strict';
	if (!window.matchMedia('(pointer: coarse)').matches) {
		return;
	}

	const getter = (obj, prop) => Object.getOwnPropertyDescriptor(obj, prop).get;
	const realWidth = getter(window, 'innerWidth').bind(window);
	const realHeight = getter(window, 'innerHeight').bind(window);

	let turned = false;
	let screenW = 0;
	let screenH = 0;

	const style = document.createElement('style');
	document.head.appendChild(style);

	function update() {
		const w = realWidth();
		const h = realHeight();
		if (w === screenW && h === screenH) {
			return;
		}
		screenW = w;
		screenH = h;
		turned = h > w;
		// The top of the game sits on the right-hand edge of the upright phone,
		// so turning the phone to the left puts it the right way up.
		style.textContent = turned
			? `body { position: fixed; left: 0; top: 0; width: ${h}px; height: ${w}px; transform-origin: 0 0; transform: translateX(${w}px) rotate(90deg); }`
			: '';
	}
	update();
	window.addEventListener('resize', update);

	// The engine sizes its picture from these (every frame) and works out touch
	// positions from the ones below, so give it the turned values.
	const define = (obj, prop, get) => Object.defineProperty(obj, prop, { configurable: true, enumerable: true, get });
	define(window, 'innerWidth', () => {
		update();
		return turned ? screenH : screenW;
	});
	define(window, 'innerHeight', () => {
		update();
		return turned ? screenW : screenH;
	});

	// Touches and mouse: a point on the upright screen -> a point in the game.
	[window.Touch, window.MouseEvent].forEach((type) => {
		if (!type) {
			return;
		}
		const x = getter(type.prototype, 'clientX');
		const y = getter(type.prototype, 'clientY');
		define(type.prototype, 'clientX', function () {
			return turned ? y.call(this) : x.call(this);
		});
		define(type.prototype, 'clientY', function () {
			return turned ? screenW - x.call(this) : y.call(this);
		});
	});
	const moveX = getter(MouseEvent.prototype, 'movementX');
	const moveY = getter(MouseEvent.prototype, 'movementY');
	define(MouseEvent.prototype, 'movementX', function () {
		return turned ? moveY.call(this) : moveX.call(this);
	});
	define(MouseEvent.prototype, 'movementY', function () {
		return turned ? -moveX.call(this) : moveY.call(this);
	});

	const realRect = HTMLCanvasElement.prototype.getBoundingClientRect;
	HTMLCanvasElement.prototype.getBoundingClientRect = function () {
		const r = realRect.call(this);
		return turned ? new DOMRect(r.top, screenW - r.right, r.height, r.width) : r;
	};

	// Browsers only allow fullscreen from a tap. Asked once per visit, so
	// someone who leaves fullscreen isn't pulled back in.
	const canLock = document.fullscreenEnabled && window.screen.orientation && window.screen.orientation.lock;
	if (canLock) {
		window.addEventListener('touchend', () => {
			document.documentElement.requestFullscreen({ navigationUI: 'hide' })
				.then(() => window.screen.orientation.lock('landscape'))
				.catch((e) => console.info('Landscape lock not available:', e.message));
		}, { capture: true, once: true });
	}
}());
