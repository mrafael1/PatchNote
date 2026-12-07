class_name RouteMock
extends Node2D
## M93 (a mockup for review: only tools/card_m93_preview.gd adds it; the game does not): edge pins
## and bridges on a demo board, over the room (art px, its origin the board's top-left).
## Three columns of four sockets, the rack's order (slot 1 on top):
## - SINGLE: one pair snaps, one [+] bridge live;
## - SANDWICH: the middle module snaps with both neighbours, two bridges live, its frame energized;
## - HELD: a chip in the hand whose partner is slotted: the free socket edges beside the partner
##   glint, and the chip as it lies on the floor with its pins.
## Every module's pins come from CardCombos.partners (a pin per module it snaps with, its tip that
## partner's colour), the same on both edges: a snap works either way up.
## Real time, no RNG. reduce_flashing: steady lights, no pulse.

const COLUMNS := [
	["SINGLE", ["grapple", "auto_fire", "flask", "bank"]],
	["SANDWICH", ["infinite_ammo", "auto_fire", "quick_draw", "bank"]],
	["HELD", ["flask", "", "champion", "shop"]],
]
const HELD_ID := "grapple"
const COL_W := 116
const ROW_H := KitRoute.SOCKET.y + KitRoute.BRIDGE.y - 2
const SIZE := Vector2i(COL_W * 3 + 16, 38 + ROW_H * 4 + 10)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 35


func _process(_delta: float) -> void:
	queue_redraw()


static func cols_of(id: String) -> Array:
	var out: Array = []
	for p: String in CardCombos.partners(id):
		out.append(KitStates.ramp(p, CardModules.tag_of(p)))
	return out


## Which of `id`'s pins are live against `other` (the module on that edge; "" none).
static func lit_of(id: String, other: String) -> Array:
	var out: Array = []
	for p: String in CardCombos.partners(id):
		out.append(p == other and other != "")
	return out


static func linked(a: String, b: String) -> bool:
	return a != "" and b != "" and CardCombos.boost_of(a, b) != ""


func _draw() -> void:
	var calm := SaveGame.reduce_flashing()
	var beat := 0 if calm else (Time.get_ticks_msec() / 260) % 2
	var frame := KitArt.tex_of("route_board", func() -> KitBuf:
		var g := KitBuf.new(SIZE.x, SIZE.y)
		KitReadout.board(g, 0, 0, SIZE.x, SIZE.y)
		return g)
	draw_texture(frame, Vector2.ZERO)
	for c in COLUMNS.size():
		var title := String(COLUMNS[c][0])
		var ids: Array = COLUMNS[c][1]
		var x := 12 + c * COL_W
		draw_texture(KitArt.tex_of("route_title|%s" % title, func() -> KitBuf:
			return KitArt.text_buf(title, KitArt.c("gold", 3), false, null, KitArt.ink())), Vector2(x, 8))
		for i in 4:
			var id := String(ids[i])
			var up := String(ids[i - 1]) if i > 0 else ""
			var down := String(ids[i + 1]) if i < 3 else ""
			var y := 22 + i * ROW_H
			var both := linked(id, up) and linked(id, down)
			# HELD: the empty socket and its neighbours hint where the held chip would snap.
			var hint_top := title == "HELD" and not calm and beat == 1 and up == "" and i > 0 and linked(id, HELD_ID)
			var hint_bot := title == "HELD" and not calm and beat == 1 and down == "" and i < 3 and linked(id, HELD_ID)
			var chip: KitBuf = KitCard.chip(id, CardModules.tag_of(id), 1) if id != "" else null
			var key := "route_socket|%s|%s|%s|%d|%d|%d|%d" % [id, up, down, int(both), beat if both else 0, int(hint_top), int(hint_bot)]
			var cols := cols_of(id) if id != "" else []
			var lt := lit_of(id, up) if id != "" else []
			var lb := lit_of(id, down) if id != "" else []
			draw_texture(KitArt.tex_of(key, func() -> KitBuf:
				return KitRoute.socket(chip, cols, lt, lb, both, beat, hint_top, hint_bot)), Vector2(x, y))
			if i < 3:
				var on := linked(id, down)
				draw_texture(KitArt.tex_of("route_bridge|%d|%d" % [int(on), beat if on else 0], func() -> KitBuf:
					return KitRoute.bridge(on, beat)), Vector2(x + (KitRoute.SOCKET.x - KitRoute.BRIDGE.x) / 2, y + KitRoute.SOCKET.y - 1))
			# What the socket's live pins give, beside it.
			var tag := CardCombos.boost_of(id, down) if linked(id, down) else ""
			if tag != "":
				var col: Color = KitStates.ramp(CardCombos.source(tag))[3]
				draw_texture(KitArt.tex_of("route_tag|%s" % tag, func() -> KitBuf: return KitSlots.tag(tag, col)),
						Vector2(x + KitRoute.SOCKET.x + 2, y + KitRoute.SOCKET.y - 3))
		if title == "HELD":
			# The chip in the hand, and how it lies on the floor: its pins show before it is slotted.
			var hc := KitCard.chip(HELD_ID, CardModules.tag_of(HELD_ID), 1)
			var hcols := cols_of(HELD_ID)
			draw_texture(KitArt.tex_of("route_floor|%s" % HELD_ID, func() -> KitBuf: return KitRoute.floor_chip(hc, hcols)),
					Vector2(x + KitRoute.SOCKET.x + 8, 22 + ROW_H + 2))
