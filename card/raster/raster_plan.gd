class_name RasterPlan
extends RefCounted
## M110a (v21 stages_design.md 2 and 3): what stage 4's rooms hold (THE RASTER, shown as STAGE 5),
## drawn by StageGen from the stage's stream (the run's director_rng; the Path module passes
## pick_rng), as KernelPlan does for stage 3. The only draws of the stage 4 enemies are here: their
## behaviours run on fixed cycles.
##   - Debut rooms: the first fight rooms (by depth, then index) each bring one new kind, alone plus
##     two beetles. Which kind comes first is one shuffle of the five.
##   - The other fight rooms mix: Tuning.card_s4_share of 100 draws are a stage 4 kind, a stage 3
##     kind, a stage 2 kind, the rest beetle, bomb or glitch; at most 4 kinds a room, at most one
##     floor-pattern enemy (a rootkit, a leak or a pointer), one each of the kinds that shape a room
##     (KernelPlan's, a dead pixel cluster, a shader), at most two each of the others new here.
##   - Enemies: stage 1's count times Tuning.card_s4_enemies, one more from depth card_s4_deep
##     (a dead pixel cluster counts CLUSTER bodies, a pair of racers 2).
##   - V-SYNC TEAR rooms: StageGen.event_rooms.

const KINDS: Array[String] = ["overheat", "zfighter", "tear", "deadpx", "shader", "raytracer"]   # M158a: + the sniper turret (no cap a room: owner 2026-12-18)
const OLD := [["beetle", 34], ["bomb", 12], ["glitch", 12]]
const ONE_EACH: Array[String] = ["deadpx", "shader"]
const TWO_EACH: Array[String] = ["overheat", "zfighter", "tear"]
const MAX_KINDS := 4
const CLUSTER := 3                   ## what a dead pixel cluster counts for in a room's enemies


## The debut plan: room index -> the kind it brings first.
static func debuts(stage: Stage, rng: RandomNumberGenerator) -> Dictionary:
	var order: Array[String] = []
	var left := KINDS.duplicate()
	while not left.is_empty():
		order.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	var f := KernelPlan.fights(stage)
	var out := {}
	for i in mini(order.size(), f.size()):
		out[f[i].index] = order[i]
	return out


static func bodies(id: String) -> int:
	return CLUSTER if id == "deadpx" else HeapPlan.bodies(id)


## A room's spawn list: [[id, col, row]] (StageRoom.spawns). `debut`: the kind this room brings
## first ("" a mixed room). M110a: the elite's and the boss's rooms hold "elite" and "boss" as
## every stage's do (CardFoes.spawn says what stands in for them until M110b).
static func spawns(room: StageRoom, rng: RandomNumberGenerator, debut: String) -> void:
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var taken: Array[Vector2i] = []
	var ids: Array[String] = []
	match room.kind:
		StageRoom.NORMAL, StageRoom.CACHE:
			var n := Tuning.card_room_enemies + (room.depth - 1) * Tuning.card_room_enemies_per_depth + rng.randi_range(0, 1)
			n = roundi(n * Tuning.card_s4_enemies) + (1 if room.depth >= Tuning.card_s4_deep else 0)
			n = clampi(n, 1, Tuning.card_s4_enemies_max)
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
			var c := Sniper.pick(id, rng, attempt) if Sniper.places(id) else Vector2i(rng.randi_range(3, StageRoom.cols - 4), rng.randi_range(4, StageRoom.rows - 4))   # M158: a sniper's own spots
			if StageGen._free(room, c, taken) and (room.kind != StageRoom.ELITE or Vector2(c - mid).length() >= 5.0):
				spot = c
				break
		if spot.x < 0:
			continue
		taken.append(spot)
		room.spawns.append([id, spot.x, spot.y])


## One more `id` keeps the room's rules (KernelPlan's, then this stage's).
static func _allowed(out: Array[String], id: String) -> bool:
	if not KernelPlan._allowed(out, id):
		return false
	if id in ONE_EACH and out.has(id):
		return false
	return not (id in TWO_EACH and out.count(id) >= 2)


## A mixed room's ids, `n` bodies or a little more (a pair or a cluster at the end).
static func mixed(rng: RandomNumberGenerator, n: int) -> Array[String]:
	var out: Array[String] = []
	var kinds: Array[String] = []
	var total := 0
	for f: Array in OLD:
		total += int(f[1])
	var share: Array[int] = Tuning.card_s4_share
	var have := 0
	var guard := 0
	while have < n and guard < 60:
		guard += 1
		var id := ""
		var roll := rng.randi_range(0, 99)
		if roll < share[0]:
			id = KINDS[rng.randi_range(0, KINDS.size() - 1)]
		elif roll < share[0] + share[1]:
			id = KernelPlan.KINDS[rng.randi_range(0, KernelPlan.KINDS.size() - 1)]
		elif roll < share[0] + share[1] + share[2]:
			id = KernelPlan.HEAP_KINDS[rng.randi_range(0, KernelPlan.HEAP_KINDS.size() - 1)]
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
