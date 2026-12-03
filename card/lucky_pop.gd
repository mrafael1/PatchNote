class_name LuckyPop
extends Node2D
## M74f (owner 2026-12-03): Lucky 7 made a draw better: where it happened (a gold kill, a crate, the
## cache, the pack over the player) a small red "7" pops up, flips once on its vertical axis and
## fades (LIFE seconds). Art px of the frame, real time, never blocks; under reduce_flashing it
## shows still and fades. Presentation only: the game makes one (CardGame.lucky_pop).

const LIFE := 0.5
const RISE := 8.0            ## art px it climbs over its life

var time_shift := 0          ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 9
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## 0..1 of its width now: it pops wide, then flips (the width goes through 0 once).
func flip() -> float:
	if SaveGame.reduce_flashing():
		return 1.0
	var t := since()
	if t < 0.08:
		return 1.3
	if t < 0.3:
		return absf(cos((t - 0.08) / 0.22 * PI))
	return 1.0


func alpha() -> float:
	return clampf((LIFE - since()) / 0.2, 0.0, 1.0)


func _process(_delta: float) -> void:
	if since() >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var tex := KitArt.tex_of("lucky7pop", func() -> KitBuf:
		var g := KitBuf.new(KitArt.text_width("7") + 4, 13)
		KitArt.text(g, "7", 2, 2, KitArt.c("red", 4), false, null, KitArt.c("red", 1))
		return g.outlined(KitArt.ink()))
	var w := maxf(1.0, roundf(tex.get_width() * flip()))
	var u := clampf(since() / LIFE, 0.0, 1.0)
	var y := -26.0 - roundf(RISE * u)
	draw_texture_rect(tex, Rect2(Vector2(-roundf(w / 2.0), y), Vector2(w, tex.get_height())), false, Color(1, 1, 1, alpha()))
