extends GutTest
## M138.2 (owner picks 2026-12-15): four secret pairs, card-wide (MUTAGEN: Evolve + Mutation, the room's
## rule also works for you; GUN DOG: Fusion + Trainer, the Fusion key feeds the spare gun to the monster
## beside you, which fires it; BLOWBACK: Undo + Overheat, a rewind vents the heat as a blast at the spot
## left; CTRL+Z: Undo + Crates, crates broken in the rewind's window stand again, empty) and CABLE
## MANAGEMENT (plain behaviour, no pair: the Grapple's hook passes through Port forwarding's ports).
## Every test fails on the M138.1 tree (no such names, no Mutation.mine / Trainer.feed /
## Overheat.blowback / Crates.unbreak / GrappleHook.via).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m138_2_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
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


func _boot(clear := true) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	if clear:
		await _kill_all()
		for p in get_tree().get_nodes_in_group(&"pickup"):
			p.get_parent().remove_child(p)
			p.queue_free()
		await wait_physics_frames(1)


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
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


## A tough beetle at `off` from the player (500 HP), standing still (its process off: it waits there).
func _foe(off: Vector2, hp := 500.0) -> Node2D:
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", _me() + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = hp
	h.hp_ratio = 1.0
	foe.global_position = _me() + off
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	return foe


func _hp(n: Node) -> float:
	return (Component.find(n, Health) as Health).hp()


func _rng() -> Array:
	return [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]


# --- 1. the four pairs ------------------------------------------------------------------------------

func test_the_four_pairs_form_card_wide_with_a_line_a_source_a_glyph_and_a_codex_cell() -> void:
	var pairs := {CardCombos.MUTAGEN: ["evolve", "mutation"], CardCombos.GUN_DOG: ["fusion", "trainer"],
		CardCombos.BLOWBACK: ["undo", "overheat"], CardCombos.CTRL_Z: ["undo", "crates"]}
	var sources := {CardCombos.MUTAGEN: "mutation", CardCombos.GUN_DOG: "trainer", CardCombos.BLOWBACK: "overheat",
		CardCombos.CTRL_Z: "undo"}
	assert_eq([CardCombos.MUTAGEN, CardCombos.GUN_DOG, CardCombos.BLOWBACK, CardCombos.CTRL_Z], ["MUTAGEN", "GUN DOG", "BLOWBACK", "CTRL+Z"])
	var cells := PatchBoard.entries_of(CardCombos.TABLE).map(func(e: Dictionary) -> String: return String(e["name"]))
	for name: String in pairs:
		var mem: Array = pairs[name]
		assert_eq(CardCombos.members(name), mem, name)
		assert_true(name in CardCombos.formed([mem[0], "gold", "", mem[1]]), "%s works card-wide (bays 0 and 3)" % name)
		assert_true(name in CardCombos.formed([mem[1], "", mem[0], ""]), "%s in any order" % name)
		assert_false(name in CardCombos.formed([mem[0], "", "", ""]), "%s needs both" % name)
		assert_false(CardCombos.legendary(name), "%s is a pair" % name)
		assert_false(CardCombos.snaps(name), "%s needs no touching bays" % name)
		assert_true(CardCombos.DESC.has(name) and String(CardCombos.DESC[name]).length() <= 22, "%s: its line" % name)
		assert_eq(CardCombos.source(name), String(sources[name]))
		assert_true(KitRoute.GLYPHS.has(name) and (KitRoute.GLYPHS[name] as Array).size() == 7, "%s has a glyph" % name)
		assert_true(name in cells, "%s has its CODEX cell" % name)
	assert_eq(CardCombos.TABLE.size(), 46)   # M138.2: MUTAGEN, GUN DOG, BLOWBACK, CTRL+Z
	assert_eq(KitBoard.layout(PatchBoard.entries_of(CardCombos.TABLE)), 2, "still two boards (38 pairs)")


## M138.2 (owner): the CODEX numbers are frozen: M138.1's stay where they were, the new pairs take
## U41-U44, no two combos share one, and the board labels read them.
func test_the_codex_numbers_are_frozen_and_never_shared() -> void:
	assert_eq(CardCombos.ref_of(CardCombos.HOTFIX), 39, "HOTFIX stays U39 after the new rows")
	assert_eq(CardCombos.ref_of(CardCombos.QUANTIZE), 40, "QUANTIZE stays U40")
	assert_eq(CardCombos.ref_of(CardCombos.BULLET_TIME), 1)
	assert_eq([CardCombos.ref_of(CardCombos.MUTAGEN), CardCombos.ref_of(CardCombos.GUN_DOG), CardCombos.ref_of(CardCombos.BLOWBACK),
		CardCombos.ref_of(CardCombos.CTRL_Z)], [41, 42, 43, 44], "the new pairs take the next numbers")
	var seen := {}
	for n: String in CardCombos.REFS:
		var r := int(CardCombos.REFS[n])
		assert_false(seen.has(r), "U%02d is %s's only" % [r, n])
		seen[r] = n
	for row: Array in CardCombos.TABLE:
		assert_gt(CardCombos.ref_of(String(row[0])), 0, "%s has its number" % row[0])
	var list := PatchBoard.entries_of(CardCombos.TABLE)
	KitBoard.layout(list)
	for e: Dictionary in list:
		assert_eq(String(e["ref"]), "U%02d" % CardCombos.ref_of(String(e["name"])), "%s's label" % e["name"])


# --- 2. MUTAGEN -------------------------------------------------------------------------------------

func _mutation(evolve := true) -> CardModule:
	if evolve:
		_slot("evolve", 0)
	return _slot("mutation", 3)


func test_mutagen_rush_hour_makes_you_faster_with_a_plate_and_ends_with_the_room() -> void:
	await _boot()
	var mut := _mutation()
	await _foe(Vector2(300, 0))   # the fight goes on (an empty room would clear and lift the rule)
	mut.call(&"_start", "rush", false)
	await wait_physics_frames(2)
	assert_true(bool(mut.call(&"mine")), "the rule works for you")
	assert_almost_eq(float(game.player.get(&"mutagen_mult")), Tuning.card_mutagen_rush, 0.0001, "you move faster too")
	var tag: Variant = mut.get(&"mine_tag")
	assert_true(is_instance_valid(tag), "the plate under your feet")
	assert_eq(String(mut.call(&"mine_title")), "YOU MOVE FASTER")
	mut.on_room_cleared(game.room())
	await wait_physics_frames(2)
	assert_eq(float(game.player.get(&"mutagen_mult")), 1.0, "it ends with the rule")
	assert_false(is_instance_valid(tag), "the plate goes")


func test_mutagen_ice_chills_the_enemy_you_hit_and_giants_takes_the_first_hit() -> void:
	await _boot()
	var mut := _mutation()
	var foe := await _foe(Vector2(160, 0))
	var speed := float(foe.get(&"_speed_mult"))
	mut.call(&"_start", "ice", false)
	var shot := Node2D.new()
	shot.set_meta(&"x", 1)
	add_child_autofree(shot)
	mut.on_shot_hit(shot, foe, foe.global_position)
	assert_almost_eq(float(foe.get(&"_speed_mult")), speed * Tuning.card_mutagen_chill, 0.0001, "ICE: your hit chills it")
	assert_eq((mut.call(&"chilled") as Array).size(), 1)
	mut.call(&"_stop")
	assert_almost_eq(float(foe.get(&"_speed_mult")), speed, 0.0001, "the chill ends with the rule")
	# GIANTS: the room's first hit on you is a heart smaller (a 1-heart hit: none); the next lands.
	mut.call(&"_start", "giants", false)
	var hit := DamageInfo.make(1.0, &"contact", &"enemy", foe.global_position, &"")
	assert_true(mut.guard_hit(hit), "the first 1-heart hit is gone whole")
	assert_false(mut.guard_hit(DamageInfo.make(1.0, &"contact", &"enemy", foe.global_position, &"")), "the second lands")
	var uses: Dictionary = mut.get(&"mine_uses")
	assert_true(uses.has("ice") and uses.has("giants"), "two rules' counterparts acted")


func test_mutagen_needs_both_modules() -> void:
	await _boot()
	var mut := _mutation(false)
	await _foe(Vector2(300, 0))
	mut.call(&"_start", "rush", false)
	await wait_physics_frames(2)
	assert_false(bool(mut.call(&"mine")))
	assert_eq(float(game.player.get(&"mutagen_mult")), 1.0, "no pair: the rule is the room's only")
	assert_false(is_instance_valid(mut.get(&"mine_tag")))
	var hit := DamageInfo.make(1.0, &"contact", &"enemy", _me(), &"")
	mut.call(&"_start", "giants", false)
	assert_false(mut.guard_hit(hit), "no shield")


# --- 3. GUN DOG -------------------------------------------------------------------------------------

func _team(off := Vector2(50, 0)) -> CardModule:
	var tr := _slot("trainer", 3)
	var foe := await _foe(off, 3.0)
	assert_true(bool(tr.call(&"capture", foe, true)), "a monster joins")
	await wait_physics_frames(2)
	var n := tr.call(&"body", 0) as TeamMonster
	n.global_position = _me() + off
	return tr


func test_gun_dog_feeds_the_spare_gun_and_the_monster_fires_its_shots() -> void:
	await _boot()
	var fu := _slot("fusion", 0)
	var tr := await _team()
	var lo := game.loadout()
	assert_true(lo.give(&"shotgun", 2), "a second gun")
	lo.select_slot(0)
	var spare: Weapon = lo.slots[1]
	var rank := spare.rank
	var hand: Weapon = lo.slots[0]
	assert_eq(int(tr.call(&"feed_target")), 0, "the monster beside you")
	fu.on_action(CardGame.FUSE)
	assert_eq(tr.call(&"gun_of", 0), spare, "the spare gun is the monster's")
	assert_eq(lo.slots.size(), 1, "it left the hand")
	assert_eq(lo.current(), hand, "the gun in hand stays")
	assert_eq(spare.rank, rank, "no rank changes")
	assert_eq(int(fu.get(&"fused")), 0, "no fusion")
	var n := tr.call(&"body", 0) as TeamMonster
	assert_eq(n.gun, CardGuns.look_of(spare), "drawn holding it")
	var fired := int(tr.call(&"fire_gun", 0, n, Vector2.RIGHT))
	assert_eq(fired, maxi(1, int(spare.value(&"pellets"))), "its pellets")
	await wait_physics_frames(1)
	var mine := 0
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if StringName(p.get(&"weapon_id")) == spare.id() and String(p.get(&"source_patch")) == "card:trainer0":
			mine += 1
			assert_almost_eq(float(p.get(&"damage")), float(spare.value(&"damage")) * Tuning.card_gundog_damage, 0.001, "monster damage")
	assert_eq(mine, fired, "the team's shots in the gun's look")
	# It fires on its own at an enemy in range.
	await _foe(Vector2(260, 0))
	var before := int(tr.get(&"dog_shots"))
	await wait_physics_frames(60)
	assert_gt(int(tr.get(&"dog_shots")), before, "it shoots its target")


func test_gun_dog_one_gun_a_monster_a_new_feed_replaces_and_the_stage_takes_it() -> void:
	await _boot()
	var fu := _slot("fusion", 0)
	var tr := await _team()
	var lo := game.loadout()
	lo.give(&"shotgun", 1)
	lo.select_slot(0)
	fu.on_action(CardGame.FUSE)
	var first: Weapon = tr.call(&"gun_of", 0)
	lo.give(&"laser", 1)
	lo.select_slot(0)
	fu.on_action(CardGame.FUSE)
	var second: Weapon = tr.call(&"gun_of", 0)
	assert_ne(second, first, "the new feed replaces the old")
	assert_eq(String(second.def.id), "laser")
	assert_eq(int(tr.get(&"feeds")), 2)
	# Away from the team the key fuses as ever (no feed).
	lo.give(&"shotgun", 1)
	(tr.call(&"body", 0) as TeamMonster).global_position = _me() + Vector2(400, 0)
	assert_eq(int(tr.call(&"feed_target")), -1, "nobody near")
	assert_false(bool(tr.call(&"feed")))
	# A new stage: the gun is gone.
	game.stage_no += 1
	tr.tick(0.016)
	assert_null(tr.call(&"gun_of", 0), "for the rest of the stage only")


# --- 4. BLOWBACK ------------------------------------------------------------------------------------

func test_blowback_vents_the_heat_as_a_blast_at_the_spot_left_and_empties_the_bar() -> void:
	await _boot()
	var undo := _slot("undo", 0)
	var hot := _slot("overheat", 3)
	await wait_physics_frames(10)
	game.player.global_position += Vector2(120, 0)
	await wait_physics_frames(4)
	var left := _me()
	var foe := await _foe(Vector2(30, 0))
	var far := await _foe(Vector2(0, 400))
	hot.set(&"heat", 0.8)
	undo.set(&"cooldown", 0.0)
	undo.set(&"pressed", true)
	await wait_physics_frames(2)
	assert_eq(int(undo.get(&"used")), 1, "it rewound")
	assert_eq(int(hot.get(&"blowbacks")), 1, "it blew")
	var lb: Array = hot.get(&"last_blowback")
	assert_almost_eq((lb[0] as Vector2).distance_to(left), 0.0, 3.0, "at the spot left")
	assert_almost_eq(float(lb[2]), 0.8, 0.05, "the heat vented")
	assert_almost_eq(float(lb[1]), lerpf(Tuning.card_blowback_radius[0], Tuning.card_blowback_radius[1], float(lb[2])), 0.01)
	assert_almost_eq(_hp(foe), 500.0 - Tuning.card_blowback_damage * float(lb[2]), 0.01, "the one there is hit")
	assert_eq(_hp(far), 500.0, "not past its radius")
	assert_lt(float(hot.get(&"heat")), 0.01, "the bar empties (the rewind heats nothing)")


func test_without_overheat_a_rewind_blows_nothing() -> void:
	await _boot()
	var undo := _slot("undo", 0)
	await wait_physics_frames(10)
	game.player.global_position += Vector2(120, 0)
	await wait_physics_frames(4)
	var foe := await _foe(Vector2(30, 0))
	undo.set(&"pressed", true)
	await wait_physics_frames(2)
	assert_eq(int(undo.get(&"used")), 1)
	assert_eq(_hp(foe), 500.0, "no blast")


# --- 5. CTRL+Z --------------------------------------------------------------------------------------

func _room_crate(crates: CardModule, off: Vector2i) -> CardCrate:
	var list: Array = crates.call(&"crates_of", game.room())
	list.clear()
	var t := Vector2i((_me() / Tuning.TILE).floor()) + off
	list.append([t.x, t.y, "", false])
	crates.call(&"_show", game.room())
	var s: Array = crates.call(&"standing")
	assert_eq(s.size(), 1)
	return s[0] as CardCrate


func _pickups() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion():
			n += 1
	return n


func test_ctrl_z_rebuilds_a_crate_broken_in_the_window_empty() -> void:
	await _boot()
	var undo := _slot("undo", 0)
	var crates := _slot("crates", 3, CardModule.ONE)
	var crate := await _room_crate(crates, Vector2i(3, -2))
	var spot := crate.position
	await wait_physics_frames(10)
	crates.call(&"break_crate", crate)
	await wait_physics_frames(2)
	assert_eq((crates.call(&"standing") as Array).size(), 0, "broken")
	undo.set(&"pressed", true)
	await wait_physics_frames(2)
	var s: Array = crates.call(&"standing")
	assert_eq(s.size(), 1, "it stands again")
	assert_eq((s[0] as CardCrate).position, spot, "on its tile")
	assert_true((s[0] as CardCrate).hollow, "drawn see-through")
	assert_true(bool(crates.call(&"empty", (crates.call(&"crates_of", game.room()) as Array)[0])), "marked empty")
	await _kill_all()
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	await wait_physics_frames(1)
	var loot := RunState.loot_rng.state
	var before := _pickups()
	crates.call(&"break_crate", s[0])
	await wait_physics_frames(2)
	assert_eq(RunState.loot_rng.state, loot, "no loot draw")
	assert_eq(_pickups(), before, "it drops nothing")
	assert_eq(String(crates.get(&"last")), "empty")
	assert_eq(int(crates.get(&"empties")), 1)


func test_ctrl_z_leaves_a_crate_broken_before_the_window() -> void:
	await _boot()
	var undo := _slot("undo", 0)
	var crates := _slot("crates", 3, CardModule.ONE)
	var crate := await _room_crate(crates, Vector2i(3, -2))
	crates.call(&"break_crate", crate)
	await wait_physics_frames(roundi((Tuning.card_undo_back + 0.5) * 60.0))
	undo.set(&"pressed", true)
	await wait_physics_frames(2)
	assert_eq(int(undo.get(&"used")), 1)
	assert_eq((crates.call(&"standing") as Array).size(), 0, "older than the window: it stays down")


# --- 6. CABLE MANAGEMENT ----------------------------------------------------------------------------

func test_the_hook_goes_through_a_port_and_catches_beyond_b() -> void:
	await _boot()
	var gr := _slot("grapple", 0)
	var port := _slot("port_forwarding", 3, CardModule.ONE)
	var a := _me() + Vector2(130, -6)
	var b := _me() + Vector2(-60, 160)
	assert_true(bool(port.call(&"place", a)), "port A")
	assert_true(bool(port.call(&"place", b)), "port B")
	var foe := await _foe(Vector2(140, 166))
	var input := game.player.get(&"input") as PlayerInput
	assert_true(bool(gr.call(&"throw", Vector2.RIGHT)))
	var hook := gr.get(&"hook") as GrappleHook
	var caught: Node2D = null
	var went := false
	for i in 40:
		await wait_physics_frames(1)
		if not is_instance_valid(hook):
			break
		went = went or not hook.via.is_empty()
		if hook.caught != null:
			caught = hook.caught
			break
	assert_true(went, "it went through the ports")
	assert_eq(int(port.get(&"hooks")), 1)
	assert_eq(caught, foe, "it caught the enemy beyond port B")
	for i in 30:
		await wait_physics_frames(1)
	assert_lt(foe.global_position.distance_to(_me()), 130.0, "pulled back through the ports to you")
	assert_true(input != null)


func test_without_ports_the_hook_flies_plain() -> void:
	await _boot()
	var gr := _slot("grapple", 0)
	var foe := await _foe(Vector2(140, 166))
	assert_true(bool(gr.call(&"throw", Vector2.RIGHT)))
	var hook := gr.get(&"hook") as GrappleHook
	for i in 30:
		await wait_physics_frames(1)
		if not is_instance_valid(hook):
			break
		assert_true(hook.via.is_empty())
	assert_eq(_hp(foe), 500.0, "the enemy off the line is never met")


# --- 7. no draw -------------------------------------------------------------------------------------

func test_the_pairs_draw_from_no_rng() -> void:
	await _boot()
	_slot("undo", 0)
	var hot := _slot("overheat", 1)
	var fu := _slot("fusion", 2)
	var tr := await _team()
	var lo := game.loadout()
	lo.give(&"shotgun", 1)
	lo.select_slot(0)
	await wait_physics_frames(10)
	var rng := _rng()
	fu.on_action(CardGame.FUSE)
	tr.call(&"fire_gun", 0, tr.call(&"body", 0), Vector2.RIGHT)
	hot.set(&"heat", 0.9)
	game.player.global_position += Vector2(60, 0)
	await wait_physics_frames(3)
	(game.card.module("undo")).set(&"pressed", true)
	await wait_physics_frames(3)
	assert_eq(int(hot.get(&"blowbacks")), 1)
	assert_eq(_rng(), rng, "feeding, the dog's shots and the blowback draw nothing")
