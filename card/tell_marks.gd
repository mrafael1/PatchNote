class_name TellMarks
extends Node2D
## M71b (PLAN 0.16, the Anticipation module): the marks of an attack about to land, drawn in the
## room over what the enemies already decide: a pin over an enemy winding up or about to touch,
## the spy's dashed line of fire, the bomb's dashed blast circle. Reads the enemies; never
## writes them.

const PX := 3.0


func _ready() -> void:
	z_index = 30
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## True while `enemy` shows a tell: a shooter winding up, a fuse or a lunge telegraphed, a
## walker close enough to touch.
static func telling(enemy: Node) -> bool:
	var windup: Variant = enemy.get(&"_windup_left")
	if windup != null and float(windup) >= 0.0:
		return true
	var visual := enemy.get_node_or_null(^"Visual") as RectVisual
	return visual != null and (visual.telegraph > 0.02 or visual.rim > 0.5)


## What is marked now: [{enemy, kind ("line", "circle", "pin")}] (tests read it).
func marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion() or not telling(n):
			continue
		var kind := "pin"
		if n.get(&"_windup_left") != null:
			kind = "line"
		elif n.get(&"archetype") != null and StringName(n.get(&"archetype")) == &"bomber":
			kind = "circle"
		out.append({"enemy": n, "kind": kind})
	return out


## M71c: the tells an enemy states itself (`card_tells`: the elite's ring, the boss's four
## attacks): [{enemy, kind ("ring", "lane", "spot", "zone"), ...}].
func stated() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e == null or e.is_queued_for_deletion() or not e.has_method(&"card_tells"):
			continue
		for t: Dictionary in e.call(&"card_tells"):
			var m := t.duplicate()
			m["enemy"] = e
			out.append(m)
	return out


func _process(_delta: float) -> void:
	queue_redraw()


## M145.2: the marks' 8 Hz phase (pin bob, dot and dash swap); 0 (held still) under
## reduce_flashing.
static func phase() -> int:
	return 0 if SaveGame.reduce_flashing() else int(RunState.real_time() * 8.0)


func _draw() -> void:
	var k := phase()
	var red := KitCard.tell_color()
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	for m in marks():
		var n: Node2D = m["enemy"]
		var at := n.global_position.round()
		if m["kind"] == "line" and player != null:
			_dashes(at, player.global_position.round(), red, k)
		elif m["kind"] == "circle":
			var r := Tuning.bomber_blast_radius
			var steps := 40
			for i in steps:
				if (i + k) % 2 == 0:
					var a := TAU * i / steps
					draw_rect(Rect2((at + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), red)
		var pin := KitArt.tex_of("tell_pin|%d" % (k % 2), func() -> KitBuf: return KitCard.tell_pin(k % 2 == 0))
		var kit := n.get_node_or_null(^"Kit") as KitActor
		var top := kit.body_rect().position.y - 30.0 if kit != null and kit.hit.has_area() else -72.0
		draw_texture_rect(pin, Rect2(at + Vector2(-10, top - (k % 2) * PX), pin.get_size() * PX), false)
	for t in stated():
		match String(t["kind"]):
			"ring":
				var from: Vector2 = (t["at"] as Vector2).round()
				for a: float in t["angles"]:
					var dir := Vector2.from_angle(a)
					_dashes(from + dir * 48.0, from + dir * float(t["reach"]), red, k)
			"lane":
				_dashes((t["from"] as Vector2).round(), (t["to"] as Vector2).round(), red, k)
			"spot":
				_circle((t["at"] as Vector2).round(), 30.0, red, k, 16)
			"zone":
				_circle((t["at"] as Vector2).round(), float(t["r"]) + 2.0 * PX, red, k, 40)


func _circle(at: Vector2, r: float, col: Color, k: int, steps: int) -> void:
	for i in steps:
		if (i + k) % 2 == 0:
			var a := TAU * i / steps
			draw_rect(Rect2((at + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), col)


func _dashes(from: Vector2, to: Vector2, col: Color, k: int) -> void:
	var length := from.distance_to(to)
	var dir := (to - from) / maxf(length, 0.001)
	var step := 5.0 * PX
	var i := 0
	var d := float(k % 2) * step
	while d < length:
		draw_rect(Rect2((from + dir * d).round() - Vector2(PX, PX) / 2.0, Vector2(PX, PX) * 2.0), col)
		d += step * 2.0
		i += 1
