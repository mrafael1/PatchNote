class_name SplatSkin
extends ArtSkin
## M67: the Splat look's world (PLAN 1.7's third look; the owner-approved mockup
## .check/mockups/looks_v10/splat_v2.html, "a 3D scan rebuilt live"). The same hooks Pixel and
## Minimal draw through (ArtSkin's API), drawn as clouds of soft gaussian splats built from Pixel's
## own grids (one splat per opaque cell, the outline left out, a crisp pin at each core and the
## dark eyes), so every id has Pixel's size, colours and silhouette.
##
## Cost (the owner: "performance matters"): each body's cloud is PREBAKED once per grid frame into
## four small textures (its two scan-row bands, its sheen and a white mask), deterministic and
## presentation only, so a body in play is about five draws. The live layer is cheap: the halo, the
## film colour of the sheen (one modulate that follows the camera), the hit tear (the two bands slide
## apart along the scan rows), and only while a body gathers (its 0.9 s spawn) or falls apart (its
## 0.75 s death) are its points drawn one by one, under a per-frame budget (LIVE_BUDGET; past it a
## body fades in whole). The floor is three baked textures (the haze, the dust lattice, the focus
## bubble around you) and the walls are drawn in perspective from the view's centre each frame.
##
## Owner decisions (2026-11-29): a spawn takes SPAWN_S (0.9 s) to assemble; the wall lean stays at
## the mockup's KZ; the film sheen is on the bodies (cool for the player, warm for enemies) and the
## chrome; the scan line runs only when a new piece lands (on_reveal), single spawns get their own
## brackets. Reduce flashing: no hit tear, no glow on the scan line, the sheen and the film still.
## No RNG (every scatter is a hash of the point's index), no Tuning, no rules, no image file.

const SPAWN_S := 0.9            ## a body gathers from its scatter over this long
const DEATH_S := 0.75           ## and falls apart over this long
const SWEEP_S := 1.25           ## a scan line's pass (1.1 s down, 0.15 s fade)
const LOOP_S := 2.0
const BODY_HZ := 30.0           ## bodies redraw at this rate (the gather, the sheen, the bob)
const PLAYER_HZ := 60.0
const LIFE_FRAMES := 30         ## a blast's or a death's frames over its life
const BAKE := 4                 ## bake px per grid cell
const PAD := 3                  ## cells of margin around a bake (the soft edge)
const RAD := 1.5                ## a splat's radius, in cells
const KZ := 0.045               ## the wall lean: tops scaled this much away from the view's centre
const RB := 240.0               ## the focus bubble's radius (px)
const LIVE_BUDGET := 1000       ## live splats a frame may spend on gathering and falling apart (the bench)
const MUZZLE := &"muzzle_flash"
const SPARK := &"hit_spark"
const WEIGHT := {"H": 0.62, "W": 0.66, "A": 0.62, "P": 0.5, "S": 0.34, "L": 0.55, "B": 0.5}
const SHEEN_CH := ["H", "A", "W"]

## Palette's roles in Splat (systems/palette.gd).
const ROLES := {
	"bg": "#05060c", "grid": "#788cc81f", "wall": "#0b0e1e", "player": "#8ef6ff",
	"player_shot": "#8ef6ff", "enemy": "#ff9a5a", "enemy_shot": "#ff5a3c", "elite": "#ffe08a",
	"pickup": "#ffe08a", "blast": "#ffd38a", "ui_text": "#eef4ff", "ui_panel": "#080b18e0",
	"accent": "#8ef6ff", "danger": "#ff4f7a",
	"standable": "#8ef6ff", "depth": "#00000059", "gem": "#9cff8a", "crate": "#ffb38a",
	"gate": "#5fe0b0", "hunter_body": "#ff4f7a", "orbit_shard": "#c8fcff",
	"well_field": "#c98cff", "burn": "#ff9a5a", "lancer_line": "#ff6fc8", "dust": "#8f9bbd",
	"hit": "#ff4f7a", "muzzle": "#bffcff", "dash": "#8ef6ff", "spark": "#ffe08a",
	"pip_back": "#080b18", "vignette": "#ff4f7a",
	"card_rare": "#ffe08a",
}

## Splats drawn: `count` this second, `last_count` the toolbar's per-frame estimate (bodies redraw at
## BODY_HZ, so a second's sum over BODY_HZ is about one frame's picture).
static var count := 0
static var last_count := 0
static var _count_t := -1.0
## The view's centre (the "camera": the wall lean, the film phase, the gizmo) and the player's place
## (the focus bubble, the rulers), both world px, kept by the arena's and the player's draws.
static var cam := Vector2(640, 360)
static var player_at := Vector2(640, 360)
static var _live_frame := -1
static var _live_used := 0

## A body's age for the next draw (TapePlayer sets it per entity: a tape has no node per body; NAN:
## read from the node).
var age := NAN

var _sprites := {}    ## id -> the grid entry (grid, frames, ramp) from Pixel's art
var _clouds := {}     ## "id|f" -> cloud {pts, eyes, strays, w, h}
var _layers := {}     ## "id|f" -> [band A, band B, sheen, mask] (CanvasTexture)
var _ids: Array[StringName] = []
var _flat_panels := {}
var _sweeps: Array = []     ## [t0 (s, real time), label]
var _floor_tex := {}        ## haze, dust, bubble, wall
var _plain := {}            ## id -> true: an id drawn as live splats only (no cloud)


## The Splat look, sized from Pixel (the same ids, every one drawn here).
static func make(pixel: ArtSkin) -> SplatSkin:
	var s := SplatSkin.new()
	s.name = &"splat"
	var c := (load(Skins.PIXEL_ART) as Script).get_script_constant_map()
	var sprites: Dictionary = c.get("SPRITES", {})
	s._palette = c.get("PALETTE", {})
	for id in pixel.ids():
		s._ids.append(id)
		s._size[id] = pixel.size_of(id)
		s._ramps[id] = pixel.main_color(id, SplatArt.INK)
		if pixel.is_tile(id):
			s._tiles.append(id)
		var img := pixel.image(id)
		if img != null:
			s._images[id] = [img]
		if sprites.has(String(id)):
			s._sprites[id] = sprites[String(id)]
	for r: String in ROLES:
		s._roles[StringName(r)] = Color(String(ROLES[r]))
	return s


# --- ArtSkin's API -------------------------------------------------------------------------------

func has(id: StringName) -> bool:
	return id in _ids


func ids() -> Array[StringName]:
	return _ids.duplicate()


func frame_count(id: StringName) -> int:
	if not has(id):
		return 0
	if id == &"blast" or id == &"pop":
		return LIFE_FRAMES
	if id == MUZZLE or id == SPARK or _tiles.has(id) or id in [&"ui_panel", &"ui_panel_lit", &"mine", &"mine_armed"] \
			or String(id).begins_with("shot_") or id == &"particle":
		return 1
	return int(LOOP_S * _hz(id))


func _hz(id: StringName) -> float:
	return PLAYER_HZ if id == &"player" or id == &"aim_arrow" or id == &"aim_arrow_diag" else BODY_HZ


func idle_frame(id: StringName, t: float) -> int:
	var n := frame_count(id)
	return 0 if n < 2 else posmod(int(floor(t * _hz(id))), n)


func texture(id: StringName, frame := 0) -> Texture2D:
	if not has(id):
		return null
	if _tiles.has(id) or not _sprites.has(id):
		if not _tex.has(id) and _images.has(id):
			_tex[id] = [ArtSkin._canvas(_images[id][0])]
		return super.texture(id, frame)
	return _layer(id, 0)[3]


func wall_rim() -> Dictionary:
	return {}   # a wall draws its own edges (its foil top)


func tail_of(_id: StringName) -> float:
	return 0.0   # every shot is drawn centred on its node


## SkinMorph's sparkle: a ring of film points opening out.
func draw_sparkle(ci: CanvasItem, id: StringName, at: Vector2, scale: float, alpha: float) -> bool:
	var r := maxf(_size.get(id, Vector2(16, 16)).x, 8.0) * scale * 0.5
	var k := 1.0 - alpha
	SplatArt.ring_pts(ci, at, r + 6.0 + k * 14.0, r + 6.0 + k * 14.0, 8, alpha * 0.8, phase())
	return true


## The landing's morph, whole (the adapter's L.morph): the flat square shakes and fades while the
## cloud gathers over it, with its brackets; under reduce flashing a plain crossfade. The body is
## then counted as gathered (no second gather at its first plain draw).
func draw_whole_morph(ci: CanvasItem, id: StringName, at: Vector2, scale: float, frame: int, u: float,
		fill: Color, rect_size: Vector2, reduce: bool, alpha := 1.0) -> bool:
	ci.set_meta(&"sp_t0", RunState.real_time() - SPAWN_S)
	var rect := Rect2(at - rect_size * 0.5, rect_size)
	if reduce:
		ci.draw_rect(rect, Color(fill, fill.a * alpha * (1.0 - u)))
		_body(ci, id, at, scale, frame, alpha * u, 1.0, 0.0, 0.0)
		return true
	var fa := clampf(1.0 - u * 2.2, 0.0, 1.0)
	if fa > 0.0:
		var t := RunState.real_time()
		ci.draw_rect(Rect2(rect.position + Vector2(sin(t * 60.0) * 2.0 * fa, 0.0), rect.size), Color(fill, fill.a * alpha * fa))
	_body(ci, id, at, scale, frame, alpha, u, 0.0, 0.0)
	if not _sprites.has(id):
		return true
	_brackets(ci, at, _radius(id, scale) + 10.0, u, true)
	return true


## The UI panel: dark glass with a hairline (lit: the cyan edge of a focused panel).
func ui_panel(lit := false) -> StyleBox:
	if _flat_panels.has(lit):
		return _flat_panels[lit]
	var box := StyleBoxFlat.new()
	box.bg_color = Color(SplatArt.GLASS, 0.9)
	box.border_color = SplatArt.a(SplatArt.ACCENT, 0.75) if lit else SplatArt.a(SplatArt.EDGE, 0.55)
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.shadow_color = SplatArt.a(SplatArt.ACCENT, 0.3) if lit else SplatArt.a(SplatArt.GLOW, 0.2)
	box.shadow_size = 14 if lit else 10
	box.anti_aliasing = true
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	_flat_panels[lit] = box
	return box


## The particle: one soft splat, white (a burst's colour is its hue).
func particle_texture() -> Texture2D:
	return SplatArt.gauss()


func particle_image() -> Image:
	return SplatArt.gauss_image()


## Splat's kill pop lives as long as its fall apart.
func life_of(id: StringName) -> float:
	return DEATH_S if id == &"pop" else -1.0


## The arena redraws every frame: the walls lean with the view, the bubble follows you.
func live_floor() -> bool:
	return true


func digest() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var keys := _ids.duplicate()
	keys.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	for id: StringName in keys:
		ctx.update(("%s:%s" % [id, _size[id]]).to_utf8_buffer())
		if _sprites.has(id):
			var cl := _cloud(id, 0)
			for p: Dictionary in cl.pts:
				ctx.update(("%.3f,%.3f,%s,%s;" % [p.x, p.y, p.ch, (p.c as Color).to_html()]).to_utf8_buffer())
	var rk := _roles.keys()
	rk.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	for r: StringName in rk:
		ctx.update(("%s=%s" % [r, (_roles[r] as Color).to_html()]).to_utf8_buffer())
	return ctx.finish().hex_encode()


## How many splats id's grid frame f is made of (tests, the budget).
func point_count(id: StringName, f := 0) -> int:
	return (_cloud(id, f).pts as Array).size() if _sprites.has(id) else 0


# --- The scan line (on_reveal: a new piece lands) ---------------------------------------------------

## A new piece landed (Skins.reveal / land_ui): the scan line sweeps down the view with its tag.
func on_reveal(label: String, now := -1.0) -> void:
	if now < 0.0:
		now = RunState.real_time()
	_sweeps.append([now, label])
	while _sweeps.size() > 4:
		_sweeps.pop_front()


func sweeps() -> Array:
	return _sweeps.duplicate()


## True while a sweep is on screen (the overlay redraws).
func overlay_live(now := -1.0) -> bool:
	if now < 0.0:
		now = RunState.real_time()
	for s: Array in _sweeps:
		var a := now - float(s[0])
		if a >= 0.0 and a <= SWEEP_S:
			return true
	return false


## The sweeps over `view` (world px): a film gradient behind the line, ten fading rules under it, the
## line, a spray of points, the tag at the right (the adapter's L.sweep).
func draw_overlay(ci: CanvasItem, view: Rect2, now := -1.0) -> void:
	if now < 0.0:
		now = RunState.real_time()
	var red := SaveGame.reduce_flashing()
	var ph := phase()
	view = _visible_rect(ci, view)
	for i in _sweeps.size():
		var s: Array = _sweeps[i]
		var a := now - float(s[0])
		if not (a >= 0.0 and a <= SWEEP_S):
			continue
		var k := minf(1.0, a / 1.1)
		var y := lerpf(view.position.y - 20.0, view.end.y + 20.0, k * k * (3.0 - 2.0 * k))
		var fade := 1.0 - (a - 1.1) / 0.15 if a > 1.1 else 1.0
		var w := view.size.x
		var top := SplatArt.a(SplatArt.holo(ph), 0.13 * fade)
		var clear := SplatArt.a(SplatArt.ACCENT, 0.0)
		ci.draw_polygon(PackedVector2Array([Vector2(view.position.x, y - 150.0), Vector2(view.end.x, y - 150.0),
				Vector2(view.end.x, y), Vector2(view.position.x, y)]), PackedColorArray([clear, clear, top, top]))
		for j in range(1, 11):
			ci.draw_rect(Rect2(view.position.x, y + j * 5.0, w, 1.0), SplatArt.a(SplatArt.ACCENT, (1.0 - j / 11.0) * 0.07 * fade))
		if not red:
			SplatArt.sline(ci, SplatArt.holo(ph + 0.2), Vector2(view.get_center().x, y), 0.0, w * 1.05, 26.0, 0.35 * fade)
		var n := 24
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for q in n + 1:
			pts.append(Vector2(view.position.x + w * q / n, y))
			cols.append(SplatArt.a(SplatArt.holo(ph + a * 0.3 + float(q) / n * 0.75), 0.95 * fade * (0.6 if red else 1.0)))
		ci.draw_polyline_colors(pts, cols, 2.0)
		if not red:
			for j in 28:
				var hx := SplatArt.h01(j, int(float(s[0]) * 100.0) + i)
				var hy := SplatArt.h01(j + 40, int(float(s[0]) * 100.0) + i)
				SplatArt.splat(ci, SplatArt.holo(ph + j * 0.04), Vector2(view.position.x + hx * w, y + (hy - 0.5) * 6.0),
						2.0 + hy * 2.5, 0.6 * fade)
		var label := String(s[1])
		if label != "":
			var f := UiTheme.mono_font()
			var lab := "+ " + label
			var tw := f.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0
			var vis := _visible_rect(ci, view)
			var tx := vis.end.x - 18.0 - tw
			var ty := clampf(y - 26.0, vis.position.y + 6.0, vis.end.y - 26.0)
			var box := Rect2(tx, ty, tw, 20.0)
			MinimalArt.fill(ci, MinimalArt.rrect_pts(box, 4.0), Color(0.02, 0.024, 0.047, 0.82 * fade))
			MinimalArt.stroke(ci, MinimalArt.rrect_pts(box.grow(-0.5), 4.0), SplatArt.a(SplatArt.holo(ph + 0.1), fade), 1.0)
			ci.draw_string(f, Vector2(tx + 8.0, ty + 14.0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, SplatArt.a(SplatArt.INK, fade))


## The part of `view` (world px) on screen now (the tag stays inside the visible view).
func _visible_rect(ci: CanvasItem, view: Rect2) -> Rect2:
	var vp := ci.get_viewport()
	if vp == null:
		return view
	var inv := ci.get_global_transform_with_canvas().affine_inverse()
	var r := vp.get_visible_rect()
	var vis := Rect2(inv * r.position, Vector2.ZERO).expand(inv * r.end)
	var cut := vis.intersection(view)
	return cut if cut.has_area() else view


# --- The camera and the film phase -----------------------------------------------------------------

## The film's phase now: it drifts slowly (still under reduce flashing) and turns with the view.
static func phase(t := -1.0) -> float:
	if t < 0.0:
		t = Time.get_ticks_msec() / 1000.0
	var drift := 0.0 if SaveGame.reduce_flashing() else t * 0.05
	return drift + (cam.x - 640.0) / 1280.0 * 0.6 + (cam.y - 360.0) / 720.0 * 0.35


## The splat counter's tick (once a second: the toolbar's number).
static func _tick_count() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if _count_t < 0.0:
		_count_t = t
	if t - _count_t >= 1.0:
		last_count = int(count / BODY_HZ)
		count = 0
		_count_t = t


## Splats a gathering or falling body may still draw live this frame (false: draw it cheaply).
static func _spend(n: int) -> bool:
	var f := Engine.get_process_frames()
	if f != _live_frame:
		_live_frame = f
		_live_used = 0
	if _live_used + n > LIVE_BUDGET:
		return false
	_live_used += n
	return true


# --- Clouds and their bakes ----------------------------------------------------------------------

## id's grid frame f as points: one per opaque cell but the outline (K), each with a hashed jitter,
## three fixed randoms, its scan row and band; the eyes apart; a few strays around the edge.
func _cloud(id: StringName, f: int) -> Dictionary:
	var key := "%s|%d" % [id, f]
	if _clouds.has(key):
		return _clouds[key]
	var entry: Dictionary = _sprites[id]
	var grids := ArtSkin._grids_of(entry)
	var rows := PackedStringArray(grids[clampi(f, 0, grids.size() - 1)])
	var ramp: Dictionary = entry.get("ramp", {})
	var h := rows.size()
	var w := rows[0].length() if h > 0 else 1
	var pts: Array[Dictionary] = []
	var eyes: Array[Dictionary] = []
	var strays: Array[Dictionary] = []
	for y in h:
		for x in w:
			var ch := rows[y][x] if x < rows[y].length() else "."
			if ch == "." or ch == "K":
				continue
			var hs := ((x * 374761393 + y * 668265263) ^ (w * 1246822519)) & 0xffffffff
			var jx := 0.0 if ch == "E" else (float(hs & 255) / 255.0 - 0.5) * 0.5
			var jy := 0.0 if ch == "E" else (float((hs >> 8) & 255) / 255.0 - 0.5) * 0.5
			var p := {"x": x - w * 0.5 + 0.5 + jx, "y": y - h * 0.5 + 0.5 + jy, "ch": ch, "c": _letter_color(id, ch, ramp),
					"row": (float(y) + 0.5) / h, "band": 1 if (y / 2) % 2 == 1 else -1}
			if ch == "E":
				p.x = x - w * 0.5 + 0.5
				p.y = y - h * 0.5 + 0.5
				eyes.append(p)
				continue
			var i := pts.size()
			p["u1"] = SplatArt.h01(i, 11)
			p["u2"] = SplatArt.h01(i, 23)
			p["u3"] = SplatArt.h01(i, 37)
			p["nx"] = p.x / (w * 0.5)
			p["ny"] = p.y / (h * 0.5)
			pts.append(p)
			if ((hs >> 16) % 6) == 0:
				var ox := x - w * 0.5 + 0.5
				var oy := y - h * 0.5 + 0.5
				var d := maxf(Vector2(ox, oy).length(), 1.0)
				var k := 1.2 + float((hs >> 20) & 15) / 8.0
				strays.append({"x": ox + ox / d * k, "y": oy + oy / d * k})
	var out := {"pts": pts, "eyes": eyes, "strays": strays, "w": w, "h": h}
	_clouds[key] = out
	return out


## The four baked layers of id's grid frame f, made on first use: the two bands (the points of the
## even and the odd 2-cell scan rows, with their pins and eyes), the sheen (white at the highlight,
## accent and white cells, and the strays) and the white mask (every point: a telegraph's glow).
func _layer(id: StringName, f: int) -> Array:
	var key := "%s|%d" % [id, f]
	if _layers.has(key):
		return _layers[key]
	var cl := _cloud(id, f)
	var wc: int = int(cl.w) + PAD * 2
	var hc: int = int(cl.h) + PAD * 2
	var imgs: Array[Image] = []
	for i in 4:
		var img := Image.create(wc * BAKE, hc * BAKE, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		imgs.append(img)
	var d := int(round(RAD * 2.0 * BAKE))
	var centre := Vector2(wc, hc) * 0.5
	for p: Dictionary in cl.pts:
		var c := (Vector2(p.x, p.y) + centre) * BAKE
		var at := Vector2i(roundi(c.x - d * 0.5), roundi(c.y - d * 0.5))
		var wgt: float = WEIGHT.get(p.ch, 0.45)
		var band := imgs[0] if int(p.band) < 0 else imgs[1]
		var st := SplatArt.stamp(d, Color(p.c, wgt))
		band.blend_rect(st, Rect2i(0, 0, d, d), at)
		var m := SplatArt.stamp(d, Color(1, 1, 1, 0.55))
		imgs[3].blend_rect(m, Rect2i(0, 0, d, d), at)
		if String(p.ch) in SHEEN_CH:
			var d2 := maxi(2, roundi(d * 0.85))
			var sh := SplatArt.stamp(d2, Color(1, 1, 1, wgt))
			imgs[2].blend_rect(sh, Rect2i(0, 0, d2, d2), Vector2i(roundi(c.x - d2 * 0.5), roundi(c.y - d2 * 0.5)))
	for s: Dictionary in cl.strays:
		var c2 := (Vector2(s.x, s.y) + centre) * BAKE
		var d3 := maxi(2, roundi(0.8 * 2.0 * BAKE))
		imgs[2].blend_rect(SplatArt.stamp(d3, Color(1, 1, 1, 0.45)), Rect2i(0, 0, d3, d3), Vector2i(roundi(c2.x - d3 * 0.5), roundi(c2.y - d3 * 0.5)))
	# the pins: the crisp core of each point but the shade, lighter than its colour
	var pin := 2
	for p: Dictionary in cl.pts:
		if p.ch == "S":
			continue
		var c3 := (Vector2(p.x, p.y) + centre) * BAKE
		var pc: Color = (p.c as Color).lerp(Color.WHITE, 0.45 if p.ch == "P" else 0.7)
		pc.a = 0.42 if p.ch == "P" else 0.78
		var band2 := imgs[0] if int(p.band) < 0 else imgs[1]
		var dot := _solid(pin, pc)
		band2.blend_rect(dot, Rect2i(0, 0, pin, pin), Vector2i(roundi(c3.x - pin * 0.5), roundi(c3.y - pin * 0.5)))
	for e: Dictionary in cl.eyes:
		var c4 := (Vector2(e.x, e.y) + centre) * BAKE
		var band3 := imgs[0] if int(e.band) < 0 else imgs[1]
		band3.fill_rect(Rect2i(roundi(c4.x - BAKE * 0.5), roundi(c4.y - BAKE * 0.5), BAKE, BAKE), SplatArt.PIN_DARK)
	var out := []
	for img in imgs:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = ImageTexture.create_from_image(img)
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		out.append(ct)
	_layers[key] = out
	return out


static var _solids := {}


static func _solid(n: int, c: Color) -> Image:
	var key := "%d|%s" % [n, c.to_html()]
	if not _solids.has(key):
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(c)
		_solids[key] = img
	return _solids[key]


## The grid frame (Pixel's 2-frame idle at 4 Hz) at body time t.
func _grid_frame(id: StringName, t: float, x := 0.0) -> int:
	if not _sprites.has(id) or not (_sprites[id] as Dictionary).has("frames"):
		return 0
	return posmod(int(floor(t * 4.0 + x * 0.01)), 2)


func _radius(id: StringName, scale: float) -> float:
	var s: Vector2 = _size.get(id, Vector2(16, 16))
	return maxf(s.x, s.y) * scale * 0.5


# --- Drawing ---------------------------------------------------------------------------------------

func draw(ci: CanvasItem, id: StringName, at: Vector2, scale: float, frame := 0, tint := Color.WHITE) -> void:
	_tick_count()
	_paint(ci, id, at, scale, frame, tint.a, false)


## The telegraph's glow: the body's white mask (a hit is not a flash in Splat: it tears, see _body).
func draw_silhouette(ci: CanvasItem, id: StringName, at: Vector2, scale: float, frame := 0, tint := Color.WHITE) -> void:
	if _hit(ci) > 0.0 and tint.a >= 0.85:
		return   # the hit flash: the body tears instead
	if _sprites.has(id) and not _tiles.has(id) and not String(id).begins_with("shot_"):
		var lay := _layer(id, _grid_frame(id, _t(id, frame)))
		_quad(ci, lay[3], at, scale, Color(1, 1, 1, silhouette_alpha(tint.a)))
		return
	SplatArt.splat(ci, Color.WHITE, at, maxf(6.0, _radius(id, scale)), silhouette_alpha(tint.a) * 0.6)


## The white over a body for a flash of `a`: soft, and half again under reduce flashing.
static func silhouette_alpha(a: float) -> float:
	return minf(a * 0.35, 0.2) if SaveGame.reduce_flashing() else a * 0.6


## SkinMorph's mosaic and outline steps (a look whose morph is whole never asks; kept for callers):
## the mask, faint (mosaic) or fainter (outline).
func draw_morph(ci: CanvasItem, kind: StringName, id: StringName, at: Vector2, scale: float, tint := Color.WHITE) -> void:
	if not _sprites.has(id):
		super.draw_morph(ci, kind, id, at, scale, tint)
		return
	_quad(ci, _layer(id, 0)[3], at, scale, Color(SplatArt.ACCENT, tint.a * (0.5 if kind == &"mosaic" else 0.3)))


func _t(id: StringName, frame: int) -> float:
	return float(frame) / _hz(id)


func _hit(ci: CanvasItem) -> float:
	if SaveGame.reduce_flashing():
		return 0.0
	return 1.0 if ci.has_method(&"is_flashing") and bool(ci.call(&"is_flashing")) else 0.0


## A baked layer drawn centred at `at` (its grid at `scale` px a cell), `dx` px aside.
func _quad(ci: CanvasItem, tex: Texture2D, at: Vector2, scale: float, mod: Color, dx := 0.0) -> void:
	var sz := Vector2(tex.get_size()) / BAKE * scale
	ci.draw_texture_rect(tex, Rect2(at - sz * 0.5 + Vector2(dx, 0), sz), false, mod)


## How old this body is (s): the tape's, else since the node's first draw in this look.
func _age_of(ci: CanvasItem) -> float:
	if not is_nan(age):
		return age
	var now := RunState.real_time()
	if not ci.has_meta(&"sp_t0") or int(ci.get_meta(&"sp_v", -1)) != Skins.version:
		if not ci.has_meta(&"sp_t0"):
			ci.set_meta(&"sp_t0", now)
		ci.set_meta(&"sp_v", Skins.version)
	return now - float(ci.get_meta(&"sp_t0"))


func _paint(ci: CanvasItem, id: StringName, at: Vector2, scale: float, frame: int, al: float, _white: bool) -> void:
	if not has(id):
		return
	var t := _t(id, frame)
	var u := scale / float(BODY_SCALE)
	var s := String(id)
	if s.begins_with("shot_"):
		_shot(ci, id, at, u, al)
		return
	match id:
		&"player":
			_player(ci, at, scale, t, al)
		&"aim_arrow", &"aim_arrow_diag":
			_body(ci, id, at, scale, 0, al, 1.0, 0.0, 0.0, &"cool", 0.6, false)
			for i in range(1, 5):
				SplatArt.splat(ci, SplatArt.band(phase() + i * 0.08, &"cool"), at + Vector2(8.0 + i * 10.0, 0) * u, 2.2, (0.24 - i * 0.04) * al)
		&"elite":
			_body(ci, id, at, scale * 1.1, frame, al * 0.85, 1.0, 0.0, 0.0, &"warm", 0.6, false)
		&"gem", &"ammo", &"heal", &"battery", &"weapon", &"crate":
			_pickup(ci, id, at, scale, t, al)
		&"blast":
			_blast(ci, at, scale, float(frame) / (LIFE_FRAMES - 1), al)
		&"pop":
			_pop(ci, at, scale, float(frame) / (LIFE_FRAMES - 1))
		&"particle":
			SplatArt.splat(ci, SplatArt.INK, at, 3.0 * u, al)
		&"gate":
			_gate(ci, at, scale, t, al)
		&"mine", &"mine_armed":
			_body(ci, id, at, scale, 0, al, 1.0, 0.0, 0.0, &"cool", 0.5, false)
			if id == &"mine_armed":
				SplatArt.splat(ci, SplatArt.SNIPE, at, 10.0 * u, 0.5 * al)
		MUZZLE:
			if not SaveGame.reduce_flashing():
				SplatArt.splat(ci, Color("#bffcff"), at, 9.0 * u, 0.6 * al)
				SplatArt.sline(ci, SplatArt.ACCENT, at, 0.0, 16.0 * u, 6.0 * u, 0.5 * al)
		SPARK:
			for i in 8:
				var an := float(i) / 8.0 * TAU + SplatArt.h01(i, 5) * 0.6
				var dd := (4.0 + (1.0 - al) * (14.0 + SplatArt.h01(i, 9) * 14.0)) * u
				SplatArt.splat(ci, SplatArt.band(i * 0.12, &"warm"), at + Vector2(cos(an), sin(an)) * dd, 3.0 * u, al * 0.8)
		&"ui_panel", &"ui_panel_lit":
			SplatArt.panel(ci, Rect2(at - _size[id] * scale * 0.5, _size[id] * scale), 9.0, SplatArt.GLASS, id == &"ui_panel_lit")
		_:
			if _tiles.has(id):
				draw_tile(ci, id, Rect2(at - _size[id] * 0.5, _size[id]), Color(1, 1, 1, al))
			elif _sprites.has(id):
				_enemy(ci, id, at, scale, t, al)


## An enemy body: its shadow, the cloud (gathering for SPAWN_S after its first draw, with its own
## brackets), the warm sheen, the hit tear.
func _enemy(ci: CanvasItem, id: StringName, at: Vector2, scale: float, t: float, al: float) -> void:
	var k := clampf(_age_of(ci) / SPAWN_S, 0.0, 1.0)
	var red := SaveGame.reduce_flashing()
	var wob := 0.0 if red else sin(t * 5.0 + at.x * 0.05) * 0.8
	var ramp: Dictionary = (_sprites[id] as Dictionary).get("ramp", {})
	var shade := Color(String(ramp.get("S", ramp.get("P", "#808080"))))
	SplatArt.splat(ci, shade, at + Vector2(0, 14.0 * scale / 2.0), 16.0 * scale / 2.0, 0.2 * k * al)
	_body(ci, id, at + Vector2(0, wob), scale, _grid_frame(id, t, at.x), al, k, 0.0, _hit(ci), &"warm", 0.42, true)
	if k < 1.0 and id != &"swarm":
		_brackets(ci, at, _radius(id, scale) + 10.0, k, false)


## The player: a cool cloud with a soft shadow; it gathers too when it first appears. Its draw keeps
## the camera (the view's centre is the arena's; this is the player's place).
func _player(ci: CanvasItem, at: Vector2, scale: float, t: float, al: float) -> void:
	var n2 := ci as Node2D
	if n2 != null and is_nan(age):
		player_at = n2.global_position
	var k := clampf(_age_of(ci) / SPAWN_S, 0.0, 1.0)
	SplatArt.splat(ci, SplatArt.ACCENT_DEEP, at + Vector2(0, 20.0 * scale / 2.0), 26.0 * scale / 2.0, 0.22 * k * al)
	_body(ci, &"player", at, scale, _grid_frame(&"player", t), al, k, 0.0, _hit(ci), &"cool", 0.5, true, 1.65)
	if k < 1.0:
		_brackets(ci, at, 26.0 * scale / 2.0, k, false)
	if _hit(ci) > 0.0:
		SplatArt.splat(ci, SplatArt.DANGER, at, 32.0 * scale / 2.0, 0.45 * al)


## One body (the adapter's body()): gathered `k` (0 scattered .. 1 whole), fallen apart `die` (0 ..
## 1 gone), torn `hit`. Whole and standing it is the baked bands, the sheen in the film's colour and
## the halo; gathering or falling it is drawn point by point (under the frame's budget).
func _body(ci: CanvasItem, id: StringName, at: Vector2, scale: float, f: int, al: float, k: float, die: float,
		hit: float, half: StringName = &"", sheen := 0.42, halo := true, rad := 1.5) -> void:
	if not _sprites.has(id):
		SplatArt.splat(ci, main_color(id, SplatArt.INK), at, maxf(4.0, _radius(id, scale) * 0.7), al)
		return
	var cl := _cloud(id, f)
	var ph := phase()
	var z := scale / 2.8
	var ramp: Dictionary = (_sprites[id] as Dictionary).get("ramp", {})
	var halo_col: Color = main_color(id, SplatArt.INK)
	if ramp.has("P"):
		halo_col = Color(String(ramp["P"]))
	var gone := 1.0 - die
	if halo:
		SplatArt.splat(ci, halo_col, at, maxf(cl.w, cl.h) * scale * 0.85, 0.16 * al * k * gone)
	if k >= 1.0 and die <= 0.0:
		var lay := _layer(id, f)
		var o := hit * 7.0 * z
		SplatSkin.count += (cl.pts as Array).size()
		_quad(ci, lay[0], at, scale, Color(1, 1, 1, al), -o)
		_quad(ci, lay[1], at, scale, Color(1, 1, 1, al), o)
		if sheen > 0.0:
			var sc := SplatArt.band(ph + at.x * 0.0004, half)
			_quad(ci, lay[2], at, scale, Color(sc, al * sheen * 1.6))
		return
	var n := (cl.pts as Array).size()
	var stride := 2 if die > 0.0 else 1   # a body falling apart: every other point, a little bigger
	if not _spend(n * 2 / stride):
		# Over the frame's budget: the whole body fades in (or out), the film over it fading out.
		var lay2 := _layer(id, f)
		var vis := k * k * gone * gone
		_quad(ci, lay2[0], at, scale, Color(1, 1, 1, al * vis))
		_quad(ci, lay2[1], at, scale, Color(1, 1, 1, al * vis))
		_quad(ci, lay2[3], at, scale, Color(SplatArt.band(ph, half), al * (1.0 - vis) * 0.6 * (k if die <= 0.0 else gone)))
		return
	var r0 := scale * rad * (1.3 if stride > 1 else 1.0)
	var pts: Array = cl.pts
	for i in range(0, n, stride):
		var p: Dictionary = pts[i]
		var px := Vector2(p.x, p.y) * scale + at
		var a: float = WEIGHT.get(p.ch, 0.45) * al
		var r := r0
		var q := 1.0
		var hue: float = ph + float(p.nx) * 0.18 + float(p.ny) * 0.12
		if k < 1.0:
			# rows land top to bottom, like a scanner pass; each point flies in big, faint, in film colour
			var qq := _ease((k - (float(p.row) * 0.42 + float(p.u3) * 0.12)) / 0.46)
			var ang := float(p.u1) * TAU
			var dist := (34.0 + float(p.u2) * 80.0) * z
			var sx := px + Vector2(cos(ang) * dist, sin(ang) * dist * 0.55 - (40.0 + float(p.u2) * 40.0) * z * (1.0 - float(p.row) * 0.5))
			px = sx.lerp(px, qq)
			r = lerpf(r0 * 3.0, r0, qq)
			a *= lerpf(0.18, 1.0, qq)
			q = qq
			hue += float(p.row) * 0.5
		if die > 0.0:
			# the points let go: a puff outward, then they fall to the floor, grow soft and fade
			var dd := clampf(die * 1.3 - float(p.u3) * 0.3, 0.0, 1.0)
			px.x += (float(p.nx) * (22.0 + float(p.u1) * 36.0) + (float(p.u2) - 0.5) * 26.0) * z * dd
			px.y += (-26.0 * dd + 110.0 * dd * dd) * (0.55 + float(p.u2) * 0.6) * z
			r *= 1.0 + dd * 1.6
			a *= (1.0 - dd) * (1.0 - dd)
			q = minf(q, 1.0 - dd)
			hue += dd * 0.4
		if hit > 0.0:
			px.x += float(p.band) * hit * 7.0 * z
		if q >= 1.0:
			SplatArt.splat(ci, p.c, px, r, a)
			if sheen > 0.0 and String(p.ch) in SHEEN_CH:
				SplatArt.splat(ci, SplatArt.band(hue, half), px, r * 0.85, a * sheen)
		else:
			if q > 0.02:
				SplatArt.splat(ci, p.c, px, r, a * q)
			SplatArt.splat(ci, SplatArt.band(hue, half), px, r, a * (1.0 - q) * 0.85)
	var focus := clampf((k - 0.8) / 0.2, 0.0, 1.0) * (1.0 - clampf(die * 5.0, 0.0, 1.0))
	if focus > 0.0:
		var pin := maxf(1.0, scale * 0.34)
		for p: Dictionary in cl.pts:
			if p.ch == "S":
				continue
			var pc: Color = (p.c as Color).lerp(Color.WHITE, 0.45 if p.ch == "P" else 0.7)
			pc.a = (0.42 if p.ch == "P" else 0.78) * al * focus
			var c := Vector2(p.x, p.y) * scale + at
			ci.draw_rect(Rect2(c - Vector2(pin, pin) * 0.5, Vector2(pin, pin)), pc)
		for e: Dictionary in cl.eyes:
			var c2 := Vector2(e.x, e.y) * scale + at
			ci.draw_rect(Rect2(c2 - Vector2(scale, scale) * 0.5, Vector2(scale, scale)), Color(SplatArt.PIN_DARK, focus * al))


static func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)


## Autofocus brackets closing in while a body gathers, with its scan percentage (the adapter's
## focusBox): a single spawn's own sign, so the scan line keeps its meaning.
func _brackets(ci: CanvasItem, at: Vector2, r: float, k: float, label: bool) -> void:
	var s := r * lerpf(2.3, 1.2, _ease(k))
	var al := 0.85 if k < 0.8 else (1.0 - k) / 0.2 * 0.85
	if al <= 0.01:
		return
	var col := SplatArt.a(SplatArt.holo(phase() + k * 0.5), al)
	var l0 := maxf(5.0, s * 0.35)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := at + c * s
		ci.draw_polyline(PackedVector2Array([p - Vector2(c.x * l0, 0), p, p - Vector2(0, c.y * l0)]), col, 1.5, true)
	if label or k < 1.0:
		var f := UiTheme.mono_font()
		ci.draw_string(f, at + Vector2(s + 4.0, -s + 9.0), "SCAN %d%%" % roundi(k * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
				SplatArt.a(Color("#dff6ff"), al))


## Shots: the faction rule. Yours cool and angular, split in three colour channels like a lens;
## theirs warm round orbs (a sniper's line a hot needle). +x is the heading.
func _shot(ci: CanvasItem, id: StringName, at: Vector2, u: float, al: float) -> void:
	var s := String(id)
	var ph := phase()
	if s.ends_with("_enemy"):
		if s == "shot_line_enemy":
			SplatArt.sline(ci, SplatArt.SHOT_ENEMY_TAIL, at - Vector2(40, 0) * u, 0.0, 90.0 * u, 8.0 * u, 0.5 * al)
			SplatArt.sline(ci, Color("#ff5a40"), at, 0.0, 34.0 * u, 7.0 * u, 0.9 * al)
			ci.draw_rect(Rect2(at + Vector2(-8, -1) * u, Vector2(14, 2) * u), Color("#ffe8c8", al))
			return
		SplatArt.splat(ci, SplatArt.SHOT_ENEMY, at, 17.0 * u * 0.6, 0.5 * al)
		SplatArt.splat(ci, SplatArt.band(at.x * 0.002, &"warm"), at, 12.0 * u * 0.6, 0.22 * al)
		SplatArt.splat(ci, SplatArt.SHOT_ENEMY_CORE, at, 9.0 * u * 0.6, 0.95 * al)
		SplatArt.splat(ci, SplatArt.SHOT_ENEMY_HOT, at, 5.5 * u * 0.6, 0.9 * al)
		for i in range(1, 4):
			SplatArt.splat(ci, SplatArt.SHOT_ENEMY_TAIL, at - Vector2(i * 6.0, 0) * u * 0.6, (5.0 - i) * u * 0.6, (0.3 - i * 0.07) * al)
		ci.draw_circle(at, 2.5 * u * 0.7, Color(1, 1, 1, al) if not SaveGame.reduce_flashing() else Color("#ffe2b0", al), true, -1.0, true)
		return
	match id:
		&"shot_fan_player":
			_chroma(ci, at, u, 14.0, 6.0, 4.0, 0.9 * al, 1.2)
			_bar(ci, at, u, 3.0, 3.0, al)
		&"shot_line_player":
			_chroma(ci, at, u, 46.0, 12.0, 16.0, 0.75 * al, 2.2)
			ci.draw_line(at - Vector2(36, 0) * u, at, Color(1, 1, 1, al), 1.5, true)
		&"shot_cylinder_player":
			for i in range(3, 0, -1):
				SplatArt.splat(ci, SplatArt.band(ph + i * 0.1, &"cool"), at - Vector2(i * 8.0, 0) * u, (6.0 - i) * u, (0.3 - i * 0.06) * al)
			_chroma(ci, at, u, 24.0, 11.0, 0.0, al, 2.0)
			_bar(ci, at, u, 12.0, 4.0, al)
		&"shot_ball_player", &"shot_bomb_player", &"shot_cluster_player", &"shot_misfuse_player":
			var k := 0.7 if id == &"shot_cluster_player" else 1.0
			SplatArt.splat(ci, SplatArt.ACCENT_DEEP, at, 20.0 * u * k * 0.7, 0.45 * al)
			SplatArt.splat(ci, SplatArt.MUTED if id == &"shot_misfuse_player" else SplatArt.ACCENT, at, 10.0 * u * k * 0.7, 0.9 * al)
			for i in range(1, 5):
				var side := 1.0 if i % 2 else -1.0
				SplatArt.splat(ci, SplatArt.band(ph + i * 0.12, &"cool"), at + Vector2(-i * 8.0, side * 4.0) * u * k, 4.0 * u * k, 0.35 * al)
			ci.draw_circle(at, 3.0 * u * k, Color(1, 1, 1, al), true, -1.0, true)
			if id == &"shot_misfuse_player":
				SplatArt.splat(ci, SplatArt.SNIPE, at + Vector2(10, -6) * u, 4.0 * u, 0.8 * al)
		&"shot_minigun_player":
			_chroma(ci, at, u, 22.0, 7.0, 6.0, 0.6 * al, 1.2)
			_bar(ci, at, u, 8.0, 2.0, al)
		&"shot_ring_player":
			SplatArt.splat(ci, SplatArt.band(ph, &"cool"), at, 12.0 * u, 0.5 * al)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(6, 0) * u, at + Vector2(0, 3.5) * u, at + Vector2(-6, 0) * u,
					at + Vector2(0, -3.5) * u]), Color("#e8fffb", al))
		&"shot_burst_player":
			SplatArt.ring_pts(ci, at, 6.0 * u, 6.0 * u, 8, 0.8 * al, ph, 2.4 * u)
			SplatArt.splat(ci, SplatArt.WHITE_HOT, at, 3.0 * u, al)
		&"shot_hole_player":
			SplatArt.ring_pts(ci, at, 8.0 * u, 8.0 * u, 10, 0.6 * al, ph, 2.0 * u)
			ci.draw_circle(at, 3.5 * u, Color(SplatArt.PIN_DARK, al), true, -1.0, true)
		&"shot_prism_player":
			_chroma(ci, at, u, 18.0, 8.0, 6.0, 0.8 * al, 1.6)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(7, 0) * u, at + Vector2(-5, 5) * u, at + Vector2(-5, -5) * u]),
					Color("#e8fffb", al))
		_:
			for i in range(4, 0, -1):
				SplatArt.splat(ci, SplatArt.band(ph + i * 0.06, &"cool"), at - Vector2(i * 7.0, 0) * u, (4.5 - i * 0.6) * u, (0.3 - i * 0.05) * al)
			_chroma(ci, at, u, 30.0, 10.0, 4.0, al, 1.8)
			_bar(ci, at, u, 12.0, 3.0, al)


## Your shot's three colour channels (pink and blue offset, cyan in the middle), `back` px behind.
func _chroma(ci: CanvasItem, at: Vector2, u: float, length: float, wid: float, back: float, al: float, off: float) -> void:
	var c := at - Vector2(back, 0) * u
	SplatArt.sline(ci, SplatArt.SHOT_PINK, c + Vector2(0, off) * u, 0.0, length * u, wid * u, al * 0.45)
	SplatArt.sline(ci, SplatArt.SHOT_BLUE, c - Vector2(0, off) * u, 0.0, length * u, wid * u, al * 0.45)
	SplatArt.sline(ci, SplatArt.ACCENT, c, 0.0, length * 0.9 * u, wid * 0.75 * u, al)


func _bar(ci: CanvasItem, at: Vector2, u: float, length: float, th: float, al: float) -> void:
	ci.draw_rect(Rect2(at - Vector2(length, th) * u * 0.5, Vector2(length, th) * u), Color(1, 1, 1, al))


## Pickups: a bobbing cloud with a bright sheen (no strays), the gem's twinkle.
func _pickup(ci: CanvasItem, id: StringName, at: Vector2, scale: float, t: float, al: float) -> void:
	var red := SaveGame.reduce_flashing()
	var bob := 0.0 if red else sin(t * 3.0 + at.x * 0.07) * 2.5
	var c := at + Vector2(0, bob)
	_body(ci, id, c, scale * 1.3, _grid_frame(id, t), al, 1.0, 0.0, 0.0, &"", 0.6, true)
	if id == &"gem" and not red:
		var tw := (sin(t * 4.0 + at.x) + 1.0) * 0.5
		SplatArt.sline(ci, Color("#e0fff0"), c + Vector2(-3, -5), 0.0, 16.0 * tw + 2.0, 2.5, 0.6 * tw * al)
		SplatArt.sline(ci, Color("#e0fff0"), c + Vector2(-3, -5), PI / 2.0, 16.0 * tw + 2.0, 2.5, 0.6 * tw * al)


## A blast (the adapter's boom): a quick warm flash, a shell of points turning as it opens, a ring on
## the floor. The radius is what the blast's node asked (its grid's width at `scale`).
func _blast(ci: CanvasItem, at: Vector2, scale: float, k: float, al: float) -> void:
	var red := SaveGame.reduce_flashing()
	var cap := 0.6 if red else 1.0
	var rs := maxf(_size.get(&"blast", Vector2(24, 24)).x * scale * 0.5, 10.0)
	var e := _ease(k)
	var tt := k * 0.7
	if not red and k < 0.23:
		SplatArt.splat(ci, SplatArt.BOOM, at, rs * 0.65, 0.45 * (1.0 - k / 0.23) * al)
	var n := 40 if red else 64
	for i in n:
		var yy := 1.0 - 2.0 * (i + 0.5) / n
		var ring := sqrt(maxf(0.0, 1.0 - yy * yy))
		var th := i * 2.39996 + tt * 1.5
		var front := sin(th) > 0.0
		SplatArt.splat(ci, SplatArt.band((yy + 1.0) * 0.3, &"warm"),
				at + Vector2(cos(th) * ring * rs, (yy * 0.72 + sin(th) * ring * 0.28) * rs),
				3.4 if front else 2.4, pow(1.0 - k, 1.4) * (0.85 if front else 0.4) * cap * al)
	var rx := 8.0 + e * rs * 1.1
	var pts := MinimalArt.ellipse_pts(at + Vector2(0, 6), rx, rx * 0.42)
	MinimalArt.stroke(ci, pts, Color(SplatArt.BOOM_RING, (1.0 - e) * 0.55 * cap * al), 1.5)


## A kill (the adapter's death): the body's own points let go, puff out, fall to the floor and fade,
## a ring of points spreads on the floor (the dying body's id: the pop's `body_id`). No white flash.
func _pop(ci: CanvasItem, at: Vector2, scale: float, k: float) -> void:
	var cap := 0.6 if SaveGame.reduce_flashing() else 1.0
	var bid: Variant = ci.get(&"body_id")
	var id: StringName = bid if bid is StringName else &""
	if id != &"" and _sprites.has(id):
		var sc := float(BODY_SCALE) * scale / float(BODY_SCALE)
		_body(ci, id, at, sc, 0, 1.0, 1.0, k, 0.0, &"cool" if id == &"player" else &"warm", 0.42, true)
	var r0 := _radius(id if has(id) else &"chaser", float(BODY_SCALE))
	var rg := r0 + k * 46.0
	SplatArt.ring_pts(ci, at + Vector2(0, r0 * 0.6), rg, rg * 0.38, 28, (1.0 - k) * 0.45 * cap, phase())


## The exit gate: a turning ring of film points over a soft green well.
func _gate(ci: CanvasItem, at: Vector2, scale: float, t: float, al: float) -> void:
	var r := _radius(&"gate", scale)
	var pulse := 0.5 + 0.5 * sin(t * PI * 2.0)
	SplatArt.splat(ci, SplatArt.HOLO_GREEN, at, r * 1.1, (0.18 + 0.1 * pulse) * al)
	var spin := 0.0 if SaveGame.reduce_flashing() else t * 0.4
	SplatArt.ring_pts(ci, at, r, r, 28, 0.7 * al, phase() + spin, 2.6)
	SplatArt.ring_pts(ci, at, r * 0.6, r * 0.6, 18, 0.5 * al, phase() + 0.3 - spin, 2.0)


# --- The room ------------------------------------------------------------------------------------

## The floor (the captured volume): the haze, the dust lattice, the motes, the focus bubble around
## you, then, on the arena, every wall in perspective from the view's centre (the arena asks for
## each wall too: those draws are empty, so the sides and tops stack right). The tiles bug swaps the
## floor and the walls. A partial floor (the landing's row-by-row paint) gets the reveal line.
func draw_tile(ci: CanvasItem, id: StringName, rect: Rect2, tint := Color.WHITE) -> void:
	var tiles := Skins.glitch_kind() == &"tiles"
	var arena: Variant = ci.get(&"blocks")
	match id:
		&"floor_a":
			if tiles and arena is Array:
				_floor_volume(ci, rect, tint, false)   # the bug: the blocks are drawn as floor
				return
			_floor(ci, rect, tint)
			if arena is Array:
				var full: Variant = ci.get(&"bounds")
				if full is Rect2 and rect.size.y >= (full as Rect2).size.y - 1.0:
					_cam_from(ci)
					_bubble(ci)
				else:
					_reveal_line(ci, rect)
		&"floor_b":
			return
		&"wall":
			if tiles:
				_floor_volume(ci, rect, tint, true)   # the bug: the floor is drawn as wall
				return
			if not arena is Array:
				_walls(ci, [rect], tint.a, rect.get_center() + Vector2(0, -rect.size.y))
				return
			if Skins.morphing(&"floor_a"):
				_wall_flat(ci, rect, tint.a)   # the row-by-row landing: flat until the floor is whole
				return
			# The arena asks once per block: the first ask of a frame draws every wall (all the sides,
			# then all the tops, so a near wall's side never covers a far wall's top); the rest are empty.
			var f := Engine.get_frames_drawn()
			if int(ci.get_meta(&"sp_walls", -1)) == f:
				return
			ci.set_meta(&"sp_walls", f)
			var list := []
			for i in (arena as Array).size():
				list.append(ci.call(&"_shown", i) if ci.has_method(&"_shown") else arena[i])
			_walls(ci, list, tint.a)
		&"standable":
			var w := rect.size.x
			SplatArt.sline(ci, SplatArt.ACCENT, rect.position + Vector2(w * 0.5, 1.0), 0.0, w, 8.0, 0.35 * tint.a)
			ci.draw_rect(Rect2(rect.position, Vector2(w, 2.0)), SplatArt.a(SplatArt.ACCENT, 0.8 * tint.a))


## The camera: the world point at the centre of the arena's view now.
func _cam_from(ci: CanvasItem) -> void:
	var vp := ci.get_viewport()
	if vp == null:
		return
	var inv := ci.get_global_transform_with_canvas().affine_inverse()
	cam = inv * vp.get_visible_rect().get_center()


func _floor(ci: CanvasItem, rect: Rect2, tint: Color) -> void:
	ci.draw_rect(rect, Color(SplatArt.BG, tint.a))
	var haze: Texture2D = _floor_texture(&"haze")
	var full: Variant = ci.get(&"bounds")
	var b: Rect2 = full if full is Rect2 else rect
	var src := Rect2(Vector2(haze.get_size()) * (rect.position - b.position) / b.size, Vector2(haze.get_size()) * rect.size / b.size)
	ci.draw_texture_rect_region(haze, rect, src, Color(1, 1, 1, tint.a))
	ci.draw_texture_rect(_floor_texture(&"dust"), rect, true, Color(1, 1, 1, tint.a))
	_motes(ci, rect)


## The tiles bug's swapped surface: a wall drawn as the void (the floor) or the floor as the wall's
## pattern (with a soft film edge).
func _floor_volume(ci: CanvasItem, rect: Rect2, tint: Color, as_wall: bool) -> void:
	if as_wall:
		ci.draw_rect(rect, Color(SplatArt.WALL_TOP, 0.85 * tint.a))
		ci.draw_texture_rect(_floor_texture(&"wall"), rect, true, Color(1, 1, 1, 0.85 * tint.a))
	else:
		ci.draw_rect(rect, Color(SplatArt.BG, tint.a))
		ci.draw_texture_rect(_floor_texture(&"dust"), rect, true, Color(1, 1, 1, tint.a))
		SplatArt.sline(ci, SplatArt.holo(phase()), Vector2(rect.get_center().x, rect.end.y), 0.0, rect.size.x, 8.0, 0.35)


## Motes under the floor, pulled toward the camera, so the floor reads as a surface over depth.
func _motes(ci: CanvasItem, rect: Rect2) -> void:
	var t := RunState.real_time()
	var red := SaveGame.reduce_flashing()
	var ph := phase()
	var w := minf(rect.size.x, 1280.0)
	var h := minf(rect.size.y, 720.0)
	var o := cam - Vector2(w, h) * 0.5
	for i in 36:
		var bx := SplatArt.h01(i, 515) * w
		var by := SplatArt.h01(i, 516) * h
		var dep := 0.05 + SplatArt.h01(i, 517) * 0.1
		var p0 := SplatArt.h01(i, 518) * TAU
		var p := o + Vector2(bx + (0.0 if red else sin(t * 0.17 + p0) * 18.0), by + (0.0 if red else cos(t * 0.13 + p0) * 14.0))
		p = cam + (p - cam) * (1.0 - dep)
		if rect.has_point(p):
			SplatArt.splat(ci, SplatArt.holo(ph * 0.4 + i * 0.07), p, 2.0 + (i % 3), 0.12)


## The focus bubble: the floor captured densest around you, coloured by range like a lidar map,
## snapped to the floor's 24 px lattice.
func _bubble(ci: CanvasItem) -> void:
	var tex: Texture2D = _floor_texture(&"bubble")
	var c := Vector2(roundf((player_at.x - 12.0) / 24.0) * 24.0 + 12.0, roundf((player_at.y - 12.0) / 24.0) * 24.0 + 12.0)
	var sz := Vector2(tex.get_size())
	ci.draw_texture_rect(tex, Rect2(c - sz * 0.5, sz), false)


## Walls with height: the true footprint dashed on the floor, the four sides from the footprint to
## the top (the footprint scaled KZ away from the camera: true perspective for an extrusion), film
## points up each corner, then each top: the wall's point pattern, a gradient, a foil edge and a soft
## light along its top edge.
func _walls(ci: CanvasItem, list: Array, al: float, at_cam := Vector2.INF) -> void:
	var c0 := cam if at_cam == Vector2.INF else at_cam
	var ph := phase()
	var all := []
	var t := RunState.real_time()
	for v: Rect2 in list:
		var b := [v.position, Vector2(v.end.x, v.position.y), v.end, Vector2(v.position.x, v.end.y)]
		var top := []
		for p: Vector2 in b:
			top.append(c0 + (p - c0) * (1.0 + KZ))
		all.append([v, b, top])
		ci.draw_rect(v, SplatArt.a(SplatArt.ACCENT, 0.18 * al), false, 1.0)   # the true footprint on the floor
		for j in 4:
			var q := PackedVector2Array([b[j], b[(j + 1) % 4], top[(j + 1) % 4], top[j]])
			if absf((q[1] - q[0]).cross(q[3] - q[0])) > 0.5:
				ci.draw_colored_polygon(q, Color(SplatArt.WALL_SIDES[j], 0.94 * al))
	for i in all.size():
		var bb: Array = all[i][1]
		var tt: Array = all[i][2]
		for j in 4:
			for q in 3:
				SplatArt.splat(ci, SplatArt.holo(ph + i * 0.13 + j * 0.05 + q * 0.04), (bb[j] as Vector2).lerp(tt[j], q / 2.0), 2.4, 0.32 * al)
	var wt: Texture2D = _floor_texture(&"wall")
	for i in all.size():
		var tp: Array = all[i][2]
		var tr := Rect2(tp[0], (tp[2] as Vector2) - (tp[0] as Vector2))
		ci.draw_texture_rect(wt, tr, true, Color(1, 1, 1, al))
		var g0 := Color(0.706, 0.784, 1.0, 0.12 * al)
		var g1 := Color(0.016, 0.02, 0.047, 0.35 * al)
		ci.draw_polygon(PackedVector2Array([tr.position, Vector2(tr.end.x, tr.position.y), tr.end, Vector2(tr.position.x, tr.end.y)]),
				PackedColorArray([g0, g0, g1, g1]))
		SplatArt.foil(ci, MinimalArt.rrect_pts(tr.grow(-0.5), 0.0), 0.75 * al, ph + i * 0.03, 1.2)
		var glow := 0.2 if SaveGame.reduce_flashing() else 0.22 + 0.06 * sin(t * 1.3 + i)
		SplatArt.sline(ci, SplatArt.holo(ph + i * 0.1), Vector2(tr.get_center().x, tr.position.y + 1.0), 0.0, tr.size.x + 16.0, 9.0, glow * al)


## A wall drawn flat (the landing's row-by-row paint: no lean until the floor is whole).
func _wall_flat(ci: CanvasItem, r: Rect2, al: float) -> void:
	ci.draw_texture_rect(_floor_texture(&"wall"), r, true, Color(1, 1, 1, al))
	SplatArt.foil(ci, MinimalArt.rrect_pts(r.grow(-0.5), 0.0), 0.6 * al, phase(), 1.0)


## The landing's reveal line under the rows painted so far.
func _reveal_line(ci: CanvasItem, rect: Rect2) -> void:
	var y := rect.end.y
	var ph := phase()
	if not SaveGame.reduce_flashing():
		SplatArt.sline(ci, SplatArt.holo(ph + 0.1), Vector2(rect.get_center().x, y), 0.0, rect.size.x * 1.05, 22.0, 0.4)
	var n := 24
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for q in n + 1:
		pts.append(Vector2(rect.position.x + rect.size.x * q / n, y))
		cols.append(SplatArt.a(SplatArt.holo(ph + float(q) / n * 0.75), 0.95))
	ci.draw_polyline_colors(pts, cols, 2.0)


## The room's baked textures, made on first use (in code, deterministic): the haze (soft colour
## blobs, low resolution, stretched over the arena), the dust lattice (a 384 px tile: faint dust
## splats, a dim point every 24 px and a cross every 96), the focus bubble and the wall's pattern.
func _floor_texture(key: StringName) -> Texture2D:
	if _floor_tex.has(key):
		return _floor_tex[key]
	var img: Image
	match key:
		&"haze":
			var w := 160
			var h := 90
			img = Image.create(w, h, false, Image.FORMAT_RGBA8)
			var blobs := [[SplatArt.HAZE[0], 0.23, 0.28, 0.4], [SplatArt.HAZE[1], 0.77, 0.72, 0.44], [SplatArt.HAZE[2], 0.55, 0.17, 0.33]]
			for y in h:
				for x in w:
					var col := Color(0, 0, 0, 0)
					for bl: Array in blobs:
						var d := Vector2((x + 0.5) / w - float(bl[1]), ((y + 0.5) / h - float(bl[2])) * 0.5625).length() / float(bl[3])
						var v := clampf(1.0 - d, 0.0, 1.0)
						v = v * v * 0.09
						var bc: Color = bl[0]
						col = Color(col.r + bc.r * v, col.g + bc.g * v, col.b + bc.b * v, 1.0)
					var cc := (Vector2((x + 0.5) / w, (y + 0.5) / h) - Vector2(0.5, 0.5)).length()
					var vig := clampf((cc - 0.3) / 0.45, 0.0, 1.0) * 0.5
					var base := SplatArt.BG
					img.set_pixel(x, y, Color(base.r + col.r, base.g + col.g, base.b + col.b, 1.0).darkened(vig))
		&"dust":
			var n := 384
			img = Image.create(n, n, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for i in 110:
				var r := 0.8 + SplatArt.h01(i, 1) * SplatArt.h01(i, 2) * 3.0
				var d := maxi(2, roundi(r * 2.0))
				var col: Color = SplatArt.DUST[int(SplatArt.h01(i, 3) * 4.0) % 4]
				var st := SplatArt.stamp(d, Color(col, 0.03 + SplatArt.h01(i, 4) * 0.08))
				img.blend_rect(st, Rect2i(0, 0, d, d), Vector2i(int(SplatArt.h01(i, 5) * (n - d)), int(SplatArt.h01(i, 6) * (n - d))))
			for x in range(12, n, 24):
				for y in range(12, n, 24):
					var major := (x - 12) % 96 == 0 and (y - 12) % 96 == 0
					var c := SplatArt.FLOOR_MAJOR if major else SplatArt.FLOOR_DOT
					img.blend_rect(_solid(2, c), Rect2i(0, 0, 2, 2), Vector2i(x - 1, y - 1))
					if major:
						img.blend_rect(_solid(1, c), Rect2i(0, 0, 1, 1), Vector2i(x, y))
						for k in range(-3, 4):
							img.blend_rect(_solid(1, c), Rect2i(0, 0, 1, 1), Vector2i(x + k, y))
							img.blend_rect(_solid(1, c), Rect2i(0, 0, 1, 1), Vector2i(x, y + k))
		&"bubble":
			var n2 := int(RB * 2.0) + 24
			img = Image.create(n2, n2, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			var cc2 := n2 / 2
			for gx in range(cc2 % 24, n2, 24):
				for gy in range(cc2 % 24, n2, 24):
					var d2 := Vector2(gx - cc2, gy - cc2).length()
					if d2 > RB:
						continue
					var f := 1.0 - d2 / RB
					var col2 := SplatArt.holo(0.02 + d2 / RB * 0.5)
					img.blend_rect(_solid(2, Color(col2, 0.15 + f * f * 0.75)), Rect2i(0, 0, 2, 2), Vector2i(gx - 1, gy - 1))
					if d2 < RB * 0.6:
						var c3 := Color(col2, f * 0.5)
						img.blend_rect(_solid(2, c3), Rect2i(0, 0, 2, 2), Vector2i(gx + 11, gy))
						img.blend_rect(_solid(2, c3), Rect2i(0, 0, 2, 2), Vector2i(gx, gy + 11))
						if d2 < RB * 0.35:
							img.blend_rect(_solid(2, c3), Rect2i(0, 0, 2, 2), Vector2i(gx + 11, gy + 11))
			for i in 56:
				var an := float(i) / 56.0 * TAU
				var p := Vector2(cc2, cc2) + Vector2(cos(an), sin(an)) * RB
				var st2 := SplatArt.stamp(4, Color(SplatArt.holo(0.3 + float(i) / 56.0 * 0.5), 0.14))
				img.blend_rect(st2, Rect2i(0, 0, 4, 4), Vector2i(roundi(p.x) - 2, roundi(p.y) - 2))
		&"wall":
			var cells := PackedStringArray((_sprites.get(&"wall", {"grid": ["P"]}) as Dictionary).get("grid", ["P"]))
			if not _sprites.has(&"wall"):
				var tiles: Dictionary = (load(Skins.PIXEL_ART) as Script).get_script_constant_map().get("TILES", {})
				if tiles.has("wall"):
					cells = PackedStringArray((tiles["wall"] as Dictionary).get("grid", ["P"]))
			var g := cells.size()
			var sc := 2
			var n3 := g * sc
			img = Image.create(n3, n3, false, Image.FORMAT_RGBA8)
			img.fill(SplatArt.WALL_TOP)
			for yy in g:
				for xx in cells[yy].length():
					var ch := cells[yy][xx]
					var i2 := yy * g + xx
					if ch == "A" or ch == "." or SplatArt.h01(i2, 2402) < 0.62:
						continue
					var col3 := Color("#6a78d8") if ch == "H" else (Color("#4a4aa8") if ch == "P" else Color("#3a3a80"))
					var rs := 0.7 + SplatArt.h01(i2, 2403) * 0.8
					var d3 := maxi(2, roundi(6.0 * rs))
					var st3 := SplatArt.stamp(d3, Color(col3, 0.34 if ch == "H" else 0.2))
					var px := roundi(xx * sc + 1 + (SplatArt.h01(i2, 2404) - 0.5) * 2.4 - d3 * 0.5)
					var py := roundi(yy * sc + 1 + (SplatArt.h01(i2, 2405) - 0.5) * 1.6 - d3 * 0.5)
					for ox in [-n3, 0, n3]:
						for oy in [-n3, 0, n3]:
							img.blend_rect(st3, Rect2i(0, 0, d3, d3), Vector2i(px + ox, py + oy))
	var ct := CanvasTexture.new()
	ct.diffuse_texture = ImageTexture.create_from_image(img)
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ct.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_floor_tex[key] = ct
	return ct
