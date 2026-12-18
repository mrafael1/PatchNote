class_name KitProps
extends RefCounted
## M71a (PLAN 0.16): the v13 map mockup's dressing, ported: wall props (racks, pipes, monitors,
## vents, lamps, conduits), floor decals (circuit traces and buses from the doors, the plated
## zone, drains, corrupted pixels, hazard thresholds), crates and canisters, the cleared-door
## light, the minimap and the HUD's icons. Everything draws into a KitBuf in room art px (the
## room's top-left is 0, 0). Presentation only: where a prop goes that play can touch (a crate)
## is the caller's data; what is only looked at is placed by KitArt.hash3. No halo, no glow.

const T := KitArt.T
const ICON := {
	"exit": ["ccccccc", "ckkkkkc", "ckTkkkc", "ckkTTkc", "ccccccc", "..ddd..", ".ddddd."],
	"start": ["...L...", "..LLL..", ".LLLLL.", "LLLLLLL", ".ll.ll.", ".ll.ll.", "......."],
	"unknown": ["..EEE..", ".E...E.", ".....E.", "...EE..", "...E...", ".......", "...E..."],
	"heart": [".......", ".rr.rr.", "rqrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."],
	# M71c: the special rooms and the boss door's lock (the map mockup's icons).
	"elite": ["..M.M..", "M.mmm.M", ".mmmmm.", "mmwmwmm", ".mmmmm.", "M.mmm.M", "..M.M.."],
	"fountain": ["..ttt..", "..tTt..", "tttTttt", "tTTTTTt", "tttTttt", "..tTt..", "..ttt.."],
	"boss": [".GGGGG.", ".G...G.", ".G...G.", "rrrrrrr", "rwrrrwr", "rrrkrrr", "RRRRRRR"],
	"lock": ["..EEE..", ".E...E.", ".E...E.", "ggggggg", "gGGkGGg", "gGGkGGg", "ggggggg"],
	"key": [".......", "GGGGGGG", "GyyyyGg", "GkkGkGg", "GyyyyGg", "ggggggg", "......."],
	"skull": [".bbbbb.", "bbbbbbb", "bkkbkkb", "bkkbkkb", "bbbkbbb", ".bbbbb.", ".bkbkb."],
	"term": ["ccccccc", "ckkkkkc", "ckTkkkc", "ckkTTkc", "ccccccc", "..ddd..", ".ddddd."],
	# M75: the Shop module's room (an awning over a counter with a coin).
	# M75b: its legs fill the last row, so it sits in the cell's middle like the others.
	"shop": ["qwqwqwq", "rrrrrrr", ".b...b.", ".b.y.b.", ".bgGgb.", ".bbbbb.", ".b...b."],
	# M76 (the Path module's cards, Anticipation's door plates): a data cache, a plain fight room,
	# a safe room's tick (the map mockup's icons).
	"cache": [".......", "GGGGGGG", "gcCCCcg", "GGGwGGG", "gcCwCcg", "gcCCCcg", "ggggggg"],
	"normal": [".......", ".b...b.", "..b.b..", "...b...", "..b.b..", ".b...b.", "......."],
	"tick": [".......", "......T", ".....Tt", "T...Tt.", "tT.Tt..", ".tTt...", "..t...."],
}
## M71c: the minimap's corner of a room (art px from the room's right edge): no rack, monitor,
## lamp or vent hangs on the north wall there, so nothing shows through or beside the minimap.
const MAP_KEEP := 106
## ...and the same on the left, under the hearts, the bits and the key slot.
const HUD_KEEP := 132
## Minimap cell and gap sizes (the mockup's).
const MAP_CW := 13
const STAGE_PIPS := 7   ## M85: the minimap's stage pips (M110b: STAGE 1-5; M111b: STAGE 1-6; M112b: STAGE 1-7)
const PIP_PITCH := 6    ## M111b: a pip every this many px (5 wide and a gap): seven fit left of the key's slot
const MAP_CH := 9
const MAP_GAP := 5

static var _cm := {}


static func _map() -> Dictionary:
	if _cm.is_empty():
		_cm = {"m": KitArt.c("magenta", 2), "M": KitArt.c("magenta", 3), "w": Color.WHITE, "t": KitArt.c("mint", 2),
			"T": KitArt.c("mint", 4), "g": KitArt.c("gold", 2), "G": KitArt.c("gold", 3), "y": KitArt.c("gold", 4),
			"r": KitArt.c("red", 2), "R": KitArt.c("red", 1), "q": KitArt.c("red", 3), "c": KitArt.c("cyan", 2),
			"C": KitArt.c("cyan", 3), "l": KitArt.c("lime", 2), "L": KitArt.c("lime", 3), "k": KitArt.ink(),
			"b": KitArt.c("bone", 3), "B": KitArt.c("bone", 2), "e": KitArt.c("grey", 2), "E": KitArt.c("grey", 3),
			"d": KitArt.c("grey", 1), "D": KitArt.c("grey", 0)}
	return _cm


## A 7x7 icon; `outline` rings it in ink first.
static func icon(g: KitBuf, name: String, x: int, y: int, outline := false, map: Dictionary = {}) -> void:
	var rows: Array = ICON.get(name, ICON["unknown"])
	if outline:
		var m := {}
		for key: String in _map():
			m[key] = KitArt.ink()
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			g.grid(rows, m, x + d.x, y + d.y)
	g.grid(rows, _map() if map.is_empty() else map, x, y)


static func _poly(list: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in list.size() - 1:
		out.append_array(KitBuf.points(list[i][0], list[i][1], list[i + 1][0], list[i + 1][1]))
	return out


# --- floor decals ----------------------------------------------------------------------------

## A thin circuit trace with a pad at each end.
static func trace(g: KitBuf, list: Array, col: Variant = null) -> void:
	var c: Color = col if col != null else KitArt.c("floor", 3)
	for p in _poly(list):
		g.put(p.x, p.y, c)
	for q: Array in [list[0], list[-1]]:
		g.rect(q[0] - 1, q[1] - 1, 3, 3, c).put(q[0], q[1], KitArt.c("floor", 0))


## The bus from door `side` onto the floor ([[x, y], ...], art px, its first point at the door): a
## run in from the door, a 45 degree jog, a run on; a short stub when that would cross an interior
## block, or in a special room (its own floor takes the middle). M124: RoomLight lights the same path.
static func bus_path(side: String, cols: int, rows: int, blocks: Array, salt: int, special: bool) -> Array:
	var fr := KitArt.door_front(side, cols, rows)
	var f: Vector2i = fr[0]
	var d: Vector2i = fr[1]
	var n := Vector2i(-d.y, d.x)   # along the wall
	var jog := 10 + KitArt.hash3(salt, KitArt.SIDES.find(side), 41) % 12
	var sgn := 1 if KitArt.hash3(salt, KitArt.SIDES.find(side), 42) % 2 else -1
	var run := 34 + KitArt.hash3(salt, KitArt.SIDES.find(side), 43) % 40
	var a := f + d * 6 - n * 4
	var b1 := a + d * run
	var c1 := b1 + d * jog + n * (jog * sgn)
	var e1 := c1 + d * (30 + jog)
	var pts: Array = [[a.x, a.y], [b1.x, b1.y], [c1.x, c1.y], [e1.x, e1.y]]
	var clear := true
	for p in _poly(pts):
		if _hits(Rect2i(p.x - 2, p.y - 2, 8, 8), blocks, 2):
			clear = false
			break
	if not clear or special:
		pts = [[a.x, a.y], [(a + d * 20).x, (a + d * 20).y]]
	return pts


## M124.1: the door buses RoomLight lights in a room of THE BOARD, each {"side", "pts"} (every door
## has one: dress draws them in every room).
static func light_buses(cols: int, rows: int, doors: Array, blocks: Array, salt: int, kind: String) -> Array:
	var out: Array = []
	var special := kind == "elite" or kind == "fountain" or kind == "boss"
	for side: String in doors:
		out.append({"side": side, "pts": bus_path(side, cols, rows, blocks, salt, special)})
	return out


## M124.1: THE BOARD's powered bus: [glow, body, core] in gold (the board's power).
static func bus_ramp() -> Array[Color]:
	var r := KitArt.ramp("gold")
	return [KitArt.alpha(r[1], 0.55), r[3], r[4]]


## n traces side by side.
static func bus(g: KitBuf, list: Array, n := 2) -> void:
	for k in n:
		var moved: Array = []
		for q: Array in list:
			moved.append([q[0] + k * 3, q[1] + k * 3])
		trace(g, moved)


## The plated zone: a darker panel grid set into the floor.
static func zone(g: KitBuf, x: int, y: int, w: int, h: int, lit := 3) -> void:
	var f := KitArt.ramp("floor")
	g.rect(x, y, w, h, f[1]).rect(x, y, w, 1, f[0]).rect(x, y, 1, h, f[0]).rect(x, y + h - 1, w, 1, f[3]).rect(x + w - 1, y, 1, h, f[3])
	for i in range(T, w, T):
		g.rect(x + i, y + 1, 1, h - 2, f[0])
	for j in range(T, h, T):
		g.rect(x + 1, y + j, w - 2, 1, f[0])
	for j in h / T:
		for i in w / T:
			var hh := KitArt.hash3(i, j, lit)
			if hh % 7 == 0:
				g.rect(x + i * T + 3, y + j * T + 3, T - 5, T - 5, f[2])
				g.rect(x + i * T + 5, y + j * T + 5, 2, 2, KitArt.c("cyan", 1) if hh % 3 else f[3])
	for q: Array in [[x + 2, y + 2], [x + w - 4, y + 2], [x + 2, y + h - 4], [x + w - 4, y + h - 4]]:
		g.rect(q[0], q[1], 2, 2, f[4]).put(q[0] + 1, q[1] + 1, f[0])


static func tape(g: KitBuf, x: int, y: int, w: int, h: int, c1: Color, c2: Color) -> void:
	for j in h:
		for i in w:
			g.put(x + i, y + j, c1 if ((i + j) >> 2) & 1 else c2)


## The hazard strip on the floor in front of a door.
static func threshold(g: KitBuf, side: String, cols: int, rows: int) -> void:
	var fr := KitArt.door_front(side, cols, rows)
	var f: Vector2i = fr[0]
	var d: Vector2i = fr[1]
	var c1 := KitArt.c("gold", 1)
	var c2 := KitArt.c("ink", 1)
	if d.y != 0:
		tape(g, f.x - 15, f.y + 1 if d.y > 0 else f.y - 4, 30, 3, c1, c2)
	else:
		tape(g, f.x + 1 if d.x > 0 else f.x - 4, f.y - 15, 3, 30, c1, c2)


## A cable lying on the floor: ink sleeve, grey core, a flat shadow under it.
static func cable(g: KitBuf, list: Array, hi: Variant = null) -> void:
	var pp := _poly(list)
	var core: Color = hi if hi != null else KitArt.c("grey", 1)
	for p in pp:
		g.tint(p.x - 1, p.y + 2, 3, 1, KitArt.SHADE)
	for p in pp:
		g.rect(p.x - 1, p.y - 1, 3, 3, KitArt.ink())
	for i in pp.size():
		g.put(pp[i].x, pp[i].y, KitArt.c("ink", 1) if i % 9 == 4 else core)


## Corrupted pixels: a dead checker and a spray of loose squares.
static func corrupt(g: KitBuf, x: int, y: int, seed_n: int, n := 10) -> void:
	var cols: Array = [KitArt.c("magenta", 2), KitArt.c("cyan", 2), KitArt.ink(), KitArt.ink(), KitArt.c("magenta", 3),
		KitArt.c("floor", 4), KitArt.c("magenta", 1)]
	g.rect(x - 4, y - 3, 8, 8, KitArt.ink())
	for j in range(0, 8, 2):
		for i in range(j & 2, 8, 4):
			g.rect(x - 4 + i, y - 3 + j, 2, 2, KitArt.c("magenta", 0))
	for k in n:
		var h := KitArt.hash3(seed_n, k, 3)
		var s := 1 + (h >> 12) % 3
		g.rect(x + h % 30 - 15, y + (h >> 5) % 20 - 10, s, 2 if s == 3 else s, cols[(h >> 16) % cols.size()])


static func drain(g: KitBuf, x: int, y: int) -> void:
	var f := KitArt.ramp("floor")
	g.rect(x, y, 14, 12, f[0]).rect(x + 1, y + 1, 12, 10, KitArt.ink())
	for j in range(2, 10, 2):
		g.rect(x + 2, y + j, 10, 1, f[3])
	g.rect(x, y + 11, 14, 1, f[4])


## A chevron of 2 px cells. dir 0 up, 1 right, 2 down, 3 left; (x, y) its centre.
static func chevron(g: KitBuf, x: int, y: int, dir: int, col: Color, s := 2) -> void:
	var rows := ["...#...", "..###..", ".##.##.", "##...##"]
	for j in 4:
		for i in 7:
			if rows[j][i] != "#":
				continue
			var u := i - 3
			var v := j - 1
			var px := u if dir == 0 or dir == 2 else (-v if dir == 1 else v)
			var py := v if dir == 0 else (-v if dir == 2 else u)
			g.rect(x + px * s, y + py * s, s, s, col)


# --- wall props (the north face is y 16..32) ---------------------------------------------------

static func pipe_h(g: KitBuf, x0: int, x1: int, y: int, flow: Variant = null) -> void:
	var gr := KitArt.ramp("grey")
	g.rect(x0, y - 1, x1 - x0, 6, KitArt.ink()).rect(x0, y, x1 - x0, 4, gr[1]).rect(x0, y, x1 - x0, 1, gr[3]).rect(x0, y + 3, x1 - x0, 1, gr[0])
	for x in range(x0 + 6, x1 - 4, 38):
		g.rect(x, y - 2, 5, 8, KitArt.ink()).rect(x + 1, y - 1, 3, 6, gr[2]).rect(x + 1, y - 1, 1, 6, gr[4])
	if flow != null:
		for x in range(x0 + 20, x1 - 6, 38):
			g.rect(x, y + 1, 4, 1, flow)


## kind: "ok" (mint log lines) or "warn" (a red bang).
static func monitor(g: KitBuf, x: int, y: int, kind := "ok") -> void:
	var gr := KitArt.ramp("grey")
	g.rect(x, y, 16, 12, KitArt.ink()).rect(x + 1, y + 1, 14, 10, gr[1]).rect(x + 1, y + 1, 14, 1, gr[3])
	if kind == "warn":
		g.rect(x + 2, y + 3, 12, 7, KitArt.c("red", 0)).rect(x + 7, y + 4, 2, 3, KitArt.c("red", 3))
		g.rect(x + 7, y + 8, 2, 1, KitArt.c("red", 3)).rect(x + 3, y + 9, 10, 1, KitArt.c("red", 1))
	else:
		g.rect(x + 2, y + 3, 12, 7, KitArt.DEEP).rect(x + 3, y + 4, 6, 1, KitArt.c("mint", 2)).rect(x + 3, y + 6, 9, 1, KitArt.c("mint", 1))
		g.rect(x + 3, y + 8, 4, 1, KitArt.c("mint", 2)).rect(x + 11, y + 4, 2, 1, KitArt.c("mint", 4))
	g.tint(x + 1, y + 12, 15, 2, KitArt.SHADE)


static func vent(g: KitBuf, x: int, y: int) -> void:
	g.rect(x, y, 14, 9, KitArt.ink()).rect(x + 1, y + 1, 12, 7, KitArt.c("grey", 0))
	for j in range(2, 8, 2):
		g.rect(x + 2, y + j, 10, 1, KitArt.c("grey", 2))


## A wall lamp: the fitting only (the approved round has no light cone and no glow).
static func lamp(g: KitBuf, x: int, y: int, col: Color) -> void:
	g.rect(x - 4, y, 9, 5, KitArt.ink()).rect(x - 3, y + 1, 7, 1, KitArt.c("grey", 2)).rect(x - 3, y + 2, 7, 2, col).rect(x - 1, y + 2, 3, 1, Color.WHITE)


static func side_lamp(g: KitBuf, side: String, cols: int, y: int, col: Color) -> void:
	var x := 11 if side == "w" else (cols - 1) * T
	g.rect(x, y, 5, 9, KitArt.ink()).rect(x + 1, y + 1, 3, 7, col).rect(x + (2 if side == "w" else 1), y + 2, 1, 3, Color.WHITE)


static func conduit(g: KitBuf, x: int, y0: int, y1: int) -> void:
	var gr := KitArt.ramp("grey")
	g.rect(x, y0, 4, y1 - y0, KitArt.ink()).rect(x + 1, y0, 2, y1 - y0, gr[1]).rect(x + 1, y0, 1, y1 - y0, gr[3])
	for y in range(y0 + 6, y1 - 4, 26):
		g.rect(x - 1, y, 6, 4, KitArt.ink()).rect(x, y + 1, 4, 2, gr[2])


## A server rack standing against the north wall (18 x 30, its top above the brick face).
static func rack(g: KitBuf, x: int, y := 7) -> void:
	var gr := KitArt.ramp("grey")
	g.tint(x + 2, y + 29, 19, 3, KitArt.SHADE)
	g.rect(x, y, 18, 30, KitArt.ink()).rect(x + 1, y + 1, 16, 5, gr[2]).rect(x + 1, y + 1, 16, 1, gr[4])
	g.rect(x + 1, y + 6, 16, 23, gr[0]).rect(x + 1, y + 6, 1, 23, gr[1])
	for j in 4:
		g.rect(x + 2, y + 8 + j * 5, 14, 4, KitArt.ink()).rect(x + 3, y + 9 + j * 5, 7, 2, gr[1])


## A rack's four LED pairs at tick t: [[x, y, Color]] of 1x2 lights (the room view blinks them).
static func rack_leds(x: int, t: int, y := 7) -> Array:
	var out: Array = []
	var cols: Array = [KitArt.c("mint", 3), KitArt.c("mint", 3), KitArt.c("gold", 3), KitArt.c("red", 3)]
	for j in 4:
		var h := KitArt.hash3(x, j, t >> 1)
		out.append([x + 12, y + 9 + j * 5, cols[h % 4]])
		if (h >> 3) % 3:
			out.append([x + 14, y + 9 + j * 5, KitArt.c("mint", 2)])
	return out


## A crate (16 x 17) with its band colour; (x, y) its top-left.
static func crate(g: KitBuf, x: int, y: int, band: Variant = null) -> void:
	var gr := KitArt.ramp("grey")
	var col: Color = band if band != null else KitArt.c("gold", 2)
	g.tint(x + 2, y + 16, 17, 3, KitArt.SHADE)
	g.rect(x, y, 16, 17, KitArt.ink()).rect(x + 1, y + 1, 14, 6, gr[3]).rect(x + 1, y + 1, 14, 1, gr[4]).rect(x + 4, y + 3, 8, 2, gr[2])
	g.rect(x + 1, y + 7, 14, 9, gr[1]).rect(x + 1, y + 10, 14, 2, col).rect(x + 1, y + 15, 14, 1, gr[0])
	for i in range(2, 14, 3):
		g.rect(x + i, y + 13, 1, 2, gr[2])


## A canister (10 x 15) in a ramp's colour.
static func canister(g: KitBuf, x: int, y: int, ramp_name := "cyan") -> void:
	var r := KitArt.ramp(ramp_name)
	var gr := KitArt.ramp("grey")
	g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
	g.rect(x, y + 1, 10, 13, KitArt.ink()).rect(x + 1, y, 8, 15, KitArt.ink()).rect(x + 1, y + 1, 8, 3, gr[3]).rect(x + 2, y + 1, 5, 1, gr[4])
	g.rect(x + 1, y + 4, 8, 9, r[1]).rect(x + 2, y + 4, 3, 9, r[2]).rect(x + 2, y + 5, 1, 4, r[4]).rect(x + 1, y + 8, 8, 1, KitArt.ink()).rect(x + 1, y + 13, 8, 1, gr[1])


## A floor prop by kind ("crate", "crate_cyan", "can_cyan", "can_lime", "can_orange").
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	match kind:
		"crate":
			crate(g, x, y)
		"crate_cyan":
			crate(g, x, y, KitArt.c("cyan", 2))
		_:
			canister(g, x, y, kind.trim_prefix("can_"))


## A floor prop's footprint in art px (what blocks the way).
static func floor_prop_size(kind: String) -> Vector2i:
	return Vector2i(16, 17) if kind.begins_with("crate") else Vector2i(10, 15)


# --- a room's dressing -------------------------------------------------------------------------

static func _hits(r: Rect2i, blocks: Array, grow := 3) -> bool:
	for q: Array in blocks:
		if Rect2i(q[0] * T, q[1] * T, q[2] * T, q[3] * T).grow(grow).intersects(r):
			return true
	return false


## Dresses a baked room in place. `doors`: the sides with a door. `blocks`: [[c, r, w, h]].
## `props`: [[kind, x, y]] floor props (the caller's data: they block the way). `salt` varies
## what is only looked at. Returns the racks' x positions (their LEDs blink).
## M75b: `moody` false: the special floor's tint is on `g` already (KitStage.mood_rows).
## M115: `buses` false: no traces from the doors (the BOOT SECTOR's start room draws its key traces).
## M124.1: `lights` (when given) gets each lamp and monitor drawn: [x, y, colour] at its glow, art px
## (RoomLight lights the floor from them).
## M148: `empties` (optional) gets the x of each north-wall slot left bare (no rack, monitor, lamp or
## vent; off the minimap's and the hearts' corners), for a stage's own wall details.
static func dress(g: KitBuf, cols: int, rows: int, doors: Array, blocks: Array, props: Array, salt: int, kind := "normal", moody := true,
		buses := true, lights: Array = [], empties: Array = []) -> Array[int]:
	var w := cols * T
	var hgt := rows * T
	var racks: Array[int] = []
	var mid := Vector2i(w / 2, (2 * T + hgt - T) / 2)
	var special := kind == "elite" or kind == "fountain" or kind == "boss"
	# The floor first: the zone, the traces from each door, drains and corruption.
	var zw := (4 + KitArt.hash3(salt, 1, 40) % 3 * 2) * T
	var zh := (3 + KitArt.hash3(salt, 2, 40) % 2) * T
	var zr := Rect2i(((mid.x - zw / 2) / T) * T + 8, ((mid.y - zh / 2) / T) * T, zw, zh)
	if special:
		# M71c: the room's own floor (the ring, the pool, the arena) takes the middle.
		KitStage.floor_of(g, kind, cols, rows, moody)
		zr = Rect2i(mid.x - 124, mid.y - 90, 248, 180)
	elif not _hits(zr, blocks, 6):
		zone(g, zr.position.x, zr.position.y, zr.size.x, zr.size.y, 3 + salt % 5)
	for side: String in doors:
		if buses:
			bus(g, bus_path(side, cols, rows, blocks, salt, special), 2)
		threshold(g, side, cols, rows)
	for i in 3:
		var hx := 3 * T + KitArt.hash3(salt, i, 44) % (w - 7 * T)
		var hy := 4 * T + KitArt.hash3(salt, i, 45) % (hgt - 8 * T)
		if _hits(Rect2i(hx - 16, hy - 12, 34, 26), blocks, 4) or zr.grow(6).intersects(Rect2i(hx - 16, hy - 12, 34, 26)):
			continue
		if i == 0:
			drain(g, hx, hy)
		else:
			corrupt(g, hx, hy, salt + i, 9 + i * 2)
	# The north wall: pipes either side of the door, then racks, monitors, lamps and a vent.
	var segs: Array = [[T + 4, w - T - 4]]
	if "n" in doors:
		var dx := KitArt.door_col(cols) * T
		segs = [[T + 4, dx - 4], [dx + 36, w - T - 4]]
	var gold := KitArt.c("gold", 3)
	var lamp_col := gold
	if special:
		lamp_col = KitArt.c("mint" if kind == "fountain" else "red", 3)
	for si in segs.size():
		var x0: int = segs[si][0]
		var x1: int = segs[si][1]
		var flow: Variant = KitArt.c("cyan", 2) if KitArt.hash3(salt, si, 46) % 3 else null
		if special:
			flow = KitArt.c({"elite": "magenta", "fountain": "mint", "boss": "red"}[kind], 2)
		pipe_h(g, x0, x1, 25, flow)
		var slots := (x1 - x0 - 8) / 24
		var racked := false
		for s in slots:
			var x := x0 + 6 + s * 24
			var roll := KitArt.hash3(salt, si * 31 + s, 47) % 20
			if x + 22 > w - MAP_KEEP or x < HUD_KEEP:
				continue   # the minimap's corner and the hearts' stay bare
			if kind == "boss" and absi(x + 8 - w / 2) < 140:
				continue   # ...and so does the wall under the boss's bar
			if roll < 4 or (not racked and s == slots / 2):
				rack(g, x)
				racks.append(x)
				racked = true
			elif roll < 7:
				var warn := roll == 6 or kind == "elite" or kind == "boss"
				monitor(g, x + 2, 13, "warn" if warn else "ok")
				lights.append([x + 10, 19, KitArt.c("red" if warn else "mint", 3)])
			elif roll < 9:
				lamp(g, x + 8, 15, lamp_col)
				lights.append([x + 8, 18, lamp_col])
			elif roll == 9:
				vent(g, x + 3, 15)
			else:
				empties.append(x)
	# One cable drops from the first rack onto the floor, when the way is clear.
	if not racks.is_empty():
		var cx := racks[0] + 8
		var drop_len := 30 + KitArt.hash3(salt, 3, 48) % 40
		var pts2: Array = [[cx, 38], [cx, 38 + drop_len], [cx + 8, 46 + drop_len], [cx + 8, 60 + drop_len]]
		var ok := true
		for p in _poly(pts2):
			if _hits(Rect2i(p.x - 3, p.y - 3, 7, 7), blocks, 2):
				ok = false
				break
		if ok and not special and not ("n" in doors and absi(cx - KitArt.door_col(cols) * T - 16) < 30):
			cable(g, pts2, KitArt.c("red", 1) if salt % 2 else null)
	# The side walls: two lamps each (off the doors), a conduit down the east cap.
	for side: String in ["w", "e"]:
		for y: int in [5 * T + 4, hgt - 5 * T]:
			if side in doors and absi(y - KitArt.door_row(rows) * T - 12) < 40:
				continue
			side_lamp(g, side, cols, y, lamp_col)
			lights.append([13 if side == "w" else (cols - 1) * T + 2, y + 4, lamp_col])
	var top := (KitArt.door_row(rows) + 3) * T
	conduit(g, w - 7, top, top + 80)
	for q: Array in props:
		floor_prop(g, q[0], q[1], q[2])
	return racks


# --- doors, lit -----------------------------------------------------------------------------

const DOOR_LIT_SIZE := 64

## The cleared-door light for a side at tick t: lit jambs and two mint chevrons walking out.
## A 64x64 buffer; door_lit_origin() says where it goes in the room.
static func door_lit(side: String, cols: int, rows: int, t: int) -> KitBuf:
	var g := KitBuf.new(DOOR_LIT_SIZE, DOOR_LIT_SIZE)
	var o := door_lit_origin(side, cols, rows)
	var fr := KitArt.door_front(side, cols, rows)
	var f: Vector2i = fr[0] - o
	var d: Vector2i = fr[1]
	var dp := KitArt.door_pos(side, cols, rows) - o
	var ds := Vector2i(32, 32 if side == "n" else 16) if d.y != 0 else Vector2i(16, 32)
	var m := KitArt.ramp("mint")
	if d.y != 0:
		var jy := f.y - 3 if d.y > 0 else f.y
		g.rect(dp.x + 1, jy, 2, 3, m[3]).rect(dp.x + ds.x - 3, jy, 2, 3, m[3]).rect(dp.x + 4, f.y - 1 if d.y > 0 else f.y, ds.x - 8, 1, m[2])
	else:
		var jx := f.x - 3 if d.x > 0 else f.x
		g.rect(jx, dp.y + 1, 3, 2, m[3]).rect(jx, dp.y + ds.y - 3, 3, 2, m[3]).rect(f.x - 1 if d.x > 0 else f.x, dp.y + 4, 1, ds.y - 8, m[2])
	var dir := KitArt.SIDES.find(side)
	for k in 2:
		var off := 9 + k * 9 - (t % 3) * 2
		var cx := f.x + d.x * off
		var cy := f.y + d.y * off
		chevron(g, cx + 1, cy + 2, dir, KitArt.ink())
		chevron(g, cx, cy, dir, m[2] if k else m[4])
	return g


static func door_lit_origin(side: String, cols: int, rows: int) -> Vector2i:
	var f: Vector2i = KitArt.door_front(side, cols, rows)[0]
	return f - Vector2i(DOOR_LIT_SIZE / 2, DOOR_LIT_SIZE / 2)


# --- the minimap and the HUD ----------------------------------------------------------------

static func minimap_size(gw: int, gh: int) -> Vector2i:
	return Vector2i(gw * MAP_CW + (gw - 1) * MAP_GAP + 10, gh * MAP_CH + (gh - 1) * MAP_GAP + 17)


## A room's cell top-left inside the minimap.
static func minimap_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(5 + cell.x * (MAP_CW + MAP_GAP), 5 + cell.y * (MAP_CH + MAP_GAP))


## M120.3: the training ground's DPS meter, in the minimap's place: a plum plate, "DPS" big over the
## live number, PEAK and TOTAL under it (whole numbers; the live DPS one decimal under 100).
const DPS_W := 74
const DPS_H := 44
static func dps_meter(dps: float, peak: float, total: float) -> KitBuf:
	var g := KitBuf.new(DPS_W, DPS_H)
	KitArt.panel(g, 0, 0, DPS_W, DPS_H, "plum")
	var live := ("%.1f" % dps) if dps < 100.0 else str(roundi(dps))
	KitArt.text(g, "DPS", 6, 5, KitArt.c("bone", 3))
	var big := live
	KitArt.text(g, big, DPS_W - 6 - KitArt.text_width(big), 5, KitArt.c("gold", 4) if dps > 0.0 else KitArt.c("ink", 4))
	g.rect(5, 16, DPS_W - 10, 1, KitArt.c("ink", 1))
	var rows := [["PEAK", str(roundi(peak)) if peak >= 10.0 else "%.1f" % peak], ["TOTAL", str(roundi(total))]]
	for i in rows.size():
		var y := 21 + i * 10
		KitArt.text(g, String(rows[i][0]), 6, y, KitArt.c("ink", 4))
		var v := String(rows[i][1])
		KitArt.text(g, v, DPS_W - 6 - KitArt.text_width(v), y, KitArt.c("mint", 3))
	return g


## The minimap: every room of the stage (cells: Array[Vector2i], kinds: "start", "normal",
## "exit"), links [[a, b]], the current room and the visited ones. Current: a bone cell with the
## player's dot (the caller blinks its ring); visited: floor blue; not yet seen: dark.
## M71c: a special room's icon (elite, fountain, boss) shows once the room is SEEN (`seen`:
## been in it, or in a room next to it; a visited room is always seen); the boss door is the
## gold lock on its link (`gate`: [a, b]) until it is open; the key slot is bottom-right.
static func minimap(gw: int, gh: int, cells: Array, kinds: Array, links: Array, cur: int, visited: Array,
		stage_no := 1, seen: Array = [], gate: Array = [], gate_open := false, key := false, gravity: Array = [], events := {}) -> KitBuf:
	var sz := minimap_size(gw, gh)
	var g := KitBuf.new(sz.x, sz.y)
	var w := sz.x
	var h := sz.y
	var i3 := KitArt.c("ink", 3)
	var back := KitArt.ink()
	g.rect(1, 0, w - 2, h, back).rect(0, 1, w, h - 2, back)
	g.rect(1, 0, w - 2, 1, i3).rect(1, h - 1, w - 2, 1, i3).rect(0, 1, 1, h - 2, i3).rect(w - 1, 1, 1, h - 2, i3)
	for q: Array in [[1, 1], [w - 3, 1], [1, h - 3], [w - 3, h - 3]]:
		g.rect(q[0], q[1], 2, 2, KitArt.c("gold", 2))
	var f := KitArt.ramp("floor")
	for l: Array in links:
		var a := minimap_cell(cells[l[0]])
		var b := minimap_cell(cells[l[1]])
		var lit: bool = (l[0] in visited or l[0] == cur) and (l[1] in visited or l[1] == cur)
		var col: Color = f[4] if lit else KitArt.c("ink", 4)
		var locked: bool = gate.size() == 2 and not gate_open and mini(gate[0], gate[1]) == l[0] and maxi(gate[0], gate[1]) == l[1] \
				and (l[0] in seen or l[1] in seen or l[0] in visited or l[1] in visited or l[0] == cur or l[1] == cur)
		if a.y == b.y:
			var x0 := mini(a.x, b.x) + MAP_CW
			g.rect(x0, a.y + 3, MAP_GAP, 3, col)
			if locked:
				g.rect(x0 + 1, a.y + 2, 3, 5, KitArt.c("gold", 3)).put(x0 + 2, a.y + 4, KitArt.ink())
		else:
			var y0 := mini(a.y, b.y) + MAP_CH
			g.rect(a.x + 5, y0, 3, MAP_GAP, col)
			if locked:
				g.rect(a.x + 4, y0 + 1, 5, 3, KitArt.c("gold", 3)).put(a.x + 6, y0 + 2, KitArt.ink())
	for id in cells.size():
		var p := minimap_cell(cells[id])
		var v: bool = id in visited
		g.rect(p.x - 1, p.y - 1, MAP_CW + 2, MAP_CH + 2, KitArt.ink())
		if id == cur:
			g.rect(p.x - 1, p.y - 1, MAP_CW + 2, MAP_CH + 2, KitArt.c("gold", 3))
			g.rect(p.x, p.y, MAP_CW, MAP_CH, KitArt.c("bone", 4)).rect(p.x, p.y + MAP_CH - 1, MAP_CW, 1, KitArt.c("bone", 2))
			g.rect(p.x + 4, p.y + 2, 5, 5, KitArt.ink()).rect(p.x + 5, p.y + 3, 3, 3, KitArt.c("cyan", 2)).put(p.x + 5, p.y + 3, Color.WHITE)
		elif v:
			g.rect(p.x, p.y, MAP_CW, MAP_CH, f[3]).rect(p.x, p.y, MAP_CW, 1, f[4]).rect(p.x, p.y + MAP_CH - 1, MAP_CW, 1, f[2])
			if kinds[id] != "normal":
				icon(g, kinds[id], p.x + 3, p.y + 1, true)
			else:
				g.rect(p.x + 5, p.y + 4, 3, 1, f[4])
		else:
			g.rect(p.x, p.y, MAP_CW, MAP_CH, KitArt.c("ink", 2)).rect(p.x, p.y, MAP_CW, 1, i3)
			if kinds[id] != "normal" and (id in seen or kinds[id] == "shop"):
				icon(g, kinds[id], p.x + 3, p.y + 1, false)   # M75: the shop shows from the start
		if id in gravity and id != cur and (id in seen or v):
			# M81a: a GRAVITY BUG room (seen, its fight not over): the red down-arrow on a striped line.
			g.rect(p.x, p.y, MAP_CW, MAP_CH, KitArt.c("ink", 2))
			g.blit(KitKernel.grav_mark(9, 9), p.x + 2, p.y)
		if events.has(id) and id != cur and (id in seen or v):
			# M110a: a map-event room (seen, its fight not over): the event's mark (V-SYNC TEAR's torn picture).
			g.rect(p.x, p.y, MAP_CW, MAP_CH, KitArt.c("ink", 2))
			g.blit(KitRaster.event_mark(String(events[id]), 9, 9), p.x + 2, p.y)
	# M85: the stage pips (M111b: six, narrower; M112b: seven) (the KEY STAGE is stage 0, shown as STAGE 1): pips up to the stage's lit.
	for i in STAGE_PIPS:
		g.rect(5 + i * PIP_PITCH, h - 9, 5, 5, KitArt.ink()).rect(6 + i * PIP_PITCH, h - 8, 3, 3, KitArt.c("gold", 3) if i <= stage_no else i3)
	g.rect(w - 15, h - 9, 10, 5, KitArt.c("gold", 3) if key else i3).rect(w - 14, h - 8, 8, 3, KitArt.ink())
	if key:
		g.rect(w - 14, h - 8, 8, 3, KitArt.c("gold", 2)).rect(w - 13, h - 8, 3, 1, KitArt.c("gold", 4))
	return g


## An empty heart for the HUD (the full one is the `heart` sprite).
static func heart_empty() -> KitBuf:
	var g := KitBuf.new(11, 10)
	g.grid(ICON["heart"], {"r": KitArt.alpha(KitArt.c("ink", 3), 0.9), "q": KitArt.alpha(KitArt.c("ink", 4), 0.9)}, 2, 2)
	return g


## The bits counter: an ink box, the bit and its LCD number.
static func bits_box(n: int) -> KitBuf:
	var g := KitBuf.new(36, 11)
	g.rect(0, 0, 36, 11, KitArt.ink())
	g.blit(KitArt.sprite("bit", 0), 1, 1)
	KitArt.digits(g, str(n), 11, 3, KitArt.c("mint", 3))
	return g


# --- the mascot's bubble and the dash ring ---------------------------------------------------

## A speech bubble sized to its sentence, the tail leaving its bottom edge at tail_x and
## reaching `drop` px down. Returns the buffer; the bubble's box is its top `h - drop` rows.
static func bubble(s: String, tail_x := 10, drop := 8) -> KitBuf:
	var lines := s.split("\n")
	var w := KitArt.text_width(s) + 12
	var h := lines.size() * 10 + 7
	var g := KitBuf.new(w + 2, h + 2 + drop)
	g.tint(2, 2, w, h, KitArt.SHADE)
	KitArt.panel(g, 0, 0, w, h, "paper")
	var paper := KitArt.c("bone", 3)
	for j in drop:
		var half := maxi(0, 4 - j * 4 / maxi(1, drop))
		g.rect(tail_x - 1 + j / 2, h - 2 + j, half * 2 + 2, 1, KitArt.ink())
		if half > 0:
			g.rect(tail_x + j / 2, h - 2 + j, half * 2, 1, paper)
	g.rect(tail_x, h - 3, 9, 2, paper)
	KitArt.text(g, s, 6, 4, KitArt.ink())
	return g


const RING_W := 26
const RING_H := 13

## The dash ring under the player's feet: v 0..1 swept while it cools, full and sparkling when
## ready (k is the tick that walks the sparkle).
static func dash_ring(v: float, k: int) -> KitBuf:
	var g := KitBuf.new(RING_W, RING_H)
	var px := RING_W / 2
	var py := RING_H / 2
	var n := 44
	var cy := KitArt.ramp("cyan")
	for i in n:
		var f := (i + 0.5) / n
		var a := PI - f * TAU
		var x := roundi(px + cos(a) * 11) - 1
		var y := roundi(py - 1 + sin(a) * 5)
		g.tint(x, y + 1, 2, 1, KitArt.alpha(KitArt.ink(), 0.7))
		var col := KitArt.c("ink", 3)
		if f < v:
			col = cy[2]
			if v >= 1.0:
				col = Color.WHITE if i == (k * 3) % n or i == (k * 3 + 1) % n else cy[3]
		g.rect(x, y, 2, 1, col)
	return g
