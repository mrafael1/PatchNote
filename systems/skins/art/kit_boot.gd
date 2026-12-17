class_name KitBoot
## M115 (owner 2026-12-10, mockup look A): THE BOOT SECTOR, stage 1 (the KEY STAGE). The board's
## kit worn as a BIOS POST screen: the floor ramp in BIOS blue ("bios"), the bricks in grey, the
## gold trim in grey-white; its own floor text (a POST line, SAFE MODE in the right corners); the wings'
## floor props (west: hardware, east: weapons); the two key traces from the wing doors to the
## armory door (trace_points, drawn live by RoomView). Reads no RNG, Tuning or rules.

const T := 16
static var _tiles := {}
static var _blocks := {}

## The floor's top line by the room's wing / kind (the POST screen's text).
const POST := {"start": "PATCH NOTES BIOS V0.1",
	"w": "DETECTING HARDWARE...", "e": "LOADING WEAPON DRIVERS...", "s": "SYSTEM RESTORE POINT",
	"elite": "THREAT FOUND. QUARANTINE FAILED."}


## A colour of the board's kit as the BIOS wears it (`face`: a north face's darker steps).
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("bios", i)
		"brick":
			return KitArt.c("grey", maxi(0, i - 1)) if face else KitArt.c("grey", i)
		"gold":
			return KitArt.WHITE if i >= 3 else KitArt.c("grey", i + 1)
	return c


## A board tile in the BIOS colours (cached).
static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, face))
	_tiles[name] = b
	return b


## An interior block in the BIOS colours (cached by its size and spot).
static func block(tw: int, thh: int, c0: int, r0: int) -> KitBuf:
	var key := "%d|%d|%d|%d" % [tw, thh, c0, r0]
	if not _blocks.has(key):
		_blocks[key] = KitArt.block(tw, thh, c0, r0).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, false))
	return _blocks[key]


## A whole room in THE BOOT SECTOR, the same layout as KitArt.room.
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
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
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, (cols - 2) * T, 4, sh).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, sh)
	for i in 4:
		b.tint(T + i, T + 2 + i, 1, T - 2 - i, sh)
	b.tint(x1 - 1, 2 * T + 4, 1, (rows - 3) * T - 5, sh).tint(T + 4, y1 - 1, (cols - 2) * T - 4, 1, sh)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		var bw: int = q[2] * T
		var bh: int = q[3] * T
		for i in 4:
			b.tint(bx + bw + i, by + i + 1, 1, bh - i - 1, sh).tint(bx + i + 1, by + bh + i, bw + 3 - i, 1, sh)
		b.blit(block(q[2], q[3], q[0], q[1]), bx, by)
	var i0 := KitArt.ink()
	var g := KitArt.ramp("grey")
	var mc := KitArt.door_col(cols)
	var mr := KitArt.door_row(rows)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, i0).rect(mc * T + 32, T, 1, T, i0)
	for side: String in ["s", "w", "e"]:
		if not side in doors:
			continue
		for d: int in [-4, 32]:
			if side == "s":
				b.rect(mc * T + d, y1, 4, 6, i0).rect(mc * T + d + 1, y1 + 1, 1, 4, g[4]).rect(mc * T + d + 2, y1 + 1, 1, 4, g[2])
			else:
				var lx := 10 if side == "w" else x1
				b.rect(lx, mr * T + d, 6, 4, i0).rect(lx + 1, mr * T + d + 1, 4, 1, g[4]).rect(lx + 1, mr * T + d + 2, 4, 1, g[2])
	return b


## Dresses a baked boot room in place: the board's wall dressing and floor marks (no door buses
## in the start room: its key traces take their place), the floor's POST line and its SAFE MODE
## corners. Returns the racks' x positions.
## M148 (owner 2026-12-17, mockup v52): the floor props are no longer baked (they can break: RoomView
## draws the standing ones, `prop_tex`); a few bare north-wall slots get a wall detail (a fuse box, a
## hazard sticker, a cable bundle, `wall_bits`) and one is kept for the room's status plate: its x is
## put in `plate` (nothing put: no slot free).
static func dress(g: KitBuf, cols: int, rows: int, doors: Array, blocks: Array, props: Array, salt: int, kind: String,
		moody: bool, wing: String, lights: Array = [], plate: Array = []) -> Array[int]:
	var bare: Array = []
	var racks := KitProps.dress(g, cols, rows, doors, blocks, [], salt, kind, moody, kind != "start", lights, bare)
	wall_bits(g, cols, bare, salt, plate)
	var txt := KitArt.c("bios", 4)
	var w := cols * T
	var y1 := (rows - 1) * T
	var line := String(POST.get(kind if kind == "start" or kind == "elite" else wing, ""))
	# The POST line: top left, words dropped from its end until it clears the north door (its plate).
	var room_for := (KitArt.door_col(cols) * T - 12 if "n" in doors else w - KitProps.MAP_KEEP) - (T + 6)
	while line != "" and KitArt.text_width(line) > room_for:
		line = line.substr(0, maxi(0, line.rfind(" "))).strip_edges()
	var lw := KitArt.text_width(line)
	var lp := _clear_at(T + 6, 2 * T + 6, lw, props, blocks, 12, T + 6 + room_for) if line != "" else Vector2i(-1, -1)
	if lp.x >= 0:
		KitArt.text(g, line, lp.x, lp.y, txt)
	# SAFE MODE in the right corners (the left ones are the POST line's and the mascot's), stepped
	# off the floor props.
	var sm := "SAFE MODE"
	var sw := KitArt.text_width(sm)
	for at: Array in [[y1 - 12, -12], [2 * T + 6 + MAP_CLEAR, 12]]:
		var sp := _clear_at(w - T - 6 - sw, int(at[0]), sw, props, blocks, int(at[1]), w - T - 6)
		if sp.x >= 0:
			KitArt.text(g, sm, sp.x, sp.y, txt)
	return racks


## M148: the bare north-wall slots (KitProps.dress's `empties`, each 24 px): the one nearest the
## wall's middle-right keeps the status plate (its x into `plate`); of the others, by the room's salt,
## a fuse box with three LEDs, a hazard sticker, a cable bundle sagging under the pipe, or nothing.
static func wall_bits(g: KitBuf, cols: int, bare: Array, salt: int, plate: Array) -> void:
	if bare.is_empty():
		return
	var w := cols * T
	var best := -1
	for x: int in bare:
		if best < 0 or absi(x - w * 3 / 5) < absi(best - w * 3 / 5):
			best = x
	plate.append(best)
	var k := KitArt.ink()
	var gr := KitArt.ramp("grey")
	for x: int in bare:
		if x == best:
			continue
		match KitArt.hash3(salt, x, 60) % 4:
			0:   # a fuse box, three LEDs
				g.rect(x + 7, 13, 10, 12, k).rect(x + 8, 14, 8, 10, gr[2]).rect(x + 8, 14, 8, 1, gr[3]).rect(x + 15, 14, 1, 10, gr[1])
				g.rect(x + 9, 16, 6, 3, k).put(x + 10, 17, KitArt.c("red", 3)).put(x + 12, 17, KitArt.c("lime", 3)).put(x + 14, 17, KitArt.c("lime", 2))
				g.rect(x + 9, 20, 6, 1, gr[1]).rect(x + 9, 22, 6, 1, gr[1])
			1:   # a hazard sticker
				g.rect(x + 5, 16, 14, 7, k)
				for j in 5:
					for i in 12:
						if ((i + j) >> 1) % 2 == 0:
							g.put(x + 6 + i, 17 + j, KitArt.c("gold", 3))
			2:   # a cable bundle between two clips, under the pipe
				var cols3: Array = [gr[2], KitArt.c("red", 1), KitArt.c("cyan", 1)]
				for c in 3:
					for i in 21:
						var u := i / 20.0
						var sag := roundi(4.0 * u * (1.0 - u) * (1.0 + c * 0.6))
						g.put(x + 2 + i, 27 + c + sag, cols3[c])
				for cx: int in [x + 1, x + 22]:
					g.rect(cx, 26, 3, 5, k).rect(cx + 1, 27, 1, 3, gr[3])


## M148: a floor prop on its own (`kind` and `wing` as floor_prop), with its shadow: what RoomView
## draws for a standing prop. Its top-left is the prop's (x, y) minus (1, 1).
static func prop_buf(kind: String, wing: String) -> KitBuf:
	var b := KitBuf.new(20, 21)
	floor_prop(b, kind, 1, 1, wing)
	return b


## Where a text line `wd` wide clears every floor prop and interior block: from (x, y), sliding right
## past what it hits (while it ends before `x_max`), then `step` rows on, three tries ((-1, -1):
## nowhere; the line is left out).
static func _clear_at(x: int, y: int, wd: int, props: Array, blocks: Array, step: int, x_max: int) -> Vector2i:
	var solid: Array[Rect2i] = []
	for q: Array in props:
		solid.append(Rect2i(Vector2i(int(q[1]), int(q[2])), KitProps.floor_prop_size(String(q[0]))))
	for q: Array in blocks:
		solid.append(Rect2i(int(q[0]) * T, int(q[1]) * T, int(q[2]) * T, int(q[3]) * T + 4))
	for n in 3:
		var ty := y + n * step
		var tx := x
		while tx + wd <= x_max:
			var r := Rect2i(tx - 2, ty - 1, wd + 4, 11)
			var right := -1
			for b in solid:
				if b.intersects(r):
					right = maxi(right, b.end.x)
			if right < 0:
				return Vector2i(tx, ty)
			tx = right + 6
	return Vector2i(-1, -1)


## Rows the top-right SAFE MODE stays under the minimap's corner.
const MAP_CLEAR := 18


## A floor prop in the wing's dress, in the board's footprint (KitProps.floor_prop_size): west, a
## crate is a server box (LEDs, vents) and a canister a chip spool; east, a crate is a weapon case
## (olive, a gun stencil) and a canister an ammo can (a yellow band). Elsewhere the board's.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int, wing: String) -> void:
	var k := KitArt.ink()
	var crate := kind.begins_with("crate")
	if wing == "w":
		var gr := KitArt.ramp("grey")
		if crate:
			g.tint(x + 2, y + 16, 17, 3, KitArt.SHADE)
			g.rect(x, y, 16, 17, k).rect(x + 1, y + 1, 14, 15, gr[1]).rect(x + 1, y + 1, 14, 1, gr[3])
			for j in 3:
				g.rect(x + 3, y + 3 + j * 4, 10, 2, gr[0]).put(x + 11, y + 3 + j * 4, KitArt.c("mint", 3) if j != 1 else KitArt.c("red", 3))
			g.rect(x + 1, y + 15, 14, 1, gr[0])
			return
		var m := KitArt.ramp("mint")
		g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
		g.rect(x, y + 2, 10, 12, k).rect(x + 1, y + 3, 8, 10, m[1]).rect(x + 1, y + 3, 8, 1, m[3])
		for j in 3:
			g.rect(x + 2 + j * 2, y + 6, 1, 5, KitArt.c("gold", 3))
		return
	if wing == "e":
		var ol := KitArt.ramp("olive")
		if crate:
			g.tint(x + 2, y + 16, 17, 3, KitArt.SHADE)
			g.rect(x, y, 16, 17, k).rect(x + 1, y + 1, 14, 15, ol[2]).rect(x + 1, y + 1, 14, 1, ol[4]).rect(x + 1, y + 15, 14, 1, ol[0])
			# The stencil: a small gun, side on.
			g.rect(x + 3, y + 6, 9, 2, ol[0]).rect(x + 4, y + 8, 2, 3, ol[0]).rect(x + 11, y + 5, 1, 2, ol[0])
			return
		g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
		g.rect(x, y + 3, 10, 11, k).rect(x + 1, y + 4, 8, 9, ol[2]).rect(x + 1, y + 4, 8, 1, ol[4]).rect(x + 1, y + 8, 8, 2, KitArt.c("gold", 3))
		g.rect(x + 3, y + 1, 4, 3, k).rect(x + 4, y + 2, 2, 1, ol[3])
		return
	KitProps.floor_prop(g, kind, x, y)


## The key trace from wing door `side` ("w" or "e") to the armory door (north), art px: along the
## floor from the door, a 45 degree run, then straight up beside the KEYS plate.
## M117.5 (owner 2026-12-13: the door's arrows sat on the line): a trace meets a west / east door
## this far under its middle, below the door's arrows.
const DOOR_LOW := 13


static func trace_points(side: String, cols: int, rows: int) -> Array[Vector2i]:
	var f: Vector2i = KitArt.door_front(side, cols, rows)[0] + Vector2i(0, DOOR_LOW)
	var n: Vector2i = KitArt.door_front("n", cols, rows)[0]
	var gx := n.x + (-10 if side == "w" else 10)
	var turn_y := n.y + 22
	var run := f.y - turn_y
	var px := gx - run if side == "w" else gx + run
	px = maxi(px, f.x + 12) if side == "w" else mini(px, f.x - 12)
	var out: Array[Vector2i] = []
	for seg: Array in [[f, Vector2i(px, f.y)], [Vector2i(px, f.y), Vector2i(gx, turn_y)], [Vector2i(gx, turn_y), Vector2i(gx, n.y)]]:
		var pts := KitBuf.points(seg[0].x, seg[0].y, seg[1].x, seg[1].y)
		if not out.is_empty() and not pts.is_empty() and pts[0] == out[-1]:
			pts.remove_at(0)
		out.append_array(pts)
	return out


## M117.5 (owner 2026-12-13: "the line on room 1 & until each epic room, not only in room 1"): the
## wing's trace through a wing room, art px, flowing toward the start room. A classic room: from its
## outer door to its inner door, DOOR_LOW px under the door row (a lane no block takes; the doors' bus
## stubs keep the row), with a 45 degree hop up in its middle third; the epic room: a stub from
## 48 px in to its inner door (its floor keeps the middle).
static func wing_trace(wing: String, epic: bool, cols: int, rows: int) -> Array[Vector2i]:
	var inner := "e" if wing == "w" else "w"
	var fr := KitArt.door_front(inner, cols, rows)
	var e: Vector2i = fr[0]
	var corners: Array[Vector2i] = []
	var low := Vector2i(0, DOOR_LOW)
	e += low
	if epic:
		var d: Vector2i = fr[1]
		corners = [e + d * 48, e]
	else:
		var s: Vector2i = KitArt.door_front(wing, cols, rows)[0] + low
		var sgn := 1 if e.x > s.x else -1
		var x1 := s.x + (e.x - s.x) / 3
		var x2 := s.x + (e.x - s.x) * 2 / 3
		corners = [s, Vector2i(x1, s.y), Vector2i(x1 + sgn * 10, s.y - 10), Vector2i(x2 - sgn * 10, s.y - 10), Vector2i(x2, s.y), e]
	var out: Array[Vector2i] = []
	for i in corners.size() - 1:
		var pts := KitBuf.points(corners[i].x, corners[i].y, corners[i + 1].x, corners[i + 1].y)
		if not out.is_empty() and not pts.is_empty() and pts[0] == out[-1]:
			pts.remove_at(0)
		out.append_array(pts)
	return out


## The trace's colours by side: [glow, body, core] (west mint: modules; east orange: weapons).
static func trace_ramp(side: String) -> Array[Color]:
	var r := KitArt.ramp("mint" if side == "w" else "orange")
	return [KitArt.alpha(r[2], 0.35), r[3], r[4]]


## M124 (the "Living light" mockup): the door buses RoomLight lights in a boot room, each
## {"side", "pts" (KitProps.bus_path: its corner points, from the door inward)}. None in the start
## room (its key traces stand in for them, KitProps.dress draws none there).
static func light_buses(cols: int, rows: int, doors: Array, blocks: Array, salt: int, kind: String, stubs: Array = []) -> Array:
	var out: Array = []
	if kind == "start":
		return out
	var special := kind == "elite" or kind == "fountain" or kind == "boss"
	for side: String in doors:
		out.append({"side": side, "pts": KitProps.bus_path(side, cols, rows, blocks, salt, special or side in stubs)})
	return out


## M124: a powered bus's colours: [glow, body, core] (cyan, the board's data colour).
static func bus_ramp() -> Array[Color]:
	var r := KitArt.ramp("cyan")
	return [KitArt.alpha(r[1], 0.55), r[3], r[4]]


## An unlit trace's colour (dim, on the BIOS floor).
static func trace_dim() -> Color:
	return KitArt.c("bios", 4)
