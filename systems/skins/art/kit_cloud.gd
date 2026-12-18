class_name KitCloud
extends RefCounted
## M159b (mockup v60, owner 2026-12-18): THE CLOUD's art, the variant of THE NETWORK's slot (shown
## as STAGE 6), the run's one bright stage (owner: keep it bright; shots and enemies keep their
## ink outlines). Its room: the board's room with a sky-blue floor in 32 px checks (a dark line and a
## light one between them, a glint here and there), walls of white cloud (puffs along the north
## face); its blocks floating white server cabinets (unit rows, cyan and lime LEDs, their shadow cast
## low because they hover); its props a small floating server unit and a white data drum. DRIFT's
## cloud banks are drawn here too (bank).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
const HOVER := 4      ## art px a cabinet floats over its footprint (its shadow stays down)
static var _tiles := {}


## A colour of the board's kit as the cloud wears it: the floor in sky, the walls in cloud.
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("sky", i)
		"brick":
			return KitArt.c("cloud", i) if face else KitArt.c("cloud", clampi(i + 1, 0, 4))
	return c


## A board tile in the cloud's colours (kept).
static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, face))
	_tiles[name] = b
	return b


## An interior block: a white server cabinet floating HOVER px up, its shadow on the floor below.
static func block(tw: int, thh: int) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var k := KitArt.ramp("cloud")
	var b := KitBuf.new(w, h)
	b.tint(4, h - 6, w - 4, 6, KitArt.SHADE)
	var bh := h - HOVER
	b.rect(0, 0, w, bh, KitArt.ink()).rect(1, 1, w - 2, bh - 2, k[2])
	b.rect(1, 1, w - 2, 1, k[4]).rect(1, 1, 1, bh - 2, k[3]).rect(w - 2, 2, 1, bh - 3, k[0]).rect(2, bh - 2, w - 3, 1, k[0])
	var n := 0
	for y in range(5, bh - 4, 5):
		b.rect(3, y, w - 6, 3, k[1]).rect(3, y, w - 6, 1, k[0])
		b.put(w - 5, y + 1, KitArt.c("cyan", 3) if n % 2 == 0 else KitArt.c("lime", 3))
		n += 1
	return b


## A whole room in THE CLOUD, the same layout as KitArt.room.
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var f := KitArt.ramp("sky")
	var cl := KitArt.ramp("cloud")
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
	var n_span := Vector2i(mc * T - 6, mc * T + 38) if "n" in doors else Vector2i(-1, -1)
	# The sky floor: 32 px checks, a dark line and a light one at each seam, a glint now and then.
	var fx0 := T
	var fy0 := 2 * T
	var fw := (cols - 2) * T
	var fh := (rows - 3) * T
	for y in range(fy0, fy0 + fh):
		for x in range(fx0, fx0 + fw):
			var lx := x - fx0
			var ly := y - fy0
			var col: Color = f[2] if ((lx / 32 + ly / 32) % 2) == 1 else f[3]
			if lx % 32 == 0 or ly % 32 == 0:
				col = f[1]
			elif lx % 32 == 1 or ly % 32 == 1:
				col = f[4] if ((lx / 32 + ly / 32) % 2) == 0 else f[3]
			b.put(x, y, col)
	for cy in range(fy0 + 12, fy0 + fh - 8, 32):
		for cx in range(fx0 + 12, fx0 + fw - 8, 32):
			if KitArt.hash3(cx + salt * 17, cy, 83) % 5 == 0:
				b.rect(cx, cy + 2, 5, 1, f[4]).rect(cx + 2, cy, 1, 5, f[4]).put(cx + 2, cy + 2, KitArt.WHITE)
	# The north face: puffs of cloud along it (off the north door).
	for x in range(T, x1 - 6, 18):
		if x + 16 > n_span.x and x < n_span.y:
			continue
		_disc(b, x + 8, T + 7, 7, cl[3])
		_disc(b, x + 6, T + 5, 4, cl[4])
	# Contact shadows, lighter than the dark stages' (a bright floor).
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, fw, 3, sh).tint(T, 2 * T + 3, 3, fh - 3, sh)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		b.tint(bx + 6, by + int(q[3]) * T, int(q[2]) * T - 4, 4, sh)
		b.blit(block(q[2], q[3]), bx, by)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, KitArt.ink()).rect(mc * T + 32, T, 1, T, KitArt.ink())
	return b


static func _disc(b: KitBuf, cx: int, cy: int, r: int, col: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				b.put(x, y, col)


## Dresses a baked cloud room in place: the stage's floor props. Returns no racks.
static func dress(g: KitBuf, _cols: int, _rows: int, props: Array, _salt: int, _kind: String) -> Array[int]:
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## A cloud floor prop in the same footprint as stage 1's: a crate is a small floating server unit
## (its shadow low), a canister a white data drum with a cyan band.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var k := KitArt.ramp("cloud")
	var i0 := KitArt.ink()
	if kind.begins_with("crate"):
		g.tint(x + 3, y + 15, 15, 3, KitArt.SHADE)
		g.rect(x, y - 3, 17, 16, i0).rect(x + 1, y - 2, 15, 14, k[2]).rect(x + 1, y - 2, 15, 1, k[4])
		for j in 3:
			g.rect(x + 2, y + 1 + j * 4, 10, 2, k[1])
			g.put(x + 13, y + 1 + j * 4, KitArt.c("cyan", 3) if (j % 2 == 0) != (kind == "crate_cyan") else KitArt.c("lime", 3))
		return
	g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
	g.rect(x, y + 1, 10, 14, i0).rect(x + 1, y + 2, 8, 12, k[3]).rect(x + 1, y + 2, 8, 2, k[4]).rect(x + 7, y + 4, 2, 10, k[1])
	g.rect(x + 1, y + 8, 8, 2, KitArt.c("cyan", 2) if kind != "can_orange" else KitArt.c("gold", 2))


## A wall detail in a bare north-wall slot (24 px at `x`, the face from y 16): a status lamp
## cluster, a white uplink antenna, a cyan cloud sticker.
static func wall_bit(g: KitBuf, x: int, pick: int) -> void:
	var i0 := KitArt.ink()
	match pick:
		0:
			g.rect(x + 6, 20, 12, 6, i0)
			for i in 3:
				g.rect(x + 7 + i * 4, 21, 2, 4, [KitArt.c("lime", 3), KitArt.c("cyan", 3), KitArt.c("lime", 1)][i])
		1:
			# An uplink dish on a short mast: a bowl, its feed lit.
			g.rect(x + 11, 24, 2, 6, i0).rect(x + 8, 29, 8, 1, i0)
			g.rect(x + 6, 18, 12, 2, i0).rect(x + 7, 20, 10, 2, i0).rect(x + 9, 22, 6, 2, i0)
			g.rect(x + 7, 18, 10, 1, KitArt.c("cloud", 4)).rect(x + 8, 20, 8, 1, KitArt.c("cloud", 3)).rect(x + 10, 22, 4, 1, KitArt.c("cloud", 2))
			g.put(x + 12, 16, KitArt.c("cyan", 4)).put(x + 12, 17, KitArt.c("cyan", 2))
		_:
			g.rect(x + 5, 21, 14, 7, i0).rect(x + 6, 22, 12, 5, KitArt.c("cyan", 2))
			_disc(g, x + 10, 24, 2, KitArt.WHITE)
			_disc(g, x + 13, 23, 2, KitArt.WHITE)


# --- DRIFT: a cloud bank --------------------------------------------------------------------------

## A cloud bank `w` x `h` art px from its `seed`: nine lobes, white on top, its edge dithered.
static func bank(seed_n: int, w: int, h: int) -> KitBuf:
	var b := KitBuf.new(w, h)
	var k := KitArt.ramp("cloud")
	var cx := w / 2.0
	var cy := h / 2.0
	var rx := w / 2.8
	var ry := h / 3.2
	var lobes: Array = []
	for i in 9:
		var h1 := KitArt.hash3(seed_n, i, 401)
		var ux := float(h1 % 1000) / 999.0 * 2.0 - 1.0
		var uy := float((h1 >> 10) % 1000) / 999.0 * 2.0 - 1.0
		var ur := 0.6 + float((h1 >> 20) % 400) / 999.0
		lobes.append(Vector3(cx + ux * rx * 0.7, cy + uy * ry * 0.5, ry * ur))
	for y in h:
		for x in w:
			var inside := -1.0
			for l: Vector3 in lobes:
				inside = maxf(inside, 1.0 - Vector2(x - l.x, (y - l.y) * 1.25).length() / l.z)
			if inside <= -0.08:
				continue
			if inside < 0.06:
				if (x + y) % 2 == 0:
					b.put(x, y, k[2])
				continue
			b.put(x, y, k[4] if inside > 0.55 and y < cy else (k[3] if inside > 0.25 else k[2]))
	return b
