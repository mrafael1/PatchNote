extends GutTest
## M156.1 (owner 2026-12-18: "when parry ends, the visual is still present before disappearing,
## creating confusion"): Parry's arc shows exactly while the stance lasts. It held two full-ring fade
## frames (0.1 s) after the stance had ended, on its own clock; now the stance's end takes it down
## at once and leaves one dim dithered frame (never a whole ring). Looks only.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m156_1_check/runs.jsonl"
const DT := 1.0 / 60.0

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


func _boot() -> CardModule:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	CardGame.next_room = "terminal"
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	assert_true(game.card.slot_in("parry", 0, 0), "parry slotted")
	return game.card.module("parry")


## The live stance arcs (and end frames) on the player.
func _fx(meta: StringName) -> Array[KitFx]:
	var out: Array[KitFx] = []
	for c in game.player.get_children():
		if c is KitFx and c.has_meta(meta) and not c.is_queued_for_deletion():
			out.append(c)
	return out


func test_the_arc_lasts_the_stance_and_goes_with_it() -> void:
	var m := await _boot()
	m.set(&"pressed", true)
	m.tick(DT)
	assert_true(bool(m.call(&"in_stance")))
	assert_eq(_fx(&"parry_arc").size(), 1, "the arc while the stance runs")
	var arc := _fx(&"parry_arc")[0]
	var first := arc.frames[0]
	for f in arc.frames:
		assert_eq(f, first, "every frame of the arc is the active one (no full-ring fade after it)")
	assert_gte(arc.frames.size() / arc.fps, Tuning.card_parry_window, "it never runs out before the stance")
	m.tick(Tuning.card_parry_window + 0.01)
	assert_false(bool(m.call(&"in_stance")))
	assert_eq(_fx(&"parry_arc").size(), 0, "the arc is gone the tick the stance ends")
	var ends := _fx(&"parry_end")
	assert_eq(ends.size(), 1, "one end frame")
	assert_eq(ends[0].frames.size(), 1, "a single dim frame")
	assert_eq(ends[0].frames[0], KitArt.tex_of("parryarc|%d|3" % roundi(Tuning.card_parry_arc / KitFx.PX), func() -> KitBuf: return KitMods3.parry_arc(roundi(Tuning.card_parry_arc / KitFx.PX), 3)), "the dithered frame, not a ring")


func test_ejecting_parry_mid_stance_takes_the_arc_down() -> void:
	var m := await _boot()
	assert_true(bool(m.call(&"start")))
	assert_eq(_fx(&"parry_arc").size(), 1)
	m.on_eject()
	assert_eq(_fx(&"parry_arc").size(), 0)


func test_under_reduce_flashing_the_arc_just_goes() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var m := await _boot()
	assert_true(bool(m.call(&"start")))
	assert_eq(_fx(&"parry_arc").size(), 1, "the calm violet arc")
	m.tick(Tuning.card_parry_window + 0.01)
	assert_eq(_fx(&"parry_arc").size(), 0)
	assert_eq(_fx(&"parry_end").size(), 0, "no end frame under reduce_flashing")
