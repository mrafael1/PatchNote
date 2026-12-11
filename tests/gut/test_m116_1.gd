extends GutTest
## M116.1 (mockup v23, owner 2026-12-10 "build with default"): the mascot is SYSOP, a terminal on the
## bezel's edge (no dock); its lines type out on a console line under the room; it is silent while enemies live
## (a line in the room's first 2 s shows, a later one waits for the clear); the recompile drive's
## pips replace the plate. All fail on M116 (a blob on a ledge, a bubble that always shows, no
## spoken(), no console, no drive).

const TEST_LOG := "user://m116_1_check/runs.jsonl"

var perch: Perch
var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	perch = Perch.new()
	add_child_autofree(perch)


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


func test_a_line_in_a_fight_waits_for_the_clear() -> void:
	perch.on_room_entered(true)
	perch._room_t = Perch.OPEN_TIME + 0.5
	perch.say("A KEY CARD.", KitArt.BLOB_SURPRISED)
	assert_true(perch.waiting, "it waits")
	assert_eq(perch.spoken(), "", "nothing on the console")
	assert_eq(perch.line, "A KEY CARD.", "the line is kept")
	assert_eq(perch.mood, KitArt.BLOB_SURPRISED, "the face still reacts")
	perch.say("AN EPIC GUN!")
	assert_eq(perch.line, "AN EPIC GUN!", "only the newest waits")
	perch.on_room_cleared()
	assert_false(perch.waiting)
	assert_eq(perch.spoken(), "AN EPIC GUN!", "said when the room is clear, in place of the clear line")


func test_a_line_in_the_first_seconds_shows() -> void:
	perch.on_room_entered(true)
	perch._room_t = 0.5
	perch.say("STAGE 2. STAY SHARP.")
	assert_false(perch.waiting)
	assert_eq(perch.spoken(), "STAGE 2. STAY SHARP.")


func test_a_loud_room_talks_through_its_fight() -> void:
	perch.on_room_entered(true, true)
	perch._room_t = 10.0
	perch.say("IT IS MUTATING!")
	assert_eq(perch.spoken(), "IT IS MUTATING!", "a boss phase line is said")
	perch.on_room_entered(false)
	perch.say("A GUN!")
	assert_eq(perch.spoken(), "A GUN!", "a clear room talks")


func test_a_boss_down_says_the_waiting_line() -> void:
	perch.on_room_entered(true)
	perch._room_t = 9.0
	perch.say("HOLD ON.")
	perch.on_fight_over()
	assert_eq(perch.spoken(), "HOLD ON.")


func test_the_console_pages_a_long_line_and_clears() -> void:
	var s := "YOU ARE LAGGING. WHAT HITS YOUR GHOST\nHITS YOU. KEEP MOVING. AND THEN SOME MORE WORDS TO PUSH IT OVER."
	var pages := Perch.pages(s, 120)
	assert_gt(pages.size(), 1, "cut into pages")
	for p in pages:
		assert_lte(KitArt.text_width(p), 120, "each fits: " + p)
		assert_false(p.contains("\n"))
	perch.say("CLEAN.")
	assert_eq(perch.spoken(), "CLEAN.")
	await wait_seconds(Perch.BUBBLE_TIME + 0.3)
	assert_eq(perch.line, "", "the console clears")


func test_the_terminal_wears_the_recompile_drive() -> void:
	perch.recompile_max = 1
	perch.lure = 1
	assert_eq(perch._state(), "held")
	assert_eq(perch._face("held", false), "surprised", "it looks at the chip")
	perch.lure = 2
	assert_eq(perch._state(), "over")
	perch.lure = 0
	perch.on_recompiled()
	assert_eq(perch._state(), "busy", "the sign turns")
	var over := KitSysop.body("happy", "over", 1, 0, true, 0)
	assert_eq(over.at(5, 9).to_html(false), KitSysop.SCREEN_AMBER.to_html(false), "amber screen with a chip over it")
	var spent := KitSysop.body("happy", "", 0, 0, true, 0)
	assert_eq(spent.at(5, KitSysop.H - 5), KitSysop.beige(1), "the spent slot is shuttered")
	assert_eq(KitSysop.arrow(false).at(4, 4), KitArt.ramp("gold")[3], "the drag arrow")


## The antenna is the reroll sign (owner, mockup v28): gold and glowing when ready, dim amber in a
## fight, grey once used; the plain cap in the tutorial.
func test_the_antenna_is_the_reroll_sign() -> void:
	perch.recompile_max = 1
	perch.recompile_now = true
	assert_eq(perch.sign_state(), 2, "ready")
	perch.recompile_now = false
	assert_eq(perch.sign_state(), 1, "a fight is on")
	perch.recompile_used = 1
	assert_eq(perch.sign_state(), 0, "used")
	var px := Vector2i(1, 6)   # the ring's left edge
	assert_eq(KitSysop.sign(2, false).at(px.x, px.y), KitArt.ramp("gold")[3])
	assert_eq(KitSysop.sign(1, false).at(px.x, px.y), KitArt.ramp("gold")[1])
	assert_eq(KitSysop.sign(0, false).at(px.x, px.y), KitArt.ramp("grey")[1])
	assert_eq(KitSysop.sign(2, false).at(0, 6), KitArt.ink(), "an ink outline")
	var glow := KitSysop.glow(1.0)
	assert_gt(glow.at(10, 6).a, glow.at(10, 11).a, "the glow is brightest at the ring")
	perch.on_room_entered(true)
	assert_eq(perch._face("", false), "thinking", "into a fight")
	perch._mood_left = 0.0
	assert_eq(perch._face("", false), "combat", "then the dim, narrow eyes")


func test_the_mascot_sits_on_the_bezel_over_the_console() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	var room_px := StageRoom.art_size()
	assert_eq(game.perch.position, Vector2(game.room_at.x + KitTower.MASCOT_X, game.art.y - 1), "on the frame's bottom edge")
	assert_eq(int(game.perch.position.y) + game.perch.band_y, game.room_at.y + room_px.y - KitTower.BAND_OVER, "the band starts over the room's bottom")
	assert_eq(game.perch.console_w, 384, "the mockup's console at 534 x 300")
	assert_eq(int(game.perch.position.y) + game.perch.band_y + game.perch.band_h, game.art.y, "the band runs to the frame's bottom")
	assert_true(game.perch_rect().has_point(game.perch.position + Vector2(0, -12)), "a chip over the terminal")
	assert_lt(game.perch.get_index(), game.tower.get_index(), "a chip lifted from the rack draws over the mascot")
	assert_true(game.perch_rect().has_point(game.perch.position + Vector2(0, 1 - KitSysop.H - 6)), "a chip over the antenna's sign")
	# The first ready recompile with a module on the card: SYSOP says what the sign means, once.
	SaveGame.go_inert()
	assert_false(bool(Settings.get_value("recompile_taught")), "a new save: not taught")
	game.perch.line = ""
	assert_true(game.card.slot_in("gold"))
	game.tower.time_shift += 5000
	await wait_physics_frames(2)
	await wait_process_frames(2)
	if game.can_recompile():
		assert_eq(game.perch.line, CardGame.RECOMPILE_TEACH, "taught")
		assert_true(bool(Settings.get_value("recompile_taught")), "once a save")
		game.perch.line = ""
		await wait_process_frames(2)
		assert_ne(game.perch.line, CardGame.RECOMPILE_TEACH, "not twice")
	else:
		fail_test("no recompile ready here: %s" % game.perch.line)
	SaveGame.go_inert()
	await wait_physics_frames(10)   # the run's lazy loads settle before it is freed
