extends GutTest
## M102 (owner 2026-12-09, friends' feedback: the hard modules must pay so you feel it): the LINK
## CHIP pickup, Champion's CROWN RUSH and numbers, Locked room's tiers, the Swarm horde, Timer's
## full streak, the widget's reward pop. These fail on the M101.2 tree (22967fc): no
## CardGame.drop_link_chip / crown_rush / reward_fx, no Tower.reward_flash.

const TEST_LOG := "user://m102_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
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
	RunState.clear_time_factor(CardGame.HURT_STOP)
	HumanInput.release_hud()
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


func _chips() -> Array[Pickup]:
	var out: Array[Pickup] = []
	for e in game.get_tree().get_nodes_in_group(&"pickup"):
		var p := e as Pickup
		if p != null and not p.is_queued_for_deletion() and CardGame.is_link_chip(p.weapon_id):
			out.append(p)
	return out


# --- 1. the LINK CHIP ------------------------------------------------------------------------------

func test_a_link_chip_drops_in_a_snapped_colour_and_raises_its_link() -> void:
	await _boot()
	# No link on the card: any of the five.
	var tag := game.drop_link_chip(game.player.global_position + Vector2(200, 0))
	assert_false(CardCombos.boost_row(tag).is_empty(), tag)
	await wait_physics_frames(2)
	assert_eq(_chips().size(), 1, "a gem pickup on the floor")
	assert_true(String(_chips()[0].weapon_id).begins_with("link:"))
	# A RAPID LINK on the card: the chip is that colour.
	assert_true(game.card.slot_in("anticipation", 0, 1))
	assert_true(game.card.slot_in("auto_fire", 1, 1))
	assert_eq(game.link_counts(), {"RAPID LINK": 1})
	assert_eq(game.drop_link_chip(game.player.global_position + Vector2(-200, 0)), "RAPID LINK")
	assert_eq(CardGame.link_chip_colour(&"link:RAPID LINK"), "cyan")
	var before := game.card.boost("fire_rate")
	game.take_link_chip("RAPID LINK")
	assert_almost_eq(game.card.boost("fire_rate"), before + Tuning.card_link_chip_step, 0.0001, "+1% per seam")
	assert_eq(game.link_chips, 1)
	assert_eq(KitArt.frames("linkchip_cyan"), 2, "drawn in code, one per colour")
	assert_not_null(KitArt.sprite("linkchip_mint", 1))


# --- 2. Champion ------------------------------------------------------------------------------------

func test_champion_pays_more_at_1_0_and_its_kill_crowns_the_player() -> void:
	await _boot()
	assert_true(game.card.slot_in("champion", 0, 0))
	var c := game.card.module("champion")
	assert_eq(int(c.call(&"bits_each")), 12)
	assert_almost_eq(float(c.call(&"gun_chance")), 0.12, 0.0001)
	c.state = CardModule.ONE
	assert_eq(int(c.call(&"bits_each")), 18)
	assert_almost_eq(float(c.call(&"gun_chance")), 0.24, 0.0001)
	c.state = CardModule.OVERCLOCKED
	assert_eq(int(c.call(&"bits_each")), 18)
	assert_almost_eq(float(c.call(&"gun_chance")), 0.12, 0.0001, "overclocked: 12% each, was 5%")
	# A bounty paid: CROWN RUSH, the widget's pop.
	c.state = CardModule.ONE
	c.call(&"_pay", game.player.global_position + Vector2(150, 0), game.current)
	assert_almost_eq(game.crown_left(), Tuning.card_crown_rush_s, 0.05)
	assert_almost_eq(game.crown_rush(), 0.2, 0.0001)
	game.apply_boosts()
	assert_almost_eq(float(game.player.get(&"boost_speed")), 1.2, 0.0001, "+20% move speed")
	assert_eq(game.timed_buffs().filter(func(t: Array) -> bool: return String(t[0]) == "CROWN RUSH").size(), 1)
	assert_true(game.tower.rewarding(0), "the widget pops its +bits")
	await wait_process_frames(2)
	assert_true((game.player.get_node(^"Kit") as KitActor).gold, "the player in gold")
	RunState.game_time += Tuning.card_crown_rush_s + 0.1
	assert_eq(game.crown_rush(), 0.0)


func test_an_evolved_champion_always_drops_one_link_chip_a_room() -> void:
	await _boot()
	assert_true(game.card.slot_in("champion", 0, 2))
	var c := game.card.module("champion")
	c.set_meta(&"card_evolved", true)   # as Evolve's set_evolved leaves it
	assert_true(c.evolved())
	c.call(&"_pay", game.player.global_position + Vector2(150, 0), game.current)
	c.call(&"_pay", game.player.global_position + Vector2(150, 40), game.current)
	assert_eq(int(c.get(&"link_chips")), 1, "one a room")


# --- 3. Locked room ---------------------------------------------------------------------------------

func test_locked_room_gives_a_gun_from_1_0_and_rare_or_better_overclocked() -> void:
	await _boot()
	assert_true(game.card.slot_in("locked_room", 0, 1))
	var lr := game.card.module("locked_room")
	assert_ne(String(lr.call(&"draw_gun")), "", "1.0: a gun by the stage's rarity")
	lr.state = CardModule.OVERCLOCKED
	for i in 12:
		var g := String(lr.call(&"draw_gun"))
		assert_gte(CardGuns.tier(g), CardGuns.RARE, "overclocked: rare or better (%s)" % g)
	assert_almost_eq(Tuning.card_cache_heart, 0.3, 0.0001, "the prototype's heart chance")


# --- 4. Swarm ---------------------------------------------------------------------------------------

func test_the_horde_is_marked_pays_once_and_pops_once() -> void:
	await _boot()
	assert_eq(ModSwarmScript().extra_for(4), 2, "x1.5")
	var foe := CardFoes.spawn("beetle", game.player.global_position + Vector2(300, 0))
	await wait_physics_frames(2)
	assert_true(game.card.slot_in("swarm", 0, 1))
	var sw := game.card.module("swarm")
	await wait_physics_frames(2)
	var kit := foe.get_node(^"Kit") as KitActor
	assert_true(kit.horde, "the mint mark")
	assert_almost_eq(kit.px, Tuning.card_swarm_px, 0.001, "drawn smaller")
	var bits0 := int(sw.get(&"bonus_bits"))
	sw.call(&"on_enemy_died", foe)
	sw.call(&"on_enemy_died", foe)
	assert_eq(int(sw.get(&"bonus_bits")) - bits0, Tuning.card_bits_per_kill, "a horde kill pays double, once")
	assert_true(foe.has_meta(&"card_swarm_popped"))


func ModSwarmScript() -> GDScript:
	return load("res://card/modules/mod_swarm.gd")


# --- 5. Timer ---------------------------------------------------------------------------------------

func test_a_full_timer_streak_drops_a_link_chip_and_starts_again() -> void:
	await _boot()
	assert_true(game.card.slot_in("timer", 0, 1))
	var t := game.card.module("timer")
	t.set(&"streak", Tuning.card_timer_streak_max - 1)
	t.set(&"running", true)
	t.set(&"par", 20.0)
	t.set(&"left", 5.0)
	t.call(&"on_room_cleared", game.room())
	assert_eq(int(t.get(&"link_chips")), 1)
	assert_eq(int(t.get(&"streak")), 0, "the streak starts again")
	assert_eq(int(t.get(&"last_pay")), Tuning.card_timer_bits * Tuning.card_timer_streak_max, "the x4 still paid")
	await wait_physics_frames(2)
	assert_eq(_chips().size(), 1)
	# Overclocked: a clear under half the par also drops a heart.
	t.state = CardModule.OVERCLOCKED
	t.set(&"running", true)
	t.set(&"left", 15.0)
	t.call(&"on_room_cleared", game.room())
	assert_eq(int(t.get(&"hearts")), 1)


# --- 6. the widget's reward pop ---------------------------------------------------------------------

func test_reward_fx_pops_on_the_widget_and_not_under_reduce_flashing() -> void:
	await _boot()
	assert_true(game.card.slot_in("timer", 2, 1))
	game.reward_fx("timer", 6)
	assert_true(game.tower.rewarding(2))
	game.tower.time_shift += int(Tower.REWARD_RISE * 1000.0) + 10
	await wait_process_frames(2)
	assert_false(game.tower.rewarding(2))
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	game.reward_fx("timer", 6)
	assert_false(game.tower.rewarding(2), "reduce_flashing: no pop")
