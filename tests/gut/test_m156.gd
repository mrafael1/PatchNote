extends GutTest
## M156 (owner 2026-12-18, mockup v57): every common and rare gun its own round. The pistol keeps
## M149's gold bolt; the shotgun fires diamond pellets, the revolver a heavy slug, the laser a white
## needle in a cyan jacket, the launcher a finned rocket; each with its own trail. The revolver and
## the launcher leave a ring at the muzzle. Looks only: nothing here moves the card hash.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m156_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	CardGame.next_room = "terminal"
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## Fires gun `id` once from slot 1 and returns the shots it left (in the tree).
func _fire(id: String) -> Array:
	var lo := game.loadout()
	lo.clear()
	lo.replace_slot(0, StringName(id), 1)
	lo.active = 0
	await wait_physics_frames(30)
	for n in get_tree().get_nodes_in_group(&"player_projectile"):
		n.queue_free()
	await wait_physics_frames(1)
	assert_true(lo.try_fire(Vector2.RIGHT), "%s fires" % id)
	await wait_physics_frames(2)
	return get_tree().get_nodes_in_group(&"player_projectile")


func test_each_gun_fires_its_own_round() -> void:
	await _boot()
	var want := {"pistol": "bolt", "shotgun": "pellet", "revolver": "slug", "laser": "needle", "launcher": "rocket"}
	for id: String in want:
		var shots := await _fire(id)
		assert_gt(shots.size(), 0, "%s left a shot" % id)
		for p: Node in shots:
			assert_eq(CardGuns.round_of(p), want[id], "%s's round" % id)
	assert_eq(CardGuns.round_of(null), "bolt")
	assert_eq(CardGuns.round_of(Node2D.new()), "bolt", "no gun on it: the bolt")


func test_the_rounds_are_drawn_apart_and_the_bolt_is_unchanged() -> void:
	var seen := {}
	for kind: String in ["bolt", "pellet", "slug", "needle", "rocket"]:
		var data := KitArt.shot_round(kind, 0).img.get_data()
		assert_false(seen.has(data), "%s has its own drawing" % kind)
		seen[data] = true
	assert_eq(KitArt.shot_round("bolt", 5, 1.5).img.get_data(), KitArt.bolt(5, 1.5).img.get_data(), "the pistol's bolt as M149 drew it")
	assert_ne(KitArt.shot_round("rocket", 0, 1.0, 1).img.get_data(), KitArt.shot_round("rocket", 0, 1.0, 0).img.get_data(), "the warhead blinks")
	assert_eq(KitArt.shot_round("needle", 3).w, KitArt.shot_round("needle", 3).h, "turned rounds are square (their middle the shot's)")


func test_each_round_trails_in_its_own_colours() -> void:
	var first := {}
	for kind: String in ["bolt", "pellet", "slug", "needle", "rocket"]:
		var cells := KitArt.bolt_trail(0.0, 6, 6, kind)
		assert_gt(cells.size(), 0, kind)
		first[kind] = cells[0][1]
	assert_ne(first["needle"], first["bolt"], "the laser's trail is cyan")
	assert_ne(first["slug"], first["bolt"], "the revolver's contrail starts in bone")
	assert_ne(first["pellet"], first["bolt"], "the pellet's tail is amber")
	assert_eq(KitArt.bolt_trail(0.0, 6, 6, "pellet").size(), 3, "the pellet's tail is short")
	assert_eq(KitArt.bolt_trail(0.0, 6, 6, "needle").size(), 6, "the needle's beam is solid (no dither)")
	assert_eq(KitArt.bolt_trail(0.0, 6), KitArt.bolt_trail(0.0, 6, 6, "bolt"), "the bolt's trail as M149's")
	assert_gt(KitArt.shot_trail_from("needle"), KitArt.shot_trail_from("pellet"), "a long round's trail starts further back")


func test_the_revolver_and_the_launcher_leave_a_muzzle_ring() -> void:
	await _boot()
	await _fire("pistol")
	var pistol_rings := 0
	for c in game.world.get_children():
		if c is KitFx and is_equal_approx((c as KitFx).fps, 16.0):
			pistol_rings += 1
	assert_eq(pistol_rings, 0, "the pistol leaves no ring")
	await _fire("revolver")
	var ring_found := false
	for c in game.world.get_children():
		if c is KitFx and (c as KitFx).frames.size() == 4 and is_equal_approx((c as KitFx).fps, 16.0):
			ring_found = true
	assert_true(ring_found, "the revolver's bone ring (a 4-frame ring at 16 fps)")


func test_the_muzzle_ring_drops_its_white_frame_under_reduce_flashing() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	await _fire("launcher")
	var rings := 0
	for c in game.world.get_children():
		if c is KitFx and is_equal_approx((c as KitFx).fps, 16.0):
			rings += 1
			assert_eq((c as KitFx).frames.size(), 3, "no white-hot first frame")
	assert_gt(rings, 0, "the launcher's smoke ring")
