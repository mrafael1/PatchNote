class_name KitReadout
extends RefCounted
## M92 (readability pass, owner 2026-12-07): the art of two readouts, on the board's look (the
## module rack's mint PCB, its gold screws, its traces; the minimap's ink inset).
## 1. The combo banner: a SECRET COMBO plate (its title between two traces, the combo's name in
##    the big caps, in its source module's colour), the smaller tab that hangs under it for the
##    snap that came with it, and the same strip alone when the snap comes alone.
## 2. The status bar (a mockup: the game's HUD still draws its own hearts, bits box and key slot):
##    hearts, bits and keys on one board, the icons about a fifth bigger than the HUD's.
## Presentation only: no RNG, no Tuning, no rules.

const TITLE := "SECRET COMBO"
const SNAP_TITLE := "COMBO"       ## the snap chip's word (owner 2026-12-07: "COMBO", not "SNAP")
const PAD := 9                 ## art px from the plate's edge to its text
const BAR_H := 20              ## the status bar's height
const HEART_STEP := 14         ## from one big heart to the next
const HEART_ROWS: Array[String] = [".444...333.", "4ww44.33333", "4w444333333", "44443333333", "44433333332",
	".443333332.", "..4333332..", "...33332...", "....332....", ".....2....."]
const BIT_ROWS: Array[String] = ["555554", "5ww443", "5w4433", "544333", "443332", "433322"]
const KEY_ROWS: Array[String] = [".444......", "4...4.....", "4...444444", "4...4.4..4", ".444......"]


## A board plate: ink rim with cut corners, the mint board, a lit top-left bevel, a deep
## bottom-right one, specks, and a screw in each corner that fits.
static func board(g: KitBuf, x: int, y: int, w: int, h: int, screws := true) -> void:
	var m := KitArt.ramp("mint")
	g.rect(x + 1, y, w - 2, h, KitArt.ink()).rect(x, y + 1, w, h - 2, KitArt.ink())
	g.rect(x + 1, y + 1, w - 2, h - 2, m[0]).rect(x + 1, y + 1, w - 2, 1, m[1]).rect(x + 1, y + 1, 1, h - 2, m[1])
	g.rect(x + 1, y + h - 2, w - 2, 1, KitArt.DEEP).rect(x + w - 2, y + 1, 1, h - 2, KitArt.DEEP)
	for i in maxi(2, w * h / 160):
		var hsh := KitArt.hash3(i, w, h)
		g.rect(x + 3 + hsh % maxi(1, w - 8), y + 3 + (hsh >> 8) % maxi(1, h - 6), 1 + (hsh >> 4) % 2, 1, KitArt.BOARD_SPECK)
	if screws and w >= 16 and h >= 11:
		for q: Array in [[x + 2, y + 2], [x + w - 5, y + 2], [x + 2, y + h - 5], [x + w - 5, y + h - 5]]:
			KitTower.screw(g, q[0], q[1])


## An ink inset on the board (a readout's window): ink, a dim rim, lit along its bottom edge.
static func inset(g: KitBuf, x: int, y: int, w: int, h: int) -> void:
	g.rect(x, y, w, h, KitArt.ink())
	g.rect(x, y, w, 1, KitArt.c("ink", 1)).rect(x, y, 1, h, KitArt.c("ink", 1))
	g.rect(x, y + h - 1, w, 1, KitArt.c("mint", 1)).rect(x + w - 1, y, 1, h, KitArt.c("mint", 1))


## A trace from (x0, y) to (x1, y) with a solder pad at its outer end (`pad_left`: at x0).
static func trace(g: KitBuf, x0: int, x1: int, y: int, col: Color, pad_left: bool) -> void:
	if x1 <= x0:
		return
	g.rect(x0, y, x1 - x0, 1, col)
	var px := x0 if pad_left else x1 - 3
	g.rect(px, y - 1, 3, 3, col).put(px + 1, y, KitArt.ink())


## The colour ramp a combo or a boost shows in: its source module's (bone when it has none).
static func hue(src: String) -> Array:
	return KitStates.ramp(src) if src != "" else KitArt.ramp("bone")


## M117.3: `icons` the modules that made it (2 or more: a row of their icons under the name).
static func combo_size(name: String, icons := 0, chip_w := 0) -> Vector2i:
	var w := maxi(maxi(KitArt.text_width(name, true), KitArt.text_width(TITLE) + 34), row_width(icons, chip_w) + 8) + PAD * 2
	return Vector2i(w + (w & 1), 31 + (ICON_ROW if icons >= 2 else 0))


const ICON_ROW := 20             ## M117.3: the plate's icon row (16 px icons, a 2 px margin each way)
const ICON_GAP := 11             ## ...between two icons: a gold "+" in the middle


static func icons_width(n: int) -> int:
	return 0 if n < 2 else n * 16 + (n - 1) * ICON_GAP


## Polish (owner 2026-12-15: "show the icon during the combo title"): the icon row with the combo's
## own buff chip (`chip_w` px wide, 0: none) after a gold "=": the modules, then what they make.
static func row_width(n: int, chip_w := 0) -> int:
	return icons_width(n) + (ICON_GAP + chip_w if n >= 2 and chip_w > 0 else 0)


## Where the chip (`chip_w` x `chip_h`) sits on the plate (its top-left, plate px).
static func plate_chip_at(name: String, n: int, chip_w: int, chip_h: int) -> Vector2i:
	var sz := combo_size(name, n, chip_w)
	return Vector2i((sz.x - row_width(n, chip_w)) / 2 + icons_width(n) + ICON_GAP, 30 + (16 - chip_h) / 2)


## The SECRET COMBO plate: the title in gold between two traces, `name` under it in the big caps,
## in `src`'s colour, a gold rail along the bottom.
## M117.3 (owner 2026-12-13: "during title show the 2 icons below it"): `icons` (16 x 16 each, the
## modules that made it), 2 or more: a row under the name window, joined by gold "+" signs.
static func combo_plate(name: String, src: String, icons: Array = [], chip: KitBuf = null) -> KitBuf:
	var cw := chip.w if chip != null and icons.size() >= 2 else 0
	var sz := combo_size(name, icons.size(), cw)
	var g := KitBuf.new(sz.x, sz.y)
	var gd := KitArt.ramp("gold")
	board(g, 0, 0, sz.x, sz.y)
	var tw := KitArt.text_width(TITLE)
	var tx := (sz.x - tw) / 2
	trace(g, 8, tx - 3, 7, gd[2], true)
	trace(g, tx + tw + 3, sz.x - 8, 7, gd[2], false)
	KitArt.text(g, TITLE, tx, 3, gd[3], false, null, KitArt.ink())
	# The name's window.
	inset(g, 6, 13, sz.x - 12, 14)
	var r := hue(src)
	var nw := KitArt.text_width(name, true)
	KitArt.text(g, name, (sz.x - nw) / 2, 16, r[3], true, r[4])
	if icons.size() >= 2:
		var x := (sz.x - row_width(icons.size(), cw)) / 2
		for i in icons.size():
			if i > 0:
				var cx := x - 6   # the gap's middle (ICON_GAP 11)
				g.rect(cx - 2, 38, 5, 1, gd[3]).rect(cx, 36, 1, 5, gd[3])
			g.blit((icons[i] as KitBuf).outlined(KitArt.ink()), x - 1, 29)
			x += 16 + ICON_GAP
		if cw > 0:
			# The "=" in the gap, then the chip as it sits on the buff bar.
			var ex := x - 6
			g.rect(ex - 2, 36, 5, 1, gd[3]).rect(ex - 2, 39, 5, 1, gd[3])
			var at := plate_chip_at(name, icons.size(), chip.w, chip.h)
			g.blit(chip.outlined(KitArt.ink()), at.x - 1, at.y - 1)
	g.rect(6, sz.y - 3, sz.x - 12, 1, gd[1])
	return g


static func sub_size(tag: String, readout: String) -> Vector2i:
	var w := 4 + KitArt.text_width(SNAP_TITLE) + 6 + KitArt.text_width(tag) + (6 + KitArt.text_width(readout) if readout != "" else 0) + 5
	return Vector2i(w, 15)


## The snap's strip: a copper "COMBO" chip, the boost's tag in its colour, its readout in bone.
## Under a SECRET COMBO plate it is the tab (`legs`: two legs on its top edge reach up into the
## plate); alone it is the same strip without them (owner 2026-12-07: one look for a snap).
static func combo_sub(tag: String, readout: String, src: String, legs := true) -> KitBuf:
	var sz := sub_size(tag, readout)
	var g := KitBuf.new(sz.x, sz.y)
	var cu := KitArt.ramp("orange")
	if legs:
		g.rect(sz.x / 2 - 24, 0, 2, 2, cu[2]).rect(sz.x / 2 + 22, 0, 2, 2, cu[2])
	g.rect(1, 2, sz.x - 2, sz.y - 2, KitArt.ink()).rect(0, 3, sz.x, sz.y - 4, KitArt.ink())
	g.rect(1, 3, sz.x - 2, sz.y - 4, KitArt.c("ink", 1)).rect(1, 3, sz.x - 2, 1, KitArt.c("ink", 3))
	g.rect(1, sz.y - 2, sz.x - 2, 1, cu[1])
	var x := 3
	var cw := KitArt.text_width(SNAP_TITLE) + 3
	g.rect(x - 1, 4, cw + 1, 9, cu[1]).rect(x - 1, 4, cw + 1, 1, cu[3])
	KitArt.text(g, SNAP_TITLE, x + 1, 5, KitArt.c("gold", 4))
	x += cw + 4
	x += KitArt.text(g, tag, x, 5, hue(src)[3]) + 6
	if readout != "":
		KitArt.text(g, readout, x, 5, KitArt.c("bone", 3))
	return g


# --- the status bar (mockup) -----------------------------------------------------------------

## The big heart, 13 x 12 with its outline (the HUD's is 11 x 10). `white`: its flash frame.
static func heart(full: bool, white := false) -> KitBuf:
	var r := KitArt.ramp("red")
	var g := KitBuf.new(11, 10)
	if full:
		g.grid(HEART_ROWS, {"2": r[2], "3": r[3], "4": r[4], "w": KitArt.WHITE})
		return (g.flashed() if white else g).outlined(KitArt.ink())
	# The empty socket: a dark well with a lit rim, so a lost heart still reads on the board.
	var well := KitArt.c("ink", 1)
	g.grid(HEART_ROWS, {"2": well, "3": well, "4": well, "w": well})
	return g.outlined(KitArt.c("ink", 4))


## The big bit, 8 x 8 with its outline (the HUD's is 7 x 7). `lit`: its pickup frame (all white).
static func bit(lit := false) -> KitBuf:
	var m := KitArt.ramp("mint")
	var g := KitBuf.new(6, 6).grid(BIT_ROWS, {"2": m[2], "3": m[3], "4": m[4], "5": m[4], "w": KitArt.WHITE})
	return (g.flashed() if lit else g).outlined(KitArt.ink())


## A key, 12 x 7 with its outline. Held: gold. Not held: a light grey ghost with the same ink
## outline (the HUD's dim violet key vanished on its ink box).
static func key(held: bool, white := false) -> KitBuf:
	var hi := KitArt.c("gold", 4) if held else KitArt.c("grey", 3)
	var lo := KitArt.c("gold", 2) if held else KitArt.c("grey", 1)
	var g := KitBuf.new(10, 5)
	for j in KEY_ROWS.size():
		for i in KEY_ROWS[j].length():
			if KEY_ROWS[j][i] == "4":
				g.put(i, j, hi if j < 3 else lo)
	return (g.flashed() if white else g).outlined(KitArt.ink())


## The bits window's width for a count of `n` (three digits at least, so it does not jump).
static func bits_w(n: int) -> int:
	return 13 + maxi(3, str(n).length()) * 6 + 3


## The keys window's width: `need` keys and "have/need" (need 0: the key-card slot, one key).
static func keys_w(need: int) -> int:
	if need <= 0:
		return 18
	return 4 + need * 13 + KitArt.text_width("%d/%d" % [need, need]) + 4


static func status_size(hearts_max: int, bits: int, need: int) -> Vector2i:
	return Vector2i(9 + hearts_max * HEART_STEP + 5 + bits_w(bits) + 5 + keys_w(need) + 9, BAR_H)


## Where things sit on the bar (art px from its top-left): "hearts" (the first heart), "bits" and
## "keys" (the windows' rects).
static func status_layout(hearts_max: int, bits: int, need: int) -> Dictionary:
	var hx := 9
	var bx := hx + hearts_max * HEART_STEP + 5
	var kx := bx + bits_w(bits) + 5
	return {"hearts": Vector2i(hx, 4), "bits": Rect2i(bx, 3, bits_w(bits), 14), "keys": Rect2i(kx, 3, keys_w(need), 14)}


## The bar's fixed part: the board, a screw at each end, the two windows, the traces that join the
## hearts to the windows, a brass rail along the bottom. Hearts, the bit, the count and the keys
## are drawn on top by the node (they animate).
static func status_case(hearts_max: int, bits: int, need: int) -> KitBuf:
	var sz := status_size(hearts_max, bits, need)
	var lay := status_layout(hearts_max, bits, need)
	var g := KitBuf.new(sz.x, sz.y + 1)
	var m := KitArt.ramp("mint")
	g.tint(1, 1, sz.x, sz.y, KitArt.SHADE)
	board(g, 0, 0, sz.x, sz.y, false)
	KitTower.screw(g, 3, 3)
	KitTower.screw(g, 3, sz.y - 6)
	KitTower.screw(g, sz.x - 6, 3)
	KitTower.screw(g, sz.x - 6, sz.y - 6)
	var br: Rect2i = lay["bits"]
	var kr: Rect2i = lay["keys"]
	# The hearts' rail: a trace under them, running on into the bits window.
	var hx: int = (lay["hearts"] as Vector2i).x
	g.rect(hx, sz.y - 4, br.position.x - hx, 1, m[1])
	g.rect(br.end.x, 9, kr.position.x - br.end.x, 1, m[1]).rect(br.end.x, 11, kr.position.x - br.end.x, 1, m[1])
	inset(g, br.position.x, br.position.y, br.size.x, br.size.y)
	inset(g, kr.position.x, kr.position.y, kr.size.x, kr.size.y)
	# The brass rail.
	g.rect(8, sz.y - 2, sz.x - 16, 1, KitArt.c("gold", 1))
	return g


## The bits count, in the board's big LCD digits (5 x 9), right-aligned in a `w` wide buffer.
static func count(n: int, digits: int, lit: bool) -> KitBuf:
	var s := str(n)
	var g := KitBuf.new(digits * 6, 9)
	var col := KitArt.WHITE if lit else KitArt.c("mint", 3)
	for i in digits:
		KitArt.seg(g, i * 6, 0, "8", KitArt.c("mint", 0), 5, 9, 1)
	for i in s.length():
		KitArt.seg(g, (digits - s.length() + i) * 6, 0, s[i], col, 5, 9, 1)
	return g
