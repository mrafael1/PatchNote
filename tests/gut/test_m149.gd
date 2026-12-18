extends GutTest
## M149 (owner 2026-12-17, the feel pass; mockup v53 section 1 approved): enemy shots are ringed
## orbs (a boss's heavy shot the bigger one), the player's plain shots gold bolts turned on the art
## grid with a stepped gold-to-mint trail; each held gun's shot kicks the camera against the aim by
## its weight, capped, never stacking, times the shake setting. Looks only. All fail on M148 (no
## orb sprites, no KitArt.bolt / bolt_trail, no CardFoes.HEAVY, no shot recoil).

const TEST_LOG := "user://m149_check/runs.jsonl"
const PROJECTILE := preload("res://entities/projectile.tscn")

var game: CardGame
var _shake_was: Variant
var _flash_was: Variant


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_shake_was = (SaveGame.state().settings as Dictionary).get("shake")
	_flash_was = (SaveGame.state().settings as Dictionary).get("reduce_flashing")


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	for k: String in ["shake", "reduce_flashing"]:
		var was: Variant = _shake_was if k == "shake" else _flash_was
		if was == null:
			(SaveGame.state().settings as Dictionary).erase(k)
		else:
			(SaveGame.state().settings as Dictionary)[k] = was
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


## The run warms every module's script on a loader thread at boot (CardModules.warm): a file this
## short can reach the process's exit before that load ends, and the exit then fails to compile the
## late ones (mod_level_up). Wait for them here (a test-timing race, not M149's).
func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)


func _boot() -> void:
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func test_the_enemy_orbs_are_ringed_pulsing_and_the_heavy_one_bigger() -> void:
	var orb := KitArt.sprite("orb", 0)
	var heavy := KitArt.sprite("orb_heavy", 0)
	assert_eq(Vector2i(orb.w, orb.h), Vector2i(9, 9), "the orb is 9 x 9 art px")
	assert_eq(Vector2i(heavy.w, heavy.h), Vector2i(11, 11), "the heavy orb 11 x 11")
	assert_eq(orb.at(4, 0), KitArt.ink(), "an ink ring")
	assert_eq(orb.at(4, 4), Color.WHITE, "a white core")
	assert_eq(orb.at(3, 1), KitArt.c("magenta", 2), "a magenta rim")
	assert_eq(orb.at(2, 4), KitArt.c("red", 2), "a red body")
	assert_false(orb.filled(0, 0), "round: no corner")
	assert_ne(orb.img.get_data(), KitArt.sprite("orb", 1).img.get_data(), "two frames: the core swells")
	assert_eq(heavy.at(5, 5), Color.WHITE)
	assert_eq(heavy.at(5, 0), KitArt.ink())


func test_the_bolt_turns_on_the_grid_and_keeps_its_ink() -> void:
	var b := KitArt.bolt(0)
	assert_eq(b.w, b.h, "square")
	var mid := b.w / 2
	assert_eq(b.at(mid, mid), KitArt.c("gold", 3), "its middle cell is the shot's middle")
	assert_eq(b.at(mid + 5, mid), Color.WHITE, "a white tip ahead (pointing right)")
	assert_eq(b.at(mid + 6, mid), KitArt.ink(), "inked after the turn")
	var left := KitArt.bolt(KitArt.BOLT_STEPS / 2)
	assert_eq(left.at(mid - 5, mid), Color.WHITE, "turned half way: the tip points left")
	var down := KitArt.bolt(KitArt.BOLT_STEPS / 4)
	assert_eq(down.at(mid, mid + 5), Color.WHITE, "a quarter: down")
	assert_eq(KitArt.bolt_step(PI), KitArt.BOLT_STEPS / 2)
	assert_eq(KitArt.bolt_step(-PI / 2.0), KitArt.BOLT_STEPS * 3 / 4)


func test_the_bolt_trail_steps_gold_then_mint_then_dithers() -> void:
	var t := KitArt.bolt_trail(0.0, 6)
	assert_eq(t.size(), 5, "six cells, the last two on a checker: one of them drops on a straight line")
	assert_eq(t[0][0], Vector2i(-6, 0), "from 6 art px behind the middle")
	assert_eq(t[0][1], KitArt.c("gold", 3))
	assert_eq(t[1][1], KitArt.c("gold", 3))
	assert_eq(t[2][1], KitArt.c("mint", 3))
	assert_eq(t[3][1], KitArt.c("mint", 3))
	assert_eq(t[4][1], KitArt.c("mint", 2))
	assert_eq(KitArt.bolt_trail(0.0, 2).size(), 2, "it grows with the flight")
	assert_eq(KitArt.bolt_trail(PI / 2.0, 1)[0][0], Vector2i(0, -6), "behind a shot going down: above it")


func test_shots_are_dressed_as_bolts_and_orbs_and_a_bosss_shot_is_heavy() -> void:
	await _boot()
	var at := game.player.global_position + Vector2(0, -90)
	var e := CardFoes.shoot(at + Vector2(30, 0), Vector2.UP, 10.0)
	var h := CardFoes.shoot(at - Vector2(30, 0), Vector2.UP, 10.0, 0.0, true)
	await wait_physics_frames(1)
	assert_not_null(e)
	assert_not_null(h)
	assert_eq((e.get_node(^"Kit") as KitActor).look, "orb", "an enemy shot is an orb")
	assert_false(e.has_meta(CardFoes.HEAVY))
	assert_true(h.has_meta(CardFoes.HEAVY), "a heavy shot is marked for its look")
	assert_eq(KitActor.HEAVY, CardFoes.HEAVY, "the kit reads the meta the foes write")
	assert_eq(float(h.get(&"damage")), float(e.get(&"damage")), "and plays the same")
	assert_eq((h.get(&"velocity") as Vector2).length(), (e.get(&"velocity") as Vector2).length())
	var p := RunState.spawn(PROJECTILE, at, {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": Vector2.UP * 10.0, &"damage": 1.0})
	await wait_physics_frames(1)
	assert_eq((p.get_node(^"Kit") as KitActor).look, "bolt", "a player shot is a bolt")
	for n: Node in [e, h, p]:
		n.queue_free()


func test_a_shot_kicks_the_camera_against_the_aim_capped_and_times_the_setting() -> void:
	await _boot()
	(SaveGame.state().settings as Dictionary)["shake"] = 1.0
	var now := 100000
	game.shot_recoil_start(Vector2.RIGHT, CardGame.recoil_weight("pistol"), now)
	assert_eq(game.shot_recoil(now), Vector2(-1, 0), "a pistol: 1 art px against the aim")
	assert_eq(game.shot_recoil(now + CardGame.RECOIL_MS), Vector2.ZERO, "eased back in RECOIL_MS")
	assert_lt(CardGame.recoil_weight("pistol"), CardGame.recoil_weight("shotgun"), "a shotgun kicks harder")
	assert_lt(CardGame.recoil_weight("shotgun"), CardGame.recoil_weight("overflow_rail"), "the rail hardest")
	assert_eq(CardGame.recoil_weight("katana"), 0.0, "the blade has its own shake")
	assert_eq(CardGame.recoil_weight("firewall"), 0.0, "M160.2: the flamethrower does not kick")
	assert_lt(CardGame.recoil_weight("packet_smg"), CardGame.recoil_weight("pistol"), "M160.2: the SMG under the pistol")
	assert_eq(CardGame.recoil_weight("revolver"), 2.0, "M160.2: the revolver 2.0")
	assert_gt(CardGame.recoil_ms("launcher"), CardGame.RECOIL_MS, "M160.2: heavy guns settle slower")
	game.shot_recoil_start(Vector2.RIGHT, 3.0, now + 500, CardGame.recoil_ms("overflow_rail"))
	assert_ne(game.shot_recoil(now + 500 + CardGame.RECOIL_MS), Vector2.ZERO, "M160.2: the rail still settling past 80 ms")
	for i in 20:
		game.shot_recoil_start(Vector2.DOWN, CardGame.recoil_weight("overflow_rail"), now + i)
	assert_eq(game.shot_recoil(now + 19), Vector2(0, -CardGame.RECOIL_CAP), "auto-fire never stacks past the cap")
	for i in 20:
		game.shot_recoil_start(Vector2.DOWN, CardGame.recoil_weight("pistol"), now + 200 + i * 10)
	assert_eq(game.shot_recoil(now + 390), Vector2(0, -1), "a light gun's auto-fire holds its own kick")
	(SaveGame.state().settings as Dictionary)["shake"] = 0.0
	game.shot_recoil_start(Vector2.RIGHT, CardGame.recoil_weight("shotgun"), now + 1000)
	assert_eq(game.shot_recoil(now + 1000), Vector2.ZERO, "shake 0: none")


func test_a_fired_shot_kicks_and_reduce_flashing_drops_the_white_muzzle_frame() -> void:
	await _boot()
	(SaveGame.state().settings as Dictionary)["shake"] = 1.0
	var gun: Weapon = game.loadout().slots[0] if not game.loadout().slots.is_empty() else null
	assert_not_null(gun, "the run starts with a gun")
	var before := game.shot_kicks
	var p := RunState.spawn(PROJECTILE, game.player.global_position, {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": Vector2.RIGHT * 300.0, &"damage": 1.0, &"weapon_id": gun.def.id})
	EventBus.projectile_fired.emit(p)
	assert_eq(game.shot_kicks, before + 1, "a held gun's shot kicks the camera")
	assert_eq(game._recoil_dir, Vector2.LEFT, "against the aim")
	var full := _last_muzzle().frames.size()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var q := RunState.spawn(PROJECTILE, game.player.global_position, {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": Vector2.RIGHT * 300.0, &"damage": 1.0, &"weapon_id": gun.def.id})
	EventBus.projectile_fired.emit(q)
	assert_eq(_last_muzzle().frames.size(), full - 1, "reduce_flashing: no white-hot first frame")
	await wait_physics_frames(1)
	for n: Node in [p, q]:
		if is_instance_valid(n):
			n.queue_free()


func _last_muzzle() -> KitFx:
	var out: KitFx = null
	for c in game.world.get_children():
		if c is KitFx and (c as KitFx).frames.size() >= 2 and (c as KitFx).centered == false:
			out = c
	return out


# --- M149 review fixes ------------------------------------------------------------------------

## A stand-in shot body: what KitActor reads of a projectile (its velocity).
class FakeShot extends Node2D:
	var velocity := Vector2.ZERO


func _shot_kit(look := "bolt") -> Array:
	var body := FakeShot.new()
	var kit := KitActor.new()
	kit.name = "Kit"
	kit.mode = &"shot"
	kit.look = look
	body.add_child(kit)
	add_child_autofree(body)
	return [body, kit]


func test_a_shot_glides_on_the_art_grid_every_frame() -> void:
	var pair := _shot_kit()
	var body: FakeShot = pair[0]
	var kit: KitActor = pair[1]
	body.velocity = Vector2(300, 0)
	body.global_position = Vector2(100, 50)
	for i in 12:
		body.global_position += Vector2(1.3, 0.4)   # less than an art px a frame
		kit.animate(0.016)
		var cell := (body.global_position / kit.px).floor()
		assert_eq(kit.global_position, (cell + Vector2(0.5, 0.5)) * kit.px, "frame %d: on its art cell's middle, this frame" % i)


func test_the_trail_starts_again_after_a_bounce_and_is_gone_while_held() -> void:
	var pair := _shot_kit()
	var body: FakeShot = pair[0]
	var kit: KitActor = pair[1]
	body.velocity = Vector2(300, 0)
	body.global_position = Vector2(100, 100)
	kit.animate(0.016)
	for i in 10:
		body.global_position += Vector2(6, 0)
		kit.animate(0.016)
	assert_eq(kit._shot_trail, KitArt.BOLT_TRAIL.size(), "60 px of flight: the whole trail")
	body.velocity = Vector2(-300, 0)   # a wall
	body.global_position += Vector2(-3, 0)
	kit.animate(0.016)
	assert_eq(kit._shot_trail, 0, "a bounce: the trail grows again from the wall")
	assert_almost_eq(kit._heading, PI, 0.001, "and points behind the new way")
	for i in 4:
		body.global_position += Vector2(-6, 0)
		kit.animate(0.016)
	assert_gt(kit._shot_trail, 0, "it grows back")
	assert_lt(kit._shot_trail, KitArt.BOLT_TRAIL.size(), "it does not jump back to full (the distance from the birth point once did)")
	body.velocity = Vector2.ZERO   # a sticky mod holds it
	body.rotation = 0.0
	kit.animate(0.016)
	assert_eq(kit._shot_trail, 0, "held: no trail")
	assert_almost_eq(kit._heading, PI, 0.001, "held: it keeps its heading (the body's turn reads 0)")


func test_a_big_round_is_scaled_on_the_art_grid() -> void:
	var b := KitArt.bolt(0)
	var big := KitArt.bolt(0, 1.6)
	assert_gt(big.w, b.w, "a big round's bolt is bigger in art px (not drawn with bigger cells)")
	assert_eq(big.w, big.h, "and square")
	var s := KitArt.scaled(KitArt.sprite("orb", 0), 1.6)
	assert_eq(Vector2i(s.w, s.h), Vector2i(14, 14), "9 x 1.6, whole art px")
	assert_eq(KitArt.scaled(KitArt.sprite("orb", 0), 1.0), KitArt.sprite("orb", 0), "1: itself")


func test_a_shots_halo_leaves_its_sprite_alone() -> void:
	var gold := KitArt.c("gold", 4)
	var r := RoomLight.SHOT_HALO
	var h := RoomView.halo(r, gold, RoomLight.SHOT_HOLE_BOLT)
	assert_eq(h.at(r, r).a, 0.0, "nothing added on the shot's middle")
	assert_eq(h.at(r + RoomLight.SHOT_HOLE_BOLT, r).a, 0.0, "nor anywhere on its sprite")
	assert_gt(h.at(r + RoomLight.SHOT_HOLE_BOLT + 2, r).a, 0.0, "a ring of light round it")
	for step in KitArt.BOLT_STEPS:
		var b := KitArt.bolt(step)
		var m := b.w / 2
		for y in b.h:
			for x in b.w:
				if b.filled(x, y):
					assert_true(Vector2(x - m, y - m).length() <= RoomLight.SHOT_HOLE_BOLT + 0.5, "bolt %d (%d, %d) in the hole" % [step, x, y])
	for name: String in ["orb", "orb_heavy"]:
		var o := KitArt.sprite(name, 1)
		var m := o.w / 2
		for y in o.h:
			for x in o.w:
				if o.filled(x, y):
					assert_true(Vector2(x - m, y - m).length() <= RoomLight.SHOT_HOLE_ORB + 0.5, "%s (%d, %d) in the hole" % [name, x, y])


func test_the_aim_ignores_the_cameras_kick() -> void:
	await _boot()
	var pl: Node2D = game.player
	game.camera.offset = Vector2.ZERO
	await wait_process_frames(1)
	var still := HumanInput.pointer_world(pl)
	var seen := pl.get_global_mouse_position()
	game.camera.offset = Vector2(-9, 6)   # as _process sets it in a kick
	game.camera.force_update_scroll()
	assert_ne(pl.get_global_mouse_position(), seen, "the view moved under the pointer")
	assert_almost_eq(HumanInput.pointer_world(pl).x, still.x, 0.01, "the aim's pointer did not")
	assert_almost_eq(HumanInput.pointer_world(pl).y, still.y, 0.01)


func test_the_firewalls_flame_is_in_your_colours() -> void:
	var red := KitArt.ramp("red")
	for f in 2:
		var g := KitGuns.shot("flame", f)
		for y in g.h:
			for x in g.w:
				if g.filled(x, y):
					assert_false(g.at(x, y) in red, "frame %d (%d, %d): no enemy red" % [f, x, y])
