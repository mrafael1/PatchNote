class_name SkyStrike
extends Node2D
## M163 (mockup v61): something lands on a marked spot. A dotted ring of radius `r` shows for
## `tell` seconds (it fills as the time runs), then the player within `r` of it takes a heart.
## Used by FUSE (its spark ring after it dies) and UPLINK (its shot from the sky). No dice.

const PX := 3.0

var r := 42.0
var tell := 1.0
var ramp := "gold"
var left := 1.0
var hits := 0                ## (tests) set on the caller's counter too
var on_hit := Callable()


static func at(parent: Node, pos: Vector2, p_r: float, p_tell: float, p_ramp := "gold", p_on_hit := Callable()) -> SkyStrike:
	var s := SkyStrike.new()
	s.r = p_r
	s.tell = maxf(p_tell, 0.05)
	s.left = s.tell
	s.ramp = p_ramp
	s.on_hit = p_on_hit
	s.position = pos
	s.z_index = -2
	s.add_to_group(&"sky_strike")
	parent.add_child(s)
	return s


func _physics_process(delta: float) -> void:
	left -= delta
	queue_redraw()
	if left > 0.0:
		return
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p != null and p.global_position.distance_to(global_position) <= r:
		var pm := Component.find(p, Mover) as Mover
		var hp := Component.find(p, Health) as Health
		if hp != null and not (pm != null and pm.is_airborne()) and hp.take(DamageInfo.make(1.0, &"slam", &"enemy", global_position)):
			hits += 1
			if on_hit.is_valid():
				on_hit.call()
	KitFx.play(get_parent(), "fx_spark", global_position, 20.0)
	if not SaveGame.reduce_flashing():
		KitFx.ring(get_parent(), global_position, int(r / PX), ramp)
	queue_free()


func _draw() -> void:
	var u := clampf(1.0 - left / tell, 0.0, 1.0)
	draw_circle(Vector2.ZERO, r * u, KitArt.alpha(KitArt.c(ramp, 2), 0.3))
	var n := maxi(12, int(r / 4.0))
	for i in n:
		var a := TAU * i / n
		var d := (Vector2(cos(a), sin(a)) * r / PX).round() * PX
		draw_rect(Rect2(d - Vector2(PX, PX), Vector2(PX, PX) * 2.0), KitArt.c(ramp, 4 if i % 2 == 0 else 3))
