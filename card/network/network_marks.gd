class_name NetworkMarks
extends Node2D
## M111a (v21 stages_design.md 4): what stage 5's enemies show on the floor, under the bodies, to
## everybody: the PING's dashed red echo line (the path it will fly, then fly back), the BOTNET's
## link beams (violet with a red core that runs: they hurt; a new one is dim until it is armed),
## the LAG SPIKE's marked ghost (a see-through copy of the player on its crosshair), the
## FIREWALL's front (an orange arc on the side that stops shots) and the spark of a stopped shot.
## M111b: MAN-IN-THE-MIDDLE's capture cone and the shots it holds; DDOS.EXE's cables to its
## nodes, the shield round its core, its PING node's packet.
## (Their SPOTs and crosshairs are HeapMarks'.) It finds nothing before stage 5. Under
## reduce_flashing nothing runs or blinks. Presentation only.

const PX := 3.0


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"network_marks")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 8.0)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion() or not n.has_method(&"network_marks"):
			continue
		for m: Dictionary in n.call(&"network_marks"):
			match String(m["kind"]):
				"echo":
					var pts: Array = m["points"]
					var col := KitArt.alpha(KitArt.c("red", 2), 0.55 + 0.45 * float(m.get("u", 1.0)))
					var run := 0
					for i in range(1, pts.size()):
						run = _dashes(pts[i - 1], pts[i], col, k, run)
					if pts.size() >= 2:
						# The far end: a small red square where it turns back.
						draw_rect(Rect2((pts[-1] as Vector2).round() - Vector2(PX, PX) * 1.5, Vector2(PX, PX) * 3.0), col)
				"beam":
					_beam(m["from"], m["to"], bool(m.get("live", true)), k)
				"ghost":
					var flip := bool(m.get("flip", false))
					var gt := KitArt.tex_of("network_ghost|2|%d|0" % int(flip), func() -> KitBuf:
						return KitNetwork.ghost(KitArt.sprite("player", 2, false, flip), false))
					var gs := gt.get_size() * PX
					var at: Vector2 = m["at"]
					draw_texture_rect(gt, Rect2(Vector2(roundf(at.x - gs.x / 2.0), roundf(at.y + 15.0 - gs.y + PX)), gs), false, Color(1, 1, 1, 0.7))
				"front":
					_front(m["at"], m["dir"], float(m["r"]), float(m["arc"]))
				# M111b: MAN-IN-THE-MIDDLE's capture cone; DDOS.EXE's cables, shield and PING packet.
				"capture":
					_capture(m, k)
				"cable":
					_cable(m["points"], String(m["col"]), k)
				"shield":
					var sn := 44
					for i in sn:
						if (i + k) % 6 < 4:
							var sa := TAU * i / sn
							draw_rect(Rect2(((m["at"] as Vector2) + Vector2(cos(sa), sin(sa) * 0.95) * float(m["r"])).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), KitArt.c("cyan", 3))
				"packet":
					var kt := KitArt.tex("pingring", k % 2)
					var ks := kt.get_size() * PX * 2.0
					draw_texture_rect(kt, Rect2(((m["at"] as Vector2) - ks / 2.0).round(), ks), false)
				"spark":
					var st := KitArt.tex("fx_spark", k % maxi(1, KitArt.frames("fx_spark")))
					var ss := st.get_size() * PX
					draw_texture_rect(st, Rect2(((m["at"] as Vector2) - ss / 2.0).round(), ss), false)


## M111b: MAN-IN-THE-MIDDLE's capture cone: a see-through violet wedge `arc` wide and `reach`
## long from its funnel, its two edges dashed; the shots it holds (`held`) wait at its mouth.
func _capture(m: Dictionary, k: int) -> void:
	var at: Vector2 = m["at"]
	var dir: Vector2 = m["dir"]
	var reach := float(m["reach"])
	var half := float(m["arc"]) * 0.5
	var tip := at + dir * 36.0
	var a := tip + dir.rotated(-half) * reach
	var b := tip + dir.rotated(half) * reach
	var v := KitArt.ramp("violet")
	draw_colored_polygon(PackedVector2Array([tip, a, b]), KitArt.alpha(v[2], 0.22))
	_dashes(tip, a, v[3], k, 0)
	_dashes(tip, b, v[3], k, 0)
	var held := int(m.get("held", 0))
	if held > 0:
		# M149: your own shots, caught: your gold bolts, pointing into the funnel.
		var step := KitArt.bolt_step((-dir).angle())
		var bt := KitArt.tex_of("bolt|%d|1.00" % step, func() -> KitBuf: return KitArt.bolt(step))
		var bs := bt.get_size() * PX
		var side := dir.orthogonal()
		for i in mini(held, 8):
			var p := tip + dir * (21.0 + (i / 2) * 36.0) + side * (12.0 if i % 2 == 0 else -12.0)   # a bolt is 11 art px long
			draw_texture_rect(bt, Rect2(((p / PX).round() - (bt.get_size() / 2.0).floor()) * PX, bs), false)


## M111b: a cable on the floor through `points`: an ink bed and a line in the ramp `col` (a live
## node's lamp colour, lights running along it); "": dark (a dead node's, an unplugged core's).
func _cable(points: Array, col: String, k: int) -> void:
	var run := 0
	for i in range(1, points.size()):
		var from: Vector2 = points[i - 1]
		var to: Vector2 = points[i]
		draw_line(from, to, KitArt.ink(), 3.0 * PX)
		draw_line(from, to, KitArt.c(col, 2) if col != "" else KitArt.c("ink", 3), PX)
		if col != "":
			var d := from.distance_to(to)
			var dir := (to - from) / maxf(d, 0.001)
			var n := int(d / (4.0 * PX))
			for j in n:
				if (j + run - k) % 5 == 0:
					draw_rect(Rect2((from + dir * (j * 4.0 * PX)).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), KitArt.c(col, 4))
			run += n


## A dashed line: 2 art px on, 3 off, running with the clock. Returns the dash count so far (the
## next segment goes on where this one stopped).
func _dashes(from: Vector2, to: Vector2, col: Color, k: int, run: int) -> int:
	var d := from.distance_to(to)
	var n := int(d / (2.5 * PX))
	var dir := (to - from) / maxf(d, 0.001)
	for i in n:
		if (i + run + k) % 2 == 0:
			draw_rect(Rect2((from + dir * (i * 2.5 * PX)).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), col)
	return run + n


## A link beam: an ink bed, the master's violet, and (live) a red core running along it.
func _beam(from: Vector2, to: Vector2, live: bool, k: int) -> void:
	draw_line(from, to, KitArt.ink(), 3.0 * PX)
	draw_line(from, to, KitArt.c("violet", 3 if live else 1), PX)
	if not live:
		return
	var d := from.distance_to(to)
	var dir := (to - from) / maxf(d, 0.001)
	var n := int(d / (3.0 * PX))
	for i in n:
		if (i + k) % 3 == 0:
			draw_rect(Rect2((from + dir * (i * 3.0 * PX)).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), KitArt.c("red", 3))


## The FIREWALL's front: orange ticks on the arc that stops shots, a chevron at its middle.
func _front(at: Vector2, dir: Vector2, r: float, arc: float) -> void:
	var a0 := dir.angle()
	var o := KitArt.c("orange", 3)
	var n := 9
	for i in n:
		var a := a0 + (float(i) / (n - 1) - 0.5) * arc * 0.8
		var p := at + Vector2(cos(a) * r, sin(a) * r * 0.8)
		draw_rect(Rect2(p.round() - Vector2(PX, PX) * 2.0, Vector2(PX, PX) * 4.0), KitArt.ink())
		draw_rect(Rect2(p.round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), o)
	var tip := at + Vector2(dir.x * (r + 5.0 * PX), dir.y * (r + 5.0 * PX) * 0.8)
	var side := dir.orthogonal()
	for i in 3:
		for s: float in [-1.0, 1.0]:
			draw_rect(Rect2((tip - dir * i * PX + side * s * i * PX).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), KitArt.c("orange", 4))
