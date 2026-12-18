class_name FloorMarks
extends Node2D
## M143 (owner 2026-12-15: "rooms feel empty ... marks that stay after a fight (scorch, bug
## remains, stray bits), plus a few floor details per biome"). Two things on the room's floor:
## - the fight's marks: each kill leaves one where the foe fell (a scorch for a bomber, the foe's
##   squashed remains in its own colours for the others, a big scorched crater with cracks for a
##   boss), plus a few dim one-pixel stray bits (one art px, no outline, no shine: never a
##   pickup's 5 px mint gem). Kept per room for the stage (a room walked back into shows its
##   fight), CAP a room (the oldest goes first; a boss's crater stays). Drawn by this node, a
##   child of RoomView between the baked floor and the doors, under every body. See-through ink
##   and ramp tones, so the floor's own light (M124) still reads through them.
## - the floor details (`details`, static): a few low-contrast motifs per biome baked into the
##   room's art in its middle (RoomView._step), away from the walls, the blocks, the doors and the
##   room's station. From KitArt.hash3 of the room's salt: the same room looks the same every visit.
## Presentation only: positions come from where things died and from hash3, never from a RunState
## stream or an instance id; nothing reads it back.
## Seam for the later "infected / cleaned room" idea (PLAN Still open, not built): a room's marks
## are `marks_of(index)` and `wipe(index)` clears them; StageRoom.cleared says the fight is won.

const PX := 3.0
const CAP := 40               ## marks kept a room (the oldest non-boss one goes first)
const REMAINS := "remains"
const SCORCH := "scorch"
const BOSS := "boss"
const ELITE := "elite"
const SCRAP := "scrap"        ## M148: what a broken floor prop leaves (grey chunks, a dark smudge)
const FLECKS := 3             ## stray bits a kill leaves

var rooms := {}               ## room index -> Array of marks [x, y, kind, ramp] (art px)
var shown := -1               ## the room on screen (-1: none)
var added := 0                ## marks made (tests)

static var _foe_ramps := {}   ## look -> its body's ramp name (from its sprite, once)
static var details_on := true ## off: rooms bake without details (the capture tool's before/after)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The room on screen changed.
func show_room(index: int) -> void:
	shown = index
	queue_redraw()


## A new stage: every room's marks go.
func clear() -> void:
	rooms.clear()
	queue_redraw()


## A foe died at `at` (world px, its feet) in room `index`: its mark. `look` is its sprite
## (CardFoes.look_of); `kind` REMAINS, SCORCH, ELITE or BOSS.
func add(index: int, at: Vector2, kind: String, look := "") -> void:
	var p := (at / PX).round()
	var list: Array = rooms.get(index, [])
	list.append([int(p.x), int(p.y), kind, foe_ramp(look)])
	while list.size() > CAP:
		var drop := 0
		while drop < list.size() - 1 and String(list[drop][2]) == BOSS:
			drop += 1
		list.remove_at(drop)
	rooms[index] = list
	added += 1
	if index == shown:
		queue_redraw()


## M150: a broken floor prop's scraps (SCRAP) at `at` (world px), its chunks in `ramp` (the stage's
## props' look: KitLive.scrap_ramp).
func add_scrap(index: int, at: Vector2, ramp: String) -> void:
	add(index, at, SCRAP)
	var list: Array = rooms[index]
	list[-1][3] = ramp


func marks_of(index: int) -> Array:
	return rooms.get(index, [])


## The later "cleaned room" hook: the room's marks go.
func wipe(index: int) -> void:
	rooms.erase(index)
	if index == shown:
		queue_redraw()


## What a foe leaves: a boss its crater, an elite a bigger one, a bomber a scorch, the rest remains.
static func kind_for(look: String, boss: bool, elite: bool) -> String:
	if boss:
		return BOSS
	if elite:
		return ELITE
	if "bomb" in look:
		return SCORCH
	return REMAINS


## The ramp most of a foe's sprite is drawn in (not the ink outline); "grey" when unknown.
static func foe_ramp(look: String) -> String:
	if _foe_ramps.has(look):
		return _foe_ramps[look]
	var out := "grey"
	var b: KitBuf = KitArt.sprite(look, 0) if look != "" and KitArt.frames(look) > 0 else null
	if b != null:
		var counts := {}
		for j in b.h:
			for i in b.w:
				var r := KitArt.ramp_of(b.at(i, j))
				if r.size() == 2 and String(r[0]) != "ink" and int(r[1]) >= 1:
					counts[r[0]] = int(counts.get(r[0], 0)) + 1
		var best := 0
		var names: Array = counts.keys()
		names.sort()   # ties go to the first name: the same pick on every machine
		for n: String in names:
			if int(counts[n]) > best:
				best = int(counts[n])
				out = n
	_foe_ramps[look] = out
	return out


func _draw() -> void:
	for m: Array in rooms.get(shown, []):
		var x: int = m[0]
		var y: int = m[1]
		match String(m[2]):
			BOSS:
				_scorch(x, y, 20, 13, true)
				_remains(x, y - 2, String(m[3]), 2)
				_flecks(x, y, 7, 26)
			ELITE:
				_scorch(x, y, 9, 6, false)
				_remains(x, y, String(m[3]), 2)
				_flecks(x, y, 5, 16)
			SCORCH:
				_scorch(x, y, 8, 5, false)
				_flecks(x, y, FLECKS, 12)
			SCRAP:
				_scrap(x, y, String(m[3]))
			_:
				_remains(x, y, String(m[3]), 1)
				_flecks(x, y, FLECKS, 11)


func _px(x: int, y: int, c: Color, w := 1, h := 1) -> void:
	draw_rect(Rect2(x * PX, y * PX, w * PX, h * PX), c)


## A scorch: a flat dark core, a dithered edge that thins out (rx, ry art px); `cracks`: the
## boss's crater, with jagged cracks running out of it.
func _scorch(x: int, y: int, rx: int, ry: int, cracks: bool) -> void:
	var ink := KitArt.ink()
	var core := KitArt.alpha(ink, 0.45)
	var edge := KitArt.alpha(ink, 0.3)
	var burn := KitArt.alpha(KitArt.c("brick", 1), 0.4)   # the scorched rim, warm
	var ash := KitArt.alpha(KitArt.c("grey", 1), 0.35)
	for j in range(-ry, ry + 1):
		for i in range(-rx, rx + 1):
			var d := Vector2(float(i) / rx, float(j) / ry).length()
			if d > 1.0:
				continue
			var h := KitArt.hash3(x + i, y + j, 143)
			var r0 := 0.5 + 0.1 * float(h % 3)
			if d < r0 - 0.25 and h % 9 == 0:
				_px(x + i, y + j, ash)
			elif d < r0:
				_px(x + i, y + j, core)
			elif d < r0 + 0.18 and (i + j) % 2 == 0:
				_px(x + i, y + j, burn)
			elif (i + j) % 2 == 0 and h % 100 < int((1.0 - d) * 220.0):
				_px(x + i, y + j, edge)
	if not cracks:
		return
	var deep := KitArt.alpha(ink, 0.55)
	for k in 7:
		var h := KitArt.hash3(x, y, 1430 + k)
		var a := TAU * (k + float(h % 50) / 100.0) / 7.0
		var run := rx + 4 + h % 9
		var p := Vector2(x, y) + Vector2(cos(a) * rx, sin(a) * ry) * 0.7
		var step := Vector2(cos(a), sin(a) * 0.7)
		for s in run:
			var q := (p + step * s).round()
			var hh := KitArt.hash3(int(q.x), int(q.y), 1431)
			_px(int(q.x) + (1 if hh % 7 == 0 else 0), int(q.y) + (1 if hh % 9 == 0 else 0), deep)


## A foe's remains: a squashed blot in its own ramp's dark tones, ink legs and bits round it.
## `size` 1 a bug, 2 an elite's or a boss's.
func _remains(x: int, y: int, ramp: String, size: int) -> void:
	var body := KitArt.alpha(KitArt.c(ramp, 1), 0.55)
	var deep := KitArt.alpha(KitArt.c(ramp, 0), 0.6)
	var ichor := KitArt.alpha(KitArt.c(ramp, 2), 0.32)
	var leg := KitArt.alpha(KitArt.ink(), 0.42)
	var h0 := KitArt.hash3(x, y, 144)
	var rx := 3 * size
	var ry := 2 * size
	for j in range(-ry, ry + 1):
		for i in range(-rx, rx + 1):
			var d := Vector2(float(i) / rx, float(j) / ry).length()
			var h := KitArt.hash3(x + i, y + j, 145)
			if d <= 0.55:
				_px(x + i, y + j, deep)
			elif d <= 1.0 and h % 5 != 0:
				_px(x + i, y + j, body)
			elif d <= 1.5 and (i + j) % 2 == 0 and h % 4 == 0:
				_px(x + i, y + j, ichor)
	# Legs: short bent strokes out of the blot (2 to 4 a side).
	var legs := 2 + h0 % 3
	for s: int in [-1, 1]:
		for k in legs:
			var lx := x + s * (rx + 1)
			var ly := y - ry + 1 + k * maxi(1, (2 * ry) / maxi(1, legs - 1))
			_px(lx, ly, leg)
			_px(lx + s, ly + (1 if (h0 >> k) % 2 == 0 else -1), leg)


## Stray bits: single dim pixels round the spot (never a pickup: one art px, no outline).
func _flecks(x: int, y: int, n: int, r: int) -> void:
	var col := KitArt.alpha(KitArt.c("mint", 1), 0.6)
	var dim := KitArt.alpha(KitArt.c("grey", 2), 0.45)
	for k in n:
		var h := KitArt.hash3(x, y, 146 + k)
		var dx := int(h % (2 * r + 1)) - r
		var dy := (int((h >> 9) % (2 * r + 1)) - r) * 2 / 3
		_px(x + dx, y + dy, col if k % 2 == 0 else dim, 1 + int((h >> 20) % 4 == 0), 1)


## M148: a broken prop's scraps: a faint dark smudge and a few grey chunks round it. M150: the
## chunks in the stage's props' ramp (`ramp`; grey in THE BOARD and THE BOOT SECTOR).
func _scrap(x: int, y: int, ramp := "grey") -> void:
	_px(x - 5, y - 1, KitArt.alpha(KitArt.ink(), 0.3), 11, 4)
	var gr := KitArt.ramp(ramp)
	for k in 6:
		var h := KitArt.hash3(x, y, 160 + k)
		var dx := int(h % 15) - 7
		var dy := int((h >> 8) % 7) - 3
		_px(x + dx, y + dy, KitArt.ink(), 2 + int((h >> 16) % 2), 2)
		_px(x + dx, y + dy, gr[1 + int((h >> 18) % 2)], 1 + int((h >> 16) % 2), 1)


# --- the floor details ----------------------------------------------------------------------

## The detail motifs each biome draws from (RoomView.biome: "" THE BOARD).
const MOTIFS := {
	"boot": ["pads", "crack", "stray"],
	"": ["crack", "pads", "stray"],
	"heap": ["freed", "stray", "crack"],
	"kernel": ["vent", "crack", "stray"],
	"raster": ["scan", "stray", "crack"],
	"network": ["cable", "port", "stray"],
	"source": ["code", "stray", "crack"],
	"sandbox": ["stray", "crack", "pads"],   # M159a
	"cloud": ["stray", "cable", "port"],   # M159b
	"psu": ["stray", "cable", "crack"],   # M159c
	"bin": ["stray", "crack", "pads"],   # M159d
}
## The floor ramp the light motifs are drawn in (RoomView's floor lift).
const FLOOR_RAMP := {"boot": "bios", "": "floor", "heap": "heap", "kernel": "kernel", "raster": "raster",
	"network": "network", "source": "source", "sandbox": "greybox", "cloud": "sky", "psu": "psu", "bin": "binpaper"}
const DETAIL_GAP := 56        ## art px between two details' corners
const KEEP_OUT := 10          ## art px kept clear round a block
const MOTIF_BOX := Vector2(56, 18)   ## art px: the biggest motif's box from its corner
## Rooms with a piece of their own in the middle (the restore station, the kiosks) get none there.
const BUSY_MIDDLE: Array[String] = ["fountain", "shop"]


## Bakes room `r`'s floor details into `buf` (its art, cols x rows tiles). Returns how many.
static func details(buf: KitBuf, r: StageRoom, biome: String) -> int:
	if not details_on:
		return 0
	var t := KitArt.T
	var x0 := 3 * t
	var y0 := 4 * t
	var x1 := (StageRoom.cols - 3) * t - int(MOTIF_BOX.x)
	var y1 := (StageRoom.rows - 3) * t - int(MOTIF_BOX.y)
	if x1 <= x0 or y1 <= y0:
		return 0
	var motifs: Array = MOTIFS.get(biome, MOTIFS[""])
	var light := KitArt.alpha(KitArt.c(FLOOR_RAMP.get(biome, "floor"), 4), 0.28)
	var dark := KitArt.alpha(KitArt.ink(), 0.38)
	var mid := Vector2(buf.w, buf.h) / 2.0
	var want := 4 + KitArt.hash3(r.salt, 0, 1432) % 3
	var placed: Array[Vector2] = []
	for k in 24:
		if placed.size() >= want:
			break
		var h := KitArt.hash3(r.salt, k, 1433)
		var p := Vector2(x0 + h % (x1 - x0), y0 + (h >> 11) % (y1 - y0))
		var box := Rect2(p, MOTIF_BOX)
		if r.kind in BUSY_MIDDLE and box.get_center().distance_to(mid) < 5.0 * t:
			continue
		var clear := true
		for q: Array in r.blocks:
			if Rect2(q[0] * t, q[1] * t, q[2] * t, q[3] * t).grow(KEEP_OUT).intersects(box):
				clear = false
		for o: Vector2 in placed:
			if o.distance_to(p) < DETAIL_GAP:
				clear = false
		if not clear:
			continue
		placed.append(p)
		# Each room's first detail is its biome's own motif; the rest are drawn from the list.
		var m := String(motifs[0 if placed.size() == 1 else (h >> 22) % motifs.size()])
		_motif(buf, m, int(p.x), int(p.y), h, light, dark)
	return placed.size()


static func _motif(b: KitBuf, m: String, x: int, y: int, h: int, light: Color, dark: Color) -> void:
	match m:
		"crack":
			# A jagged hairline, 18-32 px, two short branches.
			var n := 18 + h % 15
			var cy := y + 6
			for i in n:
				if KitArt.hash3(x + i, y, 1434) % 3 == 0:
					cy = clampi(cy + (1 if (h >> (i % 24)) % 2 == 0 else -1), y, y + 12)
				b.tint(x + i, cy, 1, 1, dark)
				if i == n / 3:
					b.tint(x + i + 1, cy + 1, 1, 1, dark).tint(x + i + 2, cy + 2, 1, 1, dark).tint(x + i + 3, cy + 3, 1, 1, dark)
				elif i == (2 * n) / 3:
					b.tint(x + i, cy - 1, 1, 1, dark).tint(x + i + 1, cy - 2, 1, 1, dark)
		"pads":
			# A chip's footprint: two rows of solder pads (3 x 2, a lit pixel each).
			var n := 3 + h % 3
			for i in n:
				for row: int in [0, 9]:
					b.tint(x + i * 5, y + row, 3, 2, dark).tint(x + i * 5 + 1, y + row, 1, 1, light)
			b.tint(x - 1, y + 3, n * 5 + 1, 1, dark).tint(x - 1, y + 7, n * 5 + 1, 1, dark)   # its shadow outline
		"stray":
			# Stray pixels, lit and dark, scattered over a 24 x 12 patch.
			for i in 9:
				var q := KitArt.hash3(x, y, 1435 + i)
				b.tint(x + q % 24, y + (q >> 8) % 12, 1 + int((q >> 20) % 3 == 0), 1, light if i % 2 == 0 else dark)
		"freed":
			# A freed block's dotted outline, 18 x 10, a lit corner.
			for i in range(0, 18, 2):
				b.tint(x + i, y, 1, 1, dark).tint(x + i, y + 10, 1, 1, dark)
			for j in range(2, 10, 2):
				b.tint(x, y + j, 1, 1, dark).tint(x + 17, y + j, 1, 1, dark)
			b.tint(x + 1, y + 1, 2, 1, light).tint(x + 1, y + 2, 1, 1, light)
		"vent":
			# A floor grate: 15 x 9, its slats dark, a lit lip, a dark frame.
			b.tint(x, y, 15, 1, light)
			for j in range(1, 9, 2):
				b.tint(x, y + j, 15, 1, dark)
			b.tint(x - 1, y, 1, 9, dark).tint(x + 15, y, 1, 9, dark)
		"scan":
			# A scanline smear: three or four lit rows of different lengths, a dark one under each.
			for j in 3 + h % 2:
				var run := 14 + KitArt.hash3(x, y + j, 1436) % 26
				var sx := x + (j * 7) % 11
				b.tint(sx, y + j * 3, run, 1, light).tint(sx + 2, y + j * 3 + 1, run - 4, 1, dark)
		"cable":
			# A cable run: 2 px thick, straight then bent down, a plug at its end.
			var n := 26 + h % 18
			b.tint(x, y, n, 2, dark).tint(x, y, n, 1, light)
			for i in 6:
				b.tint(x + n + i, y + i + 1, 2, 1, dark)
			b.tint(x + n + 5, y + 7, 4, 3, dark).tint(x + n + 6, y + 8, 1, 1, light).tint(x + n + 7, y + 8, 1, 1, light)
		"port":
			# A port plate: 10 x 6, a row of lit pins, a dark mouth.
			b.tint(x, y, 10, 6, dark).tint(x + 2, y + 2, 6, 2, dark)
			for i in 4:
				b.tint(x + 2 + i * 2, y + 1, 1, 1, light)
		"code":
			# Faded code: four rows of dashes, indented like a block.
			for j in 4:
				var cx: int = x + [0, 3, 3, 0][j]
				for k in 2 + KitArt.hash3(x, y + j, 1437) % 4:
					var run := 2 + KitArt.hash3(x + k, y + j, 1438) % 7
					b.tint(cx, y + j * 4, run, 1, light)
					cx += run + 2
