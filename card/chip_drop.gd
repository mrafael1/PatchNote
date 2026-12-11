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
var cracks := 0              ## M106: shots a carried chip took (it breaks at Tuning.card_reject_hits)
var hit_at := -100000        ## M106: msec the last one landed (a white blink)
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


## M95.2 (owner 2026-12-08): a chip on the floor shows the colours it snaps in before it is taken:
## a 6 x 2 bar centred on its top border (its top teeth's colour) and one on its bottom border
## (its bottom teeth's), in a 1 px ink notch, inside the chip's own box `r` (`on`'s px; `s` the
## chip's scale). Drawn from `on`'s _draw.
static func edge_pips(on: CanvasItem, id: String, r: Rect2, s := 1.0) -> void:
	var e := CardCombos.edge_colours(id)
	for i in 2:
		if e[i] == "":
			continue
		var col: Array = KitArt.ramp(e[i])
		var at := pip_rect(r, i == 1, s)
		on.draw_rect(Rect2(at.position.x - s, at.position.y, at.size.x + 2.0 * s, at.size.y), KitArt.ink())
		# M99.1 (owner 2026-12-09: floor colours read alike): the saturated step 2 under a step-3 lit
		# row (was 3 under 4: the step-4 row is near white for every colour).
		on.draw_rect(at, col[2])
		on.draw_rect(Rect2(at.position, Vector2(at.size.x, s)), col[3])


## M95.2: where a pip sits on the chip's box `r`: PIP wide, centred, on its top or bottom border.
const PIP := Vector2(6, 2)
static func pip_rect(r: Rect2, bottom: bool, s := 1.0) -> Rect2:
	var sz := PIP * s
	var x := roundf(r.position.x + (r.size.x - sz.x) / 2.0)
	return Rect2(Vector2(x, roundf(r.end.y - sz.y if bottom else r.position.y)), sz)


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
		var air := (p - Vector2(cs.x / 2.0, 0)).round()
		draw_texture(chip, air)
		edge_pips(self, id, Rect2(air, cs))
		return
	var after := since() - ARC
	var hop := 0.0
	if from != Vector2.ZERO and after < BOUNCE and not SaveGame.reduce_flashing():
		hop = roundf(sin(after / BOUNCE * PI) * 4.0)
	var bob := [0, 1, 2, 2, 2, 1, 0, 0][k % 8] as int
	var shadow := KitArt.shadow_tex(18 - bob * 2, 4)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -2))
	var top := -cs.y - 6 - bob - hop
	draw_texture(chip, Vector2(-cs.x / 2.0, top))
	# M95.2: its teeth's colours on its own top and bottom borders (the tag's bar on the floor went).
	edge_pips(self, id, Rect2(Vector2(-cs.x / 2.0, top), cs))
	if cracks > 0:
		_draw_cracks(Rect2(Vector2(-cs.x / 2.0, top), cs))
	if shine and not SaveGame.reduce_flashing() and k % 6 < 4:
		# Two glints on its corners, taking turns.
		for q: Array in [[-cs.x / 2.0 + 2.0, top + 3.0, 0], [cs.x / 2.0 - 3.0, top + cs.y - 8.0, 1]]:
			if (k / 2 + int(q[2])) % 2 == 0:
				var gx := Vector2(q[0], q[1]).round()
				draw_rect(Rect2(gx + Vector2(-2, 0), Vector2(5, 1)), Color.WHITE)
				draw_rect(Rect2(gx + Vector2(0, -2), Vector2(1, 5)), Color.WHITE)
	if cap_shown():
		var lit := k % 4 < 2
		draw_texture(KitArt.tex_of("keycap|%s|%d" % [KitCard.use_key, int(lit)], func() -> KitBuf: return KitCard.key_buf(KitCard.use_key, lit)), Vector2(-5, top - 15))


## M106: a carried chip's cracks, one more jagged ink line a hit (fixed shapes, no stream); the
## last hit before it breaks blinks it white for a moment (not under reduce_flashing).
const CRACKS := [[[2, 2], [5, 6], [4, 9]], [[11, 3], [8, 7], [10, 11]], [[3, 12], [7, 9], [12, 8]]]
func _draw_cracks(r: Rect2) -> void:
	var ink := KitArt.ink()
	for i in mini(cracks, CRACKS.size()):
		var pts: Array = CRACKS[i]
		for j in pts.size() - 1:
			var a := r.position + Vector2(pts[j][0], pts[j][1]) * r.size / 14.0
			var b := r.position + Vector2(pts[j + 1][0], pts[j + 1][1]) * r.size / 14.0
			for p: Vector2i in KitBuf.points(a.x, a.y, b.x, b.y):
				draw_rect(Rect2(Vector2(p), Vector2.ONE), ink)
	if Time.get_ticks_msec() - hit_at < 90 and not SaveGame.reduce_flashing():
		draw_rect(r, Color(1, 1, 1, 0.6))

