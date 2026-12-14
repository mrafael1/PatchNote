extends GutTest
## M73 (PLAN 0.16.4): the second batch of modules and the stage chain. For each of the seven
## (Auto-fire, Teleport, Crates, Swarm, Champion, Locked room, Timer): slotted it does its job,
## ejected it stops and what it gave stays, not slotted nothing of it exists. The dash key has
## one owner when two modules replace the dash. The AI's offers can deal all 13. Stage 1 leads
## to 2, 2 to 3, and the run ends after 3 with the card, the weapons and the bits carried over.
## The run never opens the save or the telemetry log (the card run writes neither).

var game: CardGame


func before_each() -> void:
	CardGame.no_carriers = true   # M106: these tests pin enemies' numbers (a carrier is boosted)
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	CardGame.no_carriers = false
	Input.action_release(&"shoot")
	if is_instance_valid(game):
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


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


## M74: these tests were written for the modules as they were built, which is their "1.0"
## state now (a module is found as a prototype): slot it and upgrade it once.
func _slot1(id: String, index := -1) -> bool:
	if not game.card.slot_in(id, index):
		return false
	game.card.upgrade(game.card.find(id))
	return true


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			_kill(e)
		await wait_physics_frames(4)


## The next fight room (a normal one, not cleared), entered through no door.
func _fight(skip := 0) -> StageRoom:
	var found: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared:
			if skip <= 0:
				found = r
				break
			skip -= 1
	game.enter_room(found.index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(4)
	return found


## Bits on the floor plus the bits held (a bit that lands on the player is taken at once).
func _bits_on_floor() -> int:
	var n := game.bits
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


func _hearts_on_floor() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"pickup_kind")) == &"heal":
			n += 1
	return n


func _shots() -> int:
	return get_tree().get_nodes_in_group(&"player_projectile").size()


func _crates() -> Array[Node]:
	var out: Array[Node] = []
	for c in game.world.get_children():
		if c is CardCrate and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


# --- the registry and the art ----------------------------------------------------------------

func test_thirteen_modules_each_with_a_tag_an_icon_a_chip_and_a_live_widget() -> void:
	var ids := CardModules.ids()
	assert_eq(ids, ["anticipation", "auto_fire", "bank", "booster", "champion", "clock", "crates", "cursor", "evolve", "flask", "fusion", "gold", "grapple", "infinite_ammo", "katana", "level_up",
		"locked_room", "lucky_7", "magnet", "mutation", "overheat", "parry", "path", "port_forwarding", "quick_draw", "shop", "slow_motion",
		"swarm", "teleport", "time_reload", "timer", "trace", "trainer", "transform", "undo"] as Array[String], "M136: thirty-five")
	assert_eq(CardModules.tag_of("teleport"), "MOVE")
	assert_eq(CardModules.tag_of("auto_fire"), "CONTROL")
	assert_eq(CardModules.tag_of("crates"), "LOOT")
	for id: String in ["swarm", "champion", "locked_room", "timer"]:
		assert_eq(CardModules.tag_of(id), "RISK", id)
	assert_true(CardModules.replaces_dash("teleport") and CardModules.replaces_dash("slow_motion"))
	assert_false(CardModules.replaces_dash("crates"))
	var blank := KitCard.widget("nope", {}, 0.0)
	var seen := {}
	for id in KitMods.IDS:
		var m := CardModules.make(id)
		assert_not_null(m, id)
		assert_true(KitCard.TAGS.has(m.tag), "%s has a known tag" % id)
		assert_true(SoundKit.CARD.has(StringName("inst_done_" + m.tag.to_lower())), "%s: its tag has an install chord" % id)
		var icon := KitCard.icon(id, m.tag)
		assert_gt(icon.count(), 20, "%s has an icon" % id)
		assert_false(seen.has(icon.img.get_data()), "%s: its icon is its own" % id)
		seen[icon.img.get_data()] = true
		assert_eq(Vector2i(KitCard.chip(id, m.tag).w, KitCard.chip(id, m.tag).h), KitCard.CHIP)
		var w := KitCard.widget(id, {}, 0.0)
		assert_eq(Vector2i(w.w, w.h), Vector2i(KitCard.WW, KitCard.WH))
		assert_ne(w.img.get_data(), blank.img.get_data(), "%s has its own widget, not the blank plate" % id)
		var swept := KitCard.widget(id, KitCard.sweep_state(id, {}, 0.7), 0.3)
		assert_ne(swept.img.get_data(), w.img.get_data(), "%s: the install sweep moves its gauge" % id)
	for name in KitMods.NAMES:
		assert_gt(KitArt.sprite(name, 0).count(), 20, name)


func test_nothing_of_the_seven_exists_on_an_empty_card() -> void:
	await _boot()
	var r := await _fight()
	assert_false(bool(game.player.get(&"fire_locked")), "manual fire")
	assert_false(bool(game.player.get(&"dash_locked")), "the dash is the player's")
	assert_eq(float(game.player.get(&"speed_mult")), 1.0)
	assert_eq(game.reload_mult, 1.0)
	assert_eq(_crates().size(), 0, "no crate")
	assert_eq(_foes().size(), r.spawns.size(), "the room's own count")
	for e in _foes():
		assert_false((e.get_node(^"Kit") as KitActor).crown, "no champion")
		assert_false(e.has_meta(&"card_champion") or e.has_meta(&"card_swarm"))
	# The base game: a fight room that is not clean can be left (PLAN 0.16.4, Locked room).
	for side: String in r.sides():
		if game.room_view.door_kind(side) != "boss":
			assert_false(game.room_view.door_shut(side), "%s is open" % side)
	assert_false(game.room_sealed())
	for c in game.get_node(^"Machine/Art").get_children():
		assert_false(c is ParTag, "no par clock")
	for c in game.world.get_children():
		assert_false(c is CardCache, "no cache")
	await _kill_all()
	for c in game.world.get_children():
		assert_false(c is CardCache, "no cache after the clear")
	assert_eq((game.get_node(^"Player/Kit") as KitActor).ring if game.has_node(^"Player/Kit") else &"dash", &"dash")


# --- Auto-fire ---------------------------------------------------------------------------------

func test_auto_fire_shoots_the_nearest_enemy_in_sight_and_takes_manual_fire() -> void:
	await _boot()
	assert_true(_slot1("auto_fire"))
	var m := game.card.module("auto_fire")
	assert_true(bool(game.player.get(&"fire_locked")), "manual fire is off")
	# No enemy: the fire button does nothing.
	Input.action_press(&"shoot")
	await wait_physics_frames(12)
	assert_eq(_shots(), 0, "the trigger does nothing while it is slotted")
	assert_eq(int(m.get(&"shots")), 0, "and nothing to aim at")
	Input.action_release(&"shoot")
	await _fight()
	var fired := 0
	for i in 40:
		await wait_physics_frames(3)
		fired = int(m.get(&"shots"))
		if fired >= 2:
			break
	assert_gte(fired, 2, "it fires by itself")
	var target: Node2D = m.get(&"target")
	if target != null and is_instance_valid(target):
		var want := (target.global_position - game.player.global_position).normalized()
		assert_almost_eq((m.get(&"aim") as Vector2).dot(want), 1.0, 0.01, "at its target")
		assert_eq(m.call(&"pick"), target, "the nearest in sight")
		await wait_process_frames(2)
		var kit := game.player.get_node(^"Kit") as KitActor
		assert_true(kit.aim_locked, "the held gun turns to it")
		assert_almost_eq(kit.aim.dot(want), 1.0, 0.05)
	# The magazine is the weapon's own: it empties and reloads.
	var w := game.loadout().current()
	var reloaded := false
	for i in 200:
		await wait_physics_frames(2)
		if w.reloading():
			reloaded = true
			break
	assert_true(reloaded, "the magazine empties and the reload starts")
	# Ejected: the trigger is back, and nothing fires by itself.
	game.card.eject(game.card.find("auto_fire"))
	assert_false(bool(game.player.get(&"fire_locked")))
	await wait_process_frames(2)
	assert_false((game.player.get_node(^"Kit") as KitActor).aim_locked)


# --- Teleport ----------------------------------------------------------------------------------

func test_teleport_blinks_stops_before_walls_and_blasts_where_it_left() -> void:
	await _boot()
	assert_true(_slot1("teleport"))
	var m := game.card.module("teleport")
	assert_true(bool(game.player.get(&"dash_locked")), "it takes the dash's place")
	var from := StageRoom.middle()
	game.player.global_position = from
	assert_true(m.call(&"blink", Vector2.RIGHT))
	var moved: float = game.player.global_position.x - from.x
	assert_almost_eq(moved, Tuning.card_teleport_distance, 2.0, "a fixed distance")
	assert_eq(int(m.get(&"used")), 1)
	assert_lt(float(m.call(&"ready")), 0.1, "cooling")
	assert_false(m.call(&"blink", Vector2.RIGHT), "not while it cools")
	await wait_process_frames(2)
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_eq(kit.ring, &"blink", "the ring under the player is its cooldown")
	assert_lt(kit.ring_v, 0.2)
	assert_eq(int(m.widget_state()["charges"]), 0)
	# A wall: it stops before it.
	m.set(&"cooldown", 0.0)
	m.set(&"charges", 1)   # M74: a blink spends a charge
	var floor_r := StageRoom.floor_rect()
	game.player.global_position = Vector2(floor_r.end.x - Tuning.TILE * 1.5, floor_r.position.y + Tuning.TILE * 2.0)
	var before := game.player.global_position
	assert_true(m.call(&"blink", Vector2.RIGHT))
	assert_lt(game.player.global_position.x, floor_r.end.x, "inside the room")
	assert_lt(game.player.global_position.x - before.x, Tuning.card_teleport_distance - 10.0, "shorter than a free blink")
	# Against the wall: nothing happens and nothing is spent.
	m.set(&"cooldown", 0.0)
	m.set(&"charges", 1)   # M74: a blink spends a charge
	var used := int(m.get(&"used"))
	assert_false(m.call(&"blink", Vector2.RIGHT))
	assert_eq(int(m.get(&"used")), used)
	assert_eq(float(m.get(&"cooldown")), 0.0)
	# The blast where the player left hurts the enemies there.
	await _fight()
	var foe := _foes()[0] as Node2D
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 50.0
	foe.global_position = StageRoom.middle() + Vector2(30, 0)
	game.player.global_position = StageRoom.middle()
	var hp := h.hp()
	assert_true(m.call(&"blink", Vector2.LEFT))
	assert_almost_eq(h.hp(), hp - Tuning.card_teleport_blast_damage, 0.01, "the blast")
	# The dash key itself.
	m.set(&"cooldown", 0.0)
	m.set(&"charges", 1)   # M74: a blink spends a charge
	m.set(&"pressed", true)
	used = int(m.get(&"used"))
	(game.player.get(&"input") as PlayerInput).aim_dir = Vector2.UP
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"used")), used + 1, "the key blinks")
	# Ejected: the dash is back.
	game.card.eject(game.card.find("teleport"))
	assert_false(bool(game.player.get(&"dash_locked")))
	await wait_process_frames(2)
	assert_eq(kit.ring, &"dash")


func test_the_dash_key_has_one_owner_the_module_highest_on_the_tower() -> void:
	# M78a (v16): the dash module highest on the tower owns the key (M73: the one slotted last).
	await _boot()
	_slot1("slow_motion")
	var slow := game.card.module("slow_motion")
	assert_eq(game.card.dash_owner(), slow)
	_slot1("teleport")
	var tele := game.card.module("teleport")
	assert_eq(game.card.dash_owner(), slow, "the higher one owns the key")
	tele.set(&"pressed", true)
	await wait_physics_frames(2)
	assert_eq(int(tele.get(&"used")), 0, "a sleeping Teleport does not blink")
	assert_true(bool(tele.widget_state()["asleep"]))
	assert_false(bool(slow.widget_state()["asleep"]))
	assert_true(game.card.move(1, 0), "Teleport goes on top")
	assert_eq(game.card.dash_owner(), tele)
	slow.set(&"held", true)
	await wait_physics_frames(4)
	assert_false(bool(slow.get(&"active")), "the lower one sleeps")
	assert_true(bool(slow.widget_state()["asleep"]))
	await wait_process_frames(2)
	assert_eq((game.player.get_node(^"Kit") as KitActor).ring, &"blink")
	game.card.eject(game.card.find("teleport"))
	assert_eq(game.card.dash_owner(), slow)
	assert_true(bool(game.player.get(&"dash_locked")), "still replaced")
	await wait_physics_frames(4)
	assert_true(bool(slow.get(&"active")), "and it wakes")
	slow.set(&"held", false)
	game.card.eject(game.card.find("slow_motion"))
	assert_null(game.card.dash_owner())
	assert_false(bool(game.player.get(&"dash_locked")))


# --- Crates ------------------------------------------------------------------------------------

func test_crates_stand_on_free_tiles_break_under_a_shot_and_give_their_loot() -> void:
	await _boot()
	_slot1("crates")
	var m := game.card.module("crates")
	assert_eq(_crates().size(), 0, "none in the start room")
	var loot := _rng(1)
	loot.state = RunState.loot_rng.state
	var r := await _fight()
	var list: Array = m.call(&"crates_of", r)
	assert_between(list.size(), 1, Tuning.card_crates_max)
	assert_eq(_crates().size(), list.size())
	assert_ne(RunState.loot_rng.state, loot.state, "dealt from loot_rng")
	var unseen: StageRoom = null
	for q in game.stage.rooms:
		if q.kind == StageRoom.NORMAL and q.index != r.index:
			unseen = q
	var game_state := RunState.gameplay_rng.state
	assert_gt((m.call(&"crates_of", unseen) as Array).size(), 0)
	assert_eq(RunState.gameplay_rng.state, game_state, "never from gameplay_rng")
	for q: Array in list:
		var c := Vector2i(int(q[0]), int(q[1]))
		assert_true(StageRoom.floor_rect().grow(-40.0).has_point(StageRoom.tile_center(c.x, c.y)), "on the floor")
		for b: Array in r.blocks:
			assert_false(Rect2i(b[0], b[1], b[2], b[3]).has_point(c), "off the blocks")
		assert_eq(String(q[2]), "", "M74: what a crate holds is drawn when it breaks (a luck draw)")
	# The same room again: the same crates.
	var text := str(list)
	game.enter_room(r.index, "")
	await wait_physics_frames(3)
	assert_eq(str(m.call(&"crates_of", r)), text)
	# One of each, by hand.
	while list.size() < 4:
		list.append([4 + list.size() * 3, StageRoom.rows - 5, "bits", false])
	for i in 4:
		list[i][2] = ["bits", "heart", "feet", "hands"][i]
	game.enter_room(r.index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(3)
	assert_eq(_crates().size(), 4)
	var nodes := _crates()
	var bits := _bits_on_floor()
	var shot := Node2D.new()
	shot.set_script(load("res://tests/gut/test_m73.gd").FakeShot)
	add_child_autofree(shot)
	# An enemy's shot does not break one.
	shot.set(&"faction", &"enemy")
	EventBus.projectile_hit_wall.emit(shot, (nodes[0] as Node2D).position, Vector2.UP)
	assert_eq(int(m.get(&"broken")), 0)
	shot.set(&"faction", &"player")
	EventBus.projectile_hit_wall.emit(shot, (nodes[0] as Node2D).position + Vector2(-20, 0), Vector2.LEFT)
	assert_eq(int(m.get(&"broken")), 1, "a shot breaks it")
	await wait_physics_frames(3)
	assert_eq(_bits_on_floor(), bits + Tuning.card_crate_bits, "bits")
	assert_eq(_crates().size(), 3)
	var hearts := _hearts_on_floor()
	EventBus.projectile_hit_wall.emit(shot, (nodes[1] as Node2D).position, Vector2.UP)
	await wait_physics_frames(3)
	assert_eq(_hearts_on_floor(), hearts + 1, "a heart")
	# A blast breaks one too: the feet buff.
	EventBus.explosion.emit((nodes[2] as Node2D).position + Vector2(20, 0), 40.0)
	assert_eq(float(game.player.get(&"speed_mult")), Tuning.card_crate_speed, "faster for the room")
	assert_eq(String(m.get(&"buff")), "feet")
	EventBus.projectile_hit_wall.emit(shot, (nodes[3] as Node2D).position, Vector2.UP)
	await wait_physics_frames(2)
	assert_eq(game.reload_mult, Tuning.card_crate_reload)
	assert_almost_eq(game.loadout().current().card_reload_s, Tuning.card_reload_s * Tuning.card_crate_reload, 0.001, "quicker reloads")
	assert_eq(int(m.get(&"buffs")), 2)
	assert_eq(int(m.widget_state()["left"]), 0)
	# M74f: at 1.0 one buff at a time (hands replaced feet), and it outlives the room (timed);
	# the broken crates stay broken.
	assert_eq(float(game.player.get(&"speed_mult")), 1.0, "1.0: the new buff replaced the running one")
	var other := await _fight(1)
	assert_eq(game.reload_mult, Tuning.card_crate_reload, "a buff no longer ends with the room")
	m.call(&"tick", Tuning.card_crate_buff_s)
	assert_eq(game.reload_mult, 1.0, "it ends when its time is up")
	await wait_physics_frames(2)
	assert_almost_eq(game.loadout().current().card_reload_s, Tuning.card_reload_s, 0.001)
	assert_gt(_crates().size(), 0, "the next room has its own")
	game.enter_room(r.index, "")
	await wait_physics_frames(3)
	assert_eq(_crates().size(), 0, "broken for good")
	# Ejected: the crates standing go, a buff ends, the bits stay.
	game.enter_room(other.index, "")
	await wait_physics_frames(3)
	var standing: Array = m.call(&"standing")
	(m.call(&"crates_of", other) as Array)[(standing[0] as CardCrate).index][2] = "feet"
	m.call(&"break_crate", standing[0])
	assert_eq(float(game.player.get(&"speed_mult")), Tuning.card_crate_speed)
	game.bits = 9
	game.card.eject(game.card.find("crates"))
	await wait_physics_frames(2)
	assert_eq(_crates().size(), 0)
	assert_eq(float(game.player.get(&"speed_mult")), 1.0)
	assert_eq(game.bits, 9, "what it gave stays")
	# Slotted again: this stage's rooms keep what was broken.
	_slot1("crates")
	game.enter_room(r.index, "")
	await wait_physics_frames(3)
	assert_eq(_crates().size(), 0, "an eject does not refill a room")


class FakeShot extends Node2D:
	var faction: StringName = &"player"


func test_the_same_seed_deals_the_same_crates() -> void:
	var texts: Array[String] = []
	for round_n in 2:
		await _boot(21)
		_slot1("crates")
		var r := await _fight()
		texts.append(str(game.card.module("crates").call(&"crates_of", r)))
		game.free()
		RunState.reset(1)
	assert_eq(texts[0], texts[1])
	assert_ne(texts[0], "[]")


# --- Swarm -------------------------------------------------------------------------------------

func test_swarm_brings_more_enemies_each_weaker() -> void:
	await _boot()
	_slot1("swarm")
	var m := game.card.module("swarm")
	var r := await _fight()
	var extra: int = m.get_script().extra_for(r.spawns.size())
	assert_gt(extra, 0)
	assert_eq(extra, roundi(r.spawns.size() * (Tuning.card_swarm_count - 1.0)))
	assert_eq(_foes().size(), r.spawns.size() + extra, "more of them")
	assert_eq(int(m.get(&"extra")), extra)
	for e in _foes():
		var h := Component.find(e, Health) as Health
		assert_true(e.has_meta(&"card_swarm"))
		assert_eq(h.max_hp(), roundf(h.max_hp()), "whole points")
		# M103: a plain enemy's HP takes the stage ramp first (CardFoes.common_hp), then x0.6 whole.
		var plain := {"beetle": 3.0 * Tuning.card_beetle_hp, "worm": 3.0, "spy": 2.0, "bomb": 2.0, "trojan": Tuning.tank_hp}
		var look := CardFoes.look_of(e)
		if plain.has(look):
			var ramp := 1.0 if look == "trojan" else CardFoes.common_hp(1)   # M103.1: not the trojan
			assert_eq(h.max_hp(), maxf(1.0, roundf(float(plain[look]) * ramp * Tuning.card_swarm_hp)), "%s weaker, whole" % look)
		assert_true(StageRoom.floor_rect().has_point((e as Node2D).global_position), "on the floor")
	assert_eq(int(m.widget_state()["extra"]), mini(9, extra))
	# More kills: the room is clean only when the extra ones are dead too.
	var kills := game.kills
	await _kill_all()
	assert_gte(game.kills - kills, r.spawns.size() + extra)
	assert_true(r.cleared)
	# Ejected: the next room comes in at its own count, at full HP.
	game.card.eject(game.card.find("swarm"))
	var next := await _fight()
	assert_eq(_foes().size(), next.spawns.size())
	for e in _foes():
		assert_false(e.has_meta(&"card_swarm"))


# --- Champion ----------------------------------------------------------------------------------

func _champion() -> Node:
	for e in _foes():
		if e.has_meta(&"card_champion"):
			return e
	return null


func test_champion_crowns_one_enemy_a_room_and_pays_a_rank_once() -> void:
	await _boot()
	_slot1("champion")
	var m := game.card.module("champion")
	var r := await _fight()
	var crowned := 0
	for e in _foes():
		crowned += int(e.has_meta(&"card_champion"))
	assert_eq(crowned, 1, "one champion")
	var champ := _champion()
	var kit := champ.get_node(^"Kit") as KitActor
	# M74f: the crown comes with the widget's spark (TransformFx): end the beat now.
	for fx in game._ui.get_children():
		if fx is TransformFx:
			(fx as TransformFx).finish()
	assert_true(kit.crown and kit.bar, "clearly marked: a crown and a life bar")
	assert_gt(kit.px, KitActor.PX, "and drawn bigger")
	var h := Component.find(champ, Health) as Health
	var plain := {"beetle": 3.0 * Tuning.card_beetle_hp, "worm": 3.0, "spy": 2.0, "bomb": 2.0, "trojan": Tuning.tank_hp, "glitch": 3.0}
	assert_almost_eq(h.max_hp(), float(plain[CardFoes.look_of(champ)]) * (1.0 if CardFoes.look_of(champ) == "trojan" else CardFoes.common_hp(1)) * Tuning.card_champion_hp, 0.01, "tougher (M103: the stage ramp)")
	assert_gt(float(m.widget_state()["hp"]), 0.0)
	assert_eq(m.call(&"champion"), champ)
	# M74: its death pays bits (and, at 1.0, a heart); never a weapon rank.
	var w := game.loadout().current()
	var rank := w.rank - 1
	var bounty := _bits_on_floor()
	var bounty_hearts := _hearts_on_floor()
	_kill(champ)
	await wait_physics_frames(4)
	assert_eq(w.rank, rank + 1, "no rank from the bounty")
	assert_eq(_bits_on_floor() - bounty, Tuning.card_champion_bits_1 + Tuning.card_bits_per_kill, "the bounty (M102: 18 at 1.0)")
	assert_eq(_hearts_on_floor() - bounty_hearts, 1, "and a heart at 1.0")
	assert_eq(int(m.get(&"paid")), 1)
	assert_eq(float(m.widget_state()["hp"]), 0.0)
	# The room is not clean yet: leaving and coming back does not bring a second bounty.
	assert_false(r.cleared)
	game.enter_room(r.index, "")
	await wait_physics_frames(4)
	assert_null(_champion(), "once a room")
	await _kill_all()
	assert_eq(w.rank, rank + 1)
	# At the rank cap: bits instead.
	game.loadout().upgrade(w.def.id, 9)
	assert_eq(w.rank, Tuning.card_rank_cap)
	await _fight()
	champ = _champion()
	assert_not_null(champ)
	var at := (champ as Node2D).global_position
	for e in _foes():
		if e != champ:
			e.queue_free()
	await wait_physics_frames(2)
	var bits := _bits_on_floor()
	_kill(champ)
	await wait_physics_frames(4)
	assert_eq(w.rank, Tuning.card_rank_cap)
	assert_eq(_bits_on_floor() - bits, Tuning.card_champion_bits_1 + Tuning.card_bits_per_kill, "bits when the weapon is maxed (%s)" % at)
	# Ejected: the champion standing is a plain enemy again and pays nothing; ranks stay.
	await _fight()
	champ = _champion()
	assert_not_null(champ)
	game.card.eject(game.card.find("champion"))
	assert_false((champ.get_node(^"Kit") as KitActor).crown)
	_kill(champ)
	await wait_physics_frames(4)
	assert_eq(w.rank, Tuning.card_rank_cap, "what it gave stays")
	await _kill_all()
	await _fight()
	assert_null(_champion(), "none without the module")


# --- Locked room -------------------------------------------------------------------------------

func test_locked_room_seals_on_entry_and_leaves_a_cache() -> void:
	await _boot()
	_slot1("locked_room")
	var m := game.card.module("locked_room")
	assert_false(game.room_sealed(), "the start room is not sealed")
	var r := await _fight()
	assert_true(bool(m.get(&"sealed")))
	assert_eq(int(m.get(&"seals")), 1)
	for side: String in r.sides():
		assert_true(game.room_view.door_shut(side), "%s is shut" % side)
	assert_false(bool(m.widget_state()["open"]))
	# Pushing at a sealed door does not let the player out.
	var side0: String = r.doors.keys()[0]
	var bumps := game.locked_bumps
	game.player.global_position = StageRoom.door_gap(side0).get_center()
	await wait_physics_frames(3)
	assert_eq(game.current, r.index, "still inside")
	assert_gt(game.locked_bumps, bumps, "the door answers")
	game.player.global_position = StageRoom.entry_point(side0)
	await _kill_all()
	assert_true(r.cleared)
	assert_false(bool(m.get(&"sealed")))
	var gate := game.stage.gate()
	for side: String in r.sides():
		if int(gate[0]) == r.index and String(gate[1]) == side:
			assert_eq(game.room_view.door_kind(side), "boss", "the boss door keeps its own lock")
		else:
			assert_false(game.room_view.door_shut(side), "%s opened" % side)
	# The cache.
	assert_true(m.call(&"cache_waits"), "a data cache appears")
	var cache: CardCache = m.get(&"_cache")
	assert_true(StageRoom.floor_rect().has_point(cache.position))
	assert_true(bool(m.widget_state()["cache"]))
	# Left behind, it waits in its room.
	var other := await _fight(0)
	assert_false(m.call(&"cache_waits"))
	var far := StageRoom.floor_rect().position + Vector2(40, 40)   # away from where a cache lands
	game.player.global_position = far
	await _kill_all()
	game.enter_room(r.index, "")
	game.player.global_position = far
	await wait_physics_frames(3)
	assert_true(m.call(&"cache_waits"), "it waited")
	cache = m.get(&"_cache")
	var bits := _bits_on_floor()
	var loot := RunState.loot_rng.state
	# M74: the cache is solid and opens with E from beside it.
	game.player.global_position = cache.position + Vector2(Tuning.card_cache_size.x / 2.0 + 20.0, 0)
	await wait_physics_frames(4)
	assert_false(cache.open, "standing by it does not open it")
	assert_true(cache.near, "the E cap shows")
	game.press(&"interact")
	await wait_physics_frames(2)
	assert_true(cache.open, "E opens it")
	assert_eq(int(m.get(&"opened")), 1)
	assert_eq(_bits_on_floor() - bits, Tuning.card_cache_bits + (Tuning.card_cache_rich_bits if bool(m.get(&"rich")) else 0), "its bits")
	assert_ne(RunState.loot_rng.state, loot, "the rich cache is a loot_rng draw")
	assert_false(m.call(&"open_cache"), "once")
	game.enter_room(other.index, "")
	game.player.global_position = far
	await wait_physics_frames(3)
	assert_true(m.call(&"cache_waits"), "the other room's cache is still there")
	game.enter_room(r.index, "")
	await wait_physics_frames(3)
	assert_false(m.call(&"cache_waits"), "an opened cache is gone")
	# Ejected inside a sealed room: it opens; no cache comes.
	var third := await _fight()
	assert_true(game.room_sealed())
	game.card.eject(game.card.find("locked_room"))
	assert_false(game.room_sealed())
	for side: String in third.sides():
		if game.room_view.door_kind(side) != "boss":
			assert_false(game.room_view.door_shut(side))
	await _kill_all()
	for c in game.world.get_children():
		assert_false(c is CardCache and not c.is_queued_for_deletion(), "no cache without the module")


# --- Timer -------------------------------------------------------------------------------------

func _par_tag() -> ParTag:
	for c in game.get_node(^"Machine/Art").get_children():
		if c is ParTag and not c.is_queued_for_deletion():
			return c
	return null


func test_timer_pays_a_clear_under_par_and_never_punishes() -> void:
	await _boot()
	_slot1("timer")
	var m := game.card.module("timer")
	var tag := _par_tag()
	assert_not_null(tag, "the small clock in the room")
	assert_eq(tag.shown(), "", "nothing outside a timed room")
	var r := await _fight()
	assert_true(bool(m.get(&"running")))
	var n := r.spawns.size()
	assert_almost_eq(float(m.get(&"par")), Tuning.card_timer_base + Tuning.card_timer_per_enemy * n, 0.01, "the par")
	assert_eq(tag.shown(), "run")
	# M116.2: the clock sits right of the buff bar, inside the status bar's height (not under the keys).
	await wait_physics_frames(2)
	var bar_right := game.buff_bar.position.x + game.buff_bar.size().x
	assert_gt(tag.position.x, bar_right, "right of the buff bar")
	var status: Rect2 = game.hud_links.status
	assert_true(tag.position.y >= status.position.y and tag.position.y + KitMods.PAR_H <= status.end.y, "within the status bar's row")
	var left := float(m.get(&"left"))
	await wait_physics_frames(30)
	assert_almost_eq(left - float(m.get(&"left")), 0.5, 0.05, "it counts down")
	assert_true(bool(m.widget_state()["on"]))
	assert_gt(int(m.widget_state()["ticks"]), 0)
	var bits := _bits_on_floor()
	for e in _foes():
		e.queue_free()
	await wait_physics_frames(6)
	assert_true(r.cleared)
	assert_eq(int(m.get(&"beaten")), 1, "under par")
	assert_eq(String(m.get(&"clock")), "won")
	assert_eq(_bits_on_floor() - bits, Tuning.card_timer_bits, "it pays bits")
	assert_eq(tag.shown(), "won")
	# Over par: nothing is paid, nothing is taken.
	await _fight()
	var h := Component.find(game.player, Health) as Health
	var hp := h.hp()
	m.set(&"left", Tuning.card_timer_low - 0.1)
	await wait_physics_frames(2)
	assert_eq(tag.shown(), "low", "the last seconds")
	assert_true(bool(m.widget_state()["low"]))
	m.set(&"left", 0.02)
	await wait_physics_frames(4)
	assert_eq(int(m.get(&"passed")), 1)
	assert_eq(String(m.get(&"clock")), "lost")
	bits = _bits_on_floor()
	var held := game.bits
	var lying := bits - held
	for e in _foes():
		e.queue_free()
	await wait_physics_frames(6)
	assert_eq(int(m.get(&"beaten")), 1)
	assert_eq(_bits_on_floor(), bits, "no reward")
	assert_gte(game.bits, held, "no penalty")
	assert_lte(game.bits - held, lying, "only bits that already lay there")
	assert_eq(h.hp(), hp)
	# Swarm's extra enemies count in the par.
	_slot1("swarm")
	var third := await _fight()
	await wait_physics_frames(2)
	var extra: int = game.card.module("swarm").get(&"extra")
	assert_almost_eq(float(m.get(&"par")), Tuning.card_timer_base + Tuning.card_timer_per_enemy * (third.spawns.size() + extra), 0.01)
	# Ejected: no clock.
	game.card.eject(game.card.find("timer"))
	await wait_process_frames(2)
	assert_null(_par_tag())


# --- offers ------------------------------------------------------------------------------------

func test_the_offers_the_dev_key_and_the_boot_flag_can_deal_all_thirteen() -> void:
	var card := GameCard.new(null, 4)
	var offers := CardOffers.new()
	var rng := _rng(5)
	var seen := {}
	for i in 400:
		var o := offers.make(card, 0, 1.0, rng)
		seen[String(o["id"])] = true
	assert_eq(seen.size(), 35, "the AI can offer every module (M136: thirty-five)")
	var dev := {}
	for i in 22:
		dev[String(offers.debug_next(card)["id"])] = true
	assert_eq(dev.size(), 22, "F1 walks all of them")
	await _boot()
	for id in KitMods.IDS.slice(0, 4):
		assert_true(_slot1(id), id)
	await wait_process_frames(3)
	for i in 4:
		assert_eq(game.tower.widget_of(i), KitMods.IDS[i], "its widget is on the tower")
	for i in 4:
		game.card.eject(i)
	for id in KitMods.IDS.slice(4):
		assert_true(_slot1(id), id)
	await wait_process_frames(3)
	# M89: what snaps is a boost (here Teleport's, BLINK BOMB / SPEEDRUN); tags are still colours only.
	for f: Array in game.card.combos():
		assert_true(CardCombos.snaps(String(f[0])), String(f[0]))
	assert_eq(CardCombos.find(["swarm", "timer", "", ""]), [], "Swarm and Timer are both RISK: nothing")


# --- the stage chain ---------------------------------------------------------------------------

func test_deploy_leads_to_stage_two_then_three_then_the_end() -> void:
	await _boot(7, "terminal")
	_slot1("crates")
	_slot1("timer")
	game.bits = 33
	var lo := game.loadout()
	lo.upgrade(lo.current().def.id)
	var rank := lo.current().rank
	game.gain_heart()
	var hearts := (Component.find(game.player, Health) as Health).max_hp()
	var first := game.stage.text()
	game.memo["old_stage"] = {0: true}
	game.dropped.append({"id": "gold", "room": 0, "spot": Vector2.ZERO, "lock": 0})
	assert_true(game.terminal.buy(game.terminal.deploy_index()))   # M74b: E at the plate (keys 1-7 are gone)
	assert_eq(game.ended, &"", "the run goes on")
	assert_eq(game.stage_no, 2)
	assert_false(game.terminal.is_open)
	assert_false(get_tree().paused)
	assert_ne(game.stage.text(), first, "a new stage")
	assert_eq(game.stage.rooms.size(), Tuning.card_stage_rooms[1], "stage 2's room count (M79a: 11)")
	assert_true(game.stage.solvable())
	assert_true(game.stage.elite >= 0 and game.stage.fountain >= 0 and game.stage.boss >= 0, "elite, fountain, boss")
	assert_eq(game.current, game.stage.start)
	assert_eq(game.key, &"none")
	assert_false(game.stage.boss_open)
	assert_false(game.boss_dead)
	assert_eq(game.reward, "")
	assert_false(game.memo.has("old_stage"), "the rooms' memory is the stage's")
	assert_eq(game.dropped.size(), 0)
	assert_eq(game.hud.stage, game.stage, "the minimap is the new stage's")
	# What carries over.
	assert_eq(game.card.ids(), ["crates", "timer", "", ""] as Array[String])
	assert_eq(game.bits, 33)
	assert_eq(lo.current().rank, rank)
	assert_eq((Component.find(game.player, Health) as Health).max_hp(), hearts)
	# Stage 2 plays: a fight room has its enemies and the modules work in it.
	var r := await _fight()
	assert_gt(_foes().size(), 0)
	assert_gt(_crates().size(), 0)
	await _kill_all()
	assert_true(r.cleared)
	# Its boss, its terminal, then stage 3.
	assert_true(game.dev_room("terminal"))
	assert_true(game.terminal.is_open)
	assert_eq(game.terminal.stage_no, 2)
	game.terminal.buy(game.terminal.deploy_index())
	assert_eq(game.stage_no, 3)
	assert_eq(game.ended, &"")
	assert_true(game.dev_room("boss"))
	await wait_physics_frames(4)
	assert_not_null(game.boss, "stage 3 has its boss")
	assert_true(game.dev_room("terminal"))
	game.terminal.buy(game.terminal.deploy_index())
	# M110b: stage 3 is no longer the last. M111b: nor is stage 4. M112b: nor stage 5; the run ends after stage 6.
	assert_eq(game.ended, &"", "the run goes on after stage 3")
	assert_eq(game.stage_no, 4)
	assert_true(game.dev_room("terminal"))
	game.terminal.buy(game.terminal.deploy_index())
	assert_eq(game.ended, &"", "the run goes on after stage 4")
	assert_eq(game.stage_no, 5)
	assert_true(game.dev_room("terminal"))
	game.terminal.buy(game.terminal.deploy_index())
	assert_eq(game.ended, &"", "M112b: the run goes on after stage 5")
	assert_eq(game.stage_no, 6)
	assert_true(game.dev_room("terminal"))
	game.terminal.buy(game.terminal.deploy_index())
	assert_eq(game.ended, &"clean", "the run ends after stage 6")
	assert_eq(game.stage_no, 6)
	assert_eq(game.summary()["modules"], ["crates", "timer"])
	assert_true(get_tree().paused)
	RunState.clear_pauses()


func test_the_stage_flag_boots_into_a_stage_and_the_same_seed_gives_the_same_one() -> void:
	await _boot(9, "terminal")
	game.terminal.buy(game.terminal.deploy_index())
	var played := game.stage.text()
	game.free()
	RunState.reset(1)
	CardGame.next_stage_no = 2
	await _boot(9)
	assert_eq(game.stage_no, 2)
	assert_eq(game.stage.text(), played, "the stage a played run reaches")
	assert_eq(game.current, game.stage.start)
	game.free()
	RunState.reset(1)
	CardGame.next_stage_no = 9
	await _boot(9)
	# M110a: a dev boot goes up to the last stage built (stage 4), past the run's last stage.
	assert_eq(game.stage_no, maxi(Tuning.card_stages, Tuning.card_stages_built), "never past the last stage built")


# --- reduce_flashing ---------------------------------------------------------------------------

func _fx() -> int:
	var n := 0
	for c in game.world.get_children():
		n += int(c is KitFx and not c.is_queued_for_deletion())
	return n


func test_reduce_flashing_drops_the_new_flashes() -> void:
	await _boot()
	_slot1("teleport")
	var m := game.card.module("teleport")
	game.player.global_position = StageRoom.middle()
	var before := _fx()
	assert_true(m.call(&"blink", Vector2.RIGHT))
	assert_gt(_fx(), before, "the landing's ring and glint")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await wait_physics_frames(40)
	m.set(&"cooldown", 0.0)
	m.set(&"charges", 1)   # M74: a blink spends a charge
	before = _fx()
	game.blink_fx(Vector2.ZERO, StageRoom.middle())
	assert_eq(_fx(), before, "none under reduce_flashing")
	var cache := CardCache.new()
	cache.fresh = true
	add_child_autofree(cache)
	assert_true(cache.ready(), "the cache does not drop in: it is there")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	assert_false(cache.ready())
	cache.time_shift = 1000
	assert_true(cache.ready())
