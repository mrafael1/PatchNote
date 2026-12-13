extends SceneTree
## M117.6: windowed captures of Fusion showing every gun inside the result (owner: "I used fusion
## 3 times and I wasn't sure that all weapons were inside the merged one"): the FUSED beat with
## both parents flying into the Bit gun, the fused gun's card with its two guns inside, then a
## legendary that took three merges (four guns) and its card, then that card with all six mods.
##
##   godot --path . -s tools/card_fusion_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible and stands still. A hard timer quits the tool whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m117_6/fusion"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_fusion_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[card_fusion_shots] %s (%d)" % [path, image.save_png(path)])


## The hand holds guns `ids` (slot order), each with its bullet mods ([id, gold] pairs).
func _hand(ids: Array, mods: Array) -> void:
	var lo = _game.loadout()
	lo.clear()
	for i in ids.size():
		if i == 0:
			lo.replace_slot(0, StringName(ids[i]), 3)
		else:
			lo.set_weapon(StringName(ids[i]), 3)
	lo.active = 0
	_game.lend_magazines()
	var bullets: GDScript = load("res://card/card_bullets.gd")
	for i in ids.size():
		for m: Array in mods[i]:
			bullets.give(lo.slots[i], String(m[0]), bool(m[1]), 2)


## A gun `id` comes into slot 2 with mod `mod`, then G merges it into the held legendary.
func _merge(fusion: RefCounted, id: String, mod: String) -> void:
	var lo = _game.loadout()
	lo.set_weapon(StringName(id), 2)
	var bullets: GDScript = load("res://card/card_bullets.gd")
	bullets.give(lo.slots[1], mod, false, 1)
	fusion.call(&"try_fuse")


func _clear_beats() -> void:
	for n in root.find_children("LevelBeat", "", true, false):
		n.queue_free()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	_game.card.slot_in("fusion", -1, 2)   # overclocked: three merges
	var fusion: RefCounted = _game.card.module("fusion")
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	await _wait(60)
	# 1: mid-fuse: a laser (pierce) and a pistol (gold ricochet) fuse; the beat is caught while the
	# two parents fly into the Bit gun.
	_hand(["laser", "pistol"], [[["pierce", false]], [["ricochet", true]]])
	await _wait(20)
	fusion.call(&"try_fuse")
	await _wait(9)
	await _shot("1_mid_fuse")
	# 2: the beat settled: the guns inside in a row under FUSED; the card shows the two inside.
	await _wait(22)
	await _shot("2_fused_card")
	_clear_beats()
	await _wait(80)
	# 3: two more merges (shotgun with split, revolver with explosive): four guns in one.
	_merge(fusion, "shotgun", "split")
	await _wait(90)
	_merge(fusion, "revolver", "explosive")
	await _wait(28)
	await _shot("3_merged_beat")
	_clear_beats()
	await _wait(60)
	await _shot("4_merged_card")
	# 5: the same gun with all six mods (each gun inside brings its mod room): the tiles close up.
	var bullets: GDScript = load("res://card/card_bullets.gd")
	bullets.give(_game.loadout().slots[0], "chain", true, 2)
	bullets.give(_game.loadout().slots[0], "big_mag", false, 2)
	_game.tower.queue_redraw()
	await _wait(10)
	await _shot("5_six_mods")
	print("[card_fusion_shots] inside: %s mods: %s" % [str(_game.tower.card(0).get("inside", [])), str(_game.tower.card(0).get("mods", []))])
	quit(0)
