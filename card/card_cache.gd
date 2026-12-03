class_name CardCache
extends Node2D
## M73 (the Locked room module): the data cache a sealed room leaves when it is beaten. It
## drops in with a small bounce (DROP seconds; not under reduce_flashing), waits closed with a
## glint now and then, and stands open once the player walked onto it. Presentation and its
## two flags: the module owns the reward.

const DROP := 0.3
const PX := 3.0

var fresh := false            ## it just appeared (false: it was waiting in this room)
var open := false
var time_shift := 0           ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## True once it stands on the floor (it cannot be opened in the air).
func ready() -> bool:
	return not fresh or since() >= DROP or SaveGame.reduce_flashing()


func open_now() -> void:
	open = true
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var tex := KitArt.tex("cache", 1 if open else 0)
	var size := tex.get_size() * PX
	var lift := 0.0
	if not ready():
		var u := since() / DROP
		lift = roundf((1.0 - u) * (1.0 - u) * 14.0) * PX
	elif fresh and since() < DROP + 0.12 and not SaveGame.reduce_flashing():
		lift = -PX   # it lands 1 px low, then settles
	var shadow := KitArt.shadow_tex(20, 5)
	var ss := shadow.get_size() * PX
	draw_texture_rect(shadow, Rect2(Vector2(-roundf(ss.x / 2.0), 24.0 - roundf(ss.y / 2.0)), ss), false)
	var at := Vector2(-roundf(size.x / 2.0), 27.0 - size.y - lift)
	draw_texture_rect(tex, Rect2(at, size), false)
	var k := int(Time.get_ticks_msec() / 125.0) % 14
	if not open and ready() and k < 3 and not SaveGame.reduce_flashing():
		draw_texture_rect(KitArt.tex("fx_glint", k), Rect2(at + Vector2(size.x - 4.0 * PX, -2.0 * PX), Vector2(5, 5) * PX), false)
