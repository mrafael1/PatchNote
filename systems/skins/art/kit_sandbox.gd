class_name KitSandbox
extends RefCounted
## M159a (mockup v60, owner 2026-12-18): SANDBOX's art, the variant of THE RASTER's slot (shown as
## STAGE 5): a test level inside a virtual machine. Its room: the board's room in a flat grey
## ("greybox"), the floor a dev grid (a line every tile, a heavier one every four), an orange X axis
## and a cyan Y axis through an origin gizmo; the north face carries gold BOUNDS plates; its blocks
## untextured grey boxes (a light top face, a darker front), one box in some rooms missing its texture
## (magenta and black checks); its props a grey cube and a grey cylinder (the editor's primitives).
## GREYBOX's dropped boxes (the hazard) are drawn here too: drop_box, and the dotted gold outline
## that marks the spot (mark).
## Lit flat on purpose: a test level has the editor's default light (no RoomLight).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
static var _tiles := {}


## A colour of the board's kit as the sandbox wears it: the floor and the walls in greybox, the
## gold kept.
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("greybox", i)
		"brick":
			return KitArt.c("greybox", mini(4, i)) if face else KitArt.c("greybox", clampi(i - 1, 0, 4))
	return c


## A board tile in the sandbox's colours (kept).
static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, face))
	_tiles[name] = b
	return b


## The origin's tile (the axes cross there): four tiles in, the room's middle row.
static func origin(cols: int, rows: int) -> Vector2i:
	return Vector2i(mini(5, cols - 3), (rows + 1) / 2)


## True if a room with this salt has a box missing its texture (about one room in three), and which.
static func missing(salt: int, count: int) -> int:
	if count <= 0 or KitArt.hash3(salt, 7, 59) % 3 != 0:
		return -1
	return KitArt.hash3(salt, 3, 13) % count


## An interior block: an untextured grey box, a light top face and a darker front (`hole`: its
## front missing its texture).
static func block(tw: int, thh: int, hole := false) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var g := KitArt.ramp("grey")
	var b := KitBuf.new(w, h)
	var top := h - T + 4
	b.rect(0, 0, w, h, KitArt.ink())
	b.rect(1, 1, w - 2, top - 1, g[2]).rect(1, 1, w - 2, 1, g[4]).rect(1, 1, 1, top - 1, g[3])
	b.rect(1, top, w - 2, h - top - 1, g[1]).rect(1, top, w - 2, 1, g[3])
	if hole:
		for y in range(top + 1, h - 1):
			for x in range(1, w - 1):
				b.put(x, y, KitArt.c("magenta", 2) if ((x - 1) / 4 + (y - top) / 4) % 2 == 1 else KitArt.ink())
	return b


## A whole room in SANDBOX, the same layout as KitArt.room.
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var f := KitArt.ramp("greybox")
	var i0 := KitArt.ink()
	var x1 := (cols - 1) * T
	var y1 := (rows - 1) * T
	for r in range(2, rows - 1):
		for cl in range(1, cols - 1):
			b.blit(tile(KitArt._floor_name(cl, r, salt)), cl * T, r * T)
	for cl in cols:
		b.blit(tile("wall_top"), cl * T, 0)
	for cl in range(1, cols - 1):
		b.blit(tile(KitArt._face_name(cl, 1, salt)), cl * T, T)
		b.blit(tile("wall_top_s"), cl * T, y1)
	for r in range(2, rows - 1):
		b.blit(tile("wall_top_w"), 0, r * T)
		b.blit(tile("wall_top_e"), x1, r * T)
	b.blit(tile("wall_corner_nw"), 0, T).blit(tile("wall_corner_ne"), x1, T)
	b.blit(tile("wall_corner_sw"), 0, y1).blit(tile("wall_corner_se"), x1, y1)
	var mc := KitArt.door_col(cols)
	var mr := KitArt.door_row(rows)
	var n_span := Vector2i(mc * T - 6, mc * T + 38) if "n" in doors else Vector2i(-1, -1)
	# The dev grid: a flat fill, a line every tile, a heavier one every four, a dot in each tile's
	# middle on every other tile.
	var fx0 := T
	var fy0 := 2 * T
	var fw := (cols - 2) * T
	var fh := (rows - 3) * T
	b.rect(fx0, fy0, fw, fh, f[2])
	for r in range(2, rows - 1):
		for cl in range(1, cols - 1):
			if (cl + r) % 2 == 0:
				b.rect(cl * T + 7, r * T + 7, 2, 2, f[3])
	for x in range(fx0, fx0 + fw, T):
		b.rect(x, fy0, 1, fh, f[0] if (x - fx0) % (4 * T) == 0 else f[1])
	for y in range(fy0, fy0 + fh, T):
		b.rect(fx0, y, fw, 1, f[0] if (y - fy0) % (4 * T) == 0 else f[1])
	# The axes through the origin: X orange, Y cyan, the gizmo white on ink.
	var o := origin(cols, rows) * T
	b.rect(fx0, o.y, fw, 1, KitArt.c("orange", 2)).rect(o.x, fy0, 1, fh, KitArt.c("cyan", 2))
	b.rect(o.x - 2, o.y - 2, 5, 5, KitArt.WHITE).rect(o.x - 1, o.y - 1, 3, 3, i0)
	b.rect(o.x + 6, o.y - 1, 6, 1, KitArt.c("orange", 3)).rect(o.x + 10, o.y - 2, 1, 3, KitArt.c("orange", 3))
	b.rect(o.x - 1, o.y - 11, 1, 6, KitArt.c("cyan", 3)).rect(o.x - 2, o.y - 10, 3, 1, KitArt.c("cyan", 3))
	# The north face: gold BOUNDS plates (a gold bar, an ink slot), off the north door.
	for x in range(T + 6, x1 - 16, 32):
		if x + 16 > n_span.x and x < n_span.y:
			continue
		b.rect(x, T + 6, 14, 4, KitArt.c("gold", 2)).rect(x + 2, T + 7, 10, 2, i0).rect(x, T + 6, 14, 1, KitArt.c("gold", 3))
	# Contact shadows, as the board's.
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, (cols - 2) * T, 4, sh).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, sh)
	b.tint(x1 - 1, 2 * T + 4, 1, (rows - 3) * T - 5, sh).tint(T + 4, y1 - 1, (cols - 2) * T - 4, 1, sh)
	var hole := missing(salt, blocks.size())
	for j in blocks.size():
		var q: Array = blocks[j]
		var bx: int = q[0] * T
		var by: int = q[1] * T
		var bw: int = q[2] * T
		var bh: int = q[3] * T
		for i in 5:
			b.tint(bx + bw + i, by + i + 1, 1, bh - i - 1, sh).tint(bx + i + 1, by + bh + i, bw + 3 - i, 1, sh)
		b.blit(block(q[2], q[3], j == hole), bx, by)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, i0).rect(mc * T + 32, T, 1, T, i0)
	return b


## Dresses a baked sandbox room in place: the stage's floor props (they block the way) as the
## editor's primitives. Returns no racks.
static func dress(g: KitBuf, _cols: int, _rows: int, props: Array, _salt: int, _kind: String) -> Array[int]:
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## A sandbox floor prop in the same footprint as stage 1's: a crate is a grey cube, a canister a
## grey cylinder (the cyan crate's cube carries a cyan pivot mark).
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var k := KitArt.ramp("grey")
	var i0 := KitArt.ink()
	if kind.begins_with("crate"):
		g.tint(x + 2, y + 15, 17, 3, KitArt.SHADE)
		g.rect(x, y - 1, 17, 18, i0).rect(x + 1, y, 15, 6, k[2]).rect(x + 1, y, 15, 1, k[4])
		g.rect(x + 1, y + 6, 15, 10, k[1]).rect(x + 1, y + 6, 15, 1, k[3])
		if kind == "crate_cyan":
			g.rect(x + 7, y + 9, 3, 3, KitArt.c("cyan", 2)).put(x + 8, y + 10, KitArt.WHITE)
		return
	# A cylinder: an ellipse lid, a shaded body.
	g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
	g.rect(x + 1, y + 2, 8, 13, i0).rect(x, y + 3, 10, 11, i0)
	g.rect(x + 1, y + 6, 8, 8, k[1]).rect(x + 1, y + 6, 2, 8, k[2]).rect(x + 7, y + 6, 2, 8, k[0])
	g.rect(x + 2, y + 3, 6, 3, k[3]).rect(x + 1, y + 4, 8, 1, k[3]).rect(x + 3, y + 3, 4, 1, k[4])
	if kind == "can_orange":
		g.rect(x + 1, y + 10, 8, 1, KitArt.c("orange", 2))


## A wall detail in a bare north-wall slot (24 px at `x`, the face from y 16): a gold BOUNDS
## plate, a "collider" wireframe, a white pivot gizmo.
static func wall_bit(g: KitBuf, x: int, pick: int) -> void:
	var i0 := KitArt.ink()
	match pick:
		0:
			g.rect(x + 3, 19, 18, 8, i0).rect(x + 4, 20, 16, 6, KitArt.c("gold", 2))
			for i in 4:
				g.rect(x + 5 + i * 4, 21, 2, 4, i0)
		1:
			for i in range(0, 14, 2):
				g.put(x + 5 + i, 18, KitArt.c("lime", 3)).put(x + 5 + i, 29, KitArt.c("lime", 3))
			for i in range(0, 12, 2):
				g.put(x + 5, 18 + i, KitArt.c("lime", 3)).put(x + 18, 18 + i, KitArt.c("lime", 3))
		_:
			g.rect(x + 10, 21, 5, 5, KitArt.WHITE).rect(x + 11, 22, 3, 3, i0)
			g.rect(x + 15, 23, 5, 1, KitArt.c("orange", 2)).rect(x + 12, 17, 1, 4, KitArt.c("cyan", 2))


# --- GREYBOX: the box that drops in -------------------------------------------------------------

## The spot a box will land on (`w` x `h` art px): a dotted gold outline, the floor dimmed inside.
## `blink`: the outline's lighter step (the last moment before it lands).
static func mark(w: int, h: int, blink := false) -> KitBuf:
	var b := KitBuf.new(w, h)
	var c := KitArt.c("gold", 4 if blink else 3)
	b.tint(2, 2, w - 4, h - 4, KitArt.SHADE)
	for i in range(0, w, 3):
		b.put(i, 0, c).put(i, h - 1, c)
	for i in range(0, h, 3):
		b.put(0, i, c).put(w - 1, i, c)
	return b


## A dropped box (`tw` x `th` tiles): the same box as a block.
static func drop_box(tw: int, th: int) -> KitBuf:
	return block(tw, th)
