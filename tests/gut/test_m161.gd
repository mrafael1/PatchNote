extends GutTest
## M161 (mockup v61): the four M159 stages have loops of their own (a bed and calm layer, a fight
## layer), an elite layer and a boss loop. MusicBox picks them by the stage's variant; a stage without
## a variant plays its slot's loops as before, with no elite layer and no boss loop.

var box: MusicBox


func before_each() -> void:
	SaveGame.go_inert()
	box = MusicBox.new()
	box.silent = true
	add_child_autofree(box)


func test_each_variant_has_its_own_complete_data() -> void:
	for id: String in MusicBox.VARIANTS:
		var st := MusicBox._stage_of("stage_" + id)
		assert_false(st.is_empty(), "%s has a stage row" % id)
		if st.is_empty():
			continue
		assert_true(st.has("elite") and st.has("boss"), "%s: an elite layer and a boss loop" % id)
		for part: Dictionary in [st, st["fight"], st["elite"], st["boss"]]:
			for vn: String in part["seq"]:
				assert_eq(MusicBox.tokens(String(part["seq"][vn])).size(), 64, "%s %s: 8 bars of eighth notes" % [id, vn])
				assert_true((part["voices"] as Dictionary).has(vn), "%s %s: the voice exists" % [id, vn])


func test_a_variant_plays_its_own_loops_and_its_slot_stage_does_not() -> void:
	assert_eq(MusicBox.stage_id("", "psu"), "psu")
	assert_eq(MusicBox.stage_id("heap", "bin"), "bin")
	assert_eq(MusicBox.stage_id("heap", ""), "heap", "no variant: the slot's loops")
	assert_eq(MusicBox.stage_id("raster", "nope"), "raster", "an unknown variant: the slot's loops")
	box.stage("network", "cloud")
	assert_eq(String(box.now["calm"]), "stage_cloud")
	assert_eq(String(box.now["fight"]), "stage_cloud_fight")
	assert_eq(String(box.now["elite"]), "stage_cloud_elite")
	box.stage("network", "")
	assert_eq(String(box.now["calm"]), "stage_network")
	assert_eq(String(box.now["elite"]), "", "the original stages have no elite layer")


func test_the_elite_layer_follows_the_elite() -> void:
	box.stage("raster", "sandbox")
	assert_eq(float(box._target["elite"]), 0.0, "it starts silent")
	box.elite(true)
	assert_eq(float(box._target["elite"]), 1.0)
	box.elite(false)
	assert_eq(float(box._target["elite"]), 0.0)
	box.stage("raster", "")
	box.elite(true)
	assert_eq(float(box._target["elite"]), 0.0, "a stage without an elite layer: nothing")


func test_the_boss_loop_takes_over_and_gives_back() -> void:
	box.stage("", "psu")
	box._target["calm"] = 1.0
	assert_true(box.boss(true), "the stage has a boss loop")
	assert_eq(String(box.now["boss"]), "stage_psu_boss")
	assert_eq(float(box._target["calm"]), 0.0, "the stage loop gives way")
	assert_true(box.boss(false))
	assert_eq(String(box.now["boss"]), "")
	assert_eq(float(box._target["calm"]), 1.0, "and comes back")
	box.stage("", "")
	assert_false(box.boss(true), "THE BOARD has none: the caller keeps the boss pulse")
	assert_eq(String(box.now.get("boss", "")), "")
	box.screen("hub")
	assert_eq(String(box.now["elite"]), "", "a screen stops the stage's layers")
	assert_eq(String(box.now["boss"]), "")


func test_the_new_loops_render_at_their_own_length() -> void:
	var st := MusicBox._stage_of("stage_bin")
	var elite := MusicBox.render("stage_bin_elite")
	assert_eq(elite.size(), roundi(64 * 30.0 / float(st["bpm"]) * MusicBox.RATE), "the elite layer is as long as the stage loop")
	var boss := MusicBox.render("stage_bin_boss")
	assert_eq(boss.size(), roundi(64 * 30.0 / float(st["boss"]["bpm"]) * MusicBox.RATE), "the boss loop runs at its own tempo")
	var peak := 0.0
	for v in boss:
		peak = maxf(peak, absf(v))
	assert_gt(peak, 0.1, "it is not silent")
	assert_ne(MusicBox.loop_db("stage_bin_boss"), MusicBox.loop_db("stage_bin_elite"), "each has its own volume")
