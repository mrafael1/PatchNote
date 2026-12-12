class_name KitKernel
extends RefCounted
## M81a (v15 stages_design.md 4.1 and 4.3, the stages mockup's scenes 6-8): stage 3's art, THE
## KERNEL. Its enemies (frames 0 and 1 move, 2 is the tell): the rootkit's bump of lifted tiles and
## its spiked root-bulb, the stack's tower of data blocks (1-4 blocks, leaning), the jammer's tripod
## antenna, the well's sphere and tilted ring; the diamond shard (the stage's shot shape), the hacked
## mimic's fake bit and tag badge; the kernel room's dressing (privilege rings, corruption that
## grows with depth, breakpoint pylons, stack-frame slabs, dead-process tombstones, broken HUD
## shards); the GRAVITY BUG's red down-arrow on a striped wall line (minimap cell, door plate).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const FRAMES := {
	"rootkit": 3, "rootkit_bump": 3, "stack1": 3, "stack2": 3, "stack3": 3, "stack4": 3, "stack_lean": 3,
	"jammer": 3, "gwell": 3, "shard": 2, "keylogger": 3,
}
const NO_OUTLINE := ["rootkit_bump"]


static func draw(name: String, f: int) -> KitBuf:
	match name:
		"rootkit":
			return rootkit(f)
		"rootkit_bump":
			return bump(f)
		"stack1", "stack2", "stack3", "stack4":
			return stack(int(name.substr(5)), f, false)
		"stack_lean":
			return stack(4, f, true)
		"jammer":
			return jammer(f)
		"gwell":
			return well(f)
		"shard":
			return shard(f)
		"keylogger":
			return keylogger(f)
	return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)


## M81b KEYLOGGER: a 34 x 34 keyboard beetle in grey and bone, a back of cyan keycaps where one key
## flips A / D (frames 0 / 1), six bent legs, and the boss key card stuck on its back. Frame 2 (the
## tell): it swells 1 px, its eyes go white with red pupils.
static func keylogger(f: int) -> KitBuf:
	var tell := f == 2
	var s := 1 if tell else 0
	var b := KitBuf.new(38, 36)
	var g := KitArt.ramp("grey")
	var bn := KitArt.ramp("bone")
	var cy := KitArt.ramp("cyan")
	var x0 := 3 - s
	var y0 := 6 - s
	var w := 32 + s * 2
	var h := 24 + s * 2
	# Legs: three a side, bent, stepping by frame.
	for i in 3:
		var ly := y0 + 6 + i * 7
		var st := (1 if (i + f) % 2 == 0 else -1) if f < 2 else 0
		b.line(x0, ly, x0 - 3, ly + 2 + st, g[1]).line(x0 - 3, ly + 2 + st, x0 - 2, ly + 5 + st, g[1])
		b.line(x0 + w - 1, ly, x0 + w + 2, ly + 2 - st, g[1]).line(x0 + w + 2, ly + 2 - st, x0 + w + 1, ly + 5 - st, g[1])
	# The shell: a keyboard slab, bevelled.
	b.rect(x0, y0, w, h, g[2]).rect(x0 + 1, y0, w - 2, 1, g[4]).rect(x0, y0 + 1, 1, h - 2, g[3]).rect(x0, y0 + h - 2, w, 2, g[1])
	# Keycaps: 4 rows of 3 x 3 caps.
	for r in 4:
		for c in 7:
			var kx := x0 + 2 + c * 4 + (r % 2)
			var ky := y0 + 5 + r * 4
			if kx + 3 > x0 + w - 1:
				continue
			b.rect(kx, ky, 3, 3, cy[2]).rect(kx, ky, 3, 1, cy[3])
	# The flipping letter key (row 2, col 1): A on frame 0, D on frame 1.
	var lx := x0 + 6
	var ly2 := y0 + 13
	b.rect(lx - 1, ly2 - 1, 5, 5, KitArt.ink()).rect(lx, ly2, 3, 3, bn[4])
	if f == 1:
		b.rect(lx, ly2, 2, 1, KitArt.ink()).put(lx + 2, ly2 + 1, KitArt.ink()).rect(lx, ly2 + 2, 2, 1, KitArt.ink()).put(lx, ly2 + 1, KitArt.ink())
	else:
		b.put(lx + 1, ly2, KitArt.ink()).rect(lx, ly2 + 1, 3, 1, KitArt.ink()).put(lx, ly2 + 2, KitArt.ink()).put(lx + 2, ly2 + 2, KitArt.ink())
	# The key card stuck on its back (the item it drops: the HUD's gold, a red tape strip).
	var kc := KitArt.ramp("gold")
	b.rect(x0 + w - 12, y0 + 3, 9, 6, kc[3]).rect(x0 + w - 12, y0 + 3, 9, 1, kc[4]).rect(x0 + w - 10, y0 + 5, 3, 2, kc[1])
	b.rect(x0 + w - 13, y0 + 5, 11, 1, KitArt.c("red", 3))
	# The head: a bone cable plug with two eyes.
	b.rect(x0 + w / 2 - 6, y0 - 5, 12, 6, bn[3]).rect(x0 + w / 2 - 6, y0 - 5, 12, 1, bn[4])
	for ex: int in [x0 + w / 2 - 4, x0 + w / 2 + 2]:
		b.rect(ex, y0 - 4, 2, 2, Color.WHITE if tell else KitArt.ink())
		if tell:
			b.put(ex + 1, y0 - 3, KitArt.c("red", 3))
	return b


## M81b: ROOT's echo: a sprite in the grey ramp by luminance (as KitCard.gilded does for gold).
static func ghosted(b: KitBuf) -> KitBuf:
	var gr := KitArt.ramp("grey")
	var ink := KitArt.ink()
	return b.mapped(func(c: Color, _x: int, _y: int) -> Color:
		if c.a < 1.0 or c.is_equal_approx(ink):
			return c
		var l := c.get_luminance()
		return gr[4] if l > 0.75 else (gr[3] if l > 0.45 else (gr[2] if l > 0.25 else (gr[1] if l > 0.1 else gr[0]))))


## M81b: the "?" over a KEYLOGGER whose replay stalled (nothing recorded).
static func question() -> KitBuf:
	var b := KitBuf.new(9, 11).rect(0, 0, 9, 11, KitArt.ink())
	var bn := KitArt.c("bone", 4)
	b.rect(2, 2, 5, 1, bn).put(6, 3, bn).put(6, 4, bn).rect(4, 5, 2, 1, bn).put(4, 6, bn).put(4, 8, bn)
	return b


# --- the enemies ----------------------------------------------------------------------------------

## ROOTKIT surfaced: a 20 x 20 orange spiked root-bulb, four root claws, one white eye.
static func rootkit(f: int) -> KitBuf:
	var b := KitBuf.new(24, 24)
	var o := KitArt.ramp("orange")
	var br := KitArt.ramp("brick")
	var tell := f == 2
	var cx := 12.0
	var cy := 10.0
	# The root claws, out from under it.
	var k := 1 if f == 1 else 0
	for q: Array in [[-1, 1], [1, 1], [-1, 0.4], [1, 0.4]]:
		var sx: float = q[0]
		var dy: float = q[1]
		b.line(cx + sx * 4, cy + 5, cx + sx * (10 - k), cy + 7 + dy * 5, br[2])
		b.put(cx + sx * (10 - k), cy + 8 + dy * 5, br[3])
	# Spikes all round.
	for i in 10:
		var a := TAU * i / 10.0 - PI / 2.0 + (0.1 if f == 1 else 0.0)
		var s := 8.5 + (1.0 if tell else 0.0)
		b.line(cx + cos(a) * 6.0, cy + sin(a) * 6.0, cx + cos(a) * s, cy + sin(a) * s, o[3])
		b.put(cx + cos(a) * s, cy + sin(a) * s, o[4])
	b.ball(cx, cy, 6.5 + (0.6 if tell else 0.0), 6.5 + (0.6 if tell else 0.0), o)
	# The eye.
	b.disc(cx, cy - 0.5, 3.2, KitArt.ink()).disc(cx, cy - 0.5, 2.4, KitArt.WHITE)
	if tell:
		b.rect(cx - 1, cy - 1.5, 2, 2, KitArt.c("red", 2))
		b.rect(cx - 3, cy + 3, 6, 2, KitArt.ink()).put(cx - 2, cy + 3, KitArt.WHITE).put(cx, cy + 3, KitArt.WHITE).put(cx + 2, cy + 3, KitArt.WHITE)
	else:
		b.rect(cx, cy - 1.5, 2, 2, KitArt.ink())
	return b


## ROOTKIT hidden: a moving bump of three lifted floor tiles (1 px lift, dark gaps); on its tell
## the gaps crack red.
static func bump(f: int) -> KitBuf:
	var b := KitBuf.new(24, 16)
	var k := KitArt.ramp("kernel")
	var lift := [[1, 6], [9, 3], [15, 8]]
	for i in lift.size():
		var q: Array = lift[i]
		var x: int = q[0]
		var y: int = q[1] - (1 if (f + i) % 2 == 0 else 0)
		b.rect(x - 1, y + 1, 9, 7, KitArt.alpha(KitArt.ink(), 0.7))
		b.rect(x, y, 7, 6, k[3]).rect(x, y, 7, 1, k[4]).rect(x, y, 1, 6, k[4]).rect(x + 6, y + 1, 1, 5, k[1]).rect(x + 1, y + 5, 6, 1, k[1])
	if f == 2:
		var r := KitArt.c("red", 3)
		b.line(2, 14, 22, 2, r).line(4, 2, 20, 14, r)
	return b


## STACK OVERFLOW: a tower of orange data blocks, 16 px wide, its face on the bottom block;
## `n` blocks shown (1-4); `lean`: past the last push the blocks lean toward the fall.
static func stack(n: int, f: int, lean: bool) -> KitBuf:
	var w := 16
	var h := 10 + 4 * (n - 1)
	var b := KitBuf.new(w + 6, h + 2)
	var o := KitArt.ramp("orange")
	var tell := f == 2
	var base_y := h - 10 + 1
	# The face block.
	b.rect(1, base_y, w, 10, o[2]).rect(1, base_y, w, 1, o[4]).rect(1, base_y, 1, 10, o[3]).rect(w, base_y + 1, 1, 9, o[1]).rect(1, base_y + 9, w, 1, o[1])
	var eye := KitArt.c("red", 2) if tell else KitArt.ink()
	b.rect(4, base_y + 3, 3, 3, KitArt.WHITE).rect(11, base_y + 3, 3, 3, KitArt.WHITE)
	b.put(5, base_y + 4, eye).put(12, base_y + 4, eye)
	if tell:
		b.rect(6, base_y + 7, 6, 2, KitArt.ink()).put(7, base_y + 7, KitArt.WHITE).put(9, base_y + 7, KitArt.WHITE)
	else:
		b.rect(7, base_y + 7, 4, 1, KitArt.ink())
	# The data blocks above it, each 4 px, a dotted row of data on each.
	for i in n - 1:
		var y := base_y - 4 * (i + 1)
		var dx := (i + 1) if lean else (1 if f == 1 and i == n - 2 else 0)
		b.rect(1 + dx, y, w, 4, o[3]).rect(1 + dx, y, w, 1, o[4]).rect(1 + dx, y + 3, w, 1, KitArt.ink())
		for x in range(3, w - 1, 3):
			b.put(1 + dx + x, y + 1, o[1])
	return b


## JAMMER: a tall thin tripod antenna bug, a ring dish on top, a static-pattern LCD belly.
static func jammer(f: int) -> KitBuf:
	var b := KitBuf.new(18, 24)
	var m := KitArt.ramp("magenta")
	var tell := f == 2
	# The dish.
	var dish: Color = KitArt.WHITE if tell else m[3]
	b.ell(9, 3, 7, 2.2, dish).ell(9, 3, 5, 1, KitBuf.CLEAR)
	b.rect(8, 0, 2, 1, m[4])
	if tell:
		b.rect(8, 2, 2, 2, KitArt.c("red", 2))
	# The mast and the body.
	b.rect(8, 5, 2, 3, KitArt.c("grey", 3))
	b.rect(4, 8, 10, 9, m[2]).rect(4, 8, 10, 1, m[4]).rect(4, 8, 1, 9, m[3]).rect(13, 9, 1, 8, m[1])
	# The LCD belly: static.
	b.rect(6, 10, 6, 5, KitArt.ink())
	for y in 3:
		for x in 4:
			var v := KitArt.hash3(x, y + f * 5, 133) % 4
			if v == 0:
				b.put(7 + x, 11 + y, KitArt.WHITE)
			elif v == 1:
				b.put(7 + x, 11 + y, m[3])
	if tell:
		b.rect(7, 12, 4, 1, KitArt.c("red", 3))
	# The tripod legs.
	var k := 1 if f == 1 else 0
	b.line(6, 17, 3 - k, 23, m[1]).line(12, 17, 15 + k, 23, m[1]).line(9, 17, 9, 23, m[1])
	return b


## WELL: a small black sphere with a tilted pale ring (2-frame tilt, no rays); the tell opens two
## white eyes with red pupils.
static func well(f: int) -> KitBuf:
	var b := KitBuf.new(26, 16)
	var bn := KitArt.ramp("bone")
	var v := KitArt.ramp("violet")
	var tilt := 1.0 if f == 1 else 0.0
	# The ring's back half, the sphere, the ring's front half.
	for i in 40:
		var a := TAU * i / 40.0
		var x := 13.0 + cos(a) * 12.0
		var y := 9.0 + sin(a) * 3.0 - cos(a) * tilt
		if sin(a) < 0.0:
			b.put(x, y, bn[2])
	b.ball(13, 8, 6.5, 6.5, [KitArt.c("ink", 0), KitArt.c("ink", 1), KitArt.c("ink", 2), v[1], v[3]])
	if f == 2:
		b.rect(9, 7, 3, 2, KitArt.WHITE).rect(15, 7, 3, 2, KitArt.WHITE).put(10, 8, KitArt.c("red", 2)).put(16, 8, KitArt.c("red", 2))
	else:
		b.rect(9, 7, 2, 2, KitArt.c("cyan", 3)).rect(15, 7, 2, 2, KitArt.c("cyan", 3))
	for i in 40:
		var a := TAU * i / 40.0
		var x := 13.0 + cos(a) * 12.0
		var y := 9.0 + sin(a) * 3.0 - cos(a) * tilt
		if sin(a) >= 0.0:
			b.put(x, y, bn[4] if i % 5 != 0 else bn[3])
			b.put(x, y + 1, bn[2])
	return b


## The S3 kinds' diamond shard (5 x 5): an ink rim, a red core, white on its second frame.
static func shard(f: int) -> KitBuf:
	var b := KitBuf.new(5, 5)
	var r := KitArt.ramp("red")
	b.put(2, 0, r[3]).rect(1, 1, 3, 1, r[3]).rect(0, 2, 5, 1, r[2]).rect(1, 3, 3, 1, r[2]).put(2, 4, r[1])
	b.put(2, 2, KitArt.WHITE if f == 1 else r[4])
	return b


## The hacked mimic's LOOT fake: a bit with a red rim (`f`: the rim's dots).
static func fake_bit(f: int) -> KitBuf:
	var b := KitBuf.new(11, 11)
	var m := KitArt.ramp("mint")
	var r := KitArt.c("red", 3)
	for i in 12:
		if (i + f) % 2 == 0:
			var a := TAU * i / 12.0
			b.put(roundi(5 + cos(a) * 5.0), roundi(5 + sin(a) * 5.0), r)
	b.put(5, 2, m[4]).rect(4, 3, 3, 1, m[3]).rect(3, 4, 5, 2, m[3]).rect(4, 6, 3, 1, m[2]).put(5, 7, m[1])
	return b


## The tag a hacked mimic copied, over its head: its glyph in the tag's colours on an ink plate.
static func tag_badge(tag: String) -> KitBuf:
	var b := KitBuf.new(11, 11).rect(0, 0, 11, 11, KitArt.ink())
	var r := KitCard.tag_ramp(tag) if tag != "NONE" else KitArt.ramp("grey")
	b.rect(1, 1, 9, 9, KitArt.c("ink", 2))
	b.grid(GLYPHS.get(tag, GLYPHS["NONE"]), {"X": r[3], "x": r[2], "W": KitArt.WHITE}, 2, 2)
	return b


const GLYPHS := {
	"LOOT": ["..X..", ".XWX.", "XWxWX", ".XxX.", "..X.."],
	"FORGE": ["..X..", ".XXX.", "X.X.X", "..X..", ".XXX."],
	"CONTROL": [".XXX.", "X.X.X", "XXWXX", "X.X.X", ".XXX."],
	"TIME": ["XXXXX", ".XWX.", "..X..", ".XxX.", "XXXXX"],
	"MOVE": ["X...X", ".X.X.", "..X..", "..X..", ".XXX."],
	"RISK": ["X.X.X", "XXXXX", "XWXWX", "XXXXX", "....."],
	"MAP": [".XXX.", "XW.WX", "XXXXX", ".X.X.", "..X.."],
	"CHAOS": [".XX..", "X..X.", "..XX.", ".X..X", "..XX."],
	"NONE": [".....", ".X.X.", ".....", "XXXXX", "....."],
}


# --- GRAVITY BUG's mark -----------------------------------------------------------------------------

## The heavy red down-arrow landing on a wall line striped with red danger bars (`w` x `h`), for
## the minimap cell, Anticipation's door plate and the Path card.
static func grav_mark(w: int, h: int) -> KitBuf:
	var b := KitBuf.new(w, h)
	var r := KitArt.ramp("red")
	var ax := w / 2
	var line_y := h - 2
	# The wall line, striped.
	b.rect(0, line_y, w, 2, KitArt.ink())
	for x in range(0, w, 2):
		b.put(x, line_y, r[3]).put(x + 1, line_y + 1, r[3])
	# The arrow: a shaft and a head.
	var head := maxi(2, w / 4)
	var shaft_h := maxi(1, line_y - head - 1)
	b.rect(ax - 1, 0, 2, shaft_h, r[3])
	for i in head:
		b.rect(ax - head + i, shaft_h + i, (head - i) * 2, 1, r[3] if i > 0 else r[4])
	return b


## The jammer's antenna in a bay's corner while its beam reaches for that module (9 x 9).
static func antenna() -> KitBuf:
	var r := KitArt.c("red", 3)
	var b := KitBuf.new(9, 9).rect(0, 0, 9, 9, KitArt.ink())
	b.rect(4, 3, 1, 5, r).put(2, 1, r).put(3, 2, r).put(6, 1, r).put(5, 2, r).rect(3, 7, 3, 1, r)
	return b


## The mark on Anticipation's door plate, over its danger bars (16 x 14 on the plate's blue).
static func grav_plate() -> KitBuf:
	var b := KitBuf.new(16, 14).rect(0, 0, 16, 14, Color.html("#0b2244"))
	b.blit(grav_mark(14, 13), 1, 0)
	return b


# --- the room ---------------------------------------------------------------------------------------

## M124.3: the privilege rings (RoomLight lights them): which rooms have them, their middle and
## radii, and the dots of ring `i` (0: Ring 0, the innermost) as dress() draws them.
static func has_rings(kind: String) -> bool:
	return kind == "normal" or kind == "start" or kind == "boss" or kind == "cache"


static func ring_mid(cols: int, rows: int) -> Vector2:
	return Vector2((cols * 16) / 2.0, (2 * 16 + (rows - 1) * 16) / 2.0)


static func ring_r(i: int) -> Vector2:
	var rx := 52.0 + i * 46.0
	return Vector2(rx, rx * 0.55)


static func ring_dots(cols: int, rows: int, i: int) -> PackedVector2Array:
	var T := 16
	var mid := ring_mid(cols, rows)
	var r := ring_r(i)
	var n := int(r.x * 1.4)
	var out := PackedVector2Array()
	for j in n:
		if j % 3 == 2:
			continue
		var a := TAU * j / n
		var p := mid + Vector2(cos(a) * r.x, sin(a) * r.y)
		if p.x > T + 2 and p.x < (cols - 1) * T - 2 and p.y > 2 * T + 2 and p.y < (rows - 1) * T - 2:
			out.append(p)
	return out


## Dresses a baked kernel room in place: thin violet privilege rings round the room's middle (Ring 0
## in it), corrupt tiles and hairline cracks that grow with the room's depth (room 1 has 0-1, the
## boss approach about 12), and the stage's floor props as breakpoint pylons, stack-frame slabs,
## dead-process tombstones and broken HUD shards (bone and grey, never gold). No red in props.
static func dress(g: KitBuf, cols: int, rows: int, props: Array, salt: int, kind: String, depth: int) -> void:
	var T := 16
	if has_rings(kind):
		var ring := KitArt.c("violet", 1)
		for i in 3:
			for p: Vector2 in ring_dots(cols, rows, i):
				g.put(p.x, p.y, ring)
	# Corruption: denser the deeper the room.
	var n_corrupt := clampi(depth * 2, 0, 12) + (1 if kind == "boss" else 0) * 6
	for i in n_corrupt:
		var c := 1 + KitArt.hash3(salt, i, 140) % (cols - 2)
		var r := 2 + KitArt.hash3(salt, i, 141) % (rows - 3)
		var x := c * T
		var y := r * T
		if i % 2 == 0:
			_corrupt_tile(g, x, y, i)
		else:
			_crack(g, x + 2, y + 3, i + salt)
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))


## A corrupted tile: its rows shifted, a cyan / magenta split.
static func _corrupt_tile(g: KitBuf, x: int, y: int, i: int) -> void:
	var k := KitArt.ramp("kernel")
	for j in range(2, 14, 3):
		var off := (KitArt.hash3(x, y + j, 142 + i) % 5) - 2
		g.rect(x + 2 + off, y + j, 11, 1, k[4])
		g.put(x + 1 + off, y + j, KitArt.c("cyan", 2)).put(x + 13 + off, y + j, KitArt.c("magenta", 2))


static func _crack(g: KitBuf, x: int, y: int, s: int) -> void:
	var px := x
	var py := y
	var ink := KitArt.c("ink", 1)
	for i in 9:
		g.put(px, py, ink)
		px += 1
		py += (KitArt.hash3(s, i, 143) % 3) - 1
		py = clampi(py, y - 3, y + 8)


## A kernel floor prop by the stage's kind, in the same footprint as stage 1's.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var bn := KitArt.ramp("bone")
	var gr := KitArt.ramp("grey")
	match kind:
		"crate":
			# A breakpoint pylon: a bone pillar with a ring of ink dots.
			g.tint(x + 3, y + 15, 12, 3, KitArt.SHADE)
			g.rect(x + 4, y, 9, 17, KitArt.ink()).rect(x + 5, y + 1, 7, 15, bn[3]).rect(x + 5, y + 1, 2, 15, bn[4]).rect(x + 10, y + 1, 2, 15, bn[2])
			g.rect(x + 3, y, 11, 2, KitArt.ink()).rect(x + 4, y, 9, 1, bn[4])
			for i in 3:
				g.put(x + 6 + i * 2, y + 6, KitArt.ink())
			g.put(x + 8, y + 4, KitArt.c("magenta", 3))
		"crate_cyan":
			# A stack-frame slab: a bone slab with an engraved frame line.
			g.tint(x + 2, y + 14, 18, 3, KitArt.SHADE)
			g.rect(x, y + 6, 18, 10, KitArt.ink()).rect(x + 1, y + 7, 16, 8, bn[3]).rect(x + 1, y + 7, 16, 1, bn[4]).rect(x + 1, y + 14, 16, 1, bn[2])
			g.rect(x + 3, y + 10, 12, 1, bn[1])
			for xx in range(x + 3, x + 15, 3):
				g.put(xx, y + 12, KitArt.ink())
		"can_orange":
			# A broken HUD shard: a cracked heart frame in bone, never gold.
			g.tint(x + 1, y + 12, 11, 3, KitArt.SHADE)
			g.grid([".XX.XX.", "X..X..X", "X.....X", ".X...X.", "..X.X..", "...X..."], {"X": bn[3]}, x + 1, y + 4)
			g.line(x + 4, y + 4, x + 6, y + 9, KitArt.ink())
		_:
			# A dead-process tombstone: a grey PID block.
			g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
			g.rect(x, y + 1, 10, 13, KitArt.ink()).rect(x + 1, y + 2, 8, 11, gr[2]).rect(x + 1, y + 2, 8, 1, gr[4]).rect(x + 2, y + 1, 6, 1, KitArt.ink())
			for j in 3:
				g.rect(x + 2, y + 5 + j * 3, 6 - (j % 2) * 2, 1, KitArt.ink())
