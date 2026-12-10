class_name SourceNull
extends SourceFoe
## M112a NULL (`null`; v21 stages_design.md 5): a hole in the floor showing the "no texture"
## checker under a dashed white ring. It drifts a tile a second in a straight line and bounces
## off the walls (its first way from its spawn tile: no draw). Every shot inside its ellipse
## (Tuning.source_null_rx x source_null_ry) is erased, the enemies' and the player's: it is cover
## and it is in the way. It is walkable: no contact, no body in the player's way, nothing can
## target it, nothing hurts it. It closes (dies, with no bits and in no tally)
## Tuning.source_null_close seconds after the last other enemy of the room fell. Fixed cycles:
## no draws.

const WAYS: Array[float] = [0.6, 2.3, 3.8, 5.5]   ## its first way by its spawn tile (radians)
const POP_S := 0.2

var way := Vector2.RIGHT             ## where it drifts (a unit vector)
var erased := 0                      ## shots it erased (tests)
var pops: Array[Dictionary] = []     ## [{at, t}] a shot just erased (SourceMarks draws a puff)
var closing := -1.0                  ## seconds left before it closes (< 0: the room still fights)
var kit_ground := 36.0               ## KitActor: the sprite is centred on the body (a hole, not a standing thing)
var kit_flat := true                 ## ...and casts no shadow


func _init() -> void:
	super()
	heap_kind = "null"
	card_look = "nullhole"
	card_no_bits = true
	card_plain = true
	floats = true


func _ready() -> void:
	super()
	z_index = -3                     # on the floor: every body walks over it
	collision_layer = 0              # no shot, hook or body meets it: the ellipse does the erasing
	health.guard = func(_info: DamageInfo) -> bool: return true
	way = Vector2.from_angle(WAYS[posmod(int(global_position.x / Tuning.TILE) + int(global_position.y / Tuning.TILE), WAYS.size())])


## M79d (EnemyCommon.targetable): never a target.
func targetable() -> bool:
	return false


func _shows_rim() -> bool:
	return false


## True when `p` (world px) is inside the hole.
func holds(p: Vector2) -> bool:
	var d := p - global_position
	var rx := Tuning.source_null_rx
	var ry := Tuning.source_null_ry
	return (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) <= 1.0


## Erases every shot inside the hole now. Returns how many.
func erase() -> int:
	var n := 0
	for group: StringName in [&"enemy_projectile", &"player_projectile"]:
		for s in get_tree().get_nodes_in_group(group):
			var shot := s as Node2D
			if shot != null and not shot.is_queued_for_deletion() and holds(shot.global_position):
				pops.append({"at": shot.global_position, "t": 0.0})
				shot.queue_free()
				n += 1
	erased += n
	return n


## The room's other enemies still standing (not a NULL, not the player's ally).
func others() -> int:
	var n := RunState.pending_count(&"enemy")
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e == self or e.is_queued_for_deletion() or e is SourceNull or e.has_meta(&"card_ally"):
			continue
		n += 1
	return n


func _before_tick(delta: float) -> bool:
	for p in pops.duplicate():
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) > POP_S:
			pops.erase(p)
	erase()
	# The drift: straight on, a mirror bounce off what it meets.
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if way.dot(n) < 0.0:
			way = way.bounce(n).normalized()
	mover.speed = Tuning.source_null_speed * RunState.rules.enemy_speed_mult
	mover.wish = way
	visual.rim = 0.0
	visual.telegraph = 0.0
	# It closes once the room is otherwise clear.
	if others() > 0:
		closing = -1.0
	else:
		closing = Tuning.source_null_close if closing < 0.0 else closing - delta
		if closing <= 0.0 and not health.dead:
			health.kill(DamageInfo.make(999.0, &"chain", &"enemy", global_position))
	return true


func source_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in pops:
		out.append({"kind": "pop", "at": p["at"], "u": clampf(float(p["t"]) / POP_S, 0.0, 1.0)})
	return out
