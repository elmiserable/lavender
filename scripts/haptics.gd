class_name Haptics
extends RefCounted
## Little buzzes you feel in your hands: the controller's motors, or the
## phone itself when playing by touch. Keyboard and mouse have none; there the
## camera nudge and hit-stop do the job. Only buzzes the device in use.

static var enabled := true
static var _next_phone_buzz := 0


## `strength` 0 to 1, for `seconds`. Strong ones use the heavy motor too.
static func pulse(strength: float, seconds := 0.12) -> void:
	if not enabled:
		return
	match GameInput.aim_mode:
		GameInput.AimMode.STICK:
			for pad in Input.get_connected_joypads():
				Input.start_joy_vibration(pad, clampf(strength, 0.0, 1.0),
					clampf(strength * 1.4 - 0.5, 0.0, 1.0), seconds)
		GameInput.AimMode.TOUCH:
			# Phones only know on and off, so strength becomes length.
			var now := Time.get_ticks_msec()
			if now >= _next_phone_buzz:
				_next_phone_buzz = now + 90
				Input.vibrate_handheld(int(lerpf(8.0, 38.0, clampf(strength, 0.0, 1.0))))
