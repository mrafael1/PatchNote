class_name PackTear
extends Node2D
## M74 (the Booster): the top pack opens over the player's head, in play: it pops up, its top
## strip tears off with two scraps, and it is gone (TIME seconds; the cards are already on their
## way to the floor). Art px, real time, never blocks. Not made under reduce_flashing.

const TIME := 0.26

var time_shift := 0   ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 9
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


func _process(_delta: float) -> void:
	if since() >= TIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var u := clampf(since() / TIME, 0.0, 1.0)
	var pack := KitArt.tex_of("pickpack", func() -> KitBuf:
		var g := KitBuf.new(13, 19)
		KitCard.big_pack(g, 0, 0)
		return g)
	var at := Vector2(-6, -19 - roundf(minf(u * 3.0, 1.0) * 6.0))
	if u < 0.4:
		draw_texture(pack, at)
		return
	var v := (u - 0.4) / 0.6
	draw_texture_rect_region(pack, Rect2(at + Vector2(0, 4), Vector2(13, 15)), Rect2(0, 4, 13, 15), Color(1, 1, 1, 1.0 - v))
	draw_texture_rect_region(pack, Rect2(at + Vector2(roundf(v * 6.0), -roundf(v * 5.0)), Vector2(13, 4)), Rect2(0, 0, 13, 4))
	for j in 2:
		draw_rect(Rect2((at + Vector2(2 + j * 8, 3) + Vector2([-5, 6][j], -4) * v + Vector2(0, 8.0 * v * v)).round(), Vector2(1, 1)), KitArt.c("magenta", 4))
