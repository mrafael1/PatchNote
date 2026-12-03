class_name ChipDrop
extends Node2D
## M71c.2 (owner 2026-12-03): a module the card gave up, lying in the room (art px; its origin
## is its spot on the floor). It pops out of its bay, arcs into the room (ARC seconds), lands
## with a small bounce and floats like an offered chip, in its tag's colour, with the E key cap
## when the player is close. Presentation only: the game owns the list, the reach and the take.

const ARC := 0.4
const BOUNCE := 0.16

var id := ""
var state := 0               ## M74: the module's state (the chip keeps it)
var from := Vector2.ZERO     ## the bay, relative to this node (ZERO: it was already lying here)
var near := false
var shine := false           ## M74b: an upgraded chip fresh out of the machine glints until taken
var time_shift := 0          ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 5
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## True once it lies on the floor.
func landed() -> bool:
	return from == Vector2.ZERO or since() >= ARC or SaveGame.reduce_flashing()


func cap_shown() -> bool:
	return near and landed()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if id == "":
		return
	var tag := CardModules.tag_of(id)
	var chip_id := id
	var chip_state := state
	var heat := Tower.heat_of(chip_state, 2)
	var chip := KitArt.tex_of("chip|%s|%d|%d" % [chip_id, chip_state, heat], func() -> KitBuf: return KitCard.chip(chip_id, tag, chip_state, heat).outlined(KitArt.ink()))
	var cs := chip.get_size()
	var k := int(Time.get_ticks_msec() / 125.0)
	if not landed():
		# In the air: from the bay to the spot, over a hump.
		var u := since() / ARC
		var p := from.lerp(Vector2(0, -cs.y - 6), u) + Vector2(0, -sin(u * PI) * 30.0)
		draw_texture(chip, (p - Vector2(cs.x / 2.0, 0)).round())
		return
	var after := since() - ARC
	var hop := 0.0
	if from != Vector2.ZERO and after < BOUNCE and not SaveGame.reduce_flashing():
		hop = roundf(sin(after / BOUNCE * PI) * 4.0)
	var bob := [0, 1, 2, 2, 2, 1, 0, 0][k % 8] as int
	var shadow := KitArt.shadow_tex(18 - bob * 2, 4)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -2))
	draw_rect(Rect2(-5 + bob, 0, 10 - bob * 2, 1), KitCard.tag_ramp(tag)[3])
	var top := -cs.y - 6 - bob - hop
	draw_texture(chip, Vector2(-cs.x / 2.0, top))
	if shine and not SaveGame.reduce_flashing() and k % 6 < 4:
		# Two glints on its corners, taking turns.
		for q: Array in [[-cs.x / 2.0 + 2.0, top + 3.0, 0], [cs.x / 2.0 - 3.0, top + cs.y - 8.0, 1]]:
			if (k / 2 + int(q[2])) % 2 == 0:
				var gx := Vector2(q[0], q[1]).round()
				draw_rect(Rect2(gx + Vector2(-2, 0), Vector2(5, 1)), Color.WHITE)
				draw_rect(Rect2(gx + Vector2(0, -2), Vector2(1, 5)), Color.WHITE)
	if cap_shown():
		var lit := k % 4 < 2
		draw_texture(KitArt.tex_of("keycap|E|%d" % int(lit), func() -> KitBuf: return KitCard.key_buf("E", lit)), Vector2(-5, top - 15))
