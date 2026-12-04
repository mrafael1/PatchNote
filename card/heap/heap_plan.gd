class_name HeapPlan
extends RefCounted
## M79a (v15 stages_design.md 2 and 3.2): what stage 2's rooms hold, drawn by StageGen from the
## stage's stream (the run's director_rng; the Path module passes pick_rng). The only draws of the
## stage 2 enemies are here: their behaviours run on fixed cycles.
##   - Debut rooms: the first fight rooms (by depth, then index) each bring one new kind, alone
##     plus two beetles. Which kind comes first is one shuffle of the five.
##   - The other fight rooms mix: Tuning.card_s2_heap_share of 100 draws are a stage 2 kind,
##     the rest beetle, trojan, bomb or spy (stage 1's weights); 2 or 3 kinds a room, at most
##     one floor-pattern enemy (a leak or a pointer), one fork, one collector, one pair of racers.
##   - Enemies: stage 1's count times Tuning.card_s2_enemies (a pair of racers counts 2).
##   - One fight room in Tuning.card_s2_chip_rooms holds a loose chip; one chip in
##     Tuning.card_s2_mimic_chips is a mimic.

const KINDS: Array[String] = ["leak", "racers", "collector", "fork", "pointer"]
const OLD := [["beetle", 34], ["trojan", 8], ["bomb", 12], ["spy", 18]]
const FLOOR_KINDS: Array[String] = ["leak", "pointer"]
const ONE_EACH: Array[String] = ["racers", "collector", "fork"]


## The debut plan: room index -> the kind it brings first.
static func debuts(stage: Stage, rng: RandomNumberGenerator) -> Dictionary:
	var order: Array[String] = []
	var left := KINDS.duplicate()
	while not left.is_empty():
		order.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	var fights: Array[StageRoom] = []
	for r in stage.rooms:
		if r.kind == StageRoom.NORMAL:
			fights.append(r)
	fights.sort_custom(func(a: StageRoom, b: StageRoom) -> bool: return a.depth < b.depth or (a.depth == b.depth and a.index < b.index))
	var out := {}
	for i in mini(order.size(), fights.size()):
		out[fights[i].index] = order[i]
	return out


## Bodies a spawn entry brings (the racers come as a pair).
static func bodies(id: String) -> int:
	return 2 if id == "racers" else 1


## A room's spawn list: [[id, col, row]] (StageRoom.spawns). `debut`: the kind this room brings
## first ("" a mixed room).
static func spawns(room: StageRoom, rng: RandomNumberGenerator, debut: String) -> void:
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var taken: Array[Vector2i] = []
	var ids: Array[String] = []
	match room.kind:
		StageRoom.NORMAL, StageRoom.CACHE:
			var n := Tuning.card_room_enemies + (room.depth - 1) * Tuning.card_room_enemies_per_depth + rng.randi_range(0, 1)
			n = clampi(roundi(n * Tuning.card_s2_enemies), 1, Tuning.card_s2_enemies_max)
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


## A mixed room's ids, `n` bodies or one more (a pair at the end).
static func mixed(rng: RandomNumberGenerator, n: int) -> Array[String]:
	var out: Array[String] = []
	var kinds: Array[String] = []
	var total := 0
	for f: Array in OLD:
		total += int(f[1])
	var have := 0
	var guard := 0
	while have < n and guard < 40:
		guard += 1
		var id := ""
		if rng.randi_range(0, 99) < Tuning.card_s2_heap_share:
			id = KINDS[rng.randi_range(0, KINDS.size() - 1)]
			var floor_n := out.count("leak") + out.count("pointer")
			if (id in FLOOR_KINDS and floor_n >= 1) or (id in ONE_EACH and out.has(id)):
				id = "beetle"
		else:
			var roll := rng.randi_range(0, total - 1)
			id = String(OLD[0][0])
			for f: Array in OLD:
				if roll < int(f[1]):
					id = f[0]
					break
				roll -= int(f[1])
		if not kinds.has(id) and kinds.size() >= 3:
			id = kinds[0]   # 2 or 3 kinds a room
		if not kinds.has(id):
			kinds.append(id)
		out.append(id)
		have += bodies(id)
	return out


## Stage 2's loose chip: one fight room in Tuning.card_s2_chip_rooms holds one on a free tile;
## one in Tuning.card_s2_mimic_chips of those is a mimic. `pick` chooses the module (or the look
## a mimic wears) when the room is first entered.
static func loose_chip(room: StageRoom, rng: RandomNumberGenerator) -> void:
	if room.kind != StageRoom.NORMAL:
		return
	if rng.randi_range(0, Tuning.card_s2_chip_rooms - 1) != 0:
		return
	var mimic := rng.randi_range(0, Tuning.card_s2_mimic_chips - 1) == 0
	var pick := rng.randi_range(0, 9999)
	var taken: Array[Vector2i] = []
	for s: Array in room.spawns:
		taken.append(Vector2i(int(s[1]), int(s[2])))
	for attempt in 60:
		var c := Vector2i(rng.randi_range(3, StageRoom.cols - 4), rng.randi_range(4, StageRoom.rows - 4))
		if StageGen._free(room, c, taken):
			room.loose = {"mimic": mimic, "pick": pick, "col": c.x, "row": c.y}
			return
