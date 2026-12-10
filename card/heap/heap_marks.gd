class_name HeapMarks
extends Node2D
## M79a (v15 stages_design.md 3.2): what stage 2's enemies show on the floor, to everybody (the
## attacks' tells, like BossMarks): the leaks' puddles (violet pools, a red hazard rim) and the
## ripple of pops when a leak dies, the racers' converging LANEs, the fork's landing SPOTs, the
## collector's slam cone, the pointer's magenta crosshair; M79b: the Warden's gap spokes, DEFRAG's
## bite lane, flank ticks and the compaction sweep's WALL BAR (its cells fill along the wall, its
## gaps dark holes, the rows it will sweep faintly across the floor). Under reduce_flashing
## nothing blinks.
## It also slows the player in a puddle (Tuning.heap_leak_slow; a dash ignores it): the one
## thing it writes is the player's `puddle_mult`.

const PX := 3.0
const POP_S := 0.3

var pops: Array[Dictionary] = []     ## [{at, t}] a freed puddle popping (t: seconds since)
var slowed := false                  ## the player stands in a puddle now (tests)


func _ready() -> void:
	z_index = -5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"heap_marks")


## A leak died: its puddles pop where they were.
static func freed(leak: Node, at: Array[Vector2]) -> void:
	if not leak.is_inside_tree():
		return
	var marks := leak.get_tree().get_first_node_in_group(&"heap_marks") as HeapMarks
	if marks == null:
		return
	for i in at.size():
		marks.pops.append({"at": at[i], "t": -0.04 * i})


## Every leak's puddles now (world px).
func puddles() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.get(&"puddles") is Array and not e.is_queued_for_deletion():
			for p: Vector2 in e.get(&"puddles"):
				out.append(p)
	return out


func _physics_process(delta: float) -> void:
	for p in pops.duplicate():
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) > POP_S:
			pops.erase(p)
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null:
		return
	slowed = false
	var mover := Component.find(player, Mover) as Mover
	if mover == null or not mover.is_dashing():
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e.has_method(&"in_puddle") and not e.is_queued_for_deletion() and bool(e.call(&"in_puddle", player.global_position)):
				slowed = true
				break
	if player.get(&"puddle_mult") != null:
		player.set(&"puddle_mult", Tuning.heap_leak_slow if slowed else 1.0)


func _process(_delta: float) -> void:
	queue_redraw()


func _exit_tree() -> void:
	var player := get_tree().get_first_node_in_group(&"player") if is_inside_tree() else null
	if player != null and player.get(&"puddle_mult") != null:
		player.set(&"puddle_mult", 1.0)


func _draw() -> void:
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 6.0)
	var rx := Tuning.heap_leak_puddle_r
	for p in puddles():
		var f := k % 2
		var tex := KitArt.tex_of("heap_puddle|%d|%d" % [roundi(rx / PX), f], func() -> KitBuf: return KitHeap.puddle(roundi(rx / PX), f))
		var size := tex.get_size() * PX
		draw_texture_rect(tex, Rect2((p - size / 2.0).round(), size), false)
	for pop in pops:
		var u := clampf(float(pop["t"]) / POP_S, 0.0, 1.0)
		if float(pop["t"]) < 0.0:
			continue
		var tex2 := KitArt.tex_of("heap_pop|%d" % mini(2, int(u * 3.0)), func() -> KitBuf: return KitHeap.pop(mini(2, int(u * 3.0))))
		var s2 := tex2.get_size() * PX
		draw_texture_rect(tex2, Rect2(((pop["at"] as Vector2) - s2 / 2.0).round(), s2), false)
	var red := KitCard.tell_color()
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.has_method(&"heap_marks") or e.is_queued_for_deletion():
			continue
		for m: Dictionary in e.call(&"heap_marks"):
			match String(m["kind"]):
				"lane":
					_lane(m["from"], m["to"], float(m.get("u", 0.5)), k, red, float(m.get("w", 14.0)))   # M111b: `w`, a wide lane (DDOS.EXE's ball)
				"spot":
					_spot(m["at"], k)
				"cone":
					_cone(m, red)
				"bar":
					_bar(m, k, red)
				"cross":
					var ct := KitArt.tex_of("heap_cross|%d" % (k % 2), func() -> KitBuf: return KitHeap.crosshair(k % 2))
					var cs := ct.get_size() * PX
					draw_texture_rect(ct, Rect2(((m["at"] as Vector2) - cs / 2.0).round(), cs), false)
				# M110a: stage 4's marks: an OVERHEAT's burning tile, a TEAR's strip.
				"burn":
					_burn(m["at"], float(m["r"]), float(m.get("u", 1.0)), bool(m.get("cool", false)), k, red)
				"strip":
					_lane(m["from"], m["to"], float(m.get("u", 0.5)), k, red)
					var sf: Vector2 = m["from"]
					var st: Vector2 = m["to"]
					draw_rect(Rect2(sf.x, sf.y - 14.0 - PX, st.x - sf.x, PX), KitArt.c("cyan", 3))
					draw_rect(Rect2(sf.x, sf.y + 14.0, st.x - sf.x, PX), KitArt.c("magenta", 2))
				# M110b: THE THROTTLER's fans and HEAT PULSE, VSYNC.SYS's beam.
				"heat":
					_heat(m, k, red)
				"scan":
					_scan(m, k, red)
				# M111b: DDOS.EXE's FLOOD (the WALL BARs, their gaps, the ring walls).
				"flood":
					_flood(m, k, red)
				# M81a: stage 3's marks.
				"beam":
					_beam(m["from"], m["to"], float(m.get("u", 0.5)), k, red)
				"boot":
					_boot(m["at"], float(m.get("u", 0.5)), k, red)
				"inbars":
					_inbars(m["at"], float(m.get("r", 70.0)), float(m.get("u", 0.5)), red)
				"zone":
					_zone(m["at"], float(m["r"]), k, red)
				"x":
					_x_spot(m["at"], k, red)
				"fake":
					var ft := KitArt.tex_of("kernel_fake|%d" % (k % 2), func() -> KitBuf: return KitKernel.fake_bit(k % 2))
					var fs := ft.get_size() * PX
					draw_texture_rect(ft, Rect2(((m["at"] as Vector2) - fs / 2.0).round(), fs), false)
				# M81b: the KEYLOGGER's recording (footprints that fade with age) and its replay.
				"prints":
					_prints(m["points"], m["ages"], float(m.get("max", 3.0)))
				"rect":
					var rr: Rect2 = m["rect"]
					draw_rect(rr, KitStage.lane_color(float(m.get("u", 0.5))))
					draw_rect(rr, red, false, PX)
				"seam":
					_seam(m, k, red)
				# M81c: ROOT's copies: TIME's clock bubbles, MAP's wall bars and stepped-in walls.
				"field":
					_field(m["at"], float(m["r"]), k, red)
				"wallbar":
					var wb: Rect2 = m["rect"]
					var fill := Rect2(wb.position, Vector2(wb.size.x, roundf(wb.size.y * clampf(float(m.get("u", 0.5)), 0.0, 1.0))))
					draw_rect(wb, KitStage.lane_color(0.2))
					draw_rect(fill, KitArt.alpha(red, 0.45))
					draw_rect(wb, red, false, PX)
				"wall":
					var wr: Rect2 = m["rect"]
					draw_rect(wr, KitArt.c("ink", 1))
					for y in range(0, int(wr.size.y), 48):
						draw_rect(Rect2(wr.position + Vector2(0, y), Vector2(wr.size.x, PX)), KitArt.c("violet", 2))
					draw_rect(wr, KitArt.c("violet", 3), false, PX)
				"shards":
					var st := KitArt.tex("shard", k % 2)
					var ss := st.get_size() * PX
					for p: Vector2 in m["points"]:
						draw_texture_rect(st, Rect2((p - ss / 2.0).round(), ss), false)
		# M81a: a rootkit's cross erupting: lifted floor spikes with red tips along its arms.
		if e.has_method(&"spikes"):
			for arm: Array in e.call(&"spikes"):
				_spikes(arm[0], arm[1])


## M81b: ROOT's floor seam (its 3 x 3 cells, faint), the lit cell told (a red rim filling) or
## burning (filled red; steady under reduce_flashing).
func _seam(m: Dictionary, k: int, red: Color) -> void:
	var cells: Array = m["cells"]
	for c: Rect2 in cells:
		draw_rect(c, KitArt.alpha(KitArt.c("magenta", 2), 0.35), false, PX)
	var lit: Rect2 = cells[int(m["lit"])]
	if bool(m["burn"]):
		draw_rect(lit, KitArt.alpha(red, 0.55 if k % 2 == 0 else 0.45))
		draw_rect(lit.grow(-PX * 2.0), KitArt.alpha(KitArt.c("orange", 4), 0.35))
	else:
		draw_rect(lit, KitStage.lane_color(clampf(float(m["u"]), 0.0, 1.0)))
	draw_rect(lit, red, false, PX)


## Footprint pairs (bone, white at the newest) along a recorded path; a break (Vector2.INF)
## leaves a gap. Older prints fade (a steady alpha step, no flicker).
func _prints(points: Array, ages: Array, max_age: float) -> void:
	var bone := KitArt.c("bone", 4)
	for i in points.size():
		var p: Vector2 = points[i]
		if p == Vector2.INF or i % 2 == 1:
			continue
		var nxt: Vector2 = points[mini(i + 1, points.size() - 1)]
		var dir := (nxt - p).normalized() if nxt != Vector2.INF and nxt != p else Vector2.RIGHT
		var side := dir.orthogonal() * 2.0 * PX
		var a := clampf(1.0 - float(ages[i]) / maxf(max_age, 0.01), 0.15, 1.0)
		var col := KitArt.alpha(Color.WHITE if a > 0.85 else bone, snappedf(a, 0.25))
		for s: float in [-1.0, 1.0]:
			draw_rect(Rect2((p + side * s).round() - Vector2(PX, PX), Vector2(PX * 2.0, PX * 2.0)), col)


func _lane(from: Vector2, to: Vector2, u: float, k: int, red: Color, half := 14.0) -> void:
	var dir := (to - from).normalized()
	var side := dir.orthogonal() * half
	draw_colored_polygon(PackedVector2Array([from + side, to + side, to - side, from - side]), KitStage.lane_color(u))
	var n := int(from.distance_to(to) / (8.0 * PX))
	for i in n:
		if (i + k) % 2 == 0:
			for s: float in [-1.0, 1.0]:
				draw_rect(Rect2((from + dir * (i * 8.0 * PX) + side * s).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), red)


## M110a: a burning tile: a red ring that fills while it lights (`u` < 1: it hurts nobody yet),
## then a hot pool with an orange heart; `cool`: its last half second, the ring alone.
func _burn(at: Vector2, r: float, u: float, cool: bool, k: int, red: Color) -> void:
	var ry := r * 0.8
	var hot := u >= 1.0 and not cool
	if hot:
		draw_set_transform(at, 0.0, Vector2(1.0, 0.8))
		draw_circle(Vector2.ZERO, r, KitArt.alpha(KitArt.c("red", 1), 0.75))
		draw_circle(Vector2.ZERO, r * 0.55, KitArt.alpha(KitArt.c("red", 2), 0.8))
		draw_set_transform(Vector2.ZERO)
		var o := Vector2(PX if k % 2 == 0 else -PX, 0)
		draw_rect(Rect2((at + o).round() - Vector2(PX, PX) * 1.5, Vector2(PX, PX) * 3.0), KitArt.c("orange", 3))
		draw_rect(Rect2((at - o * 2.0).round() + Vector2(0, PX), Vector2(PX, PX)), KitArt.c("orange", 4))
	elif not cool:
		draw_set_transform(at, 0.0, Vector2(1.0, 0.8))
		draw_circle(Vector2.ZERO, r * u, KitArt.alpha(KitArt.c("red", 1), 0.45))
		draw_set_transform(Vector2.ZERO)
	var n := maxi(12, int(r / 5.0))
	for i in n:
		if hot or (i + k) % 2 == 0:
			var a := TAU * i / n
			draw_rect(Rect2((at + Vector2(cos(a) * r, sin(a) * ry)).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), red)


## M110b: THE THROTTLER's room: its 4 floor fans (a dotted cyan rim round each running one: the
## cool circle; the one that is off stands still, no rim), the WALL BAR filling along the north
## wall while the pulse is told (`state` 1), the whole floor burning but the cool circles (2).
func _heat(m: Dictionary, k: int, red: Color) -> void:
	var fr := StageRoom.floor_rect()
	var fans: Array = m["fans"]
	var off := int(m["off"])
	var r := float(m["r"])
	var state := int(m["state"])
	var u := clampf(float(m["u"]), 0.0, 1.0)
	var cy := KitArt.ramp("cyan")
	if state == 2:
		draw_rect(fr, KitArt.alpha(KitArt.c("red", 1), 0.6))
		for j in 110:
			var h := KitArt.hash3(j, k >> 1, 3)
			draw_rect(Rect2(fr.position + Vector2(h % int(fr.size.x - 9.0), (h >> 11) % int(fr.size.y - 9.0)), Vector2(PX, PX) * 3.0),
				KitArt.alpha(KitArt.c("red", 3 if j % 3 == 0 else 2), 0.8))
	elif state == 1:
		draw_rect(fr, KitArt.alpha(KitArt.c("red", 1), 0.06 + 0.22 * u))
	for i in fans.size():
		var at: Vector2 = fans[i]
		var on := i != off
		if on:
			if state > 0:
				draw_set_transform(at, 0.0, Vector2(1.0, 0.8))
				draw_circle(Vector2.ZERO, r, KitArt.alpha(cy[1], 0.75 if state == 2 else 0.2 + 0.3 * u))
				draw_set_transform(Vector2.ZERO)
			var n := 32
			for d in n:
				if state > 0 or d % 2 == 0:
					var a := TAU * (d + (0.5 if state > 0 and k % 2 == 1 else 0.0)) / n
					draw_rect(Rect2((at + Vector2(cos(a) * r, sin(a) * r * 0.8)).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0),
						cy[3] if state > 0 else KitArt.alpha(cy[2], 0.7))
		var kk := (k % 4) if on else 0
		var ft := KitArt.tex_of("raster_fan|%d|%d" % [kk, int(on)], func() -> KitBuf: return KitRaster.fan(kk, on))
		var fs := ft.get_size() * PX
		draw_texture_rect(ft, Rect2((at - fs / 2.0).round(), fs), false)
	if state > 0:
		var bar := Rect2(fr.position.x + 9.0, fr.position.y + 3.0, fr.size.x - 18.0, 15.0)
		draw_rect(bar.grow(PX), KitArt.ink())
		draw_rect(bar, KitArt.c("ink", 2))
		var fill := Rect2(bar.position, Vector2(roundf(bar.size.x * u), bar.size.y))
		draw_rect(fill, red)
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, PX)), KitArt.c("red", 4))
		if fill.size.x > PX:
			draw_rect(Rect2(fill.end.x - PX, fill.position.y, PX, fill.size.y), Color.WHITE)
		var pt := KitArt.tex_of("raster_plate|HEAT PULSE|2", func() -> KitBuf: return KitRaster.plate("HEAT PULSE", 2))
		var ps := pt.get_size() * PX
		draw_texture_rect(pt, Rect2(Vector2(roundf(fr.get_center().x - ps.x / 2.0), bar.end.y + 4.0 * PX), ps), false)


## M110b: VSYNC.SYS's beam: a red bar across the room with dark gaps, faint drawn lines above it;
## its gaps as pale columns down the room (shown before it runs: `live` false, the beam waits on
## the north wall and brightens with `u`); `next`: FRAME DROP's next two bands, faint; a WALL BAR
## on the west wall says how far down it is.
func _scan(m: Dictionary, k: int, red: Color) -> void:
	var fr := StageRoom.floor_rect()
	var th := float(m["th"])
	var live := bool(m["live"])
	var u := clampf(float(m["u"]), 0.0, 1.0)
	var gaps: Array = m["gaps"]
	var y := clampf(float(m["y"]), fr.position.y, fr.end.y)
	var bh := minf(th, fr.end.y - y)
	var bone := KitArt.ramp("bone")
	for q: Vector2 in gaps:
		var col := Rect2(q.x, y + bh, q.y, maxf(0.0, fr.end.y - y - bh))
		draw_rect(col, KitArt.alpha(bone[4], 0.1 + 0.08 * u))
		for yy in range(int(col.position.y) + 12, int(col.end.y) - 12, 24):
			if live or (yy / 24 + k) % 2 == 0 or u > 0.6:
				draw_rect(Rect2(q.x, yy, PX, 12.0), bone[3])
				draw_rect(Rect2(q.x + q.y - PX, yy, PX, 12.0), bone[3])
	var nxt: Array = m.get("next", [])
	for i in nxt.size():
		var y2 := float(nxt[i])
		if y2 >= fr.end.y or y2 < fr.position.y:
			continue
		var band := Rect2(fr.position.x, y2, fr.size.x, minf(th, fr.end.y - y2))
		draw_rect(band, KitArt.alpha(KitArt.c("red", 2), 0.34 / (i + 1) + 0.08))
		for q: Vector2 in gaps:
			draw_rect(Rect2(q.x, y2, q.y, band.size.y), KitArt.alpha(KitArt.c("ink", 1), 0.75))
	if live:
		for i in range(1, 10):
			var ly := y - i * 12.0
			if ly > fr.position.y:
				draw_rect(Rect2(fr.position.x, ly, fr.size.x, PX), KitArt.alpha(KitArt.c("red", 2), 0.5 * (1.0 - i / 10.0)))
	if bh > 0.0:
		draw_rect(Rect2(fr.position.x, y - PX, fr.size.x, bh + 2.0 * PX), KitArt.ink())
		draw_rect(Rect2(fr.position.x, y, fr.size.x, bh), KitArt.c("red", 2) if live else KitArt.c("red", 1).lerp(KitArt.c("red", 2), u))
		draw_rect(Rect2(fr.position.x, y, fr.size.x, PX), KitArt.c("red", 4))
		draw_rect(Rect2(fr.position.x, y + bh - PX, fr.size.x, PX), KitArt.c("red", 1))
		if live:
			for x in range(int(fr.position.x), int(fr.end.x) - 12, 24):
				draw_rect(Rect2(x + (k % 2) * 12.0, y + roundf(bh / 2.0 / PX) * PX - PX, 12.0, PX), Color.WHITE)
		for q: Vector2 in gaps:
			draw_rect(Rect2(q.x, y - PX, q.y, bh + 2.0 * PX), KitArt.ink())
			draw_rect(Rect2(q.x + PX, y, q.y - 2.0 * PX, bh), KitArt.c("ink", 1))
	# The west WALL BAR: how far down the beam is (it fills as the gaps are told, then runs down).
	var wb := Rect2(fr.position.x + 3.0, fr.position.y + 9.0, 12.0, fr.size.y - 18.0)
	draw_rect(wb.grow(PX), KitArt.ink())
	draw_rect(wb, KitArt.c("ink", 2))
	var prog := clampf((y - fr.position.y) / maxf(fr.size.y, 1.0), 0.0, 1.0) if live else 0.0
	draw_rect(Rect2(wb.position, Vector2(wb.size.x, roundf(wb.size.y * prog))), red)
	draw_rect(Rect2(wb.position.x, wb.position.y + roundf(wb.size.y * prog), wb.size.x, PX), Color.WHITE)


## M111b: DDOS.EXE's FLOOD. `bars`: [{side ("n" "s" "w" "e"), gaps [(start, width)]}], a WALL BAR
## along each of those walls with its gaps cut dark, and the gaps as pale lanes across the room
## (stand where two cross); `u` 0..1 while they are told. `walls`: [{side, at, gaps}], the ring
## walls on their way (a row of hollow rings on the line, none in a gap).
func _flood(m: Dictionary, k: int, red: Color) -> void:
	var fr := StageRoom.floor_rect()
	var u := clampf(float(m["u"]), 0.0, 1.0)
	var bone := KitArt.ramp("bone")
	for b: Dictionary in m["bars"]:
		var side := String(b["side"])
		var vert := side == "n" or side == "s"
		for q: Vector2 in b["gaps"]:
			var lane := Rect2(q.x, fr.position.y, q.y, fr.size.y) if vert else Rect2(fr.position.x, q.x, fr.size.x, q.y)
			draw_rect(lane, KitArt.alpha(bone[4], 0.07 + 0.07 * u))
			var along := int(lane.size.y if vert else lane.size.x)
			for d in range(12, along - 12, 24):
				if u >= 1.0 or (d / 24 + k) % 2 == 0:
					for e: float in [0.0, q.y - PX]:
						draw_rect(Rect2(q.x + e, fr.position.y + d, PX, 12.0) if vert else Rect2(fr.position.x + d, q.x + e, 12.0, PX), bone[3])
	for b: Dictionary in m["bars"]:
		var side := String(b["side"])
		var vert := side == "n" or side == "s"
		var bar := Rect2(fr.position.x + 9.0, fr.position.y + 3.0 if side == "n" else fr.end.y - 15.0, fr.size.x - 18.0, 12.0) if vert \
			else Rect2(fr.position.x + 3.0 if side == "w" else fr.end.x - 15.0, fr.position.y + 9.0, 12.0, fr.size.y - 18.0)
		draw_rect(bar.grow(PX), KitArt.ink())
		draw_rect(bar, KitArt.c("red", 1).lerp(red, u))
		if u >= 1.0 or k % 2 == 0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x, PX) if vert else Vector2(PX, bar.size.y)), KitArt.c("red", 4))
		for q: Vector2 in b["gaps"]:
			var cut := Rect2(q.x, bar.position.y - PX, q.y, bar.size.y + 2.0 * PX) if vert else Rect2(bar.position.x - PX, q.x, bar.size.x + 2.0 * PX, q.y)
			draw_rect(cut, KitArt.ink())
			draw_rect(cut.grow(-PX), KitArt.c("ink", 1))
	var rt := KitArt.tex("pingring", k % 2)
	var rs := rt.get_size() * PX
	for w: Dictionary in m["walls"]:
		var side := String(w["side"])
		var vert := side == "n" or side == "s"
		var at := float(w["at"])
		var lo := fr.position.x if vert else fr.position.y
		var hi := fr.end.x if vert else fr.end.y
		var c := lo + 18.0
		while c < hi - 6.0:
			var open := false
			for q: Vector2 in w["gaps"]:
				if c >= q.x - 6.0 and c <= q.x + q.y + 6.0:
					open = true
			if not open:
				var p := Vector2(c, at) if vert else Vector2(at, c)
				draw_texture_rect(rt, Rect2((p - rs / 2.0).round(), rs), false)
			c += 36.0


func _spot(p: Vector2, k: int) -> void:
	var cols := KitStage.zone_colors()
	var r := 24.0 - (k % 2) * PX
	draw_circle(p, r, KitArt.alpha(cols[3], 0.3))
	for i in 14:
		var a := TAU * i / 14.0
		draw_rect(Rect2((p + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), cols[0])
	draw_rect(Rect2(p.round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), cols[2])


func _cone(m: Dictionary, red: Color) -> void:
	var at: Vector2 = m["at"]
	var dir: Vector2 = m["dir"]
	var reach := float(m["reach"])
	var half := deg_to_rad(float(m["arc"]) * 0.5)
	var pts := PackedVector2Array([at])
	for i in 9:
		pts.append(at + dir.rotated(-half + half * 2.0 * i / 8.0) * reach)
	draw_colored_polygon(pts, KitStage.lane_color(float(m["u"])))
	for i in 9:
		var p: Vector2 = pts[i + 1]
		draw_rect(Rect2(p.round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), red)


## M81a: the jammer's beam: a thin red dashed line reaching for the player (solid red dots once
## it holds).
func _beam(from: Vector2, to: Vector2, u: float, k: int, red: Color) -> void:
	var n := int(from.distance_to(to) / (3.0 * PX))
	var dir := (to - from).normalized()
	for i in n:
		if u >= 1.0 or (i + k) % 3 != 0:
			var p := from + dir * (i * 3.0 * PX)
			draw_rect(Rect2(p.round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), red if (i % 2 == 0 or u >= 1.0) else KitArt.c("orange", 3))


## M103: a jammer booting as the room starts: radio rings rise from its dish (three, staggered,
## dotted, fading as they grow) and its lamp blinks red (steady under reduce_flashing).
func _boot(at: Vector2, u: float, k: int, red: Color) -> void:
	for j in 3:
		var f := fmod(u * 3.0 + j / 3.0, 1.0)
		var r := 4.0 * PX + f * 30.0 * PX
		var n := maxi(12, int(r / 3.0))
		for i in n:
			if (i + k) % 3 != 0:
				var a := TAU * i / n
				var q := at + Vector2(cos(a), sin(a)) * r
				draw_rect(Rect2(q.round() - Vector2(PX, PX), Vector2(2.0 * PX, 2.0 * PX)), KitArt.alpha(red, 1.0 - f * 0.7))
	var lit := SaveGame.reduce_flashing() or int(k / 2.0) % 2 == 0
	draw_rect(Rect2(at.round() - Vector2(PX, PX), Vector2(2.0 * PX, 2.0 * PX)), red if lit else KitArt.c("ink", 2))


## M81a: the well's four short red bars pointing inward (a WALL BAR in miniature).
func _inbars(at: Vector2, r: float, u: float, red: Color) -> void:
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0 + PI / 4.0)
		var a := at + d * r
		var b := at + d * (r - 8.0 * PX * maxf(0.3, u))
		var side := d.orthogonal() * PX
		draw_colored_polygon(PackedVector2Array([a + side, b + side, b - side, a - side]), red)


## M81a: a red-rimmed ZONE (a mimic's slow bubble).
func _zone(at: Vector2, r: float, k: int, red: Color) -> void:
	draw_circle(at, r, KitArt.alpha(KitArt.c("violet", 2), 0.22))
	var n := maxi(12, int(r / 6.0))
	for i in n:
		if (i + k) % 2 == 0:
			var a := TAU * i / n
			draw_rect(Rect2((at + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), red)


## M81c: TIME's copy, a red-rimmed clock bubble (faint cyan inside, two hands; the minute hand
## steps, steady under reduce_flashing).
func _field(at: Vector2, r: float, k: int, red: Color) -> void:
	draw_circle(at, r, KitArt.alpha(KitArt.c("cyan", 2), 0.2))
	var n := maxi(12, int(r / 6.0))
	for i in n:
		var a := TAU * i / n
		draw_rect(Rect2((at + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), red)
	var step := 0 if SaveGame.reduce_flashing() else k % 12
	var hm := -PI / 2.0 + TAU * step / 12.0
	for i in 6:
		draw_rect(Rect2((at + Vector2(cos(hm), sin(hm)) * i * PX * 1.5).round(), Vector2(PX, PX)), KitArt.c("bone", 4))
		draw_rect(Rect2((at + Vector2(0, -1) * i * PX).round(), Vector2(PX, PX)) if i < 4 else Rect2(), KitArt.c("bone", 3))


## M81a: a red X SPOT (a mimic's blink).
func _x_spot(at: Vector2, k: int, red: Color) -> void:
	_spot(at, k)
	for i in range(-4, 5):
		for s: float in [-1.0, 1.0]:
			draw_rect(Rect2((at + Vector2(i, i * s) * PX).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), red)


## M81a: a rootkit's spikes along one arm (bone shards with red tips, every 8 art px).
func _spikes(from: Vector2, to: Vector2) -> void:
	var dir := (to - from).normalized()
	var n := int(from.distance_to(to) / (8.0 * PX))
	var bone := KitArt.c("bone", 3)
	for i in range(1, n + 1):
		var p := (from + dir * (i * 8.0 * PX)).round()
		draw_rect(Rect2(p - Vector2(2, 3) * PX, Vector2(4, 5) * PX), KitArt.ink())
		draw_rect(Rect2(p - Vector2(1, 2) * PX, Vector2(2, 4) * PX), bone)
		draw_rect(Rect2(p - Vector2(1, 3) * PX, Vector2(2, 1) * PX), KitArt.c("red", 3))


## M79b: DEFRAG's WALL BAR along the west or east wall: a cell a slot, filling from the top as
## `u` goes 0..1 (the tell), the gaps dark holes with a dotted heap rim; the rows it will sweep
## shown faintly across the floor.
func _bar(m: Dictionary, k: int, red: Color) -> void:
	var slots: Array = m["slots"]
	var gaps: Array = m["gaps"]
	var u := float(m["u"])
	var dir: Vector2 = m["dir"]
	if slots.size() < 2:
		return
	var pitch := (slots[1] as Vector2).distance_to(slots[0])
	var fr := StageRoom.floor_rect()
	var across := absf(dir.x) * fr.size.x + absf(dir.y) * fr.size.y
	var h := KitArt.ramp("heap")
	for i in slots.size():
		var p: Vector2 = slots[i]
		var cell := Rect2((p - Vector2(9.0, pitch * 0.5 - 3.0)).round(), Vector2(18.0, pitch - 6.0).round())
		if i in gaps:
			draw_rect(cell, KitArt.c("ink", 0))
			for y in range(0, int(cell.size.y), 6):
				draw_rect(Rect2(cell.position + Vector2(0, y), Vector2(PX, PX)), h[4])
				draw_rect(Rect2(cell.position + Vector2(cell.size.x - PX, y), Vector2(PX, PX)), h[4])
			continue
		# The row it will sweep, faint, then the cell (lit once the fill has passed it).
		var row_end := p + dir * across
		var half := Vector2(0, pitch * 0.5 - 4.0)
		draw_colored_polygon(PackedVector2Array([p - half, row_end - half, row_end + half, p + half]), KitStage.lane_color(u * 0.3))
		draw_rect(cell.grow(PX), KitArt.ink())
		var on := float(i + 1) / slots.size() <= u + 0.001
		draw_rect(cell, red if on else KitArt.c("ink", 2))
		if on and (k + i) % 2 == 0:
			draw_rect(Rect2(cell.position + Vector2(PX, PX), Vector2(cell.size.x - 2.0 * PX, PX)), KitArt.c("red", 4))
