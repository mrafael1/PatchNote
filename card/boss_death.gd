class_name BossDeath
extends Node2D
## M71c (PLAN 0.16.12): the boss's glitch-out. Its last frame is torn into strips that slide
## apart further and further, its colours split, rows of it drop out, then it is gone and
## `done` fires (the run bursts the bits and brings the reward). Under reduce_flashing: the
## frame fades in three steps, no tearing. Real time, stopped by a pause. Presentation only:
## KitArt.hash3 picks what tears, no stream.
## M81c `eject` (ROOT, the last boss): no tearing; the card ejects like one of the player's chips
## (the tower's eject, scaled up): it pops up EJECT_POP of the time, three sparks fly off, then it
## tumbles down and away, turning, and fades. Under reduce_flashing: it slides up and fades in
## CALM_TIME, no sparks, no turn.

signal done

const PX := 3.0
const TIME := 1.3
const CALM_TIME := 0.7
const STRIP := 3         ## art px a strip
const EJECT_TIME := 1.4
const EJECT_POP := 0.22

var tex: Texture2D
var origin := Vector2.ZERO     ## the frame's top-left around this node
var age := 0.0
var finished := false
var eject := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 15


func total() -> float:
	if SaveGame.reduce_flashing():
		return CALM_TIME
	return EJECT_TIME if eject else TIME


func _process(delta: float) -> void:
	if finished:
		return
	age += delta / maxf(Engine.time_scale, 0.01)   # real seconds: the hit-stop does not hold it
	if age >= total():
		finished = true
		done.emit()
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if tex == null:
		return
	var size := tex.get_size()
	var u := clampf(age / total(), 0.0, 1.0)
	if eject:
		_draw_eject(size, u)
		return
	if SaveGame.reduce_flashing():
		draw_texture_rect(tex, Rect2(origin, size * PX), false, Color(1, 1, 1, [1.0, 0.66, 0.33][mini(2, int(u * 3.0))]))
		return
	var k := int(age * 24.0)
	var split := KitStage.split_colors()
	var rows := int(size.y) / STRIP
	for j in rows:
		var h := KitArt.hash3(j, k, 91)
		if (h >> 4) % 100 < int(u * u * 110.0):
			continue   # this strip has dropped out
		var reach := 1 + int(u * 14.0)
		var dx := float((h % (reach * 2 + 1)) - reach) * PX
		var src := Rect2(0, j * STRIP, size.x, STRIP)
		var at := origin + Vector2(dx, j * STRIP * PX)
		if u > 0.15:
			draw_texture_rect_region(tex, Rect2(at + Vector2(-2.0 * PX, 0), src.size * PX), src, split[0])
			draw_texture_rect_region(tex, Rect2(at + Vector2(2.0 * PX, 0), src.size * PX), src, split[1])
		draw_texture_rect_region(tex, Rect2(at, src.size * PX), src, Color.WHITE if (h >> 12) % 6 != 0 else Color(1, 1, 1, 0.5))
	for i in int(u * 26.0):
		var h2 := KitArt.hash3(i, k, 92)
		var p := origin + Vector2(h2 % int(size.x), (h2 >> 9) % int(size.y)) * PX
		var s := float(1 + (h2 >> 20) % 3) * PX
		draw_rect(Rect2(p.round(), Vector2(s * 2.0, s)), KitStage.glitch_color(h2 >> 5))


## M81c: the eject (see the header).
func _draw_eject(size: Vector2, u: float) -> void:
	var full := size * PX
	var centre := origin + full / 2.0
	if SaveGame.reduce_flashing():
		draw_texture_rect(tex, Rect2(origin + Vector2(0, -24.0 * u), full), false, Color(1, 1, 1, 1.0 - u))
		return
	var lift := 0.0
	var turn := 0.0
	var off := Vector2.ZERO
	var a := 1.0
	if u < EJECT_POP:
		var q := u / EJECT_POP
		lift = -sin(q * PI * 0.5) * 36.0
	else:
		var q := (u - EJECT_POP) / (1.0 - EJECT_POP)
		lift = -36.0 + q * q * 420.0           # it falls
		off = Vector2(q * 160.0, 0.0)          # and tumbles off to the side
		turn = q * 1.6
		a = clampf(1.4 - q * 1.4, 0.0, 1.0)
	draw_set_transform(centre + off + Vector2(0, lift), turn, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-full / 2.0, full), false, Color(1, 1, 1, snappedf(a, 0.25)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if u > 0.1 and u < 0.6:
		# Three pin sparks fly off the card's bottom edge.
		var t := (u - 0.1) / 0.5
		for i in 3:
			var d := Vector2(-1.0 + i, -1.6).normalized()
			var p := centre + Vector2((i - 1) * full.x * 0.25, full.y * 0.45) + d * t * 120.0 + Vector2(0, t * t * 80.0)
			draw_rect(Rect2(p.round(), Vector2(PX * 2.0, PX * 2.0)), KitArt.c("gold", 4) if i != 1 else Color.WHITE)
