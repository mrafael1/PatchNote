class_name CardRunLog
extends RefCounted
## M87 (PLAN 0.18, the friends playtest): the card run's log, a file a friend can send back. One JSON
## line per run (`kind` "card_run", Telemetry.CARD_SCHEMA, which only gains fields) appended to
## Telemetry.card_log_path (user://playtest/card_runs.jsonl; never runs.jsonl). The line is built when
## the run ends (a death, the v1.0 win, a clean stage end) and written once the end-of-run feedback is
## sent or skipped, with the answers inside; a run whose window is closed mid-run, or with the
## feedback still up, is written as it stands (outcome "quit", or feedback "none"). No network: the
## start screen's OPEN LOG FOLDER opens the folder so the file can be sent by hand.
## Draws no RNG (the run id is Telemetry's session id and a counter).
##
## Off (nothing written) for tests and tools (-s), `-- --inert-save`, `-- --autostart`, the tutorial
## (M146: its corridor rooms; a first run is logged from BOOT SECTOR on, its `tutorial_rooms` the
## corridor's), or when `live` is cleared. Tests turn it on with `force` and a scratch Telemetry.card_log_path;
## `force` with the real path is refused, so a test can never write the friends' log.

static var live := true                ## a tool clears it
static var force := false              ## tests: on, even under -s (never on the real path)
static var opener := Callable()        ## tests and tools: called with the folder instead of OS.shell_open
static var tutorial_result := ""       ## "done" / "skipped": how this process's tutorial ended ("" none)
static var tutorial_rooms := 0         ## M119: the rooms (of CardTutorial.ROOMS) this process's tutorial reached
static var whats_new := ""             ## M119: WHAT'S NEW this process: "auto" (a returning player), "opened" (a click), "" none
static var lines := 0                  ## lines written this process (tests)
static var _runs := 0


## True when lines go to the disk.
static func on() -> bool:
	if force:
		return Telemetry.card_log_path != Telemetry.CARD_PATH
	if not live:
		return false
	for a: String in OS.get_cmdline_args():
		if a == "-s" or a == "--script":
			return false
	var user := OS.get_cmdline_user_args()
	return not "--inert-save" in user and not "--autostart" in user


## A new run id: this process's session id and the run's count in it.
static func next_id() -> String:
	_runs += 1
	return "%s-%d" % [Telemetry.session(), _runs]


## The tutorial line for a run: how this process's tutorial ended ("done" / "skipped"), else
## "earlier" (done in an earlier process, or an existing save) or "due" (not played yet).
static func tutorial_state() -> String:
	if tutorial_result != "":
		return tutorial_result
	return "due" if CardProfile.tutorial_due() else "earlier"


## The line for `game`'s run ending as `outcome` ("win": v1.0 shipped; "clean": a stage end without
## it; "death"; "quit": the window closed mid-run). The feedback fields are filled by finish().
static func record(game: CardGame, outcome: String) -> Dictionary:
	var mods: Array = []
	var states: Array[int] = game.card.states() if game.card != null else []
	if game.card != null:
		for i in game.card.size():
			var m := game.card.at(i)
			if m != null:
				mods.append({"bay": i, "id": m.id, "state": CardModule.STATE_NAMES[clampi(m.state, 0, 2)]})
	var formed: Array[String] = []
	for n: Variant in game.combos_said:
		formed.append(String(n))
	formed.sort()
	var held: Array[String] = []
	if game.card != null:
		for f: Array in game.card.combos():
			if not String(f[0]) in held:
				held.append(String(f[0]))
		for n: String in CardCombos.formed(game.card.ids()):   # M89: the card-wide pairs too
			if not n in held:
				held.append(n)
	held.sort()
	var r: StageRoom = game.room() if game.stage != null and not game.terminal.is_open else null
	var in_boss := r != null and r.kind == StageRoom.BOSS
	return {
		"kind": "card_run",
		"schema": Telemetry.CARD_SCHEMA,
		"run_id": next_id(),
		"build": CardGame.BUILD,
		"date": Time.get_datetime_string_from_system(false, true),
		"unix": int(Time.get_unix_time_from_system()),
		"seed": game.run_seed,
		"difficulty": Difficulty.name_of(RunState.difficulty),
		"tutorial": tutorial_state(),
		"outcome": outcome,
		"stage": CardGame.shown_stage(game.stage_no),
		"run_stages": CardGame.shown_stage(game.last_stage()),   # M120.1: 7, or 4 on the hub's RUN 1-4
		"stage_name": KitStage.boss_title(game.stage_no) if game.stage_no > 0 else "KEY STAGE",
		"room": "armory" if game.terminal.is_open else (r.kind if r != null else ""),
		"killed_by": game.last_hit if outcome == "death" else "",
		"boss_fight": in_boss and outcome == "death",
		"rooms_cleared": game.rooms_cleared,
		"rooms_entered": game.rooms_entered,
		"kills": game.kills,
		"seconds": game.play_msec / 1000,
		"modules": mods,
		"states": states.filter(func(st: int) -> bool: return st >= 0),
		"combos_formed": formed,
		"combos_end": held,
		"bits": game.bits,
		"bits_found": game.bits_found,
		"upgrades": game.upgrades,
		"upgrade_log": game.upgrade_log.duplicate(),
		"swaps": game.swaps,
		# M119 (PLAN 0.19.1): Playtest 2.0's measures
		"recompiles": game.recompiles,
		"stages_log": game.stage_times(),
		"snaps": game.snaps,
		"tutorial_rooms": tutorial_rooms,
		"coach": game.coach.said.duplicate() if game.coach != null else [],   # M146.1: the coach lines said in this run (PLAN 0.21.6)
		"whats_new": whats_new if whats_new != "" else "none",
		"feedback": null,
		"feedback_state": "none",
	}


## M88 (owner 2026-12-06): the start screen's FEEDBACK button: its answers as their own line (`kind`
## "card_feedback"; the run lines keep feedback "none" since the panel left the end of a run).
static func feedback_line(answers: Dictionary) -> Dictionary:
	return {
		"kind": "card_feedback",
		"schema": Telemetry.CARD_SCHEMA,
		"build": CardGame.BUILD,
		"date": Time.get_datetime_string_from_system(false, true),
		"unix": int(Time.get_unix_time_from_system()),
		"session": Telemetry.session(),
		"runs_before": _runs,
		"difficulty": Difficulty.name_of(RunState.difficulty),
		"tutorial": tutorial_state(),
		"tutorial_rooms": tutorial_rooms,   # M119
		"whats_new": whats_new if whats_new != "" else "none",
		"feedback": answers,
	}


## M119: a tutorial's end as its own line (`kind` "card_tutorial"): `result` "done", "skipped" or "quit"
## (the window closed or the player left mid-way), the rooms it reached of CardTutorial.ROOMS, its
## seconds, and whether it was the save's first (a replay from the hub is not).
static func tutorial_line(result: String, rooms: int, seconds: int, first: bool) -> Dictionary:
	return {
		"kind": "card_tutorial",
		"schema": Telemetry.CARD_SCHEMA,
		"build": CardGame.BUILD,
		"date": Time.get_datetime_string_from_system(false, true),
		"unix": int(Time.get_unix_time_from_system()),
		"session": Telemetry.session(),
		"result": result,
		"rooms": rooms,
		"rooms_total": CardTutorial.ROOMS,
		"seconds": seconds,
		"first": first,
	}


## `rec` with the feedback (`answers` from FeedbackPanel; `state` "sent", "skipped" or "none"), written.
static func finish(rec: Dictionary, answers: Variant, state: String) -> Error:
	rec["feedback"] = answers if state == "sent" else null
	rec["feedback_state"] = state
	return write(rec)


## Appends `rec` as one line (off: nothing, ERR_UNAVAILABLE).
static func write(rec: Dictionary) -> Error:
	if not on():
		return ERR_UNAVAILABLE
	var err := Telemetry.append(rec, Telemetry.card_log_path)
	if err == OK:
		lines += 1
	return err


## The log's folder (user://playtest) made if missing and opened in the system's file browser
## (OS.shell_open; `opener` instead in tests and tools; never under -s without one). Returns its
## absolute path.
static func open_folder() -> String:
	var dir := Telemetry.card_log_path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var abs := ProjectSettings.globalize_path(dir)
	if opener.is_valid():
		opener.call(abs)
	elif not CardGame.tool_run():
		OS.shell_open(abs)
	return abs
