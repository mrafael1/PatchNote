class_name KitTower
extends RefCounted
## M71a (PLAN 0.16): the machine's left tower, the v13 cabinet mockup (round 3) ported: the
## weapon bay and its two weapon cards (gun drawing, key cap, rank pips, rounds tray, active or
## held), the Game Card board with its four units (a bare widget mount, three traces and the
## chip's bay on the room side), the pair rail, the board furniture, the brass trim, the frame
## bars above and under the view and the mascot's ledge. Art px; the tower is 102 wide and as
## tall as the art frame (300 in the mockup; a taller frame adds plain board under bay 4).
## Presentation only. The board is live: lights(t) lists the pixels that flicker.

const W := 102
const UNITS := 4
const WY0 := 66        ## the first unit's top
const PITCH := 57
const WP_H := 58       ## the weapon bay's height
const CARD_Y := 6
const CARD_H := 48
const CARD_W := 44
const CARD_X: Array[int] = [5, 52]   ## slot 1, slot 2
const CARD_PAD := Vector2i(3, 4)     ## a card buffer's margin (the key cap and the active ring)
const WW := 64         ## a widget mount
const WH := 44
const BAY_W := 28
const BAY_H := 32
const PERCH := Vector2i(13, -3)      ## the ledge: x its centre, y its top, from the room's bottom-left (art px)

const GUNS := {
	"pistol": [
		".WWWWWWWWWWWWWWWWW..",
		"WWwwwwwwwwwwwwwwWWk.",
		"WWWWWWWWWWWWWWWWWWk.",
		"WccWWWgggggggWWWWW..",
		".WWWWWWWWWWWWdddd...",
		"..WWWWWk..kW........",
		"..WWWWWk.okW........",
		"..WWWWWkkkk.........",
		"..WWWWd.............",
		".WWWWWd.............",
		".WWWWWd.............",
		".ddddd.............."],
	"shotgun": [
		"..........WWWWWWWWWWWWWWWWWWWW",
		".....WWWWWWwwwwwwwwwwwwwwwwwWk",
		".WWWWWWWWWWWWWWWWWWWWWWWWWWWW.",
		"WWWWWWWWWWWkGGGGGGGGGkWWWWWW..",
		"WWWWWWWdWWWkGyGGGGGGGk........",
		"WWWWWddkoWk.kkkkkkkkk.........",
		"WWWWd..kkk....................",
		"WWWd..........................",
		"ddd..........................."],
	"other": [
		".....WWWWWWWWWWWWWWWWW",
		"..WWWWwwwwwwwwwwwwwwWk",
		"WWWWWWWWWWWWWWWWWWWWW.",
		"WWWWWkGGGGGGkWWWWWWWW.",
		"WWWdkoGGGGGGkwwwwwwWk.",
		"WWd.kk.kkkkk.WWWWWWW..",
		"dd...................."],
}


## M74f: a rank cell's width (with its gap) on a weapon card holding `pips` cells.
static func pip_w(pips: int) -> int:
	return 9 if pips <= 3 else (7 if pips <= 5 else 6)


static func unit_y(i: int) -> int:
	return WY0 + i * PITCH


## A unit's widget mount (where M71b's widgets go), in tower art px.
static func mount_rect(i: int) -> Rect2i:
	return Rect2i(1, unit_y(i), WW, WH)


## A unit's chip bay, in tower art px.
static func bay_rect(i: int) -> Rect2i:
	return Rect2i(67, unit_y(i) + 16, BAY_W, BAY_H)


static func _plate_c(g: KitBuf, x: int, y: int, w: int, h: int, base: Color, hi: Color, lo: Color, mid: Color) -> void:
	g.rect(x + 1, y, w - 2, h, KitArt.ink()).rect(x, y + 1, w, h - 2, KitArt.ink())
	g.rect(x + 1, y + 1, w - 2, h - 2, base).rect(x + 1, y + 1, w - 2, 1, hi).rect(x + 1, y + 1, 1, h - 2, mid)
	g.rect(x + 1, y + h - 2, w - 2, 1, lo).rect(x + w - 2, y + 1, 1, h - 2, lo)


static func _plate(g: KitBuf, x: int, y: int, w: int, h: int, r: Array) -> void:
	_plate_c(g, x, y, w, h, r[2], r[4], r[1], r[3])


static func screw(g: KitBuf, x: int, y: int) -> void:
	g.rect(x, y, 3, 3, KitArt.ink()).rect(x, y, 2, 2, KitArt.c("gold", 3)).rect(x, y, 1, 1, KitArt.c("gold", 4))


static func _led(g: KitBuf, x: int, y: int, r: Array, on: bool) -> void:
	g.rect(x - 1, y - 1, 4, 4, KitArt.ink()).rect(x, y, 2, 2, r[3] if on else r[0])
	if on:
		g.rect(x, y, 1, 1, r[4])


# --- the tower's fixed art -------------------------------------------------------------------

## Everything of the tower that does not move: the case, the weapon bay's plate, the board with
## its four empty units and its furniture, the rail and the trim. Cards and lights go on top.
static func base(H := 300) -> KitBuf:
	H = maxi(H, 300)
	var g := KitBuf.new(W, H)
	var mint := KitArt.ramp("mint")
	var cyan := KitArt.ramp("cyan")
	var k := KitArt.ink()
	g.rect(0, 0, W, H, KitArt.c("brick", 0))
	# The weapon bay.
	_plate_c(g, -1, 1, 100, WP_H - 1, cyan[0], cyan[1], k, cyan[1])
	for i in range(0, 96, 4):
		for j in range((i / 4) % 2 * 2, WP_H - 6, 4):
			g.rect(2 + i, 4 + j, 1, 1, KitArt.BAY_DOT)
	# The Game Card.
	var cy := WP_H + 1
	_plate_c(g, -1, cy, 100, H + 2 - cy, mint[0], mint[1], KitArt.DEEP, mint[1])
	for i in 26 * H / 300:
		var h := KitArt.hash3(i, 3, 17)
		g.rect(2 + h % 92, cy + 4 + (h >> 8) % (H - 8 - cy), 1 + (h >> 4) % 3, 1, KitArt.BOARD_SPECK)
	_ribbon_v(g, 73, WP_H - 3, cy + 6)
	screw(g, 2, cy + 2)
	screw(g, 60, cy + 2)
	g.rect(8, cy + 3, 46, 1, mint[1]).rect(20, cy + 3, 1, 3, mint[1]).rect(40, cy + 3, 1, 3, mint[1])
	var g0 := unit_y(0) + 46
	var g1 := unit_y(1) + 46
	var g2 := unit_y(2) + 46
	var g3 := unit_y(3) + 46
	_caps(g, 4, g0)
	_tape_label(g, 25, g0 + 2, "0.1")
	g.rect(46, g0 + 6, 16, 1, mint[1]).rect(46, g0 + 3, 1, 4, mint[1])
	for i in 5:
		g.rect(5 + i * 5, g1 + 4, 4, 4, mint[1]).rect(6 + i * 5, g1 + 5, 2, 2, KitArt.c("gold", 2))
	g.rect(34, g1 + 3, 9, 5, k).rect(35, g1 + 4, 7, 3, KitArt.c("bone", 2)).rect(37, g1 + 4, 1, 3, KitArt.c("red", 2))
	g.rect(39, g1 + 4, 1, 3, KitArt.c("gold", 3)).rect(31, g1 + 5, 3, 1, KitArt.c("grey", 3)).rect(43, g1 + 5, 3, 1, KitArt.c("grey", 3))
	_led(g, 52, g1 + 4, mint, false)
	_led(g, 58, g1 + 4, KitArt.ramp("gold"), false)
	_ribbon(g, 8, g2 + 1, 54, g2 + 1, 2)
	_fingers(g, 3, H - 7, 46, 7)
	if H >= 340:
		_spare(g, 300, H - 12)
	g.rect(4, g3 + 3, 30, 1, mint[1]).rect(4, g3 + 3, 1, 4, mint[1]).rect(33, g3, 1, 4, mint[1])
	# The pair rail down the room side of the bays.
	var rx := 95
	var y0 := unit_y(0) + 20
	var y1 := unit_y(UNITS - 1) + 44
	g.rect(rx - 1, y0 - 1, 4, y1 - y0 + 2, KitArt.DEEP).rect(rx, y0, 2, y1 - y0, mint[1])
	for i in UNITS:
		g.rect(rx - 1, unit_y(i) + 28, 4, 6, k).rect(rx, unit_y(i) + 29, 2, 4, KitArt.c("gold", 1))
	for i in UNITS:
		_unit(g, 1, unit_y(i), i)
	# The brass trim on the room side.
	g.rect(W - 4, 0, 1, H, k).rect(W - 3, 0, 1, H, KitArt.c("gold", 3)).rect(W - 2, 0, 1, H, KitArt.c("gold", 1)).rect(W - 1, 0, 1, H, k)
	for i in range(0, H, 50):
		g.rect(W - 3, i + 24, 2, 2, KitArt.c("gold", 4)).rect(W - 3, i + 26, 2, 1, k)
	return g


## The board under bay 4 on a taller frame: no bay yet (a fifth may come), only a dashed silk
## outline where one would sit, its three stub traces, a row of test pads and two screws.
static func _spare(g: KitBuf, y0: int, y1: int) -> void:
	var m := KitArt.ramp("mint")
	var k := KitArt.ink()
	for i in range(2, 62, 4):
		g.rect(1 + i, y0, 2, 1, m[1]).rect(1 + i, y1 - 1, 2, 1, m[1])
	for i in range(2, y1 - y0 - 2, 4):
		g.rect(1, y0 + i, 1, 2, m[1]).rect(64, y0 + i, 1, 2, m[1])
	for i in 3:
		g.rect(70 + i * 7, y0 + 6 + i * 5, 1, y1 - y0 - 10 - i * 5, m[1])
		g.rect(69 + i * 7, y0 + 5 + i * 5, 3, 3, m[1]).rect(70 + i * 7, y0 + 6 + i * 5, 1, 1, k)
	for i in 6:
		g.rect(10 + i * 6, y0 + 10, 4, 4, m[1]).rect(11 + i * 6, y0 + 11, 2, 2, KitArt.c("gold", 2))
	g.rect(10, y0 + 22, 40, 1, m[1]).rect(49, y0 + 22, 1, 10, m[1]).rect(10, y0 + 22, 1, 6, m[1])
	screw(g, 4, y0 + 4)
	screw(g, 58, y1 - 8)


## One empty unit: three idle traces from the mount to the bay, the bare mount, the empty bay.
static func _unit(g: KitBuf, ux: int, wy: int, n: int) -> void:
	var bx := ux + 66
	var by := wy + 16
	var ex := ux + 63
	for k in 3:
		var tx := bx + 6 + k * 7
		var ty := wy + 12 - k * 4
		g.rect(tx - 1, ty - 1, 3, by - ty + 1, KitArt.DEEP).rect(ex, ty - 1, tx - ex + 2, 3, KitArt.DEEP)
		g.rect(tx, ty, 1, by - ty, KitArt.c("mint", 1)).rect(ex, ty, tx - ex, 1, KitArt.c("mint", 1))
	_mount(g, ux, wy, n)
	_bay(g, bx, by, n)


## An empty widget mount: bare board. Standoffs, a pin header on the bay side, a silk outline
## and number, fan-out traces, and parts that differ per bay.
static func _mount(g: KitBuf, x: int, y: int, n: int) -> void:
	var m := KitArt.ramp("mint")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	for i in range(2, WW - 2, 4):
		g.rect(x + i, y, 2, 1, m[1]).rect(x + i, y + WH - 1, 2, 1, m[1])
	for i in range(2, WH - 2, 4):
		g.rect(x, y + i, 1, 2, m[1]).rect(x + WW - 1, y + i, 1, 2, m[1])
	for q: Array in [[2, 2], [WW - 6, 2], [2, WH - 6], [WW - 6, WH - 6]]:
		g.rect(x + q[0] - 1, y + q[1] - 1, 6, 6, m[1]).rect(x + q[0], y + q[1], 4, 4, k).rect(x + q[0], y + q[1], 3, 3, gd[2])
		g.rect(x + q[0], y + q[1], 1, 1, gd[4]).rect(x + q[0] + 1, y + q[1] + 1, 1, 1, k)
	g.rect(x + WW - 12, y + 9, 8, 26, k).rect(x + WW - 11, y + 10, 6, 24, KitArt.c("ink", 1))
	for i in 6:
		g.rect(x + WW - 10, y + 11 + i * 4, 2, 2, gd[3]).rect(x + WW - 7, y + 11 + i * 4, 2, 2, gd[2])
	for i in 4:
		var e := (n + i) % 3 * 3
		g.rect(x + 24 + i * 3, y + 13 + i * 5, WW - 36 - i * 3, 1, m[1]).rect(x + 24 + i * 3, y + 13 + i * 5, 1, 4 + e, m[1])
		g.rect(x + 23 + i * 3, y + 16 + i * 5 + e, 3, 3, m[1]).rect(x + 24 + i * 3, y + 17 + i * 5 + e, 1, 1, k)
	KitArt.seg(g, x + 9, y + 9, str(n + 1), m[2], 8, 13, 2)
	g.rect(x + 8, y + 25, 10, 1, m[1])
	var gr := KitArt.ramp("grey")
	match n % 4:
		0:
			g.rect(x + 8, y + 29, 7, 9, k).rect(x + 9, y + 30, 5, 7, KitArt.c("cyan", 2)).rect(x + 9, y + 30, 5, 2, gr[3])
			g.rect(x + 9, y + 30, 1, 7, KitArt.c("cyan", 4)).rect(x + 17, y + 32, 6, 4, k).rect(x + 18, y + 33, 4, 2, gr[2])
		1:
			g.rect(x + 8, y + 30, 12, 8, k).rect(x + 9, y + 31, 10, 6, KitArt.c("ink", 3))
			for i in 4:
				g.rect(x + 9 + i * 3, y + 29, 1, 1, gr[3]).rect(x + 9 + i * 3, y + 38, 1, 1, gr[3])
			g.rect(x + 10, y + 32, 2, 2, gr[2])
		2:
			g.rect(x + 8, y + 29, 7, 9, k).rect(x + 9, y + 30, 5, 7, KitArt.c("orange", 2)).rect(x + 9, y + 30, 5, 2, gr[3])
			g.rect(x + 9, y + 30, 1, 7, KitArt.c("orange", 4))
			for i in 3:
				g.rect(x + 18 + i * 4, y + 34, 3, 3, gd[1]).rect(x + 19 + i * 4, y + 35, 1, 1, k)
		_:
			g.rect(x + 8, y + 31, 5, 4, k).rect(x + 9, y + 32, 3, 2, gr[2]).rect(x + 15, y + 31, 5, 4, k)
			g.rect(x + 16, y + 32, 3, 2, KitArt.c("bone", 2)).rect(x + 8, y + 36, 14, 1, m[1])
	g.rect(x + 26, y + 5, 4, 4, k).rect(x + 27, y + 6, 2, 2, m[1])


## An empty bay (28 x 32): brass rim, dark throat, guide rails, spring contacts, the front lip
## with its number pips and the standby LED. A real slot on a live board, not a grey box.
static func _bay(g: KitBuf, x: int, y: int, n: int) -> void:
	var gd := KitArt.ramp("gold")
	var i_ := KitArt.ramp("ink")
	var k := KitArt.ink()
	g.rect(x + 1, y, 26, 32, k).rect(x, y + 1, 28, 30, k)
	g.rect(x + 1, y + 1, 26, 30, gd[1]).rect(x + 1, y + 1, 26, 1, gd[3]).rect(x + 1, y + 1, 1, 30, gd[2])
	g.rect(x + 2, y + 30, 25, 1, gd[0]).rect(x + 26, y + 2, 1, 29, gd[0])
	g.rect(x + 2, y + 2, 24, 27, k).rect(x + 3, y + 3, 22, 25, i_[0])
	g.rect(x + 3, y + 3, 22, 3, i_[1]).rect(x + 3, y + 3, 1, 25, i_[1]).rect(x + 24, y + 3, 1, 25, i_[1])
	g.rect(x + 5, y + 6, 1, 17, i_[3]).rect(x + 22, y + 6, 1, 17, i_[3]).rect(x + 5, y + 6, 2, 1, i_[4]).rect(x + 21, y + 6, 2, 1, i_[4])
	for i in 5:
		g.rect(x + 5 + i * 4, y + 21, 3, 6, gd[1]).rect(x + 5 + i * 4, y + 21, 2, 4, gd[3]).rect(x + 5 + i * 4, y + 21, 1, 1, gd[4])
	g.grid(["X...X", ".X.X.", "..X.."], {"X": i_[3]}, x + 12, y + 11)
	g.rect(x + 1, y + 27, 26, 4, k).rect(x + 2, y + 28, 24, 2, gd[2]).rect(x + 2, y + 28, 24, 1, gd[4])
	for i in n + 1:
		g.rect(x + 3 + i * 2, y + 29, 1, 1, k)
	g.rect(x + 20, y + 28, 5, 2, k).rect(x + 21, y + 28, 3, 1, KitArt.c("mint", 1))


static func _caps(g: KitBuf, x: int, y: int) -> void:
	var gr3 := KitArt.c("grey", 3)
	g.rect(x, y, 7, 11, KitArt.ink()).rect(x + 1, y + 1, 5, 9, KitArt.c("cyan", 2)).rect(x + 1, y + 1, 5, 2, gr3).rect(x + 1, y + 1, 1, 9, KitArt.c("cyan", 4))
	g.rect(x + 9, y + 2, 7, 9, KitArt.ink()).rect(x + 10, y + 3, 5, 7, KitArt.c("orange", 2)).rect(x + 10, y + 3, 5, 2, gr3).rect(x + 10, y + 3, 1, 7, KitArt.c("orange", 4))


static func _tape_label(g: KitBuf, x: int, y: int, s: String) -> void:
	var w := s.length() * 4 + 7
	var paper := KitArt.c("bone", 3)
	g.rect(x, y, w, 9, KitArt.ink()).rect(x + 1, y + 1, w - 2, 7, paper).rect(x + 1, y + 1, w - 2, 1, KitArt.c("bone", 4))
	g.rect(x, y + 2, 1, 2, paper).rect(x + w - 1, y + 5, 1, 2, paper)
	for i in s.length():
		if s[i] == ".":
			g.put(x + 5 + i * 4, y + 6, KitArt.ink())
		else:
			KitArt.digits(g, s[i], x + 4 + i * 4, y + 2, KitArt.ink())


static func _ribbon_cols() -> Array:
	return [KitArt.c("red", 2), KitArt.c("orange", 3), KitArt.c("gold", 3), KitArt.c("lime", 2), KitArt.c("cyan", 2), KitArt.c("violet", 2)]


static func _ribbon_v(g: KitBuf, x: int, y0: int, y1: int) -> void:
	var cols := _ribbon_cols()
	var gr3 := KitArt.c("grey", 3)
	g.rect(x - 1, y0, cols.size() * 2 + 2, y1 - y0, KitArt.ink())
	for i in cols.size():
		g.rect(x + i * 2, y0, 2, y1 - y0, cols[i]).tint(x + i * 2 + 1, y0, 1, y1 - y0, KitArt.alpha(KitArt.ink(), 0.25))
	g.rect(x - 2, y0 - 2, cols.size() * 2 + 4, 4, KitArt.ink()).rect(x - 1, y0 - 1, cols.size() * 2 + 2, 2, gr3)
	g.rect(x - 2, y1 - 2, cols.size() * 2 + 4, 4, KitArt.ink()).rect(x - 1, y1 - 1, cols.size() * 2 + 2, 2, gr3)


static func _ribbon(g: KitBuf, x0: int, y0: int, x1: int, y1: int, sag: int) -> void:
	var cols := _ribbon_cols()
	var n := absi(x1 - x0)
	for i in n + 1:
		var u := float(i) / n
		var yy := roundi(y0 + (y1 - y0) * u + sin(u * PI) * sag)
		var xx := x0 + (i if x1 > x0 else -i)
		g.rect(xx, yy - 1, 1, cols.size() + 2, KitArt.ink())
		for k in cols.size():
			g.rect(xx, yy + k, 1, 1, cols[k])
	g.rect(x0 - 2, y0 - 2, 4, 10, KitArt.ink()).rect(x0 - 1, y0 - 1, 2, 8, KitArt.c("grey", 3))
	g.rect(x1 - 1, y1 - 2, 4, 10, KitArt.ink()).rect(x1, y1 - 1, 2, 8, KitArt.c("grey", 3))


## The card's gold edge connector.
static func _fingers(g: KitBuf, x: int, y: int, w: int, h: int) -> void:
	g.rect(x, y, w, h, KitArt.ink())
	for i in range(1, w - 3, 4):
		g.rect(x + i, y + 1, 3, h - 1, KitArt.c("gold", 2)).rect(x + i, y + 1, 1, h - 1, KitArt.c("gold", 4)).rect(x + i, y + 1, 3, 1, KitArt.c("gold", 3))


# --- what flickers -----------------------------------------------------------------------------

## The live board at time t (seconds): [[x, y, w, h, Color]] in tower art px. Idle pulses run
## the traces, a header pin and a spring contact light up in turn, the standby LEDs breathe.
static func lights(t: float) -> Array:
	var out: Array = []
	var mint := KitArt.ramp("mint")
	for n in UNITS:
		var wy := unit_y(n)
		var ux := 1
		var bx := ux + 66
		var by := wy + 16
		var ex := ux + 63
		for k in 3:
			var tx := bx + 6 + k * 7
			var ty := wy + 12 - k * 4
			var length := (by - ty) + (tx - ex)
			var ph := (floori(t * 5) + k * 13 + n * 7) % (length + 44)
			if ph < by - ty:
				out.append([tx, by - 1 - ph, 1, 2, mint[3]])
			elif ph < length:
				out.append([tx - (ph - (by - ty)) - 1, ty, 2, 1, mint[3]])
		var hb := (floori(t * 6) + n * 3) % 18
		if hb < 6:
			out.append([ux + WW - 10, wy + 11 + hb * 4, 2, 2, Color.WHITE])
		if floori(t * 2 + n) % 4 == 0:
			out.append([ux + 27, wy + 6, 2, 2, mint[4]])
		var live := (floori(t * 5) + n * 2) % 9
		if live < 5:
			out.append([bx + 5 + live * 4, by + 21, 2, 2, Color.WHITE])
		if floori(t * 1.5 + n) % 3 == 0:
			out.append([bx + 21, by + 28, 3, 1, mint[3]])
	var g1 := unit_y(1) + 46
	var k8 := floori(t * 8)
	if (k8 >> 2) % 2:
		out.append([52, g1 + 4, 2, 2, mint[3]])
	if (k8 >> 3) % 2:
		out.append([58, g1 + 4, 2, 2, KitArt.c("gold", 3)])
	return out


# --- weapon cards ----------------------------------------------------------------------------

static func _gun_map(dim: bool) -> Dictionary:
	if dim:
		return {"W": KitArt.c("grey", 3), "w": KitArt.c("grey", 2), "g": KitArt.c("grey", 2), "d": KitArt.c("grey", 1),
			"k": KitArt.ink(), "o": KitArt.c("orange", 1), "c": KitArt.c("grey", 1), "G": KitArt.c("gold", 1), "y": KitArt.c("gold", 2)}
	return {"W": Color.WHITE, "w": KitArt.c("grey", 3), "g": KitArt.c("grey", 3), "d": KitArt.c("grey", 2),
		"k": KitArt.ink(), "o": KitArt.c("orange", 3), "c": KitArt.c("cyan", 3), "G": KitArt.c("gold", 3), "y": KitArt.c("gold", 4)}


## The gun drawing a weapon id shows ("other" for one the kit has no drawing of yet).
static func gun_of(weapon_id: String) -> String:
	return weapon_id if GUNS.has(weapon_id) and weapon_id != "other" else "other"


## A weapon card (44 x CARD_H in a buffer with CARD_PAD around it). `kind` is a weapon id;
## `num` its key; `rank` 0..4 pips; `rounds` of `max_rounds` lit in the tray; `bob` lifts the
## active gun one pixel (its idle). Active: the mint ring and a gold key cap. Held: sunk 2 px,
## dimmed, a bone key cap.
## M71c: `pips` is the rank cap (three: the card used to draw four while the cap was three).
## M71c.1: the drawing is KitGuns' big one; `maxed` (the rank is at the cap) turns the card
## gold: gold plate, gold frame, white-gold pips.
## M74f: `open` cells can be lit (the Level-up state's cap; the cells past it are drawn locked:
## a dark cell with a small padlock); `six`: the gun has its rank-6 mechanic (a gold star in the
## window's top-right corner, the sixth cell white-gold).
## M77: the plate's ramp by rarity (CardGuns.RAMPS: common, rare, epic, legendary).
const RARITY_RAMPS: Array[String] = ["bone", "cyan", "violet", "magenta"]
## A rarer card's rim: a light line round the plate (gold when maxed); a legendary card's rim is
## a prism (cyan, white, magenta stepping round it) and a light band crosses the plate at `shine`
## (0..SHINE-1; -1: no band, the still card under reduce_flashing).
const SHINE := 16


static func _rarity_rim(g: KitBuf, x: int, y: int, w: int, h: int, rarity: int, active: bool, maxed: bool, shine: int) -> void:
	var r := KitArt.ramp(RARITY_RAMPS[clampi(rarity, 0, 3)])
	var edge: Color = KitArt.c("gold", 4) if maxed else r[4 if active else 2]
	g.rect(x + 1, y + 1, w - 2, 1, edge).rect(x + 1, y + h - 2, w - 2, 1, edge).rect(x + 1, y + 1, 1, h - 2, edge).rect(x + w - 2, y + 1, 1, h - 2, edge)
	if rarity < 3 or not active:
		return
	var prism: Array[Color] = [KitArt.c("cyan", 4), Color.WHITE, KitArt.c("magenta", 4), KitArt.c("violet", 4)]
	var off := maxi(0, shine)
	for i in w - 2:
		g.put(x + 1 + i, y + 1, prism[(i / 3 + off) % 4]).put(x + 1 + i, y + h - 2, prism[(i / 3 + off + 2) % 4])
	for j in h - 2:
		g.put(x + 1, y + 1 + j, prism[(j / 3 + off + 1) % 4]).put(x + w - 2, y + 1 + j, prism[(j / 3 + off + 3) % 4])
	if shine >= 0:
		var bx := x - h + (shine * (w + h)) / SHINE
		for j in h - 4:
			for t in 2:
				var px := bx + j + t
				if px > x + 1 and px < x + w - 2:
					g.tint(px, y + h - 3 - j, 1, 1, Color(1, 1, 1, 0.35))


static func weapon_card(kind: String, active: bool, num: int, rank: int, rounds: int, max_rounds: int, bob := false, pips := 3,
		maxed := false, key_cap := true, open := 99, six := false, rarity := 0, shine := -1) -> KitBuf:
	var g := KitBuf.new(CARD_W + CARD_PAD.x * 2 + 1, CARD_H + CARD_PAD.y * 2 + 2)
	var x := CARD_PAD.x
	var y := CARD_PAD.y
	var w := CARD_W
	var h := CARD_H
	if max_rounds > 12:   # M77: a big magazine (the Packet SMG, the Firewall) shows as 12 rounds, each a share
		rounds = ceili(rounds * 12.0 / max_rounds)
		max_rounds = 12
	# M77: the plate is the gun's rarity (common bone, rare cyan, epic violet, legendary magenta);
	# a maxed common card stays gold as before, a maxed rarer one keeps its colour with a gold rim.
	var bone := KitArt.ramp("gold") if maxed and rarity == 0 else KitArt.ramp(RARITY_RAMPS[clampi(rarity, 0, 3)])
	var col := KitArt.ramp(String(KitGuns.HELD[KitGuns.kind_of(kind).trim_suffix(KitGuns.EVO)]["a"])) if kind != "shotgun" else KitArt.ramp("orange")
	var k := KitArt.ink()
	var ah := h - 26
	var ring := KitArt.ramp("gold") if maxed else KitArt.ramp("mint")
	if not active:
		y += 2
	else:
		g.rect(x - 1, y - 2, w + 2, h + 4, k).rect(x - 2, y - 1, w + 4, h + 2, k)
		g.rect(x - 1, y - 1, w + 2, h + 2, ring[3]).rect(x - 1, y - 1, w + 2, 1, ring[4]).rect(x - 1, y + h, w + 2, 1, ring[1])
	if active:
		_plate(g, x, y, w, h, bone)
	else:
		_plate_c(g, x, y, w, h, bone[1], bone[2], bone[0], bone[1])
	if rarity > 0:
		_rarity_rim(g, x, y, w, h, rarity, active, maxed, shine)
	# The window.
	g.rect(x + 2, y + 2, w - 4, ah + 2, k).rect(x + 3, y + 3, w - 6, ah, col[1 if active else 0]).rect(x + 3, y + 3, w - 6, 1, col[0])
	if active:
		for i in ah - 5:
			g.rect(x + w - 9 - i, y + 4 + i, 3, 1, col[2]).rect(x + w - 16 - i, y + 4 + i, 1, 1, col[2])
	g.rect(x + 3, y + ah - 2, w - 6, 5, col[0]).rect(x + 3, y + ah - 2, w - 6, 1, col[2] if active else col[1])
	for i in range(0, w - 8, 4):
		g.rect(x + 4 + i, y + ah + 1, 2, 1, col[1] if active else k)
	var gr: Array = KitGuns.big_rows(kind)
	var gw := String(gr[0]).length()
	var gx := x + ((w - gw) >> 1) + 2
	var gy := y + 3 + ((ah - 3 - gr.size()) >> 1) + (-1 if active and bob else 0)
	var shade := KitArt.alpha(KitArt.ink(), 0.5)
	var ink_map := {}
	var map := KitGuns.map(kind, not active)
	for key: String in map:
		ink_map[key] = k
	for j in gr.size():
		for i in String(gr[j]).length():
			if String(gr[j])[i] != ".":
				g.tint(gx + 1 + i, gy + 2 + j, 1, 1, shade)
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		g.grid(gr, ink_map, gx + d.x, gy + d.y)
	g.grid(gr, map, gx, gy)
	# Rank: a pip per rank up to the cap.
	var ry := y + ah + 6
	var pw := pip_w(pips)
	for i in pips:
		var on := i < rank
		var cx := x + 4 + i * pw
		if not on and i >= open:
			# M74f: past the state's cap: a dark cell with a small padlock.
			g.rect(cx, ry + 1, pw - 1, 5, k).rect(cx + 1, ry + 2, pw - 3, 3, KitArt.c("ink", 0))
			var lx := cx + (pw - 1) / 2 - 1
			g.rect(lx, ry + 3, 3, 2, KitArt.c("ink", 3)).put(lx, ry + 2, KitArt.c("ink", 2)).put(lx + 2, ry + 2, KitArt.c("ink", 2))
			continue
		g.rect(cx, ry + 1, pw - 1, 5, k).rect(cx + 1, ry + 2, pw - 3, 3, KitArt.c("gold", 3) if on else KitArt.c("ink", 2))
		g.rect(cx + 1, ry + 2, pw - 3, 1, (Color.WHITE if maxed else KitArt.c("gold", 4)) if on else KitArt.c("ink", 1))
		if on and i == 5:
			g.rect(cx + 1, ry + 3, pw - 3, 1, Color.WHITE)
	if six:
		# M74f: the rank-6 mechanic: a small gold star in the window's bottom-left corner (the
		# slot's keycap covers the top-left, the bullet-mod tiles the top-right).
		g.grid(["..k..", ".kGk.", "kGWGk", ".kGk.", "..k.."], {"k": k, "G": KitArt.c("gold", 4), "W": Color.WHITE}, x + 4, y + ah - 8)
	if pips > 0 and pips <= 3:
		g.rect(x + 33, ry + 2, 7, 3, k).rect(x + 34, ry + 3, 5, 1, col[3 if active else 1])
	# The rounds tray.
	var ay := y + h - 13
	g.rect(x + 3, ay, w - 6, 10, k).rect(x + 4, ay + 1, w - 8, 8, KitArt.c("ink", 1))
	# M75 (owner, from the M74f captures): a shotgun or a launcher keeps its shells whatever its
	# magazine (a big magazine used to turn them into slim bullets).
	var shells := kind.trim_suffix(KitGuns.EVO) in ["shotgun", "launcher"]
	var slim := max_rounds > 4 and not shells
	# M74f: a big magazine (+50% / +100%) never spills out of the tray: past 6 rounds they narrow,
	# past 8 they stack in two rows of short rounds, centred.
	var inner := w - 8
	var rows := 1 if max_rounds <= 8 else 2
	var per := ceili(max_rounds / float(rows))
	var step := mini(6, inner / maxi(1, per))
	var bw := mini(4, step - 1)
	var bh := 6 if rows == 1 else 3
	var bx0 := x + 4 + maxi(1, (inner - (per * step - (step - bw))) / 2)
	for i in max_rounds:
		var lv := i < rounds
		if slim:
			var bx := bx0 + (i % per) * step
			var by := ay + 2 if rows == 1 else ay + 1 + (i / per) * 4
			g.rect(bx, by, bw, bh, KitArt.c("gold", 2) if lv else KitArt.c("ink", 2))
			if lv:
				g.rect(bx, by, 1, bh, KitArt.c("gold", 4)).rect(bx, by, bw, mini(2, bh - 1), KitArt.c("orange", 3))
				if rows == 1 and bw >= 3:
					g.rect(bx + 1, by - 1, bw - 2, 1, KitArt.c("orange", 3))
		else:
			# Shells: up to 4 as before (9 px apart); up to 6 closer in one row; past 6 two rows of
			# short shells, centred.
			var srows := 1 if max_rounds <= 6 else 2
			var sper := ceili(max_rounds / float(srows))
			var sstep := mini(9, inner / maxi(1, sper))
			var sw := mini(7, sstep - 1)
			var sh := 6 if srows == 1 else 3
			var sx0 := x + 4 + maxi(1, (inner - (sper * sstep - (sstep - sw))) / 2)
			var sx := sx0 + (i % sper) * sstep
			var sy := ay + 2 if srows == 1 else ay + 1 + (i / sper) * 4
			g.rect(sx, sy, sw, sh, KitArt.c("red", 2) if lv else KitArt.c("ink", 2))
			if lv:
				if srows == 1:
					g.rect(sx, sy, sw, 1, KitArt.c("red", 4)).rect(sx, sy + 4, sw, 2, KitArt.c("gold", 3)).rect(sx, sy + 4, 2, 2, KitArt.c("gold", 4))
				else:
					g.rect(sx, sy, sw, 1, KitArt.c("red", 4)).rect(sx, sy + 2, sw, 1, KitArt.c("gold", 3)).rect(sx, sy + 2, 1, 1, KitArt.c("gold", 4))
	if not active:
		g.tint(x + 1, y + 1, w - 2, h - 2, KitArt.alpha(KitArt.ink(), 0.22))
	if key_cap:   # M74b: the armory's offers wear no key
		_key(g, x - 2, y - 3, str(num), active)
	return g


## M71c.1: a weapon slot with nothing in it: the dim outline of a card, like an empty bay.
static func empty_card(num: int) -> KitBuf:
	var g := KitBuf.new(CARD_W + CARD_PAD.x * 2 + 1, CARD_H + CARD_PAD.y * 2 + 2)
	var x := CARD_PAD.x
	var y := CARD_PAD.y + 2
	var k := KitArt.ink()
	var i1 := KitArt.c("ink", 1)
	var i3 := KitArt.c("ink", 3)
	g.rect(x, y, CARD_W, CARD_H, k).rect(x + 1, y + 1, CARD_W - 2, CARD_H - 2, i1)
	for i in range(2, CARD_W - 2, 4):
		g.rect(x + i, y + 1, 2, 1, i3).rect(x + i, y + CARD_H - 2, 2, 1, i3)
	for j in range(2, CARD_H - 2, 4):
		g.rect(x + 1, y + j, 1, 2, i3).rect(x + CARD_W - 2, y + j, 1, 2, i3)
	# The seat: a dim gun outline and the contacts.
	var rows := KitGuns.big_rows("other")
	var gx := x + (CARD_W - String(rows[0]).length()) / 2
	var m := {}
	for key_s: String in KitGuns.map("other"):
		m[key_s] = KitArt.c("ink", 2)
	g.grid(rows, m, gx, y + 10)
	for i in 5:
		g.rect(x + 6 + i * 7, y + CARD_H - 9, 4, 3, KitArt.c("gold", 1)).put(x + 6 + i * 7, y + CARD_H - 9, KitArt.c("gold", 2))
	g.grid([".X.", "XXX", ".X."], {"X": i3}, x + CARD_W / 2 - 1, y + 26)
	_key(g, x - 2, y - 5, str(num), false)
	return g


static func _key(g: KitBuf, x: int, y: int, ch: String, lit: bool) -> void:
	KitCard.key(g, x, y, ch, lit)


# --- the frame around the view and the ledge -------------------------------------------------

## The case bar above (top = true) or under the view, view_w x 6, with its screws.
static func frame_bar(view_w: int, top: bool, bar_h := 6) -> KitBuf:
	bar_h = maxi(bar_h, 4)
	var g := KitBuf.new(view_w, bar_h)
	g.rect(0, 0, view_w, bar_h, KitArt.c("brick", 0))
	if top:
		g.rect(0, bar_h - 1, view_w, 1, KitArt.ink())
	else:
		g.rect(0, 0, view_w, 1, KitArt.ink()).rect(0, 1, view_w, 1, KitArt.c("brick", 1))
	var sy := (bar_h - 3) / 2 + (0 if top else 1)
	for x in range(48, view_w - 8, 40):
		if top or x > 48:
			screw(g, x, sy)
	return g


## The mascot's perch: a brass ledge (28 x 4) on the frame's bottom-left corner.
static func ledge() -> KitBuf:
	var g := KitBuf.new(28, 4)
	g.rect(0, 0, 28, 4, KitArt.ink()).rect(1, 0, 26, 3, KitArt.c("gold", 2)).rect(1, 0, 26, 1, KitArt.c("gold", 4)).rect(1, 2, 26, 1, KitArt.c("gold", 1))
	g.put(3, 1, KitArt.ink()).put(24, 1, KitArt.ink())
	return g
