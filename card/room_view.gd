class_name RoomView
extends Node2D
## M71a (PLAN 0.16): the room on screen and its walls. Draws the kit's baked room (floor, rim,
## posts, blocks, dressing) three world px to the art px, the door tiles on top, the mint light
## of a cleared room's doors and the racks' blinking LEDs; builds the wall bodies for the room
## it shows. The walls are the stage's data (StageRoom.wall_rects); everything drawn is the kit's.

const PX := 3.0   ## world px per art px (Tuning.TILE / KitArt.T)

var room: StageRoom
## What each door of the shown room looks like: side -> "open" (the default), "locked" or
## "boss". M71c: a door that is not open is a wall (the boss door until the key card, the boss
## room's doors while the boss lives); the game sets it with set_door.
var door_kinds := {}
const SHAKE_MS := 320        ## a locked door tried: it shakes this long
const OPEN_MS := 480         ## the boss door slides away in this long
const GLITCH_MS := 170       ## the room's tiles tear this long at a boss attack
var flow := false            ## M71c: the fountain's coolant runs in its channels
var _shake := {}             ## side -> msec the shake ends
var _opening := {}           ## side -> [msec it began, the kind sliding away]
var _glitch_until := 0
## M71b (the Anticipation module): the stage whose rooms the door signs read (null: no signs).
var signs: Stage
var signs_at := -100000      ## M71b.2: msec the signs came on (they pop in one by one)
var _tex: Texture2D
var _racks: Array[int] = []
var _baked := {}      ## room index -> [Texture2D, racks]
var _walls: Node2D
var _tick := -1
var _hot := false     ## M74e: the door signs still pop in: the next frame redraws
## M75b (the 165 ms stage deploy): rooms waiting to be baked, a step a frame: [room, step, buf].
var _jobs: Array = []
const MOOD_BAND := 48 ## rows of a special floor's tint a step (~6 ms)
const BAKE_BUDGET_US := 6000
const BAKE_WAIT := 3  ## frames the queue waits first (the new room's own first frames are busy)
var _bake_wait := 0


func _ready() -> void:
	z_index = -10
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func show_room(p_room: StageRoom) -> void:
	room = p_room
	visible = true
	door_kinds.clear()
	_shake.clear()
	_opening.clear()
	_glitch_until = 0
	flow = false
	bake(room)
	_tex = _baked[room.index][0]
	_racks = _baked[room.index][1]
	_build_walls()
	queue_redraw()


## M74e: a room's art is drawn once and kept (by index). The game bakes every room of a stage
## when the stage is made (the boss's and the elite's took ~50 ms each at their first entry: a
## freeze as the door opened). Returns true when it had to draw it.
## M75b: a room still queued is finished here, at once (its steps so far kept).
func bake(r: StageRoom) -> bool:
	if _baked.has(r.index):
		return false
	var job: Array = [r, 0, null]
	for j: Array in _jobs:
		if j[0] == r:
			job = j
			break
	_jobs.erase(job)
	while not _step(job):
		pass
	return true


## M75b: every room of `rooms` not baked yet is queued; _process bakes them a step at a time
## (the walls and floor, the special floor's tint in bands of MOOD_BAND rows, the dressing and
## the texture), within BAKE_BUDGET_US a frame (at least one step). Same pixels as bake().
func queue_bake(rooms: Array) -> void:
	for r: StageRoom in rooms:
		if not _baked.has(r.index):
			_jobs.append([r, 0, null])
	_bake_wait = BAKE_WAIT


func baking() -> int:
	return _jobs.size()


func _bake_some() -> void:
	if _bake_wait > 0:
		_bake_wait -= 1
		return
	var t0 := Time.get_ticks_usec()
	while not _jobs.is_empty():
		var job: Array = _jobs[0]
		var r: StageRoom = job[0]
		if _baked.has(r.index):
			_jobs.pop_front()
			continue
		if _step(job):
			_jobs.pop_front()
		if Time.get_ticks_usec() - t0 >= BAKE_BUDGET_US:
			break


## One step of `job` ([room, step, buf]); true when the room is baked.
func _step(job: Array) -> bool:
	var r: StageRoom = job[0]
	var sides: Array = r.sides()
	var mood := KitStage.mood_of(r.kind)
	var span := KitStage.mood_span(StageRoom.rows)
	var bands := ceili(float(span.y - span.x) / MOOD_BAND) if mood.a > 0.0 else 0
	var step: int = job[1]
	if step == 0:
		job[2] = KitArt.room(StageRoom.cols, StageRoom.rows, sides, r.blocks, r.salt)
	elif step <= bands:
		var y0 := span.x + (step - 1) * MOOD_BAND
		KitStage.mood_rows(job[2], StageRoom.cols, StageRoom.rows, mood, y0, mini(y0 + MOOD_BAND, span.y))
	else:
		var buf: KitBuf = job[2]
		var racks := KitProps.dress(buf, StageRoom.cols, StageRoom.rows, sides, r.blocks, r.props, r.salt, r.kind, bands == 0)
		_baked[r.index] = [buf.texture(), racks]
		return true
	job[1] = step + 1
	return false


## M75: room `index`'s art is drawn again at its next bake (the Shop module emptied it).
func unbake(index: int) -> void:
	_baked.erase(index)
	for j: Array in _jobs.duplicate():
		if (j[0] as StageRoom).index == index:
			_jobs.erase(j)


func baked(index: int) -> bool:
	return _baked.has(index)


## M74b: the armory takes the view: the room is hidden and its walls go (show_room brings both
## back).
func hide_room() -> void:
	visible = false
	if _walls != null:
		remove_child(_walls)
		_walls.queue_free()
		_walls = null


## M73: a new stage: the baked rooms of the last one are thrown away (they are kept by index).
func forget() -> void:
	_baked.clear()
	_jobs.clear()


## M71c: a door's state: "open", "locked" or "boss". Anything but open is a wall. `slide`: a
## door that opens slides away (the boss door taking the key card).
func set_door(side: String, kind: String, slide := false) -> void:
	var was: String = door_kinds.get(side, "open")
	if was == kind:
		return
	door_kinds[side] = kind
	if slide and kind == "open" and not SaveGame.reduce_flashing():
		_opening[side] = [Time.get_ticks_msec(), was]
	_build_walls()
	queue_redraw()


func door_kind(side: String) -> String:
	return door_kinds.get(side, "open")


## True while a door is shut: a body cannot pass.
func door_shut(side: String) -> bool:
	return door_kind(side) != "open"


## A locked door was tried: it shakes (nothing under reduce_flashing).
func shake_door(side: String) -> void:
	if not SaveGame.reduce_flashing():
		_shake[side] = Time.get_ticks_msec() + SHAKE_MS
		queue_redraw()


func shaking(side: String) -> bool:
	return int(_shake.get(side, 0)) > Time.get_ticks_msec()


## The room's tiles tear for a moment (a boss attack lands). Nothing under reduce_flashing.
func glitch() -> void:
	if not SaveGame.reduce_flashing():
		_glitch_until = Time.get_ticks_msec() + GLITCH_MS


func glitching() -> bool:
	return _glitch_until > Time.get_ticks_msec()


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
	for side: String in room.sides():
		var gap := StageRoom.door_gap(side)
		_walls.add_child(_body(gap, CardFoes.PLUG_LAYER | (Tuning.LAYER_WORLD if door_shut(side) else 0)))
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
	if not _jobs.is_empty():
		_bake_some()   # M75b: the stage's rooms, a few ms a frame
	var t := int(RunState.real_time() * 8.0)
	if t != _tick or _hot or glitching() or not _shake.is_empty() or not _opening.is_empty():
		_tick = t
		_hot = false
		queue_redraw()


func _draw() -> void:
	if room == null or _tex == null:
		return
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, _tex.get_size() * PX), false)
	var k := maxi(_tick, 0)
	var now := Time.get_ticks_msec()
	if glitching():
		_draw_glitch(now)
	if flow:
		for q: Array in KitStage.flow_marks(StageRoom.cols, StageRoom.rows, k):
			draw_rect(Rect2(Vector2(q[0], q[1]) * PX, Vector2(q[2], q[3]) * PX), KitStage.flow_color())
	for x in _racks:
		for q: Array in KitProps.rack_leds(x, k):
			draw_rect(Rect2(Vector2(q[0], q[1]) * PX, Vector2(1, 2) * PX), q[2])
	for side: String in room.sides():
		var kind: String = door_kinds.get(side, "open")
		var tex := KitArt.tex_of("door|%s|%s" % [side, kind], func() -> KitBuf: return KitArt.door(side, kind))
		var door_at := Vector2(KitArt.door_pos(side, StageRoom.cols, StageRoom.rows))
		if int(_shake.get(side, 0)) > now:
			var j := 1.0 if int(now / 40.0) % 2 == 0 else -1.0
			door_at += Vector2(j, 0) if side == "n" or side == "s" else Vector2(0, j)
		elif _shake.has(side):
			_shake.erase(side)
		draw_texture_rect(tex, Rect2(door_at * PX, tex.get_size() * PX), false)
		if _opening.has(side):
			_draw_opening(side, door_at, now)
		if not room.doors.has(side):
			continue   # the way out to the terminal: no room behind it, no sign
		var order := room.doors.keys().find(side)
		var sign_age := (Time.get_ticks_msec() - signs_at) / 1000.0 - 0.12 * order
		if signs != null and sign_age < 0.3:
			_hot = true   # M74e: redrawn next frame (a deferred redraw from _draw stalled the frame)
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


## M71c: the door that just opened, its plate sliding into the wall over the open door.
func _draw_opening(side: String, door_at: Vector2, now: int) -> void:
	var began: int = _opening[side][0]
	var was: String = _opening[side][1]
	var u := (now - began) / float(OPEN_MS)
	if u >= 1.0:
		_opening.erase(side)
		return
	var tex := KitArt.tex_of("door|%s|%s" % [side, was], func() -> KitBuf: return KitArt.door(side, was))
	var size := tex.get_size()
	var cut := Vector2(roundf(size.x * u), roundf(size.y * u))
	var src := Rect2(Vector2.ZERO, size)
	var at := door_at
	match side:
		"n":
			src = Rect2(0, cut.y, size.x, size.y - cut.y)
		"s":
			src = Rect2(0, 0, size.x, size.y - cut.y)
			at.y += cut.y
		"w":
			src = Rect2(cut.x, 0, size.x - cut.x, size.y)
		_:
			src = Rect2(0, 0, size.x - cut.x, size.y)
			at.x += cut.x
	draw_texture_rect_region(tex, Rect2(at * PX, src.size * PX), src)


## M71c: the tiles torn: a few bands of the room slide sideways by whole art pixels and bad
## pixels crackle on the floor. KitArt.hash3 on the clock picks them: no stream.
func _draw_glitch(now: int) -> void:
	var size := _tex.get_size()
	var k := int(now / 45.0)
	for i in 7:
		var h := KitArt.hash3(i, k, 61)
		var y := 34 + h % int(size.y - 60)
		var bh := 3 + (h >> 8) % 8
		var dx := ((h >> 12) % 9 - 4) * 2
		if dx == 0:
			dx = 3
		draw_texture_rect_region(_tex, Rect2(Vector2(dx, y) * PX, Vector2(size.x, bh) * PX), Rect2(0, y, size.x, bh))
	for i in 22:
		var h2 := KitArt.hash3(i, k, 62)
		var p := Vector2(18 + h2 % int(size.x - 40), 36 + (h2 >> 10) % int(size.y - 60))
		draw_rect(Rect2(p * PX, Vector2(2 + (h2 >> 20) % 3, 1 + (h2 >> 24) % 2) * PX), KitStage.glitch_color(h2 >> 4))
