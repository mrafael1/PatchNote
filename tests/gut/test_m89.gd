extends GutTest
## M89 (owner 2026-12-06, "snap boosts"): every module works on the whole card; two modules that
## work well together snap when their bays touch and give one small named stat boost
## (CardCombos.BOOSTS, GameCard.boost). These fail on the M88 tree (1bbe063): no BOOSTS, no
## GameCard.boost, no Weapon.card_boost, no Player.boost_speed.

const TEST_LOG := "user://m89_check/runs.jsonl"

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
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _at(id: String, bay: int) -> CardModule:
	assert_true(game.card.slot_in(id, bay), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func test_auto_fire_and_infinite_ammo_snap_and_boosts_add_up() -> void:
	var card := GameCard.new(null, 4)
	assert_true(card.slot_in("auto_fire", 0))
	assert_true(card.slot_in("infinite_ammo", 2))
	assert_eq(card.boost("fire_rate"), 0.0, "apart: no boost")
	assert_eq(card.links(), [false, false, false] as Array[bool])
	assert_true(card.move(2, 1))
	assert_eq(card.combos(), [["AUTO FIRE ++", 0, 1]], "the owner's example pair snaps now")
	assert_almost_eq(card.boost("fire_rate"), 0.15, 0.0001)
	# Two snaps on one stat add up (SIDESTEP and REEL-IN never meet: two dash modules; LOCKDOWN and
	# STACKED DECK both feed the pack gauge).
	var c2 := GameCard.new(null, 4)
	for pair: Array in [["path", 0], ["booster", 1], ["locked_room", 2]]:
		assert_true(c2.slot_in(String(pair[0]), int(pair[1])))
	assert_almost_eq(c2.boost("pack_gauge"), 0.35, 0.0001, "STACKED DECK + LOCKDOWN")
	assert_eq(CardCombos.source("AUTO FIRE ++"), "auto_fire", "its colour is the first member's")
	assert_true(CardCombos.snaps("AUTO FIRE ++") and CardCombos.snaps("STEP MODE"))
	assert_false(CardCombos.snaps("HOT LOOP"), "a pair interaction is card-wide, not a snap")


func test_the_gun_and_player_boosts_follow_the_layout() -> void:
	await _boot()
	var w := game.loadout().current()
	var cd := float(w.value(&"cooldown"))
	var dmg := float(w.value(&"damage"))
	_at("auto_fire", 0)
	_at("infinite_ammo", 1)
	_at("timer", 2)
	_at("teleport", 3)
	await wait_physics_frames(2)
	assert_almost_eq(float(w.value(&"cooldown")), cd / 1.15, 0.0001, "AUTO FIRE ++: +15% fire rate")
	assert_almost_eq(float(w.value(&"damage")), dmg, 0.0001, "no damage boost")
	assert_almost_eq(float(game.player.get(&"boost_speed")), 1.1, 0.0001, "SPEEDRUN: +10% move speed")
	game.card.move(1, 3)   # [auto_fire, teleport, timer, infinite_ammo]
	await wait_physics_frames(2)
	assert_almost_eq(float(w.value(&"cooldown")), cd, 0.0001, "broken: the old rate")
	assert_almost_eq(float(game.player.get(&"boost_speed")), 1.1, 0.0001, "timer and teleport still touch")
	game.card.eject(2)
	await wait_physics_frames(2)
	assert_almost_eq(float(game.player.get(&"boost_speed")), 1.0, 0.0001)


func test_quick_mag_shortens_the_lent_reload() -> void:
	await _boot()
	_at("time_reload", 0)
	_at("crates", 1)
	await wait_physics_frames(2)
	for w in game.loadout().slots:
		if w.card_mag > 0:
			assert_almost_eq(w.card_reload_s, Tuning.card_reload_s * game.reload_mult * 0.85, 0.0001, "QUICK MAG: -15%")


func test_jackpot_cuts_the_skulls_and_safe_room_pays_a_share_of_a_flask() -> void:
	await _boot()
	var gold := _at("gold", 0)
	var skulls := int((gold.call(&"odds") as Array)[4][1])
	_at("lucky_7", 1)
	assert_eq(int((gold.call(&"odds") as Array)[4][1]), roundi(skulls * 0.5), "JACKPOT: half the skulls")
	var total := 0
	for row: Array in gold.call(&"odds"):
		total += int(row[1])
	assert_eq(total, 100, "the strip still sums to 100")
	game.card.eject(0)
	game.card.eject(1)
	var fl := _at("flask", 0)
	fl.set(&"charges", 0)
	fl.set(&"kills", 0)
	fl.on_room_cleared(null)
	assert_eq(int(fl.get(&"kills")), 0, "alone: a clear gives nothing")
	_at("locked_room", 1)
	fl.on_room_cleared(null)
	assert_eq(int(fl.get(&"kills")), maxi(1, roundi(Tuning.card_flask_kills * 0.25)), "SAFE ROOM: a quarter of a charge")
