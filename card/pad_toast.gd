class_name PadToast
extends Node2D
## M141.1 (owner 2026-12-15: "small notification when controller is connected or disconnected"): a
## small plate drops in at the top of the art frame, CONTROLLER CONNECTED with the pad's kind (XBOX /
## SWITCH) on a lime light, or CONTROLLER DISCONNECTED on a red one, stays TIME real seconds and goes.
## A new one replaces the one shown. It slides in and out over SLIDE s (reduce_flashing: it just
## appears and goes). PadCursor owns it, under its own CanvasLayer over everything; it reads the
## frame's place and scale from the run. Looks only: no RNG, nothing of the run changes.

const TIME := 2.6             ## real s on screen
const SLIDE := 0.14           ## real s it slides in (and out)
const TOP := 4                ## art px under the frame's top edge
const PAD_X := 6              ## art px of plate left of the light and right of the text

var game: CardGame
var text := ""                ## the line shown ("" none)
var good := true              ## lime light (connected) or red (gone)
var shown := 0                ## toasts shown (tests)
var _t := -1.0                ## real s since it came (<0: none)
var _last_us := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_last_us = Time.get_ticks_usec()


## Shows `line` (connected: `ok`).
func pop(line: String, ok: bool) -> void:
	text = line
	good = ok
	_t = 0.0
	shown += 1
	Sound.ui(&"ui_open" if ok else &"ui_close")
	queue_redraw()


func on() -> bool:
	return _t >= 0.0 and _t < TIME


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf(float(now - _last_us) / 1e6, 0.1)
	_last_us = now
	if _t < 0.0:
		return
	_t += dt
	if _t >= TIME:
		_t = -1.0
	queue_redraw()


## The plate's drop, art px above its rest (0: at rest).
func drop() -> float:
	if SaveGame.reduce_flashing() or _t < 0.0:
		return 0.0
	var u := minf(_t / SLIDE, minf((TIME - _t) / SLIDE, 1.0))
	return (1.0 - clampf(u, 0.0, 1.0)) * 18.0


func _draw() -> void:
	if not on() or game == null or not is_instance_valid(game):
		return
	var tex := plate(text, good)
	var fr := game.frame_rect()
	var k := float(game.k)
	var at := Vector2(fr.position.x + roundf((fr.size.x - tex.get_width() * k) / 2.0), fr.position.y + (TOP - roundf(drop())) * k)
	draw_set_transform(at, 0.0, Vector2(k, k))
	draw_texture(tex, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)


## The plate for `line`: an ink-edged dark plate, a light, the line in bone.
static func plate(line: String, ok: bool) -> Texture2D:
	return KitArt.tex_of("pad_toast|%s|%s" % [line, ok], func() -> KitBuf: return _plate_buf(line, ok))


static func _plate_buf(line: String, ok: bool) -> KitBuf:
	var tw := KitArt.text_width(line)
	var w := PAD_X + 5 + 5 + tw + PAD_X
	var h := 15
	var b := KitBuf.new(w + 2, h + 2)
	var ink := KitArt.ramp("ink")
	b.rect(1, 1, w, h, ink[2])
	b.rect(1, 1, w, 1, ink[4])          # the top bevel
	b.rect(1, h, w, 1, KitArt.plate_lo(ink))
	var lamp := KitArt.ramp("lime" if ok else "red")
	var lx := 1 + PAD_X
	b.rect(lx, 6, 5, 5, KitArt.ink()).rect(lx + 1, 7, 3, 3, lamp[3])
	b.put(lx + 1, 7, lamp[4])
	KitArt.text(b, line, lx + 10, 4, KitArt.c("bone", 3), false, null, KitArt.ink())
	return b.outlined(KitArt.ink())
