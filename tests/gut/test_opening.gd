extends GutTest
## M60a (PLAN v10 0.10.2-0.10.3): the opening (O1-O4, the chat and the blob before any game
## window), the reply matcher (ReplyBuckets), `campaign.beat`, and the bubble repeating every
## line the AI says.

const S0 := &"s1_00_nothing"
const S4 := &"s1_04_level"
const TEST_LOG := "user://m60a_test/t.jsonl"

var _host: GameHost
var _prev_scene: Node
var _live := false
var R: ReplyBuckets


func before_each() -> void:
	R = ReplyBuckets.load_default()
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG


func after_each() -> void:
	if _host != null and is_instance_valid(_host):
		if _live:
			get_tree().current_scene = _prev_scene
		_host.free()
	_host = null
	_live = false
	GameHost.opening_pending = false
	GameHost.first_run_prompt = false
	GameHost.auto_beats = true
	GameHost.auto_play = false
	StartScreen.save_live = true
	StartScreen.test_boot = false
	StartScreen.enter_hook = Callable()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.reset(0)
	RunState.world = null


## A host booted as the fresh campaign's boot makes it (StartScreen set opening_pending), on
## the inert save. `live`: it is the current scene from its first frame on (the reveal holds
## S0 as a real boot does).
func _opening_host(live := false) -> GameHost:
	CampaignDB.active = true
	GameHost.opening_pending = true
	var h: GameHost = load(GameHost.SCENE).instantiate()
	_host = h
	get_tree().root.add_child(h)
	if live:
		_prev_scene = get_tree().current_scene
		get_tree().current_scene = h
		_live = true
	await wait_process_frames(2)
	return h


## The chat typed out and every wait of the opening run down.
func _settle(h: GameHost) -> void:
	for i in 4:
		h.terminal.finish()
		await wait_process_frames(1)
		if h.opening != null:
			h.opening.step(10.0)
		await wait_process_frames(1)
	h.terminal.finish()


func _rows_with(h: GameHost, text: String) -> bool:
	return h.terminal.rows().has("  " + text)


func _line_text(src: String) -> String:
	return Line.parse(src).text


# --- The reply matcher ------------------------------------------------------------------------

func test_the_data_has_no_problems() -> void:
	assert_eq(R.problems(), [] as Array[String])
	assert_eq(OpeningDef.load_default().problems(), [] as Array[String])
	assert_eq(CampaignDB.opening_problems(), [] as Array[String])
	for b in ReplyBuckets.BUCKETS:
		assert_gte((R.lines[String(b)] as PackedStringArray).size(), 3, "%s has several lines" % b)


func test_normalize_drops_case_accents_and_punctuation() -> void:
	assert_eq(ReplyBuckets.normalize("Ça va, l'IA ?!"), "ca va l ia")
	assert_eq(ReplyBuckets.normalize("ÉTÉ  Génial!!!"), "ete genial")
	assert_eq(ReplyBuckets.normalize("  ...  "), "")
	assert_eq(ReplyBuckets.normalize("Don't-STOP"), "don t stop")


func test_english_buckets() -> void:
	var want := {"hello": &"hello", "Hi there!": &"hello", "hey you": &"hello",
			"what is this?": &"question", "who are you": &"question", "?": &"question",
			"you're stupid": &"insult", "this game sucks": &"insult", "cool!": &"praise",
			"I love you": &"praise", "blob": &"name", "Patch Notes": &"name", "yes": &"yes",
			"OK": &"yes", "nope": &"no", "no thanks": &"no", "asdfgh": &"gibberish",
			"xkcd": &"gibberish", "jjjjjj": &"gibberish", "banana": &"fallback", "hmm": &"fallback"}
	for t: String in want:
		assert_eq(R.bucket_of(t), want[t], "'%s'" % t)


func test_french_buckets_and_accents() -> void:
	var want := {"bonjour": &"hello", "Salut !": &"hello", "ÇA VA ?": &"hello", "coucou": &"hello",
			"pourquoi ?": &"question", "c'est quoi": &"question", "t'es nul": &"insult",
			"débile": &"insult", "génial": &"praise", "trop bien": &"praise", "oui": &"yes",
			"ouais": &"yes", "d'accord": &"yes", "bien sûr": &"yes", "non": &"no", "nan": &"no",
			"plus tard": &"no", "mdr": &"fallback"}
	for t: String in want:
		assert_eq(R.bucket_of(t), want[t], "'%s'" % t)


func test_empty_and_too_long() -> void:
	assert_eq(R.bucket_of(""), ReplyBuckets.EMPTY)
	assert_eq(R.bucket_of("   "), ReplyBuckets.EMPTY)
	assert_eq(R.bucket_of("!!!"), ReplyBuckets.EMPTY, "punctuation alone says nothing")
	var long := "hello ".repeat(20)
	assert_gt(long.strip_edges().length(), R.max_chars)
	assert_eq(R.bucket_of(long), ReplyBuckets.TOO_LONG, "too long wins over the words in it")
	assert_eq(R.bucket_of("hello ".repeat(10)), ReplyBuckets.HELLO, "under the cap: its words")


func test_the_ask_checks_no_then_yes() -> void:
	var first: Array[StringName] = [ReplyBuckets.NO, ReplyBuckets.YES]
	assert_eq(R.bucket_of("yes, you idiot", first), ReplyBuckets.YES, "a yes passes whatever comes with it")
	assert_eq(R.bucket_of("yes you idiot"), ReplyBuckets.INSULT, "outside the ask, the insult first")
	assert_eq(R.bucket_of("i don't want to play", first), ReplyBuckets.NO)
	assert_eq(R.bucket_of("why not", first), ReplyBuckets.YES)
	assert_eq(R.bucket_of("pourquoi pas", first), ReplyBuckets.YES)
	assert_eq(R.bucket_of("je veux pas", first), ReplyBuckets.NO)
	assert_eq(R.bucket_of("bonjour", first), ReplyBuckets.HELLO, "neither: the usual order")


func test_the_counter_walks_each_bucket_in_order_and_wraps() -> void:
	var counts := {}
	var hello: PackedStringArray = R.lines["hello"]
	for i in hello.size() + 1:
		assert_eq(R.reply("hi", counts), hello[i % hello.size()], "hello line %d" % i)
	var q: PackedStringArray = R.lines["question"]
	assert_eq(R.reply("why?", counts), q[0], "each bucket has its own counter")
	assert_eq(int(counts[ReplyBuckets.HELLO]), hello.size() + 1)
	# Pure: the same text and counters give the same line; nothing is kept in the resource.
	assert_eq(R.reply("hi", {}), R.reply("hi", {}))


# --- The boot: a fresh save opens on the chat ------------------------------------------------

func test_a_fresh_save_boots_into_the_opening_not_a_title() -> void:
	assert_true(CampaignDB.opening_due(), "a fresh campaign")
	assert_true(StartScreen.opening_due(PackedStringArray()))
	var went: Array[String] = []
	StartScreen.test_boot = true
	StartScreen.enter_hook = func(path: String) -> void: went.append(path)
	StartScreen.save_live = false
	var s: StartScreen = load("res://ui/start_screen.tscn").instantiate()
	add_child_autofree(s)
	assert_null(s.title, "no title on a first launch")
	assert_eq(s.get_child_count(), 0, "no start screen either")
	await wait_process_frames(1)
	assert_eq(went, [StartScreen.GAME_SCENE] as Array[String], "straight into the host")
	assert_true(GameHost.opening_pending, "the host will open on the chat alone")


func test_the_opening_starts_at_o1_with_no_game_window() -> void:
	var h := await _opening_host()
	assert_true(h.in_opening())
	assert_null(h.game, "no game instance yet")
	assert_false(h.view.visible, "no game column")
	assert_eq(h.desktop.game_alpha, 0.0, "the desktop draws no game window")
	assert_false(GameHost.opening_pending, "consumed")
	assert_eq(h.opening.beat, Opening.Beat.ALONE)
	assert_null(RunState.session, "no session runs")
	h.terminal.finish()
	await wait_process_frames(1)
	var first := OpeningDef.load_default().alone[0]
	assert_true(_rows_with(h, _line_text(first)), "the blob talks to itself")
	assert_eq(h.opening_stage.text, _line_text(first), "in the bubble too")
	assert_true(h.terminal.chat_input.free and h.terminal.chat_input.editable, "the chat takes typing")


func test_o1_loops_slowly_until_the_player_types() -> void:
	var h := await _opening_host()
	var def := OpeningDef.load_default()
	h.terminal.finish()
	await wait_process_frames(1)
	h.opening.step(Opening.ALONE_GAP_S * 0.5)
	h.terminal.finish()
	assert_false(_rows_with(h, _line_text(def.alone[1])), "slow: not before the gap")
	h.opening.step(Opening.ALONE_GAP_S)
	h.terminal.finish()
	await wait_process_frames(1)
	assert_true(_rows_with(h, _line_text(def.alone[1])), "then the next line")
	assert_eq(h.opening.beat, Opening.Beat.ALONE)


func test_every_key_types_into_the_chat_in_the_opening() -> void:
	var h := await _opening_host()
	var input := h.terminal.chat_input
	await wait_process_frames(1)
	assert_true(input.has_focus(), "the chat has the keyboard")
	# The movement keys are letters like any other here (no square to strain yet).
	_type("wasd zqsd")
	assert_eq(input.text, "wasd zqsd", "every key types")
	_tap(KEY_ENTER)
	assert_eq(input.text, "", "Enter says it")
	assert_eq(h.opening.beat, Opening.Beat.VOICE)
	assert_true(h.terminal.rows().has("you> wasd zqsd"))
	# An empty Enter is said too (silence has its own lines).
	_tap(KEY_ENTER)
	assert_eq(h.opening.buckets.back(), ReplyBuckets.EMPTY)
	for code: Key in [KEY_ENTER, KEY_W]:
		_key_event(code, false)


func _key_event(code: Key, down: bool, unicode := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.unicode = unicode
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(code: Key, unicode := 0) -> void:
	_key_event(code, true, unicode)
	_key_event(code, false)


func _type(text: String) -> void:
	for ch in text:
		_tap(KEY_SPACE if ch == " " else OS.find_keycode_from_string(ch.to_upper()), ch.unicode_at(0))


func test_typed_text_gets_its_buckets_line() -> void:
	var h := await _opening_host()
	h.terminal.finish()
	h.opening.submit("bonjour")
	h.terminal.finish()
	await wait_process_frames(1)
	var line := _line_text(R.line_at(ReplyBuckets.HELLO, 0))
	assert_true(_rows_with(h, line), "the hello bucket's first line")
	assert_eq(h.opening_stage.text, line, "and the bubble")
	assert_eq(h.opening.buckets, [ReplyBuckets.HELLO] as Array[StringName])
	# More typing before the ask: another reply, the bucket's next line.
	h.opening.submit("hello?")
	h.terminal.finish()
	assert_true(_rows_with(h, _line_text(R.line_at(ReplyBuckets.HELLO, 1))))
	# Then the ask.
	await _settle(h)
	assert_eq(h.opening.beat, Opening.Beat.ASK)
	assert_true(_rows_with(h, _line_text(OpeningDef.load_default().ask[0])))


func test_silence_gibberish_and_an_insult_each_get_their_own_lines() -> void:
	var h := await _opening_host()
	h.opening.submit("")
	h.opening.submit("qsdfghjk")
	h.opening.submit("t'es nul")
	h.terminal.finish()
	await wait_process_frames(1)
	assert_eq(h.opening.buckets, [ReplyBuckets.EMPTY, ReplyBuckets.GIBBERISH, ReplyBuckets.INSULT] as Array[StringName])
	for b: StringName in h.opening.buckets:
		assert_true(_rows_with(h, _line_text(R.line_at(b, 0))), "%s's line" % b)


func test_a_no_asks_again_with_a_new_line_and_a_yes_passes() -> void:
	var h := await _opening_host()
	var def := OpeningDef.load_default()
	h.opening.submit("hi")
	await _settle(h)
	assert_eq(h.opening.beat, Opening.Beat.ASK)
	for i in 3:
		h.opening.submit("no" if i != 1 else "non")
		await _settle(h)
		assert_true(_rows_with(h, _line_text(def.no_lines[i])), "no %d: a new answer" % i)
		assert_true(_rows_with(h, _line_text(def.ask[i + 1])), "and the ask again, new words")
		assert_eq(h.opening.beat, Opening.Beat.ASK)
	h.opening.submit("banana")
	await _settle(h)
	assert_true(_rows_with(h, _line_text(def.unclear[0])), "neither: asks for a yes")
	assert_eq(h.opening.asks, 5)
	h.opening.submit("ouais")
	h.terminal.finish()
	assert_true(_rows_with(h, _line_text(def.yes_lines[0])), "a yes passes")
	assert_eq(h.opening.beat, Opening.Beat.JOY, "no installer due: straight to the joy")
	await wait_process_frames(1)
	assert_false(h.terminal.chat_input.free, "nothing to type from the yes on")
	assert_false(h.terminal.chat_input.editable)


func test_o4_shows_the_window_then_s0_starts_and_the_beat_is_saved() -> void:
	var h := await _opening_host(true)
	h.opening.submit("hello")
	await _settle(h)
	h.opening.submit("yes")
	h.terminal.finish()
	assert_true(h.opening_stage.bursting(), "the burst of joy")
	assert_null(h.game, "the window comes after the burst")
	await _settle(h)
	assert_true(h.revealing, "the window comes in")
	assert_not_null(h.game, "S0's instance is in the window")
	assert_true(h.view.visible)
	assert_eq(RunState.session.id, S0, "today's S0")
	assert_eq(SaveGame.campaign_beat(), Opening.DONE_BEAT, "saved as soon as the window is in")
	assert_false(h.held or h.gate or h.auto_wait, "M60b (B1): S0 starts at once, no hold")
	await wait_seconds(GameHost.REVEAL_S + 0.2)
	assert_false(h.in_opening(), "the opening is over")
	assert_eq(h.desktop.game_alpha, 1.0)
	assert_eq(h.view.modulate.a, 1.0)
	h.terminal.finish()
	assert_true(_rows_with(h, CampaignDB.get_session(S0).intro_lines()[0].text), "S0's own lines follow")


func test_the_installer_is_asked_between_the_yes_and_the_burst() -> void:
	GameHost.first_run_prompt = true
	var h := await _opening_host()
	assert_false(GameHost.first_run_prompt, "the opening took it")
	assert_false(h.asking_first_run, "not first: the blob talks first")
	h.opening.submit("hi")
	await _settle(h)
	h.opening.submit("yes")
	await _settle(h)
	assert_eq(h.opening.beat, Opening.Beat.INSTALL)
	assert_true(h.asking_first_run, "the installer asks now")
	assert_true(h.terminal.rows().has(GameHost.FIRST_RUN_LINE))
	assert_false(h.opening_stage.bursting(), "no burst before the answer")
	h.answer_first_run(true)
	assert_true(SaveGame.reduce_flashing())
	assert_eq(h.opening.beat, Opening.Beat.JOY)
	assert_true(h.opening_stage.gentle, "the burst reads the answer just given")


## M64.5 (the flow review's O3/O4): the yes is not cut by the installer. The joy's first line
## follows the yes, then the installer's question; the burst and the other joy lines wait for
## the answer.
func test_the_joy_follows_the_yes_before_the_installer_asks() -> void:
	GameHost.first_run_prompt = true
	var h := await _opening_host()
	var def := OpeningDef.load_default()
	h.opening.submit("hi")
	await _settle(h)
	h.opening.submit("yes")
	await _settle(h)
	var rows := h.terminal.rows()
	var yes_at := rows.find("  " + _line_text(def.yes_lines[0]))
	var joy_at := rows.find("  " + _line_text(def.joy[0]))
	var inst_at := rows.find("  " + _line_text(def.installer[0]))
	assert_gt(yes_at, -1, "the yes")
	assert_gt(joy_at, yes_at, "the joy right after the yes")
	assert_gt(inst_at, joy_at, "then the installer")
	assert_false(_rows_with(h, _line_text(def.joy[1])), "the rest of the joy waits for the answer")
	assert_false(h.opening_stage.bursting(), "no burst before the answer")
	h.answer_first_run(false)
	h.terminal.finish()
	assert_true(h.opening_stage.bursting(), "the burst after the answer")
	rows = h.terminal.rows()
	assert_eq(rows.count("  " + _line_text(def.joy[0])), 1, "the joy's first line is said once")
	assert_gt(rows.find("  " + _line_text(def.joy[1])), inst_at, "the window line after the installer")


func test_the_joy_burst_respects_reduce_flashing() -> void:
	var st := OpeningStage.new()
	add_child_autofree(st)
	st.size = Vector2(1280, 720)
	st.burst(false)
	st.step(0.05)
	assert_gt(st.flash_alpha(), 0.0, "a short flash")
	assert_eq(st.spark_count(), OpeningStage.SPARKS)
	assert_gt(st.hop(), 0.0)
	st.burst(true)
	for i in 10:
		st.step(0.05)
		assert_eq(st.flash_alpha(), 0.0, "reduce flashing: no flash")
		assert_eq(st.spark_count(), 0, "no sparks")
		assert_eq(st.hop(), 0.0, "no hop")
	assert_true(st.body.gentle, "the blob is gentle too")
	# Through the opening: the save's setting decides.
	SaveGame.set_setting("reduce_flashing", true)
	var h := await _opening_host()
	h.opening.submit("hi")
	await _settle(h)
	h.opening.submit("oui")
	assert_true(h.opening_stage.bursting() and h.opening_stage.gentle)
	SaveGame.set_setting("reduce_flashing", false)


# --- Continue, tools, bots ---------------------------------------------------------------------

func test_continue_never_replays_the_opening() -> void:
	SaveGame.set_campaign_beat(Opening.DONE_BEAT)
	assert_false(CampaignDB.opening_due(), "the beat is done")
	assert_false(StartScreen.opening_due(PackedStringArray()))
	SaveGame.go_inert()
	SaveGame.campaign_done(S0, &"patch", [] as Array[StringName], 1, &"s1_01_move")
	assert_false(CampaignDB.opening_due(), "an old save with progress is not touched")
	SaveGame.go_inert()
	SaveGame.count_attempt(S0)
	assert_false(CampaignDB.opening_due(), "nor one with an attempt")
	# The beat survives a write and a read back (additive, sparse).
	SaveGame.go_inert()
	SaveGame.set_campaign_beat(Opening.DONE_BEAT)
	var parsed: Variant = SaveGame.parse(JSON.parse_string(JSON.stringify(SaveGame.state())))
	assert_not_null(parsed)
	assert_eq(String((parsed as Dictionary).campaign.beat), Opening.DONE_BEAT)
	var old: Variant = SaveGame.parse(JSON.parse_string(JSON.stringify(SaveGame.new_state())))
	assert_false(((old as Dictionary).campaign as Dictionary).has("beat"), "a file without it reads as before")


func test_tools_and_bots_skip_the_opening() -> void:
	assert_false(StartScreen.opening_due(PackedStringArray(["--autostart"])), "--autostart")
	assert_false(StartScreen.opening_due(PackedStringArray(["--session=s1_00_nothing"])), "--session=")
	CampaignDB.jumped = true
	assert_false(CampaignDB.opening_due(), "a jump this process (run_hash --session, --chain)")
	CampaignDB.jumped = false
	# A tool host (run_hash --shell / --chain) attaches its game whatever the flag says.
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(S0))
	GameHost.opening_pending = true
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	_host = h
	get_tree().root.add_child(h)
	await wait_process_frames(1)
	assert_false(h.in_opening())
	assert_eq(h.game, g)
	h.free()
	_host = null
	# A bot chain's host (auto_beats off) never opens on the chat either.
	GameHost.auto_beats = false
	GameHost.opening_pending = true
	var b: GameHost = load(GameHost.SCENE).instantiate()
	_host = b
	get_tree().root.add_child(b)
	await wait_process_frames(1)
	assert_false(b.in_opening(), "bots play S0 at once")
	assert_not_null(b.game)


# --- The bubble repeats every line --------------------------------------------------------------

func _gate_host(id: StringName) -> GameHost:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	_host = h
	get_tree().root.add_child(h)
	_prev_scene = get_tree().current_scene
	get_tree().current_scene = h
	_live = true
	h.tools = false
	if g.stage_card != null:
		g.stage_card.skip()
	h.hold(false)
	await wait_process_frames(2)
	return h


func test_every_ai_line_reaches_the_bubble() -> void:
	var h := await _gate_host(S4)
	var said: Array[String] = []
	h.terminal.said.connect(func(t: String, _e: StringName, _p: int) -> void: said.append(t))
	h.terminal.finish()
	await wait_process_frames(1)
	var m := h.game.mascot
	# The gate's lines (type_line): chat and bubble.
	for l in GameHost.gate_lines(RunState.session, h.terminal.is_chat()):
		assert_true(_rows_with(h, l.text), "in the chat: %s" % l.text)
		assert_true(m.shown.has(l.text), "in the bubble: %s" % l.text)
		assert_true(said.has(l.text), "and to the cabinet's caption (said)")
	assert_true(m.bubble_shown(), "the bubble is up at the gate")
	# A canned reply.
	h.terminal.chat_input.text = "hello"
	h.terminal.chat_input.submit(true)
	h.terminal.finish()
	await wait_process_frames(1)
	var reply := Line.parse(CampaignDB.campaign.chat_reply("hello", h.terminal.is_chat())).text
	assert_true(_rows_with(h, reply) and m.shown.has(reply), "a reply: chat and bubble")
	# A beat's line (the debrief's say_row).
	var row := h.terminal.say_row("a beat line.", &"proud")
	row.visible_characters = -1
	assert_true(m.shown.has("a beat line."), "a debrief line: the bubble too")
	# The corner's own line is said once in each, never echoed back.
	var before := m.shown.size()
	var voiced: Array[String] = []
	h.terminal.voiced.connect(func(t: String, _e: StringName) -> void: voiced.append(t))
	m.say(Line.make("my own line."), 3, true)
	await wait_process_frames(1)
	assert_eq(m.shown.size(), before + 1, "once in the bubble")
	assert_eq(h.terminal.rows().count("  my own line."), 1, "once in the chat")
	assert_eq(voiced, [] as Array[String], "not echoed")
	assert_true(said.has("my own line."), "the caption has it too")


func test_the_bubble_stays_on_through_the_beat() -> void:
	var h := await _gate_host(S4)
	h.give_play()
	await wait_process_frames(2)
	var m := h.game.mascot
	h.game._on_report_ready(&"win")
	await wait_process_frames(2)
	assert_true(m.bubble_enabled, "v10: the bubble repeats the beat's lines")
	h.terminal.finish()
	await wait_process_frames(1)
	var spoken := h.terminal.rows().filter(func(r: String) -> bool: return r.begins_with("  "))
	assert_gt(spoken.size(), 0)
	assert_true(m.shown.has(String(spoken[spoken.size() - 1]).trim_prefix("  ")), "the beat's last line is in the bubble")
