class_name KitMods3
extends RefCounted
## M108 (owner 2026-12-09, the v21 mockup): the art of the Katana and the Parry modules: their
## icons, their widgets (a layout per state: KitStates.BY_LEVEL) and install sweeps, the blade
## card's tray (the edge recovering), and what they draw in the room: a cut's crescent, the
## Parry's arc, ONE CUT's line. Presentation only: plain values in, pixels out. No RNG, no rules.

const IDS: Array[String] = ["katana", "parry"]
## M108.9 (owner 2026-12-10: "redraw katana module so it look like a katana"): a katana across
## the tile: a curved single-edged blade (bright edge, darker back), a small round guard, a long
## wrapped handle.
const KATANA := ["", "", "..............W.", ".............WW.", "............WWw.", "...........WWw..", ".........WWWw...",
	".......WWWww....", "....oWWWww......", "....ooww........", "..xXoo..........", ".XxXx...........", ".Xx............."]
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
		# M110b: 14 px wide in cols 1..14 (its pommel's last px trimmed: it ran off the window's right edge).
		return b.grid(KATANA, {"W": Color.WHITE, "w": KitArt.c("grey", 3), "o": gd[3], "X": r[3], "x": r[1]}, 0, 0)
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


## The katana on its stand (art px), handle to the left, `n` px of blade. M108.9: a katana: a
## long wrapped handle, a small guard, a curved blade (three steps, each one px higher; the bright
## edge under a darker back). `hot`: the overclocked edge (cyan). `up`: lifted a px (a slash).
static func _blade(g: KitBuf, x: int, y: int, n: int, hot: bool, up: bool) -> void:
	var k := KitArt.ink()
	var gd := KitArt.ramp("gold")
	var rd := KitArt.ramp("red")
	var cy := KitArt.ramp("cyan")
	var gy := KitArt.ramp("grey")
	var by := y - (1 if up else 0)
	var seg := n / 3
	var edge: Color = cy[4] if hot else Color.WHITE
	var back: Color = cy[2] if hot else gy[2]
	# The outline first: the handle, the guard, the three steps.
	g.rect(x - 1, by, 8, 4, k).rect(x + 6, by - 1, 3, 6, k)
	for i in 3:
		g.rect(x + 7 + i * seg, by - i, (n - 2 * seg if i == 2 else seg) + 2, 4, k)
	# The handle (its wrap: light diamonds on red), the guard.
	g.rect(x, by + 1, 7, 2, rd[2])
	for i in 3:
		g.put(x + 1 + i * 2, by + 1, rd[4]).put(x + 2 + i * 2, by + 2, rd[1])
	g.rect(x + 7, by, 1, 4, gd[3]).put(x + 7, by, gd[4])
	for i in 3:
		var w := n - 2 * seg if i == 2 else seg
		g.rect(x + 8 + i * seg, by + 1 - i, w, 1, back).rect(x + 8 + i * seg, by + 2 - i, w, 1, edge)
	# The point: the back runs out one px before the edge.
	g.put(x + 7 + n, by - 1, k).put(x + 8 + n, by - 1, KitArt.c("ink", 1)).put(x + 8 + n, by - 2, KitArt.c("ink", 1))


## Katana. s: level, edge (0..1: the edge recovered; 1: a slash is ready), swing, dash (0..1),
## fresh (a kill just brought the dash back), held.
## PROTOTYPE: the blade on its rack, the EDGE gauge (it refills after a slash, gold and lit when
## ready). 1.0: + the dash-reset strip (a cut, three chevrons, its lamp; white when a kill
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
	# The stand: two posts on a base (the far one taller: the blade curves up), the katana across them.
	for row: Array in [[17, 15], [33, 13]]:
		g.rect(row[0], row[1], 2, 22 - int(row[1]), gy[2]).rect(row[0], row[1], 1, 22 - int(row[1]), gy[3]).rect(int(row[0]) - 1, 22, 4, 1, gy[1])
	_blade(g, 5, 11, 27, lv >= 2, bool(s.get("swing", false)))
	if lv >= 2:
		# The wave's arc over the hot blade.
		for i in 13:
			var a := PI * (0.2 + 0.6 * i / 12.0)
			g.put(roundi(25.0 - cos(a) * 12.0), roundi(8.0 - sin(a) * 3.0), cy[3 if i % 4 != 0 else 4])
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
	# 1.0 (M108.9): a kill gives the dash back: a cut, three chevrons, its lamp (the dash is ready; white for a
	# moment when a kill brought it back).
	if lv >= 1:
		var dash_ok := float(s.get("dash", 1.0)) >= 1.0
		var fresh := bool(s.get("fresh", false))
		var c: Color = Color.WHITE if fresh else (cy[3] if dash_ok else KitArt.c("ink", 3))
		g.rect(3, 29, 40, 12, k).rect(4, 30, 38, 10, KitArt.c("ink", 1))
		g.grid(CUT, {"X": c}, 8, 33)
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
	# Polish (owner 2026-12-15: "the arrow, the square under it and the number aren't centred"): the
	# right column is 11 px inside (x 49..59, centre 54), so the odd-width chevrons, lamp and digit
	# all sit on its centre column (it was 12 inside, centre 53.5: each part sat half a px or more off).
	if lv >= 1:
		g.rect(48, 3, 13, 20, k).rect(49, 4, 11, 18, KitArt.c("ink", 1))
		for i in 2:
			g.grid(["X...X", ".X.X.", "..X.."], {"X": Color.WHITE if ok else r[4]}, 52, 7 + i * 5)
		# The lamp: 5 x 5 with its ink ring (KitTower._led is 4 wide: it cannot centre on a column).
		g.rect(52, 16, 5, 5, k).rect(53, 17, 3, 3, mt[3] if ok else mt[0])
		if ok:
			g.put(53, 17, mt[4])
	else:
		KitCard.screw(g, 53, 6)
	# Overclocked: the Overdrive's seconds and its meter along the bottom.
	if lv >= 2:
		var od := clampf(float(s.get("od", 0.0)), 0.0, 1.0)
		g.rect(48, 24, 13, 10, k).rect(49, 25, 11, 8, KitArt.c("ink", 1))
		var txt := str(clampi(int(s.get("od_s", 0)), 0, 9))
		KitArt.text(g, txt, 54 - (KitArt.text_width(txt) - 1) / 2, 26, gd[4] if od > 0.0 else KitArt.c("ink", 3))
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
			KitCard.screw(g, 53, 27)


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


## M108.5 (owner: "I want the slash to be beautiful and full (white on V0.1 & V1 & blue on OC)"):
## a cut's stroke, frame `f` of SLASH_FRAMES, facing right (the node turns it to the aim), in a
## square buffer of side 2 r + 2 around the player. A filled lune `span` degrees wide: its outer
## edge on the reach, thick in the middle (SLASH_THICK of r), sharp at both ends. The blade comes
## up from the hip, so it grows from the lower edge: f 0 the first third (all white), 1 most of
## it, 2 the whole stroke (white core, the ramp toward the inner edge), 3 the same a little
## thinner, 4 thin and its tail gone, 5 a few dithered streaks. `hot`: cyan (overclocked), else bone.
const SLASH_FRAMES := 6
const SLASH_FULL := 2        ## the whole stroke: where reduce_flashing starts, and the sword wave's shape
## M108.7 (owner 2026-12-10 on the v22 mockup: "sheet + lunge streak"): the slash is a sheet: 0.86
## of the reach deep, so its whole frame fills the hit cone down to the player (the inner circle
## below has no room left: its radius goes negative and cuts nothing), frame 3 stops a third of
## the way out and the last two thin into a sliver. The sword wave keeps M108.5's crescent
## (WAVE_THICK: what its cut covers, Tuning.card_katana_wave_band).
const SLASH_THICK := 0.86
const WAVE_THICK := 0.46
static func slash(r: int, span: int, f: int, hot: bool, thick_k := SLASH_THICK) -> KitBuf:
	var b := KitBuf.new(r * 2 + 2, r * 2 + 2)
	var c := r + 1.0
	var half := deg_to_rad(span) / 2.0
	var ramp := KitArt.ramp("cyan" if hot else "bone")
	var thick: float = r * thick_k * [1.0, 1.0, 1.0, 0.82, 0.42, 0.2][f]
	# The inner edge: a flatter circle through the stroke's two ends (centre `s` on the axis, radius `rho`).
	var s := ((r - thick) * (r - thick) - r * r) / (2.0 * (r - thick) - 2.0 * r * cos(half))
	var rho := r - thick - s
	# How much of the stroke is drawn: u runs 1 (the lower edge, where the cut starts) .. -1.
	var lead: float = [0.25, -0.55, -1.0, -1.0, -1.0, -1.0][f]
	var tail: float = [1.0, 1.0, 1.0, 1.0, 0.45, 0.1][f]
	for j in b.h:
		for i in b.w:
			var v := Vector2(i + 0.5 - c, j + 0.5 - c)
			var d := v.length()
			if d > r:
				continue
			var din := Vector2(v.x - s, v.y).length()
			if din < rho:
				continue
			var u := v.angle() / half
			if absf(u) > 1.0 or u > tail:
				continue
			# The growing end is a point, not a flat cut: the stroke thins toward `lead`.
			var depth := (r - d) / maxf(1.0, thick)   # 0 on the outer edge .. 1 at the inner one's middle
			if f <= 1 and u < lead + 0.5 * depth:
				continue
			if f == 4 and u > tail - 0.6 * depth:
				continue
			if f == 5 and ((i + j) % 2 == 0 or (j % 3 == 0)):
				continue
			var col: Color = Color.WHITE
			if f == 1 and u > 0.35 and depth > 0.55:
				col = ramp[4]
			elif f == 2 or f == 3:
				# The outer edge and the core white; the ramp toward the inner edge and the tail.
				var w := depth + maxf(0.0, u - 0.2) * 0.35
				col = Color.WHITE if w < 0.5 else (ramp[4] if w < 0.78 else ramp[3])
				if d > r - 1.5:
					col = Color.WHITE
			elif f == 4:
				col = ramp[4] if depth < 0.5 else ramp[3]
			elif f == 5:
				col = ramp[3] if depth < 0.5 else ramp[2]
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


## M117.6 PARRY BLINK: the blink's guarded line, `n` art px along x, frame `f` of 4, in the Parry
## stance's violet (a faint thread between the two arcs, not a teleport streak): a thin white core
## edged in violet, then violet, then broken, then a few dots.
static func parry_streak(n: int, f: int) -> KitBuf:
	var b := KitBuf.new(n, 3)
	var v := KitArt.ramp("violet")
	match f:
		0:
			b.rect(0, 1, n, 1, Color.WHITE).rect(0, 0, n, 1, v[3]).rect(0, 2, n, 1, v[3])
		1:
			b.rect(0, 1, n, 1, v[4])
		2:
			for i in n:
				if i % 3 != 2:
					b.put(i, 1, v[3])
		_:
			for i in range(0, n, 4):
				b.put(i, 1, v[2])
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


## M108.5 (owner: "OC slash should be the full size of slash"): the sword wave is the slash itself
## flying off: the whole stroke, cyan, at the slash's size (WAVE_R, WAVE_SPAN: set by the game from
## the blade's reach and cone before the first wave is drawn), centred on the shot as the slash is
## on the player. Two frames: the second a touch thinner (it shimmers).
static var wave_r := 35
static var wave_span := 150
static func wave_shot(f: int) -> KitBuf:
	return slash(wave_r, wave_span, SLASH_FULL if f == 0 else SLASH_FULL + 1, true, WAVE_THICK)


## M108.7 (the v22 mockup's C): the streak of light a slash's lunge leaves behind the player, so
## the dash-in and the cut read as one stroke. `n` art px long, facing right (the player at its
## right end), frame `f` of STREAK_FRAMES: a band that widens toward the player (5 px either side
## of the line at most), white for two frames, then the ramp, thinner each frame. `hot`: cyan.
const STREAK_FRAMES := 4
const STREAK_H := 11
static func lunge_streak(n: int, f: int, hot: bool) -> KitBuf:
	var b := KitBuf.new(n, STREAK_H)
	var ramp := KitArt.ramp("cyan" if hot else "bone")
	var half: float = [5.0, 5.0, 3.0, 1.0][f]
	for i in n:
		var h := half * float(i) / maxf(1.0, n - 1.0)
		for j in STREAK_H:
			if absf(j - STREAK_H / 2) <= h:
				b.put(i, j, Color.WHITE if f < 2 else ramp[4])
	return b


## M108.7 (owner: "katana should be sheathed by default"): the scabbard the blade rests in, drawn
## with the held blade's own turn: its mouth (a gold ring) against the guard, the far half one
## pixel up as the blade's curve, a gold cap on its end. Dark red lacquer, an ink outline (the
## buffer is one pixel larger each side). SHEATH_AT: its top-left from the grip, art px, before
## the outline; SHEATH_LEN: its length.
const SHEATH := [".......hhhhhg", "mhhhhhhsssssg", "mssssss......"]
const SHEATH_AT := Vector2i(3, -1)
const SHEATH_LEN := 13
static func sheath() -> KitBuf:
	var r := KitArt.ramp("red")
	var gd := KitArt.ramp("gold")
	return KitBuf.new(SHEATH_LEN, 3).grid(SHEATH, {"h": r[1], "s": r[0], "m": gd[3], "g": gd[2]}).outlined(KitArt.ink())


## M108.7 (owner: "white 4px star light when slash is ready"): the four-point star at the guard,
## frame `f` of 4: a dot, the star (arms of 2), a small one, a dot. White only.
static func ready_star(f: int) -> KitBuf:
	var b := KitBuf.new(5, 5)
	var arm: int = [0, 2, 1, 0][clampi(f, 0, 3)]
	b.rect(2 - arm, 2, arm * 2 + 1, 1, Color.WHITE).rect(2, 2 - arm, 1, arm * 2 + 1, Color.WHITE)
	return b