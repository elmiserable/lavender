// The loading screen on the web: styles the engine's own loading overlay
// (#status) around the title picture. Loaded in <head>.
// The picture is art/splash/title.png, made by tools/art/title.py.
(function () {
	'use strict';
	const style = document.createElement('style');
	style.textContent = `
#status { background-color: #130c22; visibility: visible; overflow: hidden; transition: opacity 0.35s; }
#status-splash.fullsize--true { object-fit: cover; }
#status-progress {
	appearance: none; -webkit-appearance: none; box-sizing: border-box;
	bottom: 11%; width: 38%; height: 3.2%; min-height: 16px; padding: 2px;
	border: 2px solid #a68ae0; border-radius: 0; background: #130c22; color: #d2c0f5;
	box-shadow: 0 0 0 2px #130c22;
	animation: loading-breathe 1.6s ease-in-out infinite alternate;
}
#status-progress::-webkit-progress-bar { background: #130c22; }
#status-progress::-webkit-progress-value { background: linear-gradient(#d2c0f5 50%, #a68ae0 50%); }
#status-progress::-moz-progress-bar { background: linear-gradient(#d2c0f5 50%, #a68ae0 50%); }
.loading-dust {
	position: absolute; width: 0.6%; aspect-ratio: 1; opacity: 0; pointer-events: none;
	animation: loading-drift linear infinite;
}
@keyframes loading-breathe { to { opacity: 0.6; } }
@keyframes loading-drift {
	15% { opacity: 0.9; }
	70% { opacity: 0.6; }
	to { opacity: 0; transform: translate(3900%, -2600%); }
}
@media (prefers-reduced-motion: reduce) {
	#status-progress { animation: none; }
	.loading-dust { display: none; }
}`;
	document.head.appendChild(style);

	document.addEventListener('DOMContentLoaded', () => {
		const overlay = document.getElementById('status');
		const bar = document.getElementById('status-progress');
		if (!overlay || !bar) {
			return;
		}
		bar.setAttribute('aria-label', 'Loading');

		// Lavender dust drifting over the field. These animations only move and
		// fade, so they keep running while the engine is busy starting up.
		const colors = ['#d2c0f5', '#a68ae0', '#7f64be'];
		for (let i = 0; i < 22; i++) {
			const dust = document.createElement('div');
			const time = 5 + Math.random() * 6;
			dust.className = 'loading-dust';
			dust.style.cssText = `left: ${Math.random() * 100 - 8}%; top: ${45 + Math.random() * 55}%; background: ${colors[i % 3]}; animation-duration: ${time}s; animation-delay: ${-Math.random() * time}s;`;
			overlay.insertBefore(dust, bar);
		}

		// The engine removes the overlay when the game is ready. Fade out instead.
		overlay.remove = () => {
			overlay.style.pointerEvents = 'none';
			overlay.style.opacity = '0';
			setTimeout(() => Element.prototype.remove.call(overlay), 400);
		};
	});
}());
