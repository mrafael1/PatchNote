extends GutTest
## M77e (owner playtest 2026-12-04): floor guns are drawn small (the held side view) with a
## rarity outline instead of a plate; the elite's gun and the champion's new gun are drawn by
## rarity per stage (no more epic-only drops); Quick-draw's prototype fills in 3 s and a draw shot
## shows a draining "x2" over the player.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m77e_check/runs.jsonl"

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


# --- 1. the floor gun ---------------------------------------------------------------------------

func test_a_floor_gun_is_the_small_side_view_not_the_card_drawing() -> void:
	for id: String in ["pistol", "laser", "packet_smg", "overflow_rail", "bit_gun"]:
		var small := KitGuns.floor_gun(id, KitArt.ink())
		var big := KitGuns.big(id)
		assert_lt(small.w, big.w, "%s: narrower than its card drawing" % id)
		assert_lte(small.h, 13, "%s: about the hand's size" % id)
	# An evolved gun keeps its evolved colours.
	assert_ne(KitGuns.floor_gun("pistol", KitArt.ink()).img.get_data(),
			KitGuns.floor_gun("pistol" + KitGuns.EVO, KitArt.ink()).img.get_data(), "evolved colours")


func test_the_rarity_is_the_outline_and_the_plate_is_gone() -> void:
	var d := GunDrop.new()
	d.gun = "pistol"
	assert_eq(d.edge(), KitArt.ink(), "a common gun: the plain ink outline")
	d.gun = "laser"
	assert_eq(d.edge(), KitArt.c("cyan", 3), "rare: cyan")
	d.gun = "packet_smg"
	assert_eq(d.edge(), KitArt.c("violet", 3), "epic: violet")
	d.gun = "bit_gun"
	assert_ne(d.edge(0), d.edge(1), "legendary: the prism steps")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	assert_eq(d.edge(0), d.edge(1), "...still under reduce_flashing")
	d.gun = "packet_smg"
	var b := KitGuns.floor_gun("packet_smg", d.edge())
	var edge := 0
	for y in b.h:
		for x in b.w:
			edge += int(b.at(x, y).to_html() == KitArt.c("violet", 3).to_html())   # 8-bit pixels
	assert_gt(edge, 10, "the outline is drawn in the rarity colour")
	d.free()
	var src := FileAccess.get_file_as_string("res://card/gun_drop.gd")
	assert_false(src.contains("draw_rect(Rect2(-pw"), "no rarity plate under the gun")


# --- 2. drops by rarity -------------------------------------------------------------------------

func test_drop_weights_follow_the_stage() -> void:
	await _boot()
	game.stage_no = 1
	assert_eq(game.drop_weights(), [60, 32, 8] as Array[int])
	game.stage_no = 2
	assert_eq(game.drop_weights(), [30, 50, 20] as Array[int])
	game.stage_no = 3
	assert_eq(game.drop_weights(), [10, 50, 40] as Array[int])
	game.stage_no = 7
	assert_eq(game.drop_weights(), [10, 50, 40] as Array[int], "the last row past stage 3")


func test_stage_one_drops_commons_and_rares_not_only_epics() -> void:
	await _boot()
	game.stage_no = 1
	var tiers := {}
	for i in 40:
		var id := game.drop_gun(StageRoom.middle())
		tiers[CardGuns.tier(id)] = true
		game.floor_guns.clear()
	assert_true(tiers.has(CardGuns.COMMON), "commons drop")
	assert_true(tiers.has(CardGuns.RARE), "rares drop")
	Tuning.card_drop_weights = [[0, 0, 100]]
	assert_true(game.drop_gun(StageRoom.middle()) in CardGuns.EPICS, "the weights decide")


func test_a_champion_can_drop_a_gun_at_most_once_a_room() -> void:
	Tuning.card_champion_gun_chance_oc = 1.0
	await _boot()
	var m := _slot("champion", CardModule.OVERCLOCKED)
	await _fight()
	await wait_seconds(1.0)   # the crowning beats
	var champs := 0
	for e in _foes():
		champs += int(e.has_meta(&"card_champion"))
	assert_gt(champs, 1, "overclocked: every common enemy is a champion")
	await _kill_all()
	assert_eq(int(m.get(&"guns")), 1, "one gun a room")
	assert_eq(game.floor_guns.count_in(game.current), 1, "it lies on the floor")


func test_a_champion_never_drops_a_gun_at_chance_zero() -> void:
	Tuning.card_champion_gun_chance = 0.0
	await _boot()
	var m := _slot("champion")
	await _fight()
	await wait_seconds(1.0)
	await _kill_all()
	assert_eq(int(m.get(&"paid")), 1, "the champion paid")
	assert_eq(int(m.get(&"guns")), 0)
	assert_eq(game.floor_guns.count_in(game.current), 0)


# --- 3. Quick-draw ------------------------------------------------------------------------------

func test_quick_draw_prototype_fills_in_three_seconds() -> void:
	assert_eq(Tuning.card_qd_fill_s, 3.0)


func test_a_draw_shot_shows_a_draining_x2_over_the_player() -> void:
	await _boot()
	assert_true(game.loadout().give(&"shotgun", 1))
	game.loadout().select_slot(0)
	var m := _slot("quick_draw")
	(m.get(&"_charge") as Dictionary)[game.loadout().slots[1]] = 1.0
	game.loadout().select_slot(1)
	await wait_physics_frames(6)
	assert_eq(int(m.get(&"draws")), 1, "a draw shot")
	var mark: DrawMark = null
	for c in game._ui.get_children():
		if c is DrawMark:
			mark = c
	assert_not_null(mark, "the mark over the player")
	assert_eq(mark.text, "X2")
	assert_almost_eq(mark.life, Tuning.card_qd_mark_s, 0.001)
	var head := Vector2(game.room_at) + (game.player.global_position / CardGame.WORLD_PX).round()
	assert_eq(mark.position, head, "it follows the player")
	var full := mark.level()
	mark.time_shift = int(Tuning.card_qd_mark_s * 500.0)
	assert_lt(mark.level(), full, "it drains")
	assert_gt(mark.level(), 0.0)
	mark.time_shift = int(Tuning.card_qd_mark_s * 1000.0) + 50
	await wait_physics_frames(3)
	assert_false(is_instance_valid(mark) and not mark.is_queued_for_deletion(), "then it goes")
	assert_eq(DrawMark.label(3.5), "X3.5")
