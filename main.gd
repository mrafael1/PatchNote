class_name Main
extends Node2D
## The game scene: the shell (PLAN v5 1.1). It keeps what every genre shares (the run
## reset, feedback, sound, transitions, the Director, the player-facing UI, telemetry)
## and hands the run itself to the genre: arena, world, player, camera, spawner and
## pacing all live in the Genre node it builds. It never branches on a genre id.

const BUILD := "M71c.2"
## M47.5b: menu_quit's target before the front door: the app itself (no start screen to go to).
const QUIT_GAME := "quit"

## Survive scene reloads: F5 restarts the same seed, "New build" keeps the genre.
static var next_seed := -1
static var next_genre: StringName = &""
## M47.6c2 (PLAN v9.4 0.8, design 2.7): no reload between Stage 1 sessions. The next session
## starts where the player stood (GameHost.capture_start, snapped to 0.01 px) instead of at
## the arena's player_start; NO_START = a cold start. Consumed and reset in _ready as
## next_seed is, and cleared by a retry, Restart / F5, the title and a --session jump.
const NO_START := Vector2.INF
static var next_start := NO_START
## Where the view stood from the player at the capture (lookahead, smoothing and the arena's
## limits included; presentation only), carried with next_start so the room does not move.
static var next_lead := Vector2.ZERO
## M47.7b (PLAN 0.9.1): the start point's optional field, the last direction tried while the
## session before could not move (GameHost.capture_tried; 8 ways, ZERO = none). Carried,
## consumed and cleared with next_start.
static var next_tried := Vector2.ZERO
## M60b (PLAN v10 0.10.3): the lines a flow chapter had not said yet when it swapped out; the
## next chapter's runner says them first (speech only, real time). Consumed in _ready.
static var carried_lines: Array[Line] = []
## Tests: called with the scene path instead of changing scene (M47.5a review).
static var leave_hook := Callable()

var genre: Genre
var feedback: Feedback
var hud: Hud
var transition: Transition
var director: AiDirector
var prompt_panel: PromptPanel
var patch_history: PatchHistory
var report: ReportScreen
var dev_flow: DevSessionFlow   ## report -> dev session -> patch notes (PLAN v5 4)
var session_runner: SessionRunner   ## a campaign session's script (PLAN v8); null in the run loop
var mascot: Mascot                  ## the AI in the corner (PLAN v8 1.3); null in the run loop
var reactions: Reactions            ## the AI's live reactions (PLAN v8 1.7); null in the run loop
var rule_book: RuleBook   ## the AI's rule edits (PLAN v8 1.4); null in the run loop
var event_player: EventPlayer   ## scripted events (PLAN v8 1.5); null in the run loop
var debug: DebugOverlay        ## F1-F9 tools (tests reach F2 through it)
var debrief: DebriefScreen          ## after a campaign session (PLAN v8 1.2)
var stage_card: StageCard   ## before a new stage's first session (PLAN v9 2); null otherwise
## M61 (PLAN v10 0.10.3): a flow chapter's live asks and their card row; null outside flow chapters.
var flow_asks: FlowAsks
var choice_row: ChoiceRow
var look_beats: LookBeats   ## M62a: A1-A3 in a look chapter (null elsewhere)
var item_beats: ItemBeats   ## M63b: G3-G5 in a gameplay item's chapter (null elsewhere)
var hud_beats: HudBeats     ## M64.3: the HUD passes (P2-P4, the last ask) in a chapter that asks them
var dash_lesson: DashLesson ## M64.6: the dash taught in P3 (or at a FLAT look chapter's end); null elsewhere
var chat_ask: ChatAsk       ## M64.3: an ask's options as buttons in the chat (in_chat forks)
var cartridge_pick: CartridgePick   ## M64.16: a `cartridge` fork's options, dragged into the game cartridge
var _resume: Array[Change] = []   ## M64.3: the passes this chapter finished before it was left
## The live path and its pick panel (PLAN v9 1.5, M45a): only in a session with a path or a
## tryout, or once F2's PATH asks (ensure_path_runner). Null in Stage 1 and the v6 loop.
var path_runner: PathRunner
var pick_panel: PickPanel
var sound: Sound
var pause_menu: PauseMenu   ## M47.3 (PLAN 1.16): Esc / Start, when PauseMenu.allowed()
## M47.3: tests set it to log the menu's telemetry line from a game that is not the scene.
var menu_telemetry_always := false
## M47.5a (PLAN v9.3, 0.7): the always-on host this session plays in (set before add_child),
## or null (a direct load, a test, a tool). Its terminal carries the AI's voice.
var host: GameHost

## Read-only forwarders to the genre's nodes, so tests and tools keep working. They
## name shared systems, never a genre; a genre without one of them leaves it null.
var arena: Arena:
	get: return genre.get(&"arena") as Arena if genre else null
var world: Node2D:
	get: return genre.world if genre else null
var player: CharacterBody2D:
	get: return genre.player as CharacterBody2D if genre else null
var camera: CameraRig:
	get: return genre.camera as CameraRig if genre else null
var spawner: Spawner:
	get: return genre.get(&"spawner") as Spawner if genre else null
var turn_clock: TurnClock:
	get: return genre.get(&"turn_clock") as TurnClock if genre else null
var run_loop: RunLoop:
	get: return genre.get(&"run_loop") as RunLoop if genre else null

var _notes_saved := false
var _next_run_seed := -1   ## the seed "Play" starts after a dev session
## M60b (PLAN v10 0.10.3, "Never frozen"): a flow chapter ended with no debrief (its outcome:
## won / died / stopped). A live host moves on at once (flow_next); tools and bots call it.
var flow_over := false
var flow_outcome: StringName = &""
var _flow_done := false
var _rows_said := false   ## M61: the chapter's patch rows are in the chat (_patch_rows)


func _ready() -> void:
	var run_seed := next_seed if next_seed >= 0 else int(randi() % 1000000)
	next_seed = -1
	RunState.reset(run_seed, next_genre)
	next_genre = &""
	var carried := next_start   # M47.6c2: consumed here, whatever this run is
	var carried_lead := next_lead
	var carried_tried := next_tried   # M47.7b
	clear_start()
	# PLAN v8 1.2: the campaign's session, when the campaign is active (else the v6 loop).
	RunState.session = CampaignDB.session_for_game()
	if RunState.session != null and RunState.session.is_cooking() and roams_live(host):
		RunState.session = CampaignDB.roam_session(RunState.session)   # M64.5: the road's end, in the game
	# PLAN v9 1.2: reset() recomputed with no session; a session's HP floor is base rules.
	# Only then, so Stage 1 (no floor) sees no extra rules_changed.
	if RunState.session != null and RunState.session.hp_floor > 0:
		RunState.recompute()
	# M63b (PLAN v10 0.10.3): a gameplay item's chapter starts with what the items before it built
	# (the walls, the dash), read from the save's answers.
	RunState.carried_basics = CampaignDB.carried_basics(RunState.session)
	print(boot_line())
	Look.use(Unlocks.look())   # the save's look (PLAN v5 1.7); punchy while inert
	Skins.read_args(OS.get_cmdline_user_args())   # `-- --look=pixel`: the Pixel preview (PLAN 1.7)
	# M48b: the session's skin (S9: revealed by cues). M62a: the look the save picked at A1 wins
	# (Pixel whole from the first frame, or flat everywhere); presentation only.
	# M64.3: a chapter left mid-way through its HUD passes resumes at the pass it was in.
	_resume = resume_picks(RunState.session)
	var look := CampaignDB.look_pick() if RunState.session != null else &""
	for c in _resume:
		if c.kind == &"skin" and c.take != null:
			look = c.take.id
	Skins.apply_session(RunState.session, look)
	if HudBeats.drawn(look) and not _resume.is_empty() and not _resume.any(func(c: Change) -> bool: return c.fork == HudBeats.BASE):
		Skins.hold_ui()   # the look's pass was done, the game HUD's was not
	# M62b (PLAN v10 0.10.2 A4-A5): the HUD style the save picked (ON THE PLAYER before any pick);
	# a chapter still to ask fork_hud starts with the cabinet's HUD unbuilt (A5 lands it).
	HudStyle.apply_session(CampaignDB.hud_pick() if RunState.session != null else &"", hud_held(RunState.session)
			and not _resume.any(func(c: Change) -> bool: return c.fork == HudBeats.PLAYER))
	# M64.9 (PLAN v10.5 0.15.4 item 3): the newcomer's genre chapters (the tryouts, P4) show the genre's
	# own UI in the panel until the player places it (no ask before the tryouts). Presentation only.
	if RunState.session != null and RunState.session.road == SessionDef.NEWCOMER and RunState.session.resolve(&"path") != &"" \
			and HudStyle.genre_ui() == &"":
		HudStyle.set_genre_ui(HudStyle.IN_PANEL)

	var def := GenreDB.get_genre(RunState.genre)
	genre = def.genre_script.new() as Genre
	genre.name = "Genre"
	genre.def = def
	genre.carried_start = carried
	genre.carried_lead = carried_lead
	genre.carried_tried = carried_tried
	add_child(genre)
	genre.build(self)

	feedback = Feedback.new()
	feedback.camera = camera
	feedback.effects_parent = world
	add_child(feedback)

	sound = Sound.new()
	sound.name = "Sound"
	add_child(sound)

	transition = Transition.new()
	transition.sound = sound
	add_child(transition)

	director = AiDirector.new()
	director.name = "Director"
	director.transition = transition
	add_child(director)

	prompt_panel = PromptPanel.new()
	add_child(prompt_panel)
	director.prompt_requested.connect(prompt_panel.open)
	prompt_panel.chosen.connect(director.on_choice)
	director.prompt_requested.connect(func(_o: Offer) -> void: sound.play(&"prompt", 0.0))
	prompt_panel.chosen.connect(func(_o: Offer, _m: Mutation) -> void: sound.play(&"click", 0.0))

	patch_history = PatchHistory.new()
	patch_history.director = director
	patch_history.prompt_panel = prompt_panel
	patch_history.transition = transition
	add_child(patch_history)

	genre.run_ended.connect(_on_report_ready)
	genre.stage_ended.connect(func(index: int) -> void: EventBus.stage_ended.emit(index))
	genre.begin_run()

	if RunState.session != null:
		session_runner = SessionRunner.new()
		session_runner.name = "SessionRunner"
		session_runner.session = RunState.session
		session_runner.genre = genre
		session_runner.carried = carried_lines.duplicate()   # M60b: the chapter before's unsaid lines
		carried_lines.clear()
		add_child(session_runner)
		mascot = Mascot.new()
		mascot.name = "Mascot"
		mascot.setup(RunState.session.face, SaveGame.mascot())
		add_child(mascot)
		if host != null:   # M47.5a: the body stays in the corner, its words go to the terminal
			# M47.6a (PLAN v9.4 2.4): during play the bubble is on again; the chat logs each line.
			mascot.bubble_enabled = true
			mascot.line_started.connect(host.terminal.log_say)
			mascot.line_cut.connect(host.terminal.live_cut)
		reactions = Reactions.new()
		reactions.name = "Reactions"
		reactions.session = RunState.session
		reactions.genre = genre
		reactions.player = player
		reactions.session_id = RunState.session.id
		reactions.muted = session_runner.muted
		add_child(reactions)
		# Reactions hear a script line when it is queued (game time), the mascot when the
		# runner lets it out (read pacing).
		for line in session_runner.queued_lines():
			reactions.note_spoken(line, SessionRunner.PRIORITY)
		session_runner.line_queued.connect(func(line: Line) -> void:
			reactions.note_spoken(line, SessionRunner.PRIORITY))
		session_runner.line_said.connect(func(line: Line) -> void:
			# M63c: a paced line (an item chapter) takes the stage at once: its step is on screen now.
			mascot.say(line, SessionRunner.PRIORITY, session_runner.paced()))
		reactions.line_said.connect(func(line: Line, priority: int) -> void:
			# M64.3 fix: while a chat ask is up on screen, the AI's chatter stays out of the chat (it would
			# land between the question and its buttons). Presentation only: Reactions decided and
			# logged the line on game time as before; a tool has no terminal, so nothing changes there.
			if priority < 3 and chat_ask != null and chat_ask.on_screen():
				return
			# M64.5 (the flow review's A4): the generic pool stays quiet while the chapter's own script
			# runs, and the clean-up lines stay out of a chapter with no set of its own. Presentation
			# only, as above (Reactions appends the line to `fired` before it emits it).
			if priority < 3 and host != null and not reactions.fired.is_empty() \
					and reaction_muted(StringName(String(reactions.fired.back().id))):
				return
			mascot.say(line, priority))
		rule_book = RuleBook.new()
		rule_book.name = "RuleBook"
		rule_book.game = self
		rule_book.mascot = mascot
		rule_book.reactions = reactions
		rule_book.session_runner = session_runner
		rule_book.sound = sound
		rule_book.muted = session_runner.muted
		add_child(rule_book)
		session_runner.rule_book = rule_book
		event_player = EventPlayer.new()
		event_player.name = "EventPlayer"
		event_player.game = self
		event_player.mascot = mascot
		event_player.reactions = reactions
		event_player.rule_book = rule_book
		event_player.sound = sound
		event_player.transition = transition
		event_player.muted = session_runner.muted
		add_child(event_player)
		session_runner.event_player = event_player
		# M47.6c1 (design 2.6): the endings read the script's cues; a script end window opens
		# with the session's end_line in the bubble.
		if run_loop != null:
			run_loop.session_runner = session_runner
			run_loop.script_window_opened.connect(_on_script_window)
		if RunState.session.flow and run_loop != null:
			_make_asks()
		debrief = DebriefScreen.new()
		debrief.name = "Debrief"
		if host != null:   # M47.5a: the session's end is a terminal beat beside the frozen arena
			debrief.view = DebriefScreen.TERMINAL
			debrief.terminal = host.terminal
			debrief.corner = mascot
			debrief.auto_way_on = host.auto_way_on()
			debrief.host = host
			# M47.5b (PLAN v9.3 2.9, D16): the AI's edits, events and skin cues as `$` rows.
			rule_book.edit_landed.connect(_on_edit_row)
			event_player.event_started.connect(_on_event_row)
			session_runner.skin_cued.connect(_on_skin_row)
			session_runner.hud_cued.connect(_on_hud_row)   # M62b: A5's pieces
		add_child(debrief)
		debrief.next_requested.connect(func() -> void: _end_session(&"next"))
		debrief.move_on_requested.connect(func() -> void: _end_session(&"move_on"))
		debrief.retry_requested.connect(func() -> void: _end_session(&"retry"))
		# PLAN v9 2: a new stage opens with its card; the intro and cues wait on the paused tree.
		if CampaignDB.stage_card_due(RunState.session):
			stage_card = StageCard.new()
			stage_card.name = "StageCard"
			if CampaignDB.door_beat_due(RunState.session):   # M47.4: the front door, built first
				stage_card.setup_door(CampaignDB.door_lines(RunState.session))   # M63a: S7's, on S8 once S7 is passed by
			if not RunState.session.cook_beat.is_empty():   # M47 (D2): the AI cooking it first
				stage_card.setup_beat(RunState.session.cook_beat, CampaignDB.version_after(RunState.session).label())
			stage_card.setup(RunState.session.stage, CampaignDB.campaign.stage_titles[RunState.session.stage])
			add_child(stage_card)

	report = ReportScreen.new()
	add_child(report)
	report.new_build_requested.connect(_on_report_continue)

	dev_flow = DevSessionFlow.new()
	dev_flow.name = "DevSession"
	add_child(dev_flow)
	dev_flow.session_done.connect(_on_session_done)
	dev_flow.play_requested.connect(func() -> void: start_new_build(_next_run_seed))

	hud = Hud.new()
	hud.player = player
	hud.director = director
	hud.run_loop = run_loop
	hud.turn_clock = turn_clock
	add_child(hud)

	debug = DebugOverlay.new()
	debug.game = self
	add_child(debug)

	# M47.6a (PLAN v9.4 2.2): the movement keys under the square and its strain, while the
	# build cannot move (presentation only: they never write the sim).
	if RunState.session != null and hud != null:
		var keys := MoveKeys.new()
		keys.name = "MoveKeys"
		keys.player = player
		keys.show_for = MoveKeys.show_seconds(RunState.session)
		hud.add_child(keys)
	if player != null and player.get(&"movement_locked") != null and player.get_node_or_null(^"Visual") != null:
		var strain := StrainFX.new()
		strain.name = "StrainFX"
		strain.player = player
		strain.visual = player.get_node(^"Visual") as Node2D
		player.add_child(strain)   # after the body in process order: it leans what the body drew

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.game = self
	add_child(pause_menu)

	if RunState.session != null and (RunState.live_path() != &"" or RunState.session.tryout):
		ensure_path_runner().begin()

	# M62a: with a look on, physics interpolation is on (Skins.apply_motion): the player's start
	# spot and the camera on it are a teleport. Without this a hosted swap (interpolation already
	# on, so no reset) drew the first frames lerped from the origin while the gate holds the tree:
	# no square, the camera on the top-left wall (M61's S4 Pixel capture). Presentation only.
	if get_tree().physics_interpolation:
		propagate_call(&"reset_physics_interpolation")

	EventBus.player_died.connect(_on_player_died)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.run_started.emit(run_seed)


## The PathRunner and its PickPanel, made on first use (a path or tryout session at boot,
## F2's PATH in any scene, the v6 loop included).
func ensure_path_runner() -> PathRunner:
	if path_runner != null:
		return path_runner
	pick_panel = PickPanel.new()
	pick_panel.name = "PickPanel"
	add_child(pick_panel)
	path_runner = PathRunner.new()
	path_runner.name = "PathRunner"
	path_runner.game = self
	path_runner.panel = pick_panel
	pick_panel.runner = path_runner   # M50.4f: the flat slot bar under the dressed cards
	pick_panel.mascot = mascot        # M50.7: its bubble parks under an open panel
	pick_panel.sound = sound          # M50.7: the pack beats' sounds
	pick_panel.hand_target = pick_hand_target   # M50.7 review: the slot-in flies to the real hand
	path_runner.nerf_landed.connect(_on_nerf_row)
	path_runner.merged.connect(_on_pack_merged)   # M64.7: the merge's word over the player
	path_runner.pointed.connect(_on_pointed)      # M64.7: the AI's nudge pause and pointer
	path_runner.muted = session_runner != null and session_runner.muted
	add_child(path_runner)
	if session_runner != null:
		session_runner.path_runner = path_runner
		path_runner.started.connect(session_runner.on_path_started)   # M47: `picked` cues
	if genre != null and genre.is_over():
		path_runner.stop()
	return path_runner


## Debug wave (F-key, screenshots): the genre's own, if it has one.
## "[boot] Patch Notes M30, game v0.1.2, genre <id> (playable: <ids>), Godot 4.7.0":
## the build, the save's version and the run's genre, for the export check and bug
## reports (PLAN v5 M30), then the save's answers (PLAN v6 M36).
static func boot_line() -> String:
	var v: Dictionary = Engine.get_version_info()
	return "[boot] Patch Notes %s, game %s, genre %s%s (playable: %s), Godot %s.%s.%s, %s" % [BUILD,
			SaveGame.version().label(), RunState.genre,
			", session %s" % RunState.session.id if RunState.session else "",
			", ".join(GenreDB.playable_ids().map(func(g: StringName) -> String: return String(g))),
			v.major, v.minor, v.patch, answers_text()]


## "answers look_1=look_1_clean fork_enemy=enemy_tank" (fork id order), "answers -" for
## none: which game this save became, for bug reports and the playtest files (M36).
static func answers_text() -> String:
	var a := DevSession.answers()
	var ids: Array = a.keys()
	ids.sort()
	var parts := ids.map(func(f: String) -> String: return "%s=%s" % [f, a[f]])
	return "answers " + (" ".join(parts) if not parts.is_empty() else "-")


func spawn_wave(count := -1) -> void:
	if genre.has_method(&"spawn_wave"):
		if count < 0:
			genre.call(&"spawn_wave")
		else:
			genre.call(&"spawn_wave", count)


func restart(same_seed := false) -> void:
	start_new_build(RunState.run_seed if same_seed else -1)


## "New build": a fresh run. A negative seed picks a random one. Only works when this
## is the current scene (tests instance it as a child and never reload it).
func start_new_build(run_seed := -1) -> void:
	clear_start()   # M47.6c2: Restart / F5 starts at player_start
	if not is_live_game():   # M47.5a review: hosted, the host is the current scene
		return
	save_notes()
	if host != null:
		RunState.set_pause(GameHost.HANDOFF, true)   # frozen until the swap, as menu_restart
	_reload(run_seed)


## The report's main button: "Dev session" when the save is live, else "New build".
func _on_report_continue(run_seed := -1) -> void:
	if SaveGame.is_live():
		open_dev_session(run_seed)
	else:
		start_new_build(run_seed)


## Opens the dev session for the save as it is now (PLAN v5 4.1). After a run its
## opening line reads the run; F9 opens one at any time (an inert game plays it on the
## in-memory save, which is never written). "Play" starts the next run with run_seed.
func open_dev_session(run_seed := -1) -> void:
	if dev_flow.is_open() or RunState.session != null:   # the campaign has its debrief
		return
	save_notes()   # the report's ratings feed the taste the session reads
	_next_run_seed = run_seed
	var context := DevSession.context_from_record(genre.run_record()) if genre.is_over() else {}
	report.close()
	prompt_panel.dismiss()
	RunState.set_pause(&"dev_session", true)
	dev_flow.start(DevSession.plan(RunState.run_seed, context))


## Shift+F9: ships what the next session would (its first card, or the AI's last
## change) without the screens.
func ship_next_change() -> DevSession:
	if dev_flow.is_open() or RunState.session != null:
		return null   # the open session ships; a second one would log twice
	var session := DevSession.plan(RunState.run_seed)
	var ok := session.pick(0) if session.can_pick() else session.finish()
	if ok:
		_on_session_done(session)
		if transition and not session.shipped.is_empty():
			var said := "Shipped %s: %s" % [session.version_after().label(),
					(session.shipped[0].change as Change).title]
			transition.say(said)
			print("[debug] " + said)   # the toast sits under the report
	return session


## F2's rework buttons (PLAN v6 5): swaps fork_id's answer for to_id as a session of
## its own (logged, one patch step), whatever the session would have asked. The next
## run plays it. Null if a session is open or that swap is not on the shelf.
func debug_rework(fork_id: StringName, to_id: StringName) -> DevSession:
	if dev_flow.is_open() or not SaveGame.is_live():
		return null
	var session := DevSession.plan(RunState.run_seed)
	session.shape = DevSession.REWORK   # whatever was due waits for the next session
	session.fork = null
	session.cards.clear()
	if not session.rework(fork_id, to_id):
		return null
	_on_session_done(session)
	var said := "Reworked %s: %s" % [session.version_after().label(), session.rework_id()]
	if transition:
		transition.say(said)
	print("[debug] " + said)
	return session


func _on_session_done(session: DevSession) -> void:
	# Mid-run (Shift+F9): the run carries on and writes its taste at its end, so it
	# starts from the taste the session just wrote.
	if SaveGame.is_live() and not genre.is_over() and director:
		director.taste = Taste.from_save(SaveGame.state().taste)
	if is_live_game():
		Telemetry.append(session.telemetry_record(int(genre.run_record().get("run_index", 0))))


func _on_player_died() -> void:
	player.visible = false


func _on_run_ended(outcome: StringName) -> void:
	if path_runner != null:
		path_runner.stop()   # M45a: the pick panel closes with its pause reason
	if RunState.session != null and RunState.session.look_reveal == &"manual":
		Skins.reveal_all()   # M48b (D4): the debrief and an early death end fully revealed
	if RunState.session != null:
		# A campaign session logs one line when the player picks the way on (_end_session).
		prompt_panel.dismiss()
		patch_history.close()
		patch_history.locked = true
		return
	if is_live_game():
		Telemetry.append(genre.run_record())
		# The save (inert unless the start screen or a bot chain made it live) counts the
		# run, its genre's play time in real seconds, and the taste it ended with.
		SaveGame.record_run(RunState.genre, outcome, RunState.real_time(), director.taste.to_save())
	prompt_panel.dismiss()
	patch_history.close()
	patch_history.locked = true


func _on_report_ready(outcome: StringName) -> void:
	transition.clear_toast()
	if RunState.session != null and RunState.session.flow and not flow_debrief_due(RunState.session, outcome,
			flow_asks.picks if flow_asks != null else [] as Array[Change],
			flow_asks.skipped() if flow_asks != null else [] as Array[StringName]):
		_flow_end(outcome)
		return
	if RunState.session != null:
		if host != null:
			# M60a (PLAN v10 0.10.3): the bubble stays on through the beat (it repeats the chat's
			# lines, Mascot.echo); M47.6a turned it off here.
			# M47.6c2 (design 2.7): a seamless next session: the room empties during the beat.
			if GameHost.carry_ok(RunState.session, CampaignDB.next_after(RunState.session),
					DebriefScreen.outcome_name(outcome)):
				host.clear_field(self)
		mascot.silence(host == null)   # hosted: the body stays in the corner for the beat
		debrief.open(RunState.session, outcome, session_runner.hits, event_player.played_ids())
		return
	report.open(outcome, genre.run_record())


## M60b (PLAN v10 0.10.3): a flow chapter that ended `outcome` still opens today's debrief only
## for a fork it has to ask, and never after a death: an overrun's death is its way on, any other
## restarts the chapter with no ask. M61: its forks are asked live on the empty arena (FlowAsks,
## `picked` holds those answers), so this is only the fallback for a chapter that ended another
## way (S3 cut by its hidden time cap before the third kill). M62b: skipped forks (FlowAsks.skip:
## the HUD after FLAT) are not owed.
static func flow_debrief_due(s: SessionDef, outcome: StringName, picked: Array[Change] = [],
		skipped: Array[StringName] = []) -> bool:
	if s == null or DebriefScreen.outcome_name(outcome) == &"died":
		return false
	for id in CampaignDB.late_forks(s) + s.asked_forks():
		var f := ChangeDB.get_fork(id)
		if f != null and not id in skipped and not f.is_answered() and not picked.any(func(c: Change) -> bool: return c.fork == id):
			return true
	return false


## M62b: session s is a flow chapter that will ask fork_hud (the save has no answer yet): the
## cabinet's HUD is not built until its A5 landing.
static func hud_held(s: SessionDef) -> bool:
	if s != null and s.flow and HudBeats.PLAYER in s.asked_forks():
		return true   # M64.3 (P3): the player HUD is built by its own pass
	if s == null or not s.flow or not &"fork_hud" in s.asked_forks():
		return false
	var f := ChangeDB.get_fork(&"fork_hud")
	return f != null and not f.is_answered()


## M61: the flow chapter's asks (FlowAsks) and their card row (ChoiceRow), wired: an ask opens the
## row, a confirm is the ask's answer on the next tick, the row folds when the ask closes.
func _make_asks() -> void:
	flow_asks = FlowAsks.new()
	flow_asks.name = "FlowAsks"
	flow_asks.session = RunState.session
	flow_asks.session_runner = session_runner
	flow_asks.spawner = spawner
	add_child(flow_asks)
	run_loop.asks = flow_asks
	session_runner.asks = flow_asks   # M64: a glitch waits for an open ask, and the asks for a glitch
	event_player.ask_open = asking
	choice_row = ChoiceRow.new()
	choice_row.name = "ChoiceRow"
	add_child(choice_row)
	chat_ask = ChatAsk.new()
	chat_ask.name = "ChatAsk"
	add_child(chat_ask)
	cartridge_pick = CartridgePick.new()
	cartridge_pick.name = "CartridgePick"
	add_child(cartridge_pick)
	cartridge_pick.confirmed.connect(_on_cartridge)
	chat_ask.confirmed.connect(func(i: int) -> void: flow_asks.answer(i))
	flow_asks.ask_opened.connect(_present_ask)
	flow_asks.ask_closed.connect(_on_ask_closed)
	choice_row.confirmed.connect(func(i: int) -> void: flow_asks.answer(i))
	choice_row.confirmed_many.connect(func(list: Array[int]) -> void: flow_asks.answer_many(list))   # M64.9
	choice_row.previewed.connect(func(_i: int) -> void: flow_asks.note_preview())
	# M62a (PLAN v10 0.10.2 A1-A3): a chapter with a landing plays the look's beats over its asks.
	if not RunState.session.land.is_empty():
		look_beats = LookBeats.new()
		look_beats.name = "LookBeats"
		look_beats.asks = flow_asks
		look_beats.session_runner = session_runner
		look_beats.session = RunState.session
		add_child(look_beats)
	elif RunState.session.item != &"" or RunState.session.road == SessionDef.NEWCOMER:
		# M63b (PLAN v10 0.10.2 G3-G5): a gameplay item's chapter lands each pick live (the dash, the
		# layout) and holds its asks until its tries are over. M64.9: a tryout's end ask (the next genre,
		# the genre) waits the same way for its lines.
		item_beats = ItemBeats.new()
		item_beats.name = "ItemBeats"
		item_beats.asks = flow_asks
		item_beats.session_runner = session_runner
		item_beats.session = RunState.session
		add_child(item_beats)
	elif RunState.session.road != &"":
		# M63a (the gameplay branch's chapter): its closing line is said in the chapter, as A6's is
		# (S4 after it gets no carried line). Speech only.
		flow_asks.end_ticks = LookBeats.CLOSE_TICKS
		flow_asks.close_fresh = true
	if CampaignDB.ships_chat(RunState.session) and RunState.session.chat == SessionDef.CHAT_UPGRADE \
			and not flow_asks.blocker.is_valid():   # M64.9: never on the newcomer's road (S3 keeps the raw terminal)
		flow_asks.blocker = _upgrade_waits   # M64.5 (T2): the chat upgrade, then X1 in the new window
	# M64.3 (PLAN v10.1 0.11.1 decisions 4-5): the HUD passes (with the look's beats, or alone at the
	# start of the genre's show), then the chapter's start asks, if it has any.
	if HudBeats.asks_passes(RunState.session):
		hud_beats = HudBeats.new()
		hud_beats.name = "HudBeats"
		hud_beats.asks = flow_asks
		hud_beats.session = RunState.session
		add_child(hud_beats)
		flow_asks.restore(_resume)
		flow_asks.answered.connect(_note_pass)
	# M64.6 (PLAN v10.3 0.15.1 item 4): a chapter that asks P3 teaches the dash there when the save
	# has none yet (DashLesson).
	if DashLesson.teaches(RunState.session):
		dash_lesson = DashLesson.new()
		dash_lesson.name = "DashLesson"
		dash_lesson.asks = flow_asks
		dash_lesson.session_runner = session_runner
		dash_lesson.session = RunState.session
		add_child(dash_lesson)
		dash_lesson.shipped.connect(_on_dash_shipped)
	flow_asks.begin_pre()


## M64.6: the dash shipped live in P3: its own patch row in the chat (the version it bumped to and
## its note), as a chapter's ship writes them. Presentation only.
func _on_dash_shipped() -> void:
	if host == null or not is_instance_valid(host) or host.terminal == null:
		return
	var c := ChangeDB.get_change(DashLesson.BASIC)
	host.terminal.cmd("patch apply %s" % SaveGame.version().label(), "ok")
	host.terminal.notes({"Added": [c.title if c != null else "A dash"] as Array[String]})


## M64.5 (the flow review's A4): a reaction `id` below priority 3 is kept out of the bubble and
## the chat: in a flow chapter while its script runs (an `at` cue still to fire, or a show before
## its free play), and a wave's clean-up line where the chapter has no set of its own (its
## enemies all come from its cues: the dash's tries). Presentation only (Reactions decided it).
func reaction_muted(id: StringName) -> bool:
	var s := RunState.session
	if s == null or not s.flow or session_runner == null:
		return false
	if id in CLEAN_UP_REACTIONS and _set_size(s) <= 0:
		return true
	if not session_runner.at_cues_done():
		return true
	return s.cue_list().any(func(c: Cue) -> bool: return c.action == &"free") and not session_runner.free_play


## M64.5 (A4): reaction_muted on a live host only (a tool host's speech stays as it was: the bots'
## and the hashes' runs see no change).
func live_muted(id: StringName) -> bool:
	return host != null and is_instance_valid(host) and not host.tools and reaction_muted(id)


## The chapter's own enemy set on the live path (a session's per-path total; -1 or 0: none).
func _set_size(s: SessionDef) -> int:
	var path := RunState.path_def()
	return s.enemy_total_for(path.id if path != null else &"")


const CLEAN_UP_REACTIONS: Array[StringName] = [&"wave_done", &"last_one", &"last_two"]


## M64.5 (the flow review's T2): in a live host, the chapter that ships the chat (S3's `chat =
## upgrade`) upgrades it before its ask (X1), once its won lines are said, so the road question is
## the first thing in the new window. Presentation only: a tool host has no terminal to wait for
## and asks at its fixed ticks as before.
func upgrade_first(s: SessionDef) -> bool:
	return s != null and s.chat == SessionDef.CHAT_UPGRADE and CampaignDB.ships_chat(s) and host != null \
			and is_instance_valid(host) \
			and not host.tools and host.terminal != null and not host.terminal.is_chat()


var _upgrade_started := false


## M64.5 (T2): FlowAsks' blocker while the chat upgrade is due: true until the AI's lines before it
## are said, then the upgrade is typed (DebriefScreen.chat_upgrade) and the ask waits for it.
func _upgrade_waits() -> bool:
	if host == null or not is_instance_valid(host) or host.terminal == null:
		return false
	if not _upgrade_started:
		if not upgrade_first(RunState.session):
			return false   # a tool host, or the chat is already up
		var quiet := session_runner == null or session_runner.queued_lines().is_empty()
		quiet = quiet and (mascot == null or (not mascot.is_speaking() and mascot.queued() == 0))
		if not quiet:
			return true
		_upgrade_started = true
		if not host.terminal.is_chat():
			DebriefScreen.chat_upgrade(host.terminal)
		return true
	return host.terminal.is_busy() or not host.terminal.is_chat()


## M64.3: the saved passes of session s that still resolve (none outside a chapter with passes).
static func resume_picks(s: SessionDef) -> Array[Change]:
	var out: Array[Change] = []
	if not HudBeats.asks_passes(s):
		return out
	for id in SaveGame.hud_pass_picks(s.id):
		var c := ChangeDB.get_change(id)
		if c != null and c.fork in s.asked_forks():
			out.append(c)
	return out


## M64.3: what this chapter's finished passes are now: each fork's last answer, the look's "no" and
## the last ask's answers left out (a resume asks those again).
static func pass_ids(picks: Array[Change]) -> Array[String]:
	var last := {}
	var order: Array[StringName] = []
	for c in picks:
		if c.fork == HudBeats.CHECK or c.fork == HudBeats.REWORK:
			continue
		if not last.has(c.fork):
			order.append(c.fork)
		last[c.fork] = c
	var out: Array[String] = []
	for f in order:
		var c: Change = last[f]
		if c.id != &"like_no":
			out.append(String(c.id))
	return out


## M64.3: an answer in a chapter with passes: a live game saves where the player is (a tool never).
func _note_pass(_f: Fork, _c: Change) -> void:
	if host == null or not is_instance_valid(host) or bool(host.get(&"tools")) or RunState.session == null:
		return
	SaveGame.set_hud_pass(RunState.session.id, pass_ids(flow_asks.picks))


## M64.3 (0.11.3): an ask opened: the cabinet's HUD setup shows a HUD pass itself (P2's cards, P3's
## and P4's placing, their CONFIRM in the chat); an in_chat fork's options are buttons in the chat;
## every other ask is the card row (M61).
func _present_ask(f: Fork) -> void:
	if _hud_presents(f):
		return
	if f.in_chat:
		if dash_lesson != null and dash_lesson.holds_confirm():
			dash_lesson.offered.connect(open_chat.bind(f), CONNECT_ONE_SHOT)   # M64.6: after the dash's lesson
			return
		open_chat(f)
		return
	if host != null and is_instance_valid(host) and not host.tools and _question_unsaid(f):
		_row_waits = f   # M64.4 (the flow review's T1): the cards open once the AI has asked
		_row_waits_since = Time.get_ticks_msec()
		return
	_open_row(f)


## M64.4: the card row of ask f (its question said).
func _open_row(f: Fork) -> void:
	_row_waits = null
	if flow_asks == null or not flow_asks.is_open() or flow_asks.fork != f:
		return
	if uses_cartridge(f):   # M64.16: the enemies and the genre are dropped into the game cartridge
		cartridge_pick.open(flow_asks.question_of(f), flow_asks.options, flow_asks.titles(), f.many)
		return
	choice_row.player = player as Node2D if is_instance_valid(player) else null   # M62b: fades under it
	choice_row.open(flow_asks.question_of(f), flow_asks.options, flow_asks.marks(), flow_asks.titles(), f.many)


## M64.16 (owner: drag and drop, no card buttons): ask f shows as loose pieces and the game cartridge:
## a `cartridge` fork on the newcomer's road (an older road keeps its card row).
func uses_cartridge(f: Fork) -> bool:
	return f != null and f.cartridge and CampaignDB.road_first() == SessionDef.NEWCOMER


## M64.16: the cartridge's CONFIRM: the pieces in it are the answer (one, or a many fork's set).
func _on_cartridge(list: Array[int]) -> void:
	if flow_asks == null or not flow_asks.is_open() or list.is_empty():
		return
	var ok := flow_asks.answer_many(list) if flow_asks.fork.many else flow_asks.answer(list[0])
	if not ok:
		cartridge_pick.set(&"_done", false)   # the ask is held (a lesson): confirm again later


## M64.4: an ask whose cards wait for its question to be said (presentation; tools answer at their
## fixed tick whatever the row does).
var _row_waits: Fork
var _row_waits_since := 0
## M64.4: the longest the cards wait for their question (wall clock, as the speech queue's): a
## stuck queue never hides the answer.
const ROW_WAIT_MAX_MSEC := 12000


func _process(_delta: float) -> void:
	if _row_waits != null and (not _question_unsaid(_row_waits)
			or Time.get_ticks_msec() - _row_waits_since > ROW_WAIT_MAX_MSEC):
		_open_row(_row_waits)


## M64.3: the cabinet's HUD setup will show ask f (a live host's HUD pass).
func _hud_presents(f: Fork) -> bool:
	if host == null or not is_instance_valid(host):
		return false
	var r: Variant = host.get(&"rail")
	if r == null or not is_instance_valid(r) or not (r is CabinetFrame):
		return false
	var setup: Variant = (r as CabinetFrame).setup
	return setup != null and is_instance_valid(setup) and bool((setup as Node).call(&"presents", f))


## M64.3: the open ask's options as buttons in the chat (a pass's one CONFIRM drawn large).
func open_chat(f: Fork) -> void:
	if flow_asks == null or not flow_asks.is_open() or flow_asks.fork != f:
		return
	chat_ask.terminal = host.terminal if host != null and is_instance_valid(host) else null
	var labels: Array[String] = []
	for c in flow_asks.options:
		labels.append(chat_label(c))
	chat_ask.open(labels, f.confirm, _question_unsaid.bind(f))


## M64.3: ask f's question still waits to be said (in the runner's queue or the mascot's): the
## chat's buttons go under it, so they wait for it. Matched by its text (the runner may copy it).
func _question_unsaid(f: Fork) -> bool:
	if flow_asks == null or flow_asks.fork != f or mascot == null or not is_instance_valid(mascot):
		return false
	var q := flow_asks.question_of(f)
	var waiting: Array[Line] = mascot.pending_lines(0)
	if session_runner != null:
		waiting.append_array(session_runner._queue)
	return waiting.any(func(l: Line) -> bool: return l != null and l.text == q)


## M64.3: a chat button's word: the take's title (CONFIRM, IT'S PERFECT, BASE HUD).
static func chat_label(c: Change) -> String:
	if c == null:
		return ""
	return c.take.title if c.take != null and c.take.title != "" else c.title


## M62a: the change ids the chapter's asks will ship (its road, read before they are in the save).
func _shipped_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if flow_asks != null:
		for c in flow_asks.shipped_picks():
			out.append(c.id)
	return out


## M61: an ask is open (the cards are up): the chat's Enter waits, tools answer it.
func asking() -> bool:
	return (flow_asks != null and flow_asks.is_open()) or (count_ask != null and count_ask.is_open())


## M65a (PLAN 0.13.1 decision 7): the boss's help offer, as two buttons in the chat ("go again" /
## "go again, with help"); `on_pick(index)` gets the answer. The player roams meanwhile.
var count_ask: ChatAsk


func ask_count_help(labels: Array, on_pick: Callable) -> void:
	if count_ask == null:
		count_ask = ChatAsk.new()
		count_ask.name = "CountAsk"
		add_child(count_ask)
	for c in count_ask.confirmed.get_connections():
		count_ask.confirmed.disconnect(c.callable)
	count_ask.confirmed.connect(func(i: int) -> void:
		count_ask.close(i)
		on_pick.call(i))
	count_ask.terminal = host.terminal if host != null and is_instance_valid(host) else null
	var list: Array[String] = []
	list.assign(labels)
	count_ask.open(list)


func _on_ask_closed(f: Fork, c: Change) -> void:
	if choice_row != null:
		choice_row.close()
	if cartridge_pick != null:
		cartridge_pick.close()
	if chat_ask != null and chat_ask.is_open():
		chat_ask.close(chat_ask.labels.find(chat_label(c)))   # M64.3: the chat's row reads the answer
	elif host != null and not (f != null and f.confirm):   # M64.3: P2's card already said its layout
		# M63a: G2's genre card says the genre. M64.9: a many ask says every card picked.
		var said: Array[String] = []
		for p in (flow_asks.last_answer if f != null and f.many and not flow_asks.last_answer.is_empty() else [c]):
			said.append(flow_asks.title_of(p).to_lower())
		host.terminal.you_said(", ".join(said))
	# M64.8 (PLAN v10.4 0.15.3 item 4): IT'S PERFECT gets its answer in the chat at once, so the last
	# ask's question does not sit in the bubble until the show's first line. Speech only, a live host.
	if f != null and f.id == HudBeats.CHECK and c != null and c.take != null and c.take.id == &"perfect" \
			and host != null and is_instance_valid(host) and not host.tools and host.terminal != null:
		host.terminal.type_line(Line.make(HudBeats.PERFECT_LINE, &"happy"))
	if player != null and is_instance_valid(player) and player.get(&"input") is HumanInput:
		(player.get(&"input") as HumanInput).require_fresh_press()   # the confirm's click never fires


## M60b: the chapter is over with no debrief. The room empties as at a seamless beat (leftovers
## pop, HP refills) when the next chapter carries the player; a live host moves on at once.
func _flow_end(outcome: StringName) -> void:
	flow_over = true
	flow_outcome = DebriefScreen.outcome_name(outcome)
	if host != null and GameHost.carry_ok(RunState.session, CampaignDB.next_after(RunState.session,
			_shipped_ids()), flow_outcome):
		host.clear_field(self)
	if host != null and host.auto_way_on():
		# M61: B6's chapter ships the chat (S3's `chat = upgrade`, today's debrief beat): its rows
		# play out in the terminal first, then the next chapter swaps in (a reload at once would
		# open on the chat and skip them).
		if _patch_rows() and host.terminal.is_busy():
			host.terminal.idle.connect(func() -> void: flow_next(), CONNECT_ONE_SHOT)
			return
		flow_next()


## M64.5 (PLAN 0.10.1 rule 1: no stage card): the road's end is played in a live host, not shown
## as the cooking card: the save stands at the cooking finale and the game roams it
## (CampaignDB.roam_session). Tools, bots and tests keep the card (their host is a tool's).
static func roams_live(p_host: GameHost) -> bool:
	return p_host != null and is_instance_valid(p_host) and not p_host.tools and CampaignDB.cooking() != null


## M61: the chapter's patch rows in the chat (once): its version applied, the changelog of what
## it ships with its picks, and S3's chat upgrade. True when the upgrade was queued here.
func _patch_rows() -> bool:
	if _rows_said or host == null or RunState.session == null:
		return false
	_rows_said = true
	var s := RunState.session
	if flow_outcome == &"died" and s.goal != SessionDef.OVERRUN:
		return false
	var picks: Array[Change] = flow_asks.shipped_picks() if flow_asks != null else [] as Array[Change]
	host.terminal.cmd("patch apply %s" % CampaignDB.version_after(s).label(), "ok")
	host.terminal.notes(DebriefScreen.changelog(s, picks[0] if not picks.is_empty() else null, picks.slice(1)))
	if CampaignDB.ships_chat(s) and not host.terminal.is_chat():   # M64.9: S3, or the newcomer's look
		DebriefScreen.chat_upgrade(host.terminal)
		return true
	return false



## The session is over: its debrief is open, or (M60b) a flow chapter ended without one. Tools
## and bots wait on this.
func session_over() -> bool:
	return flow_over or (debrief != null and debrief.is_open())


## How the session ended, as the debrief names it (won / died / stopped), "" while it plays.
func session_outcome() -> StringName:
	if flow_over:
		return flow_outcome
	return debrief.outcome if debrief != null and debrief.is_open() else &""


## M60b (PLAN v10 0.10.3): a flow chapter's way on, with no debrief: one telemetry line, then
## the save moves on (the chapter done, its last beat saved, a patch line in the chat) or, after
## a death that is not its way on, counts the attempt; the next chapter (or the same one again)
## swaps in at once and does not hold. What the AI had not said yet carries over. A live host
## calls it from _flow_end; bots call it (as they choose a debrief's way on, with their seed);
## tools never do. run_seed: the next chapter's (-1 = random, as the debrief's next_seed).
func flow_next(run_seed := -1) -> void:
	var s := RunState.session
	if s == null or not flow_over or _flow_done:
		return
	_flow_done = true
	var retry := flow_outcome == &"died" and s.goal != SessionDef.OVERRUN
	var choice := &"retry" if retry else &"next"
	# M61: the picks of the chapter's live asks ship with it, as a debrief's did. M62a: each fork's
	# last pick, A3's like answers left out (FlowAsks.shipped_picks; B6's are all its picks).
	var picks: Array[Change] = flow_asks.shipped_picks() if flow_asks != null else [] as Array[Change]
	var pick: Change = picks[0] if not picks.is_empty() else null
	var more: Array[Change] = picks.slice(1)
	if is_live_game():
		var rec := CampaignDB.telemetry_record(s, genre.run_record(), flow_outcome, session_runner.hits,
				choice, BUILD, pick, reactions.fired_ids(), rule_book.landed, event_player.played_ids(),
				more, path_runner)
		if flow_asks != null and not flow_asks.asked.is_empty():
			rec["asks"] = flow_asks.asked.duplicate(true)   # M61 (additive): each ask, its pick, its wait
		Telemetry.append(_flow(rec, 0.0))
	if retry:
		CampaignDB.retry(s)
	else:
		_patch_rows()   # before complete(): the version is this chapter's
		CampaignDB.complete(s, pick, more)   # saves the chapter's last beat (M60b)
	if not is_live_game():
		return   # a test's copy: the save moved on, nothing reloads
	var leave := ""
	if SaveGame.in_replay() and not retry:
		leave = StartScreen.TITLE_SCENE
	elif CampaignDB.is_done() and not roams_live(host):   # M64.5: a live host roams the road's end
		leave = CookingScreen.after_campaign_scene()
	if host != null and leave == "":
		RunState.set_pause(GameHost.HANDOFF, true)   # the old arena stays frozen until the swap
	clear_start()
	if host != null and leave == "" and not retry:
		next_start = GameHost.capture_start(self, CampaignDB.current())
		next_tried = GameHost.capture_tried(self, CampaignDB.current())
		next_lead = camera.get_screen_center_position() - player.global_position \
				if next_start.is_finite() and camera != null else Vector2.ZERO
	if leave != "":
		_leave_to(leave)
		return
	carried_lines.clear()
	var next_s := CampaignDB.current()
	if next_s == null or not (next_s.flow or (next_s.is_cooking() and roams_live(host))):
		_reload(run_seed, FLOW_RESPAWN if retry else "")   # M61: only a flow chapter carries the
		return   # lines on; a session after the basics (S4 after B6's asks) opens on its own intro
	var waiting: Array[Line] = []
	if mascot != null:
		waiting.append_array(mascot.pending_lines())
	waiting.append_array(session_runner.queued_lines())
	for l in waiting:   # each line once (a capture saw one said twice after two carries)
		if not carried_lines.any(func(c: Line) -> bool: return c.text == l.text):
			carried_lines.append(l)
	_reload(run_seed, FLOW_RESPAWN if retry else "")


## M60b: the chat's row when a flow chapter starts again after a death (no session name).
const FLOW_RESPAWN := "respawn"


## The debrief's way on (PLAN v8 1.2): one telemetry line, then the save moves on (next,
## move_on) or counts the attempt (retry), and the next scene plays it. After the last
## session the title screen comes back (M43.2: the cooking screen, while one is cooking).
func _end_session(choice: StringName) -> void:
	var s := RunState.session
	if s == null or not debrief.is_open():
		return
	if is_live_game():
		Telemetry.append(_flow(CampaignDB.telemetry_record(s, genre.run_record(), debrief.outcome,
				session_runner.hits, choice, BUILD, debrief.picked, reactions.fired_ids(), rule_book.landed,
				event_player.played_ids(), debrief.more_picks(), path_runner), debrief.beat_real_s()))
	if choice == &"retry":
		CampaignDB.retry(s)
	else:
		if path_runner != null:
			path_runner.bank_packs()   # M50.6: unopened packs wait for the path's next session
		CampaignDB.complete(s, debrief.picked, debrief.more_picks())
	if not is_live_game():
		return   # a test's copy: the save moved on, nothing reloads
	var leave := ""
	if SaveGame.in_replay() and choice != &"retry":
		leave = StartScreen.TITLE_SCENE   # M47: the title ends the replay
	elif CampaignDB.is_done():
		leave = CookingScreen.after_campaign_scene()
	if host != null and leave == "":
		RunState.set_pause(GameHost.HANDOFF, true)   # M47.5a: the old arena stays frozen until the swap
	# M47.6c2 (design 2.7): Next / Move on into a Stage 1 session carries the player's spot
	# (the tool chain captures through the same GameHost.capture_start); a retry never does.
	clear_start()
	if host != null and leave == "" and choice != &"retry":
		next_start = GameHost.capture_start(self, CampaignDB.current())
		next_tried = GameHost.capture_tried(self, CampaignDB.current())   # M47.7b: the slide's way
		next_lead = camera.get_screen_center_position() - player.global_position 				if next_start.is_finite() and camera != null else Vector2.ZERO
	if host != null and choice == &"move_on":
		host.gate_next = true   # M47.7a: after a death the next session waits for play
	debrief.close()
	if leave != "":
		_leave_to(leave)
	else:
		_reload(debrief.next_seed, _restart_text(s) if choice == &"retry" else "")


## The session leaves the game for another scene (the title, the cooking screen): nothing
## stays paused behind it (M47.5a review: the handoff pause leaked to the title).
func _leave_to(path: String) -> void:
	RunState.clear_pauses()
	clear_start()   # M47.6c2: the title (or the cooking screen) starts cold
	if leave_hook.is_valid():
		leave_hook.call(path)
		return
	if path == QUIT_GAME:
		get_tree().quit()
		return
	get_tree().change_scene_to_file(path)


## M47.5b (PLAN v9.3 2.9, D16): a landed edit's row: its cmd_text, else "patch <title>".
## Quiet edits (no warning of their own) and an event's edits print nothing (the event's own
## row, if any, said what the AI typed); never a raw id.
func _on_edit_row(edit: RuleEdit) -> void:
	if host == null or rule_book == null or not rule_book.last_warned or rule_book.last_by == &"event":
		return
	host.terminal.cmd(edit_row_text(edit), "ok")


static func edit_row_text(edit: RuleEdit) -> String:
	return edit.cmd_text if edit.cmd_text != "" else "patch %s" % edit.title.to_lower()


## M50.7 (plan item 8): the live nerf's row, like a rule edit's: `$ hotfix minigun ... ok` in the
## terminal (the rail draws it as a hotfix slip carrying the patch note), and on the flat HUD
## (no rail) the note as a toast. Presentation only: no cue, no say, no RunState write.
## M64.7 (PLAN v10.3 0.15.1 item 6): the AI's pause that goes with an ignore-nudge's pointer (real time).
const NUDGE_PAUSE := &"nudge"
var ai_pointer: AiPointer


## M64.7: the world's pointer and merge word (made on first use; a live host only).
func _pointer() -> AiPointer:
	if ai_pointer != null and is_instance_valid(ai_pointer) and ai_pointer.is_inside_tree():
		return ai_pointer
	var w := world
	if w == null:
		return null
	ai_pointer = AiPointer.new()
	ai_pointer.name = "AiPointer"
	w.add_child(ai_pointer)
	return ai_pointer


## M64.7 (item 8): packs melted into gold or platinum mid-fight: no slow-mo, one word over the
## player (the dock's chips slide by themselves). Presentation only; tools and bots draw nothing.
func _on_pack_merged(tier: int) -> void:
	if host == null:
		return
	var p := _pointer()
	if p != null and is_instance_valid(player):
		p.word("PLATINUM" if tier == BoosterPack.PLAT else "GOLD",
				Palette.color(&"pack_plat") if tier == BoosterPack.PLAT else Palette.color(&"pack_gold"), player)


## M64.7 (item 6): the AI points at what the player left. A live host pauses the game for the
## pointer's time (real seconds) and draws it (the packs: the dock or the flat hand draws it). A tool
## host (run_hash --shell, the bots) never pauses: the paused frames would shift its per-second hash.
func _on_pointed(what: StringName, at: Vector2) -> void:
	if host == null or not is_instance_valid(host) or host.tools:
		return
	if at != Vector2.INF:
		var p := _pointer()
		if p != null:
			p.point(at, PathRunner.POINT_SECONDS)
	if RunState.is_paused_for(NUDGE_PAUSE):
		return
	RunState.set_pause(NUDGE_PAUSE, true)
	get_tree().create_timer(PathRunner.POINT_SECONDS, true, false, true).timeout.connect(
			func() -> void: RunState.set_pause(NUDGE_PAUSE, false))
	RunState.log_event(&"nudge_pause", {"at": String(what)})


func _on_nerf_row(text: String, weapon: StringName) -> void:
	var rail: Node = host.get(&"rail") if host != null else null
	if host != null:
		var row := nerf_row_text(weapon)
		if rail != null and is_instance_valid(rail) and bool(rail.get(&"on")):
			rail.call(&"mark_nerf", "$ " + row, text)
		host.terminal.cmd(row, "ok")
	if rail == null or not is_instance_valid(rail) or not bool(rail.get(&"on")):
		pick_panel.note(text)


## M50.7 review: where a pack's chosen card flies, in the game view's coordinates: the rail's HAND
## module when the rail shows (below the game column, so the card leaves the view toward it),
## else the flat hand widget's first card. null: the panel's default. Presentation only.
func pick_hand_target() -> Variant:
	var view := get_viewport().get_visible_rect().size
	var rail: Node = host.get(&"rail") if host != null else null
	if rail != null and is_instance_valid(rail) and bool(rail.get(&"on")):
		var mods: Node = rail.get(&"modules")
		var g: Rect2 = host.game_rect()
		if mods != null and mods.has_method(&"cell_rect") and g.size.x > 0.0 and g.size.y > 0.0:
			var cell: Rect2 = mods.call(&"cell_rect", &"path")
			if cell.size.x > 0.0:
				return (cell.get_center() - g.position) * view / g.size
	var w: Control = path_runner.widget() if path_runner != null else null
	if w != null and is_instance_valid(w) and w.is_visible_in_tree() and w.has_method(&"card_rect"):
		var r: Rect2 = w.call(&"card_rect", 0, view)
		return r.get_center()
	return null


static func nerf_row_text(weapon: StringName) -> String:
	return "hotfix %s" % String(weapon)


func _on_event_row(id: StringName) -> void:
	var ev := EventDB.get_event(id)
	if host != null and ev != null and ev.cmd_text != "":
		host.terminal.cmd(ev.cmd_text, "ok")


func _on_skin_row(target: StringName) -> void:
	if host != null and target != &"bug":
		host.terminal.cmd("skin reveal %s" % target, "ok")


## M62b (A5): a HUD piece landed: "$ hud install hp  ok" in the chat.
func _on_hud_row(piece: StringName) -> void:
	if host != null:
		host.terminal.cmd("hud install %s %s" % [HudStyle.style, piece], "ok")


## M47.5b (PLAN v9.3 2.8): a hosted live line says so and how long its beat took (real
## seconds from the debrief opening; 0 for the pause menu's lines). Same line, same moment.
## M47.6c1 (design 2.10, additive): and the play gate's wait, the lines typed at it that were
## not play (a count, never the text) and which chat the player had.
func _flow(rec: Dictionary, beat_s: float) -> Dictionary:
	if host != null:
		rec["flow"] = "always_on"
		rec["beat_real_s"] = beat_s
		rec["play_wait_s"] = host.play_wait_s
		rec["chat_typed"] = host.gate_typed
		rec["chat_style"] = String(CampaignDB.chat_style())
	return rec


## M47.6c1 (design 2.3): the script is done: the AI says the test is over (end_line, if any).
func _on_script_window() -> void:
	if session_runner == null or RunState.session == null:
		return
	var line := RunState.session.end_line_parsed()
	if line != null and line.passes(CampaignDB.line_context(RunState.session)):
		session_runner.say(line)


## M47.3 (PLAN 1.16): the pause menu's Restart session: the debrief's Retry from the middle
## of a session (one `menu_retry` telemetry line, one attempt), then a reload.
func menu_restart() -> void:
	clear_start()   # M47.6c2: a retry starts at player_start
	var s := RunState.session
	# M47.6a review: at a play gate nothing was played yet: no attempt, no telemetry line
	# (the new attempt gates again: GameHost.next_session carries only a play given).
	var at_gate := host != null and is_instance_valid(host) and host.held
	if s != null and not at_gate:
		_menu_telemetry(s, &"menu_retry")
		CampaignDB.retry(s)
	RunState.clear_pauses()
	if not is_live_game():
		return   # a test's copy: counted, nothing reloads
	if host != null:
		RunState.set_pause(GameHost.HANDOFF, true)
	_reload(-1, _restart_text(s) if s != null else "")


## M47.6c2: no carried start (the next run starts at the arena's player_start).
static func clear_start() -> void:
	next_start = NO_START
	next_lead = Vector2.ZERO
	next_tried = Vector2.ZERO


## M47.5a: the next scene plays `run_seed` (-1 = random): the host swaps the session in
## (hot-reload), or, unhosted, the scene reloads as before.
func _reload(run_seed: int, restart := "") -> void:
	next_seed = run_seed
	next_genre = RunState.genre
	if host != null:
		host.next_session(restart)
	else:
		get_tree().reload_current_scene()


## "restart s1_04_level (try 2)": the terminal's line for a new attempt.
static func _restart_text(s: SessionDef) -> String:
	return "restart %s (try %d)" % [s.id, CampaignDB.attempt(s.id)]


## M47.3: Quit to title (raw: quit to start). A session logs one `abandon` line; the save
## is untouched (Continue replays the session); the v6 loop logs nothing (its telemetry is
## per finished run). StartScreen's campaign build ends a replay as today.
func menu_quit() -> void:
	var s := RunState.session
	if s != null:
		_menu_telemetry(s, &"abandon")
	RunState.clear_pauses()
	if not is_live_game():
		return
	_leave_to(quit_target(s))


## M47.5b (PLAN v9.3 2.7, D11): before the front door a campaign session's Q quits the game
## (the boot goes straight back into the host, there is no start screen); from the door on,
## and in the v6 loop, Quit goes to the title / start screen as before.
static func quit_target(s: SessionDef) -> String:
	if s != null and not CampaignDB.front_door_open():
		return QUIT_GAME
	return StartScreen.TITLE_SCENE


func _menu_telemetry(s: SessionDef, choice: StringName) -> void:
	if not is_live_game() and not menu_telemetry_always:
		return
	Telemetry.append(_flow(CampaignDB.telemetry_record(s, genre.run_record(), &"quit",
			session_runner.hits if session_runner != null else 0, choice, BUILD, null,
			reactions.fired_ids() if reactions != null else ([] as Array[String]),
			rule_book.landed if rule_book != null else [],
			event_player.played_ids() if event_player != null else [], [], path_runner), 0.0))


## True when this scene is the game being played, not a copy instanced by a test.
## Only the live game writes telemetry and teaches the next run. M47.5a: or the session of
## the live always-on host (never a tool's or a test's host).
func is_live_game() -> bool:
	return is_inside_tree() and (get_tree().current_scene == self or (host != null and host.is_live()))


## The report's notes become what the AI knows at the start of the next run of this
## session, and one "notes" telemetry line. Skipping them is a signal too.
func save_notes() -> void:
	if _notes_saved or not genre.is_over() or not is_live_game() or RunState.session != null:
		return
	_notes_saved = true
	if SaveGame.is_live():
		# A live save keeps taste on disk: fold the ratings into it.
		var taste := Taste.from_save(SaveGame.state().taste)
		for id: StringName in report.ratings:
			var m := MutationDB.get_mutation(id)
			if m:
				taste.on_rating(m, report.ratings[id])
		SaveGame.set_taste(taste.to_save())
	else:
		Taste.carried = report.ratings.duplicate()
	Taste.last_run_rated = 1 if not report.ratings.is_empty() else 0
	var notes := {}
	for id: StringName in report.ratings:
		notes[String(id)] = report.ratings[id]
	Telemetry.append({"type": "notes", "session_id": Telemetry.session(),
			"run_index": genre.run_record().get("run_index", 0), "seed": RunState.run_seed,
			"rated": not notes.is_empty(), "notes": notes})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_notes()
