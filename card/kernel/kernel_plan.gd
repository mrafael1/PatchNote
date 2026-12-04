class_name KernelPlan
extends RefCounted
## M81a (v15 stages_design.md 2 and 4): what stage 3's rooms hold, drawn by StageGen from the
## stage's stream (the run's director_rng; the Path module passes pick_rng), as HeapPlan does for
## stage 2. The only draws of the stage 3 enemies are here: their behaviours run on fixed cycles.
##   - Debut rooms: the first fight rooms (by depth, then index) each bring one new kind, alone plus
##     two beetles. Which kind comes first is one shuffle of the four.
##   - The other fight rooms mix: Tuning.card_s3_share[0] of 100 draws are a stage 3 kind,
##     card_s3_share[1] a stage 2 kind, the rest beetle, bomb or glitch; at most 4 kinds a room, at
##     most one floor-pattern enemy (a rootkit, a leak or a pointer), one each of the others that
##     shape a room (racers, collector, fork, jammer, well).
##   - Enemies: stage 1's count times Tuning.card_s3_enemies, one more from depth card_s3_deep.
##   - GRAVITY BUG: Tuning.card_s3_gravity_rooms fight rooms, never the first one, drawn from the
##     fight rooms sorted by index. (The hacked mimic's loose chips: HeapPlan.loose_chip.)

const KINDS: Array[String] = ["rootkit", "stack", "jammer", "gwell"]
const HEAP_KINDS: Array[String] = ["leak", "racers", "collector", "fork", "pointer"]
const OLD := [["beetle", 34], ["bomb", 12], ["glitch", 12]]
const FLOOR_KINDS: Array[String] = ["rootkit", "leak", "pointer"]
const ONE_EACH: Array[String] = ["racers", "collector", "fork", "jammer", "gwell"]
const MAX_KINDS := 4


## The fight rooms in debut order: by depth, then index.
static func fights(stage: Stage) -> Array[StageRoom]:
	var out: Array[StageRoom] = []
	for r in stage.rooms:
		if r.kind == StageRoom.NORMAL:
			out.append(r)
	out.sort_custom(func(a: StageRoom, b: StageRoom) -> bool: return a.depth < b.depth or (a.depth == b.depth and a.index < b.index))
	return out


## The debut plan: room index -> the kind it brings first.
static func debuts(stage: Stage, rng: RandomNumberGenerator) -> Dictionary:
	var order: Array[String] = []
	var left := KINDS.duplicate()
	while not left.is_empty():
		order.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	var f := fights(stage)
	var out := {}
	for i in mini(order.size(), f.size()):
		out[f[i].index] = order[i]
	return out


## GRAVITY BUG rooms: Tuning.card_s3_gravity_rooms fight rooms, never the first one met (the
## first in debut order); the others drawn from the list sorted by index. Sets StageRoom.gravity.
static func gravity(stage: Stage, rng: RandomNumberGenerator) -> Array[int]:
	var f := fights(stage)
	var cands: Array[int] = []
	for r in f:
		if r != f[0]:
			cands.append(r.index)
	cands.sort()
	var out: Array[int] = []
	for i in mini(Tuning.card_s3_gravity_rooms, cands.size()):
		out.append(cands.pop_at(rng.randi_range(0, cands.size() - 1)))
	out.sort()
	for i in out:
		stage.rooms[i].gravity = true
	return out


static func bodies(id: String) -> int:
	return HeapPlan.bodies(id)


## A room's spawn list: [[id, col, row]] (StageRoom.spawns). `debut`: the kind this room brings
## first ("" a mixed room).
static func spawns(room: StageRoom, rng: RandomNumberGenerator, debut: String) -> void:
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var taken: Array[Vector2i] = []
	var ids: Array[String] = []
	match room.kind:
		StageRoom.NORMAL, StageRoom.CACHE:
			var n := Tuning.card_room_enemies + (room.depth - 1) * Tuning.card_room_enemies_per_depth + rng.randi_range(0, 1)
			n = roundi(n * Tuning.card_s3_enemies) + (1 if room.depth >= Tuning.card_s3_deep else 0)
			n = clampi(n, 1, Tuning.card_s3_enemies_max)
			if debut != "":
				ids.append_array([debut, "beetle", "beetle"])
			else:
				ids = mixed(rng, n)
		StageRoom.ELITE:
			room.spawns.append([StageRoom.ELITE, mid.x, mid.y])
			taken.append(mid)
			ids = mixed(rng, Tuning.card_elite_adds)
		StageRoom.BOSS:
			room.spawns.append(["boss", mid.x, mid.y - 2])
			return
		_:
			return
	for id in ids:
		var spot := Vector2i(-1, -1)
		for attempt in 60:
			var c := Vector2i(rng.randi_range(3, StageRoom.cols - 4), rng.randi_range(4, StageRoom.rows - 4))
			if StageGen._free(room, c, taken) and (room.kind != StageRoom.ELITE or Vector2(c - mid).length() >= 5.0):
				spot = c
				break
		if spot.x < 0:
			continue
		taken.append(spot)
		room.spawns.append([id, spot.x, spot.y])


## One more `id` keeps the room's rules: one floor-pattern enemy, one each of the room shapers.
static func _allowed(out: Array[String], id: String) -> bool:
	var floor_n := 0
	for k in FLOOR_KINDS:
		floor_n += out.count(k)
	return not ((id in FLOOR_KINDS and floor_n >= 1) or (id in ONE_EACH and out.has(id)))


## A mixed room's ids, `n` bodies or one more (a pair at the end).
static func mixed(rng: RandomNumberGenerator, n: int) -> Array[String]:
	var out: Array[String] = []
	var kinds: Array[String] = []
	var total := 0
	for f: Array in OLD:
		total += int(f[1])
	var have := 0
	var guard := 0
	while have < n and guard < 60:
		guard += 1
		var id := ""
		var roll := rng.randi_range(0, 99)
		if roll < Tuning.card_s3_share[0]:
			id = KINDS[rng.randi_range(0, KINDS.size() - 1)]
		elif roll < Tuning.card_s3_share[0] + Tuning.card_s3_share[1]:
			id = HEAP_KINDS[rng.randi_range(0, HEAP_KINDS.size() - 1)]
		else:
			var w := rng.randi_range(0, total - 1)
			id = String(OLD[0][0])
			for f: Array in OLD:
				if w < int(f[1]):
					id = f[0]
					break
				w -= int(f[1])
		if not _allowed(out, id):
			id = "beetle"
		if not kinds.has(id) and kinds.size() >= MAX_KINDS:
			# At most 4 kinds a room: the first kind already in it that can come again.
			id = ""
			for k in kinds:
				if _allowed(out, k):
					id = k
					break
			if id == "":
				continue
		if not kinds.has(id):
			kinds.append(id)
		out.append(id)
		have += bodies(id)
	return out
