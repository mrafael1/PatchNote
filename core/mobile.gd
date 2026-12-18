class_name Mobile
extends RefCounted
## Mobile Port Phase 1: the one switch every phone-only path reads. `is_mobile()` is true on a phone
## or tablet export (the engine's "mobile" feature) and on a desktop boot with `-- --mobile` (the
## 20:9 preview window: tests and captures run the phone layout on Windows). Everything it turns
## on is presentation and input only: no RNG, no Tuning, nothing a hashed or bot run reads.
## `native()` is the real device only (the window, VSYNC and F11 are the OS's there, not ours).

## Tests: 1 forces the phone layout on, 0 off; -1 asks the engine and the command line.
static var force := -1
## The preview window's size (`-- --mobile-size=WxH`). 1600 x 720 is a real 20:9 phone and keeps
## the phone's proportions exactly: a 2400 x 1080 phone shows the 640 x 360 art at k = 3, this at
## k = 2 (1200 x 540 is under 2 x 300 tall, so its art frame falls back to k = 1).
const PREVIEW := Vector2i(1600, 720)


static func is_mobile() -> bool:
	if force >= 0:
		return force == 1
	return OS.has_feature("mobile") or "--mobile" in OS.get_cmdline_user_args()


## A real phone or tablet (not the desktop preview).
static func native() -> bool:
	return force < 0 and OS.has_feature("mobile")


## The desktop preview window's size.
static func preview_size() -> Vector2i:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mobile-size="):
			var parts := a.trim_prefix("--mobile-size=").split("x")
			if parts.size() == 2 and int(parts[0]) > 0 and int(parts[1]) > 0:
				return Vector2i(int(parts[0]), int(parts[1]))
	return PREVIEW


## The part of a `size` px window the HUD and the thumbs may use: the display's safe area (notch,
## rounded corners) on a device, the whole window in the preview.
static func safe_rect(size: Vector2i) -> Rect2:
	var whole := Rect2(Vector2.ZERO, Vector2(size))
	if not native():
		return whole
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var out := whole.intersection(safe)
	return out if out.size.x > 0.0 and out.size.y > 0.0 else whole
