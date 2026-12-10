class_name KitMods3
extends RefCounted
## M108 (owner 2026-12-09, the v21 mockup): the art of the Katana and the Parry modules: their
## icons, their widgets (a layout per state: KitStates.BY_LEVEL) and install sweeps, the blade
## card's tray (the edge recovering), and what they draw in the room: a cut's crescent, the
## Parry's arc, ONE CUT's line. Presentation only: plain values in, pixels out. No RNG, no rules.

const IDS: Array[String] = ["katana", "parry"]
## A blade across the tile, its guard and its wrapped grip.
const KATANA := ["", "............WW..", "...........WWw..", "..........WWw...", ".........WWw....", "........WWw.....",
	".......WWw......", "......WWw.......", "..o..WWw........", "..oo.Ww.........", "...ooo..........", "...xooo.........",
	"..xXx.oo........", ".xXx............", ".Xx............."]
## A guard arc, a shot turned back along it.
const PARRY := ["", ".....XXXXXX.....", "...XXwwwwwwXX...", "..XwwX....XwwX..", "..XX........XX..", ".XwX...WW...XwX.",
	".XwX..WWWW..XwX.", ".XwX.WWWWWW.XwX.", ".XwX...WW...XwX.", ".XwX...WW...XwX.", "..XX...WW.......", "..XwX..WW.o.....",
	"...XwX....oo.o..", "....XXw......o..", "......X........."]
## A small diamond (a cut of the string).
const CUT := ["..X..", ".XXX.", "XXXXX", ".XXX.", "..X.."]


static func has(id: String) -> bool:
	return id in IDS


## The module's 16 x 16 icon in its tag's ramp `r`.
static func icon(id: String, r: Array) -> KitBuf:
	var b := KitBuf.new(16, 16)
	if id == "katana":
		var gd := KitArt.ramp("gold")
		return b.grid(KATANA, {"W": Color.WHITE, "w": KitArt.c("grey", 3), "o": gd[3], "X": r[3], "x": r[1]}, 1, 0)
	return b.grid(PARRY, {"X": r[3], "w": r[4], "W": Color.WHITE, "o": KitArt.c("gold", 4)}, 0, 0)


static func widget(g: KitBuf, id: String, s: Dictionary, t: float) -> void:
	if id == "katana":
		_katana(g, s, t)
	else:
		_parry(g, s, t)


## A widget's state `u` (0..1) through its install sweep: the edge's gauge fills; the
## dial's needle crosses its window.
static func sweep(id: String, s: Dictionary, u: float) -> Dictionary:
	var out := s.duplicate()
	if id == "katana":
		out["edge"] = u
		out["dash"] = u
	else:
		out["stance"] = u
		out["cool"] = 0.0
		out["od"] = u
		out["od_s"] = ceili(u * 3.0)
	return out


## The blade on a rack (art px), its edge toward the right. `hot`: the overclocked edge (cyan).
static func _blade(g: KitBuf, x: int, y: int, n: int, hot: bool, up: bool) -> void:
	var k := KitArt.ink()
	var gd := KitArt.ramp("gold")
	var rd := KitArt.ramp("red")
	var cy := KitArt.ramp("cyan")
	var gy := KitArt.ramp("grey")
	var by := y - (1 if up else 0)
	g.rect(x - 1, by - 1, n + 9, 4, k)
	g.rect(x, by, 5, 2, rd[2]).put(x + 1, by, rd[4]).put(x + 3, by, rd[4])
	g.rect(x + 5, by - 2, 2, 6, k).rect(x + 5, by - 1, 1, 4, gd[3]).put(x + 5, by - 1, gd[4])
	g.rect(x + 7, by, n, 1, Color.WHITE if not hot else cy[4]).rect(x + 7, by + 1, n - 1, 1, gy[3] if not hot else cy[3])
	g.put(x + 7 + n, by, k).put(x + 6 + n, by + 1, k)


## Katana. s: level, edge (0..1: the edge recovered; 1: a slash is ready), swing, dash (0..1),
## fresh (a kill just brought the dash back), held.
## PROTOTYPE: the blade on its rack, the EDGE gauge (it refills after a slash, gold and lit when
## ready). 1.0: + the LONG DASH strip (a long path, three chevrons, its lamp; white when a kill
## refreshed it). OVERCLOCKED: the blade hot, an arc over it, + the wave cell.
static func _katana(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("orange")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var edge := clampf(float(s.get("edge", 1.0)), 0.0, 1.0)
	var gy := KitArt.ramp("grey")
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	KitCard._lcd(g, 3, 3, 40, 24, true)
	# The rack: two posts on a base, the blade laid across them.
	for px: int in [12, 32]:
		g.rect(px, 14, 2, 8, gy[2]).rect(px, 14, 1, 8, gy[3]).rect(px - 1, 22, 4, 1, gy[1])
	_blade(g, 6, 12, 26, lv >= 2, bool(s.get("swing", false)))
	if lv >= 2:
		# The wave's arc over the hot blade.
		for i in 13:
			var a := PI * (0.2 + 0.6 * i / 12.0)
			g.put(roundi(25.0 - cos(a) * 12.0), roundi(10.0 - sin(a) * 4.0), cy[3 if i % 4 != 0 else 4])
	# The edge: one tall gauge. It empties on a slash and refills from the bottom (orange); full,
	# it turns gold with one white cut across it: the strong slash is ready.
	var ready := edge >= 1.0
	g.rect(45, 3, 16, 24, k).rect(46, 4, 14, 22, KitArt.c("ink", 1))
	var fill := roundi(22.0 * edge)
	if fill > 0:
		g.rect(46, 4 + 22 - fill, 14, fill, gd[3] if ready else r[2]).rect(46, 4 + 22 - fill, 14, 1, gd[4] if ready else r[4])
	for i in 9:
		g.put(49 + i, 19 - i * 1, Color.WHITE if ready else KitArt.c("ink", 3))
		g.put(49 + i, 20 - i * 1, Color.WHITE if ready else KitArt.c("ink", 3))
	# 1.0: the long dash: a long path, three chevrons, its lamp (the dash is ready; white for a
	# moment when a kill brought it back).
	if lv >= 1:
		var dash_ok := float(s.get("dash", 1.0)) >= 1.0
		var fresh := bool(s.get("fresh", false))
		var c: Color = Color.WHITE if fresh else (cy[3] if dash_ok else KitArt.c("ink", 3))
		g.rect(3, 29, 40, 12, k).rect(4, 30, 38, 10, KitArt.c("ink", 1))
		g.rect(6, 35, 12, 1, c)
		for i in 3:
			g.grid(["X..", "XX.", "XXX", "XX.", "X.."], {"X": c}, 19 + i * 4, 33)
		KitTower._led(g, 35, 33, cy, dash_ok)
	else:
		KitCard.screw(g, 4, 37)
		KitCard.screw(g, 38, 37)
	# Overclocked: the wave cell (three crescents leaving).
	if lv >= 2:
		g.rect(45, 29, 16, 12, k).rect(46, 30, 14, 10, KitArt.c("ink", 1))
		var ph := 0 if bool(s.get("still", false)) else int(t * 6.0) % 3
		for i in 3:
			var c2: Color = cy[4] if i == ph else cy[2]
			var x := 48 + i * 4
			g.put(x, 32, c2).put(x + 1, 33, c2).rect(x + 2, 34, 1, 2, c2).put(x + 1, 36, c2).put(x, 37, c2)
	else:
		KitCard.screw(g, 57, 37)


## Parry. s: level, stance (0..1 through the stance; -1: none), win (the window's seconds), cool
## (1..0: the miss's cooldown), od (0..1: Overdrive left), od_s, ok (a parry just landed).
## PROTOTYPE: the timing dial with its narrow gold window, the cooldown column. 1.0: a wider
## window, + the dash-reset lamp. OVERCLOCKED: + the Overdrive meter and its seconds.
static func _parry(g: KitBuf, s: Dictionary, _t: float) -> void:
	var r := KitArt.ramp("violet")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var gd := KitArt.ramp("gold")
	var mt := KitArt.ramp("mint")
	var ok := bool(s.get("ok", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	# The dial.
	var cx := 18.0
	var cy := 18.0
	g.disc(cx, cy, 15.5, k).disc(cx, cy, 14.5, r[3] if not ok else gd[4]).disc(cx, cy, 13.5, k).disc(cx, cy, 12.5, KitArt.c("ink", 1))
	for i in 12:
		var a := TAU * i / 12.0
		g.put(roundi(cx + cos(a) * 11.0), roundi(cy + sin(a) * 11.0), r[2])
	# The window: a gold arc at the top, as wide as the stance is long.
	var half := deg_to_rad(18.0 + 80.0 * (float(s.get("win", 0.2)) - 0.2))
	var steps := 24
	for i in steps + 1:
		var a := -PI / 2.0 - half + 2.0 * half * i / steps
		for rr: float in [10.0, 11.0, 12.0]:
			g.put(roundi(cx + cos(a) * rr), roundi(cy + sin(a) * rr), gd[4] if rr > 10.5 else gd[3])
	# The needle: at rest before the window; it crosses it while the stance runs.
	var st := float(s.get("stance", -1.0))
	var na := -PI / 2.0 - half - 0.5
	if st >= 0.0:
		na = -PI / 2.0 - half + 2.0 * half * clampf(st, 0.0, 1.0)
	elif ok:
		na = -PI / 2.0
	for p in KitBuf.points(cx, cy, cx + cos(na) * 9.0, cy + sin(na) * 9.0):
		g.put(p.x, p.y, Color.WHITE)
	g.rect(cx - 1, cy - 1, 3, 3, k).put(cx, cy, gd[4] if st >= 0.0 or ok else r[4])
	# The cooldown column: full and mint when ready; it refills from the bottom after a miss.
	var cool := clampf(float(s.get("cool", 0.0)), 0.0, 1.0)
	g.rect(37, 3, 7, 31, k).rect(38, 4, 5, 29, KitArt.c("ink", 1))
	var fill := roundi(29.0 * (1.0 - cool))
	if fill > 0:
		var col: Color = mt[3] if cool <= 0.0 else KitArt.c("red", 3)
		g.rect(38, 4 + 29 - fill, 5, fill, col).rect(38, 4 + 29 - fill, 1, fill, mt[4] if cool <= 0.0 else KitArt.c("red", 4))
	# 1.0: the dash-reset lamp (two chevrons falling back into the dash).
	if lv >= 1:
		g.rect(47, 3, 14, 20, k).rect(48, 4, 12, 18, KitArt.c("ink", 1))
		for i in 2:
			g.grid(["X...X", ".X.X.", "..X.."], {"X": Color.WHITE if ok else r[4]}, 51, 7 + i * 5)
		KitTower._led(g, 52, 17, mt, ok)
	else:
		KitCard.screw(g, 52, 6)
	# Overclocked: the Overdrive's seconds and its meter along the bottom.
	if lv >= 2:
		var od := clampf(float(s.get("od", 0.0)), 0.0, 1.0)
		g.rect(47, 24, 14, 10, k).rect(48, 25, 12, 8, KitArt.c("ink", 1))
		var txt := str(clampi(int(s.get("od_s", 0)), 0, 9))
		KitArt.text(g, txt, 52, 26, gd[4] if od > 0.0 else KitArt.c("ink", 3))
		var cells := 8
		var on := ceili(od * cells)
		for i in cells:
			g.rect(3 + i * 7, 36, 7, 6, k).rect(4 + i * 7, 37, 5, 4, (gd[4] if i < on else KitArt.c("ink", 2)))
			if i < on:
				g.rect(4 + i * 7, 37, 5, 1, Color.WHITE)
	else:
		KitCard.screw(g, 4, 38)
		KitCard.screw(g, 57, 38)
		if lv >= 1:
			KitCard.screw(g, 52, 27)


## The blade card's tray (36 x 8, where a gun's rounds are): the edge, a bar of 8 cells filling
## as it recovers (`cells` 0..8); full, it is gold with a white diamond at its end: slash ready.
static func blade_tray(cells: int) -> KitBuf:
	var g := KitBuf.new(36, 8)
	var gd := KitArt.ramp("gold")
	var o := KitArt.ramp("orange")
	var full := cells >= 8
	g.rect(0, 0, 36, 8, KitArt.c("ink", 1))
	for i in 8:
		var lit := i < cells
		g.rect(2 + i * 3, 3, 2, 2, (gd[4] if full else o[3]) if lit else KitArt.c("ink", 3))
	g.grid(CUT, {"X": Color.WHITE if full else KitArt.c("ink", 3)}, 28, 2)
	return g


## A cut's crescent, frame `f` of 4, facing right (the node turns it to the aim), in a square
## buffer of side 2 r + 2 around the player. `span` degrees wide; the cut sweeps from the top edge
## down: f 0 the white leading half, 1 the whole crescent, 2 thinner, 3 its trailing half, dithered.
static func slash(r: int, span: int, f: int, hot: bool) -> KitBuf:
	var b := KitBuf.new(r * 2 + 2, r * 2 + 2)
	var c := r + 1.0
	var half := deg_to_rad(span) / 2.0
	var ramp := KitArt.ramp("cyan" if hot else "bone")
	var thick: float = [7.0, 9.0, 7.0, 4.0, 2.0][f]   # M108.4: thicker, five frames (it lives longer)
	for j in b.h:
		for i in b.w:
			var v := Vector2(i + 0.5 - c, j + 0.5 - c)
			var a := v.angle()
			if absf(a) > half:
				continue
			var u := a / half   # -1 (the top edge) .. 1
			if f == 0 and u > 0.25:
				continue
			if f == 3 and u < -0.55:
				continue
			if f == 4 and (u < -0.1 or (i + j) % 2 == 0):
				continue
			var th := 1.0 + (thick - 1.0) * cos(u * PI / 2.0)
			var d := v.length()
			if d > r or d < r - th:
				continue
			var edge := d > r - 2.5
			var lead := u > 0.55 and f <= 2   # the bright leading end of the cut
			var col: Color = Color.WHITE if (f <= 1 and edge) or f == 0 or lead else ramp[4 if edge else 3]
			if f >= 3:
				col = ramp[3 if edge else 2]
			b.put(i, j, col)
	return b


## Parry's arc around the player, radius `r` art px: f 0 the active stance (white, bright), 1 and
## 3 its fade, 2 the calm one (violet, steady: reduce_flashing). A ring open at the bottom.
static func parry_arc(r: int, f: int) -> KitBuf:
	var b := KitBuf.new(r * 2 + 4, r * 2 + 4)
	var c := r + 2.0
	var v := KitArt.ramp("violet")
	for j in b.h:
		for i in b.w:
			var p := Vector2(i + 0.5 - c, j + 0.5 - c)
			var d := p.length()
			if d > r + 1.0 or d < r - 1.0:
				continue
			var a := p.angle()   # the gap: straight down, 50 degrees
			if absf(angle_difference(a, PI / 2.0)) < deg_to_rad(25.0):
				continue
			var outer := d > r
			match f:
				0:
					b.put(i, j, v[4] if outer else Color.WHITE)
				1:
					b.put(i, j, v[3] if outer else v[4])
				2:
					b.put(i, j, v[2] if outer else v[3])
				_:
					if (i + j) % 2 == 0:
						b.put(i, j, v[2])
	return b


## ONE CUT's line, `n` art px long, frame `f` of 4: white, then thinner, then red, then dithered.
static func strike_line(n: int, f: int) -> KitBuf:
	var b := KitBuf.new(n, 5)
	var rd := KitArt.ramp("red")
	match f:
		0:
			b.rect(0, 1, n, 3, Color.WHITE).rect(0, 0, n, 1, rd[4]).rect(0, 4, n, 1, rd[4])
		1:
			b.rect(0, 2, n, 1, Color.WHITE).rect(0, 1, n, 1, rd[4]).rect(0, 3, n, 1, rd[4])
		2:
			b.rect(0, 2, n, 1, rd[3])
		_:
			for i in n:
				if i % 2 == 0:
					b.put(i, 2, rd[2])
	return b


## The sword wave (a shot's look, KitGuns.shot "wave"): a crescent flying right, frame `f` of 2.
## M108.2: the mark a cut leaves across an enemy for a moment: a thin line along x, 25 art px,
## tapered; f 0 white and full, 1 bone, 2 shorter, 3 broken.
static func cut_mark(f: int) -> KitBuf:
	var b := KitBuf.new(37, 7)   # M108.4: larger (35 art px), three px thick at its middle
	var ramp := KitArt.ramp("bone")
	var half: int = [17, 17, 13, 9][f]
	for i in range(-half, half + 1):
		if f == 3 and i % 2 == 0:
			continue
		var col: Color = Color.WHITE if f == 0 else ramp[4 if f == 1 else 3]
		b.put(18 + i, 3, col)
		if f <= 1 and absi(i) < half - 4:
			b.put(18 + i, 2 if i < 0 else 4, col)
		if f <= 1 and absi(i) < half - 10:
			b.put(18 + i, 4 if i < 0 else 2, col)
	return b.outlined(KitArt.ink()) if f <= 1 else b


static func wave_shot(f: int) -> KitBuf:
	var b := KitBuf.new(8, 17)
	var cy := KitArt.ramp("cyan")
	for j in 17:
		var u := (j - 8) / 8.0
		var x := roundi(6.0 - 5.0 * u * u)
		b.put(x, j, Color.WHITE).put(x - 1, j, cy[4 if f == 0 else 3])
		if absf(u) < 0.7:
			b.put(x - 2, j, cy[3 if f == 0 else 2])
	return b.outlined(KitArt.ink())
