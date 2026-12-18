class_name KitRaster
extends RefCounted
## M110a (v21 stages_design.md 3, the stages mockup's scenes 1-4): stage 4's art, THE RASTER (shown
## as STAGE 5). Its room: the board's room with its floor in the hot wine ramp, every other row
## darker (scanlines), subpixel triads and hot patches; its walls in aluminium (heat-sink fins on
## the north face, fin ticks and an orange heat line on the lips), fan grilles on the cap; its
## blocks finned aluminium; its props heat-sink blocks and fans. Its enemies (frames 0 and 1 move,
## 2 is the tell): OVERHEAT's chip under a heat sink, the Z-FIGHTER's two overlapping squares, the
## TEAR's slab cut in two, the DEAD PIXEL's stuck subpixel block, the SHADER's gradient ball and
## brush; the triangle fragment (the stage's shot shape); the see-through copy (the Z-FIGHTER's
## other spot), the painted bubble; V-SYNC TEAR's mark (minimap cell, door plate).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
const FRAMES := {"overheat": 3, "zfighter": 3, "tear": 3, "deadpx": 3, "shader": 3, "frag": 2,
	"throttler": 3, "vsync": 3, "vsync_off": 1,   # M110b: the elite, the boss, its screen off
	"raytracer": 3}   # M158a: the sniper turret (mockup v58)
const NO_OUTLINE := ["frag"]

static var _tiles := {}


static func draw(name: String, f: int) -> KitBuf:
	match name:
		"overheat":
			return overheat(f)
		"zfighter":
			return zfighter(f)
		"tear":
			return tear(f)
		"deadpx":
			return deadpx(f)
		"shader":
			return shader(f)
		"frag":
			return frag(f)
		"throttler":
			return throttler(f)
		"vsync":
			return vsync(f)
		"vsync_off":
			return vsync(0, true)
		"raytracer":
			return raytracer(f)
	return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)


# --- the enemies ----------------------------------------------------------------------------------

## M158a RAYTRACER (mockup v58): a lens on a tripod. A grey housing, a magenta lens with a pale
## pupil; its tell (the LOCK) turns the lens red with a white core. Frame 1 shifts the glint.
static func raytracer(f: int) -> KitBuf:
	var fin := KitArt.ramp("fin")
	var m := KitArt.ramp("magenta")
	var rd := KitArt.ramp("red")
	var b := KitBuf.new(20, 22)
	var tell := f == 2
	for i in 7:
		b.put(10 - i, 14 + i, fin[1]).put(10 + i, 14 + i, fin[1])
	b.rect(10, 14, 1, 7, fin[2])
	b.rect(8, 12, 5, 3, fin[2]).rect(8, 12, 5, 1, fin[3])
	b.ball(10, 7, 6.5, 6.0, fin)
	b.disc(10, 7, 4.2, m[1])
	b.disc(10, 7, 3.2, rd[2] if tell else m[2])
	b.disc(10, 7, 1.6, KitArt.WHITE if tell else m[3])
	b.put(8 + f % 2, 5, KitArt.WHITE if not tell else rd[4])
	b.rect(3, 6, 1, 3, fin[4]).rect(16, 6, 1, 3, fin[1])
	return b


## Two white eyes, `gap` apart, `s` px a side; the pupils look inward, red on the tell.
static func _eyes(b: KitBuf, x: int, y: int, tell: bool, gap := 4, s := 2) -> void:
	for n in 2:
		var ex := x + n * gap
		b.rect(ex, y, s, s, KitArt.WHITE)
		b.put(ex + (0 if n == 1 else s - 1), y + s - 1, KitArt.c("red", 2) if tell else KitArt.ink())


static func _mouth(b: KitBuf, x: int, y: int, w: int) -> void:
	b.rect(x, y, w, 2, KitArt.ink())
	for i in range(0, w, 2):
		b.put(x + i, y, KitArt.WHITE)
	b.put(x + 1, y + 1, KitArt.c("red", 2))


## OVERHEAT (orange: it touches): a walking chip under a heat sink; the fins glow white on the tell.
static func overheat(f: int) -> KitBuf:
	var o := KitArt.ramp("orange")
	var gr := KitArt.ramp("grey")
	var b := KitBuf.new(20, 21)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	for i in 6:
		var h := 7 if tell else 5
		var x := 3 + i * 2 + (2 if i > 2 else 0)
		b.rect(x, 7 - h, 1, h, (KitArt.WHITE if i % 2 == 1 else o[4]) if tell else gr[3])
		if not tell:
			b.put(x, 7 - h, gr[4])
	b.rect(2, 7, 16, 10, o[2]).rect(2, 7, 16, 1, o[4]).rect(2, 8, 1, 9, o[3]).rect(17, 8, 1, 9, o[1]).rect(2, 16, 16, 1, o[1])
	b.rect(3, 14, 3, 1, KitArt.WHITE if tell else o[4]).rect(14, 14, 3, 1, KitArt.WHITE if tell else o[4])
	_eyes(b, 6, 9, tell, 5, 3 if tell else 2)
	if tell:
		_mouth(b, 8, 13, 4)
	else:
		b.rect(8, 13, 4, 1, KitArt.ink())
	var legs := [4, 8, 11, 15]
	for n in legs.size():
		b.rect(legs[n], 17, 1, 2 + ((n + k) % 2), o[0])
	if tell:
		b.put(1, 3, o[4]).put(18, 1, o[4]).put(10, 0, KitArt.WHITE)
	return b


## Z-FIGHTER (lime: it lunges): two overlapping squares fighting for the same pixels.
static func zfighter(f: int) -> KitBuf:
	var l := KitArt.ramp("lime")
	var b := KitBuf.new(18, 18)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	var s := 1 if tell else 0
	b.rect(1 + k * 2, 1, 11, 11, l[1]).rect(1 + k * 2, 1, 11, 1, l[2])
	var fx := 5 - k * 2 - s
	var fy := 5 - s
	var fw := 11 + s * 2
	b.rect(fx, fy, fw, fw, l[2]).rect(fx, fy, fw, 1, l[4]).rect(fx, fy, 1, fw, l[3]).rect(fx + fw - 1, fy + 1, 1, fw - 1, l[1]).rect(fx, fy + fw - 1, fw, 1, l[1])
	# The fought-over corner flickers.
	for y in 6:
		for x in 6:
			if (x + y + f) % 2 == 0:
				b.put(5 + x, 5 + y, l[1] if f == 1 else l[3])
	_eyes(b, fx + 3, fy + 5, tell, 4, 3 if tell else 2)
	if tell:
		_mouth(b, fx + 4, fy + 9, 4)
	return b


## TEAR (violet: it shoots): a slab cut in two; the halves slide apart on the tell.
static func tear(f: int) -> KitBuf:
	var v := KitArt.ramp("violet")
	var b := KitBuf.new(28, 14)
	var tell := f == 2
	var off := 4 if tell else (1 if f == 1 else 2)
	var tx := 4 - off + 2
	var bx := 4 + off - 2
	b.rect(tx, 1, 20, 6, v[2]).rect(tx, 1, 20, 1, v[4]).rect(tx, 6, 20, 1, KitArt.WHITE if tell else v[1])
	b.rect(bx, 7, 20, 6, v[2]).rect(bx, 7, 20, 1, KitArt.WHITE if tell else v[3]).rect(bx, 12, 20, 1, v[1])
	for x in range(0, 20, 3):
		b.put(tx + x, 6, KitArt.WHITE if tell else v[0]).put(bx + x + 1, 7, KitArt.WHITE if tell else v[0])
	_eyes(b, 10 - off + 2, 2, tell, 6, 3)
	b.rect(12 + off - 2, 9, 5, 2, KitArt.ink())
	if tell:
		b.put(13 + off - 2, 9, KitArt.WHITE).put(15 + off - 2, 9, KitArt.WHITE).put(14 + off - 2, 10, KitArt.c("red", 2))
	return b


## DEAD PIXEL (cyan: it shoots): a stuck subpixel block; it never moves.
static func deadpx(f: int) -> KitBuf:
	var c := KitArt.ramp("cyan")
	var b := KitBuf.new(10, 10)
	var tell := f == 2
	b.rect(0, 0, 10, 10, c[2]).rect(0, 0, 3, 10, c[1]).rect(3, 0, 4, 10, KitArt.WHITE if tell else c[3]).rect(0, 0, 10, 1, c[4]).rect(0, 9, 10, 1, c[0])
	b.rect(7, 7, 3, 3, KitArt.c("ink", 3))
	b.rect(3, 3, 3, 3, KitArt.WHITE).put(4 + (1 if f == 1 else 0), 4, KitArt.c("red", 2) if tell else KitArt.ink())
	return b


## SHADER (magenta: it corrupts): a gradient ball with a brush arm; it paints a shield on a friend.
static func shader(f: int) -> KitBuf:
	var m := KitArt.ramp("magenta")
	var bn := KitArt.ramp("bone")
	var b := KitBuf.new(20, 21)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	var r := 7.4 if tell else 6.6
	b.ball(9, 13, r, r, m)
	for y in range(7, 20):
		for x in range(2, 16):
			if b.filled(x, y) and ((x >> 1) + (y >> 1)) % 2 == 0 and x + y > 22:
				b.put(x, y, m[1])
	_eyes(b, 5, 11, tell, 5, 3 if tell else 2)
	if tell:
		_mouth(b, 7, 16, 4)
	var by := 0 if tell else 3 + k
	b.line(14, 9, 17, by + 4, bn[2])
	b.rect(15, by, 4, 4, bn[4]).rect(15, by, 4, 2, KitArt.WHITE if tell else m[4])
	b.put(16, maxi(0, by - 1), KitArt.WHITE if tell else m[3])
	b.put(5 + k, 20, m[1]).put(12 - k, 20, m[1])
	return b


## The S4 kinds' triangle fragment (7 x 7, its own ink rim): a red core, white on its second frame.
static func frag(f: int) -> KitBuf:
	var r := KitArt.ramp("red")
	return KitBuf.new(7, 7).grid(["...k...", "..kqk..", "..kqk..", ".kqrqk.", ".kqwqk.", "kqrrrqk", "kkkkkkk"],
		{"k": KitArt.ink(), "q": r[3], "r": r[2], "w": KitArt.WHITE if f == 1 else r[4]})


## A see-through copy of a sprite (the Z-FIGHTER's other spot): every other row dropped.
static func holo(b: KitBuf, a := 0.85) -> KitBuf:
	return b.mapped(func(c: Color, _x: int, y: int) -> Color:
		return KitBuf.CLEAR if y % 2 == 1 else KitArt.alpha(c, c.a * a))


## The SHADER's painted bubble round an enemy: a magenta and white checker ring, `r` art px
## (`k`: the checker's step).
static func bubble(r: int, k: int) -> KitBuf:
	var ry := roundi(r * 0.9)
	var b := KitBuf.new(r * 2 + 4, ry * 2 + 4)
	var m := KitArt.c("magenta", 3)
	var n := maxi(16, r * 4)
	for i in n:
		var a := TAU * i / n
		b.rect(roundi(r + 1 + cos(a) * r), roundi(ry + 1 + sin(a) * ry), 2, 2, m if (i / 2 + k) % 4 < 2 else KitArt.WHITE)
	return b


# --- M110b: the elite and the boss ----------------------------------------------------------------

## The boss key card as an elite carries it (12 x 7).
static func _keycard(b: KitBuf, x: int, y: int) -> void:
	var g := KitArt.ramp("gold")
	b.grid([".5555555555.", "544444444443", "5k4wwww4sss3", "54444444srs3", "54wwww44sss3", "544444444443", ".3333333333."],
		{"5": g[4], "4": g[3], "3": g[2], "k": KitArt.ink(), "w": KitArt.WHITE, "s": KitArt.c("mint", 2), "r": KitArt.c("mint", 4)}, x, y)


## THE THROTTLER (stage 4's elite, 40 x 42): a grey cooler shroud round a hot orange core, four
## blades that turn by frame, the key card hung under it. Frame 2 (the tell): the well glows, the
## blades go white-edged, the eyes red.
static func throttler(f: int) -> KitBuf:
	var gy := KitArt.ramp("grey")
	var o := KitArt.ramp("orange")
	var b := KitBuf.new(40, 42)
	var tell := f == 2
	var a0 := f * PI / 6.0
	b.rect(2, 1, 36, 34, gy[2]).rect(1, 2, 38, 32, gy[2]).rect(2, 1, 36, 1, gy[4]).rect(1, 2, 1, 32, gy[3]).rect(38, 2, 1, 32, gy[1]).rect(2, 34, 36, 1, gy[1])
	for q: Array in [[3, 3], [35, 3], [3, 31], [35, 31]]:
		b.rect(q[0], q[1], 2, 2, KitArt.ink()).put(q[0], q[1], gy[4])
	b.disc(20, 18, 15, KitArt.ink()).disc(20, 18, 14, o[1] if tell else KitArt.c("ink", 2))
	for i in 4:
		var a := a0 + i * PI / 2.0
		var w := -0.38
		while w <= 0.38:
			b.line(20, 18, 20 + cos(a + w) * 13.0, 18 + sin(a + w) * 13.0, o[3] if tell else o[2])
			w += 0.06
		b.line(20, 18, 20 + cos(a - 0.38) * 13.0, 18 + sin(a - 0.38) * 13.0, KitArt.WHITE if tell else o[4])
	b.disc(20, 18, 6.2, KitArt.ink())
	b.ball(20, 18, 5.4, 5.4, [o[2], o[3], o[4], KitArt.WHITE, KitArt.WHITE] if tell else o)
	b.rect(16, 16, 3, 2, KitArt.WHITE).rect(21, 16, 3, 2, KitArt.WHITE)
	b.put(18, 17, KitArt.c("red", 2) if tell else KitArt.ink()).put(21, 17, KitArt.c("red", 2) if tell else KitArt.ink())
	b.rect(18, 20, 4, 1, KitArt.ink())
	var legs := [5, 12, 26, 33]
	for n in legs.size():
		b.rect(legs[n], 35, 2, 3 + ((n + f) % 2), KitArt.c("ink", 3))
	_keycard(b, 14, 33)
	return b


## VSYNC.SYS (stage 4's boss, 78 x 62): a display head, fins on its back, a beam gun under it; a
## violet screen with scanlines and a scan bar that steps by frame, an angry face. Frame 2 (the
## tell): the screen lights, the pupils go red, the mouth opens, the gun's mouth goes white.
## `off`: the screen dark, the eyes shut (the frame a last boss ejects).
static func vsync(f: int, off := false) -> KitBuf:
	var gy := KitArt.ramp("grey")
	var v := KitArt.ramp("violet")
	var b := KitBuf.new(78, 62)
	var tell := f == 2 and not off
	# The yoke and the gun.
	b.rect(30, 46, 18, 6, gy[1]).rect(33, 52, 12, 5, gy[2]).rect(33, 52, 12, 1, gy[4]).rect(36, 57, 6, 4, KitArt.ink())
	var mouth: Color = KitArt.c("ink", 3) if off else (KitArt.WHITE if tell else v[3])
	b.rect(37, 57, 4, 3, mouth).put(38, 60, mouth if off or tell else v[4]).put(39, 60, mouth if off or tell else v[4])
	# Fins on the back.
	for i in 9:
		b.rect(8 + i * 7, 0, 3, 5, gy[1]).rect(8 + i * 7, 0, 1, 5, gy[3])
	# The bezel.
	b.rect(2, 4, 74, 43, gy[2]).rect(1, 5, 76, 41, gy[2]).rect(2, 4, 74, 2, gy[4]).rect(1, 5, 2, 41, gy[3]).rect(75, 5, 2, 41, gy[1]).rect(2, 45, 74, 2, gy[1])
	b.rect(6, 8, 66, 34, KitArt.ink())
	if off:
		b.rect(7, 9, 64, 32, KitArt.c("ink", 1))
		for j in range(9, 41, 2):
			b.rect(7, j, 64, 1, KitArt.c("ink", 2))
		# Shut eyes, a flat mouth, one dot of light left in the middle.
		b.rect(19, 21, 10, 1, gy[1]).rect(49, 21, 10, 1, gy[1]).rect(30, 33, 18, 1, gy[1])
		b.rect(38, 25, 2, 1, v[3])
		b.put(70, 43, KitArt.c("ink", 3)).put(67, 43, KitArt.c("ink", 3)).rect(5, 43, 8, 1, gy[0])
		return b
	b.rect(7, 9, 64, 32, v[2] if tell else v[0])
	for j in range(9, 41, 2):
		b.rect(7, j, 64, 1, v[3] if tell else v[1])
	b.rect(7, 12 + f * 9, 64, 2, KitArt.WHITE if tell else v[3])   # the scan bar
	# The face.
	b.rect(18, 16, 12, 10, KitArt.ink()).rect(48, 16, 12, 10, KitArt.ink()).rect(19, 17, 10, 8, KitArt.WHITE).rect(49, 17, 10, 8, KitArt.WHITE)
	var look := 1 if f == 1 else 0
	var pupil: Color = KitArt.c("red", 2) if tell else v[2]
	b.rect(24 + look, 20, 4, 4, pupil).rect(50 + look, 20, 4, 4, pupil)
	b.line(16, 13, 30, 16, KitArt.ink()).line(61, 13, 47, 16, KitArt.ink()).line(16, 14, 30, 17, KitArt.ink()).line(61, 14, 47, 17, KitArt.ink())
	if tell:
		b.rect(28, 30, 22, 7, KitArt.ink())
		for i in 11:
			b.put(29 + i * 2, 30, KitArt.WHITE).put(30 + i * 2, 36, KitArt.WHITE)
		b.rect(30, 32, 18, 3, KitArt.c("red", 1))
	else:
		b.rect(30, 32, 18, 3, KitArt.ink())
		for i in 9:
			b.put(31 + i * 2, 32, KitArt.WHITE)
	b.put(70, 43, KitArt.c("lime", 3)).put(67, 43, KitArt.c("orange", 3)).rect(5, 43, 8, 1, gy[0])
	return b


## The BACK copy's fragment (7 x 7): the triangle's outline alone, in bone: a picture of a shot.
static func frag_outline(f: int) -> KitBuf:
	var c := KitArt.c("bone", 4 if f == 1 else 3)
	return KitBuf.new(7, 7).grid(["...k...", "..k.k..", "..k.k..", ".k...k.", ".k...k.", "k.....k", "kkkkkkk"], {"k": c})


## A small name plate: `style` 0 bone on ink, 1 dim (the BACK copy's), 2 the tell's red.
static func plate(s: String, style := 0) -> KitBuf:
	var r: Array = KitArt.ramp("ink") if style == 1 else (KitArt.ramp("red") if style == 2 else KitArt.ramp("bone"))
	var t := KitArt.text_buf(s, r[4])
	var b := KitBuf.new(t.w + 12, 13)
	b.rect(0, 0, b.w, 13, KitArt.ink()).rect(1, 1, b.w - 2, 11, KitArt.c("ink", 0 if style == 1 else 1)).rect(1, 1, b.w - 2, 1, r[2])
	b.blit(t, 6, 3)
	return b


## DOUBLE BUFFER's SWAP meter: the word and 4 ticks, `beat` of them lit; `hot`: the next one is
## about to light (white).
static func swap_meter(beat: int, hot: bool) -> KitBuf:
	var t := KitArt.text_buf("SWAP", KitArt.c("bone", 3))
	var b := KitBuf.new(t.w + 46, 14)
	b.rect(0, 0, b.w, 14, KitArt.ink())
	b.blit(t, 4, 3)
	for i in 4:
		var c := KitArt.c("red", 3) if i < beat else (KitArt.WHITE if hot and i == beat else KitArt.c("ink", 3))
		b.rect(t.w + 8 + i * 9, 3, 7, 8, c)
	return b


## A floor fan alone (16 x 16), for the marks over the baked floor: `on` turns (`k`: its step),
## off it stands still, its blades grey.
static func fan(k: int, on: bool) -> KitBuf:
	var b := KitBuf.new(16, 16)
	floor_fan(b, 0, 0, k)
	if not on:
		var cy := KitArt.c("cyan", 3)
		var grey := KitArt.c("grey", 2)
		b = b.mapped(func(c: Color, _x: int, _y: int) -> Color:
			return grey if c.is_equal_approx(cy) or c.is_equal_approx(KitArt.WHITE) else c)
	return b


## Where the elite room's 4 floor fans stand (tiles), for a room of `cols` x `rows`: off the
## walls, clear of the doors' lanes, of the minimap's corner and of the mascot's.
static func fan_tiles(cols: int, rows: int) -> Array[Vector2i]:
	return [Vector2i(7, 6), Vector2i(cols - 8, 6), Vector2i(7, rows - 5), Vector2i(cols - 8, rows - 5)]


# --- V-SYNC TEAR's mark -----------------------------------------------------------------------------

## A picture torn in two, the halves slid apart, in the tell's red (`w` x `h`): for the minimap
## cell, Anticipation's door plate and the Path card.
static func tear_mark(w: int, h: int) -> KitBuf:
	var b := KitBuf.new(w, h)
	var r := KitArt.ramp("red")
	var half := h / 2
	var slide := maxi(2, w / 4)
	b.rect(slide, 0, w - slide, half - 1, KitArt.ink()).rect(slide + 1, 1, w - slide - 2, maxi(1, half - 3), r[3])
	b.rect(0, half + 1, w - slide, h - half - 1, KitArt.ink()).rect(1, half + 2, w - slide - 2, maxi(1, h - half - 3), r[3])
	for x in range(0, w, 2):
		b.put(x, half - 1 if half - 1 >= 0 else 0, r[4]).put(x + 1, half, r[2])
	return b


## The mark on Anticipation's door plate, over its danger bars (16 x 14 on the plate's blue).
static func tear_plate() -> KitBuf:
	return plate_blank().blit(tear_mark(14, 13), 1, 0)


## The door plate's blue under a map event's mark (16 x 14).
static func plate_blank() -> KitBuf:
	return KitBuf.new(16, 14).rect(0, 0, 16, 14, Color.html("#0b2244"))


## A map event's mark by its name (StageRoom.event), `w` x `h`.
static func event_mark(event: String, w: int, h: int) -> KitBuf:
	match event:
		"tear":
			return tear_mark(w, h)
		"lag":
			return KitNetwork.lag_mark(w, h)   # M111a: stage 5's LAG
		"revert":
			return KitSource.revert_mark(w, h)   # M112a: stage 6's REVERT
	return KitKernel.grav_mark(w, h)


static func event_plate(event: String) -> KitBuf:
	match event:
		"tear":
			return tear_plate()
		"lag":
			return plate_blank().blit(KitNetwork.lag_mark(13, 13), 1, 0)   # M111a: LAG's mark, as the tear's
		"revert":
			return plate_blank().blit(KitSource.revert_mark(13, 12), 1, 1)   # M112a: REVERT's mark, as the tear's
	return KitKernel.grav_plate()


# --- the room ---------------------------------------------------------------------------------------

## A colour of the board's kit as the raster wears it: the floor ramp in wine, the brick ramp in
## aluminium (`face`: the darker steps of a north face), the gold ramp in orange.
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("raster", i)
		"brick":
			return KitArt.c("fin", i) if face else (KitArt.WHITE if i == 4 else KitArt.c("fin", i + 1))
		"gold":
			return KitArt.c("orange", i)
	return c


## A board tile in the raster's colours (kept). A floor tile also carries the scanlines: every
## other row darker.
static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var is_floor := name.begins_with("floor_")
	var dark := KitArt.alpha(KitArt.c("raster", 0), 0.35)
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, y: int) -> Color:
		var o := _worn(c, face)
		return o.blend(dark) if is_floor and y % 2 == 0 else o)
	_tiles[name] = b
	return b


## An interior block: finned aluminium on top, a fin face with the orange heat line.
static func block(tw: int, thh: int) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var th := h - T
	var a := KitArt.ramp("fin")
	var o := KitArt.ramp("orange")
	var b := KitBuf.new(w, h)
	b.rect(0, 0, w, th, KitArt.ink()).rect(1, 1, w - 2, th - 1, a[2])
	b.rect(1, 1, w - 2, 1, a[4]).rect(1, 1, 1, th - 1, a[3]).rect(w - 2, 2, 1, th - 2, a[1]).rect(2, th - 1, w - 3, 1, a[1])
	# The top's fins: dark slots with a light edge.
	for y in range(4, th - 3, 3):
		b.rect(4, y, w - 8, 1, a[0]).rect(4, y + 1, w - 8, 1, a[3])
	b.rect(0, th, w, T, KitArt.ink())
	for x in range(1, w - 1):
		var m := x % 4
		b.put(x, th, KitArt.WHITE)
		b.rect(x, th + 1, 1, 12, a[4] if m == 0 else (a[3] if m == 1 else (a[1] if m == 2 else a[0])))
		b.rect(x, th + 13, 1, 2, o[2] if m < 2 else o[0])
	return b


## A whole room in THE RASTER, the same layout as KitArt.room.
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var a := KitArt.ramp("fin")
	var o := KitArt.ramp("orange")
	var f := KitArt.ramp("raster")
	var i0 := KitArt.ink()
	var x1 := (cols - 1) * T
	var y1 := (rows - 1) * T
	var w := cols * T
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
	var s_span := Vector2i(mc * T - 6, mc * T + 38) if "s" in doors else Vector2i(-1, -1)
	var w_span := Vector2i(mr * T - 6, mr * T + 38) if "w" in doors else Vector2i(-1, -1)
	var e_span := Vector2i(mr * T - 6, mr * T + 38) if "e" in doors else Vector2i(-1, -1)
	# The floor's own marks: subpixel triads, hot patches, a bright scanline, a dead dot.
	var triad: Array[Color] = [KitArt.c("magenta", 1), KitArt.c("mint", 1), KitArt.c("cyan", 1)]
	var hot := KitArt.alpha(o[0], 0.5)
	for r in range(2, rows - 1):
		for cl in range(1, cols - 1):
			var px := cl * T
			var py := r * T
			match mark(cl, r, salt):
				0:
					for n in 3:
						b.rect(px + 4 + n * 3, py + 4, 2, 8, triad[n]).rect(px + 4 + n * 3, py + 4, 2, 1, f[4])
				1:
					b.tint(px + 1, py + 1, 14, 14, hot).rect(px + 6, py + 7, 4, 1, o[1])
				2:
					b.rect(px + 3, py + 3, 10, 1, f[4]).rect(px + 3, py + 12, 10, 1, f[0])
				3:
					b.rect(px + 7, py + 7, 2, 2, i0).put(px + 7, py + 7, f[4])
	# The north face: vertical fins, white tips, the orange heat line under them.
	for x in range(T, x1):
		if x > n_span.x and x < n_span.y:
			continue
		var m := x % 4
		b.put(x, T, KitArt.WHITE)
		b.rect(x, T + 1, 1, 13, a[4] if m == 0 else (a[3] if m == 1 else (a[1] if m == 2 else a[0])))
		b.rect(x, T + 14, 1, 2, o[2] if m < 2 else o[0])
	# Fan grilles on the cap (clear of the HUD's corners in a wide room).
	for x in range(26, x1 - 10, 64):
		if x + 14 > n_span.x and x < n_span.y:
			continue
		if cols > 20 and (x < 230 or x > w - 110):
			continue
		grille(b, x, 2)
	# The lips: fin ticks, an orange heat line.
	for y in range(2 * T, y1, 3):
		if not (y > w_span.x and y < w_span.y):
			b.rect(3, y, 8, 1, a[1]).rect(14, y, 1, 2, o[1])
		if not (y > e_span.x and y < e_span.y):
			b.rect(x1 + 5, y, 8, 1, a[1]).rect(x1 + 1, y, 1, 2, o[1])
	for x in range(T, x1, 3):
		if not (x > s_span.x and x < s_span.y):
			b.rect(x, y1 + 5, 1, 8, a[1]).rect(x, y1 + 1, 2, 1, o[1])
	# Contact shadows, as the board's.
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, (cols - 2) * T, 4, sh).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, sh)
	b.tint(x1 - 1, 2 * T + 4, 1, (rows - 3) * T - 5, sh).tint(T + 4, y1 - 1, (cols - 2) * T - 4, 1, sh)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		var bw: int = q[2] * T
		var bh: int = q[3] * T
		for i in 4:
			b.tint(bx + bw + i, by + i + 1, 1, bh - i - 1, sh).tint(bx + i + 1, by + bh + i, bw + 3 - i, 1, sh)
		b.blit(block(q[2], q[3]), bx, by)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, i0).rect(mc * T + 32, T, 1, T, i0)
	if "s" in doors:
		for cx: int in [mc * T - 4, mc * T + 32]:
			b.rect(cx, y1, 4, 6, i0).rect(cx + 1, y1 + 1, 1, 4, a[4]).rect(cx + 2, y1 + 1, 1, 4, a[2])
	for side: String in ["w", "e"]:
		if side in doors:
			var lx := 10 if side == "w" else x1
			for cy: int in [mr * T - 4, mr * T + 32]:
				b.rect(lx, cy, 6, 4, i0).rect(lx + 1, cy + 1, 4, 1, a[4]).rect(lx + 1, cy + 2, 4, 1, a[2])
	return b


## The floor's own mark on tile (cl, r): 0 a subpixel triad, 1 a hot patch, 2 a bright scanline, 3 a
## dead dot, else none. M124.4: RoomLight lights the triads and the hot patches.
static func mark(cl: int, r: int, salt: int) -> int:
	return KitArt.hash3(cl + salt * 131, r, 55) % 31


## The tiles (column, row) whose mark is `kind` (see mark()).
static func marks(cols: int, rows: int, salt: int, kind: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in range(2, rows - 1):
		for cl in range(1, cols - 1):
			if mark(cl, r, salt) == kind:
				out.append(Vector2i(cl, r))
	return out


## A fan grille on the wall cap (14 x 12).
static func grille(b: KitBuf, x: int, y: int) -> void:
	var a := KitArt.ramp("fin")
	b.rect(x, y, 14, 12, KitArt.ink()).rect(x + 1, y + 1, 12, 10, a[0])
	for j in range(2, 10, 2):
		b.rect(x + 2, y + j, 10, 1, a[2])
	b.rect(x + 6, y + 4, 2, 4, KitArt.c("orange", 2))


## Dresses a baked raster room in place: a flat floor fan in the corner no prop cluster uses (the
## fight rooms and the start), and the stage's floor props (StageRoom.props: they block the way)
## as heat-sink blocks and standing fans. No red in props. Returns no racks.
static func dress(g: KitBuf, cols: int, rows: int, props: Array, _salt: int, kind: String) -> Array[int]:
	if kind == "normal" or kind == "start" or kind == "cache":
		floor_fan(g, (cols - 2) * T - 2, 2 * T + 3, 0)
	elif kind == "elite":
		# M110b: THE THROTTLER's 4 floor fans (they stay once it is down).
		for t in fan_tiles(cols, rows):
			floor_fan(g, t.x * T, t.y * T, 0)
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## A flat floor fan, 16 x 16 (`k`: its blades' step).
static func floor_fan(g: KitBuf, x: int, y: int, k: int) -> void:
	var a := KitArt.ramp("fin")
	g.rect(x, y, 16, 16, KitArt.ink()).rect(x + 1, y + 1, 14, 14, a[1]).rect(x + 1, y + 1, 14, 1, a[3])
	g.disc(x + 8, y + 8, 6, KitArt.ink())
	var a0 := (k % 4) * PI / 8.0
	for i in 4:
		var aa := a0 + i * PI / 2.0
		g.line(x + 8, y + 8, x + 8 + roundi(cos(aa) * 5.0), y + 8 + roundi(sin(aa) * 5.0), KitArt.c("cyan", 3))
	g.rect(x + 7, y + 7, 2, 2, KitArt.WHITE)


## A raster floor prop by the stage's kind, in the same footprint as stage 1's: a crate is a
## heat-sink block (its fins up, an orange heat line at its foot), a canister a small standing fan.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var a := KitArt.ramp("fin")
	if kind.begins_with("crate"):
		g.tint(x + 2, y + 15, 17, 3, KitArt.SHADE)
		g.rect(x, y + 4, 17, 13, KitArt.ink()).rect(x + 1, y + 12, 15, 4, a[1])
		for i in 5:
			g.rect(x + 1 + i * 3, y, 3, 13, KitArt.ink()).rect(x + 2 + i * 3, y + 1, 1, 11, a[3]).put(x + 2 + i * 3, y + 1, KitArt.WHITE)
		g.rect(x + 1, y + 15, 15, 1, KitArt.c("orange", 3 if kind == "crate_cyan" else 2))
		return
	# A standing fan: an aluminium frame, a dark round grille, cyan blades.
	g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
	g.rect(x, y + 1, 10, 14, KitArt.ink()).rect(x + 1, y + 2, 8, 12, a[2]).rect(x + 1, y + 2, 8, 1, a[4]).rect(x + 1, y + 13, 8, 1, a[1])
	g.rect(x + 2, y + 4, 6, 6, KitArt.ink())
	var c := KitArt.c("cyan", 2 if kind == "can_orange" else 3)
	g.put(x + 3, y + 5, c).put(x + 6, y + 5, c).put(x + 3, y + 8, c).put(x + 6, y + 8, c).rect(x + 4, y + 6, 2, 2, KitArt.WHITE)
	g.rect(x + 3, y + 11, 4, 1, a[0])
