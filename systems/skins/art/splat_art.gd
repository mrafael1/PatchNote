class_name SplatArt
extends RefCounted
## M67: the Splat look's kit (PLAN 0.10 A1, 1.7's third look), ported from the owner-approved
## mockup (.check/mockups/looks_v10/splat_v2.html: the kit part_splat.js and its v2 adapter
## splat_v2_adapter.js). "A 3D scan rebuilt live": a blue-black void, bodies made of soft gaussian
## splats with crisp pins at their core, a thin-film (iridescent) sheen that moves with the camera
## (the cool half for you, the warm half for them), dark glass panels with a foil hairline.
##
## This file holds the palette, the one gaussian sprite every splat is drawn with (made in code:
## no image file), the film spectrum, the splat and the stretched splat (a line), the glass panel
## and the UI kit pieces Minimal's vector kit asks for while Splat dresses the cabinet (MinimalArt
## swaps its palette to SplatArt's and hands its panels, glyph glows and frame slices here). The
## world's bodies are SplatSkin's. Presentation only: no RNG (scatter comes from a hash), no clock
## of its own (a caller passes the time), no Tuning, no rules.

# --- The palette (the adapter's COL, SPEC and the colours it draws with) ------------------------
const BG := Color("#05060c")          ## the void, L ~ 0.02
const DESK := Color("#03040a")
const INK := Color("#eef4ff")         ## light type
const INK_SOFT := Color("#c3cbe6")
const MUTED := Color("#8f9bbd")
const MUTED_LIGHT := Color("#6b7699")
const ACCENT := Color("#8ef6ff")      ## yours (the cool half)
const ACCENT_DEEP := Color("#2a6aa8")
const ACCENT_GLASS := Color("#0f2c38")
const GOLD := Color("#ffe08a")
const GOLD_DEEP := Color("#c89a3a")
const WARM := Color("#ff9a5a")
const DANGER := Color("#ff4f7a")
const EPIC := Color("#c98cff")
const COOL := Color("#a9d8ff")
const GREEN := Color("#9cff8a")
const HOLO_GREEN := Color("#5fe0b0")  ## the host's hologram
const EDGE := Color("#7f8bb8")
const GLASS := Color("#080b18")       ## a panel's fill (0.88 alpha at the use)
const GLASS_HI := Color("#0b0f20")
const GLASS_TOP := Color("#121833")
const TRACK := Color("#252c4a")       ## an empty bar, an off pip
const PIN_DARK := Color("#03040a")    ## the eyes
const GLOW := Color("#6e8ce6")        ## a panel's soft glow
const LINE := Color(0.561, 0.608, 0.741, 0.3)   ## a hairline (rgba(143,155,189,0.3))
const WALL_SIDES: Array[Color] = [Color("#161c3c"), Color("#10152e"), Color("#0b0f22"), Color("#131936")]
const WALL_TOP := Color("#0b0e1e")
const FLOOR_DOT := Color(0.471, 0.549, 0.784, 0.12)
const FLOOR_MAJOR := Color(0.588, 0.667, 0.902, 0.3)
const HAZE: Array[Color] = [Color("#2a3a8a"), Color("#5a2a7a"), Color("#1a5a6a")]
const DUST: Array[Color] = [Color("#3a4a7a"), Color("#5a5aa0"), Color("#2a6a7a"), Color("#6a4a90")]
const SHOT_ENEMY := Color("#ff5a3c")
const SHOT_ENEMY_CORE := Color("#ffb04a")
const SHOT_ENEMY_HOT := Color("#ffe0b8")
const SHOT_ENEMY_TAIL := Color("#b8241e")
const SHOT_PINK := Color("#ff5fa8")
const SHOT_BLUE := Color("#6f8cff")
const BOOM := Color("#ffd38a")
const BOOM_RING := Color("#ffc48a")
const SNIPE := Color("#ff4f6a")
const LANCE := Color("#ff6fc8")
const PAD := Color("#071414")
const WHITE_HOT := Color("#e8feff")

## The thin film: one cyclic spectrum, quantised to HQ steps (the adapter's holo()).
const SPEC: Array[Color] = [Color("#6ff6ff"), Color("#7fb2ff"), Color("#a98cff"), Color("#e08cff"),
		Color("#ff8fc8"), Color("#ffb38a"), Color("#ffe48a"), Color("#b8ff9a")]
const HQ := 32

## The colours Minimal's vector kit takes while Splat dresses the UI (MinimalArt.use_kit): its
## paper becomes dark glass, its ink light type, its teal the cyan, its shadow a soft blue glow.
const KIT := {
	"BG": "#05060c", "BG_EDGE": "#0a0d1a", "INK": "#eef4ff", "INK_SOFT": "#c3cbe6",
	"MUTED": "#8f9bbd", "MUTED_LIGHT": "#6b7699", "WALL": "#0b0e1e", "WALL_SIDE": "#161c3c",
	"SHADOW": "#6e8ce6", "PLAYER": "#8ef6ff", "PLAYER_LIGHT": "#0f3440", "PSHOT": "#6ff6ff",
	"ESHOT": "#ff5a3c", "CARD": "#080b18f2", "SHEET": "#0a0d1a", "CHAT_SHEET": "#080b18",
	"PAPER_WHITE": "#0b0f20", "HAIR": "#8f9bbd4d", "GEM": "#9cff8a", "GOLD": "#ffe08a",
	"FUSE": "#ffd38a", "CHEEK": "#ff8fb4", "SWEAT": "#27c0e0", "DESK": "#03040a",
	"DANGER": "#ff4f7a", "WARM": "#ff9a5a", "EPIC": "#c98cff", "PULL": "#03040a",
	"SLEEVE": "#0b0f20", "SLEEVE_BACK": "#121833", "PLAT": "#bcd6ff",
	"GRID": "#788cc81f", "GRID_MAJOR": "#96aae64d",
}

const GS := 32   ## the gaussian sprite's size (px)

static var _holo: Array[Color] = []
static var _gauss: CanvasTexture
static var _gauss_img: Image
static var _stamps := {}
static var _boxes := {}
static var _desk := {}


# --- The film ----------------------------------------------------------------------------------

## A colour of the film at k (cyclic, 0..1 wraps).
static func holo(k: float) -> Color:
	if _holo.is_empty():
		for i in HQ:
			var f := float(i) / HQ * SPEC.size()
			var a := int(floor(f))
			_holo.append(SPEC[a % SPEC.size()].lerp(SPEC[(a + 1) % SPEC.size()], f - a))
	if is_nan(k) or is_inf(k):
		k = 0.0
	k = k - floorf(k)
	return _holo[int(floor(k * HQ)) % HQ]


## The warm half (enemies: violet-pink to gold), the cool half (you: green, cyan, blue), or all.
static func band(k: float, half: StringName) -> Color:
	if is_nan(k) or is_inf(k):
		k = 0.0
	k = k - floorf(k)
	if half == &"warm":
		return holo(0.45 + k * 0.4)
	if half == &"cool":
		return holo(-0.08 + k * 0.38)
	return holo(k)


## The UI's film phase at real time t (still under reduce flashing).
static func ui_phase(t: float) -> float:
	return 0.0 if SaveGame.reduce_flashing() else t * 0.04


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)


## A stable 0..1 hash of two integers (the scatter, the dust): no RNG.
static func h01(i: int, s: int) -> float:
	var x := ((i + 1) ^ (s * 668265263)) * 374761393
	x = (x ^ (x >> 13)) * 1274126177
	x = x ^ (x >> 16)
	return float(x & 0xffffff) / 16777216.0


# --- The gaussian sprite -----------------------------------------------------------------------

## The mockup's gaussian (a radial gradient: 1, .84 at .18, .55 at .36, .25 at .55, .07 at .75, 0),
## white, so a draw's modulate is its colour. One image, made in code.
static func gauss_image() -> Image:
	if _gauss_img == null:
		_gauss_img = gauss_stamp(GS, Color.WHITE)
	return _gauss_img


## The gaussian at `n` px across in colour `col` (alpha in the falloff).
static func gauss_stamp(n: int, col: Color) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var stops := [[0.0, 1.0], [0.18, 0.84], [0.36, 0.55], [0.55, 0.25], [0.75, 0.07], [1.0, 0.0]]
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var v := 0.0
			for i in range(1, stops.size()):
				if d <= float(stops[i][0]):
					var k := (d - float(stops[i - 1][0])) / (float(stops[i][0]) - float(stops[i - 1][0]))
					v = lerpf(float(stops[i - 1][1]), float(stops[i][1]), k)
					break
			img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * v))
	return img


## A cached tinted stamp for the bakes (`n` px across).
static func stamp(n: int, col: Color) -> Image:
	var key := "%d|%s" % [n, col.to_html()]
	if not _stamps.has(key):
		_stamps[key] = gauss_stamp(maxi(2, n), col)
	return _stamps[key]


static func gauss() -> Texture2D:
	if _gauss == null:
		_gauss = CanvasTexture.new()
		_gauss.diffuse_texture = ImageTexture.create_from_image(gauss_image())
		_gauss.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return _gauss


## One splat: the gaussian of radius r at `at`, colour col at alpha `al` (normal blending: on the
## dark ground it reads as the mockup's additive light).
static func splat(ci: CanvasItem, col: Color, at: Vector2, r: float, al: float) -> void:
	if al <= 0.004 or r <= 0.2:
		return
	SplatSkin.count += 1
	ci.draw_texture_rect(gauss(), Rect2(at.x - r, at.y - r, r * 2.0, r * 2.0), false, Color(col.r, col.g, col.b, minf(al, 1.0)))


## A stretched splat (the adapter's splatLine): the gaussian `len` long and `wid` wide along `ang`,
## centred at `at`.
static func sline(ci: CanvasItem, col: Color, at: Vector2, ang: float, length: float, wid: float, al: float) -> void:
	if al <= 0.004:
		return
	SplatSkin.count += 1
	var d := Vector2(cos(ang), sin(ang)) * length * 0.5
	var n := Vector2(-sin(ang), cos(ang)) * wid * 0.5
	var c := Color(col.r, col.g, col.b, minf(al, 1.0))
	ci.draw_primitive(PackedVector2Array([at - d - n, at + d - n, at + d + n, at - d + n]),
			PackedColorArray([c, c, c, c]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), gauss())


## A segment as a stretched splat from p0 to p1 (the glyphs' strokes).
static func seg(ci: CanvasItem, col: Color, p0: Vector2, p1: Vector2, wid: float, al: float) -> void:
	sline(ci, col, (p0 + p1) * 0.5, (p1 - p0).angle(), p0.distance_to(p1) + wid, wid, al)


## A ring of n film points (rx, ry radii), phase ph.
static func ring_pts(ci: CanvasItem, c: Vector2, rx: float, ry: float, n: int, al: float, ph: float, sz := 2.2) -> void:
	if al <= 0.01:
		return
	for i in n:
		var an := float(i) / n * TAU
		splat(ci, holo(ph + float(i) / n * 0.5), c + Vector2(cos(an) * rx, sin(an) * ry), sz, al)


# --- Glass and foil (the viewer's chrome) --------------------------------------------------------

## A polyline in the film's colours along its length (the foil hairline).
static func foil(ci: CanvasItem, pts: PackedVector2Array, al: float, ph: float, w := 1.0, closed := true) -> void:
	if pts.size() < 2 or al <= 0.0:
		return
	var p := pts
	if closed:
		p = pts.duplicate()
		p.append(pts[0])
	var cols := PackedColorArray()
	var n := p.size()
	for i in n:
		cols.append(a(holo(ph + float(i) / maxf(1.0, n - 1) * 0.75), al))
	ci.draw_polyline_colors(p, cols, w, true)


## A cached StyleBoxFlat for a glass body with its soft glow (Godot blurs the shadow).
static func glass_box(rad: float, fill: Color, glow: Color, glow_size: int) -> StyleBoxFlat:
	var key := "%d|%s|%s|%d" % [roundi(rad), fill.to_html(), glow.to_html(), glow_size]
	if _boxes.has(key):
		return _boxes[key]
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(roundi(rad))
	b.shadow_color = glow
	b.shadow_size = glow_size
	b.anti_aliasing = true
	b.corner_detail = 6
	_boxes[key] = b
	return b


## Dark glass with a foil hairline (the adapter's panel()): a soft blue glow, the glass, two corner
## dots; `focus` lights it (a cyan glow and a lit bottom edge); `edge` a fixed hairline colour
## instead of the foil (alpha 0: the foil).
static func panel(ci: CanvasItem, r: Rect2, rad := 9.0, fill := GLASS, focus := false, flat := false,
		edge := Color(0, 0, 0, 0), px := 1.0, ph := -1.0) -> void:
	if r.size.x < 2.0 or r.size.y < 2.0:
		return
	if ph < 0.0:
		ph = ui_phase(now())
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5 - 0.1)
	var fill_a := Color(fill, fill.a * 0.92)
	if flat:
		MinimalArt.fill(ci, MinimalArt.rrect_pts(r, rad), fill_a)
	else:
		var glow := a(ACCENT, 0.35) if focus else a(GLOW, 0.2)
		ci.draw_style_box(glass_box(rad, fill_a, glow, roundi((16.0 if focus else 10.0) * maxf(px, 1.0))), r)
	var hair := MinimalArt.rrect_pts(r.grow(-0.5), rad)
	if edge.a > 0.0:
		MinimalArt.stroke(ci, hair, a(edge, 0.7), maxf(1.0, px))
	else:
		foil(ci, hair, 0.5 if not focus else 0.85, ph + r.position.x * 0.0007, maxf(1.0, px))
	if r.size.x > 24.0 and r.size.y > 18.0:
		ci.draw_rect(Rect2(r.position + Vector2(6, 6), Vector2(2, 2)), a(Color("#dce8ff"), 0.55))
		ci.draw_rect(Rect2(Vector2(r.end.x - 8, r.position.y + 6), Vector2(2, 2)), a(Color("#dce8ff"), 0.55))
	if focus:
		var col := edge if edge.a > 0.0 else ACCENT
		sline(ci, col, Vector2(r.get_center().x, r.end.y - 1.0), 0.0, r.size.x * 0.95, 14.0, 0.5)
		ci.draw_rect(Rect2(r.position.x + 14.0, r.end.y - 2.0, maxf(0.0, r.size.x - 28.0), 2.0), col)


## The 9-slices whose Splat drawing is its own (the scan viewer's window, its toolbar, the view's
## frame, the hologram host); false: MinimalArt draws the slice (with the glass panel()).
static func nine(ci: CanvasItem, slice: StringName, r: Rect2, px: float) -> bool:
	var u := px / 3.0
	var ph := ui_phase(now())
	match slice:
		&"cab":   # the viewer app's window: dark glass, a foil hairline, a soft blue glow
			ci.draw_style_box(glass_box(14.0 * u, Color(GLASS, 1.0), a(Color("#7eaaff"), 0.25), roundi(28.0 * u)), r)
			foil(ci, MinimalArt.rrect_pts(r.grow(-0.5), 14.0 * u), 0.5, ph, 1.0)
		&"marq":   # the toolbar: a darker strip, the axis gizmo, the live splat count
			toolbar(ci, r, u, ph)
		&"scr":   # the view: a dark well, a hairline, foil crop marks and rulers
			view_frame(ci, r.grow(-5.0 * px), u, ph)
		&"host":   # the AI's camera: a hologram on a projector pad
			host(ci, r, u, ph)
		&"host_talk":
			foil(ci, MinimalArt.rrect_pts(r.grow(-1.0), 10.0 * u), 0.9, ph, 1.5)
		&"deck", &"chat_head", &"chat_log", &"build_bar", &"trim":
			if slice == &"deck":
				ci.draw_rect(Rect2(r.position.x, r.position.y - 7.0 * u, r.size.x, 1.0), a(MUTED, 0.25))
		&"cap_gold", &"plate_gold":   # the gold plate: gold-ruled glass (its type is light)
			var rg := minf(r.size.y * 0.5, 9.0 * u)
			MinimalArt.fill(ci, MinimalArt.rrect_pts(r, rg), Color(0.11, 0.09, 0.05, 0.92))
			MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), rg), a(GOLD, 0.85), 1.0)
		&"pill_lit", &"cta", &"cta_live", &"cta_press":   # the lit pill: the film itself, dark type on it
			var rad := minf(r.size.y * 0.5, 14.0 * u)
			ci.draw_style_box(glass_box(rad, Color(ACCENT, 0.0), a(ACCENT, 0.5), roundi(10.0 * u)), r)
			_film_fill(ci, MinimalArt.rrect_pts(r, rad), r, ph)
			MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), rad), a(ACCENT, 0.75), 1.0)
		_:
			return false
	return true


## A polygon filled with the film across its width (the lit pill, the mood tag).
static func _film_fill(ci: CanvasItem, pts: PackedVector2Array, r: Rect2, ph: float) -> void:
	var cols := PackedColorArray()
	for p in pts:
		cols.append(holo(ph + (p.x - r.position.x) / maxf(1.0, r.size.x) * 0.75))
	ci.draw_polygon(pts, cols)


## The toolbar strip of the scan viewer (the adapter's frame(): gizmo, build, splat count).
static func toolbar(ci: CanvasItem, r: Rect2, u: float, ph: float) -> void:
	MinimalArt.fill(ci, MinimalArt.rrect_pts(r, 8.0 * u), Color(0.055, 0.071, 0.141, 0.92))
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), 8.0 * u), a(EDGE, 0.3), 1.0)
	# Right of centre, clear of the version plate (the frame draws it at the right end): the live
	# splat count of the last frame and your coordinates, the gizmo before them.
	var f := UiTheme.mono_font()
	var fs := maxi(8, roundi(11.0 * u))
	var txt := "%s splats  x %.0f  y %.0f" % [fmt(SplatSkin.last_count), SplatSkin.player_at.x, SplatSkin.player_at.y]
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var right := r.end.x - 150.0 * u
	ci.draw_string(f, Vector2(right - tw, r.get_center().y + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, a(MUTED, 0.9))
	var gr := minf(11.0 * u, r.size.y * 0.3)
	gizmo(ci, Vector2(right - tw - gr - 14.0 * u, r.get_center().y), gr, ph)


## "12 345": thousands apart (the toolbar's splat count).
static func fmt(n: int) -> String:
	var s := str(maxi(0, n))
	var o := ""
	while s.length() > 3:
		o = " " + s.right(3) + o
		s = s.left(s.length() - 3)
	return s + o


## The axis gizmo (X, Y on the floor, Z up out of it); it turns with the camera.
static func gizmo(ci: CanvasItem, c: Vector2, r: float, _ph: float) -> void:
	var cam := SplatSkin.cam
	var yaw := (cam.x - 640.0) / 640.0 * 0.45
	var pitch := 0.5 + (cam.y - 360.0) / 360.0 * 0.2
	ci.draw_circle(c, r + 5.0, Color(0.031, 0.043, 0.094, 0.9), true, -1.0, true)
	ci.draw_arc(c, r + 5.0, 0.0, TAU, 24, a(MUTED, 0.35), 1.0, true)
	var axes := [[Vector3(1, 0, 0), Color("#ff6f8f")], [Vector3(0, 1, 0), GREEN], [Vector3(0, 0, 1), Color("#7fb2ff")]]
	var out := []
	for ax: Array in axes:
		var v: Vector3 = ax[0]
		var x := v.x * cos(yaw) - v.y * sin(yaw)
		var y := v.x * sin(yaw) + v.y * cos(yaw)
		out.append([Vector2(x * r, (y * cos(pitch) - v.z * sin(pitch)) * r), y * sin(pitch) + v.z * cos(pitch), ax[1]])
	out.sort_custom(func(p: Array, q: Array) -> bool: return float(p[1]) < float(q[1]))
	for o: Array in out:
		var e: Vector2 = c + (o[0] as Vector2)
		ci.draw_line(c, e, o[2], 1.6, true)
		ci.draw_circle(e, 3.2, o[2], true, -1.0, true)
	ci.draw_circle(c, 1.5, a(INK, 0.8), true, -1.0, true)


## The view's frame: a dark well, a hairline, foil crop marks, rulers every 64 px.
static func view_frame(ci: CanvasItem, v: Rect2, u: float, ph: float) -> void:
	ci.draw_rect(v.grow(4.0 * u), Color("#020308"))
	ci.draw_rect(v.grow(1.5), a(Color("#a0b4e6"), 0.3), false, 1.0)
	var o := 6.0 * u
	var arm := 14.0 * u
	var cs := [[v.position + Vector2(-o, -o), 1.0, 1.0], [Vector2(v.end.x + o, v.position.y - o), -1.0, 1.0],
			[v.end + Vector2(o, o), -1.0, -1.0], [Vector2(v.position.x - o, v.end.y + o), 1.0, -1.0]]
	for i in cs.size():
		var q: Array = cs[i]
		var p: Vector2 = q[0]
		var col := holo(ph + i * 0.2)
		ci.draw_line(p + Vector2(float(q[1]) * arm, 0), p, col, 1.5, true)
		ci.draw_line(p, p + Vector2(0, float(q[2]) * arm), col, 1.5, true)
	var tick := a(MUTED, 0.5)
	var sx := v.size.x / 1280.0
	var sy := v.size.y / 720.0
	for i in range(0, 1281, 64):
		var maj := i % 256 == 0
		ci.draw_rect(Rect2(v.position.x + i * sx, v.position.y - (9.0 if maj else 6.0) * u, 1.0, (5.0 if maj else 2.0) * u), tick)
	for i in range(0, 721, 64):
		var maj2 := i % 256 == 0
		ci.draw_rect(Rect2(v.position.x - (9.0 if maj2 else 6.0) * u, v.position.y + i * sy, (5.0 if maj2 else 2.0) * u, 1.0), tick)
	# the player's place on the rulers (SplatSkin.cam follows it)
	var mx := v.position.x + SplatSkin.player_at.x * sx
	var my := v.position.y + SplatSkin.player_at.y * sy
	var mc := holo(ph + 0.1)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(mx, v.position.y - 4.0 * u), Vector2(mx - 4.0 * u, v.position.y - 10.0 * u),
			Vector2(mx + 4.0 * u, v.position.y - 10.0 * u)]), mc)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(v.position.x - 4.0 * u, my), Vector2(v.position.x - 10.0 * u, my - 4.0 * u),
			Vector2(v.position.x - 10.0 * u, my + 4.0 * u)]), mc)


## The host camera as a hologram: green glass, a soft light cone, the projector pad.
static func host(ci: CanvasItem, r: Rect2, u: float, ph: float) -> void:
	panel(ci, r, 10.0 * u, GLASS, false, false, HOLO_GREEN, u, ph)
	var cx := r.get_center().x
	var base := r.end.y - 14.0 * u
	var top := r.position.y + 2.0
	var cone := PackedVector2Array([Vector2(cx - 26.0 * u, base), Vector2(cx + 26.0 * u, base),
			Vector2(minf(cx + 60.0 * u, r.end.x - 2.0), top), Vector2(maxf(cx - 60.0 * u, r.position.x + 2.0), top)])
	var g := a(HOLO_GREEN, 0.2)
	ci.draw_polygon(cone, PackedColorArray([g, g, a(HOLO_GREEN, 0.0), a(HOLO_GREEN, 0.0)]))
	pad(ci, Vector2(cx, base + 4.0 * u), 34.0 * u, ph)


## The projector pad under the blob.
static func pad(ci: CanvasItem, c: Vector2, rx: float, ph: float) -> void:
	var pts := MinimalArt.ellipse_pts(c, rx, rx * 0.2)
	MinimalArt.fill(ci, pts, PAD)
	foil(ci, pts, 0.9, ph, 1.5)


## The desk behind the viewer: the void with a faint dot every 32 design px.
static func desk(px: float) -> ImageTexture:
	var p := maxi(2, roundi(px * 32.0 / 3.0))
	if _desk.has(p):
		return _desk[p]
	var img := Image.create(p, p, false, Image.FORMAT_RGBA8)
	img.fill(DESK)
	img.set_pixel(p / 2, p / 2, DESK.lerp(Color("#6e82be"), 0.09))
	var tex := ImageTexture.create_from_image(img)
	_desk[p] = tex
	return tex


# --- The remap: the Pixel kit's colours as Splat's --------------------------------------------------

const REMAP := {
	"#1e1424": "#eef4ff",   # the kit's ink: on glass it is light type
	"#140e1c": "#03040a",   # night -> the desk
	"#241a30": "#080b18", "#2a1d3a": "#0a0d1a", "#33254a": "#0b0f20", "#3a2a4f": "#080b18",
	"#45305c": "#0b0f20", "#4e3866": "#121833", "#5a4176": "#161c3c", "#6a5290": "#252c4a",
	"#7d66a6": "#3a4470", "#8a76a8": "#6b7699", "#bfa9d9": "#8f9bbd", "#ece0ff": "#eef4ff",
	"#ffd84a": "#ffe08a", "#fff0a0": "#fff0b0", "#c98a2e": "#c89a3a", "#8a5a1a": "#7a5a20",
	"#ffe680": "#ffe48a", "#d9c08a": "#0b0f20", "#f3e2b8": "#0b0f20", "#fff4d6": "#eef4ff",
	"#fff8ec": "#eef4ff", "#e6d3a8": "#121833", "#b59a68": "#3a4470",
	"#3f8f78": "#2a6aa8", "#6cf0c2": "#8ef6ff", "#c8ffe9": "#c8fcff", "#a8f5dc": "#a9d8ff",
	"#c43d63": "#c43d63", "#ff6b8a": "#ff4f7a", "#ff3a64": "#ff4f7a", "#ff6b5a": "#ff9a5a",
	"#1a1636": "#080b18", "#221c44": "#080b18", "#2e2658": "#0b0f20", "#251f4d": "#0b0f20",
	"#7457e8": "#8ef6ff", "#a48cff": "#a9d8ff", "#5a3fc4": "#2a6aa8", "#ece8ff": "#eef4ff",
	"#8cffa6": "#9cff8a", "#ff8f7a": "#ff8fc8", "#6ee7b7": "#8ef6ff", "#8ff0c6": "#8ef6ff",
	"#8fd8ff": "#a9d8ff", "#ffd77a": "#ffe08a", "#ffb35a": "#ffb38a", "#a79fcf": "#8f9bbd",
	"#8a7a9a": "#6b7699",
}
static var _remap_cache := {}


## The Splat colour for a Pixel kit colour (alpha kept): REMAP's answer, else a rule: a dark one is
## glass (a little lighter the lighter it was), a pale one light type, a saturated one the nearest
## of Splat's few accents.
static func remap(c: Color) -> Color:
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
	if c.v < 0.42:
		return GLASS.lerp(Color("#1a2244"), clampf(c.v / 0.42, 0.0, 1.0))
	if c.s < 0.3:
		return INK if c.v > 0.8 else MUTED
	if hue >= 35.0 and hue < 70.0:
		return GOLD
	if hue >= 70.0 and hue < 150.0:
		return GREEN
	if hue >= 150.0 and hue < 215.0:
		return ACCENT
	if hue >= 215.0 and hue < 300.0:
		return EPIC
	if hue >= 15.0 and hue < 35.0:
		return WARM
	return DANGER
