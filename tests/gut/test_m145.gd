extends GutTest
## M145 (owner 2026-12-16, mockup v50 "recommended"): SYSTEM INSTABILITY (the room's edges split
## their colour at 25% of the hearts or less, a BIOS beep once on the way in), BACKUP SAVE's
## reboot (a long hit-stop, the ink dither and scan, the floppy, the hearts back one by one, the
## floppy pip while it waits), and the new hit-stops: a heavy kill, an elite's, a boss's, a
## shield's break, the player's hit at 5 frames. Every test here fails without M145.

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardProfile.clear_upgrades()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardProfile.clear_upgrades()
	SaveGame.go_inert()


func _boot(seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _health() -> Health:
	return Component.find(game.player, Health) as Health


func _set_hearts(n: float) -> void:
	var h := _health()
	h.hp_ratio = n / h.max_hp()


func _foe(at := Vector2(400, 300)) -> Node2D:
	var e := CardFoes.spawn("beetle", StageRoom.floor_rect().get_center() + at - Vector2(400, 300), 1) as Node2D
	await wait_physics_frames(1)
	return e


func _kill(e: Node2D, kind: StringName, source: StringName) -> void:
	(Component.find(e, Health) as Health).kill(DamageInfo.make(9999.0, kind, &"player", e.global_position, source))


func test_danger_is_a_quarter_of_the_hearts_and_at_least_the_last() -> void:
	await _boot()
	var h := _health()
	assert_almost_eq(h.max_hp(), 4.0, 0.01, "the raw start's 4 hearts")
	_set_hearts(2.0)
	assert_false(game.in_danger(), "2 of 4: safe")
	_set_hearts(1.0)
	assert_true(game.in_danger(), "1 of 4 (25%): danger")
	var was := h.base_max_hp
	h.base_max_hp = was * 2.0   # 8 hearts
	_set_hearts(2.0)
	assert_true(game.in_danger(), "2 of 8 (25%): danger")
	_set_hearts(3.0)
	assert_false(game.in_danger(), "3 of 8: safe")
	h.base_max_hp = was


func test_the_drop_into_danger_beeps_once_and_lights_the_split() -> void:
	await _boot()
	await wait_physics_frames(2)
	assert_eq(game.danger_beeps, 0)
	assert_eq(game.instability.steps(Time.get_ticks_msec()), Vector2.ZERO, "no split while safe")
	_set_hearts(1.0)
	await wait_physics_frames(2)
	assert_eq(game.danger_beeps, 1, "the BIOS beep as danger begins")
	assert_true(game.instability.danger)
	assert_eq(game.instability.steps(Time.get_ticks_msec()), Vector2(3, 2), "the entry spike")
	assert_true(game.sound.played.has(&"bios_beep"))
	var later := Time.get_ticks_msec() + int(InstabilityFx.SPIKE * 1000.0) + 100   # real time (the looks run on it)
	assert_eq(game.instability.steps(later), Vector2(2, 1), "then the steady split")
	assert_eq(game.danger_beeps, 1, "never on repeat")
	_set_hearts(2.0)
	await wait_physics_frames(2)
	assert_false(game.instability.danger, "healed above: off")
	_set_hearts(1.0)
	await wait_physics_frames(2)
	assert_eq(game.danger_beeps, 2, "a new drop, a new beep")


func test_reduce_flashing_keeps_a_one_pixel_split_and_no_kill_stop() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	_set_hearts(1.0)
	await wait_physics_frames(2)
	assert_eq(game.instability.steps(Time.get_ticks_msec()), Vector2(1, 0))
	var e := await _foe()
	e.set_meta(&"card_champion", true)
	_kill(e, &"projectile", &"weapon:pistol")
	assert_eq(game.kill_stops, 0, "no hit-stop under reduce_flashing")


func test_an_elite_kill_stops_four_frames_and_a_pistol_kill_none() -> void:
	await _boot()
	RunState.invincible = true
	var plain := await _foe()
	_kill(plain, &"projectile", &"weapon:pistol")
	assert_eq(game.kill_stops, 0, "a fast gun's kill: no stop")
	var champ := await _foe(Vector2(500, 300))
	champ.set_meta(&"card_champion", true)
	_kill(champ, &"projectile", &"weapon:pistol")
	assert_eq(game.kill_stop_frames, Tuning.card_elite_kill_stop)
	assert_true(RunState.has_time_factor(CardGame.KILL_STOP))
	await wait_physics_frames(Tuning.card_elite_kill_stop + 2)
	assert_false(RunState.has_time_factor(CardGame.KILL_STOP), "then the world runs on")


func test_a_heavy_blast_kill_stops_two_frames_once() -> void:
	await _boot()
	RunState.invincible = true
	var a := await _foe()
	var b := await _foe(Vector2(440, 300))
	_kill(a, &"blast", &"weapon:launcher")
	_kill(b, &"blast", &"weapon:launcher")
	assert_eq(game.kill_stop_frames, Tuning.card_heavy_kill_stop)
	assert_eq(game._kill_frames, Tuning.card_heavy_kill_stop, "two kills of one blast: one stop, not two")
	var c := await _foe(Vector2(480, 300))
	game._kill_frames = 0
	game.kill_stop_frames = 0
	_kill(c, &"blast", &"weapon:mine")
	assert_eq(game.kill_stop_frames, 0, "a blast that is not a heavy gun's: no stop")


func test_the_player_hit_stops_five_frames_and_a_shield_break_too() -> void:
	assert_eq(Tuning.card_hurt_stop_frames, 5, "M145: 4 -> 5")
	await _boot()
	game.hurt_stop(Tuning.card_shield_stop_frames)
	assert_eq(game._hurt_frames, 5)
	assert_true(RunState.has_time_factor(CardGame.HURT_STOP))


func test_backup_save_reboots_and_the_pip_shows_while_it_waits() -> void:
	CardProfile.upgrades = {CardUpgrades.BACKUP: 0}
	await _boot()
	await wait_physics_frames(1)
	assert_true(game.hud.status.backup, "the floppy pip while BACKUP SAVE waits")
	_set_hearts(1.0)
	await wait_physics_frames(2)
	var hit := DamageInfo.new()
	hit.amount = 99.0
	hit.faction = &"player"
	assert_false(_health().take(hit), "the lethal hit is stopped")
	assert_eq(game.instability.reboots, 1, "the reboot plays")
	assert_eq(game._hurt_frames, Tuning.card_backup_stop_frames, "the long hit-stop")
	assert_true(game.sound.played.has(&"backup_restore"))
	var now := Time.get_ticks_msec()
	assert_eq(game.instability.mono_from(now), 0.0, "the room in ink dither")
	assert_eq(game.hud.hearts_drawn(), 0, "the hearts lie empty first")
	await wait_physics_frames(2)
	assert_false(game.hud.status.backup, "the pip is gone")
	var vh := game.instability.view.size.y
	assert_between(game.instability.mono_from(now + 300), 0.3 * vh, 0.5 * vh, "the colour scans back from the top")
	game.hud._refill_at -= 1000   # real time: a second on
	assert_eq(game.hud.hearts_drawn(), 2, "then come back, one by one")
	assert_eq(game.instability.mono_from(now + 1000), -1.0, "the colour is back")
	assert_true(game.backup_spent)
	_set_hearts(1.0)
	await wait_physics_frames(2)
	assert_eq(game.instability.steps(Time.get_ticks_msec() + 2000), Vector2(3, 1), "no backup left: a step stronger")


func test_the_new_sounds_exist() -> void:
	assert_true(SoundKit.has(&"bios_beep"))
	assert_true(SoundKit.has(&"backup_restore"))


## M145.1 (owner bug 2026-12-16): QUANTIZE holds the world, so a ROOTKIT under the floor never
## surfaced and could never be hit. On the grid it comes up, hittable.
func test_quantize_brings_a_hidden_rootkit_up() -> void:
	await _boot()
	var rk := KernelFoes.spawn("rootkit", StageRoom.floor_rect().get_center() + Vector2(150, 0)) as Node2D
	await wait_physics_frames(2)
	assert_true(rk.call(&"hidden"), "under the floor")
	assert_eq(rk.collision_layer, 0)
	game.quantize._walk_map()
	game.quantize._adopt()
	assert_false(rk.call(&"hidden"), "on the grid it surfaces")
	assert_ne(rk.collision_layer, 0, "a body to hit")
	var h := Component.find(rk, Health) as Health
	assert_true(h.take(DamageInfo.make(1.0, &"projectile", &"player", rk.global_position)), "a hit lands")
