extends CardModule
## CRATES (LOOT): a fight room holds 1 to Tuning.card_crates_max loot crates on free floor
## tiles (how many, where and what is in each: RunState.loot_rng, drawn once a room, the first
## time it is entered with the module). A crate is solid; a shot or a blast breaks it. Inside:
## bits, a heart, or a buff that lasts until the room is left: "feet" (move faster) or "hands"
## (reload quicker).
## Ejected: the crates still standing go and the buffs end; what was picked up stays.
## M74: what a crate holds is drawn when it BREAKS (a luck draw: CardGame.luck_roll on
## RunState.loot_rng), so its state and the Lucky 7 module count at that moment.
## States: PROTOTYPE one crate a room, bits or a heart only; 1.0 up to the max, buffs too;
## OVERCLOCKED a broken crate also blasts the enemies near it (Tuning.card_crate_blast_*).

const KINDS: Array[String] = ["bits", "heart", "feet", "hands"]
const ALL := "all"           ## the jackpot: bits, a heart and a buff
const SCORE := {"bits": 0.0, "feet": 1.0, "hands": 1.0, "heart": 2.0, "all": 3.0}

var broken := 0
var blasts := 0              ## crates that blew (overclocked)
var last := ""               ## what the last broken crate held
var buffs := 0               ## buffs given so far
var buff := ""               ## the last buff still running ("" none)
var _nodes: Array[CardCrate] = []
var _open_until := -1.0
var _feet := false
var _hands := false


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


func on_slot() -> void:
	EventBus.projectile_hit_wall.connect(_on_wall)
	EventBus.explosion.connect(_on_blast)
	_show(game.room())


func on_eject() -> void:
	EventBus.projectile_hit_wall.disconnect(_on_wall)
	EventBus.explosion.disconnect(_on_blast)
	_clear_nodes()
	_end_buffs()


func on_room_entered(room: StageRoom) -> void:
	_end_buffs()
	_show(room)


func _clear_nodes() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes = []


func _end_buffs() -> void:
	_feet = false
	_hands = false
	buff = ""
	if is_instance_valid(game.player):
		game.player.set(&"speed_mult", 1.0)
	game.reload_mult = 1.0


func on_state_changed() -> void:
	_show(game.room())


## The crates of `room`: [[col, row, kind, broken]], dealt the first time (fight rooms only).
## `kind` is "" until the crate breaks (a test or a tool may set it before).
func crates_of(room: StageRoom) -> Array:
	var memo := _memo()
	if memo.has(room.index):
		return memo[room.index]
	var list: Array = []
	if room.kind == StageRoom.NORMAL or room.kind == StageRoom.ELITE:
		var tiles := _tiles(room)
		var n := RunState.loot_rng.randi_range(1, maxi(1, Tuning.card_crates_max))
		for i in n:
			var at := RunState.loot_rng.randi_range(0, 9999)
			if tiles.is_empty():
				continue
			var c: Vector2i = tiles.pop_at(at % tiles.size())
			tiles = tiles.filter(func(t: Vector2i) -> bool: return absi(t.x - c.x) + absi(t.y - c.y) >= 3)
			list.append([c.x, c.y, "", false])
	memo[room.index] = list
	return list


## Free floor tiles of a room, row by row: off the blocks, the doors' fronts, the spawns, the
## room's middle, the AI's offer spot and the player.
func _tiles(room: StageRoom) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var keep: Array[Vector2i] = [mid, game._offer_tile()]
	if is_instance_valid(game.player):
		keep.append(Vector2i((game.player.global_position / Tuning.TILE).floor()))
	var fronts := {"n": Vector2i(StageRoom.door_col(), 2), "s": Vector2i(StageRoom.door_col(), StageRoom.rows - 2),
		"w": Vector2i(1, StageRoom.door_row()), "e": Vector2i(StageRoom.cols - 2, StageRoom.door_row())}
	for row in range(4, StageRoom.rows - 3):
		for col in range(3, StageRoom.cols - 3):
			var c := Vector2i(col, row)
			var free := true
			for b: Array in room.blocks:
				if Rect2i(b[0] - 1, b[1] - 1, b[2] + 2, b[3] + 2).has_point(c):
					free = false
			for s: Array in room.spawns:
				if absi(int(s[1]) - col) + absi(int(s[2]) - row) < 2:
					free = false
			for q in keep:
				if absi(q.x - col) + absi(q.y - row) < 4:
					free = false
			for side: String in room.sides():
				if Vector2(c - (fronts[side] as Vector2i)).length() < 5.0:
					free = false
			if free:
				out.append(c)
	return out


func _show(room: StageRoom) -> void:
	_clear_nodes()
	var list := crates_of(room)
	for i in mini(list.size(), shown_max()):
		var q: Array = list[i]
		if bool(q[3]):
			continue
		var n := CardCrate.new()
		n.name = "Crate%d" % i
		n.index = i
		n.position = StageRoom.tile_center(int(q[0]), int(q[1])).round()
		game.world.add_child(n)
		_nodes.append(n)


## Crates of a room's list that stand (a prototype shows the first one only).
func shown_max() -> int:
	return 1 if state == PROTOTYPE else 99


## One crate's content, a luck draw on RunState.loot_rng: "bits", "heart", or (1.0 and up) a
## buff; the jackpot is ALL.
func content() -> String:
	var buffs := state >= ONE
	return String(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> String:
		var roll := rng.randf()
		if roll < Tuning.card_crate_heart:
			return "heart"
		if buffs and roll < Tuning.card_crate_heart + Tuning.card_crate_buff:
			return "feet" if int(roll * 1000.0) % 2 == 0 else "hands"
		return "bits", func(v: Variant) -> float: return float(SCORE.get(String(v), 0.0)), ALL))


## Crates still standing in the room shown now.
func standing() -> Array[CardCrate]:
	var out: Array[CardCrate] = []
	for n in _nodes:
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _on_wall(projectile: Node, pos: Vector2, _normal: Vector2) -> void:
	if not is_instance_valid(projectile) or projectile.get(&"faction") != &"player":
		return
	for n in standing():
		if n.rect().grow(8.0).has_point(pos):
			break_crate(n)
			return


func _on_blast(pos: Vector2, radius: float) -> void:
	for n in standing():
		if n.position.distance_to(pos) <= radius + 20.0:
			break_crate(n)


## A crate breaks and gives what it holds.
func break_crate(n: CardCrate) -> void:
	var list := crates_of(game.room())
	if n.index < 0 or n.index >= list.size() or bool(list[n.index][3]):
		return
	list[n.index][3] = true
	broken += 1
	_open_until = RunState.real_time() + 0.6
	var kind := String(list[n.index][2])
	if kind == "":
		kind = content()
	if state == PROTOTYPE and (kind == "feet" or kind == "hands"):
		kind = "bits"
	list[n.index][2] = kind
	last = kind
	var at := n.position
	_nodes.erase(n)
	n.queue_free()
	if kind == ALL:
		# The jackpot: bits and a heart, and the buff a 1.0 crate can hold.
		kind = "feet" if state >= ONE else "heart"
		game.drop_bits(at, Tuning.card_crate_bits, 26.0)
		if state >= ONE:
			game.drop_heart(at + Vector2(0, 18))
	game.crate_fx(at, kind)
	match kind:
		"heart":
			game.drop_heart(at)
		"feet":
			_feet = true
			game.player.set(&"speed_mult", Tuning.card_crate_speed)
		"hands":
			_hands = true
			game.reload_mult = Tuning.card_crate_reload
		_:
			game.drop_bits(at, Tuning.card_crate_bits, 26.0)
	if kind == "feet" or kind == "hands":
		buff = kind
		buffs += 1
	if state >= OVERCLOCKED:
		blasts += 1
		Explosion.blast(at, Tuning.card_crate_blast_radius, Tuning.card_crate_blast_damage, Tuning.card_crate_blast_knockback,
				&"blast", &"", false)


func has_buff(kind: String) -> bool:
	return _feet if kind == "feet" else _hands


func widget_state() -> Dictionary:
	var left := standing()
	var s := {"left": left.size(), "open": RunState.real_time() < _open_until, "buff": buff}
	if not left.is_empty() and is_instance_valid(game.player):
		var best := left[0]
		for n in left:
			if n.position.distance_squared_to(game.player.global_position) < best.position.distance_squared_to(game.player.global_position):
				best = n
		s["ang"] = (best.position - game.player.global_position).angle()
	return s
