class_name CardStation
extends Node2D
## M71c (PLAN 0.16.6): the restore station in the fountain room (the kit's sprite, three world
## px to the art px; this node sits on the room's middle, the station's foot). Live: the
## hologram cross bobs and motes rise; an E key cap pops over it when the player is close.
## Used: for a moment hearts and motes rise off it, then it stands dark for the rest of the
## stage. Presentation only: the game decides the heal.

const PX := 3.0
const HEAL_TIME := 1.1

var used := false
var near := false:
	set(v):
		if v and not near:
			_near0 = Time.get_ticks_msec()
		near = v
var gave := 0                ## hearts the last use gave (the tag that floats up)
var _near0 := 0
var _used_at := -100000
var _refused_at := -100000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE


func use(hearts: int) -> void:
	used = true
	gave = hearts
	_used_at = Time.get_ticks_msec()
	queue_redraw()


## E with nothing to heal: the cross shakes its head.
func refuse() -> void:
	_refused_at = Time.get_ticks_msec()


## True while the E key cap is drawn.
func cap_shown() -> bool:
	return near and not used


## The sprite's frame now: 0 / 1 live, 2 dark.
func frame() -> int:
	if used and (SaveGame.reduce_flashing() or Time.get_ticks_msec() - _used_at > int(HEAL_TIME * 1000.0)):
		return 2
	return (int(RunState.real_time() * 4.0)) % 2


func _process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p != null:
		z_index = -1 if p.global_position.y > global_position.y else 1
	queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	var tex := KitArt.tex("station", frame())
	var size := tex.get_size() * PX
	var shadow := KitArt.shadow_tex(26, 6)
	draw_texture_rect(shadow, Rect2(Vector2(-roundf(shadow.get_width() * PX / 2.0), 3.0 * PX - shadow.get_height() * PX / 2.0), shadow.get_size() * PX), false)
	var shake := PX * ([1, -1, 1, 0][int((now - _refused_at) / 50.0) % 4] as int) if not calm and now - _refused_at < 200 else 0.0
	var at := Vector2(-roundf(size.x / 2.0) + shake, 5.0 * PX - size.y)
	draw_texture_rect(tex, Rect2(at, size), false)
	var k := int(now / 125.0)
	if cap_shown():
		var since := (now - _near0) / 1000.0
		var pop := 0 if calm or since > 0.18 else (3 if since < 0.06 else (-2 if since < 0.12 else 1))
		var lit := k % 4 < 2
		var cap := KitArt.tex_of("keycap|%s|%d" % [KitCard.use_key, int(lit)], func() -> KitBuf: return KitCard.key_buf(KitCard.use_key, lit))
		draw_texture_rect(cap, Rect2(Vector2(-5.0 * PX, at.y - 15.0 * PX + pop * PX), cap.get_size() * PX), false)
	var since_use := (now - _used_at) / 1000.0
	if used and since_use < HEAL_TIME and not calm:
		var u := since_use / HEAL_TIME
		for i in 10:
			var h := KitArt.hash3(i, 7, 51)
			var x := float(h % 61 - 30) * PX
			var rise := (u * (0.7 + (h >> 8) % 5 * 0.15)) * 34.0
			if rise < 34.0:
				draw_rect(Rect2(Vector2(x, -roundf(rise) * PX - float((h >> 12) % 12) * PX).round(), Vector2(PX, PX) * (2.0 if i % 3 == 0 else 1.0)), KitStage.flow_color())
		var n := gave
		var tag := KitArt.tex_of("healtag|%d" % n, func() -> KitBuf: return KitStage.heal_tag(n))
		draw_texture_rect(tag, Rect2(Vector2(-roundf(tag.get_width() * PX / 2.0), at.y - 14.0 * PX - roundf(u * 12.0) * PX), tag.get_size() * PX), false,
				Color(1, 1, 1, 1.0 if u < 0.7 else 0.5))
