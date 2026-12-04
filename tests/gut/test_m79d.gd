extends GutTest
## M79d (owner playtest on M79c): "auto on last phase can target center because head is invisible
## in it" and "dropped bits / weapons should stay on the ground even when moving between rooms".
## DEFRAG's hidden head (phase 3, and phase 2 in the pile while it does not peek) is no target for
## Auto-fire, Auto's aim, Grapple, DEAD-EYE's split, homing, chains, sparks or a shot's hit
## (EnemyCommon.targetable); a room's bits and hearts lie where they were when the player comes
## back, a gun too, until taken; the next stage forgets them. Every test here fails on 42b0b3f (M79c).

const TEST_LOG := "user://m79_check/runs.jsonl"
const SEEKER := preload("res://weapons/traits/seeker_mod.gd")
const CHAIN := preload("res://weapons/traits/chain_mod.gd")
const SPARK := preload("res://card/mods/spark_mod.gd")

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
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(stage_n := 2) -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _clear() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(3)


func _defrag() -> DefragBoss:
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + Vector2(0, 40)
	var d := CardFoes.spawn("boss", mid + Vector2(-200, -120), 2) as DefragBoss
	await wait_physics_frames(4)
	return d


## Every pick the player's targeting makes from `at` (the player stands there).
func _picks(at: Vector2) -> Dictionary:
	game.player.global_position = at
	var out := {}
	var auto := game.card.module("auto_fire")
	out["auto_fire"] = auto.call(&"pick")
	out["auto_path"] = AutoFire.nearest(game.player, 99999.0)
	out["seeker"] = SEEKER.nearest(at, 99999.0)
	out["chain"] = CHAIN.nearest(at, null, 99999.0)
	var struck: Array[Node] = []
	out["spark"] = SPARK._nearest(at, struck)
	var grapple := game.card.module("grapple")
	out["grapple"] = grapple.call(&"_nearest") if grapple != null else null
	return out


## EnemyCommon.targetable's rule, read without it (so this file loads on M79c and fails there).
func _targetable(n: Node) -> bool:
	return is_instance_valid(n) and not n.is_queued_for_deletion() and (not n.has_method(&"targetable") or bool(n.call(&"targetable")))


func _slot(id: String) -> void:
	if game.card.module(id) == null:
		assert_true(game.card.slot_in(id, -1, 0), "slot %s" % id)


# --- 1. the hidden head is no target ---------------------------------------------------------------

func test_phase_3_auto_aim_and_every_pick_skip_the_hidden_head() -> void:
	await _boot(2)
	_slot("auto_fire")
	var d := await _defrag()
	d.health.hp_ratio = 0.59
	await wait_physics_frames(2)
	d.health.hp_ratio = 0.24
	for i in 300:
		await wait_physics_frames(1)
		if d.phase == 3 and d.act == DefragBoss.Act.WORMS:
			break
	assert_eq(d.act, DefragBoss.Act.WORMS, "phase 3: four worms")
	assert_false(_targetable(d), "the hidden head is no target")
	# The player stands on the empty middle, where the head hides: the nearest "enemy" was the head.
	var picks := _picks(d.global_position)
	for k: String in picks:
		var p: Variant = picks[k]
		assert_ne(p, d, "%s never picks the hidden head" % k)
	var auto_pick: Variant = picks["auto_fire"]
	assert_true(auto_pick is DefragBlock, "Auto-fire aims at a worm's block (got %s)" % [auto_pick])
	# DEAD-EYE's split: the draw shot turns to the nearest, a block, never the middle.
	_slot("quick_draw")
	var origin := d.global_position + Vector2(4, 0)
	var shot := RunState.spawn(Shooter.PROJECTILE, game.world.to_local(origin), {&"kind": &"player_projectile",
		&"faction": &"player", &"velocity": Vector2(900, 0), &"damage": 1.0}) as Node2D
	game.card.module("quick_draw").call(&"split", shot)
	var best: Node2D = null
	for b in d.blocks:
		if is_instance_valid(b) and (best == null or origin.distance_to((b as Node2D).global_position) < origin.distance_to(best.global_position)):
			best = b
	var v: Vector2 = shot.get(&"velocity")
	assert_almost_eq(v.normalized().dot((best.global_position - origin).normalized()), 1.0, 0.001,
			"the split's shot turns to the nearest block, not the hidden head")


func test_a_shot_passes_the_hidden_head_in_phase_3() -> void:
	await _boot(2)
	var d := await _defrag()
	d.health.hp_ratio = 0.59
	await wait_physics_frames(2)
	d.health.hp_ratio = 0.24
	for i in 300:
		await wait_physics_frames(1)
		if d.act == DefragBoss.Act.WORMS:
			break
	var mid := d.global_position
	# A worm's blocks are well away from the middle by now? Move them off the shot's line.
	for b in d.blocks:
		if is_instance_valid(b):
			(b as Node2D).global_position = StageRoom.floor_rect().grow(-60.0).position
	game.player.global_position = mid + Vector2(-300, 0)
	var shot := RunState.spawn(Shooter.PROJECTILE, mid + Vector2(-80, 0), {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": Vector2(900, 0), &"damage": 1.0}) as Node2D
	await wait_physics_frames(10)
	assert_true(is_instance_valid(shot) and not shot.is_queued_for_deletion(), "the shot flies on through the empty middle")
	if is_instance_valid(shot):
		assert_gt(shot.global_position.x, mid.x + 20.0, "past where the head hides")


func test_in_the_pile_the_head_is_no_target_until_it_peeks() -> void:
	await _boot(2)
	_slot("auto_fire")
	var d := await _defrag()
	d.health.hp_ratio = 0.59
	var hidden := 0
	var hidden_picked := 0
	var peeks := 0
	var peek_picked := 0
	for i in 2400:
		await wait_physics_frames(1)
		if not is_instance_valid(d) or not d.in_pile:
			continue
		var picks := _picks(d.global_position + Vector2(0, 30))
		if d.peeking:
			peeks += 1
			peek_picked += int(picks["auto_fire"] == d)
		else:
			hidden += 1
			for k: String in picks:
				if picks[k] == d:
					hidden_picked += 1
		if peeks > 5 and hidden > 30:
			break
	assert_gt(hidden, 0, "it hid in the pile")
	assert_eq(hidden_picked, 0, "hidden in the pile, nothing picks it")
	assert_gt(peeks, 0, "it peeked")
	assert_gt(peek_picked, 0, "peeking, it is a target again")
	# Stage 2's WARDEN and stage 1's VIRUS never hide: they stay targets.
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	var w := CardFoes.spawn(KitStage.ELITE, mid + Vector2(-250, 0), 2) as Node2D
	var v := CardFoes.spawn("boss", mid + Vector2(250, 0), 1) as Node2D
	await wait_physics_frames(3)
	assert_true(_targetable(w), "the WARDEN never hides")
	assert_true(_targetable(v), "the VIRUS never hides")
	assert_eq(_picks(w.global_position + Vector2(0, 60))["auto_fire"], w, "Auto-fire aims at the WARDEN")
	assert_eq(_picks(v.global_position + Vector2(0, 90))["auto_fire"], v, "Auto-fire aims at the VIRUS")


# --- 2. the floor keeps its drops ------------------------------------------------------------------

## A room next to nothing in particular: the first one that is not the one shown nor the boss's.
func _other_room() -> int:
	for i in game.stage.rooms.size():
		if i != game.current and game.stage.rooms[i].kind != StageRoom.BOSS:
			return i
	return -1


func _floor_pickups() -> Array[Pickup]:
	var out: Array[Pickup] = []
	for e in get_tree().get_nodes_in_group(&"pickup"):
		if e is Pickup and not e.is_queued_for_deletion() and (e as Pickup).weapon_id != CardGame.KEY:
			out.append(e as Pickup)
	return out


func _spots(list: Array[Pickup]) -> Array:
	var out: Array = []
	for p in list:
		out.append([String(p.pickup_kind), p.position.round(), p.serial])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) < int(b[2]))
	return out


func test_bits_hearts_and_a_gun_stay_in_their_room_until_taken() -> void:
	await _boot(1)
	await _clear()
	var home := game.current
	var fr := StageRoom.floor_rect()
	game.player.global_position = fr.position + Vector2(40, 40)   # far from the drops: nothing is pulled
	var mid := fr.get_center()
	game.drop_bits(mid, 5, 60.0)
	game.drop_heart(mid + Vector2(120, 0))
	game.floor_guns.place("shotgun", home, mid + Vector2(-160, 40))
	await wait_physics_frames(3)
	var before := _spots(_floor_pickups())
	assert_eq(before.size(), 6, "five bits and a heart on the floor")
	var heart_age := 0.0
	for p in _floor_pickups():
		if p.pickup_kind == &"heal":
			heart_age = p.age
	var away := _other_room()
	game.enter_room(away, "")
	await wait_physics_frames(3)
	assert_eq(_floor_pickups().size(), 0, "another room: none of them")
	game.enter_room(home, "")
	await wait_physics_frames(1)
	game.player.global_position = fr.position + Vector2(40, 40)
	var after := _floor_pickups()
	assert_eq(_spots(after), before, "back: every bit and the heart lie where they were")
	for p in after:
		if p.pickup_kind == &"heal":
			assert_almost_eq(p.age, heart_age, 0.2, "the heart's clock stopped while the player was away")
	assert_eq(game.floor_guns.count_in(home), 1, "the gun waits too")
	assert_eq(Vector2(game.floor_guns.guns[0]["spot"]), mid + Vector2(-160, 40), "where it lay")
	# Take one bit: it is gone for good.
	var bits0 := game.bits
	var taken := after[0]
	taken.global_position = game.player.global_position
	await wait_physics_frames(2)
	assert_gt(game.bits, bits0, "a bit was taken")
	game.enter_room(away, "")
	await wait_physics_frames(2)
	game.enter_room(home, "")
	await wait_physics_frames(1)
	assert_eq(_floor_pickups().size(), 5, "the taken bit does not come back; the others do")
	# Re-entering twice in one frame keeps them (no loss, no duplicates).
	game.enter_room(away, "")
	game.enter_room(home, "")
	await wait_physics_frames(1)
	assert_eq(_floor_pickups().size(), 5, "no duplicate, nothing lost")


func test_the_next_stage_forgets_the_last_stages_drops() -> void:
	await _boot(1)
	await _clear()
	var home := game.current
	var fr := StageRoom.floor_rect()
	game.player.global_position = fr.position + Vector2(40, 40)
	game.drop_bits(fr.get_center(), 4, 60.0)
	game.floor_guns.place("shotgun", home, fr.get_center() + Vector2(-160, 40))
	await wait_physics_frames(3)
	game.enter_room(_other_room(), "")
	await wait_physics_frames(2)
	assert_true(game.get(&"floor_items") is Dictionary and not (game.get(&"floor_items") as Dictionary).is_empty(), "the room's bits are kept")
	game.next_stage()
	await wait_physics_frames(3)
	assert_true(game.get(&"floor_items") is Dictionary and (game.get(&"floor_items") as Dictionary).is_empty(), "a new stage: no room remembers the last stage's bits")
	assert_eq(_floor_pickups().size(), 0, "none on its floor")
	assert_eq(game.floor_guns.guns.size(), 0, "nor guns")
	if home != game.current:
		game.enter_room(home, "")
		await wait_physics_frames(2)
		assert_eq(_floor_pickups().size(), 0, "the old room's index holds nothing")


func test_bits_dropped_in_the_frame_the_player_walks_out_stay_in_their_room() -> void:
	await _boot(1)
	await _clear()
	var home := game.current
	var fr := StageRoom.floor_rect()
	game.player.global_position = fr.position + Vector2(40, 40)
	game.drop_bits(fr.get_center(), 3, 60.0)   # they enter the tree at the frame's end
	var away := _other_room()
	game.enter_room(away, "")
	await wait_physics_frames(3)
	assert_eq(_floor_pickups().size(), 0, "they do not land in the next room")
	game.enter_room(home, "")
	await wait_physics_frames(1)
	assert_eq(_floor_pickups().size(), 3, "they lie in the room they fell in")
