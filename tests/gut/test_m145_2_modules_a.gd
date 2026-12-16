extends GutTest
## M145.2 (pre-playtest fixes, modules A): Infinite ammo clears the guns it marked that left the
## hand; Flask's charges stay in the chip through a swap and the armory's upgrade; Crates' held
## crate gives fire back by what the card holds now; SPLIT SHOT leaves a stuck shell alone.
## Every test here fails without M145.2.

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
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardProfile.clear_upgrades()
	SaveGame.go_inert()


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e.is_queued_for_deletion():
				continue
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func _shots() -> Array[Node]:
	var out: Array[Node] = []
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion():
			out.append(p)
	return out


func test_infinite_ammo_eject_clears_a_gun_that_left_the_hand() -> void:
	await _boot()
	var lo := game.loadout()
	var old := lo.current()
	assert_true(game.card.slot_in("infinite_ammo"))
	await wait_physics_frames(2)
	assert_true(old.card_endless, "held: endless")
	assert_not_null(game.hand_gun("shotgun", null, game.player.global_position))
	lo.slots.erase(old)   # it left the hand (the floor, Katana's store)
	lo.active = 0
	await wait_physics_frames(2)
	game.card.eject(game.card.find("infinite_ammo"))
	assert_false(old.card_endless, "the dropped gun is not endless once the module is out")
	assert_eq(old.mag_left, old.magazine(), "its magazine comes back full")
	assert_false(lo.current().card_endless, "the gun in hand neither")


func test_flask_keeps_its_charges_through_a_swap() -> void:
	await _boot()
	assert_true(game.card.slot_in("flask"))
	var bay := game.card.find("flask")
	var m := game.card.module("flask")
	m.set(&"charges", 0)
	m.set(&"kills", 3)
	assert_true(game.card.swap(bay, "bank"))
	assert_true(game.card.swap(bay, "flask"))
	var back := game.card.module("flask")
	assert_ne(back, m, "a new chip instance")
	assert_eq(int(back.get(&"charges")), 0, "the drunk charges stay drunk")
	assert_eq(int(back.get(&"kills")), 3, "the kills toward the next charge stay")


func test_flask_armory_upgrade_adds_only_the_new_charge() -> void:
	await _boot()
	assert_true(game.card.slot_in("flask"))
	var m := game.card.module("flask")
	m.set(&"charges", 0)
	game.card.carried["flask"] = m.carry()   # as CardTerminal._start_flash does
	game.card.eject(game.card.find("flask"))
	assert_true(game.card.slot_in("flask", -1, CardModule.ONE))
	var up := game.card.module("flask")
	assert_eq(int(up.get(&"charges")), Tuning.card_flask_charges_1 - Tuning.card_flask_charges,
			"the 1.0 charge comes full, the drunk one does not")


func test_crates_unlock_follows_auto_fire_now() -> void:
	await _boot()
	assert_true(game.card.slot_in("crates"))
	var c := game.card.module("crates")
	# Held with Auto-fire slotted (the snapshot says locked), Auto-fire swapped out mid-hold.
	c.set(&"_locking", true)
	c.set(&"_lock_was", true)
	game.player.set(&"fire_locked", false)
	c.call(&"_unlock")
	assert_false(bool(game.player.get(&"fire_locked")), "no Auto-fire: manual fire comes back")
	# The reverse: held without Auto-fire, Auto-fire slotted mid-hold.
	assert_true(game.card.slot_in("auto_fire"))
	c.set(&"_locking", true)
	c.set(&"_lock_was", false)
	c.call(&"_unlock")
	assert_true(bool(game.player.get(&"fire_locked")), "Auto-fire slotted: manual fire stays locked")


func test_split_leaves_a_stuck_shell_alone() -> void:
	await _boot()
	await _kill_all()
	var w := game.loadout().current()
	game.player.global_position = StageRoom.floor_rect().position + Vector2(80, 200)
	CardBullets.give(w, "split", false, 9)
	var before := _shots()
	w.ready_in = 0.0
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	await wait_physics_frames(1)
	var p: Node = null
	for s in _shots():
		if not (s in before):
			p = s
	assert_not_null(p, "a shot left")
	p.call(&"hold")   # it stuck (sticky / RAM)
	await wait_physics_frames(int(Tuning.card_mod_split_after * 60.0) + 3)
	assert_true(is_instance_valid(p) and not p.is_queued_for_deletion(), "the stuck shell is still there for its fuse")
	var kids := 0
	for s in _shots():
		if not (s in before) and s != p:
			kids += 1
	assert_eq(kids, 0, "no motionless duds")
