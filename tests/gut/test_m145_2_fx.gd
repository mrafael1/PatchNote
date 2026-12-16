extends GutTest
## M145.2 (fx): three blinks that ignored reduce_flashing (AGENTS.md 4): the minimap's
## current-room ring (2 Hz), Anticipation's tell marks (4-8 Hz), BACKUP SAVE's floppy pieces
## (~15 Hz). Under reduce_flashing each holds still. Every test here fails without M145.2.


func before_each() -> void:
	SaveGame.go_inert()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false


func after_each() -> void:
	SaveGame.go_inert()


func test_map_ring_blinks_normally_and_holds_under_reduce_flashing() -> void:
	var on: Array[bool] = []
	var calm_on: Array[bool] = []
	for t in 8:
		on.append(ViewHud.ring_on(t, false))
		calm_on.append(ViewHud.ring_on(t, true))
	assert_true(on.has(true) and on.has(false), "the ring blinks without reduce_flashing")
	assert_false(calm_on.has(false), "the ring stays on under reduce_flashing")


func test_tell_marks_phase_is_still_under_reduce_flashing() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var seen := {}
	for i in 6:
		seen[TellMarks.phase()] = true
		await wait_seconds(0.07)
	assert_eq(seen.keys(), [0], "pins, dots and dashes hold one phase under reduce_flashing")


func test_floppy_pieces_do_not_blink_under_reduce_flashing() -> void:
	var blink := false
	for i in 10:
		var g := 0.2 + 0.01 * (i + 1)
		for q in 4:
			assert_false(InstabilityFx.shard_shown(g, q, true), "calm: the pieces are gone after 0.2 s")
			if not InstabilityFx.shard_shown(g, q, false):
				blink = true
		assert_true(InstabilityFx.shard_shown(0.1, 0, true), "calm: the pieces fall as before")
	assert_true(blink, "the pieces still blink out without reduce_flashing")
