class_name KitMods5
extends RefCounted
## M130 (owner picks 2026-12-14): the art of the Magnet module: its icon (a red horseshoe, poles up),
## its widget (a layout per state: KitStates.BY_LEVEL) and install sweep, and what it draws in the
## room (MagnetFx): SCRAPYARD's crate pieces and the bend's field spark. Presentation only: plain
## values in, pixels out. No RNG, no rules.
## M131: the Trace module's too: its icon (a copper loop round a spark), its widget per state, its
## sweep and the copper loop the install sign draws (TraceFx draws the room's trace itself).

const IDS: Array[String] = ["magnet", "trace"]
static var _shoe: KitBuf   ## the widget's horseshoe, drawn once
const SCRAP_KINDS := 4
## The crate's pieces (the crate's wood, its iron band): a board, a corner, a splinter, a band bit.
const SCRAP := [
	["XXXXXXX", "XwwwwwX", "XoooooX", "XXXXXXX"],
	["XXXX.", "XwwX.", "XwoXX", "XooiX", "XXXXX"],
	["...XX", "..XwX", ".XwX.", "XoX..", "XX..."],
	["XXXXX", "XiiiX", "XiwiX", "XXXXX"],
]


static func has(id: String) -> bool:
	return id in IDS


## A horseshoe magnet opening to the right, `w` x `h` (before its 1 px ink outline), arms `arm` thick,
## the poles' last `tip` columns bare metal. Lit from the top.
static func horseshoe(w: int, h: int, arm: int, tip: int) -> KitBuf:
	var b := KitBuf.new(w, h)
	var rd := KitArt.ramp("red")
	var gy := KitArt.ramp("grey")
	var r := h / 2.0
	var c := Vector2(r - 0.5, h / 2.0 - 0.5)
	for j in h:
		for i in w:
			var on := false
			if i < r:
				var d := Vector2(i, j).distance_to(c)
				on = d <= r - 0.25 and d >= r - arm - 0.25
			else:
				on = j < arm or j >= h - arm
			if not on:
				continue
			var top := j == 0 or (j == h - arm and i >= r)
			var low := j >= h - 2
			if i >= w - tip:
				b.put(i, j, Color.WHITE if top else (gy[2] if low else gy[3]))
			else:
				var col: Color = rd[4] if top else (rd[1] if low else (rd[3] if j < h / 2 else rd[2]))
				b.put(i, j, col)
	return b.outlined(KitArt.ink())


## The module's 16 x 16 icon: the horseshoe, poles up, the field between its poles. M131 Trace: a
## copper loop closed round a cyan spark, a pad where it closed.
static func icon(id: String, _r: Array) -> KitBuf:
	if id == "trace":
		var t := KitBuf.new(16, 16)
		loop(t, 1, 2, 14, 12, KitArt.ramp("orange"), true)
		t.grid(["..X", ".X.", "XXX", ".X.", "X.."], {"X": KitArt.c("cyan", 4)}, 7, 5)
		t.put(6, 7, KitArt.c("cyan", 2)).put(10, 7, KitArt.c("cyan", 2))
		return t
	var b := KitBuf.new(16, 16)
	var m := horseshoe(11, 10, 3, 3).rot90().rot90().rot90()   # poles up: 12 x 13
	b.blit(m, 2, 1)
	b.rect(7, 2, 2, 1, KitArt.c("cyan", 4)).rect(7, 4, 2, 1, KitArt.c("cyan", 2))   # the field between the poles
	return b


static func widget(g: KitBuf, id: String, s: Dictionary, t: float) -> void:
	if id == "trace":
		_trace(g, s, t)
	else:
		_magnet(g, s, t)


## A widget's state `u` (0..1) through its install sweep: the field wakes, the counter climbs.
## M131 Trace: the loop is laid, then it zaps.
static func sweep(id: String, s: Dictionary, u: float) -> Dictionary:
	var out := s.duplicate()
	if id == "trace":
		out["lay"] = u > 0.1 and u < 0.6
		out["zap"] = u >= 0.6 and u < 0.9
		out["n"] = 1 if u >= 0.6 else 0
		out["wire"] = u > 0.3 and u < 0.5
		return out
	out["pull"] = u > 0.15 and u < 0.85
	out["n"] = int(round(u * 3.0))
	return out


## A small coin (5 x 5) in the window.
static func _bit(g: KitBuf, x: int, y: int, lit: bool) -> void:
	if lit:
		KitCard.coin(g, 5, x, y)
	else:
		g.grid([".XXX.", "XXXXX", "XXXXX", "XXXXX", ".XXX."], {"X": KitArt.c("gold", 1)}, x, y)


## Magnet. s: level, n (bits pulled from across the room), pull (it carries something now), bend
## (a shot was just bent), orbit (bits circling now), rod (LIGHTNING ROD: the bend pulls in).
## PROTOTYPE: the magnet in its window, bits flying at its poles, the counter. 1.0: + the bend lamp (a
## shot's path curving off; LIGHTNING ROD: curving in). OVERCLOCKED: + the orbit lamp (a ring of bits).
static func _magnet(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("red")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var still := bool(s.get("still", false))
	var pull := bool(s.get("pull", false))
	var cy := KitArt.ramp("cyan")
	var vi := KitArt.ramp("violet")
	var mt := KitArt.ramp("mint")
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	# The window: the magnet on its left, poles right, the field between the poles.
	KitCard._lcd(g, 3, 3, 38, 38, true)
	if _shoe == null:
		_shoe = horseshoe(20, 20, 6, 4)
	g.blit(_shoe, 5, 12)
	# The field: three dotted arcs off the poles (cyan, bright while it pulls).
	var fc: Color = cy[3] if pull else cy[1]
	var ph := 0 if still or not pull else int(t * 8.0) % 3
	for a in 3:
		var x := 28 + a * 3
		for j in range(14, 31):
			if (j + ph + a) % 3 == 0:
				var bow := absi(j - 22) / 4
				g.put(x - bow, j, fc)
	# The bits flying in (three, at their phase; still: resting at the far wall).
	var n := 3 if pull else 1
	for i in n:
		var u := 0.0 if still or not pull else fmod(t * 1.6 + i / 3.0, 1.0)
		var bx := roundi(lerpf(34.0, 26.0, u))
		var rows: Array[int] = [8, 20, 31]
		var by: int = rows[i] if pull else 20
		by = roundi(lerpf(float(by), 20.0, u * 0.6))
		_bit(g, bx, by, pull)
	# The counter: bits pulled from across the room.
	g.rect(43, 3, 18, 10, k).rect(44, 4, 16, 8, KitArt.c("ink", 1))
	var num := str(clampi(int(s.get("n", 0)), 0, 999))
	var nw := num.length() * 4 - 1
	KitCard.digits3(g, num, 52 - nw / 2, 6, KitArt.c("gold", 4) if pull else KitArt.c("gold", 2))
	if lv >= 1:
		# The bend lamp: a shot's path curving off its line (LIGHTNING ROD: in, mint).
		var bend := bool(s.get("bend", false))
		var rod := bool(s.get("rod", false))
		var lit: Array = mt if rod else vi
		g.rect(43, 15, 18, 12, k).rect(44, 16, 16, 10, KitArt.c("ink", 1))
		var lc: Color = lit[4] if bend else lit[1]
		var path: Array[Vector2i] = [Vector2i(45, 24), Vector2i(47, 23), Vector2i(49, 22), Vector2i(51, 21), Vector2i(53, 21)]
		var tail: Array[Vector2i] = [Vector2i(55, 20), Vector2i(57, 19), Vector2i(58, 17)]
		if rod:
			tail = [Vector2i(55, 22), Vector2i(57, 23), Vector2i(58, 24)]
		for p: Vector2i in path:
			g.rect(p.x, p.y, 2, 1, lc)
		for p: Vector2i in tail:
			g.rect(p.x, p.y, 2, 1, lc)
		g.rect(52, 17, 1, 1, cy[3] if bend else cy[1])   # the magnet's pull, a field tick over the bend
		if lv >= 2:
			# The orbit lamp: a ring of bits; they turn while some circle.
			var on := int(s.get("orbit", 0)) > 0
			g.rect(43, 29, 18, 12, k).rect(44, 30, 16, 10, KitArt.c("ink", 1))
			var turn := 0 if still or not on else int(t * 10.0) % 8
			for i in 8:
				var a := TAU * (i + turn) / 8.0
				var px := roundi(52.0 + cos(a) * 6.0)
				var py := roundi(35.0 + sin(a) * 3.0)
				g.put(px, py, KitArt.c("gold", 4) if on and i % 2 == 0 else KitArt.c("gold", 1))
			g.rect(51, 34, 2, 2, Color.WHITE if on else KitArt.c("grey", 2))
		else:
			KitCard.screw(g, 46, 33)
			KitCard.screw(g, 55, 33)
	else:
		KitCard.screw(g, 46, 20)
		KitCard.screw(g, 55, 33)


# --- in the room ------------------------------------------------------------------------------

## SCRAPYARD: crate piece `i` (the crate's wood and iron).
static func scrap(i: int) -> KitBuf:
	var rows: Array = SCRAP[clampi(i, 0, SCRAP_KINDS - 1)]
	var w := 0
	for row: String in rows:
		w = maxi(w, row.length())
	var b := KitBuf.new(w, rows.size())
	return b.grid(rows, {"X": KitArt.ink(), "w": KitArt.c("bone", 3), "o": KitArt.c("orange", 2), "i": KitArt.c("grey", 3)}, 0, 0)


## The bend's spark round a shot (9 x 9): a broken field ring, violet (LIGHTNING ROD: mint), inked.
static func spark(rod: bool) -> KitBuf:
	var r := KitArt.ramp("mint" if rod else "violet")
	return KitBuf.new(9, 9).grid(["..kXXXk..", ".X.....X.", "k.......k", "X.......X", "X.......X", "X.......X", "k.......k", ".X.....X.",
		"..kXXXk.."], {"X": r[4], "k": r[2]}, 0, 0)


# --- M131: Trace ---------------------------------------------------------------------------------

## A rectangular copper trace loop `w` x `h` at (x, y): 2 px wide, cut corners, a lit top edge, ink
## round it (`pads`: a solder pad on its bottom edge where the loop closed).
static func loop(g: KitBuf, x: int, y: int, w: int, h: int, cu: Array, pads := false) -> void:
	var k := KitArt.ink()
	for i in range(1, w - 1):
		for j: int in [0, h - 1]:
			g.put(x + i, y + j, k)
	for j in range(1, h - 1):
		for i: int in [0, w - 1]:
			g.put(x + i, y + j, k)
	for i in range(2, w - 2):
		g.put(x + i, y + 1, cu[4]).put(x + i, y + h - 2, cu[2])
	for j in range(2, h - 2):
		g.put(x + 1, y + j, cu[3]).put(x + w - 2, y + j, cu[2])
	g.put(x + 1, y + 1, k).put(x + w - 2, y + 1, k).put(x + 1, y + h - 2, k).put(x + w - 2, y + h - 2, k)
	for j in range(2, h - 2):
		g.put(x + 2, y + j, k).put(x + w - 3, y + j, k)
	for i in range(3, w - 3):
		g.put(x + i, y + 2, k).put(x + i, y + h - 3, k)
	if pads:
		var m := x + w / 2
		g.rect(m - 1, y + h - 3, 3, 3, KitArt.c("gold", 4)).put(m, y + h - 2, k)


## The loop the widget draws: its points round the window's square (clockwise from the top left).
static func _ring_pts() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(9, 33):
		out.append(Vector2i(i, 9))
	for j in range(9, 33):
		out.append(Vector2i(33, j))
	for i in range(33, 9, -1):
		out.append(Vector2i(i, 33))
	for j in range(33, 9, -1):
		out.append(Vector2i(9, j))
	return out


## Trace. s: level, n (loops closed), lay (a trace is being laid now), zap (a loop just zapped),
## hold (M132.5: the draw key held), auto (M132.5: overclocked, it draws with no key), wire (M132.2:
## a live trace just hurt an enemy).
## PROTOTYPE: a copper loop in its window laid by a running head, three bugs inside (a loop zaps
## every one: all three light), a fourth bug on the wire itself (the live wire: it lights on a wire
## hit), the counter.
## M132.5 (owner 2026-12-15: hold to draw from V0.1): PROTOTYPE and 1.0 the key lamp (the dash
## key's cap, pressed down and gold with the pen-line beside it while held: hold to draw).
## 1.0: + the stun lamp (stars over a bolt). OVERCLOCKED: the key lamp becomes the trail lamp (no
## key: a footprint and the copper trail it lays behind it, its head running: it always draws).
static func _trace(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("orange")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var still := bool(s.get("still", false))
	var lay := bool(s.get("lay", false))
	var zap := bool(s.get("zap", false))
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	KitCard._lcd(g, 3, 3, 38, 38, true)
	# The board's grid, faint.
	for j in range(6, 40, 6):
		for i in range(6, 40, 6):
			g.put(i, j, KitArt.c("ink", 2))
	# The loop: laid by a head running round it (lay), whole and dim (rest), whole and bright (zap).
	var ring := _ring_pts()
	var u := 1.0 if still or not lay else fmod(t * 0.9, 1.0)
	var shown := ring.size() if not lay or still else roundi(u * ring.size())
	for i in shown:
		var p: Vector2i = ring[i]
		var c: Color = (cy[4] if (i / 3) % 2 == int(t * 12.0) % 2 and not still else Color.WHITE) if zap else (gd[3] if lay else r[3])
		g.rect(p.x, p.y, 2, 2, c)
	if lay and not still and shown > 0 and shown < ring.size():
		var h: Vector2i = ring[shown - 1]
		g.rect(h.x - 1, h.y - 1, 4, 4, Color.WHITE)
	# The pads where pieces meet.
	for q: Vector2i in [Vector2i(8, 8), Vector2i(32, 8), Vector2i(8, 32), Vector2i(32, 32)]:
		g.rect(q.x, q.y, 4, 4, k).rect(q.x + 1, q.y + 1, 2, 2, gd[4] if zap else gd[2])
	# The bugs inside: a zap lights every one cyan (M132.2: a loop zaps all of them).
	for q: Vector2i in [Vector2i(14, 14), Vector2i(24, 17), Vector2i(17, 24)]:
		g.grid(KitMods.BUG, {"X": cy[4] if zap else KitArt.c("red", 3), "k": k}, q.x, q.y)
		if zap and not still:
			g.grid(["..X", ".X.", "XXX", ".X.", "X.."], {"X": Color.WHITE}, q.x + 5, q.y - 3)
	# The live wire: a bug on the trace itself, lit gold when the wire bites.
	var wire := bool(s.get("wire", false))
	g.rect(30, 19, 7, 7, k)
	g.grid(KitMods.BUG, {"X": gd[4] if wire else KitArt.c("red", 2), "k": k}, 31, 20)
	if wire and not still:
		g.put(29, 18, Color.WHITE).put(37, 18, Color.WHITE).put(29, 26, Color.WHITE).put(37, 26, Color.WHITE)
	# The counter: loops closed.
	g.rect(43, 3, 18, 10, k).rect(44, 4, 16, 8, KitArt.c("ink", 1))
	var num := str(clampi(int(s.get("n", 0)), 0, 999))
	var nw := num.length() * 4 - 1
	KitCard.digits3(g, num, 52 - nw / 2, 6, gd[4] if zap else gd[2])
	if lv >= 1:
		# The stun lamp: a bolt and two stars over it.
		g.rect(43, 15, 18, 12, k).rect(44, 16, 16, 10, KitArt.c("ink", 1))
		var bc: Color = cy[4] if zap else cy[1]
		g.grid(["..XX", ".XX.", "XXXX", ".XX.", "XX.."], {"X": bc}, 50, 19)
		var sc: Color = gd[4] if zap else gd[1]
		g.grid([".X.", "XXX", ".X."], {"X": sc}, 45, 17).grid([".X.", "XXX", ".X."], {"X": sc}, 56, 17)
	else:
		KitCard.screw(g, 46, 20)
		KitCard.screw(g, 55, 20)
	if lv >= 2:
		_trail_lamp(g, still, t)
	else:
		_key_lamp(g, bool(s.get("hold", false)))


## M132.5: the key lamp (PROTOTYPE, 1.0: hold to draw): the dash key's cap, and the pen-line it lays.
## Held: the cap pressed down a pixel and gold, the line lit; else the cap bone, the line dim.
static func _key_lamp(g: KitBuf, hold: bool) -> void:
	var r := KitArt.ramp("orange")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(43, 29, 18, 12, k).rect(44, 30, 16, 10, KitArt.c("ink", 1))
	var y := 32 if hold else 31
	g.rect(45, y, 7, 7, k).rect(46, y + 1, 5, 5, gd[4] if hold else KitArt.c("bone", 2))
	g.grid(["..X..", ".XXX.", "XXXXX"], {"X": k}, 46, y + 2)
	if not hold:
		g.rect(45, 38, 7, 1, KitArt.c("bone", 0))   # the cap's side: it stands up
	# The line it draws: a pen head and the copper behind it.
	var c: Color = gd[3] if hold else r[1]
	g.rect(53, 35, 6, 1, c).rect(53, 36, 6, 1, r[2] if hold else KitArt.c("ink", 2))
	g.rect(58, 33, 2, 2, Color.WHITE if hold else r[1])


## M132.5: the trail lamp (OVERCLOCKED: it always draws, no key): a footprint, the copper trail
## behind it, a gold head running along the trail (still: it rests at the foot).
static func _trail_lamp(g: KitBuf, still: bool, t: float) -> void:
	var r := KitArt.ramp("orange")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(43, 29, 18, 12, k).rect(44, 30, 16, 10, KitArt.c("ink", 1))
	# The trail: a wave from the lamp's left edge to the foot.
	var ys: Array[int] = [36, 36, 35, 34, 34, 35, 36, 36, 35, 34, 34]
	for i in ys.size():
		g.rect(45 + i, ys[i], 1, 2, r[3] if i % 2 == 0 else r[2])
	var head := ys.size() - 1 if still else int(fmod(t * 14.0, float(ys.size())))
	g.rect(45 + head, ys[head] - 1, 2, 2, gd[4])
	# The footprint at the trail's end.
	g.grid([".XX", "XXX", "XXX", ".X.", "XX."], {"X": KitArt.c("bone", 3)}, 57, 32)


## TraceFx: the colours of a trace `age` (0..1 of its life) old: [glow, core].
static func trace_cols(age: float) -> Array[Color]:
	var r := KitArt.ramp("orange")
	var gd := KitArt.ramp("gold")
	var fade := clampf(1.0 - age, 0.25, 1.0)
	var glow: Color = r[2]
	glow.a = 0.9 * fade
	var core: Color = gd[3] if age < 0.5 else r[3]
	core.a = fade
	return [glow, core]
