extends CardModule
## LOCKED ROOM (RISK): without it the player can walk out of a fight room that is not clean.
## With it, a fight room seals as it is entered (every open door shuts; the boss door keeps its
## own lock) until every enemy is dead; then the doors slide open and a data cache appears.
## M74: the cache is solid (the player and shots stop on it) and opens with the interact key (E)
## from beside it: Tuning.card_cache_bits bits, more when it is a rich one (a luck draw:
## CardGame.luck_roll on RunState.loot_rng, Tuning.card_cache_rich).
## A cache left behind waits in its room.
## Ejected: a sealed room opens; caches not opened yet go; what they gave stays.
## States: PROTOTYPE bits; 1.0 bits and a guaranteed heart; OVERCLOCKED (M74f) also a weapon the
## hand does not hold (one RunState.pick_rng draw among the armory's guns, ids sorted as
## Strings) that pops out beside the cache onto the floor (GunDrop) and is taken with E: into
## the empty slot, or a full hand asks which slot it replaces (Esc keeps the hand and the gun
## stays on the floor). It waits in its room until taken. (M74's Booster pack / 10 bits are gone.)
## M77d EVOLVED (Evolve overclocked): the cache also offers an upgrade core (the boss's,
## CardGame.drop_core) beside it; with a core still lying in the stage it pays
## Tuning.card_core_bits bits instead (one core at a time, as Mutation's). A small lime sign.
## Lucky 7 evolved: the cache's bits are paid twice.
## M102 (owner 2026-12-09): PROTOTYPE bits and a heart at Tuning.card_cache_heart (a luck draw);
## 1.0 bits, a heart and a gun by the stage's rarity (CardGame.drop_weights); OVERCLOCKED a rare or
## better gun (an epic at card_cache_epic_chance, else card_cache_oc_weights) and a LINK CHIP. The
## opening is a beat: glints round the cache, the player's ring, the widget's "+bits" (reward_fx).
## M80 PANIC ROOM (Booster in a touching bay; owner 2026-12-04, at any state, no longer the M74
## overclocked-only combo): the cache also adds Tuning.card_panic_packs packs to the Booster's
## stack as it opens (a pack rises from it; the spark runs from this module to the Booster).

## M129 DOUBLE OR NOTHING (with Lucky Charm, card-wide): the cache opens twice. After its first
## opening it shuts again (it waits in its room for the second); the second is a gamble drawn on
## RunState.loot_rng (plain: the charm does not soften it): Tuning.card_double_elite of the time the
## stage's elite climbs out of it instead (no key card, no stage key: CardFoes.NO_KEY; the room stays
## cleared, its doors open), else its bits again (Tuning.card_cache_bits).

var sealed := false
var seals := 0
var opened := 0
var rich := 0                ## rich caches opened
var guns_given := 0          ## M74f: weapons the overclocked cache gave that were taken
var cores_offered := 0       ## M77d: caches that offered a core (evolved)
var panic_packs := 0         ## M80 PANIC ROOM: packs the caches added to the Booster's stack
var hearts := 0              ## M102: hearts the caches gave
var link_chips := 0          ## M102: LINK CHIPs the overclocked caches gave
var doubles := 0             ## M129 DOUBLE OR NOTHING: second openings that paid
var nothings := 0            ## ...that let an elite out
var _reshut_at := -1.0       ## ...game seconds the opened cache shuts again for its second opening
var _cache: CardCache
var _gun: GunDrop


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


func on_eject() -> void:
	if sealed:
		game.unseal_room()
	sealed = false
	_drop_cache()
	_drop_gun()


func _drop_cache() -> void:
	if is_instance_valid(_cache):
		_cache.queue_free()
	_cache = null


func on_room_entered(room: StageRoom) -> void:
	_drop_cache()
	_drop_gun()
	var waiting: Variant = _memo().get(_gun_key(room.index))
	if waiting is Array:
		_place_gun(String(waiting[0]), Vector2(waiting[1]), Vector2.INF)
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
	if _reshut_at >= 0.0 and RunState.game_time >= _reshut_at:
		_reshut_at = -1.0
		if is_instance_valid(_cache):
			_cache.open = false   # M129 DOUBLE OR NOTHING: it shuts for its second opening
			_cache.queue_redraw()
	if is_instance_valid(_cache):
		_cache.near = cache_near()
	if is_instance_valid(_gun):
		_gun.near = gun_near()


func on_action(action: StringName) -> void:
	if action != &"interact" or game.offer_near() or game.drop_near() >= 0:
		return
	if cache_near():
		open_cache()
	elif gun_near():
		take_gun()


# --- M74f: the overclocked cache's weapon ----------------------------------------------------------

func _gun_key(room_index: int) -> String:
	return "gun_%d" % room_index


func _drop_gun() -> void:
	if is_instance_valid(_gun) and not _gun.taken:
		_gun.queue_free()
	_gun = null


## The gun waiting on the floor of the room shown ("" none).
func gun_waiting() -> String:
	return _gun.gun if is_instance_valid(_gun) and not _gun.taken else ""


## True when the player stands close enough to take it.
func gun_near() -> bool:
	return gun_waiting() != "" and _gun.landed() and is_instance_valid(game.player) \
			and game.player.global_position.distance_to(gun_spot()) <= Tuning.card_gun_reach


## Where it lies (world px).
func gun_spot() -> Vector2:
	if not is_instance_valid(_gun):
		return Vector2.INF
	return (_gun.position - Vector2(game.room_at)) * CardGame.WORLD_PX


## The weapon the cache gives ("" when the hand holds them all). M77: an epic with
## Tuning.card_cache_epic_chance (a luck draw on loot_rng: Lucky 7 raises it), else one by rarity
## on pick_rng (CardGuns.draw).
func draw_gun() -> String:
	if state < OVERCLOCKED:
		return CardGuns.draw(game, RunState.pick_rng, game.drop_weights())   # M102: 1.0, by stage
	var epic: bool = game.luck_roll(RunState.loot_rng, func(r: RandomNumberGenerator) -> bool: return r.randf() < Tuning.card_cache_epic_chance,
			func(v: Variant) -> float: return 1.0 if v else 0.0, true)
	if epic:
		var e := CardGuns.draw_epic(game, RunState.pick_rng)
		if e != "":
			return e
	return CardGuns.draw(game, RunState.pick_rng, Tuning.card_cache_oc_weights)   # M102: rare or better


## A floor spot beside the cache (world px): left or right of it, then under it.
func _gun_spot_by(at: Vector2) -> Vector2:
	var inside := StageRoom.floor_rect().grow(-60.0)
	for off: Vector2 in [Vector2(96, 10), Vector2(-96, 10), Vector2(0, 100), Vector2(0, -90)]:
		var p := at + off
		if inside.has_point(p) and not game._on_block(p, 36.0):
			return p.round()
	return game._clamp(at + Vector2(96, 10), inside).round()


func _place_gun(id: String, spot: Vector2, from_world: Vector2) -> void:
	_gun = GunDrop.new()
	_gun.name = "GunDrop"
	_gun.game = game
	_gun.gun = id
	_gun.position = Vector2(game.room_at) + (spot / CardGame.WORLD_PX).round()
	if from_world != Vector2.INF and not SaveGame.reduce_flashing():
		_gun.from = Vector2(game.room_at) + (from_world / CardGame.WORLD_PX).round() - _gun.position
	game.ui_add(_gun, _gun.position - Vector2(game.room_at))


## E beside the gun: into the free slot, else it swaps with the gun in hand, which drops where
## this one lay (M77c, CardGame.hand_gun). False when nothing was taken.
func take_gun() -> bool:
	var id := gun_waiting()
	if id == "" or game.panels.mode != &"":
		return false
	if game.hand_gun(id, null, gun_spot()) == null:
		return false
	_gun_taken()
	return true


func _gun_taken() -> void:
	guns_given += 1
	_memo().erase(_gun_key(game.current))
	if is_instance_valid(_gun):
		_gun.take()
	_gun = null
	if not SaveGame.reduce_flashing() and is_instance_valid(game.player):
		KitFx.play(game.world, "fx_glint", game.player.global_position + Vector2(0, -40), 12.0)


## The cache opens: its bits burst out round it, and what the state adds. False without one.
func open_cache() -> bool:
	if not cache_waits():
		return false
	if int(_memo().get("dbl%d" % game.current, 0)) == 1:
		return _second_opening()
	_cache.open_now()
	opened += 1
	_memo()[game.current] = true
	if game.card.has_combo(CardCombos.DOUBLE_OR_NOTHING):
		# M129: it stays in its room (shut again in a moment) for the second opening.
		_memo()[game.current] = _cache.position
		_memo()["dbl%d" % game.current] = 1
		_reshut_at = RunState.game_time + 0.6
	var is_rich := bool(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> bool: return rng.randf() < Tuning.card_cache_rich,
			func(v: Variant) -> float: return 1.0 if bool(v) else 0.0, true, null, _cache.position + Vector2(0, -30)))
	rich += int(is_rich)
	var bits := Tuning.card_cache_bits + (Tuning.card_cache_rich_bits if is_rich else 0)
	if state >= ONE:
		var gun := draw_gun()
		if gun != "":
			var spot := _gun_spot_by(_cache.position)
			_memo()[_gun_key(game.current)] = [gun, spot]
			_drop_gun()
			_place_gun(gun, spot, _cache.position + Vector2(0, -30))
	if game.luck_again(_cache.position + Vector2(0, -30)):
		bits *= 2   # M77d: Lucky 7 evolved: the draw happens twice, both paid
	game.drop_bits(_cache.position, bits, 58.0)
	game.reward_fx(id, bits)
	_open_fx(_cache.position)
	if state >= ONE or game.gun_chance(Tuning.card_cache_heart, _cache.position + Vector2(0, 44)):
		hearts += 1
		game.drop_heart(_cache.position + Vector2(0, 44))
	if state >= OVERCLOCKED:
		link_chips += 1
		game.drop_link_chip(_cache.position + Vector2(-70, 30))
	_panic_room()
	if evolved():
		cores_offered += 1
		if game.core.is_empty():
			game.drop_core(_cache.position + Vector2(0, -90))
		else:
			game.bits += Tuning.card_core_bits
		evo_sign(_cache.position + Vector2(0, -40))
	return true


## M129 DOUBLE OR NOTHING: the second opening: its bits again, or the stage's elite (a loot_rng draw).
func _second_opening() -> bool:
	_cache.open_now()
	_reshut_at = -1.0
	_memo()[game.current] = true
	_memo()["dbl%d" % game.current] = 2
	var at := _cache.position
	var nothing := RunState.loot_rng.randf() < Tuning.card_double_elite
	if nothing:
		nothings += 1
		var r := StageRoom.floor_rect().grow(-60.0)
		var spot := at + Vector2(0, -110)
		spot = Vector2(clampf(spot.x, r.position.x, r.end.x), clampf(spot.y, r.position.y, r.end.y))
		var foe := CardFoes.spawn(StageRoom.ELITE, spot, game.stage.stage_no if game.stage != null else 1, game.stage.variant if game.stage != null else "")
		if foe != null:
			foe.set_meta(CardFoes.NO_KEY, true)
		game.perch.say("NOTHING. SOMETHING CLIMBS OUT.", KitArt.BLOB_SURPRISED)
		if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
			KitFx.ring(game.world, spot, 14, "red")
	else:
		doubles += 1
		game.drop_bits(at, Tuning.card_cache_bits, 58.0)
		game.reward_fx(id, Tuning.card_cache_bits)
		_open_fx(at)
	game.combo_fired(CardCombos.DOUBLE_OR_NOTHING, id)
	return true


## M102: the cache's opening beat: three glints round it and the player's ring (none under
## reduce_flashing).
func _open_fx(at: Vector2) -> void:
	if SaveGame.reduce_flashing():
		return
	for off: Vector2 in [Vector2(-40, -36), Vector2(0, -56), Vector2(40, -36)]:
		KitFx.play(game.world, "fx_glint", at + off, 12.0)
	var kit := game.player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(game.player) else null
	if kit != null:
		kit.flash_ring("RISK")


## M80 PANIC ROOM: the cache just opened adds packs to the Booster's stack (no draw: a pack is
## dealt only when it is opened).
func _panic_room() -> void:
	var bo := game.card.module("booster")
	if bo == null or not game.card.has_combo(CardCombos.PANIC_ROOM) or Tuning.card_panic_packs <= 0:
		return
	for i in Tuning.card_panic_packs:
		bo.call(&"add_pack")
	panic_packs += Tuning.card_panic_packs
	game.panic_fx(_cache.position + Vector2(0, -50))
	game.combo_fired(CardCombos.PANIC_ROOM, id)


func widget_state() -> Dictionary:
	return {"open": not sealed, "cache": cache_waits(), "n": opened}
