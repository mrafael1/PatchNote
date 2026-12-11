class_name KitDesk
extends RefCounted
## M122 (mockup v31, the title restarted; owner: "more details & more crispness", "computer screen
## on a desk => game menu on it"): the start screen's art. A computer on a desk at night, the game's
## menu on its screen over a real stage-1 room. Hard edges only: no scanline wash, no dither, no soft
## tint over the art; every object outlined and cel-shaded in the kit's ramps. The mockup's drawing
## code (.check/mockups/v31/title_mock.gd), ported as it is.
##
## The scene is drawn for the mockup's 534 x 300 frame; a wider or taller art frame (up to 640 x
## 360) keeps it centred on the desk: the wall, the panelling and the desk run on to the edges.
## Layers (CardTitle draws them in this order): back() (the room, the desk, the monitor, the things
## on the desk), room() on the screen, the walkers, the veil, menu(), glass(). The LED and the mug's
## steam are the host's (they move). Presentation only: no RNG (KitArt.hash3), no Tuning, no rules.

const FW := 534
const FH := 300
const SX := 131                      ## the screen's picture, in the 534 x 300 scene
const SY := 26
const SW := 272
const SH := 168
const DESK := 236                    ## the desk top's far edge
const LIP := 264                     ## its near edge
const PLATE := Vector2i(132, 19)     ## a menu row, screen px
const PLATE_Y := 54
const PLATE_STEP := 23
const VEIL := 0.62                   ## the menus' veil over the room on the screen
const LED := Vector2i(352, 209)      ## the power LED's lit square (5 x 5)
## The mug's steam: pairs of px rising from the mug (the host lifts them a px a tick).
const STEAM: Array[Vector2i] = [Vector2i(100, 226), Vector2i(101, 223), Vector2i(100, 220), Vector2i(99, 217),
		Vector2i(107, 225), Vector2i(108, 222), Vector2i(109, 219), Vector2i(108, 216), Vector2i(107, 213)]
const STEAM_TOP := 212
const STEAM_SPAN := 16
## The room's bugs on the screen: sprite, centre y, walk from x0 to x1 and back, px a second.
## The player stands at PLAYER (still).
const WALKERS := [["beetle", 60, 172, 240, 9.0], ["worm", 122, 176, 244, 6.0], ["spy", 52, 26, 92, 11.0],
		["beetle", 140, 104, 196, 8.0]]
const PLAYER := Vector2i(60, 96)


## Where the 534 x 300 scene sits in an art frame (centred, on the frame's foot).
static func offset(frame: Vector2i) -> Vector2i:
	var f := frame.max(Vector2i(FW, FH))
	return Vector2i((f.x - FW) / 2, f.y - FH)


## The screen's top-left in the frame.
static func screen_at(frame: Vector2i) -> Vector2i:
	return offset(frame) + Vector2i(SX, SY)


## Menu row `i` on the screen (screen px).
static func plate_rect(i: int) -> Rect2i:
	return Rect2i((SW - PLATE.x) / 2, PLATE_Y + i * PLATE_STEP, PLATE.x, PLATE.y)


## A walker's centre and facing at `t` seconds (ping-pong between its two ends).
static func walker_at(i: int, t: float) -> Array:
	var wk: Array = WALKERS[i]
	var span := float(int(wk[3]) - int(wk[2]))
	var d := fposmod(t * float(wk[4]) + i * 23.0, span * 2.0)
	var back_leg := d > span
	var x := int(wk[2]) + (span * 2.0 - d if back_leg else d)
	return [Vector2(roundf(x), float(wk[1])), back_leg]


static func _bg(i: int) -> Color:
	return KitSysop.beige(i)


static func _beige() -> Array:
	return [_bg(0), _bg(1), _bg(2), _bg(3), _bg(4)]


static func _c(n: String, i: int) -> Color:
	return KitArt.c(n, i)


## The desk's wood: 0 shadow, 1 half shadow, 2 top, 3 grain light, 4 lip light.
static func wood(i: int) -> Color:
	return [Color.html("#3a1c14"), Color.html("#4d2714"), _c("gold", 0), Color.html("#7a4516"), _c("gold", 1)][i]


## An outlined box in a ramp: lit top and left, dark right and foot.
static func _box(b: KitBuf, x: int, y: int, w: int, h: int, r: Array, mid := 2) -> void:
	b.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, r[mid])
	b.rect(x + 1, y + 1, w - 2, 1, r[mini(4, mid + 2)]).rect(x + 1, y + 2, 1, h - 3, r[mini(4, mid + 1)])
	b.rect(x + w - 2, y + 2, 1, h - 3, r[mid - 1]).rect(x + 1, y + h - 2, w - 2, 1, r[mid - 1])


## A hard two-step shadow on the desk top: a dark core and a 1 px paler edge.
static func _shadow(b: KitBuf, x: int, y: int, w: int, h: int) -> void:
	b.rect(x - 1, y, w + 2, h, wood(1)).rect(x, y - 1, w, h + 2, wood(1)).rect(x, y, w, h, wood(0))


# --- the back: everything that does not move ---------------------------------------------------

## The whole frame: the wall, the desk, the monitor (its screen left for the layers), the things.
static func back(frame: Vector2i) -> KitBuf:
	var f := frame.max(Vector2i(FW, FH))
	var o := offset(f)
	var b := KitBuf.new(f.x, f.y)
	_base(b, o.x, o.y)
	var s := KitBuf.new(FW, FH)
	_base(s, 0, 0)
	_wall(s)
	_desk(s)
	_monitor(s)
	_things(s)
	b.blit(s, o.x, o.y)
	return b


## What runs on past the scene's edges: the papered wall, the rail, the panelling, the desk top,
## its lip and its front, in phase with the scene at (`ox`, `oy`).
static func _base(b: KitBuf, ox: int, oy: int) -> void:
	var ink := KitArt.ink()
	var w1 := _c("ink", 1)
	var w2 := _c("ink", 2)
	var w3 := _c("ink", 3)
	b.rect(0, 0, b.w, b.h, w1)
	for x in range(posmod(ox + 7, 16), b.w, 16):
		b.rect(x, 0, 1, oy + 168, ink.lerp(w1, 0.5)).rect(x + 1, 0, 1, oy + 168, w1.lerp(w2, 0.5))
	var ry := oy + 166
	b.rect(0, ry, b.w, 6, ink).rect(0, ry + 1, b.w, 4, w3).rect(0, ry + 1, b.w, 1, _c("ink", 4)).rect(0, ry + 4, b.w, 1, w2)
	b.rect(0, oy + 172, b.w, 64, w2)
	for x in range(posmod(ox - 10, 58) - 58, b.w, 58):
		var py := oy + 172
		b.rect(x, py, 1, 64, ink).rect(x + 1, py, 1, 64, w3)
		b.rect(x + 8, py + 8, 42, 1, ink).rect(x + 8, py + 8, 1, 48, ink).rect(x + 8, py + 56, 43, 1, w3).rect(x + 50, py + 8, 1, 48, w3)
	var dy := oy + DESK
	var ly := oy + LIP
	b.rect(0, dy - 1, b.w, 1, ink)
	b.rect(0, dy, b.w, LIP - DESK, wood(2)).rect(0, dy, b.w, 1, wood(1))
	for i in 30 * b.w / FW:
		var h := KitArt.hash3(i, 7, 3)
		var gy := dy + 3 + (h % 8) * 3
		var gx := (h / 16) % b.w
		b.rect(gx, gy, 20 + (h / 256) % 44, 1, wood(1)).rect(gx + 5, gy + 1, 10 + (h / 64) % 22, 1, wood(3))
	b.rect(0, ly, b.w, 5, ink).rect(0, ly, b.w, 1, _c("gold", 2)).rect(0, ly + 1, b.w, 2, wood(4)).rect(0, ly + 3, b.w, 1, wood(3))
	b.rect(0, ly + 5, b.w, b.h - ly - 5, wood(1)).rect(0, ly + 5, b.w, 2, wood(0))


## The wall's things: the lamp's light, the window, the shelf, the cork board.
static func _wall(b: KitBuf) -> void:
	var ink := KitArt.ink()
	var w1 := _c("ink", 1)
	# The lamp's light: a hard cone on the wall.
	for y in range(150, DESK):
		var half := 14 + (y - 150) * 46 / 86
		for x in range(62 - half, 62 + half):
			var c := b.at(x, y)
			b.put(x, y, c.lerp(_c("gold", 3), 0.16 if absi(x - 62) < half - 6 else 0.07))
	# The window: a night sky, a moon, a skyline with lit rooms.
	b.rect(12, 18, 84, 106, ink)
	_box(b, 13, 19, 82, 104, KitArt.ramp("bone"), 2)
	b.rect(18, 24, 72, 94, ink).rect(19, 25, 70, 92, _c("floor", 0)).rect(19, 78, 70, 39, _c("floor", 1)).rect(19, 100, 70, 17, _c("floor", 2))
	for st: Array in [[24, 30], [37, 44], [52, 29], [80, 36], [70, 52], [29, 60], [84, 66], [46, 70], [61, 40]]:
		b.put(st[0], st[1], _c("bone", 4))
	b.put(37, 43, _c("cyan", 3)).put(37, 45, _c("cyan", 3)).put(36, 44, _c("cyan", 3)).put(38, 44, _c("cyan", 3))
	b.disc_i(72, 40, 8, _c("bone", 3)).disc_i(71, 39, 7, _c("bone", 4)).disc_i(75, 37, 2, _c("bone", 3)).disc_i(69, 43, 1, _c("bone", 3))
	var tops := [[19, 92, 9], [28, 82, 8], [36, 96, 7], [43, 74, 11], [54, 88, 8], [62, 98, 6], [68, 80, 10], [78, 90, 11]]
	for t: Array in tops:
		b.rect(t[0], t[1], t[2], 117 - t[1], ink).rect(t[0], t[1], 1, 117 - t[1], _c("ink", 2))
		for wy in range(t[1] + 3, 115, 4):
			for wx in range(t[0] + 2, t[0] + t[2] - 1, 3):
				if KitArt.hash3(wx, wy, 5) % 3 == 0:
					b.rect(wx, wy, 2, 2, _c("gold", 3) if KitArt.hash3(wx, wy, 9) % 4 > 0 else _c("cyan", 3))
	b.rect(47, 70, 1, 4, ink).put(47, 69, _c("red", 3))
	b.rect(53, 24, 3, 94, ink).rect(54, 24, 1, 94, _c("bone", 3)).rect(18, 68, 72, 3, ink).rect(18, 69, 72, 1, _c("bone", 3))
	b.rect(8, 123, 92, 6, ink).rect(9, 124, 90, 4, _c("bone", 2)).rect(9, 124, 90, 1, _c("bone", 4)).rect(9, 127, 90, 1, _c("bone", 1))
	# The shelf: books, a data cache.
	b.rect(440, 66, 88, 7, ink).rect(441, 67, 86, 5, wood(3)).rect(441, 67, 86, 1, wood(4)).rect(441, 71, 86, 1, wood(1))
	b.rect(448, 73, 4, 9, ink).rect(449, 73, 2, 8, wood(2)).rect(516, 73, 4, 9, ink).rect(517, 73, 2, 8, wood(2))
	b.rect(441, 73, 86, 2, ink.lerp(w1, 0.4))
	var bx := 444
	for i in 7:
		var br: Array = KitArt.ramp(["cyan", "red", "lime", "violet", "orange", "bone", "magenta"][i])
		var bw := 6 + (i * 5) % 4
		var bh := 26 + (i * 7) % 12
		b.rect(bx, 66 - bh, bw + 2, bh + 1, ink).rect(bx + 1, 67 - bh, bw, bh - 1, br[2]).rect(bx + 1, 67 - bh, 1, bh - 1, br[3]).rect(bx + bw, 67 - bh, 1, bh - 1, br[1])
		b.rect(bx + 1, 70 - bh, bw, 1, br[4]).rect(bx + 1, 72 - bh, bw, 1, br[4]).rect(bx + 2, 56, bw - 2, 4, br[4]).rect(bx + 2, 57, bw - 2, 2, br[0]).rect(bx + 1, 63, bw, 1, br[1])
		bx += bw + 1
	var ch := KitArt.sprite("cache", 0)
	b.blit(ch, 526 - ch.w, 66 - ch.h)
	# The cork board: a BUG! sheet, notes, a string, V1.0.
	b.rect(444, 90, 82, 68, ink)
	_box(b, 445, 91, 80, 66, [wood(0), wood(1), wood(3), wood(4), _c("gold", 2)], 2)
	var cork := Color.html("#9c6a3c")
	var cork_lo := Color.html("#6e4526")
	b.rect(449, 95, 72, 58, ink).rect(450, 96, 70, 56, cork).rect(450, 96, 70, 1, cork_lo).rect(450, 96, 1, 56, cork_lo)
	for i in 40:
		var h := KitArt.hash3(i, 3, 11)
		b.put(451 + h % 68, 97 + (h / 128) % 54, Color.html("#b98450") if i % 2 == 0 else Color.html("#7f5230"))
	b.rect(453, 99, 30, 40, ink).rect(454, 100, 28, 38, _c("bone", 3)).rect(454, 100, 28, 1, _c("bone", 4)).rect(481, 101, 1, 37, _c("bone", 2))
	KitArt.text(b, "BUG!", 459, 101, _c("red", 2))
	b.rect(457, 111, 22, 18, _c("bone", 2)).rect(457, 111, 22, 1, _c("bone", 1)).rect(457, 111, 1, 18, _c("bone", 1))
	var wb := KitArt.sprite("beetle", 0)
	b.blit(wb, 468 - wb.w / 2, 120 - wb.h / 2)
	b.rect(458, 132, 20, 1, _c("bone", 1)).rect(461, 135, 14, 1, _c("bone", 1))
	b.rect(467, 98, 3, 3, ink).put(468, 99, _c("red", 3))
	for n: Array in [[488, 99, "mint"], [503, 104, "magenta"], [489, 120, "cyan"], [504, 124, "gold"]]:
		var nr := KitArt.ramp(n[2])
		b.rect(n[0], n[1], 15, 15, ink).rect(n[0] + 1, n[1] + 1, 13, 13, nr[3]).rect(n[0] + 1, n[1] + 1, 13, 1, nr[4]).rect(n[0] + 1, n[1] + 12, 13, 2, nr[2])
		for i in 3:
			b.rect(n[0] + 3, n[1] + 4 + i * 3, 9 - (i * 5 + n[0]) % 5, 1, nr[1])
		b.rect(n[0] + 6, n[1] - 1, 3, 3, ink).put(n[0] + 7, n[1], _c("red", 3))
	for p: Vector2i in KitBuf.points(469, 99, 495, 98) + KitBuf.points(495, 98, 510, 103) + KitBuf.points(510, 103, 511, 123):
		b.put(p.x, p.y, _c("red", 2))
	b.rect(487, 139, 30, 12, ink).rect(488, 140, 28, 10, _c("bone", 4))
	KitArt.text(b, "V1.0", 492, 141, _c("ink", 2))


## The desk's own marks: the plank joints, the lamp's pool of light, the drawers.
static func _desk(b: KitBuf) -> void:
	var ink := KitArt.ink()
	for x in [96, 262, 438]:
		b.rect(x, DESK + 1, 1, LIP - DESK - 1, wood(0)).rect(x + 1, DESK + 1, 1, LIP - DESK - 1, wood(3))
	for y in range(DESK + 1, LIP):
		var half := 62 - absi(y - (DESK + 12)) * 2
		for x in range(62 - half, 62 + half):
			var c := b.at(x, y)
			b.put(x, y, c.lerp(_c("gold", 3), 0.22 if absi(x - 62) < half - 8 else 0.1))
	for x in [10, 184, 358]:
		b.rect(x, LIP + 10, 166, 30, ink).rect(x + 1, LIP + 11, 164, 28, wood(2)).rect(x + 1, LIP + 11, 164, 1, wood(3)).rect(x + 1, LIP + 11, 1, 28, wood(3))
		b.rect(x + 4, LIP + 14, 158, 1, wood(0)).rect(x + 4, LIP + 14, 1, 22, wood(0))
		for g in 4:
			var h := KitArt.hash3(x, g, 2)
			b.rect(x + 10 + h % 110, LIP + 18 + g * 4, 16 + (h / 128) % 30, 1, wood(1))
		b.rect(x + 68, LIP + 20, 30, 7, ink).rect(x + 69, LIP + 21, 28, 5, _c("gold", 2)).rect(x + 69, LIP + 21, 28, 1, _c("gold", 4)).rect(x + 69, LIP + 25, 28, 1, _c("gold", 1)).rect(x + 73, LIP + 23, 20, 1, _c("gold", 0))


static func _monitor(b: KitBuf) -> void:
	var ink := KitArt.ink()
	# Its hard shadow on the wall, the neck, the foot and the foot's shadow on the desk.
	b.rect(114, 16, 322, 212, ink.lerp(_c("ink", 1), 0.35))
	_shadow(b, 214, DESK + 3, 132, 7)
	b.rect(231, 218, 72, 16, ink).rect(232, 218, 70, 15, _bg(1)).rect(232, 218, 70, 4, _bg(0))
	for i in 8:
		b.rect(236 + i * 8, 223, 1, 9, _bg(0)).rect(237 + i * 8, 223, 1, 9, _bg(2))
	_box(b, 201, 231, 132, 11, _beige())
	b.rect(202, 239, 130, 2, _bg(1)).rect(206, 242, 10, 1, ink).rect(318, 242, 10, 1, ink)
	# The case.
	b.rect(108, 7, 318, 214, ink).rect(106, 9, 322, 210, ink)
	b.rect(108, 9, 318, 210, _bg(2)).rect(107, 10, 320, 208, _bg(2))
	b.rect(108, 9, 318, 2, _bg(4)).rect(108, 11, 318, 1, _bg(3)).rect(107, 11, 2, 204, _bg(4)).rect(109, 12, 1, 202, _bg(3))
	b.rect(423, 12, 4, 204, _bg(1)).rect(108, 214, 318, 4, _bg(1)).rect(108, 218, 318, 1, _bg(0)).rect(426, 14, 1, 202, _bg(0))
	for i in 14:
		b.rect(134 + i * 19, 13, 13, 2, _bg(0)).rect(134 + i * 19, 15, 13, 1, _bg(4))
	for sc: Array in [[112, 14], [419, 14], [112, 209], [419, 209]]:
		b.rect(sc[0], sc[1], 3, 3, _bg(0)).put(sc[0] + 1, sc[1] + 1, _bg(4)).put(sc[0] + 3, sc[1] + 1, _bg(4)).put(sc[0] + 1, sc[1] + 3, _bg(4))
	# The bezel: a moulding line, the recess, the glass' frame.
	b.rect(119, 17, 296, 1, _bg(1)).rect(119, 17, 1, 188, _bg(1)).rect(119, 204, 296, 1, _bg(4)).rect(414, 17, 1, 188, _bg(4))
	b.rect(122, 19, 290, 184, _bg(1)).rect(122, 19, 290, 3, _bg(0)).rect(122, 19, 3, 184, _bg(0))
	b.rect(125, 200, 287, 3, _bg(3)).rect(409, 22, 3, 181, _bg(3)).rect(125, 202, 287, 1, _bg(4)).rect(411, 22, 1, 181, _bg(4))
	b.rect(127, 22, 280, 176, ink)
	b.rect(128, 196, 278, 1, _c("ink", 2)).rect(405, 23, 1, 174, _c("ink", 2))
	# The chin: the badge, the stripes, the grille, two dials, the LED, the power button.
	b.rect(124, 206, 53, 11, ink).rect(125, 207, 51, 9, _c("grey", 0)).rect(125, 207, 51, 1, _c("grey", 1))
	KitArt.text(b, "SYSOP-14", 128, 207, _c("gold", 3))
	b.rect(180, 207, 17, 9, ink)
	for i in 5:
		var hue: String = ["red", "orange", "gold", "lime", "cyan"][i]
		b.rect(181 + i * 3, 208, 3, 7, _c(hue, 2)).rect(181 + i * 3, 208, 3, 1, _c(hue, 3))
	for r in 3:
		for cc in 20:
			b.rect(216 + cc * 4, 208 + r * 3, 3, 1, _bg(0)).rect(216 + cc * 4, 209 + r * 3, 3, 1, _bg(4))
	for i in 2:
		var dx := 316 + i * 17
		b.disc_i(dx, 211, 5, ink).disc_i(dx, 211, 4, _bg(1)).disc_i(dx - 1, 210, 3, _bg(3)).rect(dx + i * 2 - 1, 207, 1, 4, ink).put(dx - 3, 209, _bg(4))
	b.rect(LED.x - 2, LED.y - 2, 9, 9, ink).rect(LED.x - 1, LED.y - 1, 7, 7, _bg(0))
	led(b, LED.x, LED.y, true)
	_box(b, 366, 205, 46, 12, _beige(), 3)
	for i in 4:
		b.rect(371 + i * 6, 208, 4, 6, _bg(1)).rect(371 + i * 6, 208, 4, 1, _bg(0))
	b.rect(402, 208, 6, 6, _bg(0)).rect(403, 209, 4, 4, _bg(2)).rect(404, 207, 2, 4, ink)
	# A note on the bezel.
	b.rect(410, 30, 23, 21, ink).rect(411, 31, 21, 19, _c("gold", 3)).rect(411, 31, 21, 2, _c("gold", 4)).rect(411, 47, 21, 3, _c("gold", 2)).rect(428, 46, 4, 4, _c("gold", 1))
	for i in 3:
		b.rect(414, 36 + i * 3, 14 - i * 3, 1, _c("gold", 0))
	b.rect(414, 45, 3, 3, _c("red", 2))


## The power LED's 5 x 5 square at (x, y): lit lime, or dark.
static func led(b: KitBuf, x: int, y: int, on: bool) -> void:
	if on:
		b.rect(x, y, 5, 5, _c("lime", 2)).rect(x, y, 5, 2, _c("lime", 3)).put(x + 1, y + 1, _c("lime", 4))
	else:
		b.rect(x, y, 5, 5, _c("lime", 0)).put(x + 1, y + 1, _c("lime", 1))


## What stands on the desk (the mug's steam is the host's: it rises).
static func _things(b: KitBuf) -> void:
	var ink := KitArt.ink()
	# The lamp: a foot, a bent arm, a red shade, the bulb.
	_shadow(b, 28, DESK + 14, 44, 5)
	b.rect(24, 244, 40, 8, ink).rect(25, 245, 38, 6, _c("red", 1)).rect(25, 245, 38, 1, _c("red", 3)).rect(25, 246, 38, 1, _c("red", 2))
	var arm := KitBuf.points(42, 244, 30, 196) + KitBuf.points(30, 196, 52, 160)
	for p: Vector2i in arm:
		b.rect(p.x - 1, p.y, 4, 1, ink)
	for p: Vector2i in arm:
		b.rect(p.x, p.y, 2, 1, _c("grey", 2)).put(p.x, p.y, _c("grey", 4))
	b.disc_i(31, 196, 3, ink).disc_i(31, 196, 2, _c("gold", 2)).put(30, 195, _c("gold", 4))
	for j in 16:
		var hw := 7 + j
		b.rect(62 - hw - 1, 138 + j, hw * 2 + 2, 1, ink)
	b.rect(38, 154, 48, 2, ink)
	for j in 15:
		var hw := 7 + j
		b.rect(62 - hw, 139 + j, hw * 2, 1, _c("red", 2)).rect(62 - hw, 139 + j, 3, 1, _c("red", 4)).rect(62 - hw + 3, 139 + j, 4, 1, _c("red", 3)).rect(62 + hw - 5, 139 + j, 5, 1, _c("red", 1))
	b.rect(56, 135, 12, 4, ink).rect(57, 136, 10, 3, _c("red", 1)).rect(57, 136, 10, 1, _c("red", 3))
	b.rect(54, 155, 16, 4, ink).rect(55, 155, 14, 3, _c("gold", 4)).rect(57, 155, 10, 2, Color.WHITE)
	# The mug on a coaster.
	_shadow(b, 96, DESK + 20, 30, 4)
	b.rect(88, 254, 32, 4, ink).rect(89, 255, 30, 2, _c("bone", 1)).rect(89, 255, 30, 1, _c("bone", 3))
	b.rect(93, 230, 22, 26, ink).rect(94, 231, 20, 24, _c("cyan", 2)).rect(94, 231, 3, 24, _c("cyan", 4)).rect(97, 231, 2, 24, _c("cyan", 3)).rect(109, 231, 5, 24, _c("cyan", 1))
	b.rect(94, 231, 20, 2, _c("cyan", 0)).rect(95, 231, 18, 1, _c("brick", 1)).rect(94, 253, 20, 2, _c("cyan", 1))
	b.rect(115, 236, 7, 13, ink).rect(115, 238, 5, 9, _c("cyan", 2)).rect(115, 240, 3, 5, wood(2)).rect(119, 238, 1, 9, _c("cyan", 1))
	var bug: Array[String] = ["#.#.#", ".###.", "#####", ".###.", "#.#.#"]
	for j in 5:
		for i in 5:
			if bug[j][i] == "#":
				b.rect(99 + i * 2, 238 + j * 2, 2, 2, _c("bone", 4))
	# The keyboard: a top of capped keys and a front.
	_shadow(b, 182, 262 - 4, 180, 5)
	b.rect(176, 240, 182, 23, ink).rect(177, 241, 180, 17, _bg(2)).rect(177, 241, 180, 1, _bg(4)).rect(177, 242, 1, 16, _bg(3)).rect(356, 242, 1, 16, _bg(1))
	b.rect(177, 258, 180, 4, _bg(1)).rect(177, 258, 180, 1, _bg(0)).rect(177, 261, 180, 1, _bg(0))
	b.rect(180, 243, 146, 14, _bg(0)).rect(330, 243, 24, 14, _bg(0))
	for r in 4:
		for k in 18:
			var kx: int = 181 + k * 8 + int([0, 2, 3, 1][r])
			var ky := 244 + r * 3
			if kx + 7 > 326 or (r == 3 and k >= 4 and k <= 11):
				continue
			var top := _bg(4)
			if r == 0 and k == 0:
				top = _c("red", 3)
			elif r == 0 and k >= 14:
				top = _c("grey", 3)
			b.rect(kx, ky, 7, 3, _bg(1)).rect(kx, ky, 6, 2, top)
	b.rect(214, 253, 62, 3, _bg(1)).rect(214, 253, 61, 2, _bg(4))
	for a: Array in [[339, 247], [332, 250], [339, 250], [346, 250]]:
		b.rect(a[0], a[1], 6, 3, _bg(1)).rect(a[0], a[1], 5, 2, _bg(4))
	b.rect(332, 244, 3, 1, _c("lime", 3)).rect(337, 244, 3, 1, _c("red", 2)).rect(342, 244, 3, 1, _bg(2))
	# The mouse and its cord.
	for p: Vector2i in KitBuf.points(380, 246, 372, 240) + KitBuf.points(372, 240, 360, 244):
		b.rect(p.x, p.y, 2, 2, ink)
	_shadow(b, 376, 258, 22, 3)
	b.rect(372, 245, 22, 14, ink).rect(373, 246, 20, 12, _bg(3)).rect(373, 246, 20, 1, _bg(4)).rect(373, 246, 20, 5, _bg(4)).rect(382, 246, 2, 5, _bg(0)).rect(373, 251, 20, 1, _bg(0)).rect(373, 256, 20, 2, _bg(1)).rect(392, 247, 1, 10, _bg(1))
	b.put(372, 245, wood(2)).put(393, 245, wood(2)).put(372, 258, wood(0)).put(393, 258, wood(0))
	# A box of floppies, one leaning out.
	_shadow(b, 418, 258, 50, 4)
	for i in 4:
		var fr: Array = KitArt.ramp(["violet", "cyan", "red", "lime"][i])
		var fx := 416 + i * 10
		var fy := 222 - (3 if i == 1 else 0)
		b.rect(fx, fy, 12, 22, ink).rect(fx + 1, fy + 1, 10, 20, fr[2]).rect(fx + 1, fy + 1, 10, 1, fr[4]).rect(fx + 1, fy + 2, 1, 19, fr[3]).rect(fx + 3, fy + 2, 6, 5, _c("grey", 3)).rect(fx + 6, fy + 3, 2, 3, fr[0]).rect(fx + 2, fy + 9, 8, 8, _c("bone", 4))
		b.rect(fx + 3, fy + 11, 6, 1, _c("bone", 1)).rect(fx + 3, fy + 13, 4, 1, _c("bone", 1))
	_box(b, 412, 238, 52, 22, KitArt.ramp("grey"), 2)
	b.rect(413, 239, 50, 2, _c("grey", 1)).rect(420, 244, 36, 13, ink).rect(421, 245, 34, 11, _c("bone", 4))
	KitArt.text(b, "SAVES", 425, 246, _c("ink", 2))
	# SYSOP's terminal, a key card, two bits, a beetle.
	var so := KitSysop.body("happy", "", 3, 0, true, 0)
	_shadow(b, 484, 254, 28, 4)
	b.blit(so, 483, 224)
	b.blit(KitArt.sprite("keycard", 0), 392, 248)
	b.blit(KitArt.sprite("bit", 0), 136, 250).blit(KitArt.sprite("bit", 2), 147, 254)
	_shadow(b, 150, 250, 12, 2)
	b.blit(KitArt.sprite("beetle", 1, false, true), 148, 236)


## The steam's two tones (a px and its lit twin right of it).
static func steam_cols() -> Array:
	return [_c("grey", 3), _c("ink", 4)]


# --- the screen ------------------------------------------------------------------------------

## The picture's room: a stage-1 room cut to the screen (SW x SH).
static func room() -> KitBuf:
	var s := KitBuf.new(SW, SH)
	var r := KitBoot.room(17, 11, [], [[5, 4, 2, 2], [11, 6, 2, 2]], 0)
	s.img.blit_rect(r.img, Rect2i(0, 4, SW, SH), Vector2i.ZERO)
	return s


## The menu over the veil (see-through elsewhere): the logo, the build, the rows (`sel` gold-framed,
## with an arrow each side), the foot line.
static func menu(sel: int, caps: Array, version: String, foot: String) -> KitBuf:
	var s := KitBuf.new(SW, SH)
	var lg := logo()
	s.blit(lg, (SW - lg.w) / 2, 12)
	if version != "":
		KitArt.text(s, version, (SW - KitArt.text_width(version)) / 2, 40, _c("mint", 2))
	var gd := KitArt.ramp("gold")
	for i in caps.size():
		var r := plate_rect(i)
		var x := r.position.x
		var y := r.position.y
		KitArt.panel(s, x, y, PLATE.x, PLATE.y, "dark")
		var cap := String(caps[i])
		if i == sel:
			s.rect(x - 1, y - 1, PLATE.x + 2, 1, gd[3]).rect(x - 1, y + PLATE.y, PLATE.x + 2, 1, gd[2])
			s.rect(x - 1, y - 1, 1, PLATE.y + 2, gd[3]).rect(x + PLATE.x, y - 1, 1, PLATE.y + 2, gd[2])
			for k in 3:
				s.rect(x - 9 + k, y + 7 + k, 1, 5 - k * 2, gd[4])
				s.rect(x + PLATE.x + 8 - k, y + 7 + k, 1, 5 - k * 2, gd[4])
		KitArt.text(s, cap, x + (PLATE.x - KitArt.text_width(cap, true)) / 2, y + 4, gd[4] if i == sel else _c("bone", 3), true, null, KitArt.ink())
	KitArt.text(s, foot, (SW - KitArt.text_width(foot)) / 2, 152, _c("bone", 3), false, null, KitArt.ink())
	return s


## "PATCH NOTES": twice the big font, cut at 1 px (a lit top, a dark foot), outlined, a deep drop.
static func logo() -> KitBuf:
	var tb := KitArt.text_buf("PATCH NOTES", _c("gold", 3), true, _c("gold", 4))
	var big := KitBuf.new(tb.w * 2, tb.h * 2)
	for yy in tb.h:
		for xx in tb.w:
			var col := tb.img.get_pixel(xx, yy)
			if col.a > 0.0:
				big.rect(xx * 2, yy * 2, 2, 2, col)
	var top := _c("gold", 4).lerp(Color.WHITE, 0.6)
	var cut := big.mapped(func(c: Color, x: int, y: int) -> Color:
		if not big.filled(x, y - 1):
			return top
		if not big.filled(x, y + 1):
			return _c("gold", 1)
		if not big.filled(x + 1, y):
			return _c("gold", 2)
		if not big.filled(x - 1, y):
			return _c("gold", 4)
		return c)
	var o := cut.outlined(KitArt.ink())
	var out := KitBuf.new(o.w + 2, o.h + 2)
	var deep := _c("gold", 0)
	var ink := KitArt.ink()
	out.blit(o.mapped(func(_c2: Color, _x: int, _y: int) -> Color: return deep), 1, 2)
	out.blit(o.mapped(func(_c2: Color, _x: int, _y: int) -> Color: return ink), 2, 2)
	out.blit(o.mapped(func(_c2: Color, _x: int, _y: int) -> Color: return deep), 1, 1)
	out.blit(o, 0, 0)
	return out


## The glass over the picture (SW x SH, see-through elsewhere): cut corners, two hard light bars,
## a lit rim, a hot spot.
static func glass() -> KitBuf:
	var b := KitBuf.new(SW, SH)
	var ink := KitArt.ink()
	for c: Array in [[0, 0, 1, 1], [SW - 1, 0, -1, 1], [0, SH - 1, 1, -1], [SW - 1, SH - 1, -1, -1]]:
		var cut := [6, 4, 3, 2, 1, 1]
		for i in cut.size():
			var n: int = cut[i]
			b.rect(c[0] if c[2] > 0 else c[0] - n + 1, c[1] + i * c[3], n, 1, ink)
	for j in 40:
		var x := 30 + (40 - j) / 2
		b.tint(x, 8 + j, 16, 1, Color(1, 1, 1, 0.07))
		b.tint(x + 22, 8 + j, 4, 1, Color(1, 1, 1, 0.07))
	b.tint(8, 1, SW - 60, 1, Color(1, 1, 1, 0.16)).tint(1, 8, 1, SH - 70, Color(1, 1, 1, 0.16))
	b.rect(9, 5, 5, 2, Color.WHITE).rect(8, 7, 3, 1, Color.WHITE).put(15, 5, _c("grey", 3))
	return b
