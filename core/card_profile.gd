class_name CardProfile
extends RefCounted
## M86 (PLAN 0.18, the friends playtest): the only part of the save the card run writes. SaveGame
## stays inert for the run (`unlock_all` and the rest as before: going live would change how the
## old systems read the save); just two sparse settings keys go to disk, `tutorial_done` and
## `difficulty` (Settings.SPEC). Reading mirrors them into the inert state's settings block, so
## Settings.get_value / Difficulty.saved() see them as before.
##
## Writing is a patch, never a rewrite of what the run does not own: the file is read again at
## write time, only `settings.<key>` changes, every other key stays as it was (whole-number floats
## are written back as ints, as SaveGame writes them; its loader takes either), then .tmp + rename.
## A file that is not a schema-SaveGame.SCHEMA save (corrupt, older, newer) is never written.
## M120.3: one more sparse key, the top-level `card_discovered` ({"modules": [ids], "guns": [ids]},
## sorted Strings): every module slotted and gun held in any run or the tutorial, for the training
## ground's cable (CardTraining). Kept in memory while off (tests, tools), written when on.
## M118: `card_discovered` gains "combos" (every secret combo formed on the card, any run or the
## tutorial: the Patch Notes board's found ones), and two more top-level sparse keys:
## `combos_seen` (the found combos the board has shown: the rest wear its NEW flag) and
## `last_build` (the build that last booted this save: a returning player sees WHAT'S NEW once).
## M126: two more top-level sparse keys for the UPGRADES workshop (CardUpgrades): `card_bytes`
## (an int, the BYTES to spend) and `card_upgrades` ({id: level}, level 0 V0.1 .. 2 OC). A save
## without `card_bytes` whose tutorial is done starts with the tutorial's BYTES (it was played).
## M144: one more top-level sparse key, `card_records` ({mode: {bugs, bits, ship_s}}): the end card's
## BEST tags. A save without it loads with no records.
##   No file:            a brand-new save: the tutorial is due (tutorial_done false in memory, and
##                       written as false if a first write creates the file).
##   A file without it:  an existing save (the owner's own): the tutorial counts as done.
##
## Off (nothing read or written) for tests and tools (-s), `-- --inert-save`, `-- --autostart`,
## or when `live` is cleared. Tests turn it on with `force` and a scratch `path`; `force` with the
## real path is refused, so a test can never touch the owner's save.

const KEYS: Array[String] = ["tutorial_done", "difficulty", "recompile_taught",   ## M116.1: recompile_taught
	## M114: the SETTINGS board's keys (Settings.SPEC, sparse) and `reduce_flashing` (SaveGame's own).
	"vol_master", "vol_sfx", "vol_ui", "mute_unfocused", "window_mode", "window_scale", "vsync",
	"fps_cap", "shake", "reduce_flashing",
	"has_seen_intro",   ## M139: the hub's intro (absent: seen; false in a brand-new save)
	"vol_music", "vol_ambience",   ## M145.2: M140's MUSIC and AMBIENCE rows (were never saved)
	"pad_layout", "pad_dead", "pad_assist",   ## M145.2: M141's CONTROLLER page (were never saved)
	"first_run_done",   ## M146: the first run ended (absent: done; false in a brand-new save)
	"sysop_tips",   ## M146.1: SETTINGS > COMFORT > SYSOP TIPS
	## M146.1: the coach lines (CardCoach; absent: said; false in a brand-new or first-run save)
	"coach_chip", "coach_link_ready", "coach_link", "coach_swap", "coach_armory", "coach_core",
	"coach_combo", "coach_death", "coach_hub",
	"coach_tab"]   ## Polish 2026-12-16: the LINKS button's badge (the chart never opened)

static var live := true                       ## a tool clears it (as StartScreen.save_live)
static var force := false                     ## tests: on, even under -s (never on the real path)
static var path := SaveGame.DEFAULT_PATH
static var loaded := false                    ## load_profile ran in this process
static var existed := false                   ## a file was there when it was read
static var writable := false                  ## the file (or its absence) may be written
static var writes := 0                        ## files written (tests)
const DISCOVERED := "card_discovered"         ## M120.3: the save's key
static var discovered := {"modules": [], "guns": [], "combos": []}   ## M120.3: sorted id Strings (M118: combo names)
const COMBOS_SEEN := "combos_seen"            ## M118: the save's key
const LAST_BUILD := "last_build"              ## M118: the save's key
static var combos_seen: Array[String] = []    ## M118: sorted combo names the board has shown
static var last_build := ""                   ## M118: the build that last booted this save ("" none)
const BYTES := "card_bytes"                   ## M126: the save's key
const UPGRADES := "card_upgrades"             ## M126: the save's key
static var bytes := 0                         ## M126: BYTES to spend in the workshop
static var upgrades := {}                     ## M126: upgrade id -> level (0 V0.1 .. 2 OC), installed ones only
static var bytes_earned := 0                  ## M126: BYTES earned in this process (tests, the end screen)
const WORKSHOP_SEEN := "card_workshop_seen"   ## M126.2: the save's key
static var workshop_seen := false             ## M126.2: the UPGRADES workshop was opened once (the runs unlock)
static var free_on := false                   ## M126.2: CardUpgrades.FREE count as installed (a real boot's profile)
const RECORDS := "card_records"               ## M144: the save's key
const RECORD_KEYS: Array[String] = ["bugs", "bits", "ship_s"]   ## M144: most bugs, most bits, fastest V1.0 (seconds)
static var records := {}                      ## M144: run mode ("run" RUN 1-7, "quick" RUN 1-4) -> {RECORD_KEYS: int}


## True when the profile reads and writes the disk.
static func on() -> bool:
	if force:
		return path != SaveGame.DEFAULT_PATH
	if not live:
		return false
	for a: String in OS.get_cmdline_args():
		if a == "-s" or a == "--script":
			return false
	var user := OS.get_cmdline_user_args()
	return not "--inert-save" in user and not "--autostart" in user


## Reads its keys (once a process is enough; tests call it again). Off: nothing changes.
static func load_profile() -> void:
	loaded = true
	existed = false
	writable = false
	combos_seen = []
	last_build = ""
	bytes = 0
	upgrades = {}
	workshop_seen = false
	records = {}
	free_on = on() and not force   # M126.2: a real boot only (never a test's scratch profile, never a tool)
	if not on():
		return
	if not FileAccess.file_exists(path):
		writable = true
		_mirror("tutorial_done", false)   # a brand-new save: the tutorial is due
		_mirror("has_seen_intro", false)   # M139: and the intro plays
		_mirror("first_run_done", false)   # M146: and the hub stays locked until a first run ends
		_coach_due()   # M146.1: and SYSOP's coach lines are to come
		return
	existed = true
	var raw: Variant = _read()
	if not raw is Dictionary or _schema_of(raw) != SaveGame.SCHEMA:
		return   # not ours to touch (the old game's loader handles such files); counts as an existing save
	writable = true
	_read_discovered((raw as Dictionary).get(DISCOVERED))
	_read_seen((raw as Dictionary).get(COMBOS_SEEN))
	var lb: Variant = (raw as Dictionary).get(LAST_BUILD)
	last_build = String(lb) if lb is String else ""
	var s: Variant = (raw as Dictionary).get("settings")
	if s is Dictionary:
		for key in KEYS:
			if (s as Dictionary).has(key) and valid(key, s[key]):
				_mirror(key, _coerce(key, s[key]))
		# M146: a save made new on M139-M145 that has not finished its tutorial yet has
		# `tutorial_done: false` written and no `first_run_done`: it is a first run still to come.
		var td: Variant = (s as Dictionary).get("tutorial_done")
		if td is bool and not td and not (s as Dictionary).has("first_run_done"):
			_mirror("first_run_done", false)
		# M146.1: a save whose first run is still to come has its coach lines due (each one absent
		# from the file: an existing save, the owner's, reads them as said).
		if first_run_due():
			for key: String in coach_keys():
				if not (s as Dictionary).has(key):
					_mirror(key, false)
	_read_upgrades(raw as Dictionary)
	_read_records((raw as Dictionary).get(RECORDS))


## The tutorial is due: a brand-new save, or one that says so (false written into a new file).
static func tutorial_due() -> bool:
	return not bool(Settings.get_value("tutorial_done"))


## The tutorial ended or was skipped. M146: `first_run_done` is written with it, so a half-way
## M139-M145 save (its key absent, false only in memory) stays locked after a relaunch.
static func mark_tutorial_done() -> bool:
	return store_many({"tutorial_done": true, "first_run_done": not first_run_due()})


## M146: the save's first run has not ended yet (a brand-new save, or one that says so).
static func first_run_due() -> bool:
	return not bool(Settings.get_value("first_run_done"))


## M146: a first run ended (death, clean, win, or the pause menu's quit after the corridor).
## M146.1: the coach lines are written with it as they stand (false: still due), so a relaunch
## keeps the ones not said yet (absent would read as said).
static func mark_first_run_done() -> bool:
	if not first_run_due():
		return false
	var values := {"first_run_done": true}
	for key: String in coach_keys():
		values[key] = bool(Settings.get_value(key))
	return store_many(values)


## M146.1: the coach lines' keys (CardCoach.IDS), in order.
static func coach_keys() -> Array[String]:
	var out: Array[String] = []
	for key: String in KEYS:
		if key.begins_with("coach_"):
			out.append(key)
	return out


## M146.1: every coach line due (in memory; a brand-new save writes them with its first file).
static func _coach_due() -> void:
	for key: String in coach_keys():
		_mirror(key, false)


## M146: the hub's UPGRADES, CODEX, RUN 1-7 and DEBUG ROOM wait: the tutorial corridor or the first
## run is still to come (a save left half-way stays locked).
static func hub_locked() -> bool:
	return tutorial_due() or first_run_due()


## M139: the hub's intro is due: a brand-new save (false written into a new file) until it ends.
static func intro_due() -> bool:
	return not bool(Settings.get_value("has_seen_intro"))


## M139: the intro ended or was skipped.
static func mark_intro_seen() -> bool:
	if not intro_due():
		return false
	return store("has_seen_intro", true)


## A brand-new file's contents: the schema, and the keys that say a new player is new.
static func _fresh() -> Dictionary:
	var raw := SaveGame.new_state()
	(raw.settings as Dictionary)["tutorial_done"] = not tutorial_due()
	(raw.settings as Dictionary)["has_seen_intro"] = not intro_due()   # M139
	(raw.settings as Dictionary)["first_run_done"] = not first_run_due()   # M146
	for key: String in coach_keys():   # M146.1: the coach lines as they stand
		(raw.settings as Dictionary)[key] = bool(Settings.get_value(key))
	return raw


## Keeps `key` in memory and, when on and writable, patches it into the file. True when written.
static func store(key: String, value: Variant) -> bool:
	return store_many({key: value})


## M114: keeps every key of `values` in memory and patches them all into the file in one write
## (the SETTINGS board on close). An unknown key or a bad value is dropped (with a warning); the
## rest are kept (M145.2: one key missing from KEYS once threw away a whole visit's changes).
static func store_many(values_in: Dictionary) -> bool:
	var values := {}
	for key: String in values_in:
		if key in KEYS and valid(key, values_in[key]):
			values[key] = values_in[key]
		else:
			push_warning("Profile: %s is not a profile setting (or a bad value); not kept" % key)
	if values.is_empty():
		return false
	for key: String in values:
		_mirror(key, _coerce(key, values[key]))
	if not on() or not writable:
		return false
	var raw: Dictionary
	if FileAccess.file_exists(path):
		var read: Variant = _read()
		if not read is Dictionary or _schema_of(read) != SaveGame.SCHEMA:
			writable = false
			return false
		raw = read
	else:
		raw = _fresh()
	var settings: Variant = raw.get("settings")
	if not settings is Dictionary:
		settings = {}
	for key: String in values:
		(settings as Dictionary)[key] = _coerce(key, values[key])
	raw["settings"] = settings
	if _write(_ints(raw)) != OK:
		return false
	writes += 1
	return true


## M120.3: `id` of `kind` ("modules" or "guns") was owned: remembered (and written when on). True
## when it was new.
static func discover(kind: String, id: String) -> bool:
	if id == "" or not discovered.has(kind):
		return false
	var list: Array = discovered[kind]
	if id in list:
		return false
	list.append(id)
	list.sort()
	if on() and writable:
		_patch_discovered()
	return true


## M120.3: what was discovered of `kind`, sorted (a copy).
static func found(kind: String) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in discovered.get(kind, []):
		out.append(String(id))
	return out


## M120.3: forget it all (tests).
static func clear_discovered() -> void:
	discovered = {"modules": [], "guns": [], "combos": []}
	combos_seen = []
	last_build = ""


# --- M126: BYTES and the permanent upgrades ---------------------------------------------------------

## The level of upgrade `id` (-1: not installed).
static func upgrade_level(id: String) -> int:
	var lv := int(upgrades.get(id, -1))
	return maxi(lv, 0) if free_on and id in CardUpgrades.FREE else lv


## `n` BYTES earned (kept in memory, written when on). True when written.
static func earn(n: int) -> bool:
	if n <= 0:
		return false
	bytes += n
	bytes_earned += n
	if on() and writable:
		return _patch_top(BYTES, bytes)
	return false


## Upgrade `id` goes to `lv` for `cost` BYTES (one write for both keys when on). False when short.
static func install(id: String, lv: int, cost: int) -> bool:
	if cost > bytes or lv < 0:
		return false
	bytes -= cost
	upgrades[id] = lv
	if on() and writable:
		_patch_many({BYTES: bytes, UPGRADES: upgrades.duplicate()})
	return true


## Forget BYTES and upgrades (tests).
static func clear_upgrades() -> void:
	bytes = 0
	upgrades = {}
	bytes_earned = 0
	workshop_seen = false
	free_on = false


## M126.2: the workshop was opened: the RUN drives unlock (written when on). True when it changed.
static func mark_workshop_seen() -> bool:
	if workshop_seen:
		return false
	workshop_seen = true
	if on() and writable:
		_patch_top(WORKSHOP_SEEN, true)
	return true


static func _read_upgrades(raw: Dictionary) -> void:
	bytes = 0
	upgrades = {}
	var b: Variant = raw.get(BYTES)
	if b is int or b is float:
		bytes = maxi(0, int(b))
	elif not tutorial_due():
		bytes = CardUpgrades.BYTES_TUTORIAL   # M126: an older save played its tutorial already
	var u: Variant = raw.get(UPGRADES)
	if u is Dictionary:
		for id: Variant in u:
			var lv: Variant = (u as Dictionary)[id]
			if id is String and CardUpgrades.DEFS.has(id) and (lv is int or lv is float):
				upgrades[id] = clampi(int(lv), 0, CardUpgrades.steps(id) - 1)
	workshop_seen = raw.get(WORKSHOP_SEEN) == true


# --- M144: the run-end card's records -----------------------------------------------------------------

## M144: a run of `mode` ended with `bugs` kills and `bits` found (`ship_s`: its V1.0 time in seconds,
## -1 when it did not ship). The records it set are kept (and written when on, one patch of the top
## key `card_records`). Returns the RECORD_KEYS it BEAT: an existing record only (the very first one
## of a mode is set, not beaten).
static func record_run(mode: String, bugs: int, bits: int, ship_s := -1) -> Array[String]:
	var old: Dictionary = records.get(mode, {})
	var now := old.duplicate()
	var beat: Array[String] = []
	for key: String in ["bugs", "bits"]:
		var v := bugs if key == "bugs" else bits
		if not old.has(key) or v > int(old[key]):
			now[key] = v
			if old.has(key):
				beat.append(key)
	if ship_s >= 0 and (not old.has("ship_s") or ship_s < int(old["ship_s"])):
		now["ship_s"] = ship_s
		if old.has("ship_s"):
			beat.append("ship_s")
	if now != old:
		records[mode] = now
		if on() and writable:
			_patch_top(RECORDS, records.duplicate(true))
	return beat


## Forget the records (tests).
static func clear_records() -> void:
	records = {}


static func _read_records(v: Variant) -> void:
	records = {}
	if not v is Dictionary:
		return
	for mode: Variant in v:
		var r: Variant = (v as Dictionary)[mode]
		if not (mode is String and r is Dictionary):
			continue
		var keep := {}
		for key: String in RECORD_KEYS:
			var x: Variant = (r as Dictionary).get(key)
			if (x is int or x is float) and int(x) >= 0:
				keep[key] = int(x)
		if not keep.is_empty():
			records[mode] = keep


# --- M118: the Patch Notes board and WHAT'S NEW ------------------------------------------------------

## The found combos the board has not shown yet (its NEW flags), sorted.
static func fresh_combos() -> Array[String]:
	var out: Array[String] = []
	for n: String in found("combos"):
		if not n in combos_seen:
			out.append(n)
	return out


## The board was seen: every found combo loses its NEW flag (written when on). True when it changed.
static func mark_combos_seen() -> bool:
	var now := found("combos")
	if now == combos_seen:
		return false
	combos_seen = now
	if on() and writable:
		_patch_top(COMBOS_SEEN, combos_seen.duplicate())
	return true


## A returning player on a new build: a save that was there at boot, booted last by another build
## (or by none: a Playtest 1 save). A brand-new save is never returning.
static func returning(build: String) -> bool:
	return existed and last_build != build


## This boot's build is remembered (written when on; a brand-new save's file is made by it). True
## when it changed.
static func mark_build(build: String) -> bool:
	if last_build == build:
		return false
	last_build = build
	if on() and writable:
		_patch_top(LAST_BUILD, build)
	return true


static func _read_seen(v: Variant) -> void:
	combos_seen = []
	if v is Array:
		for n: Variant in v:
			if n is String and not n in combos_seen:
				combos_seen.append(n)
	combos_seen.sort()


static func _read_discovered(v: Variant) -> void:
	clear_discovered()
	if not v is Dictionary:
		return
	for kind: String in discovered:
		var list: Variant = (v as Dictionary).get(kind)
		if list is Array:
			for id: Variant in list:
				if id is String and not id in discovered[kind]:
					(discovered[kind] as Array).append(id)
		(discovered[kind] as Array).sort()


static func _patch_discovered() -> bool:
	return _patch_top(DISCOVERED, discovered.duplicate(true))


## M118: one top-level key patched into the file (the rest kept as it was).
static func _patch_top(key: String, value: Variant) -> bool:
	return _patch_many({key: value})


## M126: top-level keys patched into the file in one write (the rest kept as it was).
static func _patch_many(values: Dictionary) -> bool:
	var raw: Dictionary
	if FileAccess.file_exists(path):
		var read: Variant = _read()
		if not read is Dictionary or _schema_of(read) != SaveGame.SCHEMA:
			writable = false
			return false
		raw = read
	else:
		raw = _fresh()
	for key: String in values:
		raw[key] = values[key]
	if _write(_ints(raw)) != OK:
		return false
	writes += 1
	return true


static func _mirror(key: String, value: Variant) -> void:
	(SaveGame.state().settings as Dictionary)[key] = value


## A valid value for one of KEYS (`reduce_flashing` is SaveGame's strict bool, not in Settings.SPEC).
static func valid(key: String, v: Variant) -> bool:
	if key == "reduce_flashing":
		return v is bool
	return Settings.valid(key, v)


static func _coerce(key: String, v: Variant) -> Variant:
	if key == "reduce_flashing":
		return bool(v)
	match int(Settings.SPEC[key][0]):
		TYPE_BOOL:
			return bool(v)
		TYPE_FLOAT:
			return float(v)
	return int(v)


static func _read() -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null   # JSON.parse, not parse_string: a bad file logs no ERROR: line
	return json.data


static func _schema_of(d: Dictionary) -> int:
	var s: Variant = d.get("schema", SaveGame.SCHEMA)
	return int(s) if (s is int or s is float) else -1


## JSON reads every number as a float: whole ones go back as ints (SaveGame writes them so).
static func _ints(v: Variant) -> Variant:
	if v is float and float(v) == floorf(float(v)) and absf(float(v)) < 1e15:
		return int(v)
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _ints(v[k])
		return out
	if v is Array:
		var out2 := []
		for x: Variant in v:
			out2.append(_ints(x))
		return out2
	return v


## Atomic: a .tmp, then a rename (SaveGame.write's way). A failed write leaves the file as it was.
static func _write(d: Variant) -> Error:
	var dir := path.get_base_dir()
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK and not DirAccess.dir_exists_absolute(dir):
		push_warning("Profile: cannot create %s (%s)" % [dir, error_string(err)])
		return err
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Profile: cannot write %s" % tmp)
		return FileAccess.get_open_error()
	var stored := f.store_string(JSON.stringify(d, "\t") + "\n")
	err = f.get_error()
	f.close()
	if not stored or err != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("Profile: writing %s failed; the save is unchanged" % tmp)
		return err if err != OK else ERR_FILE_CANT_WRITE
	err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_warning("Profile: cannot replace %s (%s)" % [path, error_string(err)])
	return err
