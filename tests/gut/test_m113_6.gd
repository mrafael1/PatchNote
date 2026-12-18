extends GutTest
## M113.6 (owner 2026-12-10, upgrade pacing): a free core (the boss's, the mascot's, a module's)
## raises a prototype to 1.0 and never further; with no prototype slotted it lies grey with its
## "+75" plate, pays Tuning.card_core_bits and Blob says why; the mascot offers no core then; the
## 1.0+ chips show a lock while a core lies; the armory still overclocks, at 150 / 200. All fail on
## M113 (a core raised any module below overclocked, the prices were 100 / 150, the core had no
## grey look, no tag, no lock).

const TEST_LOG := "user://m113_6_check/runs.jsonl"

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


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.tower.time_shift += 5000   # any install settles


## The mascot's core is dropped and taken at once (no flight: reduce_flashing, as test_m85).
func _core_taken() -> int:
	game.offer_upgrade()
	assert_false(game.core.is_empty(), "a core lies")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var bay := game.take_core()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	return bay


func test_a_core_raises_a_prototype_to_1_0_and_never_further() -> void:
	await _boot()
	game.card.slot_in("gold", 0, CardModule.ONE)
	game.card.slot_in("booster", 1, CardModule.PROTOTYPE)
	game.card.slot_in("timer", 2, CardModule.ONE)
	await wait_physics_frames(2)
	assert_eq(_core_taken(), 1, "the only prototype: the booster")
	assert_eq(game.card.at(1).state, CardModule.ONE)
	for i in 3:
		var bits := game.bits
		assert_eq(_core_taken(), -1, "no prototype left: bits")
		assert_eq(game.bits, bits + Tuning.card_core_bits)
	for i in 3:
		assert_eq(game.card.at(i).state, CardModule.ONE, "no core overclocks")
	assert_eq(game.upgrades, 1)


func test_a_spent_core_lies_grey_pays_75_and_blob_says_why() -> void:
	await _boot()
	assert_eq(Tuning.card_core_bits, 75)
	game.card.slot_in("gold", 0, CardModule.ONE)
	game.card.slot_in("timer", 1, CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	assert_false(game.tower.core_lock)
	game.offer_upgrade()
	await wait_physics_frames(2)
	assert_true(is_instance_valid(game.core_view))
	assert_true(game.core_view.grey, "nothing a core can raise: grey")
	assert_true(game.tower.core_lock, "the 1.0+ chips show their lock")
	var bits := game.bits
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	assert_eq(game.take_core(), -1)
	assert_eq(game.bits, bits + 75)
	assert_eq(game.perch.line, CardGame.CORE_CAP_LINE)
	assert_eq(game.card.at(0).state, CardModule.ONE)
	await wait_physics_frames(2)
	assert_false(game.tower.core_lock, "taken: the locks go")


func test_a_core_with_a_prototype_is_not_grey() -> void:
	await _boot()
	game.card.slot_in("gold", 0, CardModule.ONE)
	game.card.slot_in("booster", 1, CardModule.PROTOTYPE)
	game.offer_upgrade()
	await wait_physics_frames(2)
	assert_false(game.core_view.grey)


func test_a_second_core_while_one_lies_raises_only_a_prototype() -> void:
	await _boot()
	game.card.slot_in("gold", 0, CardModule.ONE)
	await wait_physics_frames(2)
	game.offer_upgrade()
	game.offer_upgrade()
	assert_eq(game.card.at(0).state, CardModule.ONE, "the at-once upgrade stops at 1.0 too")
	assert_eq(game.upgrade_drops, 0)
	game.card.slot_in("booster", 1, CardModule.PROTOTYPE)
	game.offer_upgrade()
	assert_eq(game.card.at(1).state, CardModule.ONE)
	assert_eq(game.card.at(0).state, CardModule.ONE)


func test_the_mascot_offers_no_core_without_a_prototype() -> void:
	await _boot()
	var offers := CardOffers.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	game.card.slot_in("gold", 0, CardModule.ONE)
	game.card.slot_in("timer", 1, CardModule.ONE)
	for i in 6:
		var o := offers.make(game.card, 0, 1.0, rng, 1)
		assert_false(CardOffers.is_upgrade(o), "every module 1.0: a module, never a core")
	game.card.slot_in("booster", 2, CardModule.PROTOTYPE)
	var o := offers.make(game.card, 0, 1.0, rng, 1)
	assert_true(CardOffers.is_upgrade(o), "a prototype: the stage's owed core")


func test_the_armory_still_overclocks_at_100_and_150() -> void:
	await _boot()
	assert_eq(Tuning.card_term_up_random_price, 100)   # M155 (owner 2026-12-18): 150 -> 100
	assert_eq(Tuning.card_term_up_pick_price, 150)   # M155: 200 -> 150
	game.card.slot_in("gold", 0, CardModule.ONE)
	assert_eq(game.card.upgradable(), [0] as Array[int], "the armory's draw keeps 1.0 modules")
	assert_eq(game.upgrade_random(), 0)
	assert_eq(game.card.at(0).state, CardModule.OVERCLOCKED)


func test_the_core_art_grey_tag_and_lock() -> void:
	var lit := KitMods.core_item(0)
	var spent := KitMods.core_item(0, true)
	assert_ne(lit.at(7, 8), spent.at(7, 8), "the heart is out")
	assert_eq(spent.at(7, 8), KitArt.c("grey", 2))
	var tag := KitMods.core_tag("V1.0", false)
	assert_eq(tag.w, KitArt.text_width("V1.0") + 4)
	assert_gt(tag.count(), 0)
	var lock := KitMods.lock_pip()
	assert_eq(Vector2i(lock.w, lock.h), Vector2i(7, 8))
