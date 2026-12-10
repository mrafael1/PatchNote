class_name NetworkFoe
extends KernelFoe
## M111a (v21 stages_design.md 4): what stage 5's enemies share on top of KernelFoe. Their numbers
## are Tuning.network_<kind>_* (the rest falls back to the chaser's), their tells keep THE KERNEL's
## length (KernelFoe.ktell: the tell time is frozen from stage 3 on), and their shots are hollow
## rings (the stage's shot shape: round, square, diamond, triangle, ring). Fixed cycles on
## spawn-time parameters: no stream draws beyond the walker's own spawn draw.
## What NetworkMarks draws on the floor under the bodies: `network_marks()` ([{kind: "echo"
## (points, u), "beam" (from, to, live), "ghost" (at, frame, flip), "front" (at, dir),
## "spark" (at)}]).


func _init() -> void:
	tune_root = "network"


## A hollow ring from `from` along `dir` (Tuning.network_ring_speed unless given).
static func ring_at(from: Vector2, dir: Vector2, speed := -1.0, out := 20.0) -> Node:
	var shot := CardFoes.shoot(from, dir, speed if speed > 0.0 else Tuning.network_ring_speed, out)
	if shot != null:
		shot.set_meta(&"card_ring", true)
	return shot


func ring(dir: Vector2, speed := -1.0, out := 20.0) -> Node:
	return ring_at(global_position, dir, speed, out)


func network_marks() -> Array[Dictionary]:
	return []
