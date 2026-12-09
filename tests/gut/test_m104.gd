extends GutTest
## M104 (owner 2026-12-09): Level-up a little weaker (rank damage 3 x1.4, 5 x1.75, 6 x1.9) and rank 6
## unlocks no mechanic any more (Fusion still keeps its parents'); Quick-draw's boost is not
## refreshed by a switch made while it runs. All three fail on M103.1.

const TEST_LOG := "user://m104_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for a: StringName in [&"weapon_prev", &"weapon_next"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


func test_rank_damage_is_lower() -> void:
	assert_eq([WeaponCurve.mult(1), WeaponCurve.mult(2), WeaponCurve.mult(3), WeaponCurve.mult(4), WeaponCurve.mult(5), WeaponCurve.mult(6)],
		[1.0, 1.0, 1.4, 1.4, 1.75, 1.9], "x1.4 at 3, x1.75 at 5, x1.9 at 6")


func test_rank_six_adds_no_mechanic_but_fusion_keeps_one() -> void:
	var w := Weapon.new(WeaponDB.get_weapon(&"pistol"), 6, WeaponCurve.DEEP)
	assert_false(w.has_trait(&"chain"), "a rank-6 pistol has no CHAIN")
	assert_false(CardRankSix.has(w))
	var r := Weapon.new(WeaponDB.get_weapon(&"revolver"), 6, WeaponCurve.DEEP)
	assert_false(CardRankSix.mech(r, "revolver"), "nor a rank-6 revolver its DEAD-EYE")
	w.card_six.append(&"revolver")
	assert_true(CardRankSix.mech(w, "revolver"), "a fused gun's kept mechanic still works")


func test_quick_draw_switch_during_the_boost_does_not_refresh_it() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	assert_true(game.loadout().give(&"shotgun", 1))
	game.loadout().select_slot(0)
	assert_true(game.card.slot_in("quick_draw", -1, CardModule.ONE))
	var m := game.card.module("quick_draw")
	await _press(&"weapon_prev")
	assert_eq(int(m.get(&"draws")), 1)
	await wait_physics_frames(60)
	var left := float(m.get(&"boost_left"))
	await _press(&"weapon_prev")
	assert_eq(int(m.get(&"draws")), 1, "no new draw while it runs")
	assert_lt(float(m.get(&"boost_left")), left, "not refreshed: it keeps draining")
	while bool(m.call(&"boosting")):
		await wait_physics_frames(5)
	await _press(&"weapon_prev")
	assert_eq(int(m.get(&"draws")), 2, "after it runs out, a switch starts it again")
	assert_almost_eq(float(m.get(&"boost_left")), float(m.call(&"boost_s")), 0.2)
