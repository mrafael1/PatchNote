extends GutTest
## M92 (readability pass, owner 2026-12-07): the minimap goes see-through while something plays
## behind it, the one combo banner (a snap that comes with a secret combo is its tab, never a
## second banner), and the hit's feedback (vignette from the hit's side, hit-stop, shake, the
## player's blink, the lost heart's flash). These fail on the M91 tree (48d2f44): no
## ViewHud.map_alpha, no ComboBanner, no HurtFx, no Tuning.card_hurt_stop.

const TEST_LOG := "user://m92_check/runs.jsonl"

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


## World px of a point of the HUD (art px).
func _world_of_hud(p: Vector2) -> Vector2:
	return (p + game.hud.position - Vector2(game.room_at)) * CardGame.WORLD_PX


# --- 1. the minimap ---------------------------------------------------------------------------

func test_the_map_fades_to_a_third_while_covered_and_comes_back() -> void:
	var hud := ViewHud.new()
	autofree(hud)
	assert_eq(hud.map_alpha, 1.0)
	assert_false(hud.fade_map(0.1), "clear and opaque: nothing moves")
	hud.map_covered = true
	assert_true(hud.fade_map(ViewHud.MAP_FADE / 2.0))
	assert_between(hud.map_alpha, ViewHud.MAP_DIM + 0.01, 0.99, "half way: a fade, not a cut")
	hud.fade_map(1.0)
	assert_almost_eq(hud.map_alpha, ViewHud.MAP_DIM, 0.0001)
	assert_almost_eq(ViewHud.MAP_DIM, 0.35, 0.0001)
	hud.map_covered = false
	hud.fade_map(1.0)
	assert_almost_eq(hud.map_alpha, 1.0, 0.0001)


func test_the_player_an_enemy_or_a_pickup_behind_the_map_covers_it() -> void:
	await _boot()
	RunState.invincible = true
	assert_false(game.map_covered(), "the player starts in the room's middle")
	var behind := _world_of_hud(game.hud.map_rect().get_center())
	var home := game.player.global_position
	game.player.global_position = behind
	assert_true(game.map_covered(), "the player behind the map")
	await wait_process_frames(3)
	assert_true(game.hud.map_covered, "the game tells the HUD every frame")
	assert_lt(game.hud.map_alpha, 1.0, "and the map fades")
	game.player.global_position = home
	assert_false(game.map_covered())
	var pick := Node2D.new()
	pick.add_to_group(&"pickup")
	game.world.add_child(pick)
	pick.global_position = behind
	assert_true(game.map_covered(), "a pickup behind the map")
	pick.remove_from_group(&"pickup")
	pick.add_to_group(&"enemy")
	assert_true(game.map_covered(), "an enemy behind the map")
	pick.global_position = home
	assert_false(game.map_covered())
	pick.free()


# --- 2. the combo banner ----------------------------------------------------------------------

func test_a_snap_with_a_secret_combo_is_its_tab_not_a_second_banner() -> void:
	var b := ComboBanner.new()
	autofree(b)
	var tag := CardCombos.boost_of("grapple", "auto_fire")
	assert_ne(tag, "", "the pair that is both a secret combo and a snap")
	b.secret(CardCombos.FISHING_BOT)
	b.snap(tag)
	assert_eq(b.queue.size(), 1, "one banner")
	assert_true(b.is_secret())
	assert_eq(String(b.showing()["secret"]), CardCombos.FISHING_BOT)
	assert_eq(String(b.showing()["snap"]), tag)
	assert_eq(String(b.showing()["readout"]), String(CardCombos.boost_row(tag)[4]))
	b.snap(tag)
	b.secret(CardCombos.FISHING_BOT)
	assert_eq(b.queue.size(), 1, "the same callouts again: nothing doubles")


func test_a_secret_combo_just_after_a_lone_snap_takes_it_as_its_tab() -> void:
	var b := ComboBanner.new()
	autofree(b)
	b.snap("OVERVOLT")
	assert_false(b.is_secret(), "a snap alone: its small plate")
	assert_eq(String(b.showing()["secret"]), "")
	b.advance(ComboBanner.MERGE / 2.0)
	b.secret(CardCombos.HOT_LOOP)
	assert_eq(b.queue.size(), 1)
	assert_true(b.is_secret())
	assert_eq(String(b.showing()["snap"]), "OVERVOLT")


func test_snaps_made_together_show_together_one_under_another() -> void:
	var b := ComboBanner.new()
	autofree(b)
	b.snap("OVERVOLT")
	b.snap("AUTO FIRE ++")
	b.advance(ComboBanner.STACK / 2.0)
	b.snap("QUICK MAG")
	b.snap("OVERVOLT")
	assert_eq(b.queue.size(), 1, "one banner")
	var tags: Array = ComboBanner.strips(b.showing()).map(func(st: Array) -> String: return String(st[0]))
	assert_eq(tags, ["OVERVOLT", "AUTO FIRE ++", "QUICK MAG"], "three strips, top to bottom, none twice")
	assert_gt(b.life(), ComboBanner.SNAP_LIFE, "held long enough for the late one")
	# Long after: a new snap is a new banner.
	b.advance(ComboBanner.STACK + 0.1)
	b.snap("HAIR TRIGGER")
	assert_eq(b.queue.size(), 2)
	# Under a secret combo too: the second snap stacks under the tab.
	var c := ComboBanner.new()
	autofree(c)
	c.secret(CardCombos.FISHING_BOT)
	c.snap("REEL-IN")
	c.snap("LOCK-ON")
	assert_eq(c.queue.size(), 1)
	assert_eq(ComboBanner.strips(c.showing()).size(), 2)


func test_banners_wait_their_turn_and_go() -> void:
	var b := ComboBanner.new()
	autofree(b)
	b.secret(CardCombos.BULLET_TIME)
	b.snap("OVERVOLT")
	b.secret(CardCombos.HOT_LOOP)
	b.snap("AUTO FIRE ++")
	assert_eq(b.queue.size(), 2, "a second combo waits; the second snap hangs under it")
	assert_eq(String(b.queue[1]["snap"]), "AUTO FIRE ++")
	b.advance(b.life() + 0.01)
	assert_eq(String(b.showing()["secret"]), CardCombos.HOT_LOOP)
	b.advance(b.life() + 0.01)
	assert_true(b.queue.is_empty())
	assert_false(b.visible)
	# A snap alone is the tab's strip (its chip says COMBO), smaller than the plate.
	assert_eq(KitReadout.SNAP_TITLE, "COMBO")
	assert_lt(KitReadout.sub_size("OVERVOLT", "+10% DAMAGE").y, KitReadout.combo_size(CardCombos.HOT_LOOP).y)
	assert_eq(KitReadout.combo_sub("OVERVOLT", "+10% DAMAGE", "time_reload", false).w, KitReadout.sub_size("OVERVOLT", "+10% DAMAGE").x)


func test_the_game_calls_a_secret_combo_out_once_and_routes_the_snap_to_it() -> void:
	await _boot()
	RunState.invincible = true
	assert_true(game.card.slot_in("slow_motion", 0))   # M99: DEAD EYE's pair also snaps, red on red (POWER LINK; was HOT LOOP, orange)
	assert_true(game.call_out_secrets().is_empty(), "one module: no combo")
	assert_true(game.card.slot_in("quick_draw", 1))
	assert_eq(game.call_out_secrets(), [CardCombos.DEAD_EYE] as Array[String])
	assert_true(game.call_out_secrets().is_empty(), "once while it stays on the card")
	assert_true(game.combo_banner.is_secret())
	# The pair's teeth bite: the snap's callout lands on the same banner.
	var tag := CardCombos.link_name(CardCombos.link_colour("slow_motion", "quick_draw"))
	for i in 40:
		game.tower.time_shift += 400
		await wait_process_frames(2)
		if game.combos_said.has(tag):
			break
	assert_true(game.combos_said.has(tag), "the snap was called out")
	assert_eq(game.combo_banner.queue.size(), 1, "still one banner")
	assert_eq(String(game.combo_banner.showing()["secret"]), CardCombos.DEAD_EYE)
	assert_eq(String(game.combo_banner.showing()["snap"]), tag)
	# M92.3: lost, then regained: the banner shows it again.
	game.combo_banner.clear()
	assert_eq(game.card.eject(1), "quick_draw")
	assert_true(game.call_out_secrets().is_empty(), "lost: nothing to show")
	assert_false(game.combos_shown.has(CardCombos.DEAD_EYE), "and it is forgotten")
	assert_false(game.combos_shown.has(tag))
	assert_true(game.card.slot_in("quick_draw", 1))
	assert_eq(game.call_out_secrets(), [CardCombos.DEAD_EYE] as Array[String], "regained: called out again")
	assert_true(game.combo_banner.is_secret())


# --- 3. the hit -------------------------------------------------------------------------------

func test_a_hit_stops_time_for_a_few_frames_and_marks_its_side() -> void:
	await _boot()
	var hp := game.hud.health
	var had := game.hud.hearts()
	assert_false(RunState.has_time_factor(CardGame.HURT_STOP))
	assert_true(hp.take(DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position + Vector2(80, 0))))
	assert_eq(game.hurt_fx.hits, 1)
	assert_almost_eq(game.hurt_fx.dir.x, 1.0, 0.001, "the hit came from the right")
	assert_gt(game.hurt_fx.side_weight(Vector2.RIGHT), game.hurt_fx.side_weight(Vector2.LEFT), "its side is the heavy one")
	assert_true(RunState.has_time_factor(CardGame.HURT_STOP), "the hit-stop")
	var now := Time.get_ticks_msec()
	assert_gt(game.hurt_fx.level(now), 0.0)
	assert_lt(game.hurt_fx.shake(now).x, 0.0, "the camera kicks away from the hit")
	assert_eq(game.hurt_fx.shake(now + HurtFx.SHAKE_MS), Vector2.ZERO, "and comes to rest")
	await wait_process_frames(Tuning.card_hurt_stop_frames + 2)
	assert_false(RunState.has_time_factor(CardGame.HURT_STOP), "time is given back after the frames")
	# The heart: the HUD saw it go, the lost one flashes and shakes.
	assert_eq(game.hud.hearts(), had - 1)
	var loss := game.hud.heart_loss(had - 1, Time.get_ticks_msec())
	assert_false(loss.is_empty(), "the lost heart animates")
	assert_true(game.hud.heart_loss(0, Time.get_ticks_msec()).is_empty(), "the others do not")
	# The blink: dim on its odd steps while the hit's invulnerability runs.
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_true(hp.is_invulnerable())
	kit._flash = 0.0
	assert_almost_eq(kit.hurt_alpha(kit._blink_from + KitActor.BLINK_STEP + 1), KitActor.BLINK_DIM, 0.0001)
	assert_almost_eq(kit.hurt_alpha(kit._blink_from + 1), 1.0, 0.0001)


func test_reduce_flashing_keeps_the_hit_calm() -> void:
	await _boot()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var hp := game.hud.health
	assert_true(hp.take(DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position + Vector2(0, 80))))
	assert_eq(game.hurt_fx.hits, 1)
	assert_false(RunState.has_time_factor(CardGame.HURT_STOP), "no hit-stop")
	assert_eq(game.hurt_fx.split(Time.get_ticks_msec()), 0, "no chromatic pulse")
	await wait_process_frames(2)
	assert_true(game.hud.heart_loss(game.hud.hearts(), Time.get_ticks_msec()).is_empty(), "no heart flash")
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_almost_eq(kit.hurt_alpha(kit._blink_from + KitActor.BLINK_STEP + 1), KitActor.CALM_DIM, 0.0001, "a steady dim, no blink")
	var b := ComboBanner.new()
	autofree(b)
	b.secret(CardCombos.FISHING_BOT)
	b.snap("REEL-IN")
	assert_eq(b.sub_out(), 1.0, "the tab is simply there")


# --- 4. M92.2: the status bar and the install's boot are in the game -----------------------------

func test_the_status_bar_is_the_huds_and_sits_1_px_under_the_top_edge() -> void:
	await _boot()
	var bar := game.hud.status
	assert_not_null(bar, "the HUD makes its status bar")
	await wait_process_frames(2)
	assert_eq(game.hud.position.y + bar.position.y, 1.0, "M94.2: flush on the rack, 1 px under the frame's top edge")
	assert_eq(bar.hearts_max, game.hud.hearts_max())
	assert_eq(bar.hearts, game.hud.hearts())
	game.bits += 7
	await wait_process_frames(2)
	assert_eq(bar.bits, game.bits)
	assert_eq(bar.keys_needed, game.stage.keys_needed)
	# The fly targets follow the bar.
	var lay := KitReadout.status_layout(bar.hearts_max, bar.bits, bar.keys_needed)
	assert_eq(game.hud.bits_at(), game.hud.status_at + (lay["bits"] as Rect2i).position)
	assert_eq(game.hud.heart_at(1).x - game.hud.heart_at(0).x, KitReadout.HEART_STEP)
	# The icons are about a fifth bigger than the old row's.
	assert_eq(KitReadout.heart(true).w, 13)
	assert_eq(KitArt.sprite("heart").w, 11)
	# A locked door tried without its key: the keys window asks.
	game.hud.want_key()
	game.hud._tick = 0
	game.hud._sync_status()
	assert_true(bar.want)


func test_a_module_seating_boots_the_screen() -> void:
	await _boot()
	RunState.invincible = true
	assert_not_null(game.boot_fx)
	assert_eq(game.boot_fx.boots, 0, "nothing by default")
	game._on_seated(0, "grapple")
	assert_eq(game.boot_fx.boots, 1)
	assert_eq(game.boot_fx.tint, KitStates.ramp("grapple")[3], "in the module's colour")
	assert_true(game.boot_fx.running())
	assert_eq(BootFx.sweep_at(0.0), -1.0)
	assert_gt(BootFx.edge_at(0.0), BootFx.edge_at(BootFx.SPLIT))
	assert_eq(BootFx.flash_at(BootFx.FLASH), 0.0, "the lift is over in a blink")
