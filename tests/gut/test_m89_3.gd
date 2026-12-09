extends GutTest
## M89.3 (owner 2026-12-06, "bank after armory upgraded reseted. level up too"): the armory's
## upgrade machine takes the chip out of its bay and pops it back one state up; what the module was
## building (the Bank's balance and debt, Level-up's bar, the Booster's gauge and packs, the
## Timer's streak) comes back with it (CardModule.carry / restore, GameCard.carried). Fails on
## M89.2 (013fd53): the re-slotted chip was a fresh install and the eject paid the balance out.

const TEST_LOG := "user://m89_3_check/runs.jsonl"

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
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	CardGame.next_room = "terminal"
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _stand(p: Vector2) -> void:
	game.player.global_position = p * CardGame.WORLD_PX
	game.player.velocity = Vector2.ZERO


## The armory upgrades bay `bay` (CHOOSE, CONFIRM; the serpent's overlay shut: the chip lands on
## the floor) and the popped chip is taken back.
func _armory_upgrade(bay: int) -> void:
	var t := game.terminal
	var id := game.card.at(bay).id
	_stand(Vector2(KitTerm.machine_at(t.size.x)) + Vector2(-14, 20))
	assert_true(t.load_bay(bay), "load %s" % id)
	assert_true(t.buy(t.pick_index()))
	t.finish_flash()
	var d: Dictionary = game.dropped.back()
	for x in game.dropped:
		x["lock"] = 0
	_stand(Vector2(d["spot"]) / CardGame.WORLD_PX)
	game.press(&"interact")
	assert_eq(game.card.find(id), bay, "%s back in its bay" % id)
	assert_eq(game.card.module(id).state, CardModule.ONE, "%s one state up" % id)


func test_the_bank_keeps_its_balance_and_pays_nothing_out() -> void:
	await _boot()
	game.card.slot_in("bank", 0)
	game.bits = 1000   # (the bank takes its share of bits coming in: set the wallet first)
	await wait_physics_frames(1)
	var bank := game.card.module("bank")
	bank.set(&"balance", 120)
	bank.set(&"banked", 150)
	var wallet := game.bits
	_armory_upgrade(0)
	bank = game.card.module("bank")
	assert_eq(int(bank.get(&"balance")), 120, "the balance survives the upgrade")
	assert_eq(int(bank.get(&"banked")), 150)
	assert_eq(game.bits, wallet - Tuning.card_term_up_pick_price, "only the price left the wallet: nothing paid out")
	assert_true(game.card.carried.is_empty())


func test_level_up_booster_and_timer_keep_their_progress() -> void:
	await _boot()
	game.card.slot_in("level_up", 0)
	game.card.slot_in("booster", 1)
	game.card.slot_in("timer", 2)
	var lv := game.card.module("level_up")
	(lv.get(&"meter") as RefCounted).set(&"level", 4)
	(lv.get(&"meter") as RefCounted).set(&"gems", 7)
	lv.set(&"picks", 3)
	var bo := game.card.module("booster")
	bo.set(&"packs", 2)
	(bo.get(&"meter") as RefCounted).set(&"kills", 5)
	game.card.module("timer").set(&"streak", 4)
	game.bits = 5000
	for bay in 3:
		_armory_upgrade(bay)
	lv = game.card.module("level_up")
	assert_eq(int((lv.get(&"meter") as RefCounted).get(&"level")), 4, "the level stays")
	assert_eq(int((lv.get(&"meter") as RefCounted).get(&"gems")), 7, "the bar's gems stay")
	assert_eq(int(lv.get(&"picks")), 3)
	bo = game.card.module("booster")
	assert_eq(int(bo.get(&"packs")), 2, "the stacked packs stay")
	assert_eq(int((bo.get(&"meter") as RefCounted).get(&"kills")), 5, "the gauge stays")
	assert_eq(int(game.card.module("timer").get(&"streak")), 4, "the par streak stays")


func test_a_plain_drop_is_still_a_fresh_install() -> void:
	await _boot()
	game.card.slot_in("booster", 0)
	game.card.module("booster").set(&"packs", 2)
	game.card.eject(0)
	game.card.slot_in("booster", 0)
	assert_eq(int(game.card.module("booster").get(&"packs")), 0, "only the armory carries progress")
