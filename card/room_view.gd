class_name RoomView
extends Node2D
## M71a (PLAN 0.16): the room on screen and its walls. Draws the kit's baked room (floor, rim,
## posts, blocks, dressing) three world px to the art px, the door tiles on top, the mint light
## of a cleared room's doors and the racks' blinking LEDs; builds the wall bodies for the room
## it shows. The walls are the stage's data (StageRoom.wall_rects); everything drawn is the kit's.

const PX := 3.0   ## world px per art px (Tuning.TILE / KitArt.T)

var room: StageRoom
## What each door of the shown room looks like: side -> "open" (the default), "locked" or
## "boss". M71a never locks one; M71c's key door will.
var door_kinds := {}
## M71b (the Anticipation module): the stage whose rooms the door signs read (null: no signs).
var signs: Stage
var signs_at := -100000      ## M71b.2: msec the signs came on (they pop in one by one)
var _tex: Texture2D
var _racks: Array[int] = []
var _baked := {}      ## room index -> [Texture2D, racks]
var _walls: Node2D
var _tick := -1


func _ready() -> void:
	z_index = -10
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func show_room(p_room: StageRoom) -> void:
	room = p_room
	door_kinds.clear()
	if not _baked.has(room.index):
		var sides: Array = room.doors.keys()
		var buf := KitArt.room(StageRoom.cols, StageRoom.rows, sides, room.blocks, room.salt)
		var racks := KitProps.dress(buf, StageRoom.cols, StageRoom.rows, sides, room.blocks, room.props, room.salt)
		_baked[room.index] = [buf.texture(), racks]
	_tex = _baked[room.index][0]
	_racks = _baked[room.index][1]
	_build_walls()
	queue_redraw()


## True once the shown room's doors wear the cleared light.
func doors_lit() -> bool:
	return room != null and room.cleared


## Where a door's sign hangs (art px, the sign's top-left): on the floor beside the door.
static func sign_pos(side: String) -> Vector2:
	var gap := StageRoom.door_gap(side)
	var a := gap.position / PX
	var b := gap.end / PX
	match side:
		"n":
			return Vector2(b.x + 4, b.y + 3)
		"s":
			return Vector2(b.x + 4, a.y - 16)
		"w":
			return Vector2(b.x + 3, a.y - 16)
	return Vector2(a.x - 25, a.y - 16)


## What a door's sign says: {count, safe, kind} ({} without Anticipation).
func sign_of(side: String) -> Dictionary:
	if signs == null or room == null or not room.doors.has(side):
		return {}
	var behind := signs.rooms[room.doors[side]]
	return {"count": behind.spawns.size(), "safe": behind.cleared or behind.spawns.is_empty(), "kind": behind.kind}


func _build_walls() -> void:
	if _walls != null:
		remove_child(_walls)
		_walls.queue_free()
	_walls = Node2D.new()
	_walls.name = "Walls"
	add_child(_walls)
	for r in room.wall_rects():
		_walls.add_child(_body(r, Tuning.LAYER_WORLD))
	var t := Tuning.TILE
	for side: String in room.doors:
		var gap := StageRoom.door_gap(side)
		_walls.add_child(_body(gap, CardFoes.PLUG_LAYER))
		# A stop behind the opening: a shot that leaves through a door ends there.
		var stop := Rect2(gap.position.x, -t, gap.size.x, t)
		match side:
			"s":
				stop = Rect2(gap.position.x, gap.end.y, gap.size.x, t)
			"w":
				stop = Rect2(-t, gap.position.y, t, gap.size.y)
			"e":
				stop = Rect2(gap.end.x, gap.position.y, t, gap.size.y)
		_walls.add_child(_body(stop, Tuning.LAYER_WORLD))


func _body(r: Rect2, layer: int) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = r.get_center()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	return body


func _process(_delta: float) -> void:
	var t := int(RunState.real_time() * 8.0)
	if t != _tick:
		_tick = t
		queue_redraw()


func _draw() -> void:
	if room == null or _tex == null:
		return
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, _tex.get_size() * PX), false)
	var k := maxi(_tick, 0)
	for x in _racks:
		for q: Array in KitProps.rack_leds(x, k):
			draw_rect(Rect2(Vector2(q[0], q[1]) * PX, Vector2(1, 2) * PX), q[2])
	for side: String in room.doors:
		var kind: String = door_kinds.get(side, "open")
		var tex := KitArt.tex_of("door|%s|%s" % [side, kind], func() -> KitBuf: return KitArt.door(side, kind))
		draw_texture_rect(tex, Rect2(Vector2(KitArt.door_pos(side, StageRoom.cols, StageRoom.rows)) * PX, tex.get_size() * PX), false)
		var order := room.doors.keys().find(side)
		var sign_age := (Time.get_ticks_msec() - signs_at) / 1000.0 - 0.12 * order
		if signs != null and sign_age < 0.3:
			queue_redraw.call_deferred()
		if signs != null and sign_age >= 0.0:
			var behind := signs.rooms[room.doors[side]]
			var sign_tex := KitArt.tex_of("sign|%d|%d|%s" % [behind.spawns.size(), int(behind.cleared), behind.kind], func() -> KitBuf:
				return KitCard.door_sign(behind.spawns.size(), behind.cleared or behind.spawns.is_empty(), behind.kind))
			var sign_pop := Vector2(0, -3 if sign_age < 0.06 else (1 if sign_age < 0.12 else 0))
			draw_texture_rect(sign_tex, Rect2((sign_pos(side) + sign_pop) * PX, sign_tex.get_size() * PX), false)
		if room.cleared and kind == "open":
			var f := (k / 2) % 3
			var lit := KitArt.tex_of("lit|%s|%d" % [side, f], func() -> KitBuf:
				return KitProps.door_lit(side, StageRoom.cols, StageRoom.rows, f))
			draw_texture_rect(lit, Rect2(Vector2(KitProps.door_lit_origin(side, StageRoom.cols, StageRoom.rows)) * PX, lit.get_size() * PX), false)
