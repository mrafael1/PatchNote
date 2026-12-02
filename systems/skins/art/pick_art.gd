class_name PickArt
extends RefCounted
## M64.16 (owner: "a genre icon per path", "a game cartridge"): the three genre icons (ARCADE two
## cards, SURVIVAL a revolver's cylinder, AUTO a gem inside a turning ring) and the game cartridge the
## player drops enemies and a genre into, drawn in code in every look from the same shapes:
##   pixel    fat pixels on a grid, an ink outline one pixel wide
##   minimal  smooth vector shapes with one ink rule
##   splat    clusters of soft splats, no outline
##   off      FLAT: plain shapes
## Colours are CountArt's per-look table (one kit for the drawn-in-code pieces). Presentation only: no
## RNG, no clock of its own (the caller passes `t`, 0 under reduce flashing), no Tuning, no rules.

const PIXEL := &"pixel"
const MINIMAL := &"minimal"
const SPLAT := &"splat"
const OFF := &"off"

const GENRES: Array[StringName] = [&"arsenal", &"survival", &"auto"]


## The look that is on (OFF: the flat shapes, or `--skins=off`).
static func look() -> StringName:
	if Skins.disabled or Skins.current == null:
		return OFF
	if Skins.current is MinimalSkin:
		return MINIMAL
	if Skins.current is SplatSkin:
		return SPLAT
	return PIXEL


static func col(lk: StringName, role: String) -> Color:
	return CountArt.col(lk, role)


## The grid unit of a Pixel shape of radius R (whole px).
static func unit(lk: StringName, R: float) -> float:
	return maxf(2.0, roundf(R / 9.0)) if lk == PIXEL else (maxf(3.0, roundf(R / 6.0)) if lk == SPLAT else 1.0)


static func _circle(c: Vector2, r: float, n := 14) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out


static func _rect(r: Rect2, turn := 0.0) -> PackedVector2Array:
	var c := r.get_center()
	var out := PackedVector2Array()
	for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		out.append(c + (p - c).rotated(turn))
	return out


## One filled shape (`pts` in units of R around `at`), in look `lk`: `fill`, and `line` as its outline
## where the look has one.
static func shape(ci: CanvasItem, lk: StringName, at: Vector2, R: float, pts: PackedVector2Array, fill: Color, line: Color) -> void:
	var world := PackedVector2Array()
	for p in pts:
		world.append(at + p * R)
	match lk:
		MINIMAL:
			ci.draw_colored_polygon(world, fill)
			world.append(world[0])
			ci.draw_polyline(world, line, maxf(1.5, R / 22.0), true)
		OFF:
			ci.draw_colored_polygon(world, fill)
		_:
			var u := unit(lk, R)
			var lo := world[0]
			var hi := world[0]
			for p in world:
				lo = lo.min(p)
				hi = hi.max(p)
			var x0 := floorf((lo.x - at.x) / u)
			var x1 := ceilf((hi.x - at.x) / u)
			var y0 := floorf((lo.y - at.y) / u)
			var y1 := ceilf((hi.y - at.y) / u)
			var cells: Array[Vector2] = []
			var y := y0
			while y <= y1:
				var x := x0
				while x <= x1:
					var cell := at + Vector2(x, y) * u
					if Geometry2D.is_point_in_polygon(cell + Vector2(u, u) * 0.5, world):
						cells.append(cell)
					x += 1.0
				y += 1.0
			if lk == SPLAT:
				for cell in cells:
					ci.draw_circle(cell + Vector2(u, u) * 0.5, u * 1.25, Color(fill, 0.34))
				for cell in cells:
					ci.draw_circle(cell + Vector2(u, u) * 0.5, u * 0.55, Color(fill, 0.8))
				return
			for cell in cells:   # the ink outline: the same cells one step out, under the fill
				ci.draw_rect(Rect2(cell - Vector2(u, u), Vector2(u, u) * 3.0), line)
			for cell in cells:
				ci.draw_rect(Rect2(cell, Vector2(u, u)), fill)


## Genre `id`'s icon (&"arsenal", &"survival", &"auto") centred on `at`, radius `R` px, at time `t`.
static func draw_genre(ci: CanvasItem, lk: StringName, id: StringName, at: Vector2, R: float, t := 0.0) -> void:
	var ink := col(lk, "ink")
	match id:
		&"arsenal":
			# Two cards: the one waiting behind, tilted; the one in hand in front, a gold pip on it.
			var fan := 0.05 * sin(t * 2.0)
			shape(ci, lk, at, R, _rect(Rect2(-0.62, -0.78, 0.86, 1.3), -0.32 - fan), col(lk, "suit"), ink)
			shape(ci, lk, at, R, _rect(Rect2(-0.24, -0.66, 0.9, 1.36), 0.14 + fan), col(lk, "paper"), ink)
			var pip := Vector2(0.2, 0.02).rotated(0.14 + fan)
			shape(ci, lk, at + pip * R, R, PackedVector2Array([Vector2(0, -0.3), Vector2(0.22, 0), Vector2(0, 0.3), Vector2(-0.22, 0)]),
					col(lk, "eye"), ink)
		&"survival":
			# A revolver's cylinder, seen from the back: six chambers, loaded ones gold.
			var turn := t * 0.6
			shape(ci, lk, at, R, _circle(Vector2.ZERO, 0.92, 18), col(lk, "frame"), ink)
			for i in 6:
				var c := Vector2.from_angle(turn + TAU * i / 6.0) * 0.56
				shape(ci, lk, at, R, _circle(c, 0.2, 8), col(lk, "gold") if i < 4 else col(lk, "void"), ink)
			shape(ci, lk, at, R, _circle(Vector2.ZERO, 0.13, 8), col(lk, "lo"), ink)
		_:
			# A gem in the middle; four shots turning around it by themselves.
			var spin := t * 1.4
			for i in 4:
				var c := Vector2.from_angle(spin + TAU * i / 4.0) * 0.76
				shape(ci, lk, at, R, _circle(c, 0.15, 8), col(lk, "gold"), ink)
			shape(ci, lk, at, R, PackedVector2Array([Vector2(0, -0.6), Vector2(0.44, -0.18), Vector2(0.3, 0.5), Vector2(-0.3, 0.5),
					Vector2(-0.44, -0.18)]), col(lk, "xp"), ink)
			shape(ci, lk, at, R, PackedVector2Array([Vector2(0, -0.36), Vector2(0.2, -0.12), Vector2(-0.2, -0.12)]), col(lk, "white"), col(lk, "xp"))


## The cartridge's parts inside `r` (the caller's px): {body, label, teeth: Array[Rect2]}.
static func cartridge_parts(r: Rect2) -> Dictionary:
	var w := r.size.x
	var h := r.size.y
	var label := Rect2(r.position + Vector2(w * 0.08, h * 0.12), Vector2(w * 0.84, h * 0.56))
	var teeth: Array[Rect2] = []
	for i in 7:
		teeth.append(Rect2(r.position + Vector2(w * (0.2 + 0.09 * i), h * 0.88), Vector2(w * 0.05, h * 0.12)))
	return {"body": Rect2(r.position, Vector2(w, h * 0.88)), "label": label, "teeth": teeth}


## A plain box in look `lk`: `fill`, and `line` around it where the look has an outline.
static func box(ci: CanvasItem, lk: StringName, r: Rect2, fill: Color, line: Color, u := 3.0) -> void:
	match lk:
		MINIMAL:
			ci.draw_rect(r, fill)
			ci.draw_rect(r, line, false, 1.5)
		SPLAT:
			ci.draw_rect(r.grow(u), Color(line, 0.3))
			ci.draw_rect(r, Color(fill, 0.85))
		OFF:
			ci.draw_rect(r, fill)
		_:
			ci.draw_rect(r.grow(u), line)
			ci.draw_rect(r, fill)


## The game cartridge in `r`: its body, the label the picks sit on, the grip lines and the connector's
## teeth. `lit`: a piece is held over it (a gold rim).
static func draw_cartridge(ci: CanvasItem, lk: StringName, r: Rect2, lit: bool) -> void:
	var parts := cartridge_parts(r)
	var b: Rect2 = parts.body
	var ink := col(lk, "gold") if lit else col(lk, "ink")
	var u := maxf(2.0, roundf(r.size.x / 60.0))
	var neck := Rect2(Vector2(b.position.x + b.size.x * 0.14, b.end.y - 1.0), Vector2(b.size.x * 0.72, r.end.y - b.end.y + 1.0))
	box(ci, lk, neck, col(lk, "panel"), ink, u)
	for t: Rect2 in parts.teeth:
		ci.draw_rect(t, col(lk, "gold_lo"))
	box(ci, lk, b, col(lk, "frame"), ink, u)
	# The shoulders: two notches cut out of the top corners.
	for x: float in [b.position.x - u, b.end.x - b.size.x * 0.08 + u]:
		ci.draw_rect(Rect2(Vector2(x, b.position.y - u), Vector2(b.size.x * 0.08, b.size.y * 0.07 + u)), col(lk, "void") if lk == OFF else ink)
	box(ci, lk, parts.label, col(lk, "panel"), ink, u)
	for i in 3:   # the grip lines under the label
		var y := b.position.y + b.size.y * (0.82 + 0.055 * i)
		ci.draw_rect(Rect2(Vector2(b.position.x + b.size.x * 0.3, y), Vector2(b.size.x * 0.4, maxf(2.0, b.size.y * 0.02))), col(lk, "panel"))
