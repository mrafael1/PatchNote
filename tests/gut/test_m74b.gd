extends GutTest
## M74 (owner 2026-12-03), second file: the Booster's bullet-mod cards (F opens the top pack
## with no pause; the cards land on free floor near the player; walking onto one puts its mod
## on the gun in hand; they fizzle with time or when the room is left; the mods live on the
## weapon and shape its shots), and the solid things: the Locked room's cache (a body, opened
## with E from beside it) and the crate (it blocks the player and shots).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m74_check/runs.jsonl"

var game: CardGame
var _wall_hits: Array[Vector2] = []


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_wall_hits = []


func after_each() -> void:
	if EventBus.projectile_hit_wall.is_connected(_on_wall):
		EventBus.projectile_hit_wall.disconnect(_on_wall)
	if is_instance_valid(game):
		await wait_physics_frames(2)   # shots and blasts spawned this tick enter the tree first
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _on_wall(p: Node, pos: Vector2, _normal: Vector2) -> void:
	if is_instance_valid(p) and p.get(&"faction") == &"player":
		_wall_hits.append(pos)


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func _fight() -> StageRoom:
	var found: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared:
			found = r
			break
	game.enter_room(found.index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(4)
	return found


## The player's shots flying now, newest last.
func _shots() -> Array[Node]:
	var out: Array[Node] = []
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion():
			out.append(p)
	return out


## One shot of the gun in hand toward `dir`, once it is in the tree.
func _fire(dir := Vector2.RIGHT) -> Node:
	var before := _shots()
	var w := game.loadout().current()
	w.ready_in = 0.0
	assert_true(game.loadout().try_fire(dir))
	await wait_physics_frames(1)
	for p in _shots():
		if not (p in before):
			return p
	return null


func _cards(m: CardModule) -> Array:
	return m.get(&"cards")


func _land(m: CardModule) -> void:
	for c: ModCard in _cards(m):
		c.time_shift = 1000


# --- the Booster's cards -----------------------------------------------------------------------

func test_f_opens_the_top_pack_with_no_pause_and_the_cards_land_near_the_player() -> void:
	await _boot()
	await _kill_all()
	var m := _slot("booster")
	assert_eq(int(m.call(&"cards_per_pack")), 1, "a prototype: one card")
	m.set(&"packs", 2)
	game.press(&"open_pack")
	assert_eq(int(m.get(&"packs")), 1, "F opens the top pack")
	assert_eq(int(m.get(&"opened")), 1)
	assert_false(get_tree().paused, "nothing stops")
	assert_eq(game.panels.mode, &"", "no panel")
	assert_eq(_cards(m).size(), 1)
	var c: ModCard = _cards(m)[0]
	assert_true(c.mod_id in CardBullets.IDS)
	assert_true(c.is_inside_tree(), "the card is in the room")
	assert_ne(c.from, Vector2.ZERO, "it drops from over the player's head")
	assert_false(c.landed())
	var floor_r := StageRoom.floor_rect()
	assert_true(floor_r.grow(-40.0).has_point(c.spot), "on the floor")
	var d := c.spot.distance_to(game.player.global_position)
	assert_between(d, Tuning.card_mod_reach + 1.0, 200.0, "near the player, not under them")
	var tears := 0
	for n in game._ui.get_children():
		tears += int(n is PackTear)
	assert_eq(tears, 1, "the short tear over the head")
	# In the air it cannot be taken.
	game.player.global_position = c.spot
	await wait_physics_frames(2)
	assert_eq(game.loadout().current().card_mods.size(), 0)
	# The floor spots are free floor: off the walls and the room's blocks.
	var space := game.world.get_world_2d().direct_space_state
	for p: Vector2 in game.floor_spots(2):
		var q := PhysicsPointQueryParameters2D.new()
		q.position = p
		q.collision_mask = Tuning.LAYER_WORLD
		assert_eq(space.intersect_point(q, 1).size(), 0, "free floor at %s" % p)
	var two := game.floor_spots(2)
	assert_gt(two[0].distance_to(two[1]), 50.0, "two cards do not overlap")


func test_walking_onto_a_card_puts_its_mod_on_the_gun_in_hand_and_the_other_fizzles() -> void:
	await _boot()
	await _kill_all()
	var m := _slot("booster", 1)
	assert_eq(int(m.call(&"cards_per_pack")), 2, "1.0: two cards")
	game.loadout().give(&"shotgun", 1)
	game.loadout().select_slot(1)
	m.set(&"packs", 1)
	assert_true(m.call(&"open"))
	assert_eq(_cards(m).size(), 2)
	var a: ModCard = _cards(m)[0]
	var b: ModCard = _cards(m)[1]
	assert_ne(a.mod_id, b.mod_id, "two different mods")
	_land(m)
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"taken")), 0, "standing away takes nothing")
	game.player.global_position = a.spot
	await wait_physics_frames(2)
	var lo := game.loadout()
	assert_eq(int(m.get(&"taken")), 1)
	assert_eq(lo.slots[1].card_mods.size(), 1, "on the gun in hand")
	assert_eq(String(lo.slots[1].card_mods[0]["id"]), a.mod_id)
	assert_eq(lo.slots[0].card_mods.size(), 0, "not on the other one")
	assert_eq(a.out, "taken")
	assert_eq(b.out, "fizzled", "take one: the other fizzles")
	assert_eq(int(m.get(&"fizzled")), 1)
	assert_eq(_cards(m).size(), 0)
	# The tower's weapon card carries the mod's icon.
	assert_eq(game.tower.card(1)["mods"], [[a.mod_id, a.gold]])
	assert_eq((game.tower.card(0)["mods"] as Array).size(), 0)
	assert_ne(KitCard.mod_tile("pierce", false).img.get_data(), KitCard.mod_tile("pierce", true).img.get_data(), "silver and gold")
	var seen := {}
	for id in CardBullets.IDS:
		seen[KitCard.mod_card(id, false).img.get_data()] = true
		assert_ne(KitCard.mod_card(id, false).img.get_data(), KitCard.mod_card(id, true).img.get_data())
	assert_eq(seen.size(), 6, "six different cards")
	# One mod a gun below overclocked: a new one takes its place.
	var other := "pierce" if a.mod_id != "pierce" else "split"
	CardBullets.give(lo.slots[1], other, true, int(m.call(&"mod_room")))
	assert_eq(lo.slots[1].card_mods.size(), 1)
	assert_eq(String(lo.slots[1].card_mods[0]["id"]), other)
	# Overclocked: two mods a gun; a third pushes the oldest out; the same mod is rolled again.
	m.upgrade()
	assert_eq(int(m.call(&"mod_room")), Tuning.card_mod_slots_2)
	assert_eq(int(m.call(&"cards_per_pack")), 2)
	CardBullets.give(lo.slots[1], "ricochet", false, 2)
	assert_eq(lo.slots[1].card_mods.size(), 2)
	CardBullets.give(lo.slots[1], "chain", false, 2)
	assert_eq([String(lo.slots[1].card_mods[0]["id"]), String(lo.slots[1].card_mods[1]["id"])], ["ricochet", "chain"])
	CardBullets.give(lo.slots[1], "ricochet", true, 2)
	assert_eq(lo.slots[1].card_mods.size(), 2)
	assert_eq(CardBullets.level(lo.slots[1], "ricochet"), 2, "gold now")
	# Replacing the weapon loses its mods; ejecting the Booster does not.
	game.card.eject(game.card.find("booster"))
	assert_eq(lo.slots[1].card_mods.size(), 2, "the mods stay on the gun")
	lo.replace_slot(1, &"laser", 1)
	assert_eq(lo.slots[1].card_mods.size(), 0, "a new weapon starts bare")


func test_cards_fizzle_after_their_time_and_when_the_room_is_left() -> void:
	await _boot()
	await _kill_all()
	var m := _slot("booster", 1)
	m.set(&"packs", 3)
	game.player.global_position = StageRoom.middle()
	assert_true(m.call(&"open"))
	_land(m)
	var a: ModCard = _cards(m)[0]
	m.call(&"tick", Tuning.card_mod_card_life - 0.5)
	assert_eq(a.out, "", "it waits")
	m.call(&"tick", 0.6)
	assert_eq(a.out, "fizzled", "after Tuning.card_mod_card_life seconds")
	assert_eq(int(m.get(&"fizzled")), 2)
	assert_eq(_cards(m).size(), 0)
	assert_eq(game.loadout().current().card_mods.size(), 0)
	# Leaving the room.
	assert_true(m.call(&"open"))
	var b: ModCard = _cards(m)[0]
	var side: String = game.room().doors.keys()[0]
	game.enter_room(int(game.room().doors[side]), side)
	await wait_physics_frames(2)
	assert_eq(b.out, "fizzled", "the room was left")
	assert_eq(_cards(m).size(), 0)
	# The node goes after its short exit.
	b.time_shift += 1000
	await wait_process_frames(3)
	assert_false(is_instance_valid(b) and b.is_inside_tree())
	# Ejected: the cards on the floor go, the gauge and the packs too.
	await _kill_all()
	assert_true(m.call(&"open"))
	var c: ModCard = _cards(m)[0]
	game.card.eject(game.card.find("booster"))
	assert_eq(c.out, "fizzled")
	assert_eq(int(m.get(&"packs")), 0)


func test_which_mods_a_pack_deals_is_pick_rng_and_silver_or_gold_is_loot_rng() -> void:
	await _boot()
	var m := _slot("booster", 1)
	var pick := RunState.pick_rng.state
	var loot := RunState.loot_rng.state
	var game_rng := RunState.gameplay_rng.state
	var golds := 0
	var seen := {}
	for i in 200:
		var deal: Array = m.call(&"deal")
		assert_eq(deal.size(), 2)
		assert_ne(String(deal[0]["id"]), String(deal[1]["id"]))
		for c: Dictionary in deal:
			seen[String(c["id"])] = true
			golds += int(bool(c["gold"]))
	assert_ne(RunState.pick_rng.state, pick)
	assert_ne(RunState.loot_rng.state, loot)
	assert_eq(RunState.gameplay_rng.state, game_rng, "never gameplay_rng")
	assert_eq(seen.size(), 6, "all six mods can come")
	assert_between(golds, 20, 110, "gold is the rarer roll (%d of 400)" % golds)
	var ids: Array[String] = CardBullets.IDS.duplicate()
	ids.sort()
	assert_eq(CardBullets.IDS, ids, "ids sorted as Strings")


# --- what a mod does to a shot -----------------------------------------------------------------

func test_pierce_ricochet_and_the_explosive_tip_are_the_shots_own_fields() -> void:
	await _boot()
	await _kill_all()
	var w := game.loadout().current()
	var plain := await _fire()
	assert_not_null(plain)
	var pierce0 := int(plain.get(&"pierce_left"))
	var bounce0 := int(plain.get(&"bounces_left"))
	assert_eq(float(plain.get(&"blast_radius")), 0.0)
	assert_eq(plain.call(&"mods").size(), 0)
	CardBullets.give(w, "pierce", false, 9)
	CardBullets.give(w, "ricochet", true, 9)
	CardBullets.give(w, "explosive", false, 9)
	var p := await _fire()
	assert_eq(int(p.get(&"pierce_left")), pierce0 + 1, "pierce: one more enemy")
	assert_eq(int(p.get(&"bounces_left")), bounce0 + 2, "gold ricochet: two more bounces")
	assert_almost_eq(float(p.get(&"blast_radius")), Tuning.card_mod_blast_tiles * Tuning.TILE, 0.01, "the explosive tip")
	CardBullets.give(w, "explosive", true, 9)
	p = await _fire()
	assert_almost_eq(float(p.get(&"blast_radius")), Tuning.card_mod_blast_tiles_gold * Tuning.TILE, 0.01, "gold: a bigger blast")
	# The other gun's shots are not touched.
	game.loadout().give(&"revolver", 1)
	game.loadout().select_slot(1)
	p = await _fire()
	assert_eq(float(p.get(&"blast_radius")), 0.0, "the mods live on the weapon that took them")


func test_the_big_magazine_grows_the_magazine() -> void:
	await _boot()
	var w := game.loadout().current()
	var mag := w.magazine()
	CardBullets.give(w, "big_mag", false)
	assert_eq(w.magazine(), mag + roundi(mag * Tuning.card_mod_mag), "silver")
	assert_eq(w.mag_left, w.magazine(), "the new rounds are loaded")
	CardBullets.give(w, "big_mag", true)
	assert_eq(w.magazine(), mag + roundi(mag * Tuning.card_mod_mag_gold), "gold")
	CardBullets.give(w, "pierce", false)   # one mod a gun: the magazine is the plain one again
	assert_eq(w.magazine(), mag)
	assert_lte(w.mag_left, w.magazine())


func test_the_split_shot_becomes_a_fan_and_the_chain_spark_jumps() -> void:
	await _boot()
	await _kill_all()
	var w := game.loadout().current()
	game.player.global_position = StageRoom.floor_rect().position + Vector2(80, 200)
	CardBullets.give(w, "split", false, 9)
	var before := _shots()
	var p := await _fire()
	var split: ProjectileMod = p.call(&"mods")[0]
	assert_eq(int(split.get(&"parts")), 2)
	var dmg := float(p.get(&"damage"))
	await wait_physics_frames(int(Tuning.card_mod_split_after * 60.0) + 3)
	assert_false(is_instance_valid(p) and not p.is_queued_for_deletion(), "it split in flight: the shot itself is gone")
	var kids: Array[Node] = []
	for c in _shots():
		if not (c in before):
			kids.append(c)
	assert_eq(kids.size(), 2, "two parts fly on")
	for c: Node in kids:
		assert_almost_eq(float(c.get(&"damage")), dmg * Tuning.card_mod_split_damage, 0.001, "each part hits for less")
		assert_eq(c.get(&"faction"), &"player")
		assert_eq(c.call(&"mods").size(), 0, "a part never splits again")
	var va: Vector2 = kids[0].get(&"velocity")
	var vb: Vector2 = kids[1].get(&"velocity")
	assert_almost_eq(absf(rad_to_deg(va.angle_to(vb))), Tuning.card_mod_split_deg, 0.1, "an even fan")
	CardBullets.give(w, "split", true, 1)
	p = await _fire()
	assert_eq(int((p.call(&"mods")[0] as ProjectileMod).get(&"parts")), 3, "gold: three")
	# The chain spark: the hit jumps to the nearest other enemy.
	await _fight()
	var foes := _foes()
	assert_gte(foes.size(), 2)
	for e in foes:
		(Component.find(e, Health) as Health).base_max_hp = 50.0
	var a := foes[0] as Node2D
	var b := foes[1] as Node2D
	a.global_position = StageRoom.middle() + Vector2(100, 0)
	b.global_position = a.global_position + Vector2(Tuning.card_mod_spark_range * 0.5, 0)
	for i in range(2, foes.size()):
		(foes[i] as Node2D).global_position = a.global_position + Vector2(-Tuning.card_mod_spark_range * 3.0, 200.0 if i % 2 == 0 else -200.0)
	CardBullets.give(w, "chain", false, 1)
	game.player.global_position = StageRoom.middle() + Vector2(100, 150)
	p = await _fire(Vector2.DOWN)
	p.process_mode = Node.PROCESS_MODE_DISABLED   # held still: the test lands its hit by hand
	var spark: ProjectileMod = p.call(&"mods")[0]
	var hb := Component.find(b, Health) as Health
	var hp := hb.hp()
	spark.after_hit(p as Node2D, a, false)
	assert_eq(int(spark.get(&"sparks")), 1, "one jump")
	assert_almost_eq(hb.hp(), hp - float(p.get(&"damage")) * Tuning.card_mod_spark_damage, 0.001, "the nearest other enemy takes the spark")
	b.global_position = a.global_position + Vector2(Tuning.card_mod_spark_range * 2.0, 0)
	hp = hb.hp()
	spark.after_hit(p as Node2D, a, false)
	assert_eq(hb.hp(), hp, "too far: no jump")


# --- the solid cache and the solid crate -------------------------------------------------------

func test_the_cache_is_solid_and_opens_with_e_from_beside_it() -> void:
	await _boot()
	var m := _slot("locked_room")
	await _fight()
	await _kill_all()
	assert_true(m.call(&"cache_waits"))
	var cache := m.get(&"_cache") as CardCache
	cache.time_shift = 1000
	assert_true(cache is StaticBody2D, "a body")
	assert_gt(cache.position.distance_to(game.player.global_position), 60.0, "never dropped on the player")
	await wait_physics_frames(2)
	var body := cache.rect()
	var space := game.world.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.position = body.get_center()
	q.collision_mask = Tuning.LAYER_WORLD
	var hits := space.intersect_point(q, 4)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0]["collider"], cache, "it is in the world's collision layer, like a wall")
	# The player cannot walk through it.
	var hero := game.player as CharacterBody2D
	hero.global_position = Vector2(body.position.x - 40.0, body.get_center().y)
	await wait_physics_frames(1)
	assert_true(hero.test_move(hero.global_transform, Vector2(60, 0)), "it blocks the player")
	assert_false(hero.test_move(hero.global_transform, Vector2(-30, 0)), "the floor behind is free")
	# A shot stops on it.
	EventBus.projectile_hit_wall.connect(_on_wall)
	await _fire(Vector2.RIGHT)
	await wait_physics_frames(20)
	assert_gt(_wall_hits.size(), 0, "the shot hit something")
	assert_true(body.grow(14.0).has_point(_wall_hits[0]), "the cache: %s in %s" % [_wall_hits[0], body])
	# Standing on its old walk-on spot does nothing; E from beside it opens it.
	assert_false(cache.open)
	assert_true(m.call(&"cache_near"))
	await wait_physics_frames(2)
	assert_true(cache.near)
	assert_true(cache.cap_shown(), "the E key pops over it")
	hero.global_position = body.get_center() + Vector2(-(Tuning.card_cache_reach + 60.0), 0)
	await wait_physics_frames(2)
	assert_false(cache.cap_shown(), "only from close")
	game.press(&"interact")
	assert_false(cache.open, "too far for E")
	hero.global_position = Vector2(body.position.x - 30.0, body.get_center().y)
	await wait_physics_frames(2)
	game.press(&"interact")
	assert_true(cache.open, "E opens it")
	assert_eq(int(m.get(&"opened")), 1)
	assert_false(cache.cap_shown())
	game.press(&"interact")
	assert_eq(int(m.get(&"opened")), 1, "once")


func test_the_cache_gives_a_heart_at_one_and_a_weapon_when_overclocked() -> void:
	await _boot()
	var m := _slot("locked_room", 2)
	var booster := _slot("booster")
	await _fight()
	await _kill_all()
	(m.get(&"_cache") as CardCache).time_shift = 1000
	var hearts := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		hearts += int(not p.is_queued_for_deletion() and StringName(p.get(&"pickup_kind")) == &"heal")
	var packs := int(booster.get(&"packs"))
	assert_true(m.call(&"open_cache"))
	await wait_physics_frames(3)
	var after := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		after += int(not p.is_queued_for_deletion() and StringName(p.get(&"pickup_kind")) == &"heal")
	assert_eq(after, hearts + 1, "a guaranteed heart from 1.0")
	# M74f: no Booster pack any more; overclocked gives a weapon on the floor (test_m74f).
	# M80: only PANIC ROOM (the Booster in a touching bay, at any state) adds one (test_m80).
	var panic := Tuning.card_panic_packs if game.card.has_combo(CardCombos.PANIC_ROOM) else 0
	assert_eq(int(booster.get(&"packs")), mini(packs + panic, Tuning.card_pack_stack), "no pack but PANIC ROOM's")
	assert_ne(String(m.call(&"gun_waiting")), "", "a weapon beside the cache")


func test_the_crate_blocks_the_player_and_shots() -> void:
	await _boot()
	var m := _slot("crates", 1)
	await _fight()
	await _kill_all()
	var standing: Array = m.call(&"standing")
	assert_gt(standing.size(), 0)
	var crate := standing[0] as CardCrate
	assert_true(crate is StaticBody2D)
	var body := crate.rect()
	var hero := game.player as CharacterBody2D
	hero.global_position = Vector2(body.position.x - 40.0, body.get_center().y)
	await wait_physics_frames(2)
	assert_true(hero.test_move(hero.global_transform, Vector2(60, 0)), "it blocks the player")
	EventBus.projectile_hit_wall.connect(_on_wall)
	var broken := int(m.get(&"broken"))
	await _fire(Vector2.RIGHT)
	await wait_physics_frames(20)
	assert_gt(_wall_hits.size(), 0, "the shot stopped")
	assert_true(body.grow(14.0).has_point(_wall_hits[0]), "on the crate: %s in %s" % [_wall_hits[0], body])
	assert_eq(int(m.get(&"broken")), broken + 1, "and broke it")
