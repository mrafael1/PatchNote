class_name KitMods5
extends RefCounted
## M130 (owner picks 2026-12-14): the art of the Magnet module: its icon (a red horseshoe, poles up),
## its widget (a layout per state: KitStates.BY_LEVEL) and install sweep, and what it draws in the
## room (MagnetFx): SCRAPYARD's crate pieces and the bend's field spark. Presentation only: plain
## values in, pixels out. No RNG, no rules.

const IDS: Array[String] = ["magnet"]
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


## The module's 16 x 16 icon: the horseshoe, poles up, the field between its poles.
static func icon(_id: String, _r: Array) -> KitBuf:
	var b := KitBuf.new(16, 16)
	var m := horseshoe(11, 10, 3, 3).rot90().rot90().rot90()   # poles up: 12 x 13
	b.blit(m, 2, 1)
	b.rect(7, 2, 2, 1, KitArt.c("cyan", 4)).rect(7, 4, 2, 1, KitArt.c("cyan", 2))   # the field between the poles
	return b


static func widget(g: KitBuf, _id: String, s: Dictionary, t: float) -> void:
	_magnet(g, s, t)


## A widget's state `u` (0..1) through its install sweep: the field wakes, the counter climbs.
static func sweep(_id: String, s: Dictionary, u: float) -> Dictionary:
	var out := s.duplicate()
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
