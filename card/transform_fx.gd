class_name TransformFx
extends Node2D
## M74f (owner 2026-12-03): Swarm and Champion turn enemies into extras / champions with a short
## beat from the module's widget on the tower to the enemy: a spark travels along a dotted trail
## (TRAVEL seconds), then the enemy transforms with a quick white flash and a ring in the
## module's colour (FLASH seconds). LIFE in all, about half a second.
## Never negative for the player: nothing pauses, the player keeps moving and shooting, and the
## enemy being transformed is inactive the whole time (its processing is off: it neither moves
## nor attacks nor touches; Slow motion's time stop picks it up again afterwards if it runs). A
## Swarm extra is a faint ghost until the spark lands. `on_arrive` runs when the spark lands (the
## champion's crown and size; it gets the enemy). Game time (it pauses with the game). Under reduce_flashing the
## game makes none: the change is just there (CardGame.transform_fx).

const TRAVEL := 0.3
const FLASH := 0.2
const LIFE := TRAVEL + FLASH
const GHOST := 0.35          ## a Swarm extra's alpha until the spark lands

var game: CardGame
var enemy: Node2D
var from := Vector2.ZERO     ## the widget's middle (art px of the frame)
var ramp := "red"            ## the module's colour
var ghost := false           ## a Swarm extra: faint until the spark lands
var on_arrive := Callable()   ## called with the enemy when the spark lands (if it still stands)
var age := 0.0               ## game seconds
var arrived := false
var _froze := false
var _to := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 9
	if is_instance_valid(enemy):
		enemy.set_meta(&"card_transforming", true)
		if enemy.process_mode != Node.PROCESS_MODE_DISABLED:
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
			_froze = true
		if ghost:
			_kit_alpha(GHOST)
	_to = _target()


## The enemy's middle on the art frame (where the spark goes); its last place once it is gone.
func _target() -> Vector2:
	if is_instance_valid(enemy) and game != null:
		return Vector2(game.room_at) + (enemy.global_position / CardGame.WORLD_PX).round() + Vector2(0, -6)
	return _to


func _kit_alpha(a: float) -> void:
	var kit := enemy.get_node_or_null(^"Kit") as CanvasItem if is_instance_valid(enemy) else null
	if kit != null:
		kit.modulate.a = a


## The spark's place now (art px of the frame).
func spark_at() -> Vector2:
	var u := clampf(age / TRAVEL, 0.0, 1.0)
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	var mid := from.lerp(_to, 0.5) + Vector2(0, -24)
	return from.lerp(mid, e).lerp(mid.lerp(_to, e), e).round()


func _process(delta: float) -> void:
	age += delta
	_to = _target()
	if not arrived and age >= TRAVEL:
		_arrive()
	if age >= LIFE:
		finish()
		return
	queue_redraw()


func _arrive() -> void:
	arrived = true
	if ghost:
		_kit_alpha(1.0)
	var kit := enemy.get_node_or_null(^"Kit") as KitActor if is_instance_valid(enemy) else null
	if kit != null:
		kit.set(&"_flash", KitActor.FLASH_TIME)   # its white hit frame (held while it is inactive)
		kit.queue_redraw()
	if on_arrive.is_valid() and is_instance_valid(enemy):
		on_arrive.call(enemy)
		if kit != null:
			kit.queue_redraw()


## The beat ends: the enemy is active again (also when the room is left early).
func finish() -> void:
	if not arrived:
		_arrive()
	if is_instance_valid(enemy):
		enemy.remove_meta(&"card_transforming")
		if _froze and enemy.process_mode == Node.PROCESS_MODE_DISABLED:
			enemy.process_mode = Node.PROCESS_MODE_INHERIT
	_froze = false
	queue_free()


func _exit_tree() -> void:
	if _froze and is_instance_valid(enemy) and enemy.process_mode == Node.PROCESS_MODE_DISABLED:
		enemy.process_mode = Node.PROCESS_MODE_INHERIT
		_froze = false


func _draw() -> void:
	var r := KitArt.ramp(ramp)
	if not arrived:
		# The trail: dots back along the path, then the spark (a white core in the module's colour).
		var p := spark_at()
		for i in 6:
			var back := maxf(0.0, age - (i + 1) * 0.025)
			var u := clampf(back / TRAVEL, 0.0, 1.0)
			var e := 1.0 - (1.0 - u) * (1.0 - u)
			var mid := from.lerp(_to, 0.5) + Vector2(0, -24)
			var q := from.lerp(mid, e).lerp(mid.lerp(_to, e), e).round()
			draw_rect(Rect2(q, Vector2(1, 1)), r[4] if i < 3 else r[2])
		draw_rect(Rect2(p - Vector2(2, 1), Vector2(5, 3)), r[3])
		draw_rect(Rect2(p - Vector2(1, 2), Vector2(3, 5)), r[3])
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
		return
	# Landed: a ring opening round the enemy, white then the module's colour.
	var v := clampf((age - TRAVEL) / FLASH, 0.0, 1.0)
	var rad := 6.0 + v * 10.0
	for i in 16:
		var a := i * TAU / 16.0
		draw_rect(Rect2((_to + Vector2(cos(a), sin(a) * 0.8) * rad).round(), Vector2(1, 1)), Color.WHITE if v < 0.35 else r[4 if i % 2 == 0 else 3])
