class_name MinimalArt
extends RefCounted
## M66: the Minimal look's kit (PLAN 0.10 A1, 1.7's second look), ported from the owner-approved
## mockup (.check/mockups/looks_v10/minimal.html: the try_minimal kit part_minimal.js and its v10
## adapter minimal_adapter.js). Paper, ink and one colour each: an off-white paper field with a
## hairline grid, raised paper slabs, flat bodies of ONE accent (the Pixel sprite's main ramp
## colour pulled 14% toward ink) with a 1.5 px ink stroke, one shared white eye, stroked-ring
## blasts with dash rays, hairline paper cards.
##
## Everything here is drawn by code with CanvasItem primitives (no image file). This file holds the
## palette, the vector helpers (polygons, strokes, the eye), the weapon glyphs and the UI kit
## (the paper panels, the Pixel-kit colour remap CabinetArt asks for while Minimal dresses the
## cabinet). The world's bodies are MinimalSkin's. Presentation only: no RNG, no clock of its
## own (a caller passes the time), no Tuning, no rules.

# --- The palette (part_minimal.js C and the adapter's COL), every colour of the look -----------
static var BG := Color("#eeebe5")          ## warm paper, L* ~93
static var BG_EDGE := Color("#e4e0d8")
static var GRID := Color(40.0 / 255.0, 36.0 / 255.0, 30.0 / 255.0, 0.075)
static var GRID_MAJOR := Color(40.0 / 255.0, 36.0 / 255.0, 30.0 / 255.0, 0.12)
static var INK := Color("#1f2127")
static var INK_SOFT := Color("#5b5e66")
static var MUTED := Color("#6f7178")      ## the adapter's muted (labels)
static var MUTED_LIGHT := Color("#8a8c93")
static var WALL := Color("#d9d3c8")        ## a slab's top face
static var WALL_SIDE := Color("#a79e90")   ## a slab's front face (its thickness)
static var SHADOW := Color(28.0 / 255.0, 24.0 / 255.0, 20.0 / 255.0, 1.0)   ## alpha at the use
static var PLAYER := Color("#0a6f69")      ## the only cool body (the faction rule); ~5:1 on paper
static var PLAYER_LIGHT := Color("#bff0ea")
static var PSHOT := Color("#08655f")
static var ESHOT := Color("#e2462e")
static var CARD := Color("#faf8f4")
static var SHEET := Color("#f7f5f0")
static var CHAT_SHEET := Color("#fbfaf7")
static var PAPER_WHITE := Color("#ffffff")
static var HAIR := Color(31.0 / 255.0, 33.0 / 255.0, 39.0 / 255.0, 0.16)
static var GEM := Color("#1fa968")
static var GOLD := Color("#c9971c")
static var FUSE := Color("#f2b01e")
static var CHEEK := Color("#f4a3b8")
static var SWEAT := Color("#3aa8d8")
static var DESK := Color("#e2ddd3")
static var DANGER := Color("#e0475b")
static var WARM := Color("#cf4128")
static var EPIC := Color("#7a4fd0")
static var PULL := Color("#2a2430")        ## an accent is its sprite's P pulled 14% toward this
static var SLEEVE := Color("#f6f4ef")      ## a pack's paper sleeve
static var SLEEVE_BACK := Color("#efece6")
static var PLAT := Color("#6f8fb4")        ## M64.7: a platinum pack (silver-blue), ~3.5:1 on paper

const STROKE := 1.5                   ## the one ink rule (world px at the game's 1280x720)
const TAU_N := 28                     ## segments of a full circle


## M67: which palette the kit draws in: &"paper" (Minimal) or &"splat" (Splat's dark glass, its
## colours from SplatArt.KIT). The same vector kit dresses both looks' UI; Skins swaps it with the
## look (and MinimalSkin forces paper for its own world, e.g. a Minimal tape under Splat).
static var kit: StringName = &"paper"
const PAPER := {
	"BG": Color("#eeebe5"),
	"BG_EDGE": Color("#e4e0d8"),
	"GRID": Color(40.0 / 255.0, 36.0 / 255.0, 30.0 / 255.0, 0.075),
	"GRID_MAJOR": Color(40.0 / 255.0, 36.0 / 255.0, 30.0 / 255.0, 0.12),
	"INK": Color("#1f2127"),
	"INK_SOFT": Color("#5b5e66"),
	"MUTED": Color("#6f7178"),
	"MUTED_LIGHT": Color("#8a8c93"),
	"WALL": Color("#d9d3c8"),
	"WALL_SIDE": Color("#a79e90"),
	"SHADOW": Color(28.0 / 255.0, 24.0 / 255.0, 20.0 / 255.0, 1.0),
	"PLAYER": Color("#0a6f69"),
	"PLAYER_LIGHT": Color("#bff0ea"),
	"PSHOT": Color("#08655f"),
	"ESHOT": Color("#e2462e"),
	"CARD": Color("#faf8f4"),
	"SHEET": Color("#f7f5f0"),
	"CHAT_SHEET": Color("#fbfaf7"),
	"PAPER_WHITE": Color("#ffffff"),
	"HAIR": Color(31.0 / 255.0, 33.0 / 255.0, 39.0 / 255.0, 0.16),
	"GEM": Color("#1fa968"),
	"GOLD": Color("#c9971c"),
	"FUSE": Color("#f2b01e"),
	"CHEEK": Color("#f4a3b8"),
	"SWEAT": Color("#3aa8d8"),
	"DESK": Color("#e2ddd3"),
	"DANGER": Color("#e0475b"),
	"WARM": Color("#cf4128"),
	"EPIC": Color("#7a4fd0"),
	"PULL": Color("#2a2430"),
	"SLEEVE": Color("#f6f4ef"),
	"SLEEVE_BACK": Color("#efece6"),
	"PLAT": Color("#6f8fb4"),
}


## M67: puts the kit on paper (false) or on Splat's dark glass (true). Caches are kept per kit.
static func use_kit(dark: bool) -> void:
	var want: StringName = &"splat" if dark else &"paper"
	if want == kit:
		return
	kit = want
	var src := {}
	if dark:
		for k: String in SplatArt.KIT:
			src[k] = Color(String(SplatArt.KIT[k]))
	else:
		src = PAPER
	BG = src["BG"]
	BG_EDGE = src["BG_EDGE"]
	GRID = src["GRID"]
	GRID_MAJOR = src["GRID_MAJOR"]
	INK = src["INK"]
	INK_SOFT = src["INK_SOFT"]
	MUTED = src["MUTED"]
	MUTED_LIGHT = src["MUTED_LIGHT"]
	WALL = src["WALL"]
	WALL_SIDE = src["WALL_SIDE"]
	SHADOW = src["SHADOW"]
	PLAYER = src["PLAYER"]
	PLAYER_LIGHT = src["PLAYER_LIGHT"]
	PSHOT = src["PSHOT"]
	ESHOT = src["ESHOT"]
	CARD = src["CARD"]
	SHEET = src["SHEET"]
	CHAT_SHEET = src["CHAT_SHEET"]
	PAPER_WHITE = src["PAPER_WHITE"]
	HAIR = src["HAIR"]
	GEM = src["GEM"]
	GOLD = src["GOLD"]
	FUSE = src["FUSE"]
	CHEEK = src["CHEEK"]
	SWEAT = src["SWEAT"]
	DESK = src["DESK"]
	DANGER = src["DANGER"]
	WARM = src["WARM"]
	EPIC = src["EPIC"]
	PULL = src["PULL"]
	SLEEVE = src["SLEEVE"]
	SLEEVE_BACK = src["SLEEVE_BACK"]
	PLAT = src["PLAT"]


## M67: true while the kit is on Splat's dark glass.
static func dark() -> bool:
	return kit == &"splat"


## A Pixel sprite's main colour as Minimal's calm accent (mix toward ink by 14%).
static func accent_of(p: Color) -> Color:
	return p.lerp(PULL, 0.14)


static func a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)


# --- Vector helpers ----------------------------------------------------------------------------

## A regular n-gon of radius r turned by rot (centred on the origin).
static func ngon(n: int, r: float, rot := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var t := rot + i * TAU / n
		out.append(Vector2(cos(t), sin(t)) * r)
	return out


static func circle_pts(c: Vector2, r: float, n := TAU_N) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var t := i * TAU / n
		out.append(c + Vector2(cos(t), sin(t)) * r)
	return out


static func ellipse_pts(c: Vector2, rx: float, ry: float, rot := 0.0, n := TAU_N) -> PackedVector2Array:
	var out := PackedVector2Array()
	var xf := Transform2D(rot, c)
	for i in n:
		var t := i * TAU / n
		out.append(xf * Vector2(cos(t) * rx, sin(t) * ry))
	return out


## An arc's points (a0 to a1, radians, clockwise in screen space as Godot's angles go).
static func arc_pts(c: Vector2, r: float, a0: float, a1: float, n := 12) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(a0, a1, float(i) / n)
		out.append(c + Vector2(cos(t), sin(t)) * r)
	return out


## A rounded rect's outline (the canvas rr()).
static func rrect_pts(r: Rect2, rad: float, steps := 4) -> PackedVector2Array:
	var k := minf(rad, minf(r.size.x, r.size.y) * 0.5 - 0.05)   # M66.1: a full half doubled points (a pill failed to fill)
	var out := PackedVector2Array()
	if k <= 0.25:
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var corners := [[Vector2(r.end.x - k, r.position.y + k), -PI / 2.0], [Vector2(r.end.x - k, r.end.y - k), 0.0],
			[Vector2(r.position.x + k, r.end.y - k), PI / 2.0], [Vector2(r.position.x + k, r.position.y + k), PI]]
	for cn: Array in corners:
		var c: Vector2 = cn[0]
		var s: float = cn[1]
		for i in steps + 1:
			var t := s + (PI / 2.0) * float(i) / steps
			out.append(c + Vector2(cos(t), sin(t)) * k)
	return out


## A quadratic Bezier's points (p0 excluded, p1 included).
static func quad_pts(p0: Vector2, c: Vector2, p1: Vector2, n := 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(1, n + 1):
		var t := float(i) / n
		out.append(p0 * (1.0 - t) * (1.0 - t) + c * 2.0 * (1.0 - t) * t + p1 * t * t)
	return out


static func xform(pts: PackedVector2Array, xf: Transform2D) -> PackedVector2Array:
	return xf * pts


static func fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3 and col.a > 0.0:
		ci.draw_colored_polygon(pts, col)


static func stroke(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := STROKE, closed := true) -> void:
	if pts.size() < 2 or col.a <= 0.0:
		return
	var p := pts
	if closed:
		p = pts.duplicate()
		p.append(pts[0])
	ci.draw_polyline(p, col, w, true)


## The look's one rule for a body: one flat fill, one ink stroke.
static func shape(ci: CanvasItem, pts: PackedVector2Array, fill_col: Color, ink := INK, w := STROKE) -> void:
	fill(ci, pts, fill_col)
	stroke(ci, pts, ink, w)


static func disc(ci: CanvasItem, c: Vector2, r: float, fill_col: Color, ink := INK, w := STROKE) -> void:
	if r <= 0.0:
		return
	if fill_col.a > 0.0:
		ci.draw_circle(c, r, fill_col, true, -1.0, true)
	if ink.a > 0.0 and w > 0.0:
		ci.draw_arc(c, r, 0.0, TAU, maxi(12, int(r * 1.6)), ink, w, true)


static func ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w := STROKE) -> void:
	if r > 0.0 and col.a > 0.0:
		ci.draw_arc(c, r, 0.0, TAU, maxi(16, int(r * 1.4)), col, w, true)


## A dashed circle: `on` and `off` arc lengths in px, turned by `phase` px along it.
static func dashed_ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w: float, on: float, off: float,
		phase := 0.0) -> void:
	if r <= 0.0:
		return
	var circ := TAU * r
	var step := on + off
	var s := fposmod(phase, step) - step
	while s < circ:
		var a0 := maxf(s, 0.0)
		var a1 := minf(s + on, circ)
		if a1 > a0:
			ci.draw_arc(c, r, a0 / r, a1 / r, maxi(2, int((a1 - a0) / 3.0)), col, w, true)
		s += step


## A dashed line from p0 to p1.
static func dashed_line(ci: CanvasItem, p0: Vector2, p1: Vector2, col: Color, w: float, on: float, off: float) -> void:
	var d := p1 - p0
	var n := d.length()
	if n <= 0.0:
		return
	var u := d / n
	var s := 0.0
	while s < n:
		ci.draw_line(p0 + u * s, p0 + u * minf(s + on, n), col, w, true)
		s += on + off


## The one face rule: a white eye with an ink pupil looking along `look` (radians).
static func eye(ci: CanvasItem, c: Vector2, look: float, er: float) -> void:
	disc(ci, c, er, PAPER_WHITE, INK, 1.2)
	ci.draw_circle(c + Vector2(cos(look), sin(look)) * er * 0.38, er * 0.5, INK, true, -1.0, true)


static func eye_r(r: float, unit := 1.0) -> float:
	return clampf(r * 0.3, 2.4 * unit, 4.6 * unit)


## A soft drop shadow under a rounded rect: a few grown, faint copies (blur ~ spread, offset dy).
static func soft_shadow(ci: CanvasItem, r: Rect2, rad: float, alpha: float, spread: float, dy: float) -> void:
	var n := 4
	for i in n:
		var g := spread * float(i + 1) / n
		fill(ci, rrect_pts(Rect2(r.position + Vector2(0, dy), r.size).grow(g * 0.5), rad + g * 0.5), a(SHADOW, alpha / n))


## A paper panel (the adapter's panel()): a soft shadow, a fill, a 1 px hairline (1.5 px ink when
## focused). `px` is the screen px per design px (the 1600x900 design: 1).
static func panel(ci: CanvasItem, r: Rect2, rad := 10.0, fill_col := CARD, focus := false, flat := false,
		edge := INK, px := 1.0) -> void:
	if dark():   # M67: dark glass with a foil hairline (a coloured rule when focused on one)
		SplatArt.panel(ci, r, rad, fill_col, focus, flat, edge if focus and edge != INK else Color(0, 0, 0, 0), px)
		return
	if not flat:
		soft_shadow(ci, r, rad, 0.16 if focus else 0.09, (16.0 if focus else 8.0) * px, (5.0 if focus else 2.0) * px)
	fill(ci, rrect_pts(r, rad), fill_col)
	stroke(ci, rrect_pts(r.grow(-0.5), rad), edge if focus else HAIR, (1.5 if focus else 1.0) * maxf(px, 1.0))


# --- Hearts, the skull, the dash ring, pips (the adapter's HUD pieces) --------------------------

static func heart_pts(c: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array([c + Vector2(0, s * 0.9)])
	out.append_array(_cubic(c + Vector2(0, s * 0.9), c + Vector2(-s * 1.4, -s * 0.1), c + Vector2(-s * 0.7, -s * 1.1), c + Vector2(0, -s * 0.35)))
	out.append_array(_cubic(c + Vector2(0, -s * 0.35), c + Vector2(s * 0.7, -s * 1.1), c + Vector2(s * 1.4, -s * 0.1), c + Vector2(0, s * 0.9)))
	return out


static func _cubic(p0: Vector2, c0: Vector2, c1: Vector2, p1: Vector2, n := 10) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(1, n + 1):
		var t := float(i) / n
		var u := 1.0 - t
		out.append(p0 * u * u * u + c0 * 3.0 * u * u * t + c1 * 3.0 * u * t * t + p1 * t * t * t)
	return out


## One heart, full (red, ink edge) or empty (a faint ink outline).
static func heart(ci: CanvasItem, c: Vector2, s: float, full: bool) -> void:
	var pts := heart_pts(c, s)
	if full:
		shape(ci, pts, DANGER, INK, 1.3)
	else:
		stroke(ci, pts, a(INK, 0.4), 1.0)


## The adapter's skull: an ink dome with paper eyes and nose.
static func skull(ci: CanvasItem, c: Vector2, s: float, col := INK) -> void:
	var pts := arc_pts(c + Vector2(0, -2) * s, 9.0 * s, PI * 0.8, PI * 2.2, 14)
	pts.append(c + Vector2(5.5, 8) * s)
	pts.append(c + Vector2(-5.5, 8) * s)
	fill(ci, pts, col)
	ci.draw_circle(c + Vector2(-3.6, -1.5) * s, 2.7 * s, CARD, true, -1.0, true)
	ci.draw_circle(c + Vector2(3.6, -1.5) * s, 2.7 * s, CARD, true, -1.0, true)
	fill(ci, PackedVector2Array([c + Vector2(0, 2.2) * s, c + Vector2(1.6, 5) * s, c + Vector2(-1.6, 5) * s]), CARD)


## The dash ring: a faint full ring and an arc that closes teal when ready.
static func dash_ring(ci: CanvasItem, c: Vector2, r: float, k: float, w := 2.0) -> void:
	k = clampf(k, 0.0, 1.0)
	ring(ci, c, r, a(INK, 0.15), 1.0)
	if k > 0.0:
		ci.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * k, maxi(4, int(24 * k)), PLAYER if k >= 1.0 else INK, w, true)
	if k >= 1.0:
		ci.draw_circle(c + Vector2(0, -r), 2.5, PLAYER, true, -1.0, true)


## A round rank pip (filled ink, or a faint outline).
static func pip(ci: CanvasItem, c: Vector2, r: float, on: bool, col := INK) -> void:
	if on:
		ci.draw_circle(c, r, col, true, -1.0, true)
	else:
		ring(ci, c, r, a(INK, 0.35), 1.0)


## A revolver round (the adapter's pips: brass capsules).
static func round_pip(ci: CanvasItem, c: Vector2, s: float, on: bool) -> void:
	var r := rrect_pts(Rect2(c - Vector2(3, 7) * s, Vector2(6, 14) * s), 3.0 * s)
	if on:
		shape(ci, r, GOLD, INK, 1.2)
	else:
		stroke(ci, r, a(INK, 0.35), 1.0)


## A key chip: a rounded outline and the key's text (drawn by the caller).
static func key_box(ci: CanvasItem, r: Rect2, lit: bool) -> void:
	fill(ci, rrect_pts(r, 4.0), CARD)
	stroke(ci, rrect_pts(r.grow(-0.5), 4.0), INK if lit else a(INK, 0.35), 1.0)


## A small plain star (the Auto marks), ink-edged in `col`.
static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var t := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(t), sin(t)) * (r if i % 2 == 0 else r * 0.45))
	shape(ci, pts, col, INK, 1.2)


# --- Weapon glyphs (part_minimal.js weaponGlyph + the adapter's glyph): ink + one accent --------

## Draws the picture of weapon icon / item key `name` centred at c, `s` the scale (1: a 40 px
## wide glyph). `tint` dims it (a card's ink brightness). True when the name has a glyph.
static func glyph(ci: CanvasItem, name: StringName, c: Vector2, s: float, tint := Color.WHITE) -> bool:
	if dark():
		SplatArt.splat(ci, PSHOT, c, 24.0 * s, 0.16 * tint.a)   # M67: a soft glow behind the glyph on glass
	var ink := INK * tint
	ink.a = tint.a
	var acc := PSHOT * tint
	acc.a = tint.a
	var xf := Transform2D(0.0, Vector2(s, s), 0.0, c)
	var w := 1.5
	match String(name):
		"dot", "pistol":
			fill(ci, xf * PackedVector2Array([Vector2(-4, -2.5), Vector2(12, -2.5), Vector2(12, 2.5), Vector2(-4, 2.5)]), acc)
			fill(ci, xf * PackedVector2Array([Vector2(12, -2.5), Vector2(17, -2.5), Vector2(17, 2.5), Vector2(12, 2.5)]), ink)
			ci.draw_line(xf * Vector2(-20, 0), xf * Vector2(-8, 0), a(ink, 0.35), 1.0, true)
		"fan", "shotgun":
			for i in range(-2, 3):
				var t := i * 0.22
				ci.draw_line(xf * Vector2(-18, 6), xf * (Vector2(-18, 6) + Vector2(cos(t) * 36, sin(t) * 36 - 12)),
						ink if i == 0 else a(ink, 0.55), w, true)
			disc(ci, xf * Vector2(-18, 6), 4.0 * s, acc, ink, w)
		"line", "laser":
			ci.draw_line(xf * Vector2(-20, 0), xf * Vector2(20, 0), acc, 3.0 * s, true)
			ci.draw_line(xf * Vector2(-20, -5), xf * Vector2(20, -5), ink, 1.0, true)
			ci.draw_line(xf * Vector2(-20, 5), xf * Vector2(20, 5), ink, 1.0, true)
		"bomb", "ball", "launcher", "cluster", "misfuse":
			disc(ci, xf * Vector2.ZERO, 10.0 * s, acc if name != &"misfuse" else a(INK_SOFT, tint.a), ink, w)
			for j in 6:
				var b := j * PI / 3.0
				ci.draw_line(xf * (Vector2(cos(b), sin(b)) * 14.0), xf * (Vector2(cos(b), sin(b)) * 19.0), ink, w, true)
			if name == &"cluster":
				for j in 3:
					var b2 := -PI / 2.0 + j * TAU / 3.0
					ci.draw_circle(xf * (Vector2(cos(b2), sin(b2)) * 4.0), 2.0 * s, ink, true, -1.0, true)
		"cylinder", "revolver":
			fill(ci, xf * PackedVector2Array([Vector2(-2, -3), Vector2(18, -3), Vector2(18, 3), Vector2(-2, 3)]), acc)
			fill(ci, xf * PackedVector2Array([Vector2(18, -3), Vector2(22, -3), Vector2(22, 3), Vector2(18, 3)]), ink)
			var hex := xf * (Transform2D(0.0, Vector2(-10, 0)) * ngon(6, 8.0, 0.0))
			shape(ci, hex, CARD * tint, ink, w)
			ring(ci, xf * Vector2(-10, 0), 2.5 * s, ink, w)
		"ring", "orbit":
			ring(ci, xf * Vector2.ZERO, 14.0 * s, a(ink, 0.35), 1.0)
			ci.draw_circle(xf * Vector2.ZERO, 4.0 * s, ink, true, -1.0, true)
			for i in 3:
				var t2 := i * TAU / 3.0 - 0.5
				var o := Vector2(cos(t2), sin(t2)) * 14.0
				shape(ci, xf * PackedVector2Array([o + Vector2(5, 0), o + Vector2(0, 3), o + Vector2(-5, 0), o + Vector2(0, -3)]), acc, ink, w)
		"burst", "nova":
			for i in range(1, 4):
				ring(ci, xf * Vector2.ZERO, i * 6.0 * s, ink if i == 1 else a(ink, 0.6 / i), w)
		"minigun":
			for i in range(-1, 2):
				fill(ci, xf * PackedVector2Array([Vector2(-14, i * 6 - 2), Vector2(10, i * 6 - 2), Vector2(10, i * 6 + 2), Vector2(-14, i * 6 + 2)]), acc)
				fill(ci, xf * PackedVector2Array([Vector2(10, i * 6 - 2), Vector2(14, i * 6 - 2), Vector2(14, i * 6 + 2), Vector2(10, i * 6 + 2)]), ink)
			stroke(ci, xf * arc_pts(Vector2(-16, 0), 9.0, PI * 0.5, PI * 1.5, 8), ink, w, false)
		"prism":
			shape(ci, xf * PackedVector2Array([Vector2(0, -13), Vector2(12, 9), Vector2(-12, 9)]), CARD * tint, ink, w)
			for i in range(-1, 2):
				ci.draw_line(xf * Vector2(4, 0), xf * Vector2(22, i * 9), acc, 2.5 * s, true)
		"hole", "well":
			dashed_ring(ci, xf * Vector2.ZERO, 13.0 * s, ink, w, 3.0 * s, 3.0 * s)
			disc(ci, xf * Vector2.ZERO, 5.0 * s, acc, ink, w)
		"haste":
			stroke(ci, xf * PackedVector2Array([Vector2(-12, -9), Vector2(-3, 0), Vector2(-12, 9)]), ink, 2.5, false)
			stroke(ci, xf * PackedVector2Array([Vector2(0, -9), Vector2(9, 0), Vector2(0, 9)]), ink, 2.5, false)
		"area":
			dashed_ring(ci, xf * Vector2.ZERO, 13.0 * s, ink, w, 3.0 * s, 3.0 * s)
			disc(ci, xf * Vector2.ZERO, 5.0 * s, acc, ink, w)
		"might":
			shape(ci, xf * PackedVector2Array([Vector2(0, -12), Vector2(10, -1), Vector2(4, -1), Vector2(4, 11),
					Vector2(-4, 11), Vector2(-4, -1), Vector2(-10, -1)]), acc, ink, w)
		"duration":
			shape(ci, xf * PackedVector2Array([Vector2(-8, -11), Vector2(8, -11), Vector2(0, 0)]), acc, ink, w)
			shape(ci, xf * PackedVector2Array([Vector2(0, 0), Vector2(8, 11), Vector2(-8, 11)]), CARD * tint, ink, w)
		"amount":
			for i in 3:
				disc(ci, xf * Vector2(-9 + 9 * i, 0), 3.5 * s, acc, ink, w)
		"speed":
			for k in 2:
				var x := -8.0 + 9.0 * k
				stroke(ci, xf * PackedVector2Array([Vector2(x, -8), Vector2(x + 7, 0), Vector2(x, 8)]), ink, 2.2, false)
		"magnet", "pickup":
			stroke(ci, xf * arc_pts(Vector2(0, 0), 10.0, PI, TAU, 10), ink, 4.0, false)
			ci.draw_line(xf * Vector2(-10, 0), xf * Vector2(-10, 8), ink, 4.0, true)
			ci.draw_line(xf * Vector2(10, 0), xf * Vector2(10, 8), ink, 4.0, true)
			ci.draw_line(xf * Vector2(-10, 6), xf * Vector2(-10, 9), acc, 4.0, true)
			ci.draw_line(xf * Vector2(10, 6), xf * Vector2(10, 9), acc, 4.0, true)
		"armor", "health", "heal":
			shape(ci, heart_pts(c, 9.0 * s), DANGER * tint, ink, w)
		_:
			return false
	return true


# --- The UI kit: what CabinetArt asks while Minimal dresses the cabinet (M66) ---------------------

## Pixel kit colours that have a fixed Minimal answer (the faction and the paper rules); any other
## colour goes through MinimalArt.remap()'s rule.
const REMAP := {
	"#1e1424": "#1f2127",   # ink: outlines, the kit's darkest ink
	"#140e1c": "#e2ddd3",   # night: the backdrop -> the desk
	"#241a30": "#faf8f4",   # sunk: the dark plates -> card paper
	"#2a1d3a": "#f7f5f0",   # plum_d: the sheet
	"#33254a": "#efece6",
	"#3a2a4f": "#faf8f4",   # base: the view's frame, panels
	"#45305c": "#f7f5f0",   # deck
	"#4e3866": "#ebe7e0",   # cell
	"#5a4176": "#e5e1d9",
	"#6a5290": "#d6d1c8",   # hi: a bevel -> a hairline grey
	"#7d66a6": "#cbc5ba",
	"#8a76a8": "#8a8c93",   # metal_lo: muted text
	"#bfa9d9": "#6f7178",   # metal: dim text -> muted ink
	"#ece0ff": "#1f2127",   # metal_hi: bright text -> ink
	"#ffd84a": "#c9971c", "#fff0a0": "#ead49a", "#c98a2e": "#a87c14", "#8a5a1a": "#7a5a10",
	"#ffe680": "#d9b44a",
	"#d9c08a": "#e2ddd3", "#f3e2b8": "#faf8f4", "#fff4d6": "#ffffff", "#fff8ec": "#ffffff",
	"#e6d3a8": "#e9e5de", "#b59a68": "#cbc5ba",
	"#3f8f78": "#08655f", "#6cf0c2": "#0a6f69", "#c8ffe9": "#bff0ea", "#a8f5dc": "#9fd9d2",
	"#c43d63": "#b8344a", "#ff6b8a": "#e0475b", "#ffc0d0": "#f4c4cc", "#ff8fb0": "#e8798a",
	"#ffd6e0": "#f4dfe2", "#ff3a64": "#e0475b", "#5a1a2c": "#d9c8c8", "#ff6b5a": "#cf4128",
	"#ff9a6b": "#d8703a", "#c0603a": "#a8501c", "#c0503c": "#a8402c",
	"#5a3a90": "#5b3ea8", "#8c5fd0": "#7a4fd0", "#7a4fd0": "#7a4fd0", "#c79bff": "#9c7ae0",
	"#e2c8ff": "#d9ccf2", "#f0e4ff": "#1f2127",
	"#1a1636": "#fbfaf7",   # c_bg: the chat sheet
	"#5b4a9a": "#d6d1c8", "#7a68c0": "#cbc5ba", "#463c7e": "#d6d1c8", "#221c44": "#fbfaf7",
	"#2e2658": "#f7f5f0", "#3a3070": "#e2ddd3", "#2b2550": "#f2efe9", "#0e0b1e": "#f7f5f0",
	"#7457e8": "#0a6f69", "#a48cff": "#5aa9a2", "#5a3fc4": "#08655f", "#251f4d": "#ffffff",
	"#221d42": "#faf8f4", "#5a4ca0": "#1f2127", "#6d4fe0": "#1f2127", "#120f26": "#ffffff",
	"#0a0818": "#e9e5de", "#ece8ff": "#1f2127",
	"#1f4a3c": "#e3efe9", "#2f6a56": "#0a6f69", "#1c3a4a": "#e3ecef", "#2c5a70": "#3a6f8a",
	"#4a3a1c": "#f2ead6", "#6e5a2c": "#a87c14",
	"#a79fcf": "#6f7178", "#8cffa6": "#6f7178", "#ff8f7a": "#1f2127", "#6ee7b7": "#0a6f69",
	"#8ff0c6": "#0a6f69", "#8fd8ff": "#3a6f8a", "#ffd77a": "#a87c14", "#ffb35a": "#1f2127",
	"#8a7a9a": "#8a8c93", "#1a1224": "#e2ddd3", "#533d6e": "#ebe7e0",
	"#2e2240": "#d6d1c8", "#201628": "#f7f5f0", "#251a33": "#f7f5f0",
	"#ffb070": "#d8703a", "#ff8ac0": "#d65a8a", "#8a5878": "#a79e90",
}
static var _remap_cache := {}


## The Minimal colour for a Pixel kit colour: REMAP's answer, else a rule (alpha kept): a dark or
## greyish purple is a surface (paper, lighter the darker it was), a light cool one is text (ink),
## a light warm one is paper, a saturated one is the nearest of Minimal's few accents.
static func remap(c: Color) -> Color:
	if dark():
		return SplatArt.remap(c)   # M67: the kit on Splat's dark glass
	var key := c.to_html(false)
	var hit: Variant = _remap_cache.get(key)
	if hit == null:
		var h: Variant = REMAP.get("#" + key)
		hit = Color(String(h)) if h != null else _rule(c)
		_remap_cache[key] = hit
	var out: Color = hit
	out.a = c.a
	return out


static func _rule(c: Color) -> Color:
	var hue := c.h * 360.0
	if c.s < 0.45 or c.v < 0.35:
		if c.v < 0.55:
			return SHEET.lerp(CARD, clampf(c.v / 0.55, 0.0, 1.0))
		if hue > 200.0 and hue < 320.0:
			return MUTED if c.v < 0.85 else INK
		return CARD if c.v > 0.8 else Color("#d6d1c8")
	if hue >= 35.0 and hue < 70.0:
		return GOLD
	if hue >= 70.0 and hue < 200.0:
		return PLAYER if c.v > 0.5 else PSHOT
	if hue >= 200.0 and hue < 300.0:
		return EPIC
	if hue >= 15.0 and hue < 35.0:
		return WARM
	return DANGER


## A kit ramp (char -> hex) remapped, cached per ramp.
static var _ramp_cache := {}


static func ramp(r: Dictionary) -> Dictionary:
	var key := String(kit) + str(r)
	if _ramp_cache.has(key):
		return _ramp_cache[key]
	var out := {}
	for ch: String in r:
		out[ch] = "#" + MinimalArt.remap(Color(String(r[ch]))).to_html(true)
	_ramp_cache[key] = out
	return out


## True for a ramp made only of the kit's flat overlays (its 8-digit, translucent colours: the
## scanlines, the glare, the vignette): paper has none of them.
static func overlay_ramp(r: Dictionary) -> bool:
	if r.is_empty():
		return false
	for ch: String in r:
		var s := String(r[ch])
		if s.length() < 9 or Color(s).a >= 0.99:
			return false
	return true


## A text colour of the Pixel kit on paper: the kit's light type (its cream, its pale mint) reads as
## ink, or as the teal accent when it was a coloured one; darker colours as remap() gives them.
static func text_color(c: Color) -> Color:
	if dark():   # M67: on Splat's glass a dark kit colour (a paper surface's ink) reads as light type
		return Color(INK, c.a) if c.get_luminance() < 0.3 else c
	if c.get_luminance() > 0.72:
		return Color(PLAYER if c.s > 0.18 and c.h > 0.35 and c.h < 0.6 else INK, c.a)
	return c


## What a 9-slice of the Pixel kit becomes on paper. Returns false for a slice drawn as nothing.
## `r` is the asked rect in screen px (the drop shadow outside it, as the kit's outset), px the
## screen px per art px (3 at the 1600x900 design, so a design px is px / 3).
static func nine(ci: CanvasItem, slice: StringName, r: Rect2, px: float) -> void:
	if dark() and SplatArt.nine(ci, slice, r, px):
		return   # M67: Splat's own chrome (the viewer window, its toolbar, the hologram host)
	var u := px / 3.0
	match slice:
		&"cab":   # the cabinet: a paper sheet on the desk (the adapter's frame())
			panel(ci, r, 18.0 * u, SHEET, false, false, INK, u * 1.5)
		&"marq", &"deck", &"chat_head", &"chat_log", &"build_bar":
			return   # the marquee is type on the sheet; the deck and the chat's rows are hairlines
		&"trim":
			return
		&"scr":   # the view's frame: one ink hairline with print crop marks
			view_frame(ci, r.grow(-5.0 * px), u)
		&"host":   # the AI's camera: a round paper window
			panel(ci, r, 54.0 * u, CARD, false, false, INK, u)
		&"host_talk":
			stroke(ci, rrect_pts(r.grow(-1.0), 54.0 * u), PLAYER, 1.5)
		&"chat":
			panel(ci, r, 16.0 * u, CHAT_SHEET, false, false, INK, u * 1.3)
		&"bubble", &"patch_card":
			panel(ci, r, 12.0 * u, PAPER_WHITE, false, false, INK, u)
		&"hotfix":
			panel(ci, r, 8.0 * u, PAPER_WHITE, true, true, WARM, u)
		&"bub_ai":
			fill(ci, rrect_pts(r, 6.0 * u), a(CARD, 0.0))
			ci.draw_rect(Rect2(r.position + Vector2(2, 3) * u, Vector2(2.0 * u, maxf(2.0, r.size.y - 9.0 * u))), a(INK, 0.18))
		&"bub_you":
			fill(ci, rrect_pts(r, minf(r.size.y * 0.5, 14.0 * u)), a(PLAYER, 0.1))
			stroke(ci, rrect_pts(r.grow(-0.5), minf(r.size.y * 0.5, 14.0 * u)), a(PLAYER, 0.55), 1.0)
		&"pill":
			fill(ci, rrect_pts(r, r.size.y * 0.5), CARD)
			stroke(ci, rrect_pts(r.grow(-0.5), r.size.y * 0.5), INK, 1.0)
		&"pill_lit":
			fill(ci, rrect_pts(r, r.size.y * 0.5), PLAYER_LIGHT)
			stroke(ci, rrect_pts(r.grow(-0.5), r.size.y * 0.5), PLAYER, 1.0)
		&"send":
			fill(ci, rrect_pts(r, r.size.y * 0.5), INK)
		&"input":
			fill(ci, rrect_pts(r, r.size.y * 0.5), PAPER_WHITE)
			stroke(ci, rrect_pts(r.grow(-0.5), r.size.y * 0.5), HAIR, 1.0)
		&"tag_add", &"tag_chg", &"tag_fix":
			var tc := PLAYER if slice == &"tag_add" else (Color("#3a6f8a") if slice == &"tag_chg" else GOLD)
			fill(ci, rrect_pts(r, r.size.y * 0.5), a(tc, 0.12))
		&"cap_gold", &"plate_gold":   # the gold plate: a gold-ruled paper pill (its type is ink)
			fill(ci, rrect_pts(r, minf(r.size.y * 0.5, 9.0 * u)), Color("#f6ecd0"))
			stroke(ci, rrect_pts(r.grow(-0.5), minf(r.size.y * 0.5, 9.0 * u)), GOLD, 1.0)
		&"cap_ink", &"num_box", &"num_box_zero", &"num_box_sv", &"gauge":
			fill(ci, rrect_pts(r, minf(r.size.y * 0.5, 9.0 * u)), CARD)
			stroke(ci, rrect_pts(r.grow(-0.5), minf(r.size.y * 0.5, 9.0 * u)),
					DANGER if slice == &"num_box" else (PLAYER if slice == &"num_box_zero" else HAIR), 1.0)
		&"kill_plate", &"corner_plate", &"toast_body", &"hand_bay":
			panel(ci, r, 12.0 * u, CARD, slice == &"corner_plate", false, INK, u)
		&"session":   # a lit card: the ink rule of the focused card
			panel(ci, r.grow(-4.0 * u), 14.0 * u, CARD, true, false, INK, u)
		&"toast_head":
			panel(ci, r, 10.0 * u, CARD, true, false, PLAYER, u)
		&"toast_hot":
			panel(ci, r, 10.0 * u, CARD, true, false, GOLD, u)
		&"chip_mint":
			key_box(ci, r, false)
		&"cta", &"cta_live", &"cta_press":   # the call to act: a teal-ruled pill, fuller when live
			fill(ci, rrect_pts(r, minf(r.size.y * 0.5, 14.0 * u)), PLAYER_LIGHT if slice == &"cta" else Color("#9fd9d2"))
			stroke(ci, rrect_pts(r.grow(-0.5), minf(r.size.y * 0.5, 14.0 * u)), PLAYER, 1.5)
		&"cta_off":
			fill(ci, rrect_pts(r, minf(r.size.y * 0.5, 14.0 * u)), CARD)
			stroke(ci, rrect_pts(r.grow(-0.5), minf(r.size.y * 0.5, 14.0 * u)), INK, 1.0)
		&"rib_common", &"rib_rare", &"rib_epic", &"rib_fuse":
			var rc := {&"rib_common": INK_SOFT, &"rib_rare": GOLD, &"rib_epic": EPIC, &"rib_fuse": PLAYER}[slice] as Color
			fill(ci, rrect_pts(r, minf(r.size.y * 0.5, 8.0 * u)), a(rc, 0.12))
			stroke(ci, rrect_pts(r.grow(-0.5), minf(r.size.y * 0.5, 8.0 * u)), rc, 1.0)
		&"chat_avatar":
			panel(ci, r, r.size.y * 0.5, CARD, false, true, INK, u)
		_:
			panel(ci, r, 10.0 * u, CARD, false, false, INK, u)


## The adapter's view frame: an ink hairline 6 px off the view, and four crop marks.
static func view_frame(ci: CanvasItem, v: Rect2, u: float) -> void:
	var o := 6.0 * u
	stroke(ci, rrect_pts(v.grow(o + 0.5), 8.0 * u), INK, 1.0)
	var m := a(INK, 0.55)
	for q: Array in [[v.position + Vector2(-o, -o), -1, -1], [Vector2(v.end.x + o, v.position.y - o), 1, -1],
			[Vector2(v.position.x - o, v.end.y + o), -1, 1], [v.end + Vector2(o, o), 1, 1]]:
		var p: Vector2 = q[0]
		var sx := float(q[1])
		var sy := float(q[2])
		ci.draw_line(p + Vector2(sx * 4.0 * u, 0), p + Vector2(sx * 13.0 * u, 0), m, 1.0, true)
		ci.draw_line(p + Vector2(0, sy * 4.0 * u), p + Vector2(0, sy * 13.0 * u), m, 1.0, true)


## Ornaments of the Pixel kit on paper; false when the ornament is not drawn in Minimal (rivets,
## screws, the grain, the glare: paper has none), true when drawn here.
static func orn(ci: CanvasItem, orn_name: StringName, at: Vector2, size: Vector2, px: float) -> bool:
	var c := at + size * 0.5
	var u := px / 3.0
	match orn_name:
		&"skull":
			skull(ci, c, size.x / 18.0, INK)
		&"rec_dot":
			ci.draw_circle(c, size.x * 0.32, DANGER, true, -1.0, true)
		&"rec_off":
			ring(ci, c, size.x * 0.32, a(INK, 0.35), 1.0)
		&"bracket_tl", &"bracket_tr", &"bracket_bl", &"bracket_br", &"bs_corner":
			var sx := -1.0 if orn_name in [&"bracket_tl", &"bracket_bl", &"bs_corner"] else 1.0
			var sy := -1.0 if orn_name in [&"bracket_tl", &"bracket_tr", &"bs_corner"] else 1.0
			var p := c + Vector2(sx, sy) * size * 0.4
			ci.draw_line(p, p - Vector2(sx * size.x * 0.6, 0), a(INK, 0.55), 1.0, true)
			ci.draw_line(p, p - Vector2(0, sy * size.y * 0.6), a(INK, 0.55), 1.0, true)
		&"pip_on", &"pip_max":
			pip(ci, c, size.x * 0.3, true)
		&"pip_next":
			pip(ci, c, size.x * 0.3, true, DANGER)
		&"pip_off":
			pip(ci, c, size.x * 0.3, false)
		&"seg_on":
			fill(ci, rrect_pts(Rect2(at, size).grow(-0.5 * u), 1.5 * u), GOLD)
		&"seg_next":
			fill(ci, rrect_pts(Rect2(at, size).grow(-0.5 * u), 1.5 * u), DANGER)
		&"seg_off":
			stroke(ci, rrect_pts(Rect2(at, size).grow(-0.5 * u), 1.5 * u), a(INK, 0.25), 1.0)
		&"gem_common", &"gem_rare", &"gem_epic", &"gem_fuse":
			var gc := {&"gem_common": INK_SOFT, &"gem_rare": GOLD, &"gem_epic": EPIC, &"gem_fuse": PLAYER}[orn_name] as Color
			ci.draw_circle(c, size.x * 0.22, gc, true, -1.0, true)
		&"star", &"star_s":
			star(ci, c, size.x * 0.45, PLAYER)
		&"crown", &"crown_s":
			var w := size.x * 0.5
			var hh := size.y * 0.5
			shape(ci, PackedVector2Array([c + Vector2(-w, hh), c + Vector2(-w, -hh * 0.6), c + Vector2(-w * 0.5, 0),
					c + Vector2(0, -hh), c + Vector2(w * 0.5, 0), c + Vector2(w, -hh * 0.6), c + Vector2(w, hh)]), GOLD, INK, 1.2)
		&"bolt", &"bolt_l", &"bolt_s":
			var b := size * 0.5
			shape(ci, PackedVector2Array([c + Vector2(b.x * 0.35, -b.y), c + Vector2(-b.x * 0.5, b.y * 0.1),
					c + Vector2(0, b.y * 0.1), c + Vector2(-b.x * 0.35, b.y), c + Vector2(b.x * 0.5, -b.y * 0.1),
					c + Vector2(0, -b.y * 0.1)]), GOLD, INK, 1.2)
		&"keycap", &"keycap_lit":
			key_box(ci, Rect2(at, size), orn_name == &"keycap_lit")
		&"rank_chip", &"rank_chip2":
			fill(ci, rrect_pts(Rect2(at, size), minf(size.x, size.y) * 0.5), INK)
		&"active_arrow":
			fill(ci, PackedVector2Array([c + Vector2(0, -size.y * 0.5), c + Vector2(size.x * 0.5, size.y * 0.5),
					c + Vector2(-size.x * 0.5, size.y * 0.5)]), PLAYER)
		&"send_arrow":
			stroke(ci, PackedVector2Array([c + Vector2(-size.x * 0.4, 0), c + Vector2(size.x * 0.4, 0)]), PAPER_WHITE, 1.5, false)
			stroke(ci, PackedVector2Array([c + Vector2(0, -size.y * 0.4), c + Vector2(size.x * 0.4, 0), c + Vector2(0, size.y * 0.4)]),
					PAPER_WHITE, 1.5, false)
		&"spark":
			for i in 4:
				var t := i * PI / 2.0 + PI / 4.0
				ci.draw_line(c + Vector2(cos(t), sin(t)) * size.x * 0.15, c + Vector2(cos(t), sin(t)) * size.x * 0.5, a(PLAYER, 0.8), 1.5, true)
		&"tape":
			fill(ci, rrect_pts(Rect2(at, size), 2.0 * u), a(CHEEK, 0.55))
		&"host_floor":
			fill(ci, ellipse_pts(c + Vector2(0, size.y * 0.3), size.x * 0.4, size.y * 0.4), a(SHADOW, 0.12))
		&"gauge_fill", &"gauge_fill_sv":
			ci.draw_rect(Rect2(at, size), DANGER if orn_name == &"gauge_fill" else WARM)
		&"build_fill":
			ci.draw_rect(Rect2(at, size), PLAYER)
		&"bub_tail_l":
			fill(ci, PackedVector2Array([at + Vector2(size.x, size.y * 0.15), at + Vector2(0, size.y * 0.5),
					at + Vector2(size.x, size.y * 0.85)]), PAPER_WHITE)
			stroke(ci, PackedVector2Array([at + Vector2(size.x, size.y * 0.15), at + Vector2(0, size.y * 0.5),
					at + Vector2(size.x, size.y * 0.85)]), HAIR, 1.0, false)
		&"bub_tail_r":   # M64.10: the SIDE layout's bubble points right, at the camera
			fill(ci, PackedVector2Array([at + Vector2(0, size.y * 0.15), at + Vector2(size.x, size.y * 0.5),
					at + Vector2(0, size.y * 0.85)]), PAPER_WHITE)
			stroke(ci, PackedVector2Array([at + Vector2(0, size.y * 0.15), at + Vector2(size.x, size.y * 0.5),
					at + Vector2(0, size.y * 0.85)]), HAIR, 1.0, false)
		&"bub_tail_d", &"bub_tail_u":   # M64.11: BOTTOM / TOP: toward the camera under / over the bubble
			var down := orn_name == &"bub_tail_d"
			var y0 := 0.0 if down else size.y
			var pts := PackedVector2Array([at + Vector2(size.x * 0.15, y0), at + Vector2(0, size.y - y0), at + Vector2(size.x * 0.9, y0)])
			fill(ci, pts, PAPER_WHITE)
			stroke(ci, PackedVector2Array([pts[0], pts[1], pts[2]]), HAIR, 1.0, false)
		&"tail_ai", &"tail_you", &"dv_rule", &"pc_tab", &"marq_cap_l", &"marq_cap_r", &"marq_chev_r", &"marq_chev_l", \
				&"rivet", &"screw", &"screw_s", &"cab_grain", &"scr_glare", &"crt_scan", &"vignette":
			return true   # none on paper
		_:
			return false
	return true


## The desk behind the cabinet (the adapter's frame): a dot every 24 design px on the desk tone.
static var _desk := {}


static func desk(px: float) -> ImageTexture:
	if dark():
		return SplatArt.desk(px)   # M67: the void with a faint dot
	var p := maxi(1, roundi(px * 8.0))   # 24 design px = 8 art px
	if _desk.has(p):
		return _desk[p]
	var img := Image.create(p, p, false, Image.FORMAT_RGBA8)
	img.fill(DESK)
	img.set_pixel(p - 1, p - 1, DESK.lerp(INK, 0.07))
	var tex := ImageTexture.create_from_image(img)
	_desk[p] = tex
	return tex
