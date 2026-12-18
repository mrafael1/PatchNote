class_name KitPsu
extends RefCounted
## M159c (mockup v60, owner 2026-12-18): POWER SUPPLY's art, the variant of THE BOARD's slot (shown
## as STAGE 2). Its room: the board's room with a floor of black steel plates (a dark seam, a lit
## edge, a rivet in each corner, alternate plates a step apart), a band of yellow and black hazard
## stripes round the floor's edge (broken at the doors), dark walls with amber status lamps on the
## north face; its blocks transformer coils (copper windings round an iron core, steel fins on both
## ends); its props a steel fuse box and a copper coil spool. ARC's capacitors (blue cans with a
## scored silver top) and the arc itself are drawn here too (capacitor, arc_points).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
const STRIPE := 5      ## the hazard band's width, art px
static var _tiles := {}


## A colour of the board's kit as the supply wears it: the floor and the walls in psu steel.
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("psu", i)
		"brick":
			return KitArt.c("psu", mini(4, i)) if face else KitArt.c("psu", clampi(i - 1, 0, 4))
	return c


static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, face))
	_tiles[name] = b
	return b


## An interior block: a transformer coil (copper windings round an iron core, fins at both ends).
static func block(tw: int, thh: int) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var fin := KitArt.ramp("fin")
	var o := KitArt.ramp("orange")
	var b := KitBuf.new(w, h)
	b.rect(0, 0, w, h, KitArt.ink()).rect(1, 1, w - 2, h - 2, fin[1])
	b.rect(1, 1, w - 2, 1, fin[3]).rect(1, h - 2, w - 2, 1, fin[0])
	for j in range(4, h - 3):
		b.rect(8, j, w - 16, 1, o[3] if j % 3 == 0 else (o[2] if j % 3 == 1 else o[1]))
	b.rect(8, 4, 1, h - 7, KitArt.ink()).rect(w - 9, 4, 1, h - 7, KitArt.ink())
	for k in range(2, 7, 2):
		b.rect(k, 3, 1, h - 6, fin[2]).rect(w - 1 - k, 3, 1, h - 6, fin[2])
	return b


static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var f := KitArt.ramp("psu")
	var i0 := KitArt.ink()
	var x1 := (cols - 1) * T
	var y1 := (rows - 1) * T
	for r in range(2, rows - 1):
		for c in range(1, cols - 1):
			b.blit(tile(KitArt._floor_name(c, r, salt)), c * T, r * T)
	for c in cols:
		b.blit(tile("wall_top"), c * T, 0)
	for c in range(1, cols - 1):
		b.blit(tile(KitArt._face_name(c, 1, salt)), c * T, T)
		b.blit(tile("wall_top_s"), c * T, y1)
	for r in range(2, rows - 1):
		b.blit(tile("wall_top_w"), 0, r * T)
		b.blit(tile("wall_top_e"), x1, r * T)
	b.blit(tile("wall_corner_nw"), 0, T).blit(tile("wall_corner_ne"), x1, T)
	b.blit(tile("wall_corner_sw"), 0, y1).blit(tile("wall_corner_se"), x1, y1)
	var mc := KitArt.door_col(cols)
	var mr := KitArt.door_row(rows)
	var n_span := Vector2i(mc * T - 6, mc * T + 38) if "n" in doors else Vector2i(-1, -1)
	# The steel plates: a seam, a lit edge, a rivet in each corner; alternate plates a step apart.
	for r in range(2, rows - 1):
		for c in range(1, cols - 1):
			var px := c * T
			var py := r * T
			b.rect(px, py, T, T, f[1] if (c + r) % 2 == 1 else f[2])
			b.rect(px, py, T, 1, f[0]).rect(px, py, 1, T, f[0])
			b.rect(px + 1, py + 1, T - 1, 1, f[3]).rect(px + 1, py + 1, 1, T - 1, f[3])
			for q: Array in [[3, 3], [12, 3], [3, 12], [12, 12]]:
				b.put(px + q[0], py + q[1], f[4])
	# The hazard band round the floor's edge, broken at the doors.
	var g := KitArt.c("gold", 2)
	var fx0 := T
	var fy0 := 2 * T
	var fx1 := x1
	var fy1 := y1
	var gaps := {}
	if "w" in doors:
		gaps["w"] = Vector2i(mr * T - 2, mr * T + 34)
	if "e" in doors:
		gaps["e"] = Vector2i(mr * T - 2, mr * T + 34)
	if "s" in doors:
		gaps["s"] = Vector2i(mc * T - 2, mc * T + 34)
	if "n" in doors:
		gaps["n"] = Vector2i(mc * T - 2, mc * T + 34)
	for y in range(fy0, fy1):
		for x in range(fx0, fx1):
			var band := ""
			if y < fy0 + STRIPE:
				band = "n"
			elif y >= fy1 - STRIPE:
				band = "s"
			elif x < fx0 + STRIPE:
				band = "w"
			elif x >= fx1 - STRIPE:
				band = "e"
			if band == "":
				continue
			if gaps.has(band):
				var along := x if band == "n" or band == "s" else y
				var gp: Vector2i = gaps[band]
				if along >= gp.x and along < gp.y:
					continue
			b.put(x, y, g if ((x + y) / 4) % 2 == 0 else i0)
	# The north face: amber status lamps in ink slots, every third lit.
	for x in range(T + 2, x1 - 8, 10):
		if x + 8 > n_span.x and x < n_span.y:
			continue
		b.rect(x, T + 4, 6, 8, i0).rect(x + 1, T + 5, 4, 1, KitArt.c("gold", 2) if (x / 10) % 3 == 0 else KitArt.c("grey", 1))
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, (cols - 2) * T, 4, sh).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, sh)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		var bw: int = q[2] * T
		var bh: int = q[3] * T
		for i in 4:
			b.tint(bx + bw + i, by + i + 1, 1, bh - i - 1, sh).tint(bx + i + 1, by + bh + i, bw + 3 - i, 1, sh)
		b.blit(block(q[2], q[3]), bx, by)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, i0).rect(mc * T + 32, T, 1, T, i0)
	return b


static func dress(g: KitBuf, _cols: int, _rows: int, props: Array, _salt: int, _kind: String) -> Array[int]:
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## A supply floor prop in stage 1's footprint: a crate is a steel fuse box (a gold warning stripe),
## a canister a copper coil spool.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var f := KitArt.ramp("fin")
	var i0 := KitArt.ink()
	if kind.begins_with("crate"):
		g.tint(x + 2, y + 15, 17, 3, KitArt.SHADE)
		g.rect(x, y - 1, 17, 18, i0).rect(x + 1, y, 15, 16, f[1]).rect(x + 1, y, 15, 1, f[3])
		g.rect(x + 3, y + 3, 11, 8, f[0]).rect(x + 4, y + 4, 9, 6, f[2])
		for i in 3:
			g.rect(x + 5 + i * 3, y + 5, 1, 4, KitArt.c("cyan", 3) if kind == "crate_cyan" and i == 1 else i0)
		g.rect(x + 1, y + 13, 15, 2, KitArt.c("gold", 2))
		return
	var o := KitArt.ramp("orange")
	g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
	g.rect(x, y + 1, 10, 14, i0).rect(x + 1, y + 2, 8, 2, f[3]).rect(x + 1, y + 12, 8, 2, f[2])
	for j in range(4, 12):
		g.rect(x + 2, y + j, 6, 1, o[3] if j % 2 == 0 else o[1])


## A wall detail in a bare north-wall slot (24 px at `x`, the face from y 16): a voltage plate,
## a breaker row, a cable gland.
static func wall_bit(g: KitBuf, x: int, pick: int) -> void:
	var i0 := KitArt.ink()
	match pick:
		0:
			g.rect(x + 5, 18, 14, 10, i0).rect(x + 6, 19, 12, 8, KitArt.c("gold", 2))
			g.rect(x + 11, 20, 2, 3, i0).rect(x + 10, 22, 2, 2, i0).rect(x + 12, 23, 2, 3, i0)
		1:
			g.rect(x + 3, 19, 18, 9, i0)
			for i in 4:
				g.rect(x + 4 + i * 4, 20, 3, 7, KitArt.c("fin", 2)).rect(x + 5 + i * 4, 21 + (i % 2) * 3, 1, 2, i0)
		_:
			g.rect(x + 8, 20, 8, 8, i0).rect(x + 9, 21, 6, 6, KitArt.c("fin", 1)).rect(x + 11, 23, 2, 2, KitArt.c("orange", 2))


# --- ARC: the capacitors and the arc ---------------------------------------------------------------

## A capacitor (12 x 16 art px, its foot at y 15): a blue can, a scored silver top. `lit`: charging
## (the top white, three sparks over it); `burst`: shot open (split, dark, no top).
static func capacitor(lit := false, burst := false) -> KitBuf:
	var b := KitBuf.new(12, 17)
	var c := KitArt.ramp("cyan")
	var gr := KitArt.ramp("grey")
	var i0 := KitArt.ink()
	b.tint(0, 14, 12, 3, KitArt.SHADE)
	if burst:
		b.rect(1, 9, 10, 6, i0).rect(2, 10, 3, 4, c[0]).rect(7, 10, 3, 4, c[0]).rect(5, 8, 2, 7, i0)
		b.put(3, 8, gr[2]).put(8, 7, gr[2])
		return b
	b.rect(1, 3, 10, 12, i0).rect(2, 4, 8, 10, c[0]).rect(2, 5, 2, 9, c[1]).rect(8, 6, 2, 8, gr[2])
	b.rect(1, 3, 10, 3, gr[3]).rect(5, 4, 2, 1, gr[1]).rect(2, 4, 8, 1, KitArt.WHITE if lit else gr[4])
	if lit:
		b.put(1, 1, c[4]).put(10, 1, c[4]).put(6, 0, c[4])
	return b


## The arc's jagged points from `a` to `b` (world px): ten steps, each one off the line by up to
## `amp`, from `phase` (a time step: the same phase, the same zigzag).
static func arc_points(a: Vector2, b: Vector2, phase: int, amp: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := (b - a).normalized().orthogonal()
	out.append(a)
	for i in range(1, 10):
		var h := KitArt.hash3(phase, i, 733)
		out.append(a.lerp(b, i / 10.0) + n * (float(h % 21) / 10.0 - 1.0) * amp)
	out.append(b)
	return out
