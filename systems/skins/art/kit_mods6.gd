class_name KitMods6
extends RefCounted
## M132 (owner approved as drafted 2026-12-14): the art of the Overheat module: its icon (a
## thermometer in the red, heat rising off it), its widget (a layout per state: KitStates.BY_LEVEL),
## its install sweep and the bits OverheatFx draws in the room (the heat bar under the player, a
## burning shot's flame). Presentation only: plain values in, pixels out. No RNG, no rules.

const IDS: Array[String] = ["overheat"]
## A heat step's colour ramp and step (0..1 heat in): cold grey, then gold, orange, red.
const HEAT_RAMPS: Array[String] = ["grey", "gold", "orange", "red"]


static func has(id: String) -> bool:
	return id in IDS


## The colour heat `h` (0..1) glows at: [ramp name, step].
static func heat_col(h: float, step := 3) -> Color:
	var i := clampi(int(h * 4.0), 0, 3)
	return KitArt.c(HEAT_RAMPS[i], step)


## A heat bar's colour `u` (0..1) of the way up it: gold, orange, then red at the top.
static func bar_col(u: float, step := 3) -> Color:
	return KitArt.c(["gold", "orange", "red"][clampi(int(u * 3.0), 0, 2)], step)


## A thermometer `h` px tall at (x, y): a 5 px wide inked tube, its bulb under it, filled red up to
## `fill` (0..1) of the tube.
static func thermo(g: KitBuf, x: int, y: int, h: int, fill: float, lit := true) -> void:
	var k := KitArt.ink()
	var rd := KitArt.ramp("red")
	g.rect(x, y, 5, h - 3, k).rect(x + 1, y + 1, 3, h - 4, KitArt.c("bone", 3))
	g.rect(x - 1, y + h - 5, 7, 5, k).put(x - 1, y + h - 5, Color(1, 1, 1, 0)).put(x + 5, y + h - 5, Color(1, 1, 1, 0))
	g.put(x - 1, y + h - 1, Color(1, 1, 1, 0)).put(x + 5, y + h - 1, Color(1, 1, 1, 0))
	g.rect(x, y + h - 4, 5, 3, rd[3] if lit else rd[1])
	var tube := h - 5
	var n := roundi(clampf(fill, 0.0, 1.0) * tube)
	if n > 0:
		g.rect(x + 1, y + h - 4 - n, 3, n, rd[3] if lit else rd[1])
		g.rect(x + 1, y + h - 4 - n, 1, n, rd[4] if lit else rd[2])


## Heat rising: a wavy column `h` px tall at (x, y), phase `ph`.
static func wave(g: KitBuf, x: int, y: int, h: int, ph: int, c: Color) -> void:
	for j in h:
		var dx := [0, 1, 1, 0, -1, -1][(j + ph) % 6] as int
		g.put(x + dx, y + j, c)


## The module's 16 x 16 icon: a thermometer, full and red, heat rising beside it.
static func icon(_id: String, _r: Array) -> KitBuf:
	var b := KitBuf.new(16, 16)
	thermo(b, 2, 1, 14, 0.8)
	var o := KitArt.ramp("orange")
	wave(b, 10, 2, 9, 0, o[4])
	wave(b, 13, 4, 7, 3, o[2])
	return b


static func widget(g: KitBuf, _id: String, s: Dictionary, t: float) -> void:
	_overheat(g, s, t)


## A widget's state `u` (0..1) through its install sweep: the bar fills, then empties.
static func sweep(_id: String, s: Dictionary, u: float) -> Dictionary:
	var out := s.duplicate()
	out["heat"] = sin(u * PI) * 0.9
	out["hot"] = int(out.get("level", 0)) >= 1 and float(out["heat"]) > 0.5
	return out


## Overheat. s: level, heat (0..1), hot (1.0: the boost runs), vent (a full bar just went), cool
## (COOLANT: a drink just emptied it), free (overclocked: the next full bar costs no heart), wait
## (a full bar waits out i-frames).
## PROTOTYPE: a chip in its window glowing with the heat, heat rising off it, the heat bar on its
## right, the heat in % on the counter. 1.0: + the boost lamp (an arrow up, lit over half heat; the
## bar's half mark). OVERCLOCKED: + the vent lamp (a burst, and the heart the next full bar costs:
## red, or crossed out when it is free).
static func _overheat(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("red")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var still := bool(s.get("still", false))
	var h := clampf(float(s.get("heat", 0.0)), 0.0, 1.0)
	var vent := bool(s.get("vent", false))
	var cool := bool(s.get("cool", false))
	var cy := KitArt.ramp("cyan")
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	KitCard._lcd(g, 3, 3, 38, 38, true)
	# The chip: an inked die with its pins, its face the heat's colour.
	var face: Color = cy[3] if cool else heat_col(h, 3)
	var face_lo: Color = cy[1] if cool else heat_col(h, 1)
	for i in 4:
		g.rect(9 + i * 4, 17, 2, 3, KitArt.c("gold", 2)).rect(9 + i * 4, 35, 2, 3, KitArt.c("gold", 2))
		g.rect(4, 21 + i * 4, 3, 2, KitArt.c("gold", 2)).rect(24, 21 + i * 4, 3, 2, KitArt.c("gold", 2))
	g.rect(7, 20, 17, 15, k).rect(8, 21, 15, 13, face_lo).rect(9, 22, 13, 11, face)
	g.rect(9, 22, 13, 1, Color.WHITE if h > 0.75 and not cool else heat_col(h, 4))
	g.rect(13, 26, 5, 3, face_lo)
	# The heat rising off it (more columns as it heats; still while reduce_flashing).
	var ph := 0 if still else int(t * 10.0) % 6
	var cols := 0 if cool else clampi(int(h * 4.0 + 0.5), 0, 3)
	var wc: Color = r[4] if h > 0.75 else KitArt.c("orange", 3)
	for i in cols:
		wave(g, 10 + i * 5, 6 + (i % 2) * 2, 10, ph + i * 2, wc)
	if cool and not still:
		for i in 3:
			g.rect(10 + i * 5, 8 + (int(t * 12.0) + i * 3) % 8, 1, 2, cy[4])
	# The heat bar: an inked tube on the right of the window, filled from the bottom.
	g.rect(30, 5, 9, 34, k).rect(31, 6, 7, 32, KitArt.c("ink", 1))
	var n := roundi(h * 32.0)
	for j in n:
		var y := 37 - j
		var c := bar_col(float(j) / 32.0, 3)
		if cool:
			c = cy[3]
		g.rect(32, y, 5, 1, c)
	if n > 0:
		g.rect(32, 38 - n, 5, 1, Color.WHITE if vent else heat_col(h, 4))
	if lv >= 1:
		g.rect(30, 21, 2, 1, Color.WHITE).rect(37, 21, 2, 1, Color.WHITE)   # the half mark
	if vent and not still:
		g.rect(31, 6, 7, 32, KitArt.c("orange", 4) if int(t * 16.0) % 2 == 0 else Color.WHITE)
	# The counter: the heat in %.
	g.rect(43, 3, 18, 10, k).rect(44, 4, 16, 8, KitArt.c("ink", 1))
	var num := str(clampi(roundi(h * 100.0), 0, 100))
	var nw := num.length() * 4 - 1
	KitCard.digits3(g, num, 52 - nw / 2, 6, heat_col(h, 4) if h > 0.0 else KitArt.c("grey", 2))
	if lv >= 1:
		# The boost lamp: an arrow up, lit over half heat.
		var hot := bool(s.get("hot", false))
		g.rect(43, 15, 18, 12, k).rect(44, 16, 16, 10, KitArt.c("ink", 1))
		var ac: Color = KitArt.c("orange", 4) if hot else KitArt.c("orange", 1)
		g.grid(["...X...", "..XXX..", ".XXXXX.", "XXXXXXX", "..XXX..", "..XXX..", "..XXX.."], {"X": ac}, 49, 17)
		if hot:
			g.rect(52, 17, 1, 1, Color.WHITE)
		if lv >= 2:
			# The vent lamp: a burst; the heart the next full bar costs (crossed out: free).
			g.rect(43, 29, 18, 12, k).rect(44, 30, 16, 10, KitArt.c("ink", 1))
			var bc: Color = KitArt.c("orange", 4) if vent else KitArt.c("orange", 1)
			g.grid(["X.X.X", ".XXX.", "XX.XX", ".XXX.", "X.X.X"], {"X": bc}, 45, 32)
			KitCard.heart_icon(g, 52, 32)
			if bool(s.get("free", false)):
				for i in 7:
					g.put(52 + i, 38 - i, Color.WHITE)
		else:
			KitCard.screw(g, 46, 33)
			KitCard.screw(g, 55, 33)
	else:
		KitCard.screw(g, 46, 20)
		KitCard.screw(g, 55, 33)


# --- in the room (OverheatFx) -----------------------------------------------------------------

## The heat bar under the player: 16 x 4 (an inked frame, the fill `h` of 14 px; the half mark when
## `mark`; `flash`: the fill one step brighter).
static func heat_bar(h: float, mark: bool, flash: bool) -> KitBuf:
	var b := KitBuf.new(16, 4).rect(0, 0, 16, 4, KitArt.ink()).rect(1, 1, 14, 2, KitArt.c("ink", 1))
	var n := roundi(clampf(h, 0.0, 1.0) * 14.0)
	for i in n:
		var c := bar_col(float(i) / 14.0, 4 if flash else 3)
		b.rect(1 + i, 1, 1, 2, c)
	if mark:
		b.put(8, 0, Color.WHITE).put(8, 3, Color.WHITE)
	return b


## A burning shot's flame, `f` its frame (0..1): 13 x 7, a white-hot head (right), yellow, orange,
## a red tail licking back (left).
static func flame(f: int) -> KitBuf:
	var rows: Array = [
		["....rr.......", "..rroooyy....", "rroooyyyyWW..", ".rrooyyyWWWW.", "rroooyyyyWW..", "..rroooyy....", "....rr......."],
		[".r...r.......", "rr.rooooyy...", ".rroooyyyWW..", "rrrooyyyWWWW.", ".rroooyyyWW..", "rr.rooooyy...", ".r...r......."]][clampi(f, 0, 1)]
	return KitBuf.new(13, 7).grid(rows, {"r": KitArt.c("red", 3), "o": KitArt.c("orange", 4), "y": KitArt.c("gold", 4), "W": Color.WHITE}, 0, 0).outlined(KitArt.ink())
