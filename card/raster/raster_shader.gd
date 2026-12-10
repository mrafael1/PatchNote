extends RasterFoe
## M110a SHADER (`shader`; v21 stages_design.md 3): a gradient ball with a brush arm, on a spy's
## walk (it keeps its distance) with no gun. Every Tuning.raster_shader_every seconds it lifts its
## brush (raster_shader_tell x kernel_tell: a dotted magenta line to its pick) and paints the
## nearest other enemy within raster_shader_range that has no bubble: a checker bubble that eats
## one hit of the player's (RasterFoe.paint). It never paints itself or another shader's bubble
## twice; with nobody to paint it waits. Fixed cycles: no draws.

enum Paint { ROAM, TELL }
const KEEP := 6.0 * Tuning.TILE
const RETRY := 0.5

var paint_state: Paint = Paint.ROAM
var paints := 0                      ## bubbles painted (tests)
var pick: Node2D = null              ## the enemy it is painting
var _left := 0.0


func _init() -> void:
	super()
	heap_kind = "shader"
	card_look = "shader"


func _ready() -> void:
	super()
	_left = Tuning.raster_shader_every * 0.3


## The nearest enemy it may paint (null: none): never itself, a body already painted, a thread or
## an echo (`card_plain`), a boss or an elite; ties by spawn order.
func nearest() -> Node2D:
	var best: Node2D = null
	var best_d := Tuning.raster_shader_range
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n == self or n.is_queued_for_deletion() or not EnemyCommon.targetable(n) or painted(n):
			continue
		if n.get(&"card_plain") == true or n.get(&"card_boss") == true or n.get(&"card_elite") == true or n.has_meta(&"card_ally"):
			continue
		var d := n.global_position.distance_to(global_position)
		if d < best_d:
			best = n
			best_d = d
	return best


func brush() -> Vector2:
	return global_position + Vector2(18, -30)


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	_left -= delta
	match paint_state:
		Paint.ROAM:
			keep_off(to_player, distance, KEEP, Tuning.raster_shader_speed)
			if _left <= 0.0:
				pick = nearest()
				if pick == null:
					_left = RETRY
				else:
					paint_state = Paint.TELL
					_left = ktell(Tuning.raster_shader_tell)
		Paint.TELL:
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.raster_shader_tell), 0.001), 0.05, 1.0)
			if not is_instance_valid(pick) or pick.is_queued_for_deletion():
				visual.telegraph = 0.0
				paint_state = Paint.ROAM
				_left = RETRY
			elif _left <= 0.0:
				visual.telegraph = 0.0
				if paint(pick):
					paints += 1
				pick = null
				paint_state = Paint.ROAM
				_left = Tuning.raster_shader_every
	visual.rim = 0.0
	return true


func raster_marks() -> Array[Dictionary]:
	if paint_state == Paint.TELL and is_instance_valid(pick):
		return [{"kind": "paint", "from": brush(), "to": pick.global_position}]
	return []
