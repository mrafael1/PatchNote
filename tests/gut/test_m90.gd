extends GutTest
## M90 (owner 2026-12-07, the friend playtest: Quick-draw, Bank, Lucky 7 and Evolve were "too hard
## to understand"): Lucky 7 is the Lucky Charm and its "roll twice, keep the best" shows as two
## reels (a gold kill) or two dice (any other draw); Evolve's screen shows what each state evolves
## (the dash, the gun, the module below); Quick-draw and the Bank show their state's own numbers.
## Their new rules are tested where the old ones were (test_m75 Quick-draw and Bank, test_m77d the
## evolved Quick-draw, test_m77e the mark, test_m80 HIGH NOON, test_m84 the tiers).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m90_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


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


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _ui_of(type: Variant) -> Array:
	var out: Array = []
	for c in game._ui.get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _count(b: KitBuf, r: Rect2i, col: Color) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			n += int(b.at(x, y).is_equal_approx(col))
	return n


# --- Lucky Charm -------------------------------------------------------------------------------------

func test_lucky_7_is_named_lucky_charm_and_keeps_its_id() -> void:
	assert_eq(CardModules.title_of("lucky_7"), "Lucky Charm")
	assert_true(CardModules.DEFS.has("lucky_7"), "the id (saves, logs, combos) stays")
	assert_false(CardModules.DEFS.has("lucky_charm"))
	# Its icon is no seven any more: it differs from the reel's seven and is centred as the others.
	var icon := KitCard.icon("lucky_7", "LOOT")
	var box := icon.img.get_used_rect()
	assert_almost_eq(box.position.x + box.size.x / 2.0, 8.0, 0.5, "centred")


func test_a_luck_roll_remembers_the_roll_it_threw_away() -> void:
	await _boot()
	var rng := RandomNumberGenerator.new()
	var seq := [3, 1]
	var score := func(v: Variant) -> float: return float(v)
	var roll := func(_r: RandomNumberGenerator) -> int: return seq.pop_front()
	assert_eq(int(game.luck_roll(rng, roll, score, 9)), 3)
	assert_false(bool(game.last_luck["charm"]), "no module: one plain roll")
	assert_null(game.last_luck["lost"])
	var lucky := _slot("lucky_7")
	seq.assign([1, 4])   # the lambda holds this array: refill it, never rebind
	assert_eq(int(game.luck_roll(rng, roll, score, 9)), 4, "the better of two")
	assert_eq([bool(game.last_luck["charm"]), int(game.last_luck["lost"]), bool(game.last_luck["improved"])], [true, 1, true])
	seq.assign([4, 2])
	assert_eq(int(game.luck_roll(rng, roll, score, 9)), 4)
	assert_eq([int(game.last_luck["lost"]), bool(game.last_luck["improved"])], [2, false], "the second roll lost")
	lucky.upgrade()
	lucky.upgrade()
	seq.assign([2])
	assert_eq(int(game.luck_roll(rng, roll, score, 9)), 9, "overclocked: the jackpot")
	assert_eq(int(game.last_luck["lost"]), 2, "the plain roll it replaced")


func test_a_gold_kill_with_the_charm_turns_two_reels_and_keeps_the_better() -> void:
	await _boot()
	var gold := _slot("gold")
	var foe := Node2D.new()
	foe.set_meta(&"card_gold", true)
	add_child_autofree(foe)
	foe.global_position = Vector2(400, 300)
	gold.on_kill(foe, null)
	var plain: ReelPop = _ui_of(ReelPop)[0]
	assert_false(plain.twin(), "no charm: one reel")
	assert_eq(plain.phase(), "spin")
	assert_almost_eq(plain.reveal(), ReelPop.SPIN, 0.0001)
	plain.free()
	_slot("lucky_7")
	gold.on_kill(foe, null)
	var pops := _ui_of(ReelPop)
	assert_eq(pops.size(), 1)
	var pop: ReelPop = pops[0]
	assert_true(pop.twin(), "the charm: two reels")
	assert_eq(pop.lost, int(game.last_luck["lost"]), "the other roll")
	assert_eq(pop.sym, int(gold.get(&"last")), "the kept one is the result")
	assert_gte(float(mod_score(pop.sym)), float(mod_score(pop.lost)), "the better is kept")
	assert_eq(_ui_of(LuckyPop).size(), 0, "the reel shows it: no second pop")
	# Both turn, then the lost one is struck out before the kept symbol holds and flies.
	assert_eq(pop.phase(), "spin")
	pop.time_shift = int((ReelPop.SPIN + ReelPop.LOCK * 0.5) * 1000.0)
	assert_eq(pop.phase(), "lock")
	assert_almost_eq(pop.reveal(), ReelPop.SPIN + ReelPop.LOCK, 0.0001)
	assert_eq(pop.sym_at(), pop.at + Vector2(ReelPop.TWIN_X, -14), "the kept reel is the right one")
	pop.time_shift = int((pop.reveal() + 0.02) * 1000.0)
	assert_eq(pop.phase(), "hold")
	pop.time_shift = int((pop.end_time() + 0.05) * 1000.0)
	await wait_process_frames(2)
	assert_eq(_ui_of(ReelPop).size(), 0, "then it goes")
	assert_false(get_tree().paused)


func mod_score(sym: int) -> float:
	return float({4: 0.0, 0: 1.0, 2: 2.0, 3: 3.0, 1: 4.0}[sym])


func test_any_other_improved_draw_pops_two_dice() -> void:
	await _boot()
	_slot("lucky_7")
	var rng := RandomNumberGenerator.new()
	var seq := [0, 5]
	game.luck_roll(rng, func(_r: RandomNumberGenerator) -> int: return seq.pop_front(), func(v: Variant) -> float: return float(v), 9, null, Vector2(500, 300))
	var pops := _ui_of(LuckyPop)
	assert_eq(pops.size(), 1)
	var pop: LuckyPop = pops[0]
	assert_true(pop.rolling(), "both dice tumble first")
	pop.time_shift = int((LuckyPop.ROLL + 0.02) * 1000.0)
	assert_false(pop.rolling())
	assert_eq([pop.face(0), pop.face(1)], [1, 5], "they stop on a low face and a six")
	assert_ne(LuckyPop.die(1, false, true).img.get_data(), LuckyPop.die(1, false, false).img.get_data(), "the low one is struck out")
	assert_gt(_count(LuckyPop.die(5, true, false), Rect2i(0, 0, 9, 9), Color.WHITE), 20, "the kept one wears a white rim")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	pop.time_shift = 0
	assert_false(pop.rolling(), "reduce_flashing: nothing tumbles")


# --- Evolve's screen ---------------------------------------------------------------------------------

func test_evolve_shows_the_dash_then_the_gun_then_the_module() -> void:
	var lime := KitArt.ramp("lime")
	var screen := Rect2i(4, 4, 56, 23)
	var base := {"gun": "pistol", "reach": [true, true, true], "lamps": [true, true, true], "mod": "gold", "mod_tag": "RISK", "still": true}
	var shots: Array[KitBuf] = []
	for lv in 3:
		var s := base.duplicate()
		s["level"] = lv
		shots.append(KitCard._widget_1("evolve", s, 0.0))
	assert_ne(shots[0].img.get_data(), shots[1].img.get_data(), "the prototype is not the 1.0's screen")
	assert_ne(shots[1].img.get_data(), shots[2].img.get_data())
	# The prototype shows no gun: its screen is the player's dash frame with speed lines.
	var gun := KitForge.gun_small("pistol" + KitGuns.EVO)
	var has_gun := func(b: KitBuf) -> bool:
		for y in range(screen.position.y, screen.end.y - gun.h + 1):
			for x in range(screen.position.x, screen.end.x - gun.w + 1):
				var same := true
				for j in gun.h:
					for i in gun.w:
						if gun.at(i, j).a > 0.0 and not b.at(x + i, y + j).is_equal_approx(gun.at(i, j)):
							same = false
							break
					if not same:
						break
				if same:
					return true
		return false
	assert_false(bool(has_gun.call(shots[0])), "no gun on the prototype")
	assert_true(bool(has_gun.call(shots[1])), "1.0: the evolved gun")
	assert_false(bool(has_gun.call(shots[2])), "overclocked: the module, not the gun")
	assert_gt(_count(shots[0], Rect2i(33, 9, 4, 12), lime[4]), 0, "the dash's speed lines")
	# Overclocked: the module's icon on a tile with the lime fold; "?" tiles while nothing is there.
	assert_gt(_count(shots[2], Rect2i(51, 7, 6, 6), lime[4]), 5, "the lime corner fold")
	var none := base.duplicate()
	none["level"] = 2
	none["mod"] = ""
	none["lamps"] = [true, true, false]
	var waiting := KitCard._widget_1("evolve", none, 0.0)
	assert_eq(_count(waiting, Rect2i(51, 7, 6, 6), lime[4]), 0, "no fold while no chip is evolved")
	assert_ne(waiting.img.get_data(), shots[2].img.get_data())


func test_evolve_tells_its_widget_its_state_and_its_target() -> void:
	await _boot()
	var evo := _slot("evolve")
	var ws: Dictionary = evo.call(&"widget_state")
	assert_eq([int(ws["level"]), String(ws["mod"])], [0, ""])
	assert_eq(ws["lamps"], [true, false, false], "prototype: the dash only")
	evo.upgrade()
	await wait_physics_frames(2)
	ws = evo.call(&"widget_state")
	assert_eq(int(ws["level"]), 1)
	assert_true(bool((ws["lamps"] as Array)[1]), "1.0: the gun in hand evolved")
	evo.upgrade()
	_slot("gold", CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	ws = evo.call(&"widget_state")
	assert_eq([int(ws["level"]), String(ws["mod"]), String(ws["mod_tag"])], [2, "gold", CardModules.tag_of("gold")], "overclocked: the chip below")


# --- every state its own widget ----------------------------------------------------------------------

func test_the_four_reworked_modules_draw_one_widget_a_state() -> void:
	for id: String in ["quick_draw", "bank", "lucky_7", "evolve"]:
		assert_true(id in KitStates.BY_LEVEL, "%s draws by level" % id)
		var seen := {}
		for lv in 3:
			seen[KitCard._widget_1(id, {"level": lv, "still": true}, 0.0).img.get_data()] = true
		assert_eq(seen.size(), 3, "%s: three different drawings" % id)
		for st in 3:
			var b := KitCard.widget(id, {}, 0.0, st, false)
			assert_eq(Vector2i(b.w, b.h), Vector2i(KitCard.WW, KitCard.WH), "%s state %d dresses" % [id, st])


func test_quick_draw_widget_counts_its_seconds_and_shows_its_multiplier() -> void:
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	var dial := Rect2i(3, 5, 33, 33)
	var full0 := KitCard._widget_1("quick_draw", {"level": 0, "on": true, "boost": 1.0, "still": true}, 0.0)
	var full1 := KitCard._widget_1("quick_draw", {"level": 1, "on": true, "boost": 1.0, "still": true}, 0.0)
	var half1 := KitCard._widget_1("quick_draw", {"level": 1, "on": true, "boost": 0.5, "still": true}, 0.0)
	var idle1 := KitCard._widget_1("quick_draw", {"level": 1, "on": false, "boost": 0.0, "still": true}, 0.0)
	var full2 := KitCard._widget_1("quick_draw", {"level": 2, "on": true, "boost": 1.0, "still": true}, 0.0)
	assert_eq(_count(full0, dial, cy[4]), 4 * 9, "prototype: 4 half-second cells (2 s, M103), 3 x 3 px each")
	assert_eq(_count(full1, dial, cy[4]), 8 * 9, "1.0: 8 cells (4 s, M103), still 3 x 3 px each")
	assert_eq(_count(half1, dial, cy[4]), 4 * 9, "half the boost left: half the cells")
	assert_eq(_count(idle1, dial, cy[4]), 0, "no boost: all out")
	assert_eq(_count(full2, dial, cy[4]), 0, "overclocked: the cells burn gold")
	assert_eq(_count(full2, dial, gd[4]), 8 * 9)


## M95: HAIR TRIGGER and STEADY HAND (M89's named pairs) are gone: Quick-draw over Auto-fire is a
## RAPID LINK (cyan), the draw boost keeps its length.
func test_quick_draw_over_auto_fire_is_a_rapid_link_not_hair_trigger() -> void:
	await _boot()
	assert_true(game.card.slot_in("quick_draw", 0, 0))
	var qd := game.card.module("quick_draw")
	assert_eq(float(qd.call(&"boost_s")), Tuning.card_qd_boost_s)
	assert_true(game.card.slot_in("auto_fire", 1, 0))
	assert_true(game.card.has_combo("RAPID LINK"))
	assert_almost_eq(float(qd.call(&"boost_s")), Tuning.card_qd_boost_s, 0.0001, "the draw time unchanged")
