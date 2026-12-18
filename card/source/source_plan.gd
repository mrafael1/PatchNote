class_name SourcePlan
extends RefCounted
## M112a (v21 stages_design.md 2 and 5): what stage 6's rooms hold (THE SOURCE, shown as STAGE 7),
## drawn by StageGen from the stage's stream (the run's director_rng; the Path module passes
## pick_rng), as NetworkPlan does for stage 5. The only draws of the stage 6 enemies are here:
## their behaviours run on fixed cycles.
##   - Debut rooms: the first fight rooms (by depth, then index) each bring one new kind, alone
##     plus two DEPRECATED. Which kind comes first is one shuffle of the five.
##   - The other fight rooms mix: Tuning.card_s6_share of 100 draws are a stage 6 kind (OWN: the
##     four that are not DEPRECATED), a stage 5 kind, a stage 4 kind, the rest a DEPRECATED (a
##     kind the room's rules refuse becomes a DEPRECATED); at most 4 kinds a room, the earlier
##     stages' rules (NetworkPlan's), one null and one loop, at most two merge conflicts and two
##     todos.
##   - Enemies: stage 1's count times Tuning.card_s6_enemies, one more from depth card_s6_deep
##     (a loop counts LOOP bodies, a merge conflict 2, a botnet 4, a dead pixel cluster 3).
##   - REVERT rooms: StageGen.event_rooms.

const KINDS: Array[String] = ["null", "loop", "merge", "todo", "deprecated"]
const OWN: Array[String] = ["null", "loop", "merge", "todo"]
const ONE_EACH: Array[String] = ["null", "loop"]
const TWO_EACH: Array[String] = ["merge", "todo"]
const FILLER := "deprecated"
const MAX_KINDS := 4
## M158: the NETWORK kinds SOURCE draws: all but REROUTE (it lives on NETWORK's cable trays; the
## two static snipers come back here, owner 2026-12-18).
const NET_KINDS: Array[String] = ["ping", "botnet", "firewall", "phisher", "lagspike", "scanner"]
const LOOP := 6                      ## what a loop counts for in a room's enemies (the core and its bugs)
const MERGE := 2                     ## ...and a merge conflict (its two halves)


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
	return LOOP if id == "loop" else (MERGE if id == "merge" else NetworkPlan.bodies(id))


## A room's spawn list: [[id, col, row]] (StageRoom.spawns). `debut`: the kind this room brings
## first ("" a mixed room). The elite's and the boss's rooms hold "elite" and "boss" as every
## stage's do (M112b: THE LINTER and THE COMPILER); the elite's room also holds one of
## CardFoes.PAIR_ELITES.
static func spawns(room: StageRoom, rng: RandomNumberGenerator, debut: String) -> void:
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var taken: Array[Vector2i] = []
	var ids: Array[String] = []
	match room.kind:
		StageRoom.NORMAL, StageRoom.CACHE:
			var n := Tuning.card_room_enemies + (room.depth - 1) * Tuning.card_room_enemies_per_depth + rng.randi_range(0, 1)
			n = roundi(n * Tuning.card_s6_enemies) + (1 if room.depth >= Tuning.card_s6_deep else 0)
			n = clampi(n, 1, Tuning.card_s6_enemies_max)
			if debut != "":
				ids.append_array([debut, FILLER, FILLER])
			else:
				ids = mixed(rng, n)
		StageRoom.ELITE:
			# M112b (owner review 2026-12-10): THE LINTER and one elite of an earlier stage, six
			# tiles apart. Which one: the room's salt (drawn from the stage's stream just before), so
			# no other draw of the stage moves.
			var lint := Vector2i(mid.x - 3, mid.y)
			var pair := Vector2i(mid.x + 3, mid.y)
			room.spawns.append([StageRoom.ELITE, lint.x, lint.y])
			room.spawns.append([CardFoes.PAIR_ELITES[posmod(room.salt, CardFoes.PAIR_ELITES.size())], pair.x, pair.y])
			taken.append(lint)
			taken.append(pair)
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
	if not NetworkPlan._allowed(out, id):
		return false
	if id in ONE_EACH and out.has(id):
		return false
	return not (id in TWO_EACH and out.count(id) >= 2)


## A mixed room's ids, `n` bodies or a little more (a loop, a pair, a cluster or a botnet at the end).
static func mixed(rng: RandomNumberGenerator, n: int) -> Array[String]:
	var out: Array[String] = []
	var kinds: Array[String] = []
	var share: Array[int] = Tuning.card_s6_share
	var have := 0
	var guard := 0
	while have < n and guard < 60:
		guard += 1
		var id := ""
		var roll := rng.randi_range(0, 99)
		if roll < share[0]:
			id = OWN[rng.randi_range(0, OWN.size() - 1)]
		elif roll < share[0] + share[1]:
			id = NET_KINDS[rng.randi_range(0, NET_KINDS.size() - 1)]
		elif roll < share[0] + share[1] + share[2]:
			id = RasterPlan.KINDS[rng.randi_range(0, RasterPlan.KINDS.size() - 1)]
		else:
			id = FILLER
		if not _allowed(out, id):
			id = FILLER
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
