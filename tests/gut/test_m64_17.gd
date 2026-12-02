extends GutTest
## M64.17 (owner: "the pack never opened"): on the newcomer's road a pick waits for the AI's paced
## line (M63c), and an open asked during that line was dropped: the AI says "F opens it" with the
## dock's OPEN lit, and F did nothing for seconds. The ask is kept now and opens when the line ends.

const TEST_LOG := "user://test_m64_17.jsonl"


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()


func after_each() -> void:
	await wait_physics_frames(2)
	Input.action_release(&"open_pack")
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null


## The Arcade tryout, up to the gift pack on the stack while the AI still talks.
func _tryout_with_a_pack() -> Main:
	assert_true(CampaignDB.answer_fork(&"fork_tryout", &"try_arsenal"))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(&"s1_tryout_1"))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	if g.stage_card != null:
		g.stage_card.skip()
	await wait_physics_frames(2)
	RunState.invincible = true
	h.skip_handoff()
	for i in 3000:
		await wait_physics_frames(1)
		if g.path_runner != null and g.path_runner.pack_stack() > 0 and g.session_runner.speaking():
			break
	assert_eq(g.path_runner.pack_stack(), 1, "the gift pack is on the stack")
	assert_true(g.session_runner.speaking(), "the AI is still saying its line")
	assert_false(g.path_runner.can_open_now(), "a pick waits for the line")
	return g


func _opens_by_itself(g: Main) -> bool:
	for i in 1200:
		await wait_physics_frames(1)
		if g.pick_panel != null and g.pick_panel.is_open():
			return true
	return false


func test_the_open_key_pressed_during_the_ais_line_is_not_lost() -> void:
	var g := await _tryout_with_a_pack()
	Input.action_press(&"open_pack")
	await wait_physics_frames(2)
	Input.action_release(&"open_pack")
	await wait_physics_frames(1)
	assert_false(g.pick_panel != null and g.pick_panel.is_open(), "not over the line")
	assert_true(await _opens_by_itself(g), "the pack opens when the line is over, with no second press")
	assert_true(g.pick_panel.offer.pack)


func test_the_docks_open_during_the_ais_line_is_not_lost() -> void:
	var g := await _tryout_with_a_pack()
	assert_false(g.path_runner.open_pack(), "nothing opens over the line")
	assert_true(await _opens_by_itself(g), "the pack opens when the line is over")


func test_no_press_no_open() -> void:
	var g := await _tryout_with_a_pack()
	for i in 600:
		await wait_physics_frames(1)
	assert_false(g.session_runner.speaking())
	assert_eq(g.path_runner.pack_stack(), 1, "the pack waits for the player")
	assert_false(g.pick_panel != null and g.pick_panel.is_open())
