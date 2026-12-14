extends CardModule
## SWARM (RISK): a fight room holds more enemies (its common enemies times
## Tuning.card_swarm_count: each extra one is a copy of one of the room's, on a tile beside it:
## no draw), each weaker (HP times Tuning.card_swarm_hp, to a whole point). More kills, so more
## bits and more of whatever kills feed.
## Ejected: rooms come in at their own count again; what the kills gave stays.
## M74 states: PROTOTYPE as above; 1.0 the extra enemies pay double bits; OVERCLOCKED an extra
## enemy pops in a small blast when it dies (Tuning.card_swarm_blast_*: it hurts enemies only).
## M102: every common enemy of the room is the horde (x1.5 in number, HP x0.75, drawn smaller with
## a mint mark); 1.0 every horde kill pays double; overclocked every horde enemy pops, and the pops
## chain (each enemy once).
## M74f: each extra arrives through a short beat from this widget (CardGame.transform_fx): a
## ghost until the spark lands, inactive for that half second.
## M77d EVOLVED (Evolve overclocked): an extra fights FOR the player for Tuning.card_evo_ally_s
## after it spawns: it stands still (its own attack is off; out of the physics, so nothing hits it
## and it touches no one), with a lime ring at its feet, and shoots the nearest other enemy every
## Tuning.card_evo_ally_fire_s with a player shot (Tuning.card_evo_ally_damage; no bullet mods).
## Then the ring goes and it turns hostile. A small lime sign as it joins.
## M129 PATIENT ZERO (with Mutation, card-wide, while a room rule is on): the rule infects the horde:
## each horde enemy's death stuns the nearest other horde enemy within Tuning.card_zero_reach for
## card_zero_stun_s (its body stops, stars over it, a red ring). A stun kills nothing, so it never
## chains by itself; a pop (overclocked) that kills passes it on again.

const ALLY := &"card_ally"
const PROJECTILE := preload("res://entities/projectile.tscn")

const META := &"card_swarm"
const EXTRA := &"card_swarm_extra"   ## an enemy this module added
const POPPED := &"card_swarm_popped" ## M102: a horde enemy that paid and popped (once)
const NEAR: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1),
	Vector2i(1, -1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2)]

var extra := 0               ## enemies it added to the room shown now
var added := 0               ## ...and in all
var bonus_bits := 0          ## bits the extras paid on top (1.0)
var pops := 0                ## extras that popped (overclocked)
var allied := 0              ## M77d: extras that fought for the player (evolved)
var turned := 0              ## ...and turned hostile after
var ally_shots := 0
var _allies := {}            ## enemy -> [game seconds it turns, seconds to its next shot]
var infected := 0            ## M129 PATIENT ZERO: horde enemies a death stunned
var _sick := {}              ## ...enemy -> game seconds its stun ends


func on_slot() -> void:
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		on_enemy_spawned(e)


## How many enemies come on top of `n`.
static func extra_for(n: int) -> int:
	return maxi(0, roundi(n * (Tuning.card_swarm_count - 1.0)))


func on_room_entered(room: StageRoom) -> void:
	extra = 0
	if room.cleared or room.kind == StageRoom.BOSS:
		return
	var commons: Array = []
	var taken := {}
	for s: Array in room.spawns:
		taken[Vector2i(int(s[1]), int(s[2]))] = true
		if String(s[0]) in CardFoes.IDS:
			commons.append(s)
	if commons.is_empty():
		return
	for i in extra_for(commons.size()):
		var src: Array = commons[i % commons.size()]
		var at := Vector2i(int(src[1]), int(src[2]))
		var foe_key := "swarm%d" % i
		var dead := room.killed.has(foe_key)   # M97: killed on an earlier visit
		for off in NEAR:
			var c := at + off
			if taken.has(c) or not _floor(room, c):
				continue
			taken[c] = true
			if dead:
				break
			var foe := CardFoes.spawn(String(src[0]), StageRoom.tile_center(c.x, c.y))
			if foe != null:
				foe.set_meta(EXTRA, true)
				foe.set_meta(CardGame.SPAWN_KEY, foe_key)
				extra += 1
				added += 1
			break


## M102 (owner 2026-12-09): every horde enemy (META: the room's common enemies, originals and extras)
## pays double bits at 1.0 and pops at overclocked. A pop can kill another horde enemy, whose own pop
## follows: the chain ends because each enemy pops once (POPPED).
func on_enemy_died(enemy: Node) -> void:
	if not enemy.has_meta(META) or enemy.has_meta(POPPED) or not (enemy is Node2D):
		return
	var at := (enemy as Node2D).global_position
	_infect(enemy, at)   # M129 PATIENT ZERO
	enemy.set_meta(POPPED, true)
	enemy.remove_meta(EXTRA)
	if state >= ONE:
		bonus_bits += Tuning.card_bits_per_kill
		game.drop_bits(at, Tuning.card_bits_per_kill, 18.0)
		game.reward_fx(id, Tuning.card_bits_per_kill)
	if state >= OVERCLOCKED:
		pops += 1
		_pop(at)


## M102: a horde pop hurts enemies only, and never the evolved Swarm's allies (they stand beside the
## originals they were copied from): they are out of the enemy group for the blast's one call.
func _pop(at: Vector2) -> void:
	var spared := allies()
	for a: Node in spared:
		a.remove_from_group(&"enemy")
	Explosion.blast(at, Tuning.card_swarm_blast_radius, Tuning.card_swarm_blast_damage, Tuning.card_swarm_blast_knockback,
			&"blast", &"", false)
	for a: Node in spared:
		a.add_to_group(&"enemy")


## M102: a horde enemy reads as one: drawn smaller (Tuning.card_swarm_px) with a mint mark over it.
func _mark(enemy: Node, on: bool) -> void:
	var kit := enemy.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.horde = on
		if not kit.crown:
			kit.px = Tuning.card_swarm_px if on else KitActor.PX


static func _floor(room: StageRoom, c: Vector2i) -> bool:
	if c.x < 2 or c.x > StageRoom.cols - 3 or c.y < 3 or c.y > StageRoom.rows - 3:
		return false
	for b: Array in room.blocks:
		if Rect2i(b[0], b[1], b[2], b[3]).has_point(c):
			return false
	return true


func on_enemy_spawned(enemy: Node) -> void:
	if enemy.has_meta(META) or enemy.get(&"card_plain") == true:
		return
	enemy.set_meta(META, true)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		h.base_max_hp = maxf(1.0, roundf(h.base_max_hp * Tuning.card_swarm_hp))
	_mark(enemy, true)
	if enemy.has_meta(EXTRA):
		# M74f: an extra comes in as a ghost; a spark from the widget makes it real (it is
		# inactive for that half second).
		game.transform_fx(self, enemy, true)
		if evolved():
			_ally(enemy)


## M77d evolved: `enemy` (an extra) fights for the player for a while.
func _ally(enemy: Node) -> void:
	enemy.set_meta(ALLY, true)
	_allies[enemy] = [RunState.game_time + Tuning.card_evo_ally_s, Tuning.card_evo_ally_fire_s * 0.5]
	allied += 1
	var kit := enemy.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.ally = true
		# M77d review: the body is out of processing while it is an ally; its kit is not, so the
		# white frame of its arrival (and of a blast) clears and it does not stand frozen white.
		kit.process_mode = Node.PROCESS_MODE_PAUSABLE
		kit.queue_redraw()
	if enemy is Node2D:
		evo_sign((enemy as Node2D).global_position + Vector2(0, -40))


## The extras fighting for the player now (tests).
func allies() -> Array[Node]:
	var out: Array[Node] = []
	for e: Variant in _allies.keys():
		if is_instance_valid(e):
			out.append(e)
	return out


## M129 PATIENT ZERO: horde enemy `dead` died at `at`: the nearest other horde enemy is stunned.
func _infect(dead: Node, at: Vector2) -> void:
	if not game.card.has_combo(CardCombos.PATIENT_ZERO):
		return
	var mut := game.card.module("mutation")
	if mut == null or String(mut.get(&"rule")) == "":
		return
	var best: Node2D = null
	var best_d := Tuning.card_zero_reach
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or foe == dead or not foe.has_meta(META) or foe.has_meta(POPPED) or not EnemyCommon.targetable(foe):
			continue
		if foe.has_meta(ALLY) or foe.has_meta(&"card_transforming") or _sick.has(foe):
			continue
		var d := foe.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = foe
	if best == null:
		return
	infected += 1
	if best.process_mode != Node.PROCESS_MODE_DISABLED:
		best.process_mode = Node.PROCESS_MODE_DISABLED
		_sick[best] = RunState.game_time + Tuning.card_zero_stun_s
		var kit := best.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.set(&"stunned", true)
			kit.queue_redraw()
	if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
		KitFx.ring(game.world, best.global_position, 8, "red")
	game.combo_fired(CardCombos.PATIENT_ZERO, "mutation")


## M129: the enemies PATIENT ZERO holds still now (tests).
func sick() -> Array[Node]:
	var out: Array[Node] = []
	for e: Variant in _sick.keys():
		if is_instance_valid(e):
			out.append(e)
	return out


func _tick_sick() -> void:
	for e: Variant in _sick.keys():   # untyped: a stunned enemy can be freed (killed) meanwhile
		if not is_instance_valid(e):
			_sick.erase(e)
		elif RunState.game_time >= float(_sick[e]):
			_cure(e)


func _cure(e: Variant) -> void:
	_sick.erase(e)
	if is_instance_valid(e):
		var n := e as Node
		if n.process_mode == Node.PROCESS_MODE_DISABLED and not n.has_meta(&"card_transforming") and not n.has_meta(ALLY):
			n.process_mode = Node.PROCESS_MODE_INHERIT
		var kit := n.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.set(&"stunned", false)


func tick(delta: float) -> void:
	if not _sick.is_empty():
		_tick_sick()
	if _allies.is_empty():
		return
	for e: Variant in _allies.keys():   # untyped: an ally can be freed meanwhile
		if not is_instance_valid(e) or (e as Node).is_queued_for_deletion():
			_allies.erase(e)
			continue
		var n := e as Node2D
		var v: Array = _allies[e]
		if RunState.game_time >= float(v[0]):
			_turn(n)
			continue
		if not n.has_meta(&"card_transforming"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
		v[1] = float(v[1]) - delta
		if float(v[1]) <= 0.0:
			v[1] = Tuning.card_evo_ally_fire_s
			_ally_fire(n)


## The ally's time is up: it turns hostile.
func _turn(n: Node2D) -> void:
	_allies.erase(n)
	if n.has_meta(ALLY):
		n.remove_meta(ALLY)
	if n.process_mode == Node.PROCESS_MODE_DISABLED and not n.has_meta(&"card_transforming"):
		n.process_mode = Node.PROCESS_MODE_INHERIT
	var kit := n.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.ally = false
		kit.process_mode = Node.PROCESS_MODE_INHERIT
		kit.queue_redraw()
	turned += 1


func _release_all() -> void:
	for e: Variant in _allies.keys():
		if is_instance_valid(e):
			_turn(e as Node2D)
	_allies = {}


func on_evolved(on: bool) -> void:
	if not on:
		_release_all()


func on_eject() -> void:
	for e: Variant in _sick.keys():
		_cure(e)
	_release_all()
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if e.has_meta(META):
			_mark(e, false)   # M102: the horde's look goes with it (its HP stays)


## One player shot from ally `n` at the nearest other enemy (none near: it holds its fire).
func _ally_fire(n: Node2D) -> void:
	var best: Node2D = null
	var best_d := Tuning.card_piggy_range * 1.6
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == n or not EnemyCommon.targetable(foe) or foe.has_meta(ALLY):
			continue
		var d := foe.global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = foe
	if best == null:
		return
	var from := n.global_position + Vector2(0, -10)
	var dir := (best.global_position - from).normalized()
	if dir == Vector2.ZERO:
		return
	var shot := RunState.spawn(PROJECTILE, from + dir * 20.0, {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": dir * Tuning.card_piggy_speed, &"damage": Tuning.card_evo_ally_damage, &"size": 0.7, &"source_patch": &"card_swarm"})
	if shot != null:
		ally_shots += 1


func widget_state() -> Dictionary:
	return {"n": mini(20, game.enemies_left()), "extra": mini(9, extra)}
