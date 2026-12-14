class_name KitMods6
extends RefCounted
## M132 (owner approved as drafted 2026-12-14): the art of the Overheat module: its icon (a
## thermometer in the red, heat rising off it), its widget (a layout per state: KitStates.BY_LEVEL),
## its install sweep and the bits OverheatFx draws in the room (the heat bar under the player, a
## burning shot's flame; M132.2: the smoke off the cooling player and its red tint). Presentation only: plain values in, pixels out. No RNG, no rules.
## M133: the Undo module too (its icon: a rewind arrow round a double back arrow; its widget: the
## rewind dial and its seconds, the key, from 1.0 the magazine lamp, OVERCLOCKED the heart lamp,
## evolved the echo; its install sweep). UndoFx draws the rewind in the room with the player's sprite.
## M134: the Cursor module too (its icon: the bone and gold pointer poking, a spark at its tip; its
## widget: the pointer over a bug on its screen, its drag key, from 1.0 the hand lamp, OVERCLOCKED
## the lift lamp (a claw holding a bug), evolved the lime selection box; its install sweep). CursorFx
## draws the pointer's body in the room.
## M135: the Port forwarding module too (its icon: two linked rings, orange A and cyan B; its widget:
## the two ports on its screen with a shot going through, its key, PROTOTYPE the 6 s timer (1.0 up an
## infinity: the ports stay), M137.1: OVERCLOCKED the enemy-shot lamp and a running figure between the
## ports, evolved the overcharge lamp; its install sweep and the ports PortFx draws in the room).
## M136: the Clock module too (its icon: a violet metronome, its gold needle swung; its widget: the
## metronome on its screen swinging with the beat (gold beat zones at both ends, the needle gold on the
## beat) and its x1.25 / x1.5, the BEAT LED, 1.0 the DASH lamp, OVERCLOCKED the three-pip STREAK lamp,
## evolved a lime ring round the pivot; its install sweep). ClockFx draws the room's part.

const IDS: Array[String] = ["overheat", "undo", "cursor", "port_forwarding", "clock"]
## M138.1: the Clock's three lamps (x 47..61, 15 wide) and its first streak pip's x (three, 4 px apart: 49..59).
const LAMP_X := 47
const LAMP_W := 15
const PIP_X := 49
## M135: the ports' ramps, A then B.
const PORT_RAMPS: Array[String] = ["orange", "cyan"]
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
static func icon(id: String, _r: Array) -> KitBuf:
	if id == "undo":
		return undo_icon()
	if id == "cursor":
		return cursor_icon()
	if id == "port_forwarding":
		return port_icon()
	if id == "clock":
		return clock_icon()
	var b := KitBuf.new(16, 16)
	thermo(b, 2, 1, 14, 0.8)
	var o := KitArt.ramp("orange")
	wave(b, 10, 2, 9, 0, o[4])
	wave(b, 13, 4, 7, 3, o[2])
	return b


static func widget(g: KitBuf, id: String, s: Dictionary, t: float) -> void:
	if id == "undo":
		_undo(g, s, t)
		return
	if id == "cursor":
		_cursor(g, s, t)
		return
	if id == "port_forwarding":
		_port(g, s, t)
		return
	if id == "clock":
		_clock(g, s, t)
		return
	_overheat(g, s, t)


## A widget's state `u` (0..1) through its install sweep: the bar fills, then empties. M133 Undo: the
## dial winds up, then the rewind flashes.
static func sweep(id: String, s: Dictionary, u: float) -> Dictionary:
	var out := s.duplicate()
	if id == "cursor":
		# The pointer comes onto the floor, pokes, then grabs.
		out["on"] = u >= 0.2
		out["poke"] = u >= 0.45 and u < 0.7
		out["grab"] = "item" if u >= 0.75 else ""
		out["held"] = u >= 0.75
		return out
	if id == "port_forwarding":
		# Port A, then B, then a shot goes through.
		out["a"] = u >= 0.2
		out["b"] = u >= 0.45
		out["fwd"] = u >= 0.7
		out["life"] = 1.0
		return out
	if id == "clock":
		# The needle swings two beats, the streak fills, then the burst.
		out["swing"] = cos(u * PI * 4.0)
		out["on"] = absf(float(out["swing"])) > 0.87
		out["streak"] = mini(3, int(u * 4.0))
		out["burst"] = u >= 0.85
		return out
	if id == "undo":
		out["ready"] = clampf(u / 0.8, 0.0, 1.0)
		out["flash"] = u >= 0.85
		return out
	# The bar fills, then the cooling delay drains it.
	out["lock"] = clampf((1.0 - u) / 0.4, 0.0, 1.0) if u >= 0.6 else 0.0
	out["heat"] = u / 0.6 if u < 0.6 else float(out["lock"])
	return out


## The delay mark: an hourglass 5 x 7 at (x, y), its frame `c`, its sand `sand` (`top`: the sand
## still up; else run down).
static func hourglass(g: KitBuf, x: int, y: int, c: Color, sand: Color, top: bool) -> void:
	g.grid(["XXXXX", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "XXXXX"], {"X": c}, x, y)
	if top:
		g.rect(x + 1, y + 1, 3, 1, sand).put(x + 2, y + 2, sand)
	else:
		g.rect(x + 1, y + 5, 3, 1, sand).put(x + 2, y + 4, sand)


## Overheat. s: level, heat (0..1), vent (a full bar just went), cool (COOLANT: a drink just
## emptied it), wait (a full bar waits out i-frames), lock (0..1: the cooling delay left), secs (the
## delay's length, whole seconds).
## Every state: a chip in its window glowing with the heat, heat rising off it (smoke while it
## cools), the heat bar on its right, the heat in % on the counter, and the FULL BAR lamp: what a
## full bar does. PROTOTYPE: a heart (it costs one) and the delay mark (an hourglass). 1.0: the
## delay mark only, and its 2 seconds (the heart is gone). OVERCLOCKED: + the vent lamp (a burst).
## The hourglass lights and runs while the delay does.
static func _overheat(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("red")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var still := bool(s.get("still", false))
	var h := clampf(float(s.get("heat", 0.0)), 0.0, 1.0)
	var vent := bool(s.get("vent", false))
	var cool := bool(s.get("cool", false))
	var lock := clampf(float(s.get("lock", 0.0)), 0.0, 1.0)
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
	if lock > 0.0:
		cols = 3   # the cooling delay: smoke
		wc = KitArt.c("grey", 3)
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
	if vent and not still:
		g.rect(31, 6, 7, 32, KitArt.c("orange", 4) if int(t * 16.0) % 2 == 0 else Color.WHITE)
	# The counter: the heat in %.
	g.rect(43, 3, 18, 10, k).rect(44, 4, 16, 8, KitArt.c("ink", 1))
	var num := str(clampi(roundi(h * 100.0), 0, 100))
	var nw := num.length() * 4 - 1
	KitCard.digits3(g, num, 52 - nw / 2, 6, heat_col(h, 4) if h > 0.0 else KitArt.c("grey", 2))
	# The full bar lamp: PROTOTYPE a heart and the delay mark; from 1.0 the delay mark and its 2 s.
	g.rect(43, 15, 18, 12, k).rect(44, 16, 16, 10, KitArt.c("ink", 1))
	var hc: Color = Color.WHITE if lock > 0.0 else KitArt.c("bone", 2)
	var sand: Color = KitArt.c("gold", 4) if lock > 0.0 else KitArt.c("gold", 2)
	var top := lock <= 0.0 or lock > 0.5
	if lv == 0:
		KitCard.heart_icon(g, 45, 18)
		hourglass(g, 54, 17, hc, sand, top)
	else:
		hourglass(g, 46, 17, hc, sand, top)
		KitCard.digits3(g, str(clampi(int(s.get("secs", 2)), 0, 9)), 53, 18, hc)
		g.rect(57, 20, 2, 1, hc).rect(57, 22, 2, 1, hc).put(57, 21, hc).put(58, 23, hc).rect(57, 24, 2, 1, hc)   # "s"
	if lv >= 2:
		# The vent lamp: a burst, lit when it vents.
		g.rect(43, 29, 18, 12, k).rect(44, 30, 16, 10, KitArt.c("ink", 1))
		var bc: Color = KitArt.c("orange", 4) if vent else KitArt.c("orange", 2)
		g.grid(["X..X..X", ".X.X.X.", "..XXX..", "XXX.XXX", "..XXX..", ".X.X.X.", "X..X..X"], {"X": bc}, 48, 31)
		if vent:
			g.put(51, 34, Color.WHITE)
	else:
		KitCard.screw(g, 46, 33)
		KitCard.screw(g, 55, 33)


# --- in the room (OverheatFx) -----------------------------------------------------------------

## The heat bar under the player: 16 x 4 (an inked frame, the fill `h` of 14 px; `cooling`: the
## delay drains it, all red, white end caps; `flash`: the fill one step brighter).
static func heat_bar(h: float, cooling: bool, flash: bool) -> KitBuf:
	var b := KitBuf.new(16, 4).rect(0, 0, 16, 4, KitArt.ink()).rect(1, 1, 14, 2, KitArt.c("ink", 1))
	var n := roundi(clampf(h, 0.0, 1.0) * 14.0)
	for i in n:
		var c: Color = KitArt.c("red", 3) if cooling else bar_col(float(i) / 14.0, 4 if flash else 3)
		b.rect(1 + i, 1, 1, 2, c)
	if cooling:
		b.rect(0, 1, 1, 2, Color.WHITE).rect(15, 1, 1, 2, Color.WHITE)
	return b


## M132.2: a puff of the smoke rising off the cooling player, `f` its size (0 small .. 2 big): grey,
## a lit top, inked.
static func smoke(f: int) -> KitBuf:
	var rows: Array = [
		[".XX.", "XwXX", "XXXX", ".XX."],
		["..XX..", ".XwwX.", "XXwXXX", "XXXXXX", ".XXXX.", "..XX.."],
		["..XXX...", ".XwwXXX.", "XXwwXXXX", "XwXXXXXX", "XXXXXXXX", ".XXXXXX.", "..XXXX.."]][clampi(f, 0, 2)]
	var w := String(rows[0]).length()
	return KitBuf.new(w, rows.size()).grid(rows, {"X": KitArt.c("grey", 3), "w": KitArt.c("grey", 4)}, 0, 0).outlined(KitArt.ink())


## M132.2: the cooling player's tint (multiplied over the sprite): red, `f` 1 a step lighter (the
## slow pulse; reduce_flashing keeps frame 0).
static func hot_tint(f: int) -> Color:
	return KitArt.c("red", 3).lerp(Color.WHITE, 0.35 if f == 1 else 0.15)


## A burning shot's flame, `f` its frame (0..1): 13 x 7, a white-hot head (right), yellow, orange,
## a red tail licking back (left).
static func flame(f: int) -> KitBuf:
	var rows: Array = [
		["....rr.......", "..rroooyy....", "rroooyyyyWW..", ".rrooyyyWWWW.", "rroooyyyyWW..", "..rroooyy....", "....rr......."],
		[".r...r.......", "rr.rooooyy...", ".rroooyyyWW..", "rrrooyyyWWWW.", ".rroooyyyWW..", "rr.rooooyy...", ".r...r......."]][clampi(f, 0, 1)]
	return KitBuf.new(13, 7).grid(rows, {"r": KitArt.c("red", 3), "o": KitArt.c("orange", 4), "y": KitArt.c("gold", 4), "W": Color.WHITE}, 0, 0).outlined(KitArt.ink())


# --- M133: Undo ------------------------------------------------------------------------------

## The module's 16 x 16 icon: a violet arrow turning back round a cyan double back arrow, inked.
static func undo_icon() -> KitBuf:
	var a := KitBuf.new(12, 12)
	var cl := Color(1, 1, 1, 0)
	var v := KitArt.ramp("violet")
	a.disc_i(6, 6, 5, v[3])
	a.disc_i(6, 6, 3, cl)
	a.rect(0, 0, 6, 5, cl)   # the gap, top left: where the arrow turns back
	a.rect(6, 1, 3, 1, v[4]).rect(10, 4, 1, 3, v[4])   # its light, top right
	a.grid(["..X", ".XX", "XXX", ".XX", "..X"], {"X": v[3]}, 3, 0)
	a.grid(KitStates.ARROWS, {"X": KitArt.c("cyan", 4)}, 3, 4)
	# Inked (14 x 14), in the 16 x 16 icon at (1, 1): cols 2..14, rows 1..14 (the chip window's centre).
	return KitBuf.new(16, 16).blit(a.outlined(KitArt.ink()), 1, 1)


## The rewind dial: Tuning.card_undo_cooldown as 12 ticks round (cx, cy), lit `ready` (0..1) of the
## way round from the top; all lit and bright when ready.
static func dial(g: KitBuf, cx: int, cy: int, r: int, ready: float, c_on: Color, c_off: Color) -> void:
	var n := 12
	var lit := n if ready >= 1.0 else int(ready * n)
	for i in n:
		var a := -PI / 2.0 + TAU * float(i) / float(n)
		var p := Vector2(cx, cy) + Vector2(cos(a), sin(a)) * float(r)
		var q := Vector2(cx, cy) + Vector2(cos(a), sin(a)) * float(r - 2)
		g.line(roundf(q.x), roundf(q.y), roundf(p.x), roundf(p.y), c_on if i < lit else c_off)


## A tiny standing figure (5 x 7): the player's ghost / the echo.
static func figure(g: KitBuf, x: int, y: int, c: Color) -> void:
	g.grid([".XXX.", ".XXX.", "..X..", "XXXXX", "..X..", ".X.X.", ".X.X."], {"X": c}, x, y)


## Undo. s: level, ready (0..1: the cooldown run; 1 ready), secs (seconds back), heart (OVERCLOCKED:
## the room's hearts not yet given back), echo (evolved: an echo walks now), evo (evolved), flash (a
## rewind just went), no (a press refused).
## Every state: the dial in its window (the cooldown as 12 ticks round a double back arrow, the
## arrow lit when ready) and its seconds back under it ("-2"), the module key on the right. 1.0 adds the
## MAGAZINE lamp (three rounds: the rewind gives them back); OVERCLOCKED the HEART lamp (dark once
## the room's hearts came back). Evolved: the echo, a lime figure beside the dial (bright while one
## walks).
static func _undo(g: KitBuf, s: Dictionary, t: float) -> void:
	var v := KitArt.ramp("violet")
	var cy := KitArt.ramp("cyan")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var ready := clampf(float(s.get("ready", 1.0)), 0.0, 1.0)
	var flash := bool(s.get("flash", false))
	var no := bool(s.get("no", false))
	var still := bool(s.get("still", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, v[0], v[2], KitArt.plate_lo(v), v[1])
	KitCard._lcd(g, 3, 3, 43, 38, true)
	# The dial and the arrow in it.
	var on: Color = cy[4] if ready >= 1.0 else cy[3]
	dial(g, 24, 19, 13, ready, Color.WHITE if flash and not still else on, KitArt.c("ink", 2))
	var ac: Color = KitArt.c("red", 3) if no else (cy[4] if ready >= 1.0 else KitArt.c("grey", 2))
	if flash and not still:
		ac = Color.WHITE
	KitCard._grid_s(g, KitStates.ARROWS, {"X": ac}, 18, 14, 2)
	# The seconds back, under the dial.
	var sc: Color = cy[4] if ready >= 1.0 else KitArt.c("grey", 3)
	g.rect(19, 36, 3, 1, sc)   # "-": seconds back ("2s" read as "25" at this size)
	KitCard.digits3(g, str(clampi(int(s.get("secs", 2)), 0, 9)), 23, 34, sc)
	# Evolved: the echo beside the dial.
	if bool(s.get("evo", false)):
		var lm := KitArt.ramp("lime")
		var walking := bool(s.get("echo", false))
		var dx := 0 if still or not walking else int(t * 6.0) % 2
		figure(g, 6 + dx, 31, lm[4] if walking else lm[2])
		if walking:
			figure(g, 38, 31, KitArt.alpha(lm[2], 0.6))
	# The key, top right.
	KitCard.key(g, 50, 4, KitCard.mod_key("undo", "SPACE"), ready >= 1.0)
	# 1.0: the magazine lamp (three rounds, lit when a rewind would give them back).
	g.rect(48, 18, 13, 10, k).rect(49, 19, 11, 8, KitArt.c("ink", 1))
	if lv >= 1:
		var gd := KitArt.ramp("gold")
		var hot := ready >= 1.0
		for i in 3:
			var x := 50 + i * 4
			g.rect(x, 20, 2, 1, KitArt.c("orange", 3) if hot else KitArt.c("orange", 1))
			g.rect(x, 21, 2, 4, gd[4] if hot else gd[1]).rect(x + 1, 21, 1, 4, gd[3] if hot else gd[1])
			g.rect(x, 25, 2, 1, gd[1])
		if flash and not still:
			g.rect(49, 19, 11, 1, Color.WHITE)
	else:
		KitCard.screw(g, 50, 21)
		KitCard.screw(g, 55, 21)
	# OVERCLOCKED: the heart lamp (dark once this room's hearts came back).
	g.rect(48, 30, 13, 11, k).rect(49, 31, 11, 9, KitArt.c("ink", 1))
	if lv >= 2:
		if bool(s.get("heart", true)):
			KitCard.heart_icon(g, 51, 32)
		else:
			KitCard._grid_s(g, [".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."], {"X": KitArt.c("grey", 1)}, 51, 32, 1)
	else:
		KitCard.screw(g, 50, 33)
		KitCard.screw(g, 55, 33)


## The small sign on the install plate (12 px tall): a double back arrow and the dotted path it
## runs back along.
static func undo_sign(g: KitBuf, x: int, y: int) -> void:
	KitCard._grid_s(g, KitStates.ARROWS, {"X": KitArt.c("cyan", 4)}, x, y + 1, 2)
	for i in 3:
		g.rect(x + 14 + i * 3, y + 5, 2, 2, KitArt.c("cyan", 2 + (i % 2)))
	figure(g, x + 24, y + 2, KitArt.c("violet", 4))


# --- M134: Cursor ----------------------------------------------------------------------------

## The game's pointer (owner's "set A", bone and gold), 8 x 12, its tip at (0, 0): inked, a bone
## face, a gold tail.
const POINTER := [
	"k.......",
	"kk......",
	"kwk.....",
	"kwwk....",
	"kwwwk...",
	"kwwwwk..",
	"kwwwwwk.",
	"kwwwkkkk",
	"kwkwgk..",
	"kk.kwgk.",
	"....kwgk",
	".....kk.",
]
## A grabbing hand (9 x 7): the drag.
const HAND := [
	".k.k.k.k.",
	"kwkwkwkwk",
	"kwwwwwwwk",
	"kwwwwwwwk",
	".kwwwwwk.",
	"..kwwwk..",
	"...kkk...",
]
## A claw holding a bug (7 x 7): the lift.
const LIFT := [
	"k.k.k.k",
	"kkkkkkk",
	"..k.k..",
	".rrrrr.",
	"rRrrrRr",
	".rrrrr.",
	"r.r.r.r",
]


## The pointer at (x, y) (its tip), `lit`: its face bone and its tail gold, else greyed.
static func pointer(g: KitBuf, x: int, y: int, lit := true) -> void:
	var w: Color = KitArt.c("bone", 4) if lit else KitArt.c("grey", 2)
	var gd: Color = KitArt.c("gold", 4) if lit else KitArt.c("grey", 3)
	g.grid(POINTER, {"k": KitArt.ink(), "w": w, "g": gd}, x, y)


## A poke's spark round a tip at (x, y): three short rays, `c`.
static func poke_spark(g: KitBuf, x: int, y: int, c: Color) -> void:
	g.rect(x, y - 3, 1, 2, c).rect(x - 3, y, 2, 1, c).put(x - 2, y - 2, c).put(x - 3, y - 3, c)


## The module's 16 x 16 icon: the pointer, a gold spark at its tip.
static func cursor_icon() -> KitBuf:
	var a := KitBuf.new(11, 14)
	var sp := KitArt.c("gold", 4)
	a.put(3, 0, sp).rect(0, 2, 2, 1, sp).put(1, 0, sp)   # a spark at the tip
	pointer(a, 3, 2)
	# 11 x 14 in the 16 x 16 icon: cols 2..12, rows 1..14 (the chip window's centre; the plate's row
	# holds 14 at most).
	return KitBuf.new(16, 16).blit(a, 2, 1)


## The small sign on the install plate (12 px tall): a bug, the pointer poking it, a spark.
static func cursor_sign(g: KitBuf, x: int, y: int) -> void:
	g.grid(KitMods.BUG, {"X": KitArt.c("red", 3), "k": KitArt.ink()}, x, y + 4)
	poke_spark(g, x + 9, y + 3, KitArt.c("gold", 4))
	pointer(g, x + 7, y + 1)


## Cursor. s: level, on (the pointer is a body on the floor now), poke (a poke just landed), stun
## (1.0: it stunned), grab ("item" / "crate" / "foe" / ""), held (the drag key is down), evo
## (evolved), box (a box being drawn), box_ready (0..1: the box's wait run).
## Every state: the pointer over a bug on its screen (a dotted ring round its tip while it is a body,
## a spark on a poke), the drag key on the right. 1.0 adds the stars on a stun and the HAND lamp (lit
## while it drags); OVERCLOCKED the LIFT lamp (a claw holding a bug, lit while it holds an enemy; the
## bug on the screen is lifted then). Evolved: a lime selection box round the bug.
static func _cursor(g: KitBuf, s: Dictionary, t: float) -> void:
	var cy := KitArt.ramp("cyan")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var still := bool(s.get("still", false))
	var on := bool(s.get("on", true))
	var poke := bool(s.get("poke", false))
	var grab := String(s.get("grab", ""))
	var held := bool(s.get("held", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, cy[0], cy[2], KitArt.plate_lo(cy), cy[1])
	KitCard._lcd(g, 3, 3, 43, 38, true)
	# The floor's dots.
	for j in range(7, 40, 6):
		for i in range(6, 44, 6):
			g.put(i, j, KitArt.c("ink", 2))
	# Evolved: the selection box round the bug (bright while one is drawn, dim while it waits).
	if bool(s.get("evo", false)):
		var lm := KitArt.ramp("lime")
		var ready := clampf(float(s.get("box_ready", 1.0)), 0.0, 1.0)
		var bc: Color = lm[4] if bool(s.get("box", false)) else (lm[3] if ready >= 1.0 else lm[1])
		var ph := 0 if still else int(t * 8.0) % 2
		for i in range(4, 31):
			if (i + ph) % 3 != 0:
				g.put(i, 6, bc).put(i, 30, bc)
		for j in range(6, 31):
			if (j + ph) % 3 != 0:
				g.put(4, j, bc).put(30, j, bc)
	# The bug (x2): lifted (OVERCLOCKED holding an enemy), else on the floor.
	var lifted := grab == "foe"
	var bx := 7
	var by := 9 if lifted else 13
	if lifted:
		g.rect(bx + 2, 27, 14, 2, KitArt.c("ink", 2))   # its shadow on the floor
	var red := KitArt.ramp("red")
	KitCard._grid_s(g, ["X.X.X.X.X", ".XXXXXXX.", "XXkXXXkXX", "XXXXXXXXX", ".XXXXXXX.", "X.X...X.X"],
		{"X": Color.WHITE if poke and not still else red[3], "k": k}, bx, by, 2)
	if bool(s.get("stun", false)) or lifted:
		var gd := KitArt.c("gold", 4)
		for sx: int in [bx + 1, bx + 12]:
			g.put(sx + 1, by - 5, gd).rect(sx, by - 4, 3, 1, gd).put(sx + 1, by - 3, gd)
	# The pointer (x2), its tip on the bug's back; the body's ring round the tip while it is on the floor.
	var tx := bx + 14
	var ty := by + 3
	if on:
		var rc: Color = KitArt.c("gold", 3) if grab != "" else cy[3]
		for i in 20:
			if i % 2 == 0:
				var a := TAU * float(i) / 20.0
				g.put(tx + roundi(cos(a) * 8.0), ty + roundi(sin(a) * 8.0), rc)
	if poke:
		var pc: Color = Color.WHITE if not still else KitArt.c("gold", 4)
		g.rect(tx, ty - 6, 2, 3, pc).rect(tx - 6, ty, 3, 2, pc).rect(tx - 5, ty - 5, 2, 2, pc)
	var w: Color = KitArt.c("bone", 4) if on else KitArt.c("grey", 2)
	KitCard._grid_s(g, POINTER, {"k": k, "w": w, "g": KitArt.c("gold", 4) if on else KitArt.c("grey", 3)}, tx, ty, 2)
	# The drag key, top right (lit while held from 1.0).
	KitCard.key(g, 50, 4, KitCard.mod_key("cursor", "SPACE"), held and lv >= 1)
	# 1.0: the hand lamp (lit while it drags a pickup or a crate).
	g.rect(48, 18, 13, 10, k).rect(49, 19, 11, 8, KitArt.c("ink", 1))
	if lv >= 1:
		var hot := grab == "item" or grab == "crate"
		g.grid(HAND, {"k": KitArt.c("gold", 2) if hot else KitArt.c("grey", 1), "w": KitArt.c("gold", 4) if hot else KitArt.c("bone", 1)}, 50, 19)
	else:
		KitCard.screw(g, 50, 21)
		KitCard.screw(g, 55, 21)
	# OVERCLOCKED: the lift lamp (lit while it holds an enemy).
	g.rect(48, 30, 13, 11, k).rect(49, 31, 11, 9, KitArt.c("ink", 1))
	if lv >= 2:
		g.grid(LIFT, {"k": KitArt.c("gold", 4) if lifted else KitArt.c("grey", 2),
			"r": red[3] if lifted else red[1], "R": red[4] if lifted else red[2]}, 51, 32)
	else:
		KitCard.screw(g, 50, 33)
		KitCard.screw(g, 55, 33)


# --- M135: Port forwarding -------------------------------------------------------------------

## A port's ring at (cx, cy), radius `r` (>= 3): an inked rim in `ramp` (lit: steps 3 / 4, else 1 / 2)
## round a dark mouth, its light on the top left. `dash`: an unplaced port, a dotted grey outline.
static func port_ring(g: KitBuf, cx: int, cy: int, r: int, ramp: Array, lit := true, dash := false) -> void:
	if dash:
		for i in 16:
			if i % 2 == 0:
				var a := TAU * float(i) / 16.0
				g.put(cx + roundi(cos(a) * r), cy + roundi(sin(a) * r), KitArt.c("grey", 2))
		return
	var k := KitArt.ink()
	g.disc_i(cx, cy, r, k)
	g.disc_i(cx, cy, r - 1, ramp[3] if lit else ramp[1])
	g.disc_i(cx, cy, r - 3, k)
	if r >= 5:
		g.disc_i(cx, cy, r - 4, KitArt.c("ink", 1))
	# Its light: the rim's top-left quarter a step up.
	for j in range(-r + 1, 1):
		for i in range(-r + 1, 1):
			var d := sqrt(float(i * i + j * j))
			if d > r - 2.6 and d <= r - 0.5 and (i < -1 or j < -1):
				g.put(cx + i, cy + j, ramp[4] if lit else ramp[2])


## The module's 16 x 16 icon: port A (orange) bottom left, port B (cyan) top right, touching, a gold
## shot in each mouth (it goes in one and out the other).
static func port_icon() -> KitBuf:
	var a := KitBuf.new(12, 12)
	var o := KitArt.ramp("orange")
	var cy := KitArt.ramp("cyan")
	a.disc_i(3, 8, 3, o[3]).disc_i(8, 3, 3, cy[3])
	a.put(2, 6, o[4]).put(1, 7, o[4]).put(7, 1, cy[4]).put(6, 2, cy[4])
	a.disc_i(3, 8, 1, KitArt.c("ink", 1)).disc_i(8, 3, 1, KitArt.c("ink", 1))
	a.put(3, 8, KitArt.c("gold", 4)).put(8, 3, KitArt.c("gold", 4))
	# Inked (14 x 14), in the 16 x 16 icon at (1, 1): cols 1..14, rows 1..14 (the plate's row holds 14).
	return KitBuf.new(16, 16).blit(a.outlined(KitArt.ink()), 1, 1)


## The small sign on the install plate (12 px tall): port A, a dotted link, port B, a shot leaving it.
static func port_sign(g: KitBuf, x: int, y: int) -> void:
	port_ring(g, x + 5, y + 6, 5, KitArt.ramp("orange"))
	for i in 3:
		g.rect(x + 12 + i * 3, y + 6, 2, 1, KitArt.c("bone", 3))
	port_ring(g, x + 26, y + 6, 5, KitArt.ramp("cyan"))
	g.rect(x + 33, y + 5, 4, 3, KitArt.ink()).rect(x + 34, y + 6, 3, 1, KitArt.c("gold", 4)).put(x + 33, y + 6, KitArt.c("orange", 3))


## A shot (5 x 3, inked): gold, or `c`.
static func shot_px(g: KitBuf, x: int, y: int, c: Color) -> void:
	g.rect(x, y, 5, 3, KitArt.ink()).rect(x + 1, y + 1, 3, 1, c)


## Port forwarding. s: level, a / b (that port stands), next (0 / 1: the port the next press places),
## life (0..1: PROTOTYPE's 6 s left; 1 from 1.0), secs (the life, whole seconds), fwd (a shot just
## went through), foe (OVERCLOCKED: an enemy shot did), evo (evolved), carry (the player was just
## carried), flash (a port was just placed), no (a press refused).
## Every state: the two ports on its screen (orange A, cyan B; a dotted grey outline where one is not
## placed yet), a dotted link and a shot going in A and out of B while both stand, the key top right.
## PROTOTYPE: the timer under them (a bar draining over the 6 s and its "6"); from 1.0 the bar stays
## full with an infinity (the ports last for ever: 1.0's whole change, M137.1). OVERCLOCKED: the
## enemy-shot lamp (a red shot in a ring, upper window) and a running figure between the ports (the
## carry). Evolved: the overcharge lamp (a lime shot through a red enemy, lower window). `hot`: a shot
## was just overcharged.
static func _port(g: KitBuf, s: Dictionary, t: float) -> void:
	var cy := KitArt.ramp("cyan")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var still := bool(s.get("still", false))
	var a := bool(s.get("a", true))
	var b := bool(s.get("b", true))
	var linked := a and b
	var fwd := bool(s.get("fwd", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, cy[0], cy[2], KitArt.plate_lo(cy), cy[1])
	KitCard._lcd(g, 3, 3, 43, 38, true)
	var o := KitArt.ramp("orange")
	# The link (dotted, bone; gold while a shot goes through).
	if linked:
		for i in range(21, 28, 2):
			g.put(i, 16, KitArt.c("gold", 4) if fwd and not still else KitArt.c("bone", 2))
	port_ring(g, 13, 16, 7, o, true, not a)
	port_ring(g, 35, 16, 7, cy, true, not b)
	if bool(s.get("flash", false)) and not still:
		var nx := 13 if int(s.get("next", 0)) == 1 else 35   # the one just placed (next is the other)
		g.disc_i(nx, 16, 2, Color.WHITE)
	# A shot going in A and out of B.
	if linked:
		var u := 0.75 if still else fposmod(t * 1.2, 1.0)
		var gd: Color = Color.WHITE if fwd and not still else KitArt.c("gold", 4)
		if u < 0.5:
			shot_px(g, 3 + roundi(u * 2.0 * 6.0), 15, gd)
		else:
			shot_px(g, 39 + roundi((u - 0.5) * 2.0 * 2.0), 15, gd)
	# OVERCLOCKED (M137.1; evolved before): a running figure between the ports (white on a carry).
	if lv >= 2:
		var ph := 0 if still else int(t * 8.0) % 2
		var rows: Array = [[".XX..", ".XX..", "XXXX.", ".X.X.", ".XX..", "X..X.", "X...X"],
			["..XX.", "..XX.", ".XXX.", "X.X..", "..XX.", ".X.X.", ".X..X"]][ph]
		var carry := bool(s.get("carry", false)) and not still
		g.grid(rows, {"X": Color.WHITE if carry else KitArt.c("bone", 3)}, 22, 21)
	# The timer: PROTOTYPE the bar draining and its seconds; from 1.0 full, an infinity.
	var life := clampf(float(s.get("life", 1.0)), 0.0, 1.0) if lv == 0 else 1.0
	g.rect(6, 31, 24, 6, k).rect(7, 32, 22, 4, KitArt.c("ink", 1))
	var n := roundi(life * 22.0) if linked or lv >= 1 else 0
	if n > 0:
		g.rect(7, 32, n, 4, cy[3] if lv >= 1 else o[3]).rect(7, 32, n, 1, cy[4] if lv >= 1 else o[4])
	if lv == 0:
		var sc: Color = o[4] if linked else KitArt.c("grey", 2)
		KitCard.digits3(g, str(clampi(int(s.get("secs", 6)), 0, 9)), 35, 32, sc)   # the seconds alone ("6s" read "65")
	else:
		g.grid(KitCard.INFINITY, {"X": cy[4]}, 32, 32)
	# The key, top right (dark a moment on a refusal).
	KitCard.key(g, 50, 4, KitCard.mod_key("port_forwarding", "SPACE"), not bool(s.get("no", false)))
	# M137.1: 1.0 is the infinity only (its x1.25 lamp is gone). OVERCLOCKED: the enemy-shot lamp in
	# the upper window: a red shot in a cyan ring (bright when one was forwarded).
	g.rect(48, 18, 13, 10, k).rect(49, 19, 11, 8, KitArt.c("ink", 1))
	if lv >= 2:
		var foe := bool(s.get("foe", false))
		port_ring(g, 54, 23, 4, cy, foe or linked)
		g.rect(53, 22, 3, 3, KitArt.c("red", 4) if foe else KitArt.c("red", 2))
		if foe and not still:
			g.put(54, 23, Color.WHITE)
	else:
		KitCard.screw(g, 50, 21)
		KitCard.screw(g, 55, 21)
	# Evolved: the OVERCHARGE lamp in the lower window: a lime shot running through a red enemy and
	# out the other side (x1.5, +1 pierce; white on an overcharged shot).
	g.rect(48, 30, 13, 11, k).rect(49, 31, 11, 9, KitArt.c("ink", 1))
	if bool(s.get("evo", false)):
		var lm := KitArt.ramp("lime")
		var hot := bool(s.get("hot", false)) and not still
		var rd := KitArt.ramp("red")
		g.rect(53, 32, 3, 6, k).rect(54, 33, 1, 4, rd[3] if linked else rd[1])   # the enemy, pierced
		var sc: Color = Color.WHITE if hot else (lm[4] if linked else lm[1])
		g.rect(50, 35, 9, 1, KitArt.alpha(sc, 0.5)).rect(50, 34, 2, 3, sc).rect(57, 34, 2, 3, sc)
		g.put(59, 35, sc)
	else:
		KitCard.screw(g, 50, 33)
		KitCard.screw(g, 55, 33)


## A port in the room, `slot` 0 (A, orange) or 1 (B, cyan), frame `f` (0..3: the swirl in its mouth
## turning; reduce_flashing keeps 0): 17 x 17, a ring of 7 art px round its centre (8, 8).
static func port_tex(slot: int, f: int) -> KitBuf:
	var r := KitArt.ramp(PORT_RAMPS[clampi(slot, 0, 1)])
	var b := KitBuf.new(17, 17)
	port_ring(b, 8, 8, 8, r)
	# The swirl: two short arcs in the mouth, a quarter turn a frame.
	for arc in 2:
		for i in 3:
			var ang := TAU * (float(f) / 8.0 + float(arc) * 0.5 + float(i) * 0.06)
			b.put(8 + roundi(cos(ang) * 3.0), 8 + roundi(sin(ang) * 3.0), r[2 + (i % 2)])
	b.put(8, 8, r[4])
	return b


# --- M136: Clock -----------------------------------------------------------------------------

## The metronome (12 x 12, not inked): a violet pyramid, a bone slot down its face, a violet base and
## its gold needle swung right with the weight on it.
static func metronome() -> KitBuf:
	var a := KitBuf.new(12, 12)
	var v := KitArt.ramp("violet")
	for y in 10:
		var hw := 1 + roundi(float(y) * 4.0 / 9.0)   # 1 at the top, 5 at the foot
		a.rect(6 - hw, y, hw * 2, 1, v[3]).put(6 - hw, y, v[4])   # its lit left edge
		var fw := roundi(float(y) * 4.0 / 9.0) - 1
		if y >= 2 and fw >= 1:
			a.rect(6 - fw, y, fw * 2, 1, KitArt.c("bone", 2))
	a.rect(0, 10, 12, 2, v[2]).rect(0, 10, 12, 1, v[3])
	a.line(6, 9, 10, 1, KitArt.c("gold", 4))
	a.rect(8, 4, 2, 2, KitArt.c("gold", 2))
	return a


## The module's 16 x 16 icon: the metronome, inked (14 x 14 at cols 1..14, rows 1..14: the plate's row
## holds 14).
static func clock_icon() -> KitBuf:
	return KitBuf.new(16, 16).blit(metronome().outlined(KitArt.ink()), 1, 1)


## The small sign on the install plate (12 px tall): the metronome, then three beats, the third the
## burst's gold.
static func clock_sign(g: KitBuf, x: int, y: int) -> void:
	g.blit(metronome(), x, y)
	for i in 3:
		var c: Color = KitArt.c("gold", 4) if i == 2 else KitArt.c("violet", 4)
		g.rect(x + 15 + i * 5, y + 4, 4, 4, KitArt.ink()).rect(x + 16 + i * 5, y + 5, 2, 2, c)


## A "x1.25" readout at (x, y) (3 x 5 digits, a 3 x 3 "x", a 1 px point). Returns its width.
static func mult_txt(g: KitBuf, m: float, x: int, y: int, col: Color) -> int:
	g.grid(["X.X", ".X.", "X.X"], {"X": col}, x, y + 2)
	var at := x + 4
	var txt := ("%.2f" % m).rstrip("0").rstrip(".")
	for ch in txt:
		if ch == ".":
			g.put(at, y + 4, col)
			at += 2
		else:
			KitCard.digits3(g, ch, at, y, col)
			at += 4
	return at - x - 1


## Clock. s: level, swing (-1..1: the needle, a beat at either end), zone (|swing| from which the beat's
## window is open), on (on the beat now), mult, streak
## (OVERCLOCKED: on-beat shots in a row), need (the streak's length), evo (evolved), hit (an on-beat shot
## just left), miss (an off-beat one did), dash (1.0: a free dash just went), burst (a burst just fired).
## Every state: the metronome on its screen (its scale, gold beat zones at both ends, the needle gold
## while on the beat, red a moment on an off-beat shot) and its x1.25 (1.0 up x1.5), the BEAT LED top
## right (lit on the beat). 1.0 adds the DASH lamp (a double chevron: lit on the beat, white on a free
## dash); OVERCLOCKED the STREAK lamp (three pips, lit as the streak grows, white on a burst). Evolved:
## a lime ring round the pivot (the ring burst; bright on a burst).
static func _clock(g: KitBuf, s: Dictionary, _t: float) -> void:
	var v := KitArt.ramp("violet")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var still := bool(s.get("still", false))
	var swing := clampf(float(s.get("swing", 1.0)), -1.0, 1.0)
	var on := bool(s.get("on", true))
	var miss := bool(s.get("miss", false))
	var burst := bool(s.get("burst", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, v[0], v[2], KitArt.plate_lo(v), v[1])
	KitCard._lcd(g, 3, 3, 43, 38, true)
	# The metronome: its scale (an arc round the pivot), the beat zones at both ends.
	var cx := 24
	var cy := 37
	var amp := deg_to_rad(40.0)
	var zone := clampf(float(s.get("zone", 0.87)), 0.0, 1.0)   # where the beat's window starts on the swing
	for i in 23:
		var f := -1.0 + float(i) / 11.0
		var a := -PI / 2.0 + amp * f
		var p := Vector2(cx, cy) + Vector2(cos(a), sin(a)) * 25.0
		if absf(f) >= zone:
			# The beat zone: a gold block at each end of the swing (bright while it is open).
			g.rect(roundi(p.x) - 1, roundi(p.y) - 1, 3, 3, gd[4] if on else gd[2])
		else:
			g.put(roundi(p.x), roundi(p.y), KitArt.c("grey", 3) if i % 2 == 0 else KitArt.c("grey", 1))
	# Evolved: the lime ring round the pivot.
	if bool(s.get("evo", false)):
		var lm := KitArt.ramp("lime")
		for i in 10:
			var a2 := TAU * float(i) / 10.0
			g.put(cx + roundi(cos(a2) * 6.0), cy - 3 + roundi(sin(a2) * 6.0), lm[4] if burst else lm[2])
	# The needle (gold on the beat, red on a miss, white tipped on a hit).
	var na := -PI / 2.0 + amp * swing
	var tip := Vector2(cx, cy) + Vector2(cos(na), sin(na)) * 21.0
	var nc: Color = KitArt.c("red", 3) if miss else (gd[4] if on else KitArt.c("bone", 3))
	g.line(cx, cy, roundf(tip.x), roundf(tip.y), nc).line(cx + 1, cy, roundf(tip.x) + 1, roundf(tip.y), nc)   # 2 px wide
	var wt := Vector2(cx, cy) + Vector2(cos(na), sin(na)) * 13.0
	g.rect(roundi(wt.x) - 2, roundi(wt.y) - 1, 5, 4, k).rect(roundi(wt.x) - 1, roundi(wt.y), 3, 2, gd[4] if on else gd[2])
	if bool(s.get("hit", false)) and not still:
		g.rect(roundi(tip.x) - 1, roundi(tip.y) - 1, 3, 3, Color.WHITE)
	g.disc_i(cx, cy, 2, v[3]).put(cx, cy, v[4])
	# The multiplier, top left of the screen.
	mult_txt(g, float(s.get("mult", 1.5 if lv >= 1 else 1.25)), 6, 6, gd[4] if on else gd[3])   # (the module sends its own)
	# The BEAT LED, top right.
	g.rect(LAMP_X, 4, LAMP_W, 11, k).rect(LAMP_X + 1, 5, LAMP_W - 2, 9, KitArt.c("ink", 1))   # M138.1: the lamps 15 wide
	var led: Color = (Color.WHITE if bool(s.get("hit", false)) and not still else v[4]) if on else v[1]
	g.disc_i(54, 9, 3, k).disc_i(54, 9, 2, led)
	if on:
		g.put(53, 8, Color.WHITE if not still else v[4])
	# 1.0: the DASH lamp: a double chevron (lit on the beat: a dash now is free; white on a free dash).
	g.rect(LAMP_X, 18, LAMP_W, 10, k).rect(LAMP_X + 1, 19, LAMP_W - 2, 8, KitArt.c("ink", 1))
	if lv >= 1:
		var dc: Color = (Color.WHITE if bool(s.get("dash", false)) and not still else v[4]) if on or bool(s.get("dash", false)) else v[1]
		for j in 2:
			g.grid(["X..", ".X.", "..X", ".X.", "X.."], {"X": dc}, 50 + j * 4, 20)
		g.rect(58, 21, 1, 3, dc)
	else:
		KitCard.screw(g, 50, 21)
		KitCard.screw(g, 55, 21)
	# OVERCLOCKED: the STREAK lamp: three pips, lit as on-beat shots run in a row (white on a burst).
	# M138.1 (owner: the third pip sat on the box's edge): the box is 15 wide, its pips 3 wide with a px
	# between them and a px of dark either side (x 49..59 inside 48..60).
	g.rect(LAMP_X, 30, LAMP_W, 11, k).rect(LAMP_X + 1, 31, LAMP_W - 2, 9, KitArt.c("ink", 1))
	if lv >= 2:
		var n := clampi(int(s.get("streak", 0)), 0, 3)
		for i in 3:
			var pc: Color = (Color.WHITE if burst and not still else gd[4]) if burst or i < n else gd[1]
			g.rect(PIP_X + i * 4, 33, 3, 5, pc)
			if i < n or burst:
				g.rect(PIP_X + i * 4, 33, 3, 1, gd[4] if not burst or still else Color.WHITE)
	else:
		KitCard.screw(g, 50, 33)
		KitCard.screw(g, 55, 33)
