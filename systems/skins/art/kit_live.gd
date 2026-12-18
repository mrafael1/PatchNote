class_name KitLive
extends RefCounted
## M150 (owner 2026-12-17: "contamination & props is only done on 1st stage right now"): what
## M148 gave THE BOOT SECTOR, every stage's look: its floor props on their own (RoomView draws the
## standing ones, PropDebris bursts the broken ones), the north wall's bare slots for the stages
## that hang nothing there (KitProps.dress lists THE BOARD's), and each stage's small wall details
## round the slot kept for the room's status plate (KitBoot.wall_bits is THE BOOT SECTOR's).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG (KitArt.hash3 of the room's
## salt), no Tuning, no rules.

const T := 16
## A prop's sprite (prop_buf) has the prop's (x, y) at PAD: its top-left is (x, y) - PAD. Room
## for the kits that draw a prop over its footprint's top (THE NETWORK's and THE SOURCE's crates
## start 3 px higher) and for its shadow.
const PAD := Vector2i(2, 4)
const PROP_W := 24
const PROP_H := 25
## The ramp a broken prop's scraps take (FloorMarks SCRAP), by the stage's look ("" THE BOARD).
const SCRAP := {"": "grey", "boot": "grey", "heap": "grey", "kernel": "bone", "raster": "fin",
	"network": "grey", "source": "gutter", "sandbox": "grey", "cloud": "grey", "psu": "grey", "bin": "grey"}


## A floor prop of the stage's look on its own, with its shadow (`kind` as StageRoom.props, `wing`
## THE BOOT SECTOR's).
static func prop_buf(biome: String, kind: String, wing := "") -> KitBuf:
	var b := KitBuf.new(PROP_W, PROP_H)
	var x := PAD.x
	var y := PAD.y
	match biome:
		"boot":
			KitBoot.floor_prop(b, kind, x, y, wing)
		"heap":
			KitHeap.floor_prop(b, kind, x, y)
		"kernel":
			KitKernel.floor_prop(b, kind, x, y)
		"raster":
			KitRaster.floor_prop(b, kind, x, y)
		"network":
			KitNetwork.floor_prop(b, kind, x, y)
		"source":
			KitSource.floor_prop(b, kind, x, y)
		"sandbox":
			KitSandbox.floor_prop(b, kind, x, y)   # M159a
		"cloud":
			KitCloud.floor_prop(b, kind, x, y)   # M159b
		"psu":
			KitPsu.floor_prop(b, kind, x, y)   # M159c
		"bin":
			KitBin.floor_prop(b, kind, x, y)   # M159d
		_:
			KitProps.floor_prop(b, kind, x, y)
	return b


## The scraps' ramp for a stage's look.
static func scrap_ramp(biome: String) -> String:
	return String(SCRAP.get(biome, "grey"))


## The north face's 24 px slots of a room in a stage that hangs nothing on it (THE HEAP to THE
## SOURCE): the same slots as KitProps.dress (off the north door, the minimap's and the hearts'
## corners, a boss room's middle under its bar), from `from_x` on.
static func slots(cols: int, doors: Array, kind: String, from_x := 0) -> Array:
	var w := cols * T
	var out: Array = []
	var segs: Array = [[T + 4, w - T - 4]]
	if "n" in doors:
		var dx := KitArt.door_col(cols) * T
		segs = [[T + 4, dx - 4], [dx + 36, w - T - 4]]
	for s: Array in segs:
		var x0: int = s[0]
		var x1: int = s[1]
		for i in maxi(0, (x1 - x0 - 8) / 24):
			var x := x0 + 6 + i * 24
			if x + 22 > w - KitProps.MAP_KEEP or x < maxi(KitProps.HUD_KEEP, from_x):
				continue
			if kind == "boss" and absi(x + 8 - w / 2) < 140:
				continue
			out.append(x)
	return out


## The slot nearest 3/5 of the wall (KitBoot.wall_bits's pick): the status plate's. -1: none.
static func plate_slot(cols: int, bare: Array) -> int:
	var w := cols * T
	var best := -1
	for x: int in bare:
		if best < 0 or absi(x - w * 3 / 5) < absi(best - w * 3 / 5):
			best = x
	return best


## A stage's wall details in its bare north-wall slots (`bare`, each 24 px): the plate's slot is
## kept (its x into `plate`, the face under it cleared where the stage's face carries marks), each
## other one gets, by the room's salt, one of the stage's three details or nothing.
static func wall_bits(g: KitBuf, biome: String, cols: int, bare: Array, salt: int, plate: Array) -> void:
	if bare.is_empty():
		return
	var best := plate_slot(cols, bare)
	plate.append(best)
	if biome == "kernel":
		_kernel_face(g, best)
	elif biome == "source":
		_source_face(g, best)
	# THE BOARD's bare slots are about half its wall (racks, monitors, lamps take the rest): one in
	# four stays bare. The later stages' walls hang nothing else: two in five stay bare.
	var n := 4 if biome == "" else 5
	for x: int in bare:
		if x == best:
			continue
		var pick := KitArt.hash3(salt, x, 61) % n
		if pick > 2:
			continue
		match biome:
			"heap":
				_heap_bit(g, x, pick)
			"kernel":
				_kernel_bit(g, x, pick)
			"raster":
				_raster_bit(g, x, pick)
			"network":
				_network_bit(g, x, pick)
			"source":
				_source_bit(g, x, pick)
			"sandbox":
				KitSandbox.wall_bit(g, x, pick)   # M159a
			"cloud":
				KitCloud.wall_bit(g, x, pick)   # M159b
			"psu":
				KitPsu.wall_bit(g, x, pick)   # M159c
			"bin":
				KitBin.wall_bit(g, x, pick)   # M159d
			_:
				_board_bit(g, x, pick)


# --- THE BOARD: the face from y 16, the pipe at y 24..29 ------------------------------------------

## A DIP switch bank, a jumper header, a VOID seal (above the pipe).
static func _board_bit(g: KitBuf, x: int, pick: int) -> void:
	var k := KitArt.ink()
	var gr := KitArt.ramp("grey")
	match pick:
		0:   # a DIP switch bank: four white toggles, up or down
			g.rect(x + 5, 14, 15, 9, k).rect(x + 6, 15, 13, 7, KitArt.c("cyan", 1)).rect(x + 6, 15, 13, 1, KitArt.c("cyan", 2))
			for i in 4:
				var up := (x / 24 + i) % 3 != 0
				g.rect(x + 7 + i * 3, 16, 2, 5, k).rect(x + 7 + i * 3, 16 if up else 18, 2, 3, KitArt.WHITE)
		1:   # a jumper header: two rows of gold pins, a cap over two of them
			g.rect(x + 6, 15, 13, 7, k)
			for i in 5:
				g.put(x + 7 + i * 2 + 1, 16, KitArt.c("gold", 3)).put(x + 7 + i * 2 + 1, 19, KitArt.c("gold", 2))
			g.rect(x + 11, 14, 4, 8, k).rect(x + 12, 15, 2, 6, gr[3]).put(x + 12, 15, gr[4])
		_:   # a VOID seal: a bone sticker, its hatching torn at a corner
			g.rect(x + 5, 15, 14, 8, k).rect(x + 6, 16, 12, 6, KitArt.c("bone", 3))
			for i in range(0, 12, 2):
				g.put(x + 6 + i, 17 + (i / 2) % 2 * 2, KitArt.c("bone", 1))
			g.rect(x + 15, 16, 3, 2, KitArt.c("gold", 3)).put(x + 17, 21, KitArt.c("bone", 1))


# --- THE HEAP: the teal face from y 16, the data pipe at y 21..24 ---------------------------------

## A memory label under the pipe, a capacitor on it, a valve wheel.
static func _heap_bit(g: KitBuf, x: int, pick: int) -> void:
	var k := KitArt.ink()
	var gr := KitArt.ramp("grey")
	match pick:
		0:   # an address label: bone, three ink ticks, a mint corner
			g.rect(x + 4, 25, 16, 6, k).rect(x + 5, 26, 14, 4, KitArt.c("bone", 3))
			for i in 3:
				g.rect(x + 6 + i * 4, 27, 3, 2, k)
			g.rect(x + 17, 26, 2, 2, KitArt.c("mint", 3))
		1:   # a capacitor clamped on the pipe: a cyan sleeve, a bone cross on top
			var c := KitArt.ramp("cyan")
			g.rect(x + 9, 16, 7, 12, k).rect(x + 10, 17, 5, 10, c[1]).rect(x + 10, 17, 2, 10, c[2]).put(x + 10, 18, c[4])
			g.rect(x + 10, 17, 5, 2, gr[3]).rect(x + 12, 17, 1, 2, KitArt.c("bone", 4)).put(x + 11, 18, KitArt.c("bone", 4)).put(x + 13, 18, KitArt.c("bone", 4))
		_:   # a valve wheel on the pipe
			g.disc(x + 12, 23, 5, k).disc(x + 12, 23, 4, gr[2]).disc(x + 12, 23, 2, k)
			g.rect(x + 8, 23, 9, 1, gr[3]).rect(x + 12, 19, 1, 9, gr[3]).put(x + 12, 23, KitArt.c("bone", 4))


# --- THE KERNEL: the engraved monolith face from y 16 ---------------------------------------------

## The plate's slot: the face plain under it (no glyph cut by the plate).
static func _kernel_face(g: KitBuf, x: int) -> void:
	var m := KitArt.ramp("monolith")
	g.rect(x - 2, 17, 28, 12, m[3])


## A sealed hatch, a crack with violet light in it, a privilege-ring sigil (each on a plain patch of
## face: no glyph runs into it).
static func _kernel_bit(g: KitBuf, x: int, pick: int) -> void:
	var k := KitArt.ink()
	var m := KitArt.ramp("monolith")
	var v := KitArt.ramp("violet")
	g.rect(x, 17, 24, 12, m[3])
	match pick:
		0:   # a sealed hatch: a sunk plate, four rivets, a violet slit
			g.rect(x + 5, 17, 14, 12, m[1]).rect(x + 6, 18, 12, 10, m[2]).rect(x + 6, 18, 12, 1, m[1])
			for q: Array in [[7, 19], [16, 19], [7, 26], [16, 26]]:
				g.put(x + q[0], q[1], m[4])
			g.rect(x + 9, 22, 6, 1, v[3]).rect(x + 9, 23, 6, 1, v[1])
		1:   # a crack down the face, violet light where it opens
			var cx := x + 11
			for y in range(16, 30):
				cx += [0, 1, 0, -1][KitArt.hash3(x, y, 62) % 4]
				g.put(cx, y, k)
				if y % 4 == 1:
					g.put(cx + 1, y, v[3])
		_:   # a privilege ring: an engraved violet ring round a lit dot
			for i in 16:
				var a := TAU * i / 16.0
				g.put(roundi(x + 12 + cos(a) * 5.0), roundi(23 + sin(a) * 5.0), v[1])
			g.rect(x + 11, 22, 2, 2, v[3]).put(x + 11, 22, v[4])


# --- RASTER: the aluminium fins from y 16, the heat line at y 30 ----------------------------------

## A thermal sticker, a temperature gauge, a heat pipe across the fins.
static func _raster_bit(g: KitBuf, x: int, pick: int) -> void:
	var k := KitArt.ink()
	var o := KitArt.ramp("orange")
	match pick:
		0:   # a thermal warning sticker: a gold square, an ink "!"
			g.rect(x + 6, 18, 12, 10, k).rect(x + 7, 19, 10, 8, KitArt.c("gold", 3)).rect(x + 7, 19, 10, 1, KitArt.c("gold", 4))
			g.rect(x + 11, 20, 2, 4, k).rect(x + 11, 25, 2, 1, k)
		1:   # a temperature gauge: the bar most of the way up
			g.rect(x + 8, 17, 8, 13, k).rect(x + 9, 18, 6, 11, KitArt.c("raster", 1))
			g.rect(x + 11, 22, 2, 7, o[2]).rect(x + 11, 22, 1, 7, o[3]).rect(x + 9, 21, 6, 1, KitArt.c("fin", 3))
		_:   # a heat pipe: copper, clamped to the fins at both ends
			g.rect(x + 1, 21, 22, 4, k).rect(x + 1, 22, 22, 2, o[1]).rect(x + 1, 22, 22, 1, o[3])
			for cx: int in [x + 3, x + 19]:
				g.rect(cx, 19, 3, 8, k).rect(cx + 1, 20, 1, 6, KitArt.c("fin", 3))


# --- THE NETWORK: rack units with ports from y 16 -------------------------------------------------

## A lime patch cable looping between two ports, a cyan and a violet one, an asset tag.
static func _network_bit(g: KitBuf, x: int, pick: int) -> void:
	var k := KitArt.ink()
	match pick:
		0, 1:
			var cols: Array = [KitArt.c("lime", 2)] if pick == 0 else [KitArt.c("cyan", 2), KitArt.c("violet", 2)]
			for c in cols.size():
				var a := x + 3 + c * 3
				var b := x + 20 - c * 2
				g.rect(a, 19, 2, 3, k).rect(b, 19, 2, 3, k)
				for i in range(b - a + 1):
					var u := float(i) / float(maxi(1, b - a))
					g.put(a + i, 21 + roundi(7.0 * 4.0 * u * (1.0 - u)) - c, cols[c])
		_:   # an asset tag: a bone strip with a barcode
			g.rect(x + 5, 24, 14, 6, k).rect(x + 6, 25, 12, 4, KitArt.c("bone", 3))
			for i in range(0, 11, 2):
				g.rect(x + 7 + i, 25, 1 + (x / 24 + i) % 2, 4, k)


# --- THE SOURCE: the tab bar's bare end from y 16 -------------------------------------------------

## The plate's slot: the bar plain under it.
static func _source_face(g: KitBuf, x: int) -> void:
	var u := KitArt.ramp("gutter")
	g.rect(x, 17, 24, 13, u[2])


## A diff badge (+ and -), a branch tag, an unsaved-file dot.
static func _source_bit(g: KitBuf, x: int, pick: int) -> void:
	var k := KitArt.ink()
	var u := KitArt.ramp("gutter")
	match pick:
		0:   # a diff badge: a mint plus, a brick minus
			g.rect(x + 3, 19, 19, 9, k).rect(x + 4, 20, 17, 7, u[0])
			g.rect(x + 6, 23, 5, 1, KitArt.c("mint", 3)).rect(x + 8, 21, 1, 5, KitArt.c("mint", 3))
			g.rect(x + 14, 23, 5, 1, KitArt.c("brick", 3))
		1:   # a branch tag: two commits joined, one off the line
			g.rect(x + 5, 19, 14, 9, k).rect(x + 6, 20, 12, 7, u[0])
			g.rect(x + 8, 21, 1, 5, KitArt.c("violet", 3)).put(x + 9, 23, KitArt.c("violet", 3)).put(x + 10, 22, KitArt.c("violet", 3))
			g.rect(x + 8, 21, 2, 2, KitArt.c("mint", 3)).rect(x + 8, 25, 2, 2, KitArt.c("mint", 3)).rect(x + 11, 21, 2, 2, KitArt.c("cyan", 3))
			g.rect(x + 14, 22, 3, 1, u[3]).rect(x + 14, 24, 2, 1, u[3])
		_:   # an unsaved file's dot
			g.disc(x + 12, 23, 3, k).disc(x + 12, 23, 2, KitArt.c("bone", 4))
