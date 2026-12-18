class_name NetworkPlan
extends RefCounted
## M111a (v21 stages_design.md 2 and 4): what stage 5's rooms hold (THE NETWORK, shown as STAGE 6),
## drawn by StageGen from the stage's stream (the run's director_rng; the Path module passes
## pick_rng), as RasterPlan does for stage 4. The only draws of the stage 5 enemies are here: their
## behaviours run on fixed cycles.
##   - Debut rooms: the first fight rooms (by depth, then index) each bring one new kind, alone plus
##     two beetles. Which kind comes first is one shuffle of the five.
##   - The other fight rooms mix: Tuning.card_s5_share of 100 draws are a stage 5 kind, a stage 4
##     kind, a stage 3 kind, the rest a stage 2 kind (a kind the room's rules refuse becomes a
##     beetle); at most 4 kinds a room, the earlier stages' rules (RasterPlan's), one botnet and
##     one phisher, at most two each of the others new here.
##   - Enemies: stage 1's count times Tuning.card_s5_enemies, one more from depth card_s5_deep
##     (a botnet counts BOTNET bodies, a dead pixel cluster 3, a pair of racers 2).
##   - LAG rooms: StageGen.event_rooms.

const KINDS: Array[String] = ["ping", "botnet", "firewall", "phisher", "lagspike", "scanner", "reroute"]   # M158b-c: + the snipers (no cap a room: owner 2026-12-18)
const ONE_EACH: Array[String] = ["botnet", "phisher"]
const TWO_EACH: Array[String] = ["ping", "firewall", "lagspike"]
const MAX_KINDS := 4
const BOTNET := 4                    ## what a botnet counts for in a room's enemies (the master and its bots)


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


## M158c: the relay crossings' rows and columns (tiles): where KitNetwork draws the cable trays
## (test_m158 holds the two the same; gameplay never reads the skins).
static func relay_rows(rows: int) -> Array:
	return range(4, rows - 2, 5)


static func relay_cols(cols: int) -> Array:
	return range(6, cols - 3, 9)


static func bodies(id: String) -> int:
	return BOTNET if id == "botnet" else RasterPlan.bodies(id)


## A room's spawn list: [[id, col, row]] (StageRoom.spawns). `debut`: the kind this room brings
## first ("" a mixed room). The elite's and the boss's rooms hold "elite" and "boss" as every
## stage's do (CardFoes.spawn says what stands in for them until M111b).
static func spawns(room: StageRoom, rng: RandomNumberGenerator, debut: String) -> void:
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var taken: Array[Vector2i] = []
	var ids: Array[String] = []
	match room.kind:
		StageRoom.NORMAL, StageRoom.CACHE:
			var n := Tuning.card_room_enemies + (room.depth - 1) * Tuning.card_room_enemies_per_depth + rng.randi_range(0, 1)
			n = roundi(n * Tuning.card_s5_enemies) + (1 if room.depth >= Tuning.card_s5_deep else 0)
			n = clampi(n, 1, Tuning.card_s5_enemies_max)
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


## One more `id` keeps the room's rules (the earlier stages', then this stage's).
static func _allowed(out: Array[String], id: String) -> bool:
	if not RasterPlan._allowed(out, id):
		return false
	if id in ONE_EACH and out.has(id):
		return false
	return not (id in TWO_EACH and out.count(id) >= 2)


## A mixed room's ids, `n` bodies or a little more (a pair, a cluster or a botnet at the end).
static func mixed(rng: RandomNumberGenerator, n: int) -> Array[String]:
	var out: Array[String] = []
	var kinds: Array[String] = []
	var share: Array[int] = Tuning.card_s5_share
	var have := 0
	var guard := 0
	while have < n and guard < 60:
		guard += 1
		var id := ""
		var roll := rng.randi_range(0, 99)
		if roll < share[0]:
			id = KINDS[rng.randi_range(0, KINDS.size() - 1)]
		elif roll < share[0] + share[1]:
			id = RasterPlan.KINDS[rng.randi_range(0, RasterPlan.KINDS.size() - 1)]
		elif roll < share[0] + share[1] + share[2]:
			id = KernelPlan.KINDS[rng.randi_range(0, KernelPlan.KINDS.size() - 1)]
		else:
			id = KernelPlan.HEAP_KINDS[rng.randi_range(0, KernelPlan.HEAP_KINDS.size() - 1)]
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
