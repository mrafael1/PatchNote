class_name Telemetry
extends RefCounted
## Playtest telemetry: the card run's log (CardRunLog), one JSON line per run, appended to a file.
## Nothing in the game reads it back. M100 (cleanup): the old game's run, session and campaign lines
## (runs.jsonl's schemas 3 and 4) are gone (git tag pre-cleanup).

## The old game's log; tests still point it at scratch files (nothing writes it now).
const DEFAULT_PATH := "user://playtest/runs.jsonl"
## M87 (PLAN 0.18, the friends playtest): the card run's own log, one "card_run" line per run
## (CardRunLog). Only gains fields.
const CARD_SCHEMA := 1
const CARD_PATH := "user://playtest/card_runs.jsonl"

static var log_path := DEFAULT_PATH
## M87: where card-run lines go (tests point it at a scratch file).
static var card_log_path := CARD_PATH
## One id per process; runs in the same session share it.
static var session_id := ""


static func session() -> String:
	if session_id == "":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		session_id = "%08x%08x" % [rng.randi(), int(Time.get_unix_time_from_system()) & 0xffffffff]
	return session_id


## Appends one line. Returns OK or the error.
static func append(record: Dictionary, file_path := "") -> Error:
	if file_path == "":
		file_path = log_path
	var dir := file_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			push_warning("telemetry: cannot create %s (%s)" % [dir, error_string(made)])
			return made
	var f := FileAccess.open(file_path, FileAccess.READ_WRITE if FileAccess.file_exists(file_path) else FileAccess.WRITE)
	if f == null:
		var err := FileAccess.get_open_error()
		push_warning("telemetry: cannot open %s (%s)" % [file_path, error_string(err)])
		return err
	f.seek_end()
	f.store_line(JSON.stringify(record))
	f.close()
	return OK


## StringName keys and odd number types become plain JSON-friendly values.
static func _plain(d: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in d:
		var v: Variant = d[key]
		out[String(key)] = snappedf(v, 0.01) if v is float else v
	return out
