extends CardModule
## LOCKED ROOM (RISK): without it the player can walk out of a fight room that is not clean.
## With it, a fight room seals as it is entered (every open door shuts; the boss door keeps its
## own lock) until every enemy is dead; then the doors slide open and a data cache appears.
## M74: the cache is solid (the player and shots stop on it) and opens with the interact key (E)
## from beside it: Tuning.card_cache_bits bits, more when it is a rich one (a luck draw:
## CardGame.luck_roll on RunState.loot_rng, Tuning.card_cache_rich).
## A cache left behind waits in its room.
## Ejected: a sealed room opens; caches not opened yet go; what they gave stays.
## States: PROTOTYPE bits; 1.0 bits and a guaranteed heart; OVERCLOCKED also a Booster pack if
## Booster is slotted, else Tuning.card_cache_extra_bits more bits.

var sealed := false
var seals := 0
var opened := 0
var rich := 0                ## rich caches opened
var packs_given := 0         ## packs the overclocked cache gave the Booster
var _cache: CardCache


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


func on_eject() -> void:
	if sealed:
		game.unseal_room()
	sealed = false
	_drop_cache()


func _drop_cache() -> void:
	if is_instance_valid(_cache):
		_cache.queue_free()
	_cache = null


func on_room_entered(room: StageRoom) -> void:
	_drop_cache()
	sealed = false
	if not room.cleared and room.kind != StageRoom.BOSS:
		sealed = game.seal_room() > 0
		seals += int(sealed)
	elif _memo().has(room.index) and _memo()[room.index] is Vector2:
		_place(_memo()[room.index], false)


func on_room_cleared(room: StageRoom) -> void:
	if not sealed:
		return
	sealed = false
	game.unseal_room()
	var at := _spot(room)
	_memo()[room.index] = at
	_place(at, true)


## A floor tile for the cache: off the blocks and across the room's middle from where the AI
## stands with an offer.
func _spot(room: StageRoom) -> Vector2:
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var offer := game._offer_tile()
	# Across the room from the offer (the AI's bubble would cover it next to it).
	mid = (mid * 2 - offer).clamp(Vector2i(5, 5), Vector2i(StageRoom.cols - 6, StageRoom.rows - 5))
	var best := mid
	var best_d := 1 << 20
	for row in range(4, StageRoom.rows - 3):
		for col in range(3, StageRoom.cols - 3):
			var c := Vector2i(col, row)
			var free := absi(col - offer.x) + absi(row - offer.y) >= 5
			# M74: it is solid: never on the player.
			if is_instance_valid(game.player) and StageRoom.tile_center(col, row).distance_to(game.player.global_position) < 80.0:
				free = false
			for b: Array in room.blocks:
				if Rect2i(b[0] - 1, b[1] - 1, b[2] + 2, b[3] + 3).has_point(c):
					free = false
			var d := absi(col - mid.x) + absi(row - mid.y)
			if free and d < best_d:
				best_d = d
				best = c
	return StageRoom.tile_center(best.x, best.y)


func _place(at: Vector2, fresh: bool) -> void:
	_cache = CardCache.new()
	_cache.name = "Cache"
	_cache.position = at.round()
	_cache.fresh = fresh
	game.world.add_child(_cache)


## True while a cache waits in the room shown now.
func cache_waits() -> bool:
	return is_instance_valid(_cache) and not _cache.open


## True when the player stands beside a closed cache that is on the floor (E opens it).
func cache_near() -> bool:
	return cache_waits() and _cache.ready() and is_instance_valid(game.player) \
			and game.player.global_position.distance_to(_cache.position) <= Tuning.card_cache_reach


func tick(_delta: float) -> void:
	if is_instance_valid(_cache):
		_cache.near = cache_near()


func on_action(action: StringName) -> void:
	if action == &"interact" and cache_near() and not game.offer_near() and game.drop_near() < 0:
		open_cache()


## The cache opens: its bits burst out round it, and what the state adds. False without one.
func open_cache() -> bool:
	if not cache_waits():
		return false
	_cache.open_now()
	opened += 1
	_memo()[game.current] = true
	var is_rich := bool(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> bool: return rng.randf() < Tuning.card_cache_rich,
			func(v: Variant) -> float: return 1.0 if bool(v) else 0.0, true))
	rich += int(is_rich)
	var bits := Tuning.card_cache_bits + (Tuning.card_cache_rich_bits if is_rich else 0)
	if state >= OVERCLOCKED:
		var booster := game.card.module("booster")
		if booster != null:
			booster.call(&"add_pack")
			packs_given += 1
		else:
			bits += Tuning.card_cache_extra_bits
	game.drop_bits(_cache.position, bits, 58.0)
	if state >= ONE:
		game.drop_heart(_cache.position + Vector2(0, 44))
	return true


func widget_state() -> Dictionary:
	return {"open": not sealed, "cache": cache_waits(), "n": opened}
