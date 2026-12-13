class_name EnemyCommon
extends RefCounted
## Helpers shared by the enemy scripts.


## Soft push away from nearby enemies. Enemy bodies do not collide with each other.
## M45b: a path session reads the spatial hash (SeparationGrid); everything else keeps the
## O(n^2) loop below, statement for statement.
static func separation(me: Node2D) -> Vector2:
	if SeparationGrid.active():
		return SeparationGrid.push(me)
	return separation_all(me)


## The legacy loop: every enemy against every other (Stage 1, the v6 loop; tests compare).
static func separation_all(me: Node2D) -> Vector2:
	var push := Vector2.ZERO
	var radius := Tuning.enemy_separation_radius
	for other in me.get_tree().get_nodes_in_group(&"enemy"):
		if other == me:
			continue
		var away: Vector2 = me.global_position - (other as Node2D).global_position
		var dist := away.length()
		if dist > 0.01 and dist < radius:
			push += away / dist * (1.0 - dist / radius)
	return push


## Resize an enemy's collision shape and visual. The shape is duplicated first
## because scenes share one shape resource between instances.
static func apply_size(me: Node, mult: float) -> void:
	if is_equal_approx(mult, 1.0):
		return
	var cs := me.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs and cs.shape is RectangleShape2D:
		var shape := cs.shape.duplicate() as RectangleShape2D
		shape.size *= mult
		cs.shape = shape
	var visual := me.get_node_or_null("Visual") as RectVisual
	if visual:
		visual.size *= mult


## The rule edits' live size (PLAN v8 1.4): scales the collision shape and the visual
## by rules.enemy_scale_mult, exactly back to 1. me keeps the scale it applied in
## `_rule_scale`. At 1.0 it never writes (the legacy loop is untouched).
static func follow_scale(me: Node) -> void:
	var m := RunState.rules.enemy_scale_mult
	if is_equal_approx(m, float(me.get(&"_rule_scale"))):
		return
	me.set(&"_rule_scale", m)
	var cs := me.get_node_or_null("CollisionShape2D") as Node2D
	if cs:
		cs.scale = Vector2.ONE * m
	var visual := me.get_node_or_null("Visual") as Node2D
	if visual:
		visual.scale = Vector2.ONE * m


## The contact telegraph (PLAN v5 2.2): 0 while the walker is more than
## Tuning.contact_warn_range tiles beyond its contact reach, then from a faint rim
## (0.05) up to 1 at contact. gap = centre distance minus the contact reach.
static func contact_warning(gap: float) -> float:
	var warn := Tuning.contact_warn_range * Tuning.TILE
	if gap >= warn:
		return 0.0
	return clampf(1.0 - gap / warn, 0.05, 1.0)


## M107 (owner 2026-12-09: "shooters should stay away and shoot"; "hold position is the most
## important one"): what a ranged enemy does about its distance. APPROACH only when it cannot see
## the player or the player is beyond `reach`; BACK when closer than `near`; else HOLD (it stays
## put, strafing a little). No stream.
enum Keep { HOLD, APPROACH, BACK }
static func keep(me: Node2D, to_player: Vector2, near: float, reach: float) -> Keep:
	var distance := to_player.length()
	if distance > reach or ray_hits_world(me, me.global_position, me.global_position + to_player):
		return Keep.APPROACH
	if distance < near:
		return Keep.BACK
	return Keep.HOLD


## M107: the way a spy or a pointer runs from the player (`away`: unit, from the player): of 8
## directions, the one most away from the player with 2 tiles of open floor ahead (no wall), so
## it does not pin itself in a corner; none open: straight away. No stream.
static func run_dir(me: Node2D, away: Vector2) -> Vector2:
	var best := away
	var best_score := -2.0
	for i in 8:
		var d := Vector2.RIGHT.rotated(TAU * i / 8.0)
		var score := d.dot(away)
		if score < -0.1 or score <= best_score:
			continue
		if ray_hits_world(me, me.global_position, me.global_position + d * 2.0 * Tuning.TILE):
			continue
		best = d
		best_score = score
	return best


static func ray_hits_world(me: Node2D, from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, Tuning.LAYER_WORLD)
	return not me.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## The player's body (what contact, charges and blasts hurt).
static func find_player(me: Node) -> Node2D:
	return me.get_tree().get_first_node_in_group(&"player") as Node2D


## M77d: what an enemy walks, aims and winds up at: while the card run's Teleport (evolved) leaves
## a decoy (group "card_decoy") it is the decoy, else the player. Steering and aim only: every
## hit is still checked against find_player (the review: a decoy took no hit, so a chaser on top
## of the player hurt no one). Nothing else is ever in that group, so every other mode reads the
## player as before.
static func find_target(me: Node) -> Node2D:
	if asleep(me):
		return null   # M105: not aggroed yet: no target, so no walk at the player and no attack
	var decoy := me.get_tree().get_first_node_in_group(&"card_decoy") as Node2D
	if decoy != null:
		return decoy
	return find_player(me)


## M105 (owner 2026-12-09, as in Enter the Gungeon): an enemy the room spawned as the player came
## in goes about its business until SLEEP_META's game time (Tuning.card_aggro_delay after the
## entry), or until it is hurt. CardGame sets the meta; nothing else sleeps (bosses, tests' spawns).
const SLEEP_META := &"card_sleep_until"
## M120.2: the training ground's targets (CardTraining): asleep for good, shots never wake them,
## and they do not sway.
const TRAINING_META := &"card_training"


static func asleep(me: Node) -> bool:
	if me != null and me.has_meta(TRAINING_META):
		return true
	if me == null or not me.has_meta(SLEEP_META):
		return false
	if RunState.game_time >= float(me.get_meta(SLEEP_META)):
		me.remove_meta(SLEEP_META)
		return false
	var h := Component.find(me, Health) as Health
	if h != null and h.hp_ratio < 1.0:
		me.remove_meta(SLEEP_META)   # shot: it wakes at once
		return false
	return true


## M105: a sleeping enemy's idle life: a slow sway left and right around where it stands (its own
## phase from its spawn tile, no stream). Zero when awake.
static func idle_wish(me: Node) -> Vector2:
	if not asleep(me) or me.has_meta(TRAINING_META):
		return Vector2.ZERO
	var ph := float(me.get_meta(&"card_idle_phase", 0.0))
	return Vector2(cos(RunState.game_time * Tuning.card_idle_rate + ph), 0.0) * Tuning.card_idle_wish


## M79d: whether the player's targeting (auto-aim, homing, hooks, chains, a shot's hit) may pick
## `n`: a live node that does not say otherwise. A boss part that hides (DEFRAG's head in its pile
## and in phase 3) answers `targetable()` false; it stays an "enemy" for everything else (the
## boss bar, the marks, the room's clear).
static func targetable(n: Node) -> bool:
	if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
		return false
	return not n.has_method(&"targetable") or bool(n.call(&"targetable"))
