class_name KitBin
extends RefCounted
## M159d (mockup v60, owner 2026-12-18): RECYCLE BIN's art, the variant of THE HEAP's slot (shown as
## STAGE 3). Its room: the board's room with a floor of flattened paper sheets (big sheets each a
## little lighter or darker, a crease along some edges, fold lines and shredded strips here and there),
## walls of the bin's dark green mesh; its blocks manila folders (a tab, a sheet poking out); its props
## crumpled paper balls and a stack of paper. RESTORE's deleted file (a page with a red cross) is drawn
## here too (file).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
static var _tiles := {}


## A colour of the board's kit as the bin wears it: the floor in paper, the walls in bin mesh.
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("binpaper", i)
		"brick":
			return KitArt.c("binmesh", i) if face else KitArt.c("binmesh", clampi(i - 1, 0, 4))
	return c


static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, face))
	_tiles[name] = b
	return b


## An interior block: a manila folder (a tab on top, a sheet poking out, a fold near the bottom).
static func block(tw: int, thh: int) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var fo := KitArt.ramp("folder")
	var i0 := KitArt.ink()
	var b := KitBuf.new(w, h)
	b.rect(0, 3, w, h - 3, i0).rect(1, 4, w - 2, h - 5, fo[2])
	b.rect(1, 4, w - 2, 1, fo[4]).rect(1, h - 2, w - 2, 1, fo[0])
	b.rect(0, 0, 15, 5, i0).rect(1, 1, 13, 3, fo[3])
	b.rect(3, 5, w - 8, 2, KitArt.c("bone", 4)).rect(5, 7, w - 12, 1, KitArt.c("grey", 2))
	b.rect(1, h - 6, w - 2, 1, fo[1])
	return b


static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var f := KitArt.ramp("binpaper")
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
	var n_span := Vector2i(mc * T - 6, mc * T + 38) if "n" in doors else Vector2i(-1, -1)
	# The paper: big sheets (28 x 22, staggered), each a little lighter or darker, creased at some edges.
	for y in range(2 * T, y1):
		for x in range(T, x1):
			var jx := x + KitArt.hash3(y / 22, 1, 5 + salt) % 12
			var jy := y + KitArt.hash3(x / 28, 2, 5 + salt) % 10
			var k := KitArt.hash3(jx / 28, jy / 22, 11 + salt) % 10
			var col: Color = f[2] if k < 6 else f[1]
			if jx % 28 == 0 and k % 3 == 0:
				col = f[0]
			elif jy % 22 == 0 and k % 2 == 0 and (x / 2) % 2 == 0:
				col = f[3]
			b.put(x, y, col)
	# Fold lines and shredded strips.
	var fw := (cols - 2) * T - 40
	var fh := (rows - 3) * T - 30
	for i in 10:
		var h := KitArt.hash3(salt, i, 307)
		var x := T + 4 + h % fw
		var y := 2 * T + 6 + (h >> 10) % fh
		var dx := 6 + (h >> 20) % 13
		var dy := int((h >> 24) % 11) - 5
		for p: Vector2i in KitBuf.points(x, y, x + dx, y + dy):
			b.put(p.x, p.y, f[0])
	for i in 7:
		var h := KitArt.hash3(salt, i, 311)
		var x := T + 8 + h % fw
		var y := 2 * T + 8 + (h >> 10) % fh
		for k in 8 + (h >> 20) % 7:
			b.put(x + k, y + (k / 3) % 2, KitArt.c("bone", 2 if i % 2 == 1 else 1))
	# The bin's mesh on the north face (off the north door).
	for x in range(T, x1, 4):
		if x + 4 > n_span.x and x < n_span.y:
			continue
		for y in range(T + 3, 2 * T - 3, 4):
			b.rect(x + 1, y, 2, 2, i0)
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, (cols - 2) * T, 4, sh).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, sh)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		b.tint(bx + 3, by + int(q[3]) * T, int(q[2]) * T, 4, sh)
		b.blit(block(q[2], q[3]), bx, by)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, i0).rect(mc * T + 32, T, 1, T, i0)
	return b


static func dress(g: KitBuf, _cols: int, _rows: int, props: Array, _salt: int, _kind: String) -> Array[int]:
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## A bin floor prop in stage 1's footprint: a crate is a stack of paper (a clip on top), a canister
## a crumpled paper ball.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var bo := KitArt.ramp("bone")
	var i0 := KitArt.ink()
	if kind.begins_with("crate"):
		g.tint(x + 2, y + 15, 17, 3, KitArt.SHADE)
		g.rect(x, y + 1, 17, 16, i0)
		for j in 5:
			g.rect(x + 1, y + 2 + j * 3, 15, 2, bo[3] if j % 2 == 0 else bo[2]).rect(x + 1, y + 4 + j * 3, 15, 1, bo[1])
		g.rect(x + 6, y, 5, 3, i0).rect(x + 7, y + 1, 3, 1, KitArt.c("cyan", 3) if kind == "crate_cyan" else KitArt.c("grey", 3))
		return
	g.tint(x, y + 12, 12, 3, KitArt.SHADE)
	_disc(g, x + 5, y + 8, 6, i0)
	_disc(g, x + 5, y + 8, 5, bo[2])
	_disc(g, x + 4, y + 7, 3, bo[3])
	for p: Vector2i in KitBuf.points(x + 2, y + 8, x + 7, y + 10):
		g.put(p.x, p.y, bo[1])
	for p: Vector2i in KitBuf.points(x + 5, y + 4, x + 6, y + 9):
		g.put(p.x, p.y, bo[1])


static func _disc(b: KitBuf, cx: int, cy: int, r: int, col: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				b.put(x, y, col)


## A wall detail in a bare north-wall slot (24 px at `x`, the face from y 16): a trash-can sign, a
## sticky note, a hanging page.
static func wall_bit(g: KitBuf, x: int, pick: int) -> void:
	var i0 := KitArt.ink()
	match pick:
		0:
			g.rect(x + 7, 18, 10, 11, i0).rect(x + 8, 20, 8, 8, KitArt.c("lime", 2)).rect(x + 6, 18, 12, 2, i0)
			g.rect(x + 10, 21, 1, 6, i0).rect(x + 13, 21, 1, 6, i0)
		1:
			g.rect(x + 7, 19, 10, 9, i0).rect(x + 8, 20, 8, 7, KitArt.c("gold", 3)).rect(x + 9, 22, 6, 1, KitArt.c("gold", 1)).rect(x + 9, 24, 4, 1, KitArt.c("gold", 1))
		_:
			g.rect(x + 8, 17, 9, 12, i0).rect(x + 9, 18, 7, 10, KitArt.c("bone", 3))
			for j in 3:
				g.rect(x + 10, 20 + j * 2, 5, 1, KitArt.c("grey", 2))


# --- RESTORE: the deleted file ---------------------------------------------------------------------

## A deleted file (11 x 15 art px, its foot at y 14): a white page, a dog-ear, a red cross.
static func file() -> KitBuf:
	var b := KitBuf.new(11, 15)
	var gr := KitArt.ramp("grey")
	b.tint(0, 12, 11, 3, KitArt.SHADE)
	b.rect(0, 0, 10, 13, gr[2]).rect(1, 1, 8, 11, KitArt.WHITE).rect(1, 1, 8, 1, gr[4])
	b.rect(7, 0, 3, 3, gr[2]).put(7, 2, gr[4])
	for k in 5:
		b.put(3 + k, 4 + k, KitArt.c("red", 2)).put(7 - k, 4 + k, KitArt.c("red", 2))
	return b


## A shredded file's strips (13 x 8 art px).
static func strips() -> KitBuf:
	var b := KitBuf.new(13, 8)
	for k in 6:
		b.rect(k * 2, k % 3, 1, 6, KitArt.c("bone", 3 if k % 2 == 0 else 2))
	return b
