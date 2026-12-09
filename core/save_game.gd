class_name SaveGame
extends RefCounted
## The settings the run reads (reduce_flashing and Settings' keys), in memory. M100 (cleanup): the
## old game's campaign save (sessions, genres, shipped changes, taste, the look, replays) is gone
## (git tag pre-cleanup). The card run never wrote through here: CardProfile patches its keys into
## the save file and keeps every other key of that file as it is (an old save stays readable).
## Save schema stays 2; a file only ever gains keys.

const DEFAULT_PATH := "user://save/save.json"
const SCHEMA := 2

static var save_path := DEFAULT_PATH
static var persist := false       ## writes go to save_path (nothing turns it on in the card run)
static var data := {}             ## read through state(): filled on first use


## Back to a new state in memory, nothing written (tests and tools start here).
static func go_inert() -> void:
	persist = false
	save_path = DEFAULT_PATH
	data = new_state()


## The current state (a new one until something resets it).
static func state() -> Dictionary:
	if data.is_empty():
		data = new_state()
	return data


## A new save: the schema and the settings (CardProfile writes it when there is no file yet).
static func new_state() -> Dictionary:
	return {"schema": SCHEMA, "settings": {"reduce_flashing": false, "asked": false}}


## The "reduce flashing" setting (PLAN v8 1.9): half shake, no white screen flash, gentle flashes.
static func reduce_flashing() -> bool:
	return bool((state().settings as Dictionary).get("reduce_flashing", false))


static func setting(key: String) -> Variant:
	return (state().settings as Dictionary).get(key)


## A setting. Writes when persist.
static func set_setting(key: String, value: Variant) -> void:
	(state().settings as Dictionary)[key] = value
	write()


## Writes data to save_path atomically (a .tmp, then a rename). Only when persist.
static func write() -> Error:
	if not persist:
		return ERR_UNAVAILABLE
	var dir := save_path.get_base_dir()
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK and not DirAccess.dir_exists_absolute(dir):
		push_warning("Save: cannot create %s (%s)" % [dir, error_string(err)])
		return err
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Save: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return FileAccess.get_open_error()
	var stored := f.store_string(JSON.stringify(state(), "\t") + "\n")
	err = f.get_error()
	f.close()
	if not stored or err != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("Save: writing %s failed (%s); the save is unchanged" % [tmp, error_string(err)])
		return err if err != OK else ERR_FILE_CANT_WRITE
	err = DirAccess.rename_absolute(tmp, save_path)
	if err != OK:
		push_warning("Save: cannot replace %s (%s); the new state is in %s" % [save_path, error_string(err), tmp])
	return err
