extends GutTest
## M77f (owner playtest 2026-12-04): Level-up needs twice the gems; when nothing can be levelled
## the level is blocked (the bar holds full with a lock, gems add nothing, no heal) until something
## can level; a bonus-heart level shows a heart with an up arrow over the "LVL UP" beat.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m77f_check/runs.jsonl"

var game: CardGame
var _saved := {}


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_saved = {"elite": Tuning.card_elite_gun_chance, "champ": Tuning.card_champion_gun_chance,
		"champ_oc": Tuning.card_champion_gun_chance_oc, "weights": Tuning.card_drop_weights.duplicate(true)}


func after_each() -> void:
	Input.action_release(&"shoot")
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	Tuning.card_elite_gun_chance = _saved["elite"]
	Tuning.card_champion_gun_chance = _saved["champ"]
	Tuning.card_champion_gun_chance_oc = _saved["champ_oc"]
	Tuning.card_drop_weights = _saved["weights"]
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO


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


func _fight() -> StageRoom:
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared:
			game.enter_room(r.index, "")
			game.player.global_position = StageRoom.middle()
			await wait_physics_frames(4)
			return r
	return null


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func _gem(m: CardModule, n: int) -> void:
	m.call(&"_on_gem", n)


func _max_out(m: CardModule) -> void:
	var lo := game.loadout()
	for w in lo.slots:
		lo.set_weapon(w.def.id, lo.rank_cap)
	game.level_hearts = int(m.call(&"hearts_of", m.state))


func test_a_level_needs_twice_the_gems() -> void:
	await _boot()
	var m := _slot("level_up")
	assert_eq(Tuning.card_level_xp_mult, 2.0)
	assert_eq(int(m.get(&"meter").call(&"next_need")), 6, "level 2 at 6 gems (Auto: 3)")
	_gem(m, 5)
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"picks")), 0)
	_gem(m, 1)
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"picks")), 1, "the 6th gem levels")
	assert_eq(int(m.get(&"meter").call(&"next_need")), 16, "level 3 at 16")


func test_a_level_is_blocked_until_something_can_level() -> void:
	await _boot()
	var m := _slot("level_up")
	_max_out(m)
	assert_false(bool(m.call(&"can_level")))
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()   # one heart missing
	var hp := h.hp()
	_gem(m, 6)
	await wait_physics_frames(3)
	assert_eq(int(m.get(&"waiting")), 1, "the level waits")
	assert_true(bool(m.call(&"blocked")))
	assert_eq(int(m.get(&"picks")), 0, "nothing given")
	assert_eq(h.hp(), hp, "no heal any more")
	var ws := m.widget_state()
	assert_true(bool(ws["blocked"]))
	assert_eq(float(ws["xp"]), 1.0, "the bar holds full")
	var gems := int(m.get(&"meter").get(&"gems"))
	_gem(m, 20)
	assert_eq(int(m.get(&"meter").get(&"gems")), gems, "gems add nothing while blocked")
	# Something can level again (a gun under the cap): the held level is given.
	var lo := game.loadout()
	lo.set_weapon(lo.slots[0].def.id, 1)
	await wait_physics_frames(3)
	assert_eq(int(m.get(&"picks")), 1, "given at once")
	assert_eq(lo.slots[0].rank, 2)
	assert_false(bool(m.call(&"blocked")))


func test_the_blocked_widget_is_drawn_dim_with_a_lock() -> void:
	var full := KitCard.widget("level_up", {"xp": 1.0, "lv": 4, "pips": 1, "flash": false, "blocked": false}, 0.0, 0, false)
	var stuck := KitCard.widget("level_up", {"xp": 1.0, "lv": 4, "pips": 1, "flash": false, "blocked": true}, 0.0, 0, false)
	assert_ne(full.img.get_data(), stuck.img.get_data(), "the blocked bar looks different")
	# M82 (v17 batch 2): the bar holds full with a 5 x 5 lock on its fill (x 54..58), and the waiting
	# level's chevron drops to a dim orange (not the bright "pick me" orange).
	var lock := 0
	for y in range(5, 10):
		for x in range(54, 59):
			lock += int(stuck.at(x, y).to_html() == KitArt.c("gold", 3).to_html())
	assert_gt(lock, 4, "a gold lock on the bar")
	var bright := 0
	var dim := 0
	for y in range(15, 41):
		for x in range(24, 38):
			bright += int(stuck.at(x, y).to_html() == KitArt.c("orange", 3).to_html())
			dim += int(stuck.at(x, y).to_html() == KitArt.c("orange", 1).to_html())
	assert_eq(bright, 0, "no bright chevron while blocked")
	assert_gt(dim, 0, "the waiting level's chevron is dim orange")


func test_a_heart_level_shows_a_heart_with_an_arrow() -> void:
	await _boot()
	var m := _slot("level_up")
	var lo := game.loadout()
	for w in lo.slots:
		lo.set_weapon(w.def.id, lo.rank_cap)
	game.level_hearts = 0
	m.call(&"level_now")
	assert_eq(String((m.get(&"last") as Dictionary)["kind"]), "hp")
	var beat: LevelBeat = null
	for c in game._ui.get_children():
		if c is LevelBeat:
			beat = c
	assert_not_null(beat)
	assert_true(beat.heart, "the heart icon")
	assert_eq(beat.gun, "")
	assert_gt(LevelBeat.heart_up().count(), 30)
