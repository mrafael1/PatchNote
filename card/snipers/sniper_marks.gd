class_name SniperMarks
extends Node2D
## M158 (mockup v58): what the snipers show to everybody, over the floor and under the bodies, from
## each enemy's `sniper_marks()`: [{kind: "ray" (from, to, ramp, u 0..1 charge, lock), "bar" (at,
## u, ramp, lock), "cone" (at, dir, reach, arc, open), "reticle" (at, u 0..1 closing)}].
## A ray charging is a dashed line that brightens; locked, a solid red one that blinks. Under
## reduce_flashing nothing blinks (steady red). Presentation only.

const PX := 3.0


func _ready() -> void:
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"sniper_marks")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var calm := SaveGame.reduce_flashing()
	var blink := calm or int(RunState.real_time() * 12.0) % 2 == 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion() or not n.has_method(&"sniper_marks"):
			continue
		for m: Dictionary in n.call(&"sniper_marks"):
			match String(m["kind"]):
				"ray":
					_ray(m, blink)
				"bar":
					_bar(m, blink)
				"cone":
					_cone(m)
				"reticle":
					_reticle(m["at"], float(m["u"]), blink)


func _ray(m: Dictionary, blink: bool) -> void:
	var from: Vector2 = m["from"]
	var to: Vector2 = m["to"]
	if bool(m.get("lock", false)):
		var rd := KitArt.ramp("red")
		draw_line(from, to, KitArt.ink(), 3.0 * PX)
		draw_line(from, to, rd[3] if blink else rd[1], PX)
		return
	var ramp: Array = KitArt.ramp(String(m["ramp"]))
	var u := clampf(float(m.get("u", 0.0)), 0.0, 1.0)
	var col: Color = ramp[2] if u > 0.66 else ramp[1]
	if bool(m.get("solid", false)):
		draw_line(from, to, KitArt.ink(), 3.0 * PX)
		draw_line(from, to, ramp[3], PX)
		return
	var d := from.distance_to(to)
	var dir := (to - from) / maxf(d, 0.001)
	var step := 3.0 * PX
	var i := 0
	while i * step < d:
		if i % 2 == 0:
			var a := from + dir * (i * step)
			draw_line(a, from + dir * minf(d, (i + 1) * step), col, PX)
		i += 1


func _bar(m: Dictionary, blink: bool) -> void:
	var at: Vector2 = (m["at"] as Vector2).round()
	var w := 16.0 * PX
	var r := Rect2(at - Vector2(w / 2.0 + PX, 0), Vector2(w + 2.0 * PX, 4.0 * PX))
	draw_rect(r, KitArt.ink())
	draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(w, 2.0 * PX)), KitArt.c("ink", 2))
	var ramp: Array = KitArt.ramp("red") if bool(m.get("lock", false)) else KitArt.ramp(String(m["ramp"]))
	var u := clampf(float(m["u"]), 0.0, 1.0)
	var fill := floorf(w / PX * u) * PX
	if fill > 0.0:
		draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(fill, 2.0 * PX)), ramp[3] if blink or not bool(m.get("lock", false)) else ramp[1])


func _cone(m: Dictionary) -> void:
	var at: Vector2 = m["at"]
	var dir: Vector2 = (m["dir"] as Vector2).normalized()
	var reach := float(m["reach"])
	var half := float(m["arc"]) * 0.5
	var open := bool(m.get("open", false))
	var ramp: Array = KitArt.ramp("red" if open else "cyan")
	var pts := PackedVector2Array([at])
	for i in 9:
		pts.append(at + dir.rotated(-half + 2.0 * half * i / 8.0) * reach)
	draw_colored_polygon(pts, KitArt.alpha(ramp[2], 0.16 if not open else 0.22))
	_ray({"from": at, "to": at + dir * reach, "ramp": "red" if open else "cyan", "u": 1.0}, true)


func _reticle(at: Vector2, u: float, blink: bool) -> void:
	var rd := KitArt.ramp("red")
	var col: Color = rd[3] if blink else rd[2]
	var s := (14.0 - 9.0 * clampf(u, 0.0, 1.0)) * PX
	var arm := 4.0 * PX
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var c := at + Vector2(sx, sy) * s
			draw_line(c, c - Vector2(sx * arm, 0), KitArt.ink(), 3.0 * PX)
			draw_line(c, c - Vector2(0, sy * arm), KitArt.ink(), 3.0 * PX)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var c := at + Vector2(sx, sy) * s
			draw_line(c, c - Vector2(sx * arm, 0), col, PX)
			draw_line(c, c - Vector2(0, sy * arm), col, PX)
