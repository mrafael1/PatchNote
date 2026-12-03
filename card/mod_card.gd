class_name ModCard
extends Node2D
## M74 (the Booster's bullet-mod cards): one card on the floor (art px; its origin is its spot).
## It drops from over the player's head (LAND seconds), bobs while it waits, and goes when it is
## taken (a quick rise) or fizzles (it shrinks to a line). Presentation only: the Booster module
## owns the list, the reach, the take and the clock.

const LAND := 0.22
const GONE := 0.2

var mod_id := ""
var gold := false
var spot := Vector2.ZERO     ## world px
var deal := 0                ## the pack it came from (taking one fizzles its sibling)
var from := Vector2.ZERO     ## where it drops from, relative to this node (ZERO: it is just there)
var age := 0.0               ## game seconds on the floor (the module counts)
var out := ""                ## "", "taken", "fizzled"
var time_shift := 0          ## msec (tests)
var _t0 := 0
var _out_at := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 5
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## True once it lies on the floor (it cannot be taken in the air).
func landed() -> bool:
	return from == Vector2.ZERO or since() >= LAND or SaveGame.reduce_flashing()


## It leaves: "taken" or "fizzled". The node frees itself when its short exit is over.
func leave(how: String) -> void:
	if out != "":
		return
	out = how
	_out_at = Time.get_ticks_msec() + time_shift
	if SaveGame.reduce_flashing():
		queue_free()


func _process(_delta: float) -> void:
	if out != "" and (Time.get_ticks_msec() + time_shift - _out_at) / 1000.0 >= GONE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if mod_id == "":
		return
	var id := mod_id
	var is_gold := gold
	var tex := KitArt.tex_of("modcard|%s|%d" % [id, int(is_gold)], func() -> KitBuf: return KitCard.mod_card(id, is_gold).outlined(KitArt.ink()))
	var size := tex.get_size()
	var k := int(Time.get_ticks_msec() / 125.0)
	if out != "":
		var u := clampf((Time.get_ticks_msec() + time_shift - _out_at) / 1000.0 / GONE, 0.0, 1.0)
		if out == "taken":
			draw_texture(tex, Vector2(-size.x / 2.0, -size.y - 4 - roundf(u * 14.0)), Color(1, 1, 1, 1.0 - u))
		else:
			var h := maxf(1.0, roundf(size.y * (1.0 - u)))
			draw_texture_rect(tex, Rect2(-size.x / 2.0, -4 - size.y / 2.0 - h / 2.0, size.x, h), false, Color(1, 1, 1, 1.0 - u * 0.5))
		return
	if not landed():
		var v := since() / LAND
		var p := from.lerp(Vector2(0, -size.y - 4), v) + Vector2(0, -sin(v * PI) * 12.0)
		draw_texture(tex, (p - Vector2(size.x / 2.0, 0)).round())
		return
	var bob := [0, 0, 1, 1, 2, 1, 1, 0][k % 8] as int
	var shadow := KitArt.shadow_tex(14 - bob, 3)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -2))
	# The last seconds: it blinks (not under reduce_flashing).
	if age > Tuning.card_mod_card_life - 2.5 and k % 2 == 0 and not SaveGame.reduce_flashing():
		return
	draw_texture(tex, Vector2(-size.x / 2.0, -size.y - 4 - bob))
