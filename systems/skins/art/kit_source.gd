class_name KitSource
extends RefCounted
## M112a (v21 stages_design.md 5, the stages mockup's scenes 1, 10-12): stage 6's art, THE SOURCE
## (shown as STAGE 7). Its room is an editor: the board's room with a neutral dark floor of code
## lines in dim syntax colours (two text rows a tile, indented, some blank), diff rows (a mint
## "+" row, a brick "-" row), three indent guides; pale gutter walls: line numbers on the west
## lip, a scroll map on the east lip (and its viewport box), a tab bar on the north face (file
## tabs, the second one active); its blocks folded code regions; its props comment slabs and
## breakpoint posts. Its enemies (frames 0 and 1 move, 2 is the tell): the INFINITE LOOP's cyan
## core and its orange bug, the MERGE CONFLICT's violet half (the other half is the same art
## flipped), the TODO's lime brute and its wireframe at 30 / 65 / 100%, the NULL hole (the "no
## texture" checker under a dashed white ring that turns), the DEPRECATED stage 1 kinds (grey,
## struck through); the glyph key-caps `; { }` (the stage's shot shape) and the warning triangle;
## REVERT's mark (minimap cell, door plate).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
const FRAMES := {"loopcore": 3, "loopbug": 3, "mergehalf": 3, "todo": 3,
	"todo_wire0": 1, "todo_wire1": 1, "todo_wire2": 1, "nullhole": 3,
	"dep_beetle": 3, "dep_spy": 3, "dep_bomb": 3,
	"glyph_semi": 2, "glyph_open": 2, "glyph_close": 2, "warntri": 2,
	# M112b: the elite, the boss (grey; its clean 1.0 build; both with the screen dark), its belt
	# gear, and the earlier elite that stands with THE LINTER (its key card greyed out; the
	# WARDEN wears the virus elite's sprite).
	"linter": 3, "compiler": 3, "compiler_release": 3, "compiler_off": 1, "compiler_release_off": 1,
	"gear": 2, "gear_off": 1, "nokey_elite": 3, "nokey_keylogger": 3, "nokey_mitm": 3}
const NO_OUTLINE := ["todo_wire0", "todo_wire1", "todo_wire2", "nullhole", "dep_beetle", "dep_spy", "dep_bomb",
	"glyph_semi", "glyph_open", "glyph_close", "warntri"]
## The side-view bodies that face the player (KitActor), as KitArt's "spy" does.
const FACING := ["dep_spy"]
## The sprite of a glyph shot by its character (a projectile's `card_glyph` meta).
const GLYPHS := {";": "glyph_semi", "{": "glyph_open", "}": "glyph_close"}
const GLY := {
	"glyph_semi": ["..w..", "..w..", ".....", "..w..", "..w..", ".w..."],
	"glyph_open": ["..ww.", ".w...", ".w...", "w....", ".w...", ".w...", "..ww."],
	"glyph_close": [".ww..", "...w.", "...w.", "....w", "...w.", "...w.", ".ww.."],
}
## The syntax colours of a code line's words (ramp names), drawn dim.
const SYN: Array[String] = ["violet", "cyan", "mint", "orange", "bone", "cyan", "bone"]
const TABS: Array[String] = ["main.gd", "foes.gd", "run_state.gd", "tuning.gd", "card.gd", "boss.gd", "save.gd", "README"]
## The NULL hole's half size in art px (the body erases shots inside about three times this).
const HOLE_RX := 17
const HOLE_RY := 12

static var _tiles := {}


static func draw(name: String, f: int) -> KitBuf:
	match name:
		"loopcore":
			return loopcore(f)
		"loopbug":
			return loopbug(f)
		"mergehalf":
			return mergehalf(f)
		"todo":
			return todo(f)
		"todo_wire0":
			return todo_wire(0)
		"todo_wire1":
			return todo_wire(1)
		"todo_wire2":
			return todo_wire(2)
		"nullhole":
			return nullhole(f)
		"warntri":
			return warntri(f)
		"linter":
			return linter(f)
		"compiler":
			return compiler(f, false, false)
		"compiler_release":
			return compiler(f, true, false)
		"compiler_off":
			return compiler(0, false, true)
		"compiler_release_off":
			return compiler(0, true, true)
		"gear":
			return gear(f, true)
		"gear_off":
			return gear(0, false)
	if name.begins_with("nokey_"):
		return nokey(name.trim_prefix("nokey_"), f)
	if GLY.has(name):
		return glyph(name, f)
	if name.begins_with("dep_"):
		return deprecated(name.trim_prefix("dep_"), f)
	return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)


# --- the enemies ----------------------------------------------------------------------------------

## INFINITE LOOP's core (cyan: it summons): a ring that chases its own tail round a dark middle.
static func loopcore(f: int) -> KitBuf:
	var c := KitArt.ramp("cyan")
	var b := KitBuf.new(18, 18)
	var tell := f == 2
	var a0 := f * 0.5
	var r := 8.4 if tell else 7.6
	b.ball(9, 9, r, r, c).disc(9, 9, 4.4, KitArt.ink())
	for i in 26:
		var a := a0 + float(i) / 26.0 * PI * 1.6
		b.put(roundf(9 + cos(a) * 6.0), roundf(9 + sin(a) * 6.0), KitArt.WHITE)
	var ae := a0 + PI * 1.6
	b.put(roundf(9 + cos(ae) * 4.6), roundf(9 + sin(ae) * 4.6), KitArt.WHITE).put(roundf(9 + cos(ae) * 7.4), roundf(9 + sin(ae) * 7.4), KitArt.WHITE)
	b.rect(7, 8, 2, 2, KitArt.WHITE).rect(10, 8, 2, 2, KitArt.WHITE)
	b.put(8, 9, KitArt.c("red", 2) if tell else c[1]).put(10, 9, KitArt.c("red", 2) if tell else c[1])
	return b


## An INFINITE LOOP's bug (orange: it touches): a small box on three legs.
static func loopbug(f: int) -> KitBuf:
	var o := KitArt.ramp("orange")
	var b := KitBuf.new(9, 9)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	b.rect(1, 1, 7, 6, o[2]).rect(1, 1, 7, 1, o[4]).rect(1, 6, 7, 1, o[1])
	b.rect(2, 3, 2, 2, KitArt.WHITE).rect(5, 3, 2, 2, KitArt.WHITE)
	b.put(3, 4, KitArt.c("red", 2) if tell else KitArt.ink()).put(5, 4, KitArt.c("red", 2) if tell else KitArt.ink())
	b.put(1 + k, 7, o[1]).put(7 - k, 7, o[1]).put(4, 8 - k, o[1])
	return b


## MERGE CONFLICT (violet: it shoots): the left half of a ball, white chevrons on its cut edge.
## The right half is this art flipped.
static func mergehalf(f: int) -> KitBuf:
	var v := KitArt.ramp("violet")
	var b := KitBuf.new(13, 22)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	for y in 18:
		var w := roundi(sqrt(maxf(0.0, 1.0 - pow((y - 8.5) / 9.0, 2.0))) * 10.0) + (1 if tell else 0)
		if w <= 0:
			continue
		b.rect(12 - w, 1 + y, w, 1, v[2]).put(12 - w, 1 + y, v[4])
		if w > 3:
			b.put(13 - w, 1 + y, v[3])
	b.rect(11, 1, 1, 18, KitArt.WHITE if tell else v[1])
	for yy: int in [3, 8, 13]:
		b.put(10, yy + 1, KitArt.WHITE).put(9, yy + 2, KitArt.WHITE).put(10, yy + 3, KitArt.WHITE)
	b.rect(4, 7, 3, 3, KitArt.WHITE).put(6, 9, KitArt.c("red", 2) if tell else KitArt.ink())
	if tell:
		b.rect(5, 12, 4, 2, KitArt.ink()).put(6, 12, KitArt.WHITE)
	b.put(5 + k, 19, v[0]).put(9 - k, 19, v[0]).put(5 + k, 20, v[0]).put(9 - k, 20, v[0])
	return b


## TODO, compiled (lime: it lunges): a horned brute. Frame 2 (the tell): the jaw open.
static func todo(f: int) -> KitBuf:
	var l := KitArt.ramp("lime")
	var b := KitBuf.new(22, 22)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	b.line(4, 6, 1, 0, l[3]).line(5, 6, 2, 0, l[4]).line(17, 6, 20, 0, l[3]).line(16, 6, 19, 0, l[1])
	b.ball(11, 12, 9.0 if tell else 8.2, 8.0 if tell else 7.2, l)
	KitRaster._eyes(b, 6, 9, tell, 7, 3)
	b.line(5, 7, 9, 8, KitArt.ink()).line(17, 7, 13, 8, KitArt.ink())
	b.rect(6, 14, 11, 3, KitArt.ink())
	for i in 5:
		b.put(7 + i * 2, 14, KitArt.WHITE)
	if tell:
		b.rect(6, 14, 11, 4, KitArt.ink())
		for i in 5:
			b.put(7 + i * 2, 14, KitArt.WHITE).put(8 + i * 2, 17, KitArt.WHITE)
		b.rect(8, 15, 7, 2, KitArt.c("red", 1))
	b.rect(5 + k, 19, 3, 2, l[1]).rect(14 - k, 19, 3, 2, l[1])
	return b


## TODO, still a wireframe: `step` 0 / 1 / 2 = 30% / 65% / 100% built, bottom up (dashed bone
## edges, a sparse hatch inside). No ink outline: it is not there yet.
static func todo_wire(step: int) -> KitBuf:
	var src := todo(0)
	var b := KitBuf.new(22, 22)
	var frac: float = [0.3, 0.65, 1.0][clampi(step, 0, 2)]
	var n := 0
	var bo := KitArt.ramp("bone")
	for y in 22:
		for x in 22:
			if not src.filled(x, y) or y < 22.0 * (1.0 - frac):
				continue
			var edge := not (x > 0 and src.filled(x - 1, y)) or not (x < 21 and src.filled(x + 1, y)) \
				or not (y > 0 and src.filled(x, y - 1)) or not (y < 21 and src.filled(x, y + 1))
			if edge:
				n += 1
				if n % 4 != 0:
					b.put(x, y, bo[3])
			elif (x + y) % 5 == 0:
				b.put(x, y, bo[1])
	if step >= 2:
		b.rect(6, 9, 2, 2, bo[4]).rect(13, 9, 2, 2, bo[4])
	return b


## NULL (white: it marks the floor): a hole showing the "no texture" checker, a dashed white ring
## that turns (frames 0 and 1), two eyes.
static func nullhole(f: int) -> KitBuf:
	var rx := HOLE_RX
	var ry := HOLE_RY
	var b := KitBuf.new(rx * 2 + 5, ry * 2 + 5)
	var cx := rx + 2
	var cy := ry + 2
	for j in range(-ry, ry + 1):
		var hw := roundi(sqrt(maxf(0.0, 1.0 - float(j * j) / float(ry * ry))) * rx)
		for i in range(-hw, hw):
			b.put(cx + i, cy + j, KitArt.ink() if (((cx + i) / 3 + (cy + j) / 3) % 2) == 1 else KitArt.c("ink", 2))
	var n := (rx + 1) * 7
	for i in n:
		var a := TAU * i / n
		b.put(roundf(cx + cos(a) * (rx + 1)), roundf(cy + sin(a) * (ry + 1)), KitArt.ink())
	for i in n:
		var a := TAU * i / n
		if (i / 4 + (f % 2) * 2) % 6 < 4:
			b.put(roundf(cx + cos(a) * rx), roundf(cy + sin(a) * ry), KitArt.WHITE)
	b.rect(cx - 2, cy - 2, 2, 2, KitArt.WHITE).rect(cx + 2, cy - 2, 2, 2, KitArt.WHITE)
	b.put(cx - 1, cy - 1, KitArt.ink()).put(cx + 2, cy - 1, KitArt.ink())
	return b


## DEPRECATED: a stage 1 kind (`base`: "beetle", "spy", "bomb") in grey, struck through.
static func deprecated(base: String, f: int) -> KitBuf:
	var src := KitArt.sprite(base, f)
	if src == null:
		return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)
	var b := KitBuf.new(src.w + 4, src.h)
	b.blit(KitKernel.ghosted(src), 2, 0)
	var my := src.h / 2 - 1
	b.rect(0, my, src.w + 4, 3, KitArt.ink()).rect(1, my + 1, src.w + 2, 1, KitArt.c("bone", 4))
	return b


# --- M112b: THE LINTER, THE COMPILER ------------------------------------------------------------------

## THE LINTER (stage 6's elite, 36 x 44): a clipboard on legs, a ruler arm, the boss key card hung
## under it. The page's three lines are ticked (mint) or squiggled (red): line `f` on frames 0 and
## 1, all three on frame 2 (the tell: red pupils, the ruler up).
static func linter(f: int) -> KitBuf:
	var bo := KitArt.ramp("bone")
	var gy := KitArt.ramp("grey")
	var red := KitArt.c("red", 2)
	var mint := KitArt.c("mint", 2)
	var b := KitBuf.new(36, 44)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	b.rect(3, 4, 30, 32, gy[1]).rect(3, 4, 30, 1, gy[3]).rect(32, 5, 1, 31, gy[0])
	b.rect(5, 7, 26, 27, bo[4]).rect(5, 7, 26, 1, KitArt.WHITE).rect(30, 8, 1, 26, bo[2]).rect(5, 33, 26, 1, bo[2])
	b.rect(12, 1, 12, 6, gy[2]).rect(12, 1, 12, 1, gy[4]).rect(15, 0, 6, 2, gy[3]).rect(16, 3, 4, 2, KitArt.ink())
	b.rect(9, 10, 6, 5, KitArt.ink()).rect(21, 10, 6, 5, KitArt.ink()).rect(10, 11, 4, 3, KitArt.WHITE).rect(22, 11, 4, 3, KitArt.WHITE)
	b.rect(12, 12, 2, 2, red if tell else KitArt.ink()).rect(22, 12, 2, 2, red if tell else KitArt.ink())
	b.line(8, 8, 15, 9, KitArt.ink()).line(27, 8, 20, 9, KitArt.ink())
	for i in 3:
		var y := 19 + i * 5
		b.rect(8, y, 14, 1, bo[1])
		if tell or i == f:
			for x in 14:
				b.put(8 + x, y + 2 + (0 if x % 4 < 2 else 1), red)
			b.rect(25, y - 1, 1, 3, red).put(25, y + 3, red)
		else:
			b.put(24, y + 1, mint).put(25, y + 2, mint).put(26, y + 1, mint).put(27, y, mint)
	var up := 4 if tell else k
	b.rect(0, 14 - up, 3, 16, bo[3])
	for i in 5:
		b.put(1, 16 - up + i * 3, KitArt.ink())
	b.rect(33, 16 + k, 3, 8, gy[2])
	var legs := [8, 15, 20, 27]
	for n in legs.size():
		b.rect(legs[n], 36, 2, 3 + ((n + k) % 2), KitArt.c("ink", 3))
	KitRaster._keycard(b, 12, 35)
	return b


## THE COMPILER (the run's last boss, 88 x 66): a press with a hopper on top, a face screen, two
## gauges and an output chute. Frame 2 (the tell): red pupils, the chute's teeth shut on red.
## `rel`: phase 3, the clean 1.0 build (a white case, mint trim: never gold). `off`: the screen
## dark, the eyes shut (the frame the end ejects).
static func compiler(f: int, rel: bool, off: bool) -> KitBuf:
	var bo := KitArt.ramp("bone")
	var gy: Array = [bo[1], bo[2], bo[3], bo[4], KitArt.WHITE] if rel else KitArt.ramp("grey")
	var v := KitArt.ramp("mint") if rel else KitArt.ramp("violet")
	var red := KitArt.c("red", 2)
	var b := KitBuf.new(88, 66)
	var tell := f == 2 and not off
	for j in 10:
		b.rect(26 + j, j, 36 - j * 2, 1, gy[4 if j < 1 else 2]).put(26 + j, j, gy[4]).put(61 - j, j, gy[1])
	b.rect(30, 1, 28, 2, KitArt.ink())
	b.rect(4, 10, 80, 44, gy[2]).rect(3, 11, 82, 42, gy[2]).rect(4, 10, 80, 2, gy[4]).rect(3, 11, 2, 42, gy[3]).rect(83, 11, 2, 42, gy[1]).rect(4, 52, 80, 2, gy[1])
	b.rect(3, 30, 82, 2, v[2]).rect(3, 30, 82, 1, v[4])
	for q: Vector2i in [Vector2i(7, 13), Vector2i(79, 13), Vector2i(7, 48), Vector2i(79, 48)]:
		b.rect(q.x, q.y, 2, 2, KitArt.ink()).put(q.x, q.y, gy[4])
	b.rect(20, 14, 48, 15, KitArt.ink()).rect(21, 15, 46, 13, KitArt.c("ink", 1) if off else (v[1] if tell else v[0]))
	if off:
		b.rect(27, 21, 9, 1, v[2]).rect(52, 21, 9, 1, v[2]).rect(40, 25, 8, 1, v[1])
	else:
		var e := 1 if f == 1 else 0
		b.rect(27, 17, 9, 7, KitArt.WHITE).rect(52, 17, 9, 7, KitArt.WHITE)
		b.rect(31 + e, 19, 4, 4, red if tell else v[2]).rect(53 + e, 19, 4, 4, red if tell else v[2])
		b.line(25, 15, 37, 17, KitArt.ink()).line(62, 15, 50, 17, KitArt.ink())
		b.rect(40, 24, 8, 2, KitArt.WHITE if tell else v[3])
	b.disc(12, 22, 5, KitArt.ink()).disc(12, 22, 4, gy[4]).line(12, 22, 12 + (2 if f == 1 else -2), 19, red)
	b.disc(76, 22, 5, KitArt.ink()).disc(76, 22, 4, gy[4]).line(76, 22, 78, 20 + f, red)
	b.rect(24, 34, 40, 16, KitArt.ink()).rect(25, 35, 38, 14, KitArt.c("mint", 0) if rel else KitArt.c("ink", 2))
	if tell:
		for i in 10:
			b.rect(26 + i * 4, 35, 2, 3, KitArt.WHITE).rect(28 + i * 4, 46, 2, 3, KitArt.WHITE)
		b.rect(30, 40, 28, 4, KitArt.c("red", 1))
	else:
		for i in 10:
			b.rect(26 + i * 4, 35, 2, 2 + (1 if f > 0 else 0), KitArt.WHITE)
		b.rect(27, 44, 34, 3, gy[1])
		for i in 8:
			b.rect(28 + i * 4 + f, 45, 2, 1, gy[3])
	b.rect(9, 34, 6, 16, gy[1]).rect(10, 34 + (3 if f == 1 else 0), 4, 8, gy[4]).rect(73, 34, 6, 16, gy[1]).rect(74, 34 + (0 if f == 1 else 3), 4, 8, gy[4])
	b.rect(8, 54, 14, 6, gy[1]).rect(66, 54, 14, 6, gy[1]).rect(8, 59, 14, 2, KitArt.c("ink", 3)).rect(66, 59, 14, 2, KitArt.c("ink", 3))
	return b


## The conveyor's drive gear (19 x 19): a bone wheel with four teeth that turn by frame, an ink
## hub. `lit`: it can be stalled (bright); else dark (stalled, or spinning up again).
static func gear(f: int, lit: bool) -> KitBuf:
	var bo := KitArt.ramp("bone")
	var gy := KitArt.ramp("grey")
	var face: Color = (bo[4] if f % 2 == 0 else bo[3]) if lit else gy[1]
	var tooth: Color = bo[4] if lit else gy[2]
	var b := KitBuf.new(19, 19)
	for n in 4:
		var a := n * PI / 2.0 + (PI / 4.0 if f % 2 == 1 else 0.0)
		b.rect(9 + roundi(cos(a) * 8.0) - 1, 9 + roundi(sin(a) * 8.0) - 1, 3, 3, tooth)
	b.disc(9, 9, 7, KitArt.ink()).disc(9, 9, 6, face).rect(7, 7, 5, 5, KitArt.ink())
	if lit:
		b.put(8, 8, KitArt.WHITE)
	return b


## An earlier stage's elite as it stands beside THE LINTER: its own sprite with the key card's
## gold greyed out (only THE LINTER carries the key card).
static func nokey(look: String, f: int) -> KitBuf:
	var gold := KitArt.ramp("gold")
	var gy := KitArt.ramp("grey")
	return KitArt._draw_sprite(look, f).mapped(func(c: Color, _x: int, _y: int) -> Color:
		for i in gold.size():
			if c.is_equal_approx(gold[i]):
				return gy[mini(i, gy.size() - 1)]
		return c)


## One of THE LINTER's rule plates: the rule's words, `style` 0 in force (red, `u` of the red bar
## under it left), 1 dim, 2 the next one (dim, a bone outline).
static func rule_plate(text: String, style: int, u := 0.0) -> KitBuf:
	var r: Array = KitArt.ramp("red") if style == 0 else KitArt.ramp("ink")
	var t := KitArt.text_buf(text, r[4] if style == 0 else KitArt.c("bone", 2 if style == 2 else 1))
	var b := KitBuf.new(t.w + 12, 17)
	b.rect(0, 0, b.w, 13, KitArt.ink()).rect(1, 1, b.w - 2, 11, KitArt.c("ink", 1 if style == 0 else 0))
	if style == 0:
		b.rect(1, 1, b.w - 2, 1, r[2])
		b.rect(0, 13, b.w, 4, KitArt.ink()).rect(1, 14, roundi((b.w - 2) * clampf(u, 0.0, 1.0)), 2, r[3])
	elif style == 2:
		b.rect(0, 0, b.w, 1, KitArt.c("bone", 3)).rect(0, 12, b.w, 1, KitArt.c("bone", 3))
		b.rect(0, 13, b.w, 4, KitArt.ink()).rect(1, 14, roundi((b.w - 2) * clampf(u, 0.0, 1.0)), 2, KitArt.c("bone", 2))
	return b.blit(t, 6, 3)


## The rule's icon by the player (15 x 15): what is forbidden (0 standing still: a pause; 1 the
## dash: chevrons; 2 firing: a shot) under a red strike. `on`: the rule is in force (else dim, no
## strike: the rule that comes next).
static func rule_icon(rule: int, on: bool) -> KitBuf:
	var w: Color = KitArt.WHITE if on else KitArt.c("bone", 1)
	var b := KitBuf.new(15, 15)
	b.rect(1, 0, 13, 15, KitArt.ink()).rect(0, 1, 15, 13, KitArt.ink())
	b.rect(1, 1, 13, 13, KitArt.c("red", 0) if on else KitArt.c("ink", 1))
	match rule:
		0:
			b.rect(4, 4, 2, 7, w).rect(9, 4, 2, 7, w)
		1:
			for i in 2:
				var x := 3 + i * 5
				b.line(x, 4, x + 3, 7, w).line(x + 3, 7, x, 10, w)
		_:
			b.rect(3, 6, 6, 3, w).put(9, 7, w).rect(11, 4, 1, 1, w).rect(11, 10, 1, 1, w).rect(12, 7, 1, 1, w)
	if on:
		b.line(2, 12, 12, 2, KitArt.c("red", 3)).line(3, 12, 12, 3, KitArt.c("red", 3))
	return b


## A red squiggle, `w` art px wide (a breach under the player), on its ink shadow.
static func squiggle(w: int) -> KitBuf:
	var b := KitBuf.new(w, 3)
	for i in w:
		var y := 0 if i % 4 < 2 else 1
		b.put(i, y + 1, KitArt.ink()).put(i, y, KitArt.c("red", 3))
	return b


## THE COMPILER's build log: a dark panel, a cyan top line, the header, then `rows` ([left,
## right, ramp of the right word]) of which the first `shown` are printed.
static func build_log(header: String, rows: Array, shown: int) -> KitBuf:
	var w := 152
	var b := KitBuf.new(w, 15 + rows.size() * 10)
	b.rect(0, 0, w, b.h, KitArt.ink()).rect(1, 1, w - 2, b.h - 2, KitArt.c("ink", 0)).rect(1, 1, w - 2, 1, KitArt.c("cyan", 2))
	KitArt.text(b, header, 5, 4, KitArt.c("cyan", 3))
	for i in mini(shown, rows.size()):
		var row: Array = rows[i]
		KitArt.text(b, String(row[0]), 5, 15 + i * 10, KitArt.c("bone", 3))
		var right := String(row[1])
		if right != "":
			KitArt.text(b, right, w - 5 - KitArt.text_width(right), 15 + i * 10, KitArt.c(String(row[2]), 3))
	return b


## LINK's BUILD bar: the word, a bar `u` (0..1) full with a white tick at each quarter, the
## percent. `stalled`: the fill is mint (it does not move).
static func build_bar(u: float, stalled: bool) -> KitBuf:
	var pct := "%d%%" % clampi(roundi(u * 100.0), 0, 100)
	var b := KitBuf.new(214, 11)
	b.rect(0, 0, 214, 11, KitArt.ink()).rect(1, 1, 212, 9, KitArt.c("ink", 1))
	var fill := clampi(roundi(212.0 * clampf(u, 0.0, 1.0)), 0, 212)
	var ramp := "mint" if stalled else "red"
	b.rect(1, 1, fill, 9, KitArt.c(ramp, 2)).rect(1, 1, fill, 2, KitArt.c(ramp, 4))
	for q: float in [0.25, 0.5, 0.75]:
		b.rect(1 + roundi(212.0 * q), 0, 1, 11, KitArt.WHITE)
	var t := KitArt.text_buf("BUILD " + pct, KitArt.WHITE)
	return b.blit(t, 212 - t.w - 2, 1)


## The S6 kinds' shot: a red key-cap with a code glyph on it (9 x 11, its own ink rim).
static func glyph(name: String, f: int) -> KitBuf:
	var r := KitArt.ramp("red")
	var b := KitBuf.new(9, 11)
	b.rect(1, 0, 7, 11, KitArt.ink()).rect(0, 1, 9, 9, KitArt.ink())
	b.rect(1, 1, 7, 9, r[2]).rect(1, 1, 7, 1, r[4]).rect(1, 9, 7, 1, r[1])
	return b.grid(GLY[name], {"w": KitArt.WHITE if f % 2 == 1 else r[4]}, 2, 2)


## A DEPRECATED's warning triangle (9 x 9, its own ink rim): bone with a red mark.
static func warntri(f: int) -> KitBuf:
	return KitBuf.new(9, 9).grid(["....k....", "...kbk...", "...kbk...", "..kbrbk..", "..kbrbk..", ".kbbrbbk.", ".kbbbbbk.", "kbbbrbbbk", "kkkkkkkkk"],
		{"k": KitArt.ink(), "b": KitArt.WHITE if f % 2 == 1 else KitArt.c("bone", 3), "r": KitArt.c("red", 2)})


## The blinking caret (4 x 13 with its ink rim).
static func caret() -> KitBuf:
	return KitBuf.new(4, 13).rect(0, 0, 4, 13, KitArt.ink()).rect(1, 1, 2, 11, KitArt.c("bone", 4))


## A MERGE CONFLICT's half that is gone and may come back: the half's rows, every other one, dim.
static func lost_half(flip: bool) -> KitBuf:
	var v := KitArt.ramp("violet")
	var src := KitArt.sprite("mergehalf", 0, false, flip)
	return src.mapped(func(c: Color, _x: int, y: int) -> Color:
		if c.a <= 0.0 or y % 2 == 1:
			return Color(1, 1, 1, 0)
		return v[1] if c.get_luminance() < 0.5 else v[3])


# --- REVERT's mark ----------------------------------------------------------------------------------

## An arrow that turns back on itself, in the tell's red (`w` x `h`): for the minimap cell and
## Anticipation's door plate.
static func revert_mark(w: int, h: int) -> KitBuf:
	var b := KitBuf.new(w, h)
	var r := KitArt.ramp("red")
	var top := 2
	var bot := h - 2
	var right := w - 2
	b.rect(1, top, right - 1, 1, r[3]).rect(right - 1, top, 1, bot - top, r[3]).rect(3, bot - 1, right - 3, 1, r[3])
	b.rect(1, top + 1, right - 1, 1, r[2]).rect(right, top + 1, 1, bot - top - 1, r[2])
	# The head, pointing back (left) at the top.
	b.put(0, top, r[4]).put(1, top - 1, r[3]).put(2, top - 2, r[3]).put(1, top + 1, r[3]).put(2, top + 2, r[3]).put(2, top - 1, r[4]).put(2, top + 1, r[3])
	return b


# --- the room ---------------------------------------------------------------------------------------

## A colour of the board's kit as the source wears it: the floor ramp in editor dark, the brick
## ramp in gutter grey (`face`: the darker steps of a north face), the gold ramp in mint.
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("source", i)
		"brick":
			return KitArt.c("gutter", i) if face else (KitArt.WHITE if i == 4 else KitArt.c("gutter", i + 1))
		"gold":
			return KitArt.c("mint", i)
	return c


## A board tile in the source's colours (kept).
static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, face))
	_tiles[name] = b
	return b


## The room's code lines: [{y, x0, x1, diff (0 none, 1 added, 2 removed), words: [[x, w, ramp,
## bright]]}] in art px; a blank line has no words. Two text rows a tile, from the hashes of the
## row and the room's salt only.
static func lines(cols: int, rows: int, salt: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var x1 := (cols - 1) * T
	for r in range(2, rows - 1):
		for half in 2:
			var ly := r * T + 3 + half * 8
			var hh := KitArt.hash3(r + salt * 131, half, 31)
			var ind := (hh % 4) * 8
			var lx := T + 8 + ind
			var d := hh % 11
			var line := {"y": ly, "x0": lx, "x1": lx, "diff": 1 if d == 0 else (2 if d == 1 else 0), "words": []}
			out.append(line)
			if hh % 7 == 3 or (hh >> 3) % 3 == 1:
				continue   # a blank line
			var maxw := (cols - 2) * T - 30 - ind
			var end := lx + 40 + (hh >> 4) % maxi(20, maxw - 40)
			var n := 0
			while lx < end and n < 14:
				var w := 3 + KitArt.hash3(r * 2 + half, n, 8 + salt) % 14
				if lx + w > x1 - 8:
					break
				(line["words"] as Array).append([lx, w, SYN[KitArt.hash3(r + salt, n + half * 20, 3) % SYN.size()], n % 3 == 0])
				lx += w + 3
				n += 1
			line["x1"] = lx
	return out


## Where the caret stands in this room (art px, its top-left): after the last word of one of the
## room's code lines, picked by the salt. Vector2i(-1, -1): no line to stand on.
static func caret_spot(cols: int, rows: int, salt: int) -> Vector2i:
	var with: Array[Dictionary] = []
	for l in lines(cols, rows, salt):
		if not (l["words"] as Array).is_empty() and int(l["y"]) > 3 * T and int(l["y"]) < (rows - 2) * T:
			with.append(l)
	if with.is_empty():
		return Vector2i(-1, -1)
	var l: Dictionary = with[posmod(salt, with.size())]
	return Vector2i(int(l["x1"]) + 1, int(l["y"]) - 6)


## An interior block: a folded region of code, a pale slab with its fold marks and a few dim lines.
static func block(tw: int, thh: int) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var th := h - T
	var u := KitArt.ramp("gutter")
	var b := KitBuf.new(w, h)
	b.rect(0, 0, w, th, KitArt.ink()).rect(1, 1, w - 2, th - 1, u[1])
	b.rect(1, 1, w - 2, 1, u[3]).rect(1, 1, 1, th - 1, u[2]).rect(w - 2, 2, 1, th - 2, u[0]).rect(2, th - 1, w - 3, 1, u[0])
	for y in range(5, th - 3, 5):
		var hh := KitArt.hash3(y, tw, 13)
		b.rect(5, y, 2, 2, KitArt.c("mint", 2)).rect(9 + (hh % 3) * 4, y, mini(w - 20, 8 + hh % 17), 1, u[3])
	b.rect(0, th, w, T, KitArt.ink()).rect(1, th, w - 2, T - 1, u[0]).rect(1, th, w - 2, 1, u[2])
	# The fold: "{ ... }" on the face.
	var mid := w / 2
	b.rect(mid - 7, th + 5, 1, 6, u[3]).rect(mid - 6, th + 4, 2, 1, u[3]).rect(mid - 6, th + 11, 2, 1, u[3])
	b.rect(mid + 6, th + 5, 1, 6, u[3]).rect(mid + 4, th + 4, 2, 1, u[3]).rect(mid + 4, th + 11, 2, 1, u[3])
	for i in 3:
		b.rect(mid - 3 + i * 3, th + 8, 1, 1, KitArt.c("mint", 2))
	return b


## A whole room in THE SOURCE, the same layout as KitArt.room.
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var u := KitArt.ramp("gutter")
	var f := KitArt.ramp("source")
	var i0 := KitArt.ink()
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
	var mc := KitArt.door_col(cols)
	var mr := KitArt.door_row(rows)
	var n_span := Vector2i(mc * T - 6, mc * T + 38) if "n" in doors else Vector2i(-1, -1)
	var s_span := Vector2i(mc * T - 6, mc * T + 38) if "s" in doors else Vector2i(-1, -1)
	var w_span := Vector2i(mr * T - 6, mr * T + 38) if "w" in doors else Vector2i(-1, -1)
	var e_span := Vector2i(mr * T - 6, mr * T + 38) if "e" in doors else Vector2i(-1, -1)
	# The code: diff rows under the lines, then the words, then the indent guides.
	var fw := (cols - 2) * T
	for l in lines(cols, rows, salt):
		var ly := int(l["y"])
		match int(l["diff"]):
			1:
				b.tint(T, ly - 2, fw, 7, KitArt.alpha(KitArt.c("mint", 0), 0.55))
				b.rect(T + 5, ly, 3, 1, KitArt.c("mint", 2)).rect(T + 6, ly - 1, 1, 3, KitArt.c("mint", 2))
			2:
				b.tint(T, ly - 2, fw, 7, KitArt.alpha(KitArt.c("brick", 0), 0.6))
				b.rect(T + 5, ly, 3, 1, KitArt.c("brick", 2))
		for q: Array in l["words"]:
			var col: Array = KitArt.ramp(String(q[2]))
			b.rect(int(q[0]), ly, int(q[1]), 2, col[1])
			if bool(q[3]):
				b.rect(int(q[0]), ly, int(q[1]), 1, col[2])
	for i in 3:
		for y in range(2 * T + 6, y1, 4):
			b.put(T + 14 + i * 8, y, f[3])
	# The west lip: the gutter's line numbers. The east lip: the scroll map and its viewport.
	var ln := 10 + posmod(salt, 60)
	for y in range(2 * T + 2, y1 - 6, 8):
		if not (y > w_span.x - 4 and y < w_span.y):
			KitArt.digits(b, str(ln), 3, y, u[3])
		ln += 1
	for y in range(2 * T + 2, y1 - 2, 2):
		if not (y > e_span.x and y < e_span.y):
			b.rect(x1 + 4, y, 2 + KitArt.hash3(y, 6, 6 + salt) % 7, 1, KitArt.c("mint", 2) if KitArt.hash3(y, 2, 2 + salt) % 9 == 0 else u[1])
	var vy := 3 * T
	if not (vy + 24 > e_span.x and vy < e_span.y):
		b.tint(x1 + 3, vy, 10, 24, Color(1, 1, 1, 0.18))
	for x in range(T + 4, x1 - 8, 2):
		if not (x > s_span.x and x < s_span.y) and KitArt.hash3(x, 8, 8 + salt) % 5 != 0:
			b.rect(x, y1 + 8, 1, 2, u[1])
	# The north face: the tab bar.
	for x in range(T, x1):
		if x > n_span.x and x < n_span.y:
			continue
		b.put(x, T, KitArt.WHITE).rect(x, T + 1, 1, 13, u[2]).rect(x, T + 14, 1, 2, u[0])
	for q: Array in tabs(cols, doors):
		var tx: int = q[0]
		var w2: int = q[1]
		var s: String = q[2]
		var act := int(q[3]) == 1
		b.rect(tx, T + 3, w2, 13, i0).rect(tx + 1, T + 4, w2 - 2, 12, f[1] if act else u[1])
		if act:
			b.rect(tx + 1, T + 4, w2 - 2, 1, KitArt.c("cyan", 3))
		KitArt.text(b, s, tx + 4, T + 6, KitArt.c("bone", 4) if act else u[3])
		b.rect(tx + w2 - 6, T + 9, 2, 2, KitArt.c("bone", 2) if act else u[2])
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
			b.rect(cx, y1, 4, 6, i0).rect(cx + 1, y1 + 1, 1, 4, u[4]).rect(cx + 2, y1 + 1, 1, 4, u[2])
	for side: String in ["w", "e"]:
		if side in doors:
			var lx := 10 if side == "w" else x1
			for cy: int in [mr * T - 4, mr * T + 32]:
				b.rect(lx, cy, 6, 4, i0).rect(lx + 1, cy + 1, 4, 1, u[4]).rect(lx + 1, cy + 2, 4, 1, u[2])
	return b


## The tab bar's tabs: [x, width, name, n] each (n: its place in the bar, the second one active),
## off the north door. M150: the open files take the bar's left half (were all of it), so its right
## end is bare face for the room's status plate and the stage's wall details (KitLive.wall_bits).
static func tabs(cols: int, doors: Array) -> Array:
	var x1 := (cols - 1) * T
	var mc := KitArt.door_col(cols)
	var n_span := Vector2i(mc * T - 6, mc * T + 38) if "n" in doors else Vector2i(-1, -1)
	var out: Array = []
	var tx := T + 4
	var n2 := 0
	while tx < mini(x1 - 50, cols * T / 2 - 20):
		var s := TABS[n2 % TABS.size()]
		var w2 := KitArt.text_width(s) + 12
		if not (tx + w2 > n_span.x and tx < n_span.y):
			out.append([tx, w2, s, n2])
		tx += w2 + 2
		n2 += 1
	return out


## Where the tab bar's last tab ends (art px; T + 4 with none).
static func tabs_end(cols: int, doors: Array) -> int:
	var end := T + 4
	for q: Array in tabs(cols, doors):
		end = maxi(end, int(q[0]) + int(q[1]))
	return end


## Dresses a baked source room in place: the stage's floor props (StageRoom.props: they block the
## way) as comment slabs and breakpoint posts. No red in props. Returns no racks.
static func dress(g: KitBuf, _cols: int, _rows: int, props: Array, _salt: int, _kind: String) -> Array[int]:
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## A source floor prop by the stage's kind, in the same footprint as stage 1's: a crate is a
## comment slab (a mint "#" and two dim lines), a canister a breakpoint post (a lamp in the
## canister's colour).
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var u := KitArt.ramp("gutter")
	var m := KitArt.ramp("mint")
	if kind.begins_with("crate"):
		g.tint(x + 2, y + 15, 17, 3, KitArt.SHADE)
		g.rect(x, y - 3, 17, 20, KitArt.ink()).rect(x + 1, y - 2, 15, 18, u[0]).rect(x + 1, y - 2, 15, 1, u[2])
		# "#"
		g.rect(x + 3, y + 2, 5, 1, m[2]).rect(x + 3, y + 4, 5, 1, m[2]).rect(x + 4, y + 1, 1, 5, m[2]).rect(x + 6, y + 1, 1, 5, m[2])
		g.rect(x + 10, y + 3, 4, 1, m[1] if kind == "crate" else KitArt.c("cyan", 2))
		g.rect(x + 3, y + 9, 10, 1, u[2]).rect(x + 3, y + 12, 7, 1, u[2])
		return
	var lamp: Array = KitArt.ramp("cyan" if kind == "can_cyan" else ("orange" if kind == "can_orange" else "mint"))
	g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
	g.rect(x, y + 1, 10, 14, KitArt.ink()).rect(x + 1, y + 2, 8, 12, u[1]).rect(x + 1, y + 2, 8, 1, u[3])
	g.disc(x + 4.5, y + 7.5, 2.6, KitArt.ink()).disc(x + 4.5, y + 7.5, 1.7, lamp[3])
	g.rect(x + 2, y + 12, 6, 1, u[0])
