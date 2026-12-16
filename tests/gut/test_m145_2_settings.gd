extends GutTest
## M145.2: the SETTINGS board's MUSIC / AMBIENCE and the CONTROLLER page's keys are kept by
## CardProfile (they were missing from KEYS, so store_many refused the whole batch and a visit that
## touched MUSIC lost every other change too). Every disk test uses a scratch path.

const TEST_DIR := "user://m145_2_settings_check"
const TEST_SAVE := "user://m145_2_settings_check/save.json"


func before_each() -> void:
	SaveGame.go_inert()
	Settings.apply()
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_wipe()
	CardProfile.force = true
	CardProfile.path = TEST_SAVE
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema": SaveGame.SCHEMA, "settings": {"reduce_flashing": false}}))
	f.close()
	CardProfile.load_profile()


func after_each() -> void:
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	_wipe()
	SaveGame.go_inert()
	Settings.apply()


func _wipe() -> void:
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _read_save() -> Dictionary:
	var j := JSON.new()
	assert_eq(j.parse(FileAccess.get_file_as_string(TEST_SAVE)), OK)
	return j.data


func test_every_settings_board_key_is_a_profile_key() -> void:
	for key in SettingsBoard.keys():
		assert_true(key in CardProfile.KEYS, "%s is kept in the save" % key)
	for key: String in ["pad_layout", "pad_dead", "pad_assist"]:
		assert_true(key in CardProfile.KEYS, "%s (the CONTROLLER page) is kept in the save" % key)


func test_music_and_the_rest_of_the_visit_are_written_and_read_back() -> void:
	# The SETTINGS board's close: every touched key in one store_many (CardGame.close_settings).
	assert_true(CardProfile.store_many({"vol_music": 0.4, "vol_ambience": 0.2, "vol_master": 0.7, "window_mode": 0}))
	var d := _read_save()
	assert_almost_eq(float(d.settings.vol_music), 0.4, 0.0001)
	assert_almost_eq(float(d.settings.vol_ambience), 0.2, 0.0001)
	assert_almost_eq(float(d.settings.vol_master), 0.7, 0.0001, "MASTER is not lost with MUSIC")
	assert_eq(int(d.settings.window_mode), 0)
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_almost_eq(float(Settings.get_value("vol_music")), 0.4, 0.0001, "music back from the file")
	assert_almost_eq(float(Settings.get_value("vol_ambience")), 0.2, 0.0001, "ambience back from the file")
	assert_almost_eq(float(Settings.get_value("vol_master")), 0.7, 0.0001)


func test_the_controller_page_is_written_and_read_back() -> void:
	# CardGame.close_controls: the touched pad keys in one store_many.
	assert_true(CardProfile.store_many({"pad_layout": 2, "pad_dead": 0, "pad_assist": 0}))
	var d := _read_save()
	assert_eq(int(d.settings.pad_layout), 2)
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_eq(int(Settings.get_value("pad_layout")), 2, "NINTENDO survives a relaunch")
	assert_eq(int(Settings.get_value("pad_dead")), 0)
	assert_eq(int(Settings.get_value("pad_assist")), 0)


func test_one_bad_key_does_not_drop_the_rest_of_the_batch() -> void:
	assert_true(CardProfile.store_many({"vol_master": 0.3, "not_a_setting": 1, "vsync": 5}))
	var d := _read_save()
	assert_almost_eq(float(d.settings.vol_master), 0.3, 0.0001, "the good key is kept")
	assert_false(d.settings.has("not_a_setting"), "an unknown key is never written")
	assert_false(d.settings.has("vsync"), "a bad value is never written")
	assert_false(CardProfile.store_many({"not_a_setting": 1}), "nothing good: nothing written")
