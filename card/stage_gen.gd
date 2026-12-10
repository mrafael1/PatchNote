class_name StageGen
extends RefCounted
## M71a (PLAN 0.16): builds a stage from a seeded stream (the run passes RunState.director_rng;
## a test passes its own). Rooms grow from the start cell one neighbour at a time, so the stage
## is connected by construction; the exit is the room furthest from the start. Each room then
## draws its interior blocks, its floor props and its spawn list. Same stream state in, same
## stage out: nothing here reads the clock, a node or another stream.
## M71c: a stage has one elite room, one fountain room and one boss room behind the boss door
## (_assign); the fights are the normal rooms.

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


## M79a: `stage_no` 2 is THE HEAP (Tuning.card_stage_rooms rooms on a 5 x 3 grid, its own spawn
## table, its debut rooms and loose chips); any other number builds stage 1's kind of stage, draw
## for draw as before.
## M81a: `stage_no` 3 is THE KERNEL (Tuning.card_stage_rooms[2] rooms on a 5 x 4 grid, KernelPlan's
## spawns and debuts, its two GRAVITY BUG rooms, stage 2's loose chips); stages 1 and 2 draw as
## before.
## M85 (PLAN 0.18): `stage_no` 0 is the KEY STAGE, the run's new first stage (shown as STAGE 1; the
## others keep their numbers and show one more): key_stage().
static func generate(rng: RandomNumberGenerator, count := -1, stage_no := 1) -> Stage:
	if stage_no == 0:
		return key_stage(rng)
	if stage_no == 3:
		return _kernel(rng, count)
	if stage_no == 4:
		return _raster(rng, count)   # M110a: THE RASTER
	if stage_no == 5:
		return _network(rng, count)   # M111a: THE NETWORK
	if stage_no == 6:
		return _source(rng, count)   # M112a: THE SOURCE
	var heap := stage_no == 2
	var grid := HEAP_GRID if heap else Stage.GRID
	if count <= 0:
		count = Tuning.card_stage_rooms[1] if heap else Tuning.card_rooms
	count = clampi(count, 2, grid.x * grid.y)
	# M71c: a layout that cannot hold the special rooms (an elite and a boss two doors or more
	# from the start, the boss behind a single door) is drawn again from the same stream.
	var stage: Stage = null
	for attempt in 60:
		stage = _layout(rng, count, grid)
		if count < MIN_SPECIAL or _assign(stage, rng):
			break
	_loop(stage, rng)
	_depths(stage)
	stage.stage_no = 2 if heap else 1
	stage.biome = "heap" if heap else ""
	var debut := HeapPlan.debuts(stage, rng) if heap else {}
	for r in stage.rooms:
		r.stage_no = stage.stage_no
		r.salt = rng.randi_range(1, 9999)
		_blocks(r, rng)
		_props(r, rng)
		if heap:
			HeapPlan.spawns(r, rng, String(debut.get(r.index, "")))
			HeapPlan.loose_chip(r, rng)
		else:
			_spawns(r, rng)
	return stage


## M85 (PLAN 0.18, owner 2026-12-06): the KEY STAGE, the run's first: stage 1's look. Each epic
## (the virus elite and Tuning.card_elite_adds commons, StageRoom.ELITE) drops a stage key; the start
## room's north wall holds the armory door (its exit_side), shut until Tuning.card_key_stage_keys keys
## are held. No boss, no fountain. The rooms' dressing and spawns are drawn from `rng` as stage 1's
## are, then the stream is wound back (its `state`): the stages after it draw exactly as they did
## before the key stage existed.
## M88 (owner 2026-12-06, friends exe feedback): classic fight rooms too. Six rooms on KEY_GRID
## (KEY_ROOMS): the start in the middle of the top row, a classic room on each side of it and one
## south of it, an epic room at each end of the row behind its classic room.
## M115 (owner 2026-12-10): THE BOOT SECTOR ("boot", KitBoot): the west wing is the hardware wing,
## the east wing the weapons wing, the south room the pit stop (StageRoom.wing). The start room
## has no interior blocks (its floor carries the two key traces to the armory door); its draws
## are still made (the stream stays in step).
const KEY_GRID := Vector2i(5, 2)
const KEY_EXIT := "n"
## [cell, kind, the room it opens from (index), the side of that room]; index 0 is the start.
const KEY_ROOMS := [
	[Vector2i(2, 0), StageRoom.START, -1, ""],
	[Vector2i(1, 0), StageRoom.NORMAL, 0, "w"],
	[Vector2i(0, 0), StageRoom.ELITE, 1, "w"],
	[Vector2i(3, 0), StageRoom.NORMAL, 0, "e"],
	[Vector2i(4, 0), StageRoom.ELITE, 3, "e"],
	[Vector2i(2, 1), StageRoom.NORMAL, 0, "s"],
]
## M115: each room's wing, by index (StageRoom.wing).
const KEY_WINGS: Array[String] = ["", "w", "w", "e", "e", "s"]


static func key_stage(rng: RandomNumberGenerator) -> Stage:
	var keep := rng.state
	var stage := Stage.new()
	stage.grid = KEY_GRID
	stage.stage_no = 0
	stage.biome = "boot"   # M115: THE BOOT SECTOR's BIOS look
	stage.keys_needed = Tuning.card_key_stage_keys
	for i in KEY_ROOMS.size():
		var q: Array = KEY_ROOMS[i]
		var r := StageRoom.new()
		r.index = i
		r.stage_no = 0
		r.cell = q[0]
		r.kind = q[1]
		r.wing = KEY_WINGS[i]
		stage.rooms.append(r)
		if int(q[2]) >= 0:
			_link(stage, stage.rooms[int(q[2])], r, String(q[3]))
	stage.rooms[0].exit_side = KEY_EXIT
	_depths(stage)
	stage.start = 0
	stage.exit = 0
	for r in stage.rooms:
		r.salt = rng.randi_range(1, 9999)
		_blocks(r, rng)
		if r.kind == StageRoom.START:
			r.blocks = []   # M115: the key traces' floor (drawn, so the stream stays in step)
		_props(r, rng)
		_spawns(r, rng)
	rng.state = keep
	return stage


## M79a: stage 2's grid (11 rooms; the minimap is drawn for it).
const HEAP_GRID := Vector2i(5, 3)
## M81a: stage 3's grid (13 rooms; the minimap is drawn for it, one row taller than stage 2's).
const KERNEL_GRID := Vector2i(5, 4)


## M81a: stage 3, THE KERNEL, from the same stream in the same order as stage 2 (the layout, the
## special rooms, the loop, the depths, the debuts), then its gravity rooms, then each room's
## dressing, spawns and loose chip.
static func _kernel(rng: RandomNumberGenerator, count := -1) -> Stage:
	var grid := KERNEL_GRID
	if count <= 0:
		count = Tuning.card_stage_rooms[2]
	count = clampi(count, 2, grid.x * grid.y)
	var stage: Stage = null
	for attempt in 60:
		stage = _layout(rng, count, grid)
		if count < MIN_SPECIAL or _assign(stage, rng):
			break
	_loop(stage, rng)
	_depths(stage)
	stage.stage_no = 3
	stage.biome = "kernel"
	var debut := KernelPlan.debuts(stage, rng)
	KernelPlan.gravity(stage, rng)
	for r in stage.rooms:
		r.stage_no = 3
		r.salt = rng.randi_range(1, 9999)
		_blocks(r, rng)
		_props(r, rng)
		KernelPlan.spawns(r, rng, String(debut.get(r.index, "")))
		HeapPlan.loose_chip(r, rng)
	return stage


## M110a: stage 4, THE RASTER (shown as STAGE 5; v21 stages_design.md 2 and 3), from the stream in
## stage 3's order: the layout on the KERNEL's 5 x 4 grid, the special rooms, the loop, the depths,
## the debuts, its two V-SYNC TEAR rooms, then each room's dressing, spawns and loose chip.
static func _raster(rng: RandomNumberGenerator, count := -1) -> Stage:
	var grid := KERNEL_GRID
	if count <= 0:
		count = Tuning.card_stage_rooms[3]
	count = clampi(count, 2, grid.x * grid.y)
	var stage: Stage = null
	for attempt in 60:
		stage = _layout(rng, count, grid)
		if count < MIN_SPECIAL or _assign(stage, rng):
			break
	_loop(stage, rng)
	_depths(stage)
	stage.stage_no = 4
	stage.biome = "raster"
	var debut := RasterPlan.debuts(stage, rng)
	event_rooms(stage, rng, Tuning.card_s4_tear_rooms, "tear")
	for r in stage.rooms:
		r.stage_no = 4
		r.salt = rng.randi_range(1, 9999)
		_blocks(r, rng)
		_props(r, rng)
		RasterPlan.spawns(r, rng, String(debut.get(r.index, "")))
		HeapPlan.loose_chip(r, rng)
	return stage


## M111a: stage 5, THE NETWORK (shown as STAGE 6; v21 stages_design.md 2 and 4), from the stream in
## stage 4's order: the layout on the KERNEL's 5 x 4 grid, the special rooms, the loop, the depths,
## the debuts, its two LAG rooms, then each room's dressing, spawns and loose chip.
static func _network(rng: RandomNumberGenerator, count := -1) -> Stage:
	var grid := KERNEL_GRID
	if count <= 0:
		count = Tuning.card_stage_rooms[4]
	count = clampi(count, 2, grid.x * grid.y)
	var stage: Stage = null
	for attempt in 60:
		stage = _layout(rng, count, grid)
		if count < MIN_SPECIAL or _assign(stage, rng):
			break
	_loop(stage, rng)
	_depths(stage)
	stage.stage_no = 5
	stage.biome = "network"
	var debut := NetworkPlan.debuts(stage, rng)
	event_rooms(stage, rng, Tuning.card_s5_lag_rooms, "lag")
	for r in stage.rooms:
		r.stage_no = 5
		r.salt = rng.randi_range(1, 9999)
		_blocks(r, rng)
		_props(r, rng)
		NetworkPlan.spawns(r, rng, String(debut.get(r.index, "")))
		HeapPlan.loose_chip(r, rng)
	return stage


## M112a: stage 6, THE SOURCE (shown as STAGE 7; v21 stages_design.md 2 and 5), from the stream in
## stage 5's order: the layout on the KERNEL's 5 x 4 grid (15 of its 20 cells: the minimap keeps
## its size), the special rooms, the loop, the depths, the debuts, its two REVERT rooms, then each
## room's dressing, spawns and loose chip.
static func _source(rng: RandomNumberGenerator, count := -1) -> Stage:
	var grid := KERNEL_GRID
	if count <= 0:
		count = Tuning.card_stage_rooms[5]
	count = clampi(count, 2, grid.x * grid.y)
	var stage: Stage = null
	for attempt in 60:
		stage = _layout(rng, count, grid)
		if count < MIN_SPECIAL or _assign(stage, rng):
			break
	_loop(stage, rng)
	_depths(stage)
	stage.stage_no = 6
	stage.biome = "source"
	var debut := SourcePlan.debuts(stage, rng)
	event_rooms(stage, rng, Tuning.card_s6_revert_rooms, "revert")
	for r in stage.rooms:
		r.stage_no = 6
		r.salt = rng.randi_range(1, 9999)
		_blocks(r, rng)
		_props(r, rng)
		SourcePlan.spawns(r, rng, String(debut.get(r.index, "")))
		HeapPlan.loose_chip(r, rng)
	return stage


## M110a: a stage's map-event rooms (stages past THE KERNEL: V-SYNC TEAR, later LAG and REVERT):
## `count` fight rooms, never the first one met (the first in debut order: by depth, then index),
## drawn from the others sorted by index. Sets StageRoom.event; returns the indexes, sorted.
static func event_rooms(stage: Stage, rng: RandomNumberGenerator, count: int, event: String) -> Array[int]:
	var f := KernelPlan.fights(stage)
	var cands: Array[int] = []
	for r in f:
		if r != f[0]:
			cands.append(r.index)
	cands.sort()
	var out: Array[int] = []
	for i in mini(count, cands.size()):
		out.append(cands.pop_at(rng.randi_range(0, cands.size() - 1)))
	out.sort()
	for i in out:
		stage.rooms[i].event = event
	return out


## The fewest rooms a stage with an elite, a fountain and a boss has (start, one fight, them).
const MIN_SPECIAL := 5


## The rooms, grown from the start cell one neighbour at a time: a tree, connected by construction.
static func _layout(rng: RandomNumberGenerator, count: int, grid := Stage.GRID) -> Stage:
	var stage := Stage.new()
	stage.grid = grid
	var sides: Array[String] = ["n", "e", "s", "w"]
	var first := StageRoom.new()
	first.cell = Vector2i(rng.randi_range(0, grid.x - 1), rng.randi_range(0, grid.y - 1))
	stage.rooms.append(first)
	var guard := 0
	while stage.rooms.size() < count and guard < 4000:
		guard += 1
		var from := stage.rooms[rng.randi_range(0, stage.rooms.size() - 1)]
		var side := sides[rng.randi_range(0, 3)]
		var cell: Vector2i = from.cell + Stage.DIRS[side]
		if cell.x < 0 or cell.y < 0 or cell.x >= grid.x or cell.y >= grid.y or stage.room_at(cell) != null:
			continue
		var room := StageRoom.new()
		room.index = stage.rooms.size()
		room.cell = cell
		stage.rooms.append(room)
		_link(stage, from, room, side)
	_depths(stage)
	stage.start = 0
	stage.exit = 0
	for r in stage.rooms:
		r.kind = StageRoom.START if r.index == stage.start else StageRoom.NORMAL
		if r.depth >= stage.rooms[stage.exit].depth and r.index != stage.start:
			stage.exit = r.index
	return stage


## M71c: the special rooms of a tree layout. The boss: the deepest dead end, two doors or more
## from the start (its one door is the boss door; the far side is the way out to the terminal).
## The elite: any other room two doors or more from the start (so the key card never needs the
## boss door). The fountain: off the ways to the boss and to the elite where a room is. False
## when the layout has no place for the boss or the elite.
static func _assign(stage: Stage, rng: RandomNumberGenerator) -> bool:
	var boss := -1
	for r in stage.rooms:
		if r.index != stage.start and r.doors.size() == 1 and r.depth >= 2 and (boss < 0 or r.depth > stage.rooms[boss].depth):
			boss = r.index
	if boss < 0:
		return false
	var elites: Array[int] = []
	for r in stage.rooms:
		if r.index != stage.start and r.index != boss and r.depth >= 2:
			elites.append(r.index)
	if elites.is_empty():
		return false
	var elite := elites[rng.randi_range(0, elites.size() - 1)]
	var to_boss := stage.path(stage.start, boss)
	var to_elite := stage.path(stage.start, elite)
	var tiers: Array = [[], [], []]
	for r in stage.rooms:
		if r.index == stage.start or r.index == boss or r.index == elite:
			continue
		(tiers[2] as Array).append(r.index)
		if not r.index in to_boss:
			(tiers[1] as Array).append(r.index)
			if not r.index in to_elite:
				(tiers[0] as Array).append(r.index)
	var fountain := -1
	for tier: Array in tiers:
		if not tier.is_empty():
			fountain = tier[rng.randi_range(0, tier.size() - 1)]
			break
	if fountain < 0:
		return false
	stage.boss = boss
	stage.elite = elite
	stage.fountain = fountain
	stage.exit = boss
	stage.rooms[boss].kind = StageRoom.BOSS
	stage.rooms[elite].kind = StageRoom.ELITE
	stage.rooms[fountain].kind = StageRoom.FOUNTAIN
	# M89.2 (owner 2026-12-06): no far door to the armory any more: after the boss a teleporter
	# appears in the room (CardGame._tele_tick). The KEY STAGE and the tutorial keep their exit doors.
	return true


## One more door between two neighbours, sometimes: a loop to walk. Never into the boss room
## (it has one way in), never from the start into the elite's.
static func _loop(stage: Stage, rng: RandomNumberGenerator) -> void:
	var spare: Array = []
	for a in stage.rooms:
		for side: String in ["e", "s"]:
			var b := stage.room_at(a.cell + Stage.DIRS[side])
			if b == null or a.doors.has(side):
				continue
			if a.index == stage.boss or b.index == stage.boss:
				continue
			if (a.index == stage.start and b.index == stage.elite) or (b.index == stage.start and a.index == stage.elite):
				continue
			spare.append([a.index, b.index, side])
	var roll := rng.randf()
	var pick_at := rng.randi_range(0, maxi(0, spare.size() - 1))
	if not spare.is_empty() and roll < 0.5:
		var pick: Array = spare[pick_at]
		_link(stage, stage.rooms[pick[0]], stage.rooms[pick[1]], pick[2])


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
		if room.kind == StageRoom.BOSS:
			continue   # the arena is bare
		if key == "bm" and room.sides().has("s"):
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
## floor tile away from every door and from the others. M71c: the elite's room is the elite in
## the middle and a few commons around it; the boss's room is the boss alone.
static func _spawns(room: StageRoom, rng: RandomNumberGenerator) -> void:
	if room.stage_no == 2:
		HeapPlan.spawns(room, rng, "")   # M79a: a room the Path module deals in stage 2
		return
	if room.stage_no == 3:
		KernelPlan.spawns(room, rng, "")   # M81a: ...and in stage 3
		return
	if room.stage_no == 4:
		RasterPlan.spawns(room, rng, "")   # M110a: ...and in stage 4
		return
	if room.stage_no == 5:
		NetworkPlan.spawns(room, rng, "")   # M111a: ...and in stage 5
		return
	if room.stage_no == 6:
		SourcePlan.spawns(room, rng, "")   # M112a: ...and in stage 6
		return
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var n := 0
	var taken: Array[Vector2i] = []
	match room.kind:
		StageRoom.NORMAL:
			n = Tuning.card_room_enemies + (room.depth - 1) * Tuning.card_room_enemies_per_depth + rng.randi_range(0, 1)
			if room.stage_no == 1:
				n = roundi(n * Tuning.card_s1_enemies)   # M103: shown STAGE 2 a little fuller
			n = clampi(n, 1, Tuning.card_room_enemies_max + (1 if room.stage_no == 1 else 0))
		StageRoom.ELITE:
			room.spawns.append([StageRoom.ELITE, mid.x, mid.y])
			taken.append(mid)
			n = Tuning.card_elite_adds
		StageRoom.BOSS:
			room.spawns.append(["boss", mid.x, mid.y - 2])
			return
		_:
			return
	var total := 0
	for f: Array in FOES:
		total += int(f[1])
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
			if _free(room, c, taken) and (room.kind != StageRoom.ELITE or Vector2(c - mid).length() >= 5.0):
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
	for side: String in room.sides():
		var f: Vector2i = fronts[side]
		if Vector2(c - f).length() < 6.0:
			return false
	return true
