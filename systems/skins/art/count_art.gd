class_name CountArt
extends RefCounted
## M65a (PLAN 0.13, decision 1): THE COUNT, drawn in code in every look, from the approved mockup
## (.check/mockups/v10_2/boss_c2.html, skullParts). One skull made of parts (cranium and cheeks, jaw,
## horns, arms, eyes, cracks, a crown of digits, what it ate) so the morph can grow each part and the
## fake death can throw them apart. Each look draws the same shapes its own way:
##   pixel    fat pixels on a grid (rows of blocks, an ink outline one pixel wide)
##   minimal  smooth vector shapes with one ink rule
##   splat    clusters of soft gaussian splats with crisp pins for the eyes
##   off      FLAT: plain shapes, no outline, today's flat colours
## Presentation only: no RNG, no clock of its own (the caller passes `t`), no Tuning, no rules.

const PIXEL := &"pixel"
const MINIMAL := &"minimal"
const SPLAT := &"splat"
const OFF := &"off"

## The parts a caller may draw alone (the fake death's pieces).
const PARTS: Array[StringName] = [&"horn_l", &"horn_r", &"arm_l", &"arm_r", &"jaw", &"head", &"crown"]

const CRACKS := [[Vector2(-0.34, -0.9), Vector2(-0.22, -0.74), Vector2(-0.36, -0.6), Vector2(-0.26, -0.48)],
		[Vector2(0.5, -0.78), Vector2(0.38, -0.64), Vector2(0.52, -0.52)],
		[Vector2(-0.62, -0.5), Vector2(-0.48, -0.4), Vector2(-0.6, -0.28)]]

const COLORS := {
	PIXEL: {"bone": Color("#f3e2b8"), "lo": Color("#c9a878"), "ink": Color("#1e1424"), "eye": Color("#ff5c7a"),
			"gold": Color("#ffd84a"), "gold_lo": Color("#c98a1e"), "xp": Color("#6cf0c2"), "paper": Color("#f3e2b8"),
			"suit": Color("#6a5290"), "panel": Color("#241a30"), "text": Color("#ece8ff"), "mint": Color("#6cf0c2"),
			"round": Color("#ff9a3c"), "void": Color("#07060a"), "frame": Color("#4e3866"), "white": Color("#ffffff")},
	MINIMAL: {"bone": Color("#f6f3ec"), "lo": Color("#d9d3c8"), "ink": Color("#1f2127"), "eye": Color("#e0475b"),
			"gold": Color("#c9971c"), "gold_lo": Color("#a67a12"), "xp": Color("#1fa968"), "paper": Color("#faf8f4"),
			"suit": Color("#7a4fd0"), "panel": Color("#ffffff"), "text": Color("#1f2127"), "mint": Color("#1fa968"),
			"round": Color("#cf4128"), "void": Color("#ffffff"), "frame": Color("#a79e90"), "white": Color("#ffffff")},
	SPLAT: {"bone": Color("#eef4ff"), "lo": Color("#a9d8ff"), "ink": Color("#03040a"), "eye": Color("#ff4f7a"),
			"gold": Color("#ffe08a"), "gold_lo": Color("#c89a3a"), "xp": Color("#9cff8a"), "paper": Color("#c3cbe6"),
			"suit": Color("#c98cff"), "panel": Color("#080b18"), "text": Color("#eef4ff"), "mint": Color("#8ef6ff"),
			"round": Color("#ff9a5a"), "void": Color("#05060c"), "frame": Color("#252c4a"), "white": Color("#e8feff")},
	OFF: {"bone": Color(0.9, 0.9, 0.93), "lo": Color(0.68, 0.69, 0.74), "ink": Color(0.09, 0.1, 0.13), "eye": Color(1.0, 0.15, 0.1),
			"gold": Color(1.0, 0.85, 0.35), "gold_lo": Color(0.8, 0.62, 0.2), "xp": Color(0.45, 0.95, 1.0), "paper": Color(0.92, 0.94, 0.97),
			"suit": Color(0.24, 0.45, 0.95), "panel": Color(0.1, 0.11, 0.16), "text": Color(1, 1, 1), "mint": Color(0.55, 1.0, 0.65),
			"round": Color(1.0, 0.55, 0.2), "void": Color(0, 0, 0), "frame": Color(0.42, 0.45, 0.52), "white": Color(1, 1, 1)},
}


static func look_of(name: StringName) -> StringName:
	return name if COLORS.has(name) else OFF


static func col(look: StringName, role: String) -> Color:
	return (COLORS[look_of(look)] as Dictionary).get(role, Color.MAGENTA)


## The grid unit of a Pixel skull of radius R.
static func unit(look: StringName, R: float) -> float:
	return maxf(3.0, roundf(R / 14.0)) if look == PIXEL else 1.0


static func _snap(v: float, u: float) -> float:
	return roundf(v / u) * u


# --- Shapes: {k: oval / box / seg, ...}, drawn twice (the ink pass grown, then the fill) ---------

static func _oval(c: Vector2, rx: float, ry: float) -> Dictionary:
	return {"k": "oval", "c": c, "rx": rx, "ry": ry}


static func _box(r: Rect2) -> Dictionary:
	return {"k": "box", "r": r}


static func _seg(a: Vector2, b: Vector2, th: float) -> Dictionary:
	return {"k": "seg", "a": a, "b": b, "th": th}


static func _shape(ci: CanvasItem, s: Dictionary, grow: float, c: Color, u: float, look: StringName) -> void:
	match String(s.k):
		"oval":
			var rx: float = float(s.rx) + grow
			var ry: float = float(s.ry) + grow
			var o: Vector2 = s.c
			if look == PIXEL:
				var y := -ry
				while y < ry:
					var k := (y + u * 0.5) / ry
					var hw := _snap(sqrt(maxf(0.0, 1.0 - k * k)) * rx, u)
					if hw > 0.0:
						ci.draw_rect(Rect2(_snap(o.x - hw, u), _snap(o.y + y, u), 2.0 * hw, u), c)
					y += u
			elif look == SPLAT:
				SplatArt.splat(ci, c, o, maxf(rx, ry) * 1.25, 0.5 * c.a)
				for i in 10:
					var a := TAU * i / 10.0
					SplatArt.splat(ci, c, o + Vector2(cos(a) * rx, sin(a) * ry) * 0.62, maxf(rx, ry) * 0.5, 0.55 * c.a)
				SplatArt.splat(ci, c, o, maxf(rx, ry) * 0.8, 0.8 * c.a)
			else:
				ci.draw_colored_polygon(MinimalArt.ellipse_pts(o, rx, ry), c)
		"box":
			var r: Rect2 = (s.r as Rect2).grow(grow)
			if look == PIXEL:
				ci.draw_rect(Rect2(_snap(r.position.x, u), _snap(r.position.y, u), maxf(u, _snap(r.size.x, u)), maxf(u, _snap(r.size.y, u))), c)
			elif look == SPLAT:
				var n := maxi(2, ceili(r.size.x / maxf(8.0, r.size.y)))
				for i in n:
					SplatArt.splat(ci, c, Vector2(r.position.x + r.size.x * (i + 0.5) / n, r.get_center().y), r.size.y * 0.95, 0.7 * c.a)
			else:
				ci.draw_colored_polygon(MinimalArt.rrect_pts(r, minf(r.size.x, r.size.y) * 0.3), c)
		"seg":
			var th: float = float(s.th) + 2.0 * grow
			var p0: Vector2 = s.a
			var p1: Vector2 = s.b
			if look == PIXEL:
				var n := maxi(2, ceili(p0.distance_to(p1) / u))
				var w := maxf(u, _snap(th, u))
				for i in n + 1:
					var p := p0.lerp(p1, float(i) / n)
					ci.draw_rect(Rect2(_snap(p.x - th * 0.5, u), _snap(p.y - th * 0.5, u), w, w), c)
			elif look == SPLAT:
				SplatArt.seg(ci, c, p0, p1, th * 2.2, 0.75 * c.a)
			else:
				ci.draw_line(p0, p1, c, th, true)
				ci.draw_circle(p0, th * 0.5, c)
				ci.draw_circle(p1, th * 0.5, c)


static func _sil(ci: CanvasItem, shapes: Array, fill: Color, ink: Color, lw: float, u: float, look: StringName) -> void:
	if look != OFF and look != SPLAT:
		for s: Dictionary in shapes:
			_shape(ci, s, lw, ink, u, look)
	for s: Dictionary in shapes:
		_shape(ci, s, 0.0, fill, u, look)


## A horn: three segments that thin out, curling up and out. `l` 1 = full, 1.6 = the second morph's.
static func _horn(at: Vector2, R: float, dir: float, l: float) -> Array:
	var p0 := at + Vector2(dir * R * 0.5, -R * 0.62)
	var p1 := p0 + Vector2(dir * R * 0.3 * l, -R * 0.32 * l)
	var p2 := p1 + Vector2(dir * R * 0.32 * l, -R * 0.22 * l)
	var p3 := p2 + Vector2(dir * R * 0.12 * l, -R * 0.24 * l)
	return [_seg(p0, p1, R * 0.3), _seg(p1, p2, R * 0.21), _seg(p2, p3, R * 0.12)]


## An arm: two bones and three finger bones. `a` 0..1 grown, `up` 0..1 raised (the slam), `wob` px.
static func _arm(at: Vector2, R: float, dir: float, a: float, up: float, wob: float) -> Array:
	var s := at + Vector2(dir * R * 0.78, R * 0.32)
	var reach := R * (0.4 + 0.75 * a)
	var h := Vector2(s.x + dir * reach, s.y + R * (0.45 - up * 1.35) + wob)
	var e := Vector2((s.x + h.x) * 0.5 + dir * R * 0.12, maxf(s.y, h.y) + R * 0.22 * a)
	var out: Array = [_seg(s, e, R * 0.15), _seg(e, h, R * 0.12)]
	for f: float in [-1.0, 0.0, 1.0]:
		var ang: float = (-PI * 0.5 if up > 0.5 else PI * 0.5) + f * 0.5 + (0.15 if dir < 0.0 else -0.15) * (-1.0 if up > 0.5 else 1.0)
		out.append(_seg(h, h + Vector2(cos(ang), sin(ang)) * R * 0.2, R * 0.07))
	return out


## The skull. `s`: R (radius px), jaw, horns, arms, up, cracks, eyes, crown (each 0..1; horns up to
## 1.6), eaten (&"" / arsenal / auto / survival), open (bool), flash (bool), num (text, "" none),
## chomp (0..1), wob (px), spin (rad: the cylinder in its eye). `only`: one of PARTS (&"": all).
static func draw_skull(ci: CanvasItem, at: Vector2, s: Dictionary, look_name: StringName, only: StringName = &"") -> void:
	var look := look_of(look_name)
	var R := float(s.get("R", 60.0))
	if R < 2.0:
		return
	var u := unit(look, R)
	var lw := u if look == PIXEL else maxf(1.6, R / 26.0)
	var bone := col(look, "white") if bool(s.get("flash", false)) else col(look, "bone")
	var ink := col(look, "ink")
	var jaw := float(s.get("jaw", 0.0))
	var horns := float(s.get("horns", 0.0))
	var arms := float(s.get("arms", 0.0))
	var open := bool(s.get("open", false))
	var drop := R * (0.05 + 0.1 * jaw + (0.2 if open else 0.0) + float(s.get("chomp", 0.0)) * 0.16)
	var x := at.x
	var y := at.y
	# Horns and arms (behind).
	if horns > 0.0:
		if only == &"" or only == &"horn_l":
			_sil(ci, _horn(at, R, -1.0, horns), bone, ink, lw, u, look)
		if only == &"" or only == &"horn_r":
			_sil(ci, _horn(at, R, 1.0, horns), bone, ink, lw, u, look)
	if arms > 0.0:
		var up := float(s.get("up", 0.0))
		var wob := float(s.get("wob", 0.0))
		if only == &"" or only == &"arm_l":
			_sil(ci, _arm(at, R, -1.0, arms, up, wob), bone, ink, lw, u, look)
		if only == &"" or only == &"arm_r":
			_sil(ci, _arm(at, R, 1.0, arms, up, -wob), bone, ink, lw, u, look)
	# The jaw (behind the cheeks) and the mouth gap.
	if jaw > 0.0 and (only == &"" or only == &"jaw"):
		var jw := R * 1.04 * (0.5 + 0.5 * jaw)
		var jy := y + R * 0.56 + drop
		if only == &"":
			ci.draw_rect(Rect2(x - R * 0.48, y + R * 0.5, R * 0.96, drop + R * 0.1), ink)
		_sil(ci, [_box(Rect2(x - jw * 0.5, jy, jw, R * 0.3))], bone, ink, lw, u, look)
		for i in range(-2, 3):
			ci.draw_rect(Rect2(_snap(x + i * R * 0.19 - lw * 0.5, u), jy, maxf(2.0, lw), R * 0.14), ink)
		if s.get("eaten", &"") == &"auto":   # the XP bar, worn as a collar
			var by := jy + R * 0.38
			var bw := R * 1.5
			ci.draw_rect(Rect2(x - bw * 0.5 - 3.0, by - 3.0, bw + 6.0, R * 0.16 + 6.0), ink)
			ci.draw_rect(Rect2(x - bw * 0.5, by, bw * 0.6, R * 0.16), col(look, "xp"))
			for i in range(1, 10):
				ci.draw_rect(Rect2(x - bw * 0.5 + i * bw / 10.0 - 1.0, by, 2.0, R * 0.16), ink)
	if only != &"" and only != &"head" and only != &"crown":
		return
	if only == &"" or only == &"head":
		# Cranium and cheeks.
		_sil(ci, [_oval(Vector2(x, y - R * 0.12), R, R * 0.86), _box(Rect2(x - R * 0.62, y + R * 0.2, R * 1.24, R * 0.42))],
				bone, ink, lw, u, look)
		if not bool(s.get("flash", false)) and look != SPLAT:
			ci.draw_rect(Rect2(_snap(x + R * 0.5, u), _snap(y + R * 0.22, u), maxf(u, _snap(R * 0.1, u)), _snap(R * 0.38, u)),
					Color(col(look, "lo"), 0.7))
		# Sockets and eyes.
		var eyes := float(s.get("eyes", 0.0))
		for dir: float in [-1.0, 1.0]:
			var e := Vector2(x + dir * R * 0.38, y - R * 0.04)
			_shape(ci, _oval(e, R * 0.25, R * 0.27), 0.0, ink, u, PIXEL if look == PIXEL else MINIMAL)
			if s.get("eaten", &"") == &"survival" and dir > 0.0:   # the cylinder sits in its right eye
				for k in 6:
					var a := TAU * k / 6.0 + float(s.get("spin", 0.0))
					ci.draw_circle(e + Vector2(cos(a), sin(a)) * R * 0.14, R * 0.05, col(look, "gold"))
				continue
			if eyes > 0.0:
				var er := R * 0.09 * eyes * (0.6 if open else 1.0)
				var ec := col(look, "gold") if open else col(look, "eye")
				if look == PIXEL:
					ci.draw_rect(Rect2(_snap(e.x - er, u), _snap(e.y - er, u), maxf(u, _snap(er * 2.0, u)), maxf(u, _snap(er * 2.0, u))), ec)
				else:
					if look == SPLAT:
						SplatArt.splat(ci, ec, e, er * 3.0, 0.7)
					ci.draw_circle(e, er, ec)
		# Nose and upper teeth.
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - R * 0.09, y + R * 0.3), Vector2(x + R * 0.09, y + R * 0.3),
				Vector2(x, y + R * 0.18)]), ink)
		for i in range(-2, 3):
			ci.draw_rect(Rect2(_snap(x + i * R * 0.19 - lw * 0.5, u), y + R * 0.44, maxf(2.0, lw), R * 0.18), ink)
		# Cracks.
		var cracks := float(s.get("cracks", 0.0))
		if cracks > 0.0:
			for j in CRACKS.size():
				var pl: Array = CRACKS[j]
				var lim := clampf(cracks * 3.0 - j, 0.0, 1.0)
				for q in pl.size() - 1:
					var f := clampf(lim * (pl.size() - 1) - q, 0.0, 1.0)
					if f <= 0.0:
						break
					var a0: Vector2 = pl[q]
					var a1: Vector2 = pl[q + 1]
					_shape(ci, _seg(at + a0 * R, at + a0.lerp(a1, f) * R, maxf(2.0, lw * 0.9)), 0.0, ink, u,
							PIXEL if look == PIXEL else MINIMAL)
		# What it ate: two of your cards stuck in its teeth.
		if s.get("eaten", &"") == &"arsenal":
			for cd: Array in [[-0.3, -0.35], [0.28, 0.3]]:
				var cw := R * 0.26
				var ch := R * 0.36
				ci.draw_set_transform(Vector2(x + float(cd[0]) * R, y + R * 0.62 + drop * 0.5), float(cd[1]), Vector2.ONE)
				ci.draw_rect(Rect2(-cw * 0.5 - 2.0, -ch * 0.5 - 2.0, cw + 4.0, ch + 4.0), ink)
				ci.draw_rect(Rect2(-cw * 0.5, -ch * 0.5, cw, ch), col(look, "paper"))
				ci.draw_rect(Rect2(-cw * 0.22, -ch * 0.22, cw * 0.44, ch * 0.44), col(look, "suit"))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# A crown of digits (the second morph).
	var crown := float(s.get("crown", 0.0))
	if crown > 0.0 and (only == &"" or only == &"crown"):
		var n := 5
		var cw := R * 0.2
		var ch := R * 0.26 * crown
		var font := UiTheme.pixel_font(true)
		for i in n:
			var bx := x - (n * cw + (n - 1) * R * 0.04) * 0.5 + i * (cw + R * 0.04)
			var by := y - R * 0.98 - ch + (-R * 0.06 * crown if i == 2 else 0.0)
			_sil(ci, [_box(Rect2(bx, by, cw, ch))], col(look, "gold"), ink, lw, u, PIXEL if look == PIXEL else MINIMAL)
			if crown > 0.7 and R > 40.0:
				var fs := maxi(9, int(R * 0.15))
				ci.draw_string(font, Vector2(bx, by + ch * 0.8), "10010"[i], HORIZONTAL_ALIGNMENT_CENTER, cw, fs, ink)
	if only != &"" and only != &"head":
		return
	# Its HP, read as the kill number, on its forehead.
	var num := String(s.get("num", ""))
	if num != "" and R >= 24.0:
		number(ci, Vector2(x, y - R * 0.3), num, maxi(14, roundi(R * 0.5)), col(look, "gold") if open else col(look, "eye"), ink)
	if open and only == &"":
		var gold := col(look, "gold")
		var segs := 14
		for i in segs:   # a dashed ring: it is open
			var a0 := TAU * i / segs
			ci.draw_arc(at, R * 1.22, a0, a0 + TAU / segs * 0.6, 6, gold, 4.0 if look == PIXEL else 3.0)
		number(ci, Vector2(x + R * 1.15, y - R * 0.86), "x3", 22, gold, ink)


## A number centred on `at` (its baseline), with an ink drop.
static func number(ci: CanvasItem, at: Vector2, text: String, size: int, c: Color, ink: Color) -> void:
	var font := UiTheme.pixel_font(true)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var p := Vector2(at.x - w * 0.5, at.y)
	ci.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, maxi(3, size / 6), ink)
	ci.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, c)


## Left-aligned text at `at` (its baseline).
static func text(ci: CanvasItem, at: Vector2, s: String, size: int, c: Color, bold := false) -> void:
	ci.draw_string(UiTheme.pixel_font(bold), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, c)


static func text_w(s: String, size: int, bold := false) -> float:
	return UiTheme.pixel_font(bold).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x


## A panel in the look's kit (the battle frame's boxes, the patch slip).
static func panel(ci: CanvasItem, r: Rect2, look_name: StringName) -> void:
	var look := look_of(look_name)
	if look == SPLAT:
		SplatArt.panel(ci, r, 9.0)
	elif look == PIXEL:
		ci.draw_rect(r.grow(3.0), col(look, "ink"))
		ci.draw_rect(r, col(look, "panel"))
		ci.draw_rect(r.grow(-3.0), col(look, "frame"), false, 2.0)
	elif look == MINIMAL:
		ci.draw_colored_polygon(MinimalArt.rrect_pts(r.grow(1.5), 10.0), col(look, "ink"))
		ci.draw_colored_polygon(MinimalArt.rrect_pts(r, 9.0), col(look, "panel"))
	else:
		ci.draw_rect(r, col(look, "panel"))
		ci.draw_rect(r, col(look, "frame"), false, 2.0)


## A plain bar: `k` 0..1 filled with role `fill`.
static func meter(ci: CanvasItem, r: Rect2, k: float, fill: String, look_name: StringName) -> void:
	var look := look_of(look_name)
	ci.draw_rect(r, col(look, "ink") if look != MINIMAL else Color(col(look, "ink"), 0.15))
	ci.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2((r.size.x - 4.0) * clampf(k, 0.0, 1.0), r.size.y - 4.0)), col(look, fill))


## The glitching BUG inside (the turns' last form; drawn here so every look has it). `k` 0..1 open.
static func draw_bug(ci: CanvasItem, at: Vector2, R: float, k: float, step: int, look_name: StringName) -> void:
	var look := look_of(look_name)
	var cut := at.y - R * 0.3
	var g := Rect2(at.x - R * 0.62, cut - R * 0.5 * k, R * 1.24, R * 0.5 * k + 2.0)
	ci.draw_rect(g, col(look, "ink"))
	var cols: Array[Color] = [col(look, "eye"), col(look, "suit"), col(look, "xp"), col(look, "gold")]
	for i in 14:
		var r1 := absf(sin(i * 12.9898 + step * 3.1))
		var r2 := absf(sin(i * 78.233 + step * 1.7))
		ci.draw_rect(Rect2(g.position.x + r1 * (g.size.x - 14.0), g.position.y + r2 * maxf(1.0, g.size.y - 8.0), 10.0 + r2 * 18.0, 5.0), cols[i % 4])
	if k > 0.5:
		number(ci, Vector2(at.x, cut - R * 0.12), "BUG", maxi(12, int(R * 0.26)), col(look, "eye"), col(look, "ink"))


## The boss bar (its HP a second time, decision 8): a panel with its name, the bar and the 70% mark.
static func draw_bar(ci: CanvasItem, r: Rect2, label: String, k: float, mark: float, look_name: StringName) -> void:
	var look := look_of(look_name)
	var ink := col(look, "ink")
	var panel := col(look, "panel")
	if look == SPLAT:
		SplatArt.panel(ci, r, 9.0)
	elif look == PIXEL:
		ci.draw_rect(r.grow(3.0), ink)
		ci.draw_rect(r, panel)
	elif look == MINIMAL:
		ci.draw_colored_polygon(MinimalArt.rrect_pts(r.grow(1.5), 10.0), ink)
		ci.draw_colored_polygon(MinimalArt.rrect_pts(r, 9.0), panel)
	else:
		ci.draw_rect(r, Color(panel, 0.9))
	var font := UiTheme.pixel_font(true)
	var fs := 24
	ci.draw_string(font, Vector2(r.position.x + 14.0, r.position.y + r.size.y * 0.5 + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col(look, "eye"))
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	var b := Rect2(r.position.x + lw + 28.0, r.position.y + r.size.y * 0.5 - 11.0, r.size.x - lw - 44.0, 22.0)
	ci.draw_rect(b, ink if look != MINIMAL else Color(ink, 0.15))
	ci.draw_rect(Rect2(b.position + Vector2(2, 2), Vector2((b.size.x - 4.0) * clampf(k, 0.0, 1.0), b.size.y - 4.0)), col(look, "eye"))
	if mark > 0.0:
		ci.draw_rect(Rect2(b.position.x + b.size.x * mark - 1.0, b.position.y - 3.0, 3.0, b.size.y + 6.0), col(look, "gold") if look != MINIMAL else ink)


## A FLAT desktop window over `r` (the windows close in instead of the frame, decision 9).
static func draw_window(ci: CanvasItem, r: Rect2, title: String) -> void:
	if r.size.x <= 2.0 or r.size.y <= 2.0:
		return
	ci.draw_rect(r, Color(0.847, 0.847, 0.847))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, minf(22.0, r.size.y))), Color(0.227, 0.431, 0.647))
	ci.draw_rect(r.grow(-1.0), Color(0.333, 0.333, 0.333), false, 2.0)
	if r.size.x > 200.0:
		var font := UiTheme.font()
		ci.draw_string(font, Vector2(r.position.x, r.position.y + 16.0), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1))
	for i in 3:   # the three buttons
		ci.draw_rect(Rect2(r.end.x - 18.0 - i * 16.0, r.position.y + 6.0, 10.0, 10.0), Color(0.847, 0.847, 0.847))


## The frame's own band over a closed-in strip `r` (the cabinet looks): the look's frame colour, an
## ink edge on the arena's side and a warm warning tint.
static func draw_frame_strip(ci: CanvasItem, r: Rect2, look_name: StringName) -> void:
	var look := look_of(look_name)
	ci.draw_rect(r, Color(col(look, "frame"), 0.55))
	ci.draw_rect(r, Color(col(look, "eye"), 0.16))
	ci.draw_rect(r, col(look, "ink"), false, 3.0)
