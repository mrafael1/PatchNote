class_name StageGen
extends RefCounted
## M71a (PLAN 0.16): builds a stage from a seeded stream (the run passes RunState.director_rng;
## a test passes its own). Rooms grow from the start cell one neighbour at a time, so the stage
## is connected by construction; the exit is the room furthest from the start. Each room then
## draws its interior blocks, its floor props and its spawn list. Same stream state in, same
## stage out: nothing here reads the clock, a node or another stream.

## The six common enemies and how often each is drawn (per 100).
const FOES := [["beetle", 34], ["worm", 16], ["spy", 18], ["glitch", 12], ["bomb", 12], ["trojan", 8]]
## Tiles kept free of blocks: the cross between the four doors.
## Floor prop clusters against the walls, in art px from the room's corner the key names
## (t / b: top or bottom edge; l / r / m: left edge, right edge, the middle).
const CLUSTERS := {
	"tl": [["can_cyan", 20, 36], ["crate", 34, 34], ["can_lime", 54, 38]],
	"bl": [["crate", 20, -42], ["crate_cyan", 38, -36], ["can_orange", 58, -32]],
	"br": [["can_orange", -68, -32], ["crate", -56, -42], ["crate_cyan", -38, -36]],
	"bm": [["crate_cyan", 34, -36], ["crate", 52, -34]],
}


## The columns kept free between the n and s doors: x the first, y the first one after.
static func lane_cols() -> Vector2i:
	return Vector2i(StageRoom.door_col() - 2, StageRoom.door_col() + 4)


static func lane_rows() -> Vector2i:
	return Vector2i(StageRoom.door_row() - 1, StageRoom.door_row() + 3)


## A cluster's props in this room's art px.
static func cluster(key: String) -> Array:
	var size := StageRoom.art_size()
	var out: Array = []
	for q: Array in CLUSTERS[key]:
		var x: int = q[1]
		var y: int = q[2]
		if key.ends_with("r"):
			x += size.x
		elif key.ends_with("m"):
			x += size.x / 2
		if key.begins_with("b"):
			y += size.y
		out.append([q[0], x, y])
	return out


static func generate(rng: RandomNumberGenerator, count := -1) -> Stage:
	if count <= 0:
		count = Tuning.card_rooms
	count = clampi(count, 2, Stage.GRID.x * Stage.GRID.y)
	var stage := Stage.new()
	var sides: Array[String] = ["n", "e", "s", "w"]
	var first := StageRoom.new()
	first.cell = Vector2i(rng.randi_range(0, Stage.GRID.x - 1), rng.randi_range(0, Stage.GRID.y - 1))
	stage.rooms.append(first)
	var guard := 0
	while stage.rooms.size() < count and guard < 4000:
		guard += 1
		var from := stage.rooms[rng.randi_range(0, stage.rooms.size() - 1)]
		var side := sides[rng.randi_range(0, 3)]
		var cell: Vector2i = from.cell + Stage.DIRS[side]
		if cell.x < 0 or cell.y < 0 or cell.x >= Stage.GRID.x or cell.y >= Stage.GRID.y or stage.room_at(cell) != null:
			continue
		var room := StageRoom.new()
		room.index = stage.rooms.size()
		room.cell = cell
		stage.rooms.append(room)
		_link(stage, from, room, side)
	# One more door between two neighbours, sometimes: a loop to walk.
	var spare: Array = []
	for a in stage.rooms:
		for side: String in ["e", "s"]:
			var b := stage.room_at(a.cell + Stage.DIRS[side])
			if b != null and not a.doors.has(side):
				spare.append([a.index, b.index, side])
	if not spare.is_empty() and rng.randf() < 0.5:
		var pick: Array = spare[rng.randi_range(0, spare.size() - 1)]
		_link(stage, stage.rooms[pick[0]], stage.rooms[pick[1]], pick[2])
	_depths(stage)
	stage.start = 0
	stage.exit = 0
	for r in stage.rooms:
		if r.depth >= stage.rooms[stage.exit].depth and r.index != stage.start:
			stage.exit = r.index
	for r in stage.rooms:
		r.kind = StageRoom.START if r.index == stage.start else (StageRoom.EXIT if r.index == stage.exit else StageRoom.NORMAL)
		r.salt = rng.randi_range(1, 9999)
		_blocks(r, rng)
		_props(r, rng)
		_spawns(r, rng)
	return stage


static func _link(stage: Stage, a: StageRoom, b: StageRoom, side: String) -> void:
	a.doors[side] = b.index
	b.doors[Stage.OPPOSITE[side]] = a.index
	stage.links.append([mini(a.index, b.index), maxi(a.index, b.index)])


static func _depths(stage: Stage) -> void:
	for r in stage.rooms:
		r.depth = -1
	stage.rooms[0].depth = 0
	var todo: Array[int] = [0]
	while not todo.is_empty():
		var at: int = todo.pop_front()
		for side: String in ["n", "e", "s", "w"]:
			if not stage.rooms[at].doors.has(side):
				continue
			var to: int = stage.rooms[at].doors[side]
			if stage.rooms[to].depth < 0:
				stage.rooms[to].depth = stage.rooms[at].depth + 1
				todo.append(to)


## Interior blocks, one per chosen quadrant, off the lanes between the doors.
static func _blocks(room: StageRoom, rng: RandomNumberGenerator) -> void:
	var want := 0
	if room.kind == StageRoom.NORMAL:
		want = rng.randi_range(1, 3)
	elif room.kind == StageRoom.START:
		want = rng.randi_range(0, 1)
	var quads: Array = [0, 1, 2, 3]
	for i in want:
		var q: int = quads.pop_at(rng.randi_range(0, quads.size() - 1))
		var w := rng.randi_range(2, 4)
		var h := rng.randi_range(2, 3)
		var left := q % 2 == 0
		var top := q < 2
		var c0 := 3 if left else lane_cols().y + 1
		var c1 := (lane_cols().x - 1 if left else StageRoom.cols - 3) - w
		var r0 := 4 if top else lane_rows().y + 1
		var r1 := (lane_rows().x if top else StageRoom.rows - 3) - h
		room.blocks.append([rng.randi_range(c0, maxi(c0, c1)), rng.randi_range(r0, maxi(r0, r1)), w, h])


## Crates and canisters in clusters against the walls. They block the way, so they are the
## stage's data, not the look's.
static func _props(room: StageRoom, rng: RandomNumberGenerator) -> void:
	var keys: Array = ["tl", "bl", "br", "bm"]
	var want := rng.randi_range(1, 3)
	for i in want:
		var key: String = keys.pop_at(rng.randi_range(0, keys.size() - 1))
		if key == "bm" and room.doors.has("s"):
			continue
		var fits := true
		var set_now := cluster(key)
		for q: Array in set_now:
			var r := Rect2i(q[1] - 6, q[2] - 6, 30, 30)
			for b: Array in room.blocks:
				if Rect2i(b[0] * 16, b[1] * 16, b[2] * 16, b[3] * 16).intersects(r):
					fits = false
		if fits:
			for q: Array in set_now:
				room.props.append(q)


## The room's enemies, in spawn order: more of them further from the start, each on a free
## floor tile away from every door and from the others.
static func _spawns(room: StageRoom, rng: RandomNumberGenerator) -> void:
	if room.kind != StageRoom.NORMAL:
		return
	var n := Tuning.card_room_enemies + (room.depth - 1) * Tuning.card_room_enemies_per_depth + rng.randi_range(0, 1)
	n = clampi(n, 1, Tuning.card_room_enemies_max)
	var total := 0
	for f: Array in FOES:
		total += int(f[1])
	var taken: Array[Vector2i] = []
	for i in n:
		var roll := rng.randi_range(0, total - 1)
		var id := String(FOES[0][0])
		for f: Array in FOES:
			if roll < int(f[1]):
				id = f[0]
				break
			roll -= int(f[1])
		var spot := Vector2i(-1, -1)
		for attempt in 60:
			var c := Vector2i(rng.randi_range(3, StageRoom.cols - 4), rng.randi_range(4, StageRoom.rows - 4))
			if _free(room, c, taken):
				spot = c
				break
		if spot.x < 0:
			continue
		taken.append(spot)
		room.spawns.append([id, spot.x, spot.y])


static func _free(room: StageRoom, c: Vector2i, taken: Array[Vector2i]) -> bool:
	for b: Array in room.blocks:
		if Rect2i(b[0] - 1, b[1] - 1, b[2] + 2, b[3] + 2).has_point(c):
			return false
	for t in taken:
		if absi(t.x - c.x) + absi(t.y - c.y) < 3:
			return false
	var fronts := {"n": Vector2i(StageRoom.door_col(), 2), "s": Vector2i(StageRoom.door_col(), StageRoom.rows - 2),
		"w": Vector2i(1, StageRoom.door_row()), "e": Vector2i(StageRoom.cols - 2, StageRoom.door_row())}
	for side: String in room.doors:
		var f: Vector2i = fronts[side]
		if Vector2(c - f).length() < 6.0:
			return false
	return true
