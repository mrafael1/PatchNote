extends GutTest
## M94 (owner 2026-12-07): the HUD's hardware in the live run: the buff bar and the banner's dock,
## the USB lead and the jumper cables (HudLinks), one pin colour an edge on the rack's chips.
## These fail on the M93 tree (727f234): no CardGame.buff_bar, no HudLinks, no
## CardCombos.edge_partners, no Tower.pin_lit.

const TEST_LOG := "user://m94_check/runs.jsonl"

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


# --- the pins ---------------------------------------------------------------------------------

func test_one_colour_an_edge_one_partner_bottom_only() -> void:
	assert_eq(CardCombos.edge_partners("flask"), ["", "locked_room"] as Array[String], "one partner: the bottom edge only")
	assert_eq(CardCombos.edge_partners("auto_fire"), ["infinite_ammo", "quick_draw"] as Array[String], "the first on top, the second under")
	for id: String in CardModules.DEFS:
		var e := CardCombos.edge_partners(id)
		assert_eq(e.size(), 2)
		assert_ne(e[1], "", "%s: every module has bottom pins (they replace the contacts)" % id)
		assert_eq(e[0] == "", CardCombos.partners(id).size() == 1)
	# Dim, lit and hinted pins are three different drawings, each one colour.
	var r := KitArt.ramp("cyan")
	var dim := KitRoute.edge_pins(r, false)
	var lit := KitRoute.edge_pins(r, true)
	assert_eq(dim.at(1, 0), r[1])
	assert_eq(lit.at(1, 0), r[4])
	assert_eq(KitRoute.edge_pins(r, false, true).at(1, 0), Color.WHITE)
	assert_eq(dim.at(5, 0), dim.at(1, 0), "every pin of an edge is the same")


func test_an_edge_is_live_when_any_partner_sits_against_it() -> void:
	await _boot()
	assert_true(game.card.slot_in("infinite_ammo", 0))
	assert_true(game.card.slot_in("auto_fire", 1))
	assert_true(game.card.slot_in("quick_draw", 2))
	assert_true(game.card.slot_in("flask", 3))
	assert_true(game.tower.pin_lit(1, 0) and game.tower.pin_lit(1, 1), "the sandwich: both of Auto-fire's edges")
	assert_true(game.tower.pin_lit(0, 1))
	assert_false(game.tower.pin_lit(0, 0), "nothing above bay 1")
	assert_true(game.tower.pin_lit(2, 0))
	assert_false(game.tower.pin_lit(2, 1), "Flask is no partner of Quick-draw")
	assert_false(game.tower.pin_lit(3, 0), "Flask has no top pins")
	# Any partner snaps on either edge: Quick-draw's bottom colour is Slow motion's, and Auto-fire
	# under it lights it all the same.
	assert_true(game.card.move(1, 3))
	assert_eq(game.card.ids()[3], "auto_fire")
	assert_eq(CardCombos.edge_partners("quick_draw")[1], "slow_motion")
	assert_true(game.tower.pin_lit(2, 1))


# --- the buff bar, live -----------------------------------------------------------------------

func test_the_banner_docks_into_the_runs_buff_bar_and_a_lost_combo_leaves() -> void:
	await _boot()
	assert_not_null(game.buff_bar)
	assert_true(game.buff_bar.chips.is_empty(), "nothing by default")
	await wait_process_frames(2)
	var st := game.hud_links.status
	assert_eq(game.buff_bar.position.x, st.end.x + HudLinks.GAP, "11 px right of the status bar")
	assert_eq(game.buff_bar.position.y, st.position.y, "same top")
	assert_true(game.card.slot_in("grapple", 0))
	assert_true(game.card.slot_in("auto_fire", 1))
	game.call_out_secrets()
	game.combo_banner.snap("REEL-IN")
	var data := game.hud_links.datas
	game.combo_banner.advance(game.combo_banner.life() + 0.01)
	assert_eq(game.buff_bar.chips.size(), 2, "the secret combo and its snap")
	assert_eq(String(game.buff_bar.chips[0]["kind"]), "secret")
	assert_eq(String(game.buff_bar.chips[1]["name"]), "REEL-IN")
	assert_eq(String(game.buff_bar.chips[1]["readout"]), "-15% HOOK COOLDOWN")
	assert_eq(String(game.buff_bar.chips[1]["icon"]), "auto_fire", "a snap wears its second member's icon")
	assert_eq(game.hud_links.datas, data + 2, "a pulse crosses the jumpers for each chip")
	# Pulled apart: the snap's chip leaves, the card-wide secret combo stays.
	assert_true(game.card.move(1, 3))
	await wait_process_frames(2)
	assert_true(game.buff_bar.has(CardCombos.FISHING_BOT))
	assert_false(game.buff_bar.has("REEL-IN"))
	assert_eq(game.card.eject(3), "auto_fire")
	await wait_process_frames(2)
	assert_true(game.buff_bar.chips.is_empty())
	# A banner whose combo is already gone docks nothing.
	game.combo_banner.secret(CardCombos.HOT_LOOP)
	game.combo_banner.advance(game.combo_banner.life() + 0.01)
	assert_true(game.buff_bar.chips.is_empty())


func test_timed_buffs_show_while_they_run() -> void:
	await _boot()
	assert_true(game.card.slot_in("quick_draw", 0))
	await wait_process_frames(2)
	assert_true(game.timed_buffs().is_empty())
	var qd := game.card.module("quick_draw")
	qd.set(&"boost_left", 2.0)
	var list := game.timed_buffs()
	assert_eq(list.size(), 1)
	assert_eq(String(list[0][0]), "QUICK-DRAW")
	assert_eq(String(list[0][2]), "quick_draw")
	game.buff_bar.sync_timed(list)
	assert_true(game.buff_bar.has("QUICK-DRAW"))
	assert_eq(String(game.buff_bar.chips[0]["kind"]), "timed")
	assert_almost_eq(float(game.buff_bar.chips[0]["left"]), 2.0, 0.0001)
	game.buff_bar.sync_timed([])
	assert_false(game.buff_bar.has("QUICK-DRAW"), "over: it leaves")
	# The Crates buffs are the bar's now, not the wall rail's.
	assert_true(game.hud.buffs_in_bar)
	game.hud.buffs = [["feet", 4.0, 0.5]]
	list = game.timed_buffs()
	assert_eq(String(list[list.size() - 1][0]), "CRATE BOOTS")
	assert_almost_eq(float(list[list.size() - 1][4]), 8.0, 0.001, "its whole length, from the fraction left")


# --- the connectors ---------------------------------------------------------------------------

func test_the_usb_lead_answers_a_lost_heart_and_a_pickup() -> void:
	await _boot()
	RunState.invincible = false
	await wait_process_frames(2)
	assert_eq(game.hud_links.sparks, 0)
	assert_eq(game.hud_links.surges, 0)
	assert_true(game.hud.health.take(DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position + Vector2(50, 0))))
	await wait_process_frames(3)
	assert_eq(game.hud_links.sparks, 1, "a heart lost: the plug sparks")
	game.bits += 3
	await wait_process_frames(3)
	assert_eq(game.hud_links.surges, 1, "bits picked up: a surge down the lead")
	assert_lt(game.hud_links.plug_x(), int(game.hud_links.status.position.x), "the plug enters the bar's left edge")
	assert_gte(game.hud_links.plug_x() + HudLinks.PLUG.x, int(game.hud_links.status.position.x))


func test_the_jumpers_hang_between_the_bars_and_bob_one_pixel() -> void:
	var pts := HudLinks.cable(100, 111, 20, 3)
	assert_eq(pts.size(), 12)
	assert_eq(pts[0], Vector2i(100, 20), "hung from the terminal's row")
	assert_eq(pts[11], Vector2i(111, 20))
	assert_eq(pts[5].y, 23, "sagging in the middle")
	assert_eq(HudLinks.sag(3, 0, 1000, 0, false), 3)
	assert_eq(HudLinks.sag(3, 1000, 1000, 0, false), 4, "the micro-bob: one pixel")
	assert_eq(HudLinks.sag(3, 1000, 1000, 0, true), 3, "still under reduce_flashing")
	assert_eq(HudLinks.GAP, 11)
