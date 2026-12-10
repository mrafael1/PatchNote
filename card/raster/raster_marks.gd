class_name RasterMarks
extends Node2D
## M110a (v21 stages_design.md 3): what stage 4's enemies show over the bodies, to everybody: the
## Z-FIGHTER's other spot (a see-through copy, every other row dropped, and the dotted line that
## ties it to the solid one), the SHADER's dotted paint line while it lifts its brush, the checker
## bubble round an enemy it painted and the bubble's pop. (Their floor tells, the lanes and the
## burning tiles, are HeapMarks'.) It finds nothing before stage 4. Under reduce_flashing nothing
## blinks. Presentation only.

const PX := 3.0
const POP_S := 0.25

var pops: Array[Dictionary] = []     ## [{at, t}] a bubble that just ate a hit


func _ready() -> void:
	z_index = 6
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"raster_marks")


## `target`'s bubble ate a hit: it pops where the body stands.
static func popped(target: Node) -> void:
	if not (target is Node2D) or not target.is_inside_tree():
		return
	var marks := target.get_tree().get_first_node_in_group(&"raster_marks") as RasterMarks
	if marks != null:
		marks.pops.append({"at": (target as Node2D).global_position, "t": 0.0})


func _process(delta: float) -> void:
	for p in pops.duplicate():
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) > POP_S:
			pops.erase(p)
	queue_redraw()


## A bubble's radius round `e`, in art px.
static func bubble_r(e: Node) -> int:
	var half: Variant = e.get(&"half_width")
	return clampi(roundi((float(half) if half != null else 18.0) / PX) + 6, 10, 40)


func _draw() -> void:
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 6.0)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion():
			continue
		if RasterFoe.painted(n):
			var r := bubble_r(n)
			var bt := KitArt.tex_of("raster_bubble|%d|%d" % [r, k % 4], func() -> KitBuf: return KitRaster.bubble(r, k % 4))
			var bs := bt.get_size() * PX
			draw_texture_rect(bt, Rect2((n.global_position - bs / 2.0).round(), bs), false)
		if not n.has_method(&"raster_marks"):
			continue
		for m: Dictionary in n.call(&"raster_marks"):
			match String(m["kind"]):
				"holo":
					var look := String(m["look"])
					var f := int(m.get("frame", -1))
					if f < 0:
						f = k % 2
					var ha := float(m.get("a", 0.85))   # M110b: VSYNC.SYS's BACK copy and afterimages are fainter
					var ht := KitArt.tex_of("raster_holo|%s|%d|%d" % [look, f, roundi(ha * 100.0)], func() -> KitBuf: return KitRaster.holo(KitArt.sprite(look, f), ha))
					var hs := ht.get_size() * PX
					var at: Vector2 = m["at"]
					draw_texture_rect(ht, Rect2(Vector2(roundf(at.x - hs.x / 2.0), roundf(at.y + float(m.get("ground", 15.0)) - hs.y + PX)), hs), false)
				"link":
					_dots(m["from"], m["to"], KitArt.c("lime", 1), k)
				"paint":
					_dots(m["from"], m["to"], KitArt.c("magenta", 3), k)
				# M110b: VSYNC.SYS: the SWAP meter between the two copies, the name plates, the BACK
				# copy's outline fragments.
				"swap":
					_swap(m, k)
				"plate":
					var style := 2 if bool(m.get("red", false)) else (1 if bool(m.get("dim", false)) else 0)
					var text := String(m["text"])
					var pt := KitArt.tex_of("raster_plate|%s|%d" % [text, style], func() -> KitBuf: return KitRaster.plate(text, style))
					var ps := pt.get_size() * PX
					var pa: Vector2 = m["at"]
					draw_texture_rect(pt, Rect2(Vector2(roundf(pa.x - ps.x / 2.0), roundf(pa.y - ps.y / 2.0)), ps), false)
				# M112b: any picture a body states (THE LINTER's rule plates and icon, THE COMPILER's
				# build log, BUILD bar, tag badges and ring glyphs): {key, make (-> KitBuf), at (its
				# middle), a}.
				"buf":
					var ft := KitArt.tex_of(String(m["key"]), m["make"])
					var fs := ft.get_size() * PX
					var fa: Vector2 = m["at"]
					draw_texture_rect(ft, Rect2(Vector2(roundf(fa.x - fs.x / 2.0), roundf(fa.y - fs.y / 2.0)), fs), false, Color(1, 1, 1, float(m.get("a", 1.0))))
				"outlines":
					var of := k % 2
					var ot := KitArt.tex_of("raster_frag_outline|%d" % of, func() -> KitBuf: return KitRaster.frag_outline(of))
					var os := ot.get_size() * PX
					for o: Dictionary in m["shots"]:
						draw_set_transform((o["at"] as Vector2).round(), (o["vel"] as Vector2).angle() + PI / 2.0)
						draw_texture_rect(ot, Rect2(-os / 2.0, os), false)
					draw_set_transform(Vector2.ZERO)
	for pop in pops:
		var u := clampf(float(pop["t"]) / POP_S, 0.0, 1.0)
		var r2 := (14.0 + 16.0 * u) * PX
		for i in 10:
			var a := TAU * i / 10.0
			draw_rect(Rect2(((pop["at"] as Vector2) + Vector2(cos(a), sin(a) * 0.9) * r2).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0),
				KitArt.alpha(KitArt.c("magenta", 3) if i % 2 == 0 else Color.WHITE, 1.0 - u))


## M110b: DOUBLE BUFFER's SWAP beat: the meter (4 ticks, the next one white just before it lights)
## midway between the two copies, a dotted line and a chevron at each end: they will trade.
func _swap(m: Dictionary, k: int) -> void:
	var from: Vector2 = m["from"]
	var to: Vector2 = m["to"]
	var beat := int(m["beat"])
	var hot := float(m["u"]) > 0.66
	var mt := KitArt.tex_of("raster_swap|%d|%d" % [beat, int(hot)], func() -> KitBuf: return KitRaster.swap_meter(beat, hot))
	var ms := mt.get_size() * PX
	var mid := (from + to) / 2.0
	draw_texture_rect(mt, Rect2(Vector2(roundf(mid.x - ms.x / 2.0), roundf(mid.y - 60.0 - ms.y / 2.0)), ms), false)
	var dir := Vector2(signf(to.x - from.x), 0.0)
	var a := Vector2(from.x, mid.y) + dir * 130.0
	var b := Vector2(to.x, mid.y) - dir * 130.0
	var bone := KitArt.c("bone", 3)
	_dots(a, b, bone, k)
	for end: Array in [[a, -dir], [b, dir]]:
		var tip: Vector2 = (end[0] as Vector2) + (end[1] as Vector2) * 4.0 * PX
		for i in 3:
			for s: float in [-1.0, 1.0]:
				draw_rect(Rect2((tip - (end[1] as Vector2) * i * PX + Vector2(0, s * i * PX)).round(), Vector2(PX, PX)), KitArt.c("bone", 4))


## A dotted line: a 1 art px dot every 4, stepping with the clock.
func _dots(from: Vector2, to: Vector2, col: Color, k: int) -> void:
	var d := from.distance_to(to)
	var n := int(d / (4.0 * PX))
	var dir := (to - from) / maxf(d, 0.001)
	for i in n:
		if (i + k) % 2 == 0:
			draw_rect(Rect2((from + dir * (i * 4.0 * PX)).round(), Vector2(PX, PX)), col)
