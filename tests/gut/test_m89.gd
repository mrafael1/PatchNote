extends GutTest
## M89 (owner 2026-12-06, "snap boosts"): every module works on the whole card; touching bays
## snap into small stat boosts (GameCard.boost). M95 made the snap a colour (CardCombos.LINKS):
## M100 rewrote these tests for it.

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


## M95 (owner 2026-12-08, "colour is the boost") replaced M89's named pairs: a seam links when the
## upper module's bottom colour is the lower one's top colour, and gives that colour's boost.
func test_auto_fire_and_infinite_ammo_snap_and_boosts_add_up() -> void:
	var card := GameCard.new(null, 4)
	assert_true(card.slot_in("auto_fire", 0))
	assert_true(card.slot_in("infinite_ammo", 2))
	assert_eq(card.boost("damage"), 0.0, "apart: no boost")
	assert_eq(card.links(), [false, false, false] as Array[bool])
	assert_true(card.move(2, 1))
	assert_eq(card.combos(), [["POWER LINK", 0, 1]], "the owner's example pair snaps red over red")
	assert_almost_eq(card.boost("damage"), 0.1, 0.0001)
	# Two seams of one colour add up.
	var c2 := GameCard.new(null, 4)
	for pair: Array in [["auto_fire", 0], ["mutation", 1], ["evolve", 2]]:
		assert_true(c2.slot_in(String(pair[0]), int(pair[1])))
	assert_almost_eq(c2.boost("damage"), 0.2, 0.0001, "POWER LINK twice")
	assert_eq(CardCombos.source("POWER LINK"), "swarm", "its colour's module")
	assert_true(CardCombos.snaps("POWER LINK"))
	assert_false(CardCombos.snaps(CardCombos.STRATEGY_MODE), "M128: the 3-chip legendary works anywhere")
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
	assert_almost_eq(float(w.value(&"damage")), dmg * 1.1, 0.0001, "POWER LINK: +10% damage")
	assert_almost_eq(float(w.value(&"cooldown")), cd, 0.0001, "no fire-rate link")
	assert_almost_eq(float(game.player.get(&"boost_speed")), 1.1, 0.0001, "SWIFT LINK: +10% move speed")
	game.card.move(1, 3)   # [auto_fire, teleport, timer, infinite_ammo]: no seam matches
	await wait_physics_frames(2)
	assert_almost_eq(float(w.value(&"damage")), dmg, 0.0001, "broken: the old damage")
	assert_almost_eq(float(game.player.get(&"boost_speed")), 1.0, 0.0001, "orange over violet: broken too")


func test_loader_link_shortens_the_lent_reload() -> void:
	await _boot()
	_at("time_reload", 0)
	_at("bank", 1)
	await wait_physics_frames(2)
	assert_true(game.card.has_combo("LOADER LINK"), "orange over orange")
	for w in game.loadout().slots:
		if w.card_mag > 0:
			assert_almost_eq(w.card_reload_s, Tuning.card_reload_s * game.reload_mult * 0.85, 0.0001, "LOADER LINK: -15%")


func test_the_old_named_pairs_give_nothing() -> void:
	await _boot()
	var gold := _at("gold", 0)
	var skulls := int((gold.call(&"odds") as Array)[4][1])
	_at("lucky_7", 1)
	assert_eq(int((gold.call(&"odds") as Array)[4][1]), skulls, "M95: JACKPOT is gone")
	var total := 0
	for row: Array in gold.call(&"odds"):
		total += int(row[1])
	assert_eq(total, 100, "the strip still sums to 100")
	game.card.eject(0)
	game.card.eject(1)
	var fl := _at("flask", 0)
	fl.set(&"charges", 0)
	fl.set(&"kills", 0)
	_at("locked_room", 1)
	fl.on_room_cleared(null)
	assert_eq(int(fl.get(&"kills")), 0, "M95: SAFE ROOM is gone")
