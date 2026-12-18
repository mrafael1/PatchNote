extends GutTest
## M100 (cleanup): the hard invariants of AGENTS.md 4, gathered from the old game's test files
## (test_playtest_build, test_big_slot, test_pixel_skin, deleted with it): seeded randomness only,
## one writer of Engine.time_scale, looks kept out of gameplay, no image files.


## Same seed, same run: gameplay draws only from RunState's seeded generators. Presentation
## (camera shake) and the telemetry session id are exempt.
func test_gameplay_has_no_unseeded_randomness() -> void:
	const EXEMPT := ["res://systems/camera_rig.gd", "res://systems/transition.gd",
			"res://core/run_state.gd", "res://systems/telemetry.gd"]
	var regex := RegEx.create_from_string(
			r"get_instance_id\(|(?<![\w.])(randf|randi|randf_range|randi_range|randfn|randomize)\(|\.(pick_random|shuffle)\(")
	var offenders: Array[String] = []
	for path in _game_scripts():
		if path in EXEMPT:
			continue
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if regex.search(line) and not line.strip_edges().begins_with("#"):
				offenders.append("%s: %s" % [path, line.strip_edges()])
	assert_eq(offenders, [] as Array[String])


func test_only_run_state_writes_engine_time_scale() -> void:
	var regex := RegEx.create_from_string("Engine\\.time_scale\\s*=[^=]")
	var offenders: Array[String] = []
	for path in _game_scripts():
		if path != "res://core/run_state.gd" and regex.search(FileAccess.get_file_as_string(path)):
			offenders.append(path)
	assert_eq(offenders, [] as Array[String])


## Every hard-coded colour is routed through Palette. Left: white tints (Color(1, 1, 1, a),
## Color.WHITE) and Color.MAGENTA.
func test_no_hard_coded_colour_outside_palette() -> void:
	var literal := RegEx.create_from_string("Color\\(\\s*-?[0-9.]+\\s*,|Color\\.html|Color8|Color\\.from_|Color\\.[A-Z_]+\\b")
	var allowed := RegEx.create_from_string("^(Color\\(1, 1, 1, |Color\\.WHITE\\b|Color\\.MAGENTA\\b)")
	var checked := 0
	for path in _game_scripts():
		if path == "res://systems/palette.gd" or path.begins_with("res://systems/skins/"):
			continue
		checked += 1
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var code := _code_of(lines[i])
			for m in literal.search_all(code):
				if allowed.search(code.substr(m.get_start())) != null:
					continue
				fail_test("%s:%d hard-codes a colour: %s" % [path, i + 1, lines[i].strip_edges()])
	assert_gt(checked, 100)


## Gameplay scripts read neither Palette nor Skins.
func test_gameplay_scripts_read_no_palette_or_skins() -> void:
	var files: Array[String] = ["res://entities/enemy_walker.gd", "res://entities/enemy_common.gd",
		"res://entities/enemy_lancer.gd", "res://entities/enemy_bomber.gd",
		"res://entities/enemy_shooter.gd", "res://systems/spawner.gd"]
	for dir in ["res://components/", "res://enemies/"]:
		for f in DirAccess.get_files_at(dir):
			if f.get_extension() == "gd":
				files.append(dir + f)
	assert_true("res://components/loadout.gd" in files and "res://components/health.gd" in files)
	var re := RegEx.create_from_string("\\b(Palette|Skins|ArtSkin)\\b")
	for path in files:
		assert_true(FileAccess.file_exists(path), path)
		assert_null(re.search(_code_text(path)), "%s reads the look" % path)


## systems/skins/ (and Palette) read no gameplay RNG, Tuning or WorldRules.
func test_skins_read_no_gameplay_rng_tuning_or_world_rules() -> void:
	var re := RegEx.create_from_string("\\b(Tuning|WorldRules|director_rng|gameplay_rng|loot_rng|pick_rng|randf|randi|randomize|RandomNumberGenerator|get_instance_id)\\b|RunState\\.rules")
	var files: Array[String] = ["res://systems/palette.gd"]
	for dir in ["res://systems/skins/", "res://systems/skins/art/"]:
		for f in DirAccess.get_files_at(dir):
			if f.get_extension() == "gd":
				files.append(dir + f)
	assert_gte(files.size(), 4)
	for path in files:
		assert_null(re.search(_code_text(path)), path)


## No image file under a game folder: art is drawn in GDScript or shaders. Exempt: addons/ (GUT's
## icons), .check/, .godot/, builds/, and M142's boot splash (Godot shows it before any script runs;
## tools/make_splash.gd draws it with the art kit). Mobile Port Phase 2: and the Android preset's three
## launcher icons (an export needs image files; tools/make_icon.gd draws them with the art kit).
const BOOT_SPLASH := "res://boot/splash.png"
const BOOT_IMAGES: Array[String] = [BOOT_SPLASH, "res://boot/icon.png", "res://boot/icon_fg.png", "res://boot/icon_bg.png"]


func test_no_image_files_under_game_folders() -> void:
	var found: Array[String] = []
	_images_under("res://", found)
	assert_eq(found, [] as Array[String])


func _images_under(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() in ["png", "webp", "svg", "jpg", "jpeg"] and not dir + f in BOOT_IMAGES:
			out.append(dir + f)
	for sub in DirAccess.get_directories_at(dir):
		if sub in ["addons", ".godot", ".check", "builds"]:
			continue
		_images_under(dir + sub + "/", out)


func _game_scripts(dir := "res://") -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gd":
			out.append(dir + f)
	for sub in DirAccess.get_directories_at(dir):
		if sub.begins_with(".") or sub in ["addons", "tests", "tools", "builds"]:
			continue
		out.append_array(_game_scripts(dir + sub + "/"))
	return out


## A line without its comment (a '#' outside a string ends the code).
func _code_of(line: String) -> String:
	var quote := ""
	for i in line.length():
		var ch := line[i]
		if quote != "":
			if ch == quote and (i == 0 or line[i - 1] != "\\"):
				quote = ""
		elif ch == "\"" or ch == "'":
			quote = ch
		elif ch == "#":
			return line.substr(0, i)
	return line


func _code_text(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		out.append(_code_of(line))
	return "\n".join(out)
