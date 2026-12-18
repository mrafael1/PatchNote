extends GutTest
## M155 (owner 2026-12-18, mockup v56b): the armory's GUN BENCH. The wall sells no gun; in the two
## weapon cards' place it upgrades the gun in hand +1 / +2 / +3 (80 / 100 / 120 bits, +15% damage
## a step, MAX at +3). The +N lives on that Weapon object: it stays through a switch, a drop and a
## pick-up, and a fusion keeps the higher of its parents'. Module upgrades drop to 100 / 150; the
## late stages' HP rises; the late elites drop rarer guns more often.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m155_check/runs.jsonl"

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


func _boot(seed_n := 7, room := "terminal") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _lo() -> Loadout:
	return game.loadout()


func _hand(ids: Array) -> void:
	var lo := _lo()
	lo.clear()
	for i in ids.size():
		if i == 0:
			lo.replace_slot(0, StringName(ids[i]), 1)
		else:
			lo.set_weapon(StringName(ids[i]), 1)


func test_the_numbers() -> void:
	assert_eq(Tuning.card_gun_plus_prices, [80, 100, 120] as Array[int])
	assert_almost_eq(Tuning.card_gun_plus_step, 0.25, 0.0001, "M155.3: +25% a step (+75% at +3)")
	assert_eq(Tuning.card_term_up_random_price, 100)
	assert_eq(Tuning.card_term_up_pick_price, 150)
	assert_eq(Tuning.card_term_module_price, 50, "unchanged")
	assert_eq(Tuning.card_stage_hp, [1.0, 1.15, 1.3, 1.5, 1.7, 2.05, 2.3] as Array[float])
	assert_eq(CardTerminal.plus_price(0), 80)
	assert_eq(CardTerminal.plus_price(2), 120)
	assert_eq(CardTerminal.plus_price(3), -1, "MAX")


func test_the_bench_raises_the_gun_in_hand_to_max() -> void:
	await _boot()
	var t := game.terminal
	var w := _lo().current()
	var base := float(w.value(&"damage"))
	game.bits = 1000
	var paid := 0
	for n in 3:
		assert_true(t.buy(0), "step +%d" % (n + 1))
		paid += Tuning.card_gun_plus_prices[n]
		assert_eq(w.card_plus, n + 1)
		assert_eq(game.bits, 1000 - paid)
		assert_almost_eq(float(w.value(&"damage")), base * (1.0 + 0.25 * (n + 1)), 0.0001, "+25% a step")
	assert_eq(int(t.rows()[0]["price"]), -1, "MAX: nothing more on sale")
	assert_false(t.buy(0), "refused at +3")
	assert_eq(game.bits, 1000 - paid)
	assert_eq(w.rank, 1, "damage only: no rank (Level-up keeps the ranks)")
	assert_eq(t.bought, ["gun_up:pistol:1", "gun_up:pistol:2", "gun_up:pistol:3"] as Array[String])


func test_the_bench_follows_the_gun_in_hand_and_the_plus_stays_on_each_gun() -> void:
	await _boot()
	var t := game.terminal
	_hand(["pistol", "shotgun"])
	var lo := _lo()
	lo.active = 0
	game.bits = 1000
	assert_true(t.buy(0))
	assert_eq(String(t.rows()[0]["gun"]), "pistol")
	lo.active = 1
	assert_eq(String(t.rows()[0]["gun"]), "shotgun", "a switch shows the other gun")
	assert_eq(int(t.rows()[0]["plus"]), 0)
	assert_eq(int(t.rows()[0]["price"]), Tuning.card_gun_plus_prices[0], "its own +1")
	lo.active = 0
	assert_eq(int(t.rows()[0]["plus"]), 1, "the pistol kept its +1")


func test_the_plus_survives_a_drop_and_a_pick_up() -> void:
	await _boot()
	var w := _lo().current()
	w.card_plus = 2
	var spot := game.terminal.floor_world().get_center()
	game.floor_guns.place(String(w.def.id), CardGame.TERMINAL_ROOM, spot, Vector2.INF, w)
	_lo().clear()
	assert_true(game.floor_guns.take(0))
	assert_eq(_lo().current(), w, "the very same gun")
	assert_eq(_lo().current().card_plus, 2)


func test_a_fusion_keeps_the_higher_plus() -> void:
	await _boot(7, "")
	_hand(["shotgun", "launcher"])
	_lo().slots[0].card_plus = 1
	_lo().slots[1].card_plus = 3
	var fused := CardGuns.fuse(_lo(), CardModule.ONE)
	assert_not_null(fused)
	assert_eq(fused.card_plus, 3)


func test_the_late_elites_drop_rarer_guns_more_often() -> void:
	assert_false(Tuning.card_elite_late_weights.has(3), "stages up to KERNEL keep card_drop_weights")
	for s: int in [4, 5, 6]:
		var row: Array = Tuning.card_elite_late_weights[s]
		var base: Array = Tuning.card_drop_weights.back()
		assert_true(int(row[2]) >= int(base[2]), "stage_no %d: epics never rarer than before" % s)
	assert_gt(Tuning.card_elite_late_gun_chance, Tuning.card_elite_gun_chance)
	await _boot(7, "")
	var id := game.drop_gun(StageRoom.middle(), Vector2(0, 70), [0, 0, 1])
	assert_eq(CardGuns.tier(id), CardGuns.EPIC, "the weights given win over the stage's")


func test_the_wall_draws_the_bench_in_each_state() -> void:
	for plus in 4:
		var st := {"bits": 90, "hearts": 3, "max": 4, "heal": {"price": 15, "can": true, "full": false}, "module": {}, "near": "bench",
			"bench": {"gun": "pistol", "tier": 0, "plus": plus, "max": 3, "price": CardTerminal.plus_price(plus), "can": true, "rank": 1, "pips": 0,
				"open": 5, "mag": 6, "step": 15, "blink": 1 if plus > 0 else -1}}
		var g := KitTerm.wall(KitTerm.REF_W, st)
		assert_eq(g.w, KitTerm.REF_W)
	var empty := KitTerm.wall(KitTerm.REF_W, {"bench": {}, "heal": {"full": true}})
	assert_eq(empty.h, KitTerm.WALL_H, "no gun in hand: EMPTY HAND")


## M155.1 (owner, playing M155: "the weapon in its slot doesn't have a little plus one"): the HUD's
## weapon card carries the gun's +N, and a buy blinks it.
func test_the_hud_card_shows_the_plus_and_a_buy_blinks_it() -> void:
	await _boot()
	var t := game.terminal
	assert_eq(int(game.tower.card(0)["plus"]), 0, "no tag before a buy")
	assert_false(game.tower.plus_flashing(0))
	game.bits = 1000
	assert_true(t.buy(0))
	assert_eq(int(game.tower.card(0)["plus"]), 1, "the card's +1")
	assert_true(game.tower.plus_flashing(0), "the tag blinks after the buy")
	assert_true(t.buy(0))
	assert_eq(int(game.tower.card(0)["plus"]), 2)


func test_the_plus_tag_draws_its_number() -> void:
	var one := KitTower.plus_tag(1).img.get_data()
	assert_ne(one, KitTower.plus_tag(2).img.get_data(), "+1 and +2 differ")
	assert_ne(one, KitTower.plus_tag(1, true).img.get_data(), "the blink differs")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	game.bits = 1000
	assert_true(game.terminal.buy(0))
	assert_false(game.tower.plus_flashing(0), "no blink under reduce_flashing")


## M155.1 (owner review of the bench): the E key cap sits in the bench's own socket, clear of the
## white brackets round it; the HUD's +N tag sits above the card's window, off the gun's drawing.
func test_the_bench_key_clears_the_brackets_and_the_tag_clears_the_window() -> void:
	await _boot()
	var r := Rect2(KitTerm.bench_rect())
	var cap := Rect2(game.terminal._cap_at(0), Vector2(KitCard.KEY))
	assert_true(cap.position.x >= r.position.x + 2, "the cap is right of the left brackets")
	assert_true(cap.end.y <= r.end.y - 2, "the cap is above the bottom brackets")
	assert_true(r.encloses(cap), "inside the bench")
	assert_lte(Tower.PLUS_TAG_Y + KitTower.plus_tag(3).h, 3, "the tag ends on the window's rim (its inside starts at 3)")
