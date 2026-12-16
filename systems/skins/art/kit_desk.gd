class_name KitDesk
extends RefCounted
## M122 / M122.1 (mockup v33, "night desk"): the start screen's art. A dark room lit by the CRT
## alone: hard light bands baked into every layer (`band`, `shade`), a lit top edge on the desk
## things facing the screen, shadows falling toward the camera. A low camera: a deep desk top with
## bigger things in front. The mockup's drawing code (.check/mockups/v33/title_layers.gd), ported
## as it is, night only (its "room light on" variant is not built).
##
## Layers, back to front (TitleDesk draws them): wall_bg (it slides with the mouse, WM / WT spare px),
## wall_objs and the poster (slide with it), desk (slides the other way, Polish 2026-12-16) and
## monitor_layer (still; `mid` is both at rest), the screen (M117.5:
## the hub's desktop, a CardHub; then veil, menu, glass), props, the mug and the two desk bugs (slide with the desk), the keys
## pressed. Drawn for the mockup's 534 x 300 and centred on the frame's foot; a wider or taller frame
## (up to 640 x 360) runs the wall and the desk on to its edges. No RNG, no Tuning, no rules.

const FW := 534
const FH := 300
const SX := 131                      ## the screen's picture, in the 534 x 300 scene
const SY := 20
const SW := 272
const SH := 168
const DESK := 218                    ## the desk top's far edge
const LIP := 292                     ## its near edge
const WM := 8                        ## the wall's spare px left and right (parallax)
const WT := 4                        ## and above
const MUG := Vector2i(84, 238)   # Polish (owner 2026-12-16): its foot sunk in the holder (coaster_front, drawn over it)
const MUG_SIZE := Vector2i(38, 30)
const POSTER := Vector2i(18, 17)
const POSTER_SIZE := Vector2i(70, 99)
const BEETLE := Vector2i(128, 266)
const SPY := Vector2i(486, 250)
const PLATE := Vector2i(132, 19)     ## a menu row, screen px
const PLATE_X := 70
const PLATE_Y := 54
const PLATE_STEP := 23
const VEIL := 0.5                    ## the menus' veil over the desktop on the screen (M117.5: the hub's, lighter: it reads)
const NOTE := Vector2i(410, 24)      ## M118: the sticky note on the monitor case's right border, scene px
                                     ## (the monitor's 30, lifted 6 as the case; WHAT'S NEW lives there)
const NOTE_SIZE := Vector2i(23, 21)
const LED := Vector2i(352, 203)      ## the power LED's lit square (5 x 5), the monitor lifted 6 px


## Where the 534 x 300 scene sits in an art frame (centred, on the frame's foot).
static func offset(frame: Vector2i) -> Vector2i:
	var f := frame.max(Vector2i(FW, FH))
	return Vector2i((f.x - FW) / 2, f.y - FH)


## The screen's top-left in the frame.
static func screen_at(frame: Vector2i) -> Vector2i:
	return offset(frame) + Vector2i(SX, SY)


## Menu row `i` on the screen (screen px).
static func plate_rect(i: int) -> Rect2i:
	return Rect2i(PLATE_X, PLATE_Y + i * PLATE_STEP, PLATE.x, PLATE.y)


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


## A see-through hard shadow.
static func _sh(b: KitBuf, x: int, y: int, w: int, h: int) -> void:
	b.tint(x, y, w, h, KitArt.alpha(KitArt.ink(), 0.5))


# --- the light ---------------------------------------------------------------------------------

## How far a scene px is from the screen's light: 0 lit, 1 half, 2 dark. Hard steps.
static func band(x: int, y: int) -> int:
	var dx := maxf(absf(x - 267.0) - 150.0, 0.0)
	var dy := maxf(y - 228.0, 0.0) * 0.75
	var d := sqrt(dx * dx + dy * dy)
	return 0 if d < 28.0 else (1 if d < 108.0 else 2)


static func shade(c: Color, bd: int) -> Color:
	if bd == 0:
		var l := c.lerp(Color(0.35, 0.55, 1.0), 0.1)
		return Color(l.r, l.g, l.b, c.a)
	if bd == 1:
		return Color(c.r * 0.64, c.g * 0.64, c.b * 0.8, c.a)
	return Color(c.r * 0.4, c.g * 0.4, c.b * 0.6, c.a)


## A layer under the night light. (ox, oy): where the buffer's (0, 0) sits in the scene; `rim` lights
## the top edge of what faces the screen; `fixed` takes one band for the whole buffer.
static func lit(b: KitBuf, ox: int, oy: int, rim: bool, fixed := false) -> KitBuf:
	var fb := band(ox + 8, oy + 8)
	var rim_col := Color(0.55, 0.8, 1.0)
	return b.mapped(func(c: Color, x: int, y: int) -> Color:
		var bd := fb if fixed else band(x + ox, y + oy)
		var o := shade(c, bd)
		if rim and c.a >= 1.0 and bd < 2 and b.at(x, y - 1).a < 1.0:
			o = o.lerp(rim_col, 0.55)
		return o)


## The screen's light on the desk (added, in three hard bands): its colour.
static func glow_col(a: float) -> Color:
	return Color(70.0 / 255.0, 120.0 / 255.0, 1.0, a)


## PLAY: the picture brightens (added).
static func brighten_col(a: float) -> Color:
	return Color(110.0 / 255.0, 150.0 / 255.0, 1.0, a)


## A pressed key: its well and its lowered top (under the night light).
static func key_cols() -> Array:
	return [shade(_bg(0), 1), shade(_bg(3), 1)]


static func led_off() -> Color:
	return _c("lime", 0)


static func steam_cols() -> Array:
	return [_c("grey", 3), _c("ink", 4)]


# --- layer 0: the wall -------------------------------------------------------------------------

## The papered wall, the rail and the panelling, for the whole frame plus the parallax spare: the
## buffer's (0, 0) is the frame's (-WM, -WT).
static func wall_bg(frame: Vector2i) -> KitBuf:
	var f := frame.max(Vector2i(FW, FH))
	var o := offset(f)
	var ink := KitArt.ink()
	var w1 := _c("ink", 1)
	var w2 := _c("ink", 2)
	var w3 := _c("ink", 3)
	var bw := f.x + WM * 2
	var bx0 := WM + o.x                  # a scene x plus this is a buffer x
	var by0 := WT + o.y
	var b := KitBuf.new(bw, by0 + 226)
	b.rect(0, 0, bw, b.h, w1)
	# Paper: a wide panel every 24 px, a small diamond in every other cell.
	for n in range(-ceili(float(bx0) / 24.0) - 1, ceili(float(bw) / 24.0) + 1):
		var x := -3 + 24 * n + bx0
		if x + 3 < 0 or x >= bw:
			continue
		b.rect(x, 0, 2, by0 + 150, ink.lerp(w1, 0.45)).rect(x + 2, 0, 1, by0 + 150, w1.lerp(w2, 0.6))
		var sy := 6 - 20 * ceili(float(by0) / 20.0)
		while sy < 142:
			var mx := x + 13
			var my := sy + by0 + (10 if posmod(n, 2) == 0 else 0)
			b.put(mx, my - 1, w2).put(mx - 1, my, w2).put(mx + 1, my, w2).put(mx, my + 1, w2).put(mx, my, w3)
			sy += 20
	# The rail, then panelled wood down to the desk.
	var ry := by0 + 150
	b.rect(0, ry, bw, 7, ink).rect(0, ry + 1, bw, 5, w3).rect(0, ry + 1, bw, 1, _c("ink", 4)).rect(0, ry + 4, bw, 2, w2)
	b.rect(0, ry + 7, bw, 80, w2)
	for n in range(-ceili(float(bx0) / 62.0) - 1, ceili(float(bw) / 62.0) + 1):
		var x := -18 + 62 * n + bx0
		b.rect(x, ry + 7, 1, 80, ink).rect(x + 1, ry + 7, 1, 80, w3)
		b.rect(x + 8, ry + 14, 46, 1, ink).rect(x + 8, ry + 14, 1, 44, ink).rect(x + 8, ry + 58, 47, 1, w3).rect(x + 54, ry + 14, 1, 44, w3)
		b.rect(x + 11, ry + 17, 40, 1, w1).rect(x + 11, ry + 17, 1, 38, w1)
	return lit(b, -bx0, -by0, false)


static func _note(b: KitBuf, x: int, y: int, w: int, h: int, ramp: String, txt: String, sx: int) -> void:
	var nr := KitArt.ramp(ramp)
	_sh(b, x + sx, y + 2, w, h)
	b.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, nr[3]).rect(x + 1, y + 1, w - 2, 1, nr[4]).rect(x + 1, y + h - 3, w - 2, 2, nr[2])
	b.rect(x + w - 4, y + h - 4, 3, 3, nr[1])
	var lines := txt.split("\n")
	for i in lines.size():
		KitArt.text(b, lines[i], x + (w - KitArt.text_width(lines[i])) / 2, y + 4 + i * 9, nr[0])
	b.rect(x + w / 2 - 1, y - 1, 3, 3, KitArt.ink()).put(x + w / 2, y, _c("red", 3))


## The wall's things (scene px): notes, the shelf, the calendar, the poster's shadow.
static func wall_objs() -> KitBuf:
	var ink := KitArt.ink()
	var b := KitBuf.new(FW, FH)
	# The poster's shadow stays on the wall (the light is at the screen: shadows fall outward).
	_sh(b, POSTER.x - 3, POSTER.y + 6, 70, 96)
	_note(b, 12, 120, 33, 25, "mint", "SHIP\nIT!", -2)
	_note(b, 54, 117, 29, 25, "magenta", "FIX\nBUG", -2)
	_note(b, 497, 92, 31, 16, "cyan", "V1.0", 2)
	# The shelf: books, a data cache.
	_sh(b, 443, 68, 88, 3)
	b.rect(440, 60, 88, 8, ink).rect(441, 61, 86, 6, wood(3)).rect(441, 61, 86, 1, wood(4)).rect(441, 65, 86, 2, wood(1))
	b.rect(448, 68, 4, 10, ink).rect(449, 68, 2, 9, wood(2)).rect(516, 68, 4, 10, ink).rect(517, 68, 2, 9, wood(2))
	var bx := 444
	for i in 7:
		var br: Array = KitArt.ramp(["cyan", "red", "lime", "violet", "orange", "bone", "magenta"][i])
		var bw := 6 + (i * 5) % 4
		var bh := 26 + (i * 7) % 12
		b.rect(bx, 60 - bh, bw + 2, bh + 1, ink).rect(bx + 1, 61 - bh, bw, bh - 1, br[2]).rect(bx + 1, 61 - bh, 1, bh - 1, br[3]).rect(bx + bw, 61 - bh, 1, bh - 1, br[1])
		b.rect(bx + 1, 64 - bh, bw, 1, br[4]).rect(bx + 1, 66 - bh, bw, 1, br[4]).rect(bx + 2, 50, bw - 2, 4, br[4]).rect(bx + 2, 51, bw - 2, 2, br[0]).rect(bx + 1, 57, bw, 1, br[1])
		bx += bw + 1
	var ch := KitArt.sprite("cache", 0)
	b.blit(ch, 526 - ch.w, 60 - ch.h)
	# The calendar: a spiral, the month, the days, today circled.
	_sh(b, 448, 86, 44, 54)
	b.rect(446, 82, 44, 56, ink).rect(447, 83, 42, 54, _c("bone", 3)).rect(447, 83, 42, 11, _c("red", 2)).rect(447, 83, 42, 1, _c("red", 3)).rect(447, 93, 42, 1, _c("red", 1))
	for i in 7:
		b.rect(450 + i * 6, 80, 2, 5, ink).put(450 + i * 6, 81, _c("grey", 3))
	KitArt.text(b, "DEC", 459, 84, _c("bone", 4))
	for r in 5:
		for cl in 6:
			var cc := _c("bone", 1)
			if r * 6 + cl == 10:
				cc = _c("red", 2)
			b.rect(451 + cl * 6, 99 + r * 7, 4, 4, cc)
			if r * 6 + cl < 10:
				b.put(452 + cl * 6, 100 + r * 7, _c("bone", 3)).put(453 + cl * 6, 101 + r * 7, _c("bone", 3))
	b.rect(447, 135, 42, 2, _c("bone", 2))
	return lit(b, 0, 0, false)


## The WANTED poster, its pin at the top centre (POSTER_SIZE).
static func poster() -> KitBuf:
	var b := KitBuf.new(POSTER_SIZE.x, POSTER_SIZE.y)
	KitArt.panel(b, 0, 3, 70, 96, "paper")
	KitArt.text(b, "WANTED", 7, 9, _c("red", 2), true)
	b.rect(7, 22, 56, 40, _c("bone", 1)).rect(8, 23, 54, 38, _c("bone", 2)).rect(8, 23, 54, 1, _c("bone", 1)).rect(8, 23, 1, 38, _c("bone", 1))
	for i in 4:
		b.rect(9, 28 + i * 9, 52, 1, _c("bone", 1))
	var wb := KitArt.sprite("beetle", 0)
	b.blit(wb, 35 - wb.w / 2, 43 - wb.h / 2)
	KitArt.text(b, "BEETLE.EXE", (70 - KitArt.text_width("BEETLE.EXE")) / 2, 66, _c("ink", 2))
	KitArt.text(b, "2 BITS", (70 - KitArt.text_width("2 BITS")) / 2, 79, _c("red", 1))
	b.rect(1, 92, 68, 1, _c("bone", 2))
	# A torn corner and the pin.
	b.rect(64, 93, 6, 6, KitBuf.CLEAR).rect(63, 93, 1, 6, KitArt.ink()).rect(64, 92, 6, 1, KitArt.ink())
	b.rect(33, 0, 4, 4, KitArt.ink()).rect(34, 1, 2, 2, _c("red", 3))
	return lit(b, POSTER.x, POSTER.y, false)


# --- layer 1: the desk and the monitor ---------------------------------------------------------

## Polish (owner 2026-12-16: "parallax should move the table & the items on it"): the desk top is
## its own layer, sliding with the props; DM px spare left and right, DB below. The monitor stays.
const DM := 8
const DB := 4


## The desk top (seen from above: boards wider toward the camera) across the whole frame plus the
## spare: the buffer's (0, 0) is the frame's (-DM, 0).
static func desk(frame: Vector2i) -> KitBuf:
	var f := frame.max(Vector2i(FW, FH))
	var o := offset(f)
	var ink := KitArt.ink()
	var W := f.x + DM * 2
	var H := f.y + DB
	var ox := o.x + DM   # the scene's x in this buffer
	var d := KitBuf.new(W, H)
	var top := o.y + DESK
	d.rect(0, top - 1, W, 1, ink)
	d.rect(0, top, W, LIP - DESK, wood(2)).rect(0, top, W, 1, wood(1))
	var seams := [230, 246, 268]
	for sy: int in seams:
		d.rect(0, o.y + sy, W, 1, wood(0)).rect(0, o.y + sy + 1, W, 1, wood(3))
	for i in 46 * W / FW:
		var h := KitArt.hash3(i, 7, 3)
		var gy := DESK + 3 + (h % 23) * 3
		if gy in seams or gy - 1 in seams or gy + 1 in seams:
			continue
		var gx := (h / 16) % W
		d.rect(gx, o.y + gy, 22 + (h / 256) % 50, 1, wood(1)).rect(gx + 6, o.y + gy + 1, 10 + (h / 64) % 26, 1, wood(3))
	var rows := [DESK, 230, 246, 268, LIP]
	for r in 4:
		for j in range(-1, ceili(float(W) / 180.0) + 1):
			var x := (KitArt.hash3(r, j, 9) % 150) + j * 180 + ox
			d.rect(x, o.y + rows[r] + 2, 1, rows[r + 1] - rows[r] - 2, wood(0)).rect(x + 1, o.y + rows[r] + 2, 1, rows[r + 1] - rows[r] - 2, wood(3))
	var ly := o.y + LIP
	d.rect(0, ly, W, 1, _c("gold", 2)).rect(0, ly + 1, W, 2, wood(4)).rect(0, ly + 3, W, H - ly - 3, wood(1)).rect(0, ly + 3, W, 1, wood(0))
	return lit(d, -ox, -o.y, false)


## The monitor (still) and its shadow on the desk (frame px).
static func monitor_layer(frame: Vector2i) -> KitBuf:
	var f := frame.max(Vector2i(FW, FH))
	var o := offset(f)
	var d := KitBuf.new(f.x, f.y)
	_sh(d, o.x + 203, o.y + 236, 128, 3)
	d = lit(d, -o.x, -o.y, false)
	# The monitor, drawn 6 px lower then lifted; a shade darker than the room (its face is unlit).
	var m := KitBuf.new(FW, FH)
	_monitor(m)
	m = m.mapped(func(c: Color, _x: int, _y: int) -> Color: return Color(c.r * 0.8, c.g * 0.8, c.b * 0.9, c.a))
	d.blit(m, o.x, o.y - 6)
	return d


## The desk and the monitor at rest, as one (frame px).
static func mid(frame: Vector2i) -> KitBuf:
	var f := frame.max(Vector2i(FW, FH))
	var d := KitBuf.new(f.x, f.y)
	d.blit(desk(frame), -DM, 0)
	d.blit(monitor_layer(frame), 0, 0)
	return d


static func _monitor(b: KitBuf) -> void:
	var ink := KitArt.ink()
	# The neck and the foot.
	b.rect(231, 218, 72, 16, ink).rect(232, 218, 70, 15, _bg(1)).rect(232, 218, 70, 4, _bg(0))
	for i in 8:
		b.rect(236 + i * 8, 223, 1, 9, _bg(0)).rect(237 + i * 8, 223, 1, 9, _bg(2))
	_box(b, 201, 231, 132, 11, _beige())
	b.rect(202, 239, 130, 2, _bg(1))
	# The case.
	b.rect(108, 7, 318, 214, ink).rect(106, 9, 322, 210, ink)
	b.rect(108, 9, 318, 210, _bg(2)).rect(107, 10, 320, 208, _bg(2))
	b.rect(108, 9, 318, 2, _bg(4)).rect(108, 11, 318, 1, _bg(3)).rect(107, 11, 2, 204, _bg(4)).rect(109, 12, 1, 202, _bg(3))
	b.rect(423, 12, 4, 204, _bg(1)).rect(108, 214, 318, 4, _bg(1)).rect(108, 218, 318, 1, _bg(0)).rect(426, 14, 1, 202, _bg(0))
	for i in 14:
		b.rect(134 + i * 19, 13, 13, 2, _bg(0)).rect(134 + i * 19, 15, 13, 1, _bg(4))
	for sc: Array in [[112, 14], [419, 14], [112, 209], [419, 209]]:
		b.rect(sc[0], sc[1], 3, 3, _bg(0)).put(sc[0] + 1, sc[1] + 1, _bg(4)).put(sc[0] + 3, sc[1] + 1, _bg(4)).put(sc[0] + 1, sc[1] + 3, _bg(4))
	# Side vents.
	for i in 9:
		b.rect(111, 60 + i * 8, 5, 2, _bg(0)).rect(111, 62 + i * 8, 5, 1, _bg(4))
		b.rect(418, 60 + i * 8, 5, 2, _bg(0)).rect(418, 62 + i * 8, 5, 1, _bg(4))
	# The bezel in three steps down to the glass.
	b.rect(119, 17, 296, 1, _bg(1)).rect(119, 17, 1, 188, _bg(1)).rect(119, 204, 296, 1, _bg(4)).rect(414, 17, 1, 188, _bg(4))
	b.rect(120, 18, 294, 1, _bg(3)).rect(120, 18, 1, 186, _bg(3))
	b.rect(122, 19, 290, 184, _bg(1)).rect(122, 19, 290, 3, _bg(0)).rect(122, 19, 3, 184, _bg(0))
	b.rect(125, 200, 287, 3, _bg(3)).rect(409, 22, 3, 181, _bg(3)).rect(125, 202, 287, 1, _bg(4)).rect(411, 22, 1, 181, _bg(4))
	b.rect(127, 22, 280, 176, ink)
	b.rect(128, 196, 278, 1, _c("ink", 2)).rect(405, 23, 1, 174, _c("ink", 2))
	# The chin: the badge, the colour bars, the grille, two dials, the LED, the power button.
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
	b.rect(350, 207, 9, 9, ink).rect(351, 208, 7, 7, _bg(0)).rect(352, 209, 5, 5, _c("lime", 2)).rect(352, 209, 5, 2, _c("lime", 3)).put(353, 210, _c("lime", 4))
	_box(b, 366, 205, 46, 12, _beige(), 3)
	for i in 4:
		b.rect(371 + i * 6, 208, 4, 6, _bg(1)).rect(371 + i * 6, 208, 4, 1, _bg(0))
	b.rect(402, 208, 6, 6, _bg(0)).rect(403, 209, 4, 4, _bg(2)).rect(404, 207, 2, 4, ink)
	# M118: the note on the bezel is drawn by TitleDesk over the monitor (note()), where it was: it can be clicked.


## M118: the sticky note on the monitor case's border, NOTE_SIZE, as it was drawn (three scribbled
## lines, a red dot), shaded as the case is (unlit face). `lit`: the pointer is on it (full paper, a
## white rim).
static func note(lit: bool) -> KitBuf:
	var b := _note_paper(lit)
	if lit:
		return b
	return b.mapped(func(c: Color, _x: int, _y: int) -> Color: return Color(c.r * 0.8, c.g * 0.8, c.b * 0.9, c.a))


static func _note_paper(lit: bool) -> KitBuf:
	var b := KitBuf.new(NOTE_SIZE.x, NOTE_SIZE.y)
	b.rect(0, 0, 23, 21, Color.WHITE if lit else KitArt.ink()).rect(1, 1, 21, 19, _c("gold", 3)).rect(1, 1, 21, 2, _c("gold", 4))
	b.rect(1, 17, 21, 3, _c("gold", 2)).rect(18, 16, 4, 4, _c("gold", 1))
	for i in 3:
		b.rect(4, 6 + i * 3, 14 - i * 3, 1, _c("gold", 0))
	b.rect(4, 15, 3, 3, _c("red", 2))
	return b


# --- layer 2: the desk things ------------------------------------------------------------------

static func _key(b: KitBuf, out: Array, id: String, x: int, y: int, w: int, top: Color) -> void:
	b.rect(x, y, w, 4, _bg(1)).rect(x, y, w, 3, top).rect(x, y + 2, w, 1, top.lerp(_bg(1), 0.35))
	out.append({"id": id, "x": x, "y": y, "w": w})


## The desk keyboard's keys (scene px): {id, x, y, w}. Ids: "row_col" (0-4; row 4 the bottom row),
## "space", "p_row_col" (the pad: arrows on p_3_1, p_4_0 .. p_4_2).
static func keys() -> Array:
	var out: Array = []
	_keyboard(KitBuf.new(1, 1), out)
	return out


static func _keyboard(b: KitBuf, out: Array) -> void:
	for r in 4:
		for k in 18:
			var kx: int = 166 + k * 9 + int([0, 2, 4, 1][r])
			if kx + 8 > 330:
				continue
			var top := _bg(4)
			if r == 0 and k == 0:
				top = _c("red", 3)
			elif r == 0 and k >= 14:
				top = _c("grey", 3)
			_key(b, out, "%d_%d" % [r, k], kx, 248 + r * 5, 8, top)
	for k in [0, 1, 2, 12, 13, 14, 15, 16, 17]:
		_key(b, out, "4_%d" % k, 166 + k * 9, 268, 8, _bg(4) if k < 15 else _c("grey", 3))
	_key(b, out, "space", 193, 268, 80, _bg(4))
	for r in 5:
		for cl in 3:
			_key(b, out, "p_%d_%d" % [r, cl], 338 + cl * 10, 248 + r * 5, 9, _bg(4) if cl < 2 else _c("grey", 3))


## The things on the desk (scene px): the box of saves, the keyboard and its cable, the mouse, a key
## card, the coaster, a floppy, a pencil, two bits, the desk bugs' shadows.
static func props() -> KitBuf:
	var ink := KitArt.ink()
	var b := KitBuf.new(FW, FH)
	# Polish (owner 2026-12-16: "we can see the black outlines"): the floppies sit 2 px deeper and the
	# box's top is a lit grey rim (was its ink line over a 2 px dark slot: a black band under them).
	for i in 4:
		var fr: Array = KitArt.ramp(["violet", "cyan", "red", "lime"][i])
		var fx := 428 + i * 11
		var fy := 206 - (4 if i == 1 else 0)
		b.rect(fx, fy, 12, 22, ink).rect(fx + 1, fy + 1, 10, 20, fr[2]).rect(fx + 1, fy + 1, 10, 1, fr[4]).rect(fx + 1, fy + 2, 1, 19, fr[3]).rect(fx + 3, fy + 2, 6, 5, _c("grey", 3)).rect(fx + 6, fy + 3, 2, 3, fr[0]).rect(fx + 2, fy + 9, 8, 8, _c("bone", 4))
		b.rect(fx + 3, fy + 11, 6, 1, _c("bone", 1)).rect(fx + 3, fy + 13, 4, 1, _c("bone", 1))
	_sh(b, 426, 244, 54, 3)
	_box(b, 424, 220, 56, 24, KitArt.ramp("grey"), 2)
	b.rect(425, 220, 54, 1, _c("grey", 4)).rect(425, 221, 54, 1, _c("grey", 3))
	b.rect(432, 226, 40, 13, ink).rect(433, 227, 38, 11, _c("bone", 4))
	KitArt.text(b, "SAVES", 433 + (38 - KitArt.text_width("SAVES")) / 2, 228, _c("ink", 2))
	# The keyboard's coiled cable, up to the monitor's foot.
	for i in 8:
		b.rect(178 + i * 3, 236 + (i % 2) * 2, 2, 4, ink)
		b.put(178 + i * 3, 236 + (i % 2) * 2, _c("grey", 2))
	b.rect(176, 239, 2, 5, ink).rect(202, 233, 2, 4, ink)
	# The keyboard: a case, two wells, capped keys.
	_sh(b, 162, 282, 210, 3)
	b.rect(160, 242, 214, 40, ink)
	b.rect(161, 243, 212, 33, _bg(2)).rect(161, 243, 212, 1, _bg(4)).rect(161, 244, 1, 32, _bg(3)).rect(372, 244, 1, 32, _bg(1))
	b.rect(161, 276, 212, 5, _bg(1)).rect(161, 276, 212, 1, _bg(0)).rect(161, 280, 212, 1, _bg(0))
	b.rect(165, 247, 166, 27, _bg(0)).rect(165, 247, 166, 1, ink).rect(337, 247, 31, 27, _bg(0)).rect(337, 247, 31, 1, ink)
	_keyboard(b, [])
	b.rect(340, 244, 3, 1, _c("lime", 3)).rect(346, 244, 3, 1, _c("red", 2)).rect(352, 244, 3, 1, _bg(1))
	# The mouse, seen from above, and its cord.
	for p: Vector2i in KitBuf.points(399, 248, 396, 238) + KitBuf.points(396, 238, 384, 233) + KitBuf.points(384, 233, 372, 240):
		b.rect(p.x, p.y, 2, 2, ink)
	_sh(b, 392, 276, 16, 3)
	b.rect(391, 248, 18, 28, ink).rect(390, 250, 20, 24, ink)
	b.rect(391, 250, 18, 24, _bg(3)).rect(392, 249, 16, 26, _bg(3)).rect(392, 249, 16, 11, _bg(4)).rect(399, 249, 2, 11, _bg(0)).rect(391, 260, 18, 1, _bg(0))
	b.rect(399, 252, 2, 4, _c("grey", 2)).rect(392, 272, 16, 3, _bg(1)).rect(408, 251, 1, 22, _bg(1)).rect(391, 251, 1, 8, Color.WHITE)
	b.blit(KitArt.sprite("keycard", 0), 414, 270)
	# The mug's coaster.
	_sh(b, 82, 272, 34, 3)
	# (the holder itself: coaster_front, drawn over the mug)
	# A loose floppy, flat.
	_sh(b, 446, 286, 24, 2)
	b.rect(444, 262, 26, 24, ink).rect(445, 263, 24, 22, _c("cyan", 2)).rect(445, 263, 24, 1, _c("cyan", 4)).rect(445, 264, 1, 21, _c("cyan", 3)).rect(468, 264, 1, 21, _c("cyan", 1))
	b.rect(450, 263, 12, 7, _c("grey", 3)).rect(457, 264, 3, 5, _c("cyan", 0)).rect(448, 273, 18, 11, _c("bone", 4))
	b.rect(450, 276, 14, 1, _c("bone", 1)).rect(450, 279, 10, 1, _c("bone", 1)).put(467, 264, _c("cyan", 0))
	# A pencil.
	_sh(b, 26, 284, 46, 2)
	b.rect(22, 279, 52, 5, ink).rect(23, 280, 8, 3, _c("magenta", 2)).rect(31, 280, 3, 3, _c("grey", 3)).rect(34, 280, 32, 3, _c("gold", 3)).rect(34, 280, 32, 1, _c("gold", 4))
	b.rect(66, 280, 5, 3, _c("bone", 3)).rect(71, 281, 2, 1, _c("grey", 0)).put(73, 279, KitBuf.CLEAR).put(73, 283, KitBuf.CLEAR)
	# Two bits and the bugs' shadows.
	b.blit(KitArt.sprite("bit", 0), 152, 272).blit(KitArt.sprite("bit", 2), 144, 284)
	_sh(b, BEETLE.x + 3, BEETLE.y + 15, 14, 2)
	_sh(b, SPY.x + 3, SPY.y + 18, 12, 2)
	return lit(b, 0, 0, true)


## Polish (owner 2026-12-16: "the cup holder is behind the cup"): the coaster's front wall, drawn
## over the mug's foot so the mug stands in its holder (frame px at COASTER_FRONT).
const COASTER_FRONT := Vector2i(80, 262)


static func coaster_front() -> KitBuf:
	# The coaster as it was drawn (M122.1: ink, two lit rows, a dark foot row, its top edge lit by the
	# screen), 2 px deeper, all of it in front: it hides the mug's last 6 px.
	var ink := KitArt.ink()
	var b := KitBuf.new(38, 9)
	b.rect(0, 0, 38, 9, ink).rect(1, 1, 36, 7, _c("bone", 2)).rect(1, 1, 36, 2, _c("bone", 3)).rect(1, 6, 36, 1, _c("bone", 1))
	return lit(b, COASTER_FRONT.x, COASTER_FRONT.y, true)


## The mug alone (MUG_SIZE), standing at MUG: seen a little from above, coffee in it.
static func mug() -> KitBuf:
	var ink := KitArt.ink()
	var b := KitBuf.new(MUG_SIZE.x, MUG_SIZE.y)
	b.rect(0, 0, 28, 30, ink).rect(1, 1, 26, 28, _c("red", 2)).rect(1, 1, 4, 28, _c("red", 4)).rect(5, 1, 3, 28, _c("red", 3)).rect(21, 1, 6, 28, _c("red", 1))
	b.rect(1, 1, 26, 6, _c("red", 0)).rect(1, 1, 26, 1, _c("red", 4)).rect(2, 2, 24, 4, wood(0)).rect(4, 3, 7, 1, wood(3)).rect(2, 6, 24, 1, _c("red", 3))
	b.rect(1, 27, 26, 2, _c("red", 1))
	b.rect(28, 8, 9, 16, ink).rect(28, 10, 7, 12, _c("red", 2)).rect(28, 13, 4, 6, KitBuf.CLEAR).rect(34, 11, 1, 10, _c("red", 1)).rect(28, 12, 5, 1, ink).rect(28, 19, 5, 1, ink).rect(32, 13, 1, 6, ink)
	var bug: Array[String] = ["#.#.#", ".###.", "#####", ".###.", "#.#.#"]
	for j in 5:
		for i in 5:
			if bug[j][i] == "#":
				b.rect(9 + i * 2, 12 + j * 2, 2, 2, _c("bone", 4))
	return lit(b, MUG.x, MUG.y, true)


## A desk bug's frame (beetle at BEETLE, spy at SPY), lit as one, its top edge rimmed.
static func desk_bug(spr: String, f: int, flip: bool) -> KitBuf:
	var at := BEETLE if spr == "beetle" else SPY
	return lit(KitArt.sprite(spr, f, false, flip), at.x, at.y, true, true)


# --- the screen --------------------------------------------------------------------------------

## The menu over the veil (see-through elsewhere): the logo, the build line, the rows (`sel`
## gold-framed, an arrow each side), the foot line.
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


## The glass over the picture (SW x SH, see-through elsewhere): cut corners, a stepped corner
## vignette, two hard light bars, a lit rim, a hot spot.
static func glass() -> KitBuf:
	var ink := KitArt.ink()
	var b := KitBuf.new(SW, SH)
	for c: Array in [[0, 0, 1, 1], [SW - 1, 0, -1, 1], [0, SH - 1, 1, -1], [SW - 1, SH - 1, -1, -1]]:
		for step in 2:
			var n := 22 - step * 8
			for i in n:
				var len := n - i
				b.tint(c[0] if c[2] > 0 else c[0] - len + 1, c[1] + i * c[3], len, 1, KitArt.alpha(ink, 0.2))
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
