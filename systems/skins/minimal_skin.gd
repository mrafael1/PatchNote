class_name MinimalSkin
extends ArtSkin
## M66: the Minimal look's world (PLAN 1.7's second look; the owner-approved mockup
## .check/mockups/looks_v10/minimal.html). The same hooks Pixel draws through (ArtSkin's API:
## draw, draw_silhouette, draw_tile, draw_morph, the roles, the UI panel, the particle), drawn as
## vectors instead of baked grids: flat bodies of one accent with a 1.5 px ink stroke and one
## shared white eye, paper slabs on a paper field, stroked-ring blasts with dash rays.
##
## Sizes come from the Pixel grids (each body's radius is its sprite's opaque box at 2x, minus
## the outline, as the mockup's SPEC does), so a body is as big as Pixel's and its hitbox, which
## never changes, matches both. Each id also keeps a small image (one pixel per grid cell, the
## body's shape filled with its accent), for the morph's mosaic and for any caller that asks for
## a texture. Animation is frames on the real-time clock, as Pixel's idle is (FRAME_HZ, a 2 s
## loop), so a node redraws only when its frame changes. Presentation only: no RNG (the blast
## rays turn by a hash of the frame), no Tuning, no rules.

const LOOP_S := 2.0
const FRAME_HZ := 12.0          ## bodies and pickups: frames per second of the 2 s loop
const PLAYER_HZ := 60.0         ## the player and its aim follow every frame
const LIFE_FRAMES := 32         ## a blast's or a pop's frames over its life
const MUZZLE := &"muzzle_flash"
const SPARK := &"hit_spark"

## Bodies that turn to face their heading (the others stay upright: calmer, the mockup's TURNS).
const TURNS: Array[StringName] = [&"chaser", &"lancer"]

## A heading for the next draw (TapePlayer sets it per entity; NAN: read from the node).
var heading := NAN

var _r := {}          ## id -> body radius in grid cells (the mockup's SPEC r, halved)
var _acc := {}        ## id -> accent colour
var _ids: Array[StringName] = []
var _flat_panels := {}


## The Minimal look, sized from Pixel's grids (the same ids as Pixel, every one drawn here).
static func make(pixel: ArtSkin) -> MinimalSkin:
	var s := MinimalSkin.new()
	s.name = &"minimal"
	for id in pixel.ids():
		s._ids.append(id)
		s._size[id] = pixel.size_of(id)
		if pixel.is_tile(id):
			s._tiles.append(id)
		var img := pixel.image(id)
		var box := _opaque_box(img) if img != null else Vector2i(16, 16)
		s._r[id] = maxf(1.0, float(maxi(box.x, box.y)) - 1.0) * 0.5
		s._acc[id] = MinimalArt.accent_of(pixel.main_color(id, MinimalArt.INK_SOFT))
	s._acc[&"player"] = MinimalArt.PLAYER
	s._acc[&"elite"] = MinimalArt.GOLD
	for r: String in ROLES:
		s._roles[StringName(r)] = Color(String(ROLES[r]))
	for id in s._ids:
		s._ramps[id] = s._acc[id]
		s._images[id] = [s._raster(id)]
	return s


static func _opaque_box(img: Image) -> Vector2i:
	var x0 := 999
	var y0 := 999
	var x1 := -1
	var y1 := -1
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	return Vector2i(16, 16) if x1 < 0 else Vector2i(x1 - x0 + 1, y1 - y0 + 1)


## Palette's roles in Minimal (systems/palette.gd): paper, ink and the bodies' accents.
const ROLES := {
	"bg": "#eeebe5", "grid": "#28241e13", "wall": "#d9d3c8", "player": "#0a6f69",
	"player_shot": "#08655f", "enemy": "#d4402f", "enemy_shot": "#e2462e", "elite": "#c9971c",
	"pickup": "#c99a2e", "blast": "#dd7a1c", "ui_text": "#1f2127", "ui_panel": "#faf8f4f2",
	"accent": "#0a6f69", "danger": "#e0475b",
	"standable": "#0a6f69", "depth": "#1c18141f", "gem": "#1fa968", "crate": "#c07a3a",
	"gate": "#0a6f69", "hunter_body": "#ad1a38", "orbit_shard": "#bff0ea",
	"well_field": "#a048c4", "burn": "#cf4128", "lancer_line": "#c93aae", "dust": "#b8b0a4",
	"hit": "#e0475b", "muzzle": "#0a6f69", "dash": "#0a6f69", "spark": "#1f2127",
	"pip_back": "#faf8f4", "vignette": "#e0475b",
	"card_rare": "#c9971c",
}


# --- ArtSkin's API -------------------------------------------------------------------------------

func has(id: StringName) -> bool:
	return _r.has(id)


func ids() -> Array[StringName]:
	return _ids.duplicate()


func frame_count(id: StringName) -> int:
	if not has(id):
		return 0
	if id == &"blast" or id == &"pop":
		return LIFE_FRAMES
	if id == MUZZLE or id == SPARK or _tiles.has(id) or id in [&"ui_panel", &"ui_panel_lit"]:
		return 1
	return int(LOOP_S * _hz(id))


func _hz(id: StringName) -> float:
	return PLAYER_HZ if id == &"player" or id == &"aim_arrow" or id == &"aim_arrow_diag" else FRAME_HZ


func idle_frame(id: StringName, t: float) -> int:
	var n := frame_count(id)
	return 0 if n < 2 else posmod(int(floor(t * _hz(id))), n)


func texture(id: StringName, frame := 0) -> Texture2D:
	if not _tex.has(id) and _images.has(id):
		_tex[id] = [ArtSkin._canvas(_images[id][0])]
	return super.texture(id, frame)


func main_color(id: StringName, fallback: Color) -> Color:
	return _acc.get(id, fallback)


func wall_rim() -> Dictionary:
	return {}   # a slab draws its own edges


func tail_of(_id: StringName) -> float:
	return 0.0   # every shot is drawn centred on its node


## The UI panel: a hairline paper card (lit: the ink rule of a focused card).
func ui_panel(lit := false) -> StyleBox:
	if _flat_panels.has(lit):
		return _flat_panels[lit]
	var box := StyleBoxFlat.new()
	box.bg_color = MinimalArt.CARD
	box.border_color = MinimalArt.INK if lit else MinimalArt.HAIR
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	box.shadow_color = MinimalArt.a(MinimalArt.SHADOW, 0.14 if lit else 0.08)
	box.shadow_size = 8 if lit else 4
	box.shadow_offset = Vector2(0, 4 if lit else 2)
	box.anti_aliasing = true
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	_flat_panels[lit] = box
	return box


## The particle: a small paper shard (a triangle with an ink edge), grey so a burst's colour is
## its hue (as Pixel's neutral particle).
func particle_texture() -> Texture2D:
	if _particle == null:
		_particle = ArtSkin._canvas(particle_image())
		_particle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return _particle


func particle_image() -> Image:
	var n := 8
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tri := PackedVector2Array([Vector2(7.5, 4), Vector2(0.5, 7.5), Vector2(1.5, 0.5)])
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.is_point_in_polygon(p, tri):
				var edge := not (Geometry2D.is_point_in_polygon(p + Vector2(1, 0), tri) and Geometry2D.is_point_in_polygon(p - Vector2(1, 0), tri)
						and Geometry2D.is_point_in_polygon(p + Vector2(0, 1), tri) and Geometry2D.is_point_in_polygon(p - Vector2(0, 1), tri))
				var v := 0.35 if edge else 1.0
				img.set_pixel(x, y, Color(v, v, v, 1.0))
	return img


func digest() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var keys := _ids.duplicate()
	keys.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	for id: StringName in keys:
		ctx.update(("%s:%s:%s:%s" % [id, _r[id], (_acc[id] as Color).to_html(), _size[id]]).to_utf8_buffer())
		ctx.update((_images[id][0] as Image).get_data())
	var rk := _roles.keys()
	rk.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	for r: StringName in rk:
		ctx.update(("%s=%s" % [r, (_roles[r] as Color).to_html()]).to_utf8_buffer())
	return ctx.finish().hex_encode()


## The body's outline (unit radius, heading +x) for ids with a shape; [] for the rest.
func outline_unit(id: StringName) -> PackedVector2Array:
	match id:
		&"chaser":
			var p := PackedVector2Array([Vector2(1.05, 0), Vector2(-0.75, 0.92)])
			p.append_array(MinimalArt.quad_pts(Vector2(-0.75, 0.92), Vector2(-0.5, 0), Vector2(-0.75, -0.92)))
			return p
		&"shooter":
			return MinimalArt.ngon(4, 1.02, 0.0)
		&"bomber":
			return MinimalArt.circle_pts(Vector2.ZERO, 0.86)
		&"lancer":
			return PackedVector2Array([Vector2(1.15, 0), Vector2(0, 0.6), Vector2(-0.95, 0.42), Vector2(-0.55, 0),
					Vector2(-0.95, -0.42), Vector2(0, -0.6)])
		&"splitter":
			var l := MinimalArt.arc_pts(Vector2(-0.06, 0), 0.84, PI * 0.5, PI * 1.5, 10)
			l.append_array(MinimalArt.arc_pts(Vector2(0.06, 0), 0.84, -PI * 0.5, PI * 0.5, 10))
			return l
		&"splitter_mini":
			var m := MinimalArt.arc_pts(Vector2(-0.08, 0), 1.09, PI * 0.5, PI * 1.5, 8)
			m.append_array(MinimalArt.arc_pts(Vector2(0.08, 0), 1.09, -PI * 0.5, PI * 0.5, 8))
			return m
		&"tank":
			return MinimalArt.ngon(6, 0.98, 0.0)
		&"hunter":
			var h := PackedVector2Array()
			for i in 8:
				var q := 0.4 if i % 2 else 1.0
				h.append(Vector2(cos(i * PI / 4.0), sin(i * PI / 4.0)) * q)
			return h
		&"player":
			return MinimalArt.rrect_pts(Rect2(-0.78, -0.92, 1.4, 1.84), 0.7)
		&"orbit_shard":
			return PackedVector2Array([Vector2(1, 0), Vector2(0, 0.57), Vector2(-1, 0), Vector2(0, -0.57)])
		&"gem":
			return PackedVector2Array([Vector2(0, -1), Vector2(0.78, -0.33), Vector2(0, 1), Vector2(-0.78, -0.33)])
		&"heal", &"weapon", &"mine", &"mine_armed", &"gate", &"blast", &"pop", &"elite":
			return MinimalArt.circle_pts(Vector2.ZERO, 0.9)
	return MinimalArt.rrect_pts(Rect2(-0.85, -0.85, 1.7, 1.7), 0.25)


## One pixel per grid cell: the shape filled with the accent (the morph's mosaic reads it).
func _raster(id: StringName) -> Image:
	var sz := Vector2i(_size.get(id, Vector2(16, 16)))
	sz = Vector2i(maxi(sz.x, 1), maxi(sz.y, 1))
	var img := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	if _tiles.has(id):
		img.fill(MinimalArt.WALL if id == &"wall" else MinimalArt.BG)
		return img
	img.fill(Color(0, 0, 0, 0))
	var poly := outline_unit(id)
	var r: float = _r[id]
	var c := Vector2(sz) * 0.5
	var col: Color = _acc[id]
	for y in sz.y:
		for x in sz.x:
			if Geometry2D.is_point_in_polygon((Vector2(x + 0.5, y + 0.5) - c) / r, poly):
				img.set_pixel(x, y, col)
	return img


# --- Drawing ---------------------------------------------------------------------------------------

func draw(ci: CanvasItem, id: StringName, at: Vector2, scale: float, frame := 0, tint := Color.WHITE) -> void:
	var dark := _paper()
	_paint(ci, id, at, scale, frame, tint, false)
	MinimalArt.use_kit(dark)


## M67: Minimal's world is always paper (a Minimal tape plays under Splat's dark UI kit): the kit
## goes to paper for the draw; returns whether it was dark, to put back after.
static func _paper() -> bool:
	var dark := MinimalArt.dark()
	MinimalArt.use_kit(false)
	return dark


## The hit flash and a telegraph's glow: the body's shape lifted toward white (the mockup's 45%
## lift; under reduce flashing a soft one only).
func draw_silhouette(ci: CanvasItem, id: StringName, at: Vector2, scale: float, frame := 0, tint := Color.WHITE) -> void:
	var dark := _paper()
	_paint(ci, id, at, scale, frame, Color(1, 1, 1, silhouette_alpha(tint.a)), true)
	MinimalArt.use_kit(dark)


## The white lift over a body for a flash of `a` (0..1): half of it, a quarter at most under
## reduce flashing.
static func silhouette_alpha(a: float) -> float:
	return minf(a * 0.5, 0.25) if SaveGame.reduce_flashing() else a * 0.5


## The kill's shards: 7, 4 under reduce flashing (the mockup's rule).
static func shard_count() -> int:
	return 4 if SaveGame.reduce_flashing() else 7


## A blast's first accent disc's peak alpha (never white; half under reduce flashing).
static func blast_flash() -> float:
	return 0.5 if SaveGame.reduce_flashing() else 0.9


## SkinMorph's mosaic (the accent in 4 x 4 cell blocks, as Pixel's) and its outline (the ink
## stroke alone).
func draw_morph(ci: CanvasItem, kind: StringName, id: StringName, at: Vector2, scale: float, tint := Color.WHITE) -> void:
	if kind == &"mosaic":
		super.draw_morph(ci, kind, id, at, scale, tint)
		return
	var r: float = _r.get(id, 7.0) * scale
	var pts := Transform2D(0.0, Vector2(r, r), 0.0, at) * outline_unit(id)
	var dark := _paper()
	MinimalArt.stroke(ci, pts, MinimalArt.a(MinimalArt.INK, tint.a), MinimalArt.STROKE)
	MinimalArt.use_kit(dark)


## The morph's last step: four teal ticks around the body (the adapter's sparkle).
func draw_sparkle(ci: CanvasItem, id: StringName, at: Vector2, scale: float, alpha: float) -> bool:
	var r: float = _r.get(id, 7.0) * scale
	var k := 1.0 - alpha
	var dark := _paper()
	var col := MinimalArt.a(MinimalArt.PLAYER, alpha)
	MinimalArt.use_kit(dark)
	for i in 4:
		var t := i * PI / 2.0 + PI / 4.0
		var p := at + Vector2(cos(t), sin(t)) * (r + 6.0 + k * 12.0)
		ci.draw_line(p - Vector2(4, 0), p + Vector2(4, 0), col, 1.5, true)
		ci.draw_line(p - Vector2(0, 4), p + Vector2(0, 4), col, 1.5, true)
	return true


func draw_tile(ci: CanvasItem, id: StringName, rect: Rect2, tint := Color.WHITE) -> void:
	var dark := _paper()
	_tile(ci, id, rect, tint)
	MinimalArt.use_kit(dark)


func _tile(ci: CanvasItem, id: StringName, rect: Rect2, tint: Color) -> void:
	match id:
		&"floor_a":
			_floor(ci, rect, tint)
		&"floor_b":
			return   # one paper floor
		&"wall":
			_slab(ci, rect, tint)
		&"standable":
			# The face you stand on: an ink rule with a teal band under it (rect: the face along x).
			ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3.0)), MinimalArt.a(MinimalArt.PLAYER, 0.85 * tint.a))
			ci.draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), MinimalArt.a(MinimalArt.INK, 0.6 * tint.a), 1.0)


func _floor(ci: CanvasItem, rect: Rect2, tint: Color) -> void:
	ci.draw_rect(rect, MinimalArt.a(MinimalArt.BG, tint.a))
	var t := 48.0
	var x := ceilf(rect.position.x / t) * t
	while x <= rect.end.x:
		var major := posmod(roundi(x / t), 4) == 0
		ci.draw_line(Vector2(x + 0.5, rect.position.y), Vector2(x + 0.5, rect.end.y),
				MinimalArt.a(MinimalArt.GRID_MAJOR if major else MinimalArt.GRID, tint.a), 1.0)
		x += t
	var y := ceilf(rect.position.y / t) * t
	while y <= rect.end.y:
		var major_y := posmod(roundi(y / t), 4) == 0
		ci.draw_line(Vector2(rect.position.x, y + 0.5), Vector2(rect.end.x, y + 0.5),
				MinimalArt.a(MinimalArt.GRID_MAJOR if major_y else MinimalArt.GRID, tint.a), 1.0)
		y += t


## A raised paper slab (the mockup's walls): one soft drop shadow, a 6 px front face for its
## thickness, a lighter top face with a white rule and a hairline ink edge.
func _slab(ci: CanvasItem, r: Rect2, tint: Color) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0:
		return
	var th := minf(6.0, r.size.y * 0.3)
	var rad := minf(5.0, minf(r.size.x, r.size.y) * 0.3)
	MinimalArt.soft_shadow(ci, r, rad, 0.2 * tint.a, 16.0, 7.0)
	MinimalArt.fill(ci, MinimalArt.rrect_pts(r, rad), MinimalArt.a(MinimalArt.WALL_SIDE, tint.a))
	MinimalArt.fill(ci, MinimalArt.rrect_pts(Rect2(r.position, Vector2(r.size.x, r.size.y - th)), rad), MinimalArt.a(MinimalArt.WALL, tint.a))
	if r.size.x > 14.0:
		ci.draw_line(r.position + Vector2(6, 1.5), Vector2(r.end.x - 6, r.position.y + 1.5), Color(1, 1, 1, 0.55 * tint.a), 1.0)
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), rad), MinimalArt.a(MinimalArt.INK, 0.38 * tint.a), 1.0)
	ci.draw_line(Vector2(r.position.x + 1, r.end.y - th + 0.5), Vector2(r.end.x - 1, r.end.y - th + 0.5),
			MinimalArt.a(MinimalArt.INK, 0.18 * tint.a), 1.0)


## The body's heading: the one set for this draw, else the owner's velocity (kept while it
## stands), else the aim of a player.
func _heading_of(ci: CanvasItem) -> float:
	if not is_nan(heading):
		return heading
	var host := ci.get_parent()
	var h: float = ci.get_meta(&"mn_heading", 0.0) if ci.has_meta(&"mn_heading") else 0.0
	if host != null:
		var v: Variant = host.get(&"velocity")
		if v is Vector2 and (v as Vector2).length() > 4.0:
			h = (v as Vector2).angle()
			ci.set_meta(&"mn_heading", h)
	return h


func _aim_of(ci: CanvasItem) -> float:
	if not is_nan(heading):
		return heading
	var host := ci.get_parent()
	if host != null:
		var aim := host.get_node_or_null(^"Aim") as Node2D
		if aim != null:
			return aim.global_rotation
	return 0.0


func _hit(ci: CanvasItem) -> float:
	return 1.0 if ci.has_method(&"is_flashing") and bool(ci.call(&"is_flashing")) else 0.0


func _t(id: StringName, frame: int) -> float:
	return float(frame) / _hz(id)


## Every id. `white` draws only the shape, lifted toward white (the silhouette).
func _paint(ci: CanvasItem, id: StringName, at: Vector2, scale: float, frame: int, tint: Color, white: bool) -> void:
	if not has(id):
		return
	var u := scale / float(BODY_SCALE)   # 1 at a body's native size (world px)
	var r: float = _r[id] * scale
	var t := _t(id, frame)
	var al := tint.a
	var s := String(id)
	if s.begins_with("shot_"):
		_shot(ci, id, at, u, al, white)
		return
	match id:
		&"player":
			_player(ci, at, r, u, al, white)
		&"aim_arrow", &"aim_arrow_diag":
			if not white:
				MinimalArt.ring(ci, at, 5.0 * u, MinimalArt.a(MinimalArt.PLAYER, 0.6 * al), 1.0)
				ci.draw_circle(at, 1.2 * u, MinimalArt.a(MinimalArt.PLAYER, 0.6 * al), true, -1.0, true)
		&"elite":
			if not white:
				MinimalArt.ring(ci, at, r * 0.92, MinimalArt.a(MinimalArt.GOLD, al), 2.0)
				MinimalArt.dashed_ring(ci, at, r * 0.92 + 5.0 * u, MinimalArt.a(MinimalArt.GOLD, 0.75 * al), 1.2, 3.0, 4.0, t * 12.0)
		&"gem", &"ammo", &"heal", &"battery", &"weapon", &"crate":
			_pickup(ci, id, at, u, t, al, white)
		&"blast":
			if not white:
				_blast(ci, at, r, float(frame) / (LIFE_FRAMES - 1), al)
		&"pop":
			if not white:
				_pop(ci, at, r, float(frame) / (LIFE_FRAMES - 1), al, ci.get(&"color"))
		&"particle":
			MinimalArt.shape(ci, Transform2D(0.0, Vector2(r, r), 0.0, at) * PackedVector2Array([Vector2(1, 0), Vector2(-0.6, 0.55), Vector2(-0.4, -0.6)]),
					MinimalArt.a(MinimalArt.INK_SOFT, al), MinimalArt.a(MinimalArt.INK, al), 1.0)
		&"gate":
			if not white:
				_gate(ci, at, r, t, al)
		&"mine", &"mine_armed":
			var armed := id == &"mine_armed"
			var on := armed and int(floor(t * 4.0)) % 2 == 0
			MinimalArt.disc(ci, at, 7.0 * u, MinimalArt.a(MinimalArt.ESHOT if on else MinimalArt.CARD, al) if not white else Color(1, 1, 1, al),
					MinimalArt.a(MinimalArt.INK, al * (0.0 if white else 1.0)), MinimalArt.STROKE)
			if not white:
				ci.draw_line(at + Vector2(-4, 0) * u, at + Vector2(4, 0) * u, MinimalArt.a(MinimalArt.INK, al), 1.2, true)
				ci.draw_line(at + Vector2(0, -4) * u, at + Vector2(0, 4) * u, MinimalArt.a(MinimalArt.INK, al), 1.2, true)
		MUZZLE:
			if not white and not SaveGame.reduce_flashing():
				for i in range(-1, 2):
					var b := i * 0.5
					ci.draw_line(at + Vector2(cos(b), sin(b)) * 2.0 * u - Vector2(4, 0) * u, at + Vector2(cos(b), sin(b)) * 7.0 * u - Vector2(4, 0) * u,
							MinimalArt.a(MinimalArt.PLAYER, 0.8 * al), 1.5, true)
		SPARK:
			if not white:
				var k := 1.0 - al
				for i in 4:
					var an := i * PI / 2.0 + 0.4
					var d := Vector2(cos(an), sin(an))
					ci.draw_line(at + d * (3.0 + k * 6.0) * u, at + d * (7.0 + k * 10.0) * u, MinimalArt.a(MinimalArt.INK, maxf(al, 0.3)), 1.5, true)
		&"ui_panel", &"ui_panel_lit":
			MinimalArt.panel(ci, Rect2(at - _size[id] * scale * 0.5, _size[id] * scale), 10.0, MinimalArt.CARD, id == &"ui_panel_lit")
		_:
			if _tiles.has(id):
				draw_tile(ci, id, Rect2(at - _size[id] * 0.5, _size[id]), tint)
			else:
				_enemy(ci, id, at, r, u, t, al, white)


func _enemy(ci: CanvasItem, id: StringName, at: Vector2, r: float, u: float, t: float, al: float, white: bool) -> void:
	var hd := _heading_of(ci)
	var hit := _hit(ci)
	var squash := hit * 0.6
	var breathe := 1.0 + 0.025 * sin(t * TAU)
	if not white:
		MinimalArt.fill(ci, MinimalArt.ellipse_pts(at + Vector2(1.5 * u, r * 0.9), r * 0.85, r * 0.28), MinimalArt.a(MinimalArt.SHADOW, 0.13 * al))
	var rot := hd if id in TURNS else (t * PI if id == &"hunter" else 0.0)
	var xf := Transform2D(rot, Vector2((1.0 + 0.22 * squash) * breathe * r, (1.0 - 0.2 * squash) / breathe * r), 0.0, at)
	var pts := xf * outline_unit(id)
	if white:
		MinimalArt.fill(ci, pts, Color(1, 1, 1, al))
		return
	var acc: Color = _acc[id]
	MinimalArt.shape(ci, pts, MinimalArt.a(acc, al), MinimalArt.a(MinimalArt.INK, al), MinimalArt.STROKE + squash * 1.2)
	var ink := MinimalArt.a(MinimalArt.INK, al)
	var er := MinimalArt.eye_r(r, u)
	var look := hd
	match id:
		&"chaser":
			_eye(ci, at + Vector2(cos(hd), sin(hd)) * r * 0.22, look, er, al)
		&"shooter":
			MinimalArt.stroke(ci, Transform2D(0.0, Vector2(r, r), 0.0, at) * MinimalArt.ngon(4, 0.62, 0.0), MinimalArt.a(MinimalArt.INK, 0.35 * al), 1.0)
			_eye(ci, at, look, er, al)
		&"splitter_mini":
			_eye(ci, at + Vector2(-r * 0.5, -r * 0.05), look, 2.2 * u, al)
			_eye(ci, at + Vector2(r * 0.5, -r * 0.05), look, 2.2 * u, al)
		&"bomber":
			_eye(ci, at + Vector2(-r * 0.05, r * 0.08), look, er, al)
			var fuse := PackedVector2Array([at + Vector2(r * 0.55, -r * 0.6)])
			fuse.append_array(MinimalArt.quad_pts(at + Vector2(r * 0.55, -r * 0.6), at + Vector2(r * 0.8, -r * 1.0), at + Vector2(r * 1.08, -r * 1.02)))
			MinimalArt.stroke(ci, fuse, ink, MinimalArt.STROKE, false)
			var on := int(floor(t * 4.0)) % 2 == 0
			ci.draw_circle(at + Vector2(r * 1.12, -r * 1.04), (2.6 if on else 1.6) * u, MinimalArt.a(MinimalArt.FUSE if on else MinimalArt.INK, al), true, -1.0, true)
			ci.draw_circle(at + Vector2(-r * 0.3, -r * 0.3), r * 0.18, Color(1, 1, 1, 0.55 * al), true, -1.0, true)
		&"splitter":
			_eye(ci, at + Vector2(-r * 0.42, -r * 0.08), look, er * 0.85, al)
			_eye(ci, at + Vector2(r * 0.42, -r * 0.08), look, er * 0.85, al)
		&"tank":
			_eye(ci, at + Vector2(-r * 0.3, -r * 0.18), look, er * 0.9, al)
			_eye(ci, at + Vector2(r * 0.3, -r * 0.18), look, er * 0.9, al)
			ci.draw_line(at + Vector2(-r * 0.55, r * 0.35), at + Vector2(r * 0.55, r * 0.35), MinimalArt.a(MinimalArt.INK, 0.35 * al), MinimalArt.STROKE, true)
		&"lancer":
			_eye(ci, at + Vector2(cos(hd), sin(hd)) * r * 0.3, look, er * 0.9, al)
		&"hunter":
			_eye(ci, at, look, er, al)
		&"orbit_shard":
			pass


func _eye(ci: CanvasItem, c: Vector2, look: float, er: float, al: float) -> void:
	MinimalArt.disc(ci, c, er, Color(1, 1, 1, al), MinimalArt.a(MinimalArt.INK, al), 1.2)
	ci.draw_circle(c + Vector2(cos(look), sin(look)) * er * 0.38, er * 0.5, MinimalArt.a(MinimalArt.INK, al), true, -1.0, true)


## The player (part_minimal.js drawPlayer): a teal capsule across the aim, an ink barrel, a light
## dome, a thin teal halo; the aim reticle is the aim_arrow's.
func _player(ci: CanvasItem, at: Vector2, r: float, u: float, al: float, white: bool) -> void:
	var aim := _aim_of(ci)
	var squash := _hit(ci) * 0.6
	var xf := Transform2D(aim, Vector2((1.0 - 0.18 * squash) * r, (1.0 + 0.2 * squash) * r), 0.0, at)
	var body := xf * outline_unit(&"player")
	if white:
		MinimalArt.fill(ci, body, Color(1, 1, 1, al))
		return
	MinimalArt.fill(ci, MinimalArt.ellipse_pts(at + Vector2(1.5 * u, r * 0.85), r * 0.95, r * 0.3), MinimalArt.a(MinimalArt.SHADOW, 0.15 * al))
	MinimalArt.ring(ci, at, r + 7.0 * u, MinimalArt.a(MinimalArt.PLAYER, 0.38 * al), 1.5)
	var d := Vector2(cos(aim), sin(aim))
	ci.draw_line(at + d * 4.0 * u, at + d * (r + 9.0 * u), MinimalArt.a(MinimalArt.INK, al), 3.5 * u, true)
	ci.draw_circle(at + d * (r + 9.0 * u), 1.75 * u, MinimalArt.a(MinimalArt.INK, al), true, -1.0, true)
	MinimalArt.shape(ci, body, MinimalArt.a(MinimalArt.PLAYER, al), MinimalArt.a(MinimalArt.INK, al), MinimalArt.STROKE)
	var dome := at + d.rotated(PI) * r * 0.08
	MinimalArt.disc(ci, dome, r * 0.38, MinimalArt.a(MinimalArt.PLAYER_LIGHT, al), MinimalArt.a(MinimalArt.INK, al), MinimalArt.STROKE)
	ci.draw_circle(at + d * r * 0.08, r * 0.11, MinimalArt.a(MinimalArt.INK, al), true, -1.0, true)


## Shots: the faction rule. Yours are teal and angular, theirs round coral rings (the sniper's
## needle for an enemy line). The node turns with its flight, so +x is the heading here.
func _shot(ci: CanvasItem, id: StringName, at: Vector2, u: float, al: float, white: bool) -> void:
	var s := String(id)
	var ink := MinimalArt.a(MinimalArt.INK, al)
	var acc := MinimalArt.a(MinimalArt.PSHOT, al)
	var xf := Transform2D(0.0, Vector2(u, u), 0.0, at)
	if white:
		ci.draw_circle(at, 5.0 * u, Color(1, 1, 1, al * 0.8), true, -1.0, true)
		return
	if s.ends_with("_enemy"):
		if s == "shot_line_enemy":
			ci.draw_line(xf * Vector2(-40, 0), xf * Vector2(-10, 0), MinimalArt.a(MinimalArt.ESHOT, 0.3 * al), 1.0, true)
			MinimalArt.shape(ci, xf * MinimalArt.rrect_pts(Rect2(-16, -3, 26, 6), 3.0), MinimalArt.a(MinimalArt.ESHOT, al), ink, 1.2)
			ci.draw_rect(Rect2(xf * Vector2(-8, -1), Vector2(12, 2) * u), Color(1, 1, 1, al))
			return
		ci.draw_circle(at, 5.5 * u, Color(1, 1, 1, al), true, -1.0, true)
		ci.draw_arc(at, 4.2 * u, 0.0, TAU, 20, MinimalArt.a(MinimalArt.ESHOT, al), 3.0 * u, true)
		ci.draw_arc(at, 6.2 * u, 0.0, TAU, 20, ink, 1.0, true)
		return
	match id:
		&"shot_dot_player":
			ci.draw_line(xf * Vector2(-22, 0), xf * Vector2(-6, 0), MinimalArt.a(MinimalArt.PSHOT, 0.25 * al), 1.0, true)
			MinimalArt.fill(ci, xf * _box(-9, -2, 14, 4), acc)
			MinimalArt.fill(ci, xf * _box(4, -2, 3.5, 4), ink)
		&"shot_cylinder_player":
			ci.draw_line(xf * Vector2(-34, 0), xf * Vector2(-10, 0), MinimalArt.a(MinimalArt.PSHOT, 0.3 * al), 1.0, true)
			MinimalArt.fill(ci, xf * _box(-12, -3.5, 18, 7), acc)
			MinimalArt.fill(ci, xf * _box(6, -3.5, 6, 7), ink)
		&"shot_fan_player":
			MinimalArt.shape(ci, xf * PackedVector2Array([Vector2(6, 0), Vector2(-4, 4), Vector2(-4, -4)]), acc, ink, 1.2)
		&"shot_line_player":
			MinimalArt.fill(ci, xf * _box(-14, -2.5, 24, 5), MinimalArt.a(MinimalArt.PSHOT, 0.9 * al))
			ci.draw_line(xf * Vector2(-14, -4.5), xf * Vector2(10, -4.5), ink, 1.0, true)
			ci.draw_line(xf * Vector2(-14, 4.5), xf * Vector2(10, 4.5), ink, 1.0, true)
			MinimalArt.fill(ci, xf * _box(8, -4.5, 4, 9), ink)
		&"shot_ball_player", &"shot_bomb_player", &"shot_cluster_player", &"shot_misfuse_player":
			var k := 0.7 if id == &"shot_cluster_player" else 1.0
			var kx := Transform2D(0.0, Vector2(u * k, u * k), 0.0, at)
			MinimalArt.fill(ci, kx * PackedVector2Array([Vector2(-8, -6), Vector2(-14, -9), Vector2(-12, 0), Vector2(-14, 9), Vector2(-8, 6)]), ink)
			var body := MinimalArt.INK_SOFT if id == &"shot_misfuse_player" else MinimalArt.PSHOT
			MinimalArt.shape(ci, kx * MinimalArt.ellipse_pts(Vector2.ZERO, 9, 6), MinimalArt.a(body, al), ink, 1.4)
			ci.draw_rect(Rect2(kx * Vector2(2, -2), Vector2(4, 2) * u * k), Color(1, 1, 1, al))
			if id == &"shot_misfuse_player":
				ci.draw_circle(kx * Vector2(10, -6), 2.0 * u, MinimalArt.a(MinimalArt.ESHOT, al), true, -1.0, true)
		&"shot_ring_player":
			MinimalArt.shape(ci, xf * PackedVector2Array([Vector2(7, 0), Vector2(0, 4), Vector2(-7, 0), Vector2(0, -4)]),
					MinimalArt.a(MinimalArt.PLAYER_LIGHT, al), ink, 1.3)
		&"shot_burst_player":
			MinimalArt.ring(ci, at, 6.0 * u, ink, 1.5)
			MinimalArt.ring(ci, at, 3.0 * u, acc, 2.0)
		&"shot_hole_player":
			MinimalArt.dashed_ring(ci, at, 7.0 * u, ink, 1.2, 3.0, 3.0)
			ci.draw_circle(at, 3.0 * u, acc, true, -1.0, true)
		&"shot_prism_player":
			ci.draw_line(xf * Vector2(-16, 0), xf * Vector2(-4, 0), MinimalArt.a(MinimalArt.PSHOT, 0.35 * al), 2.0, true)
			MinimalArt.shape(ci, xf * PackedVector2Array([Vector2(7, 0), Vector2(-5, 5), Vector2(-5, -5)]), MinimalArt.a(MinimalArt.PLAYER_LIGHT, al), ink, 1.2)
		&"shot_minigun_player":
			MinimalArt.fill(ci, xf * _box(-7, -1.5, 10, 3), acc)
			MinimalArt.fill(ci, xf * _box(3, -1.5, 2.5, 3), ink)
		_:
			MinimalArt.fill(ci, xf * _box(-9, -2, 14, 4), acc)
			MinimalArt.fill(ci, xf * _box(4, -2, 3.5, 4), ink)


static func _box(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])


## Pickups (part_minimal.js drawPickup): a bob, a soft shadow, one accent each, an ink stroke.
func _pickup(ci: CanvasItem, id: StringName, at: Vector2, u: float, t: float, al: float, white: bool) -> void:
	var bob := sin(t * PI * 2.0) * 2.0 * u
	var ink := MinimalArt.a(MinimalArt.INK, al)
	if not white:
		MinimalArt.fill(ci, MinimalArt.ellipse_pts(at + Vector2(0, 10 * u), (8.0 * u - bob * 0.5), 2.5 * u), MinimalArt.a(MinimalArt.SHADOW, 0.12 * al))
	var c := at + Vector2(0, bob - 2.0 * u)
	var xf := Transform2D(0.0, Vector2(u, u), 0.0, c)
	var acc: Color = MinimalArt.a(_acc.get(id, MinimalArt.GOLD), al)
	if white:
		ci.draw_circle(c, 10.0 * u, Color(1, 1, 1, al * 0.7), true, -1.0, true)
		return
	match id:
		&"gem":
			MinimalArt.shape(ci, xf * PackedVector2Array([Vector2(0, -9), Vector2(7, -3), Vector2(0, 9), Vector2(-7, -3)]), acc, ink)
			ci.draw_line(xf * Vector2(-7, -3), xf * Vector2(7, -3), Color(1, 1, 1, 0.7 * al), 1.0, true)
			ci.draw_line(xf * Vector2(-2.5, -3), xf * Vector2(0, 9), Color(1, 1, 1, 0.7 * al), 1.0, true)
		&"crate":
			MinimalArt.shape(ci, xf * MinimalArt.rrect_pts(Rect2(-11, -11, 22, 22), 3.0), acc, ink)
			MinimalArt.stroke(ci, xf * MinimalArt.rrect_pts(Rect2(-7, -7, 14, 14), 1.5), MinimalArt.a(MinimalArt.INK, 0.55 * al), 1.0)
			ci.draw_line(xf * Vector2(-7, 7), xf * Vector2(7, -7), MinimalArt.a(MinimalArt.INK, 0.55 * al), 1.0, true)
		&"heal":
			MinimalArt.disc(ci, c, 9.0 * u, acc, ink)
			ci.draw_rect(Rect2(xf * Vector2(-1.5, -5), Vector2(3, 10) * u), Color(1, 1, 1, al))
			ci.draw_rect(Rect2(xf * Vector2(-5, -1.5), Vector2(10, 3) * u), Color(1, 1, 1, al))
		&"ammo":
			for i in range(-1, 2):
				MinimalArt.shape(ci, xf * MinimalArt.rrect_pts(Rect2(i * 6 - 2.5, -8, 5, 16), 2.5), acc, ink)
		&"battery":
			MinimalArt.fill(ci, xf * MinimalArt.rrect_pts(Rect2(-2, -13, 4, 3), 1.0), ink)
			MinimalArt.shape(ci, xf * MinimalArt.rrect_pts(Rect2(-6, -10, 12, 20), 3.0), MinimalArt.a(MinimalArt.GEM, al), ink)
			ci.draw_rect(Rect2(xf * Vector2(-3.5, -5), Vector2(7, 2.5) * u), Color(1, 1, 1, al))
			ci.draw_rect(Rect2(xf * Vector2(-3.5, 0), Vector2(7, 2.5) * u), Color(1, 1, 1, al))
		_:   # a weapon: a card-coloured disc with a tiny blaster (its own glyph is drawn above it)
			MinimalArt.disc(ci, c, 12.5 * u, MinimalArt.a(MinimalArt.CARD, al), ink)
			MinimalArt.shape(ci, xf * MinimalArt.rrect_pts(Rect2(-7.5, -4.5, 13, 5.5), 1.5), MinimalArt.a(MinimalArt.PLAYER, al), ink, 1.2)
			MinimalArt.shape(ci, xf * MinimalArt.rrect_pts(Rect2(-6, 0.5, 4.5, 6), 1.2), MinimalArt.a(MinimalArt.PLAYER, al), ink, 1.2)
			MinimalArt.fill(ci, xf * _box(5.5, -3.5, 2.5, 3.5), ink)


## A blast (part_minimal.js drawBlast): an accent disc for its first moments (half under reduce
## flashing, never white), an accent ring easing out, a thinner one behind, six dash rays.
func _blast(ci: CanvasItem, at: Vector2, r: float, k: float, al: float) -> void:
	var e := 1.0 - pow(1.0 - k, 3.0)
	var col := MinimalArt.a(_acc.get(&"blast", MinimalArt.WARM), al)
	var R := maxf(r, 8.0)
	if k < 0.18:
		ci.draw_circle(at, R * 0.5, MinimalArt.a(col, blast_flash() * (1.0 - k / 0.18)), true, -1.0, true)
	ci.draw_arc(at, 6.0 + R * e * 0.9, 0.0, TAU, 32, MinimalArt.a(col, 0.95 * (1.0 - k)), 2.5 * (1.0 - k) + 0.8, true)
	var k2 := clampf((k - 0.13) / 0.87, 0.0, 1.0)
	if k2 > 0.0:
		ci.draw_arc(at, 4.0 + R * 0.65 * (1.0 - pow(1.0 - k2, 3.0)), 0.0, TAU, 28, MinimalArt.a(col, 0.85 * (1.0 - k2)), 1.5, true)
	for i in 6:
		var an := i * PI / 3.0 + PI / 6.0 + (_hash(i * 7 + 3) - 0.5) * 0.35
		var r0 := R * (0.5 + 0.45 * e)
		var r1 := r0 + 14.0 * (1.0 - k) + 1.0
		var d := Vector2(cos(an), sin(an))
		ci.draw_line(at + d * r0, at + d * r1, MinimalArt.a(col, 1.0 - k), 3.0, true)


## A kill (the adapter's kill blast with part_minimal.js drawShatter): triangle shards of the
## body's accent flying out and falling, a thin ring (4 shards under reduce flashing).
func _pop(ci: CanvasItem, at: Vector2, r: float, k: float, al: float, body: Variant) -> void:
	var col: Color = body if body is Color else MinimalArt.INK_SOFT
	col.a = 1.0
	var n := shard_count()
	var rr := maxf(r, 6.0)
	var ease := 1.0 - pow(1.0 - k, 3.0)
	ci.draw_arc(at, rr * (0.6 + 0.8 * ease), 0.0, TAU, 28, MinimalArt.a(col, 0.8 * (1.0 - k) * al), 1.5, true)
	for i in n:
		var an := i * TAU / n + _hash(i * 3 + 1) * 0.8
		var dist := (6.0 + 24.0 * _hash(i * 5 + 2)) * ease + rr * 0.3
		var sz := rr * (0.3 + 0.25 * _hash(i * 7 + 4)) * (1.0 - k * 0.6)
		var p := at + Vector2(cos(an), sin(an)) * dist + Vector2(0, 14.0 * k * k)
		var xf := Transform2D(an + k * (_hash(i * 11 + 5) - 0.5) * 8.0, Vector2(sz, sz), 0.0, p)
		var tri := xf * PackedVector2Array([Vector2(1, 0), Vector2(-0.6, 0.55), Vector2(-0.4, -0.6)])
		MinimalArt.shape(ci, tri, MinimalArt.a(col, (1.0 - k) * al), MinimalArt.a(MinimalArt.INK, (1.0 - k) * al), 1.2)


## The exit gate: a teal disc with an ink ring and a dashed ring turning inside it.
func _gate(ci: CanvasItem, at: Vector2, r: float, t: float, al: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * PI * 2.0)
	ci.draw_circle(at, r, MinimalArt.a(MinimalArt.PLAYER, (0.1 + 0.06 * pulse) * al), true, -1.0, true)
	MinimalArt.ring(ci, at, r, MinimalArt.a(MinimalArt.INK, al), MinimalArt.STROKE)
	MinimalArt.ring(ci, at, r - 4.0, MinimalArt.a(MinimalArt.PLAYER, 0.8 * al), 2.0)
	var phase := 0.0 if SaveGame.reduce_flashing() else t * 20.0
	MinimalArt.dashed_ring(ci, at, r * 0.6, MinimalArt.a(MinimalArt.PLAYER, 0.7 * al), 1.5, 5.0, 5.0, phase)


## A stable 0..1 hash of an integer (the blast rays, the shards): no RNG.
static func _hash(n: int) -> float:
	var s := sin(n * 127.1 + 311.7) * 43758.5453
	return s - floorf(s)
