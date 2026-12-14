extends GutTest
## M83 (v18 combo snap, owner 2026-12-05): puzzle teeth on every widget's top and bottom edges,
## the snap that pulls a combo's widgets together and leaves them meshed (pairs, runs and the full
## card alike), the chips that never move, the hit areas that follow the drawn widget, the unplug
## that springs them home, the reduce_flashing path and the mascot's once-per-combo line.
## Every test here fails on the M82 tree (no teeth, no offsets, the jumper and its LED).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m83_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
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
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func _layout(ids: Array, state := 1) -> void:
	for i in ids.size():
		if String(ids[i]) != "":
			assert_true(game.card.slot_in(String(ids[i]), i, state), "slot %s" % ids[i])


func _settle() -> void:
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	game.tower.time_shift += 2000
	await wait_process_frames(3)


# --- the art --------------------------------------------------------------------------------------

func test_open_teeth_are_calm_copper_and_meshed_teeth_close_on_an_ink_seam() -> void:
	var open := KitSlots.joint(12, {}, {})
	assert_eq(open.h, 13, "an open joint fills the 13-row gap")
	var lone := KitSlots.joint(12, {"tone": "open"}, {"tone": "open"})
	# A knob under the upper widget (centre 9.5, rows 1..3) and a peg over the lower one (15.5).
	assert_eq(lone.at(9, 2), KitArt.c("orange", 1), "a knob's body: dark copper")
	assert_eq(lone.at(15, 10), KitArt.c("orange", 1), "a peg's body: dark copper")
	assert_eq(lone.at(15, 6), Color(0, 0, 0, 0), "the gap between them stays empty")
	var meshed := KitSlots.joint(5, {"tone": "hi"}, {"tone": "lo"})
	assert_eq(meshed.h, 6)
	var ink := 0
	for x in range(KitSlots.TBX0, KitSlots.TBX1 + 1):
		for y in range(1, 5):
			if meshed.at(x, y) == KitArt.ink():
				ink += 1
	assert_gt(ink, 0, "an ink seam between the meshed teeth")
	var bright := false
	for x in range(KitSlots.TBX0, KitSlots.TBX1 + 1):
		bright = bright or meshed.at(x, 1) == KitArt.c("orange", 3)
	assert_true(bright, "the meshed upper half is bright copper")


func test_every_slotted_widget_has_teeth_by_default() -> void:
	await _boot()
	await _kill_all()
	_layout(["grapple", "bank", "auto_fire", "timer"])
	await _settle()
	for i in 4:
		assert_true(game.tower.teeth_on(i), "bay %d shows its teeth" % i)
	assert_eq(game.tower.offsets(), [0, 0, 0, 0] as Array[int], "no combo: every widget on its pitch")
	for g in 3:
		assert_eq(game.tower.gap_state(g), "open", "open teeth in gap %d" % g)


# --- the meshed rests ------------------------------------------------------------------------------

## M97: a pair seats like a block's joint (2 of 3 tooth rows): +3 / -4.
func test_a_pair_rests_pulled_together_3_down_4_up() -> void:
	await _boot()
	await _kill_all()
	_layout(["anticipation", "auto_fire", "bank", "timer"])   # M95: cyan over cyan
	await _settle()
	assert_eq(game.tower.offsets(), [3, -4, 0, 0] as Array[int])
	assert_eq(game.tower.gap_state(0), "meshed")
	assert_eq(game.tower.widget_at(1), Tower.unit_at(1) + Vector2(0, -4))


func test_a_3_run_uses_option_c() -> void:
	await _boot()
	await _kill_all()
	_layout(["anticipation", "auto_fire", "mutation", "bank"])   # M128 (no 3-chip run left): cyan, red
	await _settle()
	assert_eq(game.tower.offsets(), [4, -3, -10, 0] as Array[int], "3-run: +4 / -3 / -10")


func test_the_full_card_pulls_all_four_and_slot_5_stays_put() -> void:
	await _boot()
	await _kill_all()
	_layout(["anticipation", "auto_fire", "mutation", "katana"])   # M128: cyan, red, red
	await _settle()
	assert_eq(game.tower.offsets(), [4, -3, -10, -17] as Array[int], "full card: +4 / -3 / -10 / -17")
	for g in 3:
		assert_eq(game.tower.gap_state(g), "meshed", "every joint the same meshed seam")


func test_chips_and_bays_never_move() -> void:
	await _boot()
	await _kill_all()
	_layout(["anticipation", "auto_fire", "mutation", "katana"])   # M128: cyan, red, red
	await _settle()
	for i in 4:
		assert_eq(game.tower.unit_view(i)["chip"], Tower.seat_at(i), "bay %d's chip on its pitch" % i)
		assert_ne(game.tower.unit_view(i)["widget"], Tower.unit_at(i), "bay %d's widget moved" % i)


func test_the_hit_area_follows_the_drawn_widget() -> void:
	await _boot()
	await _kill_all()
	_layout(["anticipation", "auto_fire", "bank", "timer"])   # M95: cyan over cyan
	await _settle()
	# Auto-fire is drawn 4 px up: its top 4 rows lie in the old gap.
	var p := Vector2(30, Tower.unit_at(1).y - 2)
	assert_true(game.tower.widget_rect(1).has_point(p))
	assert_eq(game.tower.bay_at(p), 1, "a click on the drawn widget hits its bay")


# --- unplug, fire, reduce flashing ------------------------------------------------------------------

func test_an_unplug_springs_both_widgets_back_to_their_pitch() -> void:
	await _boot()
	await _kill_all()
	_layout(["anticipation", "auto_fire", "bank", "timer"])   # M95: cyan over cyan
	await _settle()
	assert_true(game.can_rearrange())
	assert_true(game.swap_units(1, 3), "auto-fire and timer trade places: the RAPID LINK breaks")
	assert_eq(game.tower.gap_state(0), "unmesh", "the teeth unmesh first")
	assert_gt(game.tower.offsets()[0], 0, "still pulled together for a moment")
	game.tower.time_shift += int(Tower.UNMESH_TIME * 1000.0) + 20
	await wait_process_frames(2)
	assert_eq(game.tower.offsets(), [0, 0, 0, 0] as Array[int], "home on its pitch")
	game.tower.time_shift += 5000   # the two moved modules' installs are over
	await wait_process_frames(2)
	assert_eq(game.tower.gap_state(0), "open", "open teeth again")


func test_reduce_flashing_cuts_to_the_meshed_rest_and_lights_the_teeth_statically() -> void:
	await _boot()
	await _kill_all()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	_layout(["anticipation", "", "", ""])
	await _settle()
	assert_true(game.card.slot_in("auto_fire", 1, 1))
	game.tower.time_shift += 5000   # the install is over; the link was just shown
	await wait_process_frames(2)
	game.tower._gap_t0[0] = game.tower._now()
	assert_eq(game.tower.gap_state(0), "meshed", "no snap: one cut")
	assert_eq(game.tower.offsets(), [3, -4, 0, 0] as Array[int])
	game.tower.fire(0, 1, 0, "", "auto_fire")
	assert_eq(game.tower.fire_lit(0), 2, "lit, no white tips")
	game.tower.time_shift += 200
	assert_eq(game.tower.fire_lit(0), 2, "still lit")
	assert_eq(game.tower.border_bay(0), -1, "no border")
	game.tower.time_shift += 150
	assert_eq(game.tower.fire_lit(0), 0, "0.3 s")


# --- the slam's sound and the mascot ----------------------------------------------------------------

func test_the_slam_clicks_and_the_mascot_speaks_once_per_combo() -> void:
	await _boot()
	await _kill_all()
	_layout(["anticipation", "", "bank", "timer"])
	await _settle()
	var clicks := game.sound.count_of(&"link_click")
	assert_true(game.card.slot_in("auto_fire", 1, 1))
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	game.tower.time_shift += 1000
	await wait_process_frames(3)
	assert_eq(game.sound.count_of(&"link_click"), clicks + 1, "link_click on the slam")
	assert_string_contains(game.perch.line, "RAPID LINK")   # M95: the snap names the colour link
	var said := game.snap_lines
	# Break it and form it again: no second line.
	assert_true(game.swap_units(1, 3))
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	assert_true(game.swap_units(1, 3))
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	game.tower.time_shift += 1000
	await wait_process_frames(3)
	assert_eq(game.tower.offsets()[0], 3, "meshed again (M97: +3)")
	assert_eq(game.snap_lines, said, "the mascot says it only the first time")
