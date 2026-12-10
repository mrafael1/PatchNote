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
	"glyph_semi": 2, "glyph_open": 2, "glyph_close": 2, "warntri": 2}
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
	var tx := T + 4
	var n2 := 0
	while tx < x1 - 50:
		var s := TABS[n2 % TABS.size()]
		var w2 := KitArt.text_width(s) + 12
		if not (tx + w2 > n_span.x and tx < n_span.y):
			var act := n2 == 1
			b.rect(tx, T + 3, w2, 13, i0).rect(tx + 1, T + 4, w2 - 2, 12, f[1] if act else u[1])
			if act:
				b.rect(tx + 1, T + 4, w2 - 2, 1, KitArt.c("cyan", 3))
			KitArt.text(b, s, tx + 4, T + 6, KitArt.c("bone", 4) if act else u[3])
			b.rect(tx + w2 - 6, T + 9, 2, 2, KitArt.c("bone", 2) if act else u[2])
		tx += w2 + 2
		n2 += 1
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
