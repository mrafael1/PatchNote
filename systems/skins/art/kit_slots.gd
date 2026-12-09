class_name KitSlots
extends RefCounted
## M78a (PLAN 0.17, v16 "position is the combo") and M83 (v18 combo snap, owner 2026-12-05): the
## tower's combo art, the approved mockup (.check/mockups/v18 combo_link.js, round 3) ported.
##   - Puzzle teeth on every widget (M83, they replace M78a's bare pin headers and the black jumper
##     with its LED): copper teeth on a widget's top and bottom edges, built in the 13-row gap,
##     never in the 64 x 44 widget. A half is 1 carriage row (the gap row touching the frame; at
##     OVERCLOCK the case's own ink row) + 3 tooth rows. The bottom edge has 5 tapered KNOBS
##     (6 / 6 / 4 px, tip down), the top edge 4 shouldered PEGS between them (6 / 4 / 4, tip up), so a
##     widget's bottom is the negative of the next one's top. Open: calm dark copper with a 1 px ink
##     outline. Meshed (a combo): the two halves' tooth rows coincide, the air between the teeth is a
##     1 px ink seam, the upper half lit ("hi"), the lower in shadow ("lo"). A firing source's half
##     lights in its module's colour. Runs and the full card look like a pair (owner change).
##   - Evolve's conduit (9 x 13 at CONDUIT_X): an ink strip with 3 copper emitter pins on Evolve's
##     lip, a dark recessed bus, a receiving port (ink lip, copper rim) on the target's top edge,
##     3 FORGE-orange chevrons inside (orange + copper only, no gold).
##   - the swap preview's lime ghost (a seam that would form) and red X (one that would break), the
##     combo name tags, the lime corner fold on Evolve's target, and the bend of a moved module's
##     traces and tubes (chips, bays and pips never move).
## Presentation only: every function takes plain values and returns pixels.

const GAP_H := 13
const CONDUIT_X := KitTower.UX + 28   ## the conduit's left: x 30..38
const FOLD: Array[String] = ["kLLLLL", ".kLLLl", "..kLLl", "...kLl", "....kl", ".....k"]
const FOLD_AT := Vector2i(57, 1)        ## the fold's top-left on the widget (its top-right corner)
## M82 (v17): on an overclocked widget, inside the tube and the 1 px inset ring (content box x 3..60, y 3..).
const FOLD_AT_OC := Vector2i(55, 3)   ## FOLD_AT moved in by the 2 px tube

# --- M83: the teeth (tower art px) -------------------------------------------------------------
const TBX0 := 6     ## the tooth band with its 1 px ink caps: x 6..61 (56 px, centred on x 33.5)
const TBX1 := 61
## M97 (owner 2026-12-09: two pixels floated off a prototype's top teeth): a V0.1 perfboard's top
## row ends at tower x 59 (its top-right corner is bevelled), so its top carriage ends there too.
const PROTO_TOP_X1 := 59
const CX := 34      ## the band's centre pixel pair is x 33..34
const KNOB: Array[float] = [9.5, 21.5, 33.5, 45.5, 57.5]   ## bottom edge, pitch 12
const PEG: Array[float] = [15.5, 27.5, 39.5, 51.5]         ## top edge, between the knobs
const KH: Array[int] = [3, 3, 2]   ## knob half widths per tooth row, root to tip (6 / 6 / 4 px)
const PH: Array[int] = [2, 2, 3]   ## peg half widths per tooth row, tip to root (4 / 4 / 6 px)
const JOIN := 8        ## a pair's joint closes 8 rows (4 each way): carriage + 3 meshed rows + carriage
const JOIN_RUN := 7    ## option C: in a block of 3+ widgets each joint meshes 2 of 3 tooth rows (6-row seam)
const MESH_D := 6      ## carriages this close or closer: the teeth overlap, the seam fills with ink
const OPEN_D := 12     ## carriages of an open gap (13 rows)
const DOWN_MAX := 4    ## a block's top module moves down 4 at most (its traces sit 2 rows over its chip bay)
const BEND_UP := 5     ## a moved module's lines jog up to 5 rows up (clear of the pips of the bay above)...
const BEND_DN := 2     ## ...and 2 down (its chip bay starts right under them); OC tubes never jog down
const JW := 68         ## a joint buffer's width: tower x 0..67, drawn at x 0
const TAG_X := 102     ## a name tag outside the tower: its pointer at x 102, the box from x 104
const TAG_IN_X := 42   ## a hover tag in a fight: over the tower, as before
## The bend strip: tower x BEND_X0.., from BEND_TOP rows over the unit's top (it holds the traces,
## the jumper wires or the tubes, never the bay: the bay starts 16 rows under the unit's top).
const BEND_X0 := 61
const BEND_W := 34
const BEND_TOP := 6
const BEND_H := 22


## M94.1: a tooth's ramp in its partner's colour (`full` its five steps). Matched ("hi") the ramp
## is whole: body `full[3]`, the inner highlight pixel `full[4]`. M94.4 (owner: never a dull grey):
## at rest the three steps an open tooth uses (shade, body, the lit tip pixel) are the palette's
## own steps 1, 2, 3, one down from matched and as saturated (M94.1 dimmed them by HSV: grey).
## M99.1 (owner 2026-12-09: "colors on resting modules can be close, orange / red and blue /
## green / violet"): the step-1 shade goes (red and orange, cyan, violet and mint are near the
## same dark there); at rest a tooth is steps 2, 2, 3, its most saturated, where the hues part.
static func pin_ramp(full: Array, rest: bool) -> Array:
	if not rest:
		return full
	return [full[2], full[2], full[3], full[3], full[4]]


static func _ramp_of(h: Dictionary) -> Array:
	var pin := String(h.get("pin", ""))
	if pin != "":
		# M95: `pin` is the edge's colour itself (a ramp's name), not a partner module.
		return pin_ramp(KitArt.ramp(pin), String(h.get("tone", "open")) == "open")
	var r: Array = KitArt.ramp(String(h.get("ramp", "orange")))
	if bool(h.get("dim", false)):
		return [r[0], r[0], r[1], r[2], r[3]]
	return r


## A half's cache key (joint() reads: oc, tone open / hi / lo, ramp, dim, white, flare, outer, lit).
static func half_key(h: Dictionary) -> String:
	if h.is_empty():
		return "-"
	return "%d%s%s%d%d%d%d%d%s" % [int(h.get("oc", false)), String(h.get("tone", "open")).left(1), String(h.get("ramp", "orange")),
		int(h.get("dim", false)), int(h.get("white", false)), int(h.get("flare", false)), int(h.get("outer", false)), int(h.get("lit", false)),
		String(h.get("pin", ""))] + ("|%d" % int(h["x1"]) if h.has("x1") else "")


## The tooth spans of one row (x0..x1, tower x): knobs on a widget's bottom edge (`upper`: the
## upper widget's half), pegs on its top edge.
static func spans(upper: bool, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var hw: int = (KH if upper else PH)[r]
	for c: float in (KNOB if upper else PEG):
		var lo := maxi(TBX0 + 1, int(c - hw + 0.5))
		var hi := mini(TBX1 - 1, int(c + hw - 0.5))
		if hi >= lo:
			out.append(Vector2i(lo, hi))
	return out


## Every tooth cell of a half whose carriage is row `y0`: [x, y, row (0 root of a knob / tip of a
## peg), span x0, span x1].
static func _cells(upper: bool, y0: int) -> Array:
	var out: Array = []
	for r in 3:
		var y := y0 + 1 + r if upper else y0 - 3 + r
		for sp: Vector2i in spans(upper, r):
			for x in range(sp.x, sp.y + 1):
				out.append([x, y, r, sp.x, sp.y])
	return out


## A tooth's colour (light from the top left). Open: body O1 with an O0 shade, the 1-row tip O2 on
## its lit pixel. "hi" (the seated upper half or a firing half): O4 / O3 / O2. "lo" (the seated
## lower half): O2 / O1, tip O1. A seated knob tip never shows the lower carriage's colour.
static func tooth_col(upper: bool, tone: String, r_: Array, white: bool, r: int, x: int, lo: int, hi: int) -> Color:
	var tip := (r == 2) if upper else (r == 0)
	if tip and white:
		return Color.WHITE
	var l := x == lo
	var h := x == hi
	if tone == "hi":
		if (r < 2) if upper else (r > 0):
			return r_[4] if l else (r_[2] if h else r_[3])
		return r_[3] if l else r_[2]
	if tone == "lo":
		return r_[1] if tip else (r_[2] if l else r_[1])
	if upper:
		return (r_[0] if h else r_[1]) if r < 2 else (r_[2] if l else r_[1])
	return (r_[2] if l else r_[1]) if tip else (r_[0] if h else r_[1])


## One joint, JW x (d + 1): the upper widget's bottom half `u` with its carriage on row 0, the lower
## widget's top half `l` with its carriage on row d (either may be {}: a lone edge). d 12 is an open
## 13-row gap; d <= MESH_D the teeth overlap and the seam between them is ink. A half: {oc (the
## case's ink row is the carriage: drawn only lit), tone, ramp (colour name; "orange" = copper),
## dim (one step down: a fading flash), white (white tips: the slam, a flash), flare (the carriage
## 2 px longer each side: the slam), outer (no outline past the tips: bay 0's top under the rail),
## lit (a firing half)}.
static func joint(d: int, u: Dictionary, l: Dictionary) -> KitBuf:
	var g := KitBuf.new(JW, d + 1)
	if not u.is_empty() and not l.is_empty() and d <= MESH_D:
		g.rect(TBX0, 1, TBX1 - TBX0 + 1, d - 1, KitArt.ink())
	else:
		if not u.is_empty():
			_outline(g, true, 0, u)
		if not l.is_empty():
			_outline(g, false, d, l)
	if not u.is_empty():
		_rail(g, true, 0, u)
	if not l.is_empty():
		_rail(g, false, d, l)
	if not u.is_empty():
		_tabs(g, true, 0, u)
	if not l.is_empty():
		_tabs(g, false, d, l)
	return g


static func _outline(g: KitBuf, upper: bool, y0: int, h: Dictionary) -> void:
	var cells := _cells(upper, y0)
	var mine := {}
	for c: Array in cells:
		mine[Vector2i(c[0], c[1])] = true
	var dir := 1 if upper else -1
	var outer := bool(h.get("outer", false))
	var k := KitArt.ink()
	for c: Array in cells:
		var near: Array[Vector2i] = [Vector2i(c[0] - 1, c[1]), Vector2i(c[0] + 1, c[1])]
		if not outer:
			near.append(Vector2i(c[0], c[1] + dir))
		for n: Vector2i in near:
			if not mine.has(n) and not g.filled(n.x, n.y):
				g.put(n.x, n.y, k)


static func _rail(g: KitBuf, upper: bool, y: int, h: Dictionary) -> void:
	var r := _ramp_of(h)
	var hi_tone := String(h.get("tone", "open")) == "hi"
	var c: Color = r[2] if hi_tone else r[1]
	if bool(h.get("oc", false)):
		# The case's ink row is the carriage; a firing half tints it (the pump's housing px stay).
		if bool(h.get("lit", false)):
			if upper:
				g.rect(2, y, 64, 1, c)
			else:
				g.rect(2, y, 53, 1, c).rect(58, y, 8, 1, c)
		return
	var fl := 2 if bool(h.get("flare", false)) else 0
	var a := maxi(1, TBX0 - fl)
	var b := mini(66, TBX1 + fl)
	if h.has("x1"):
		b = mini(b, int(h["x1"]))   # M97: the carriage stops where the housing's top row does
	g.rect(a, y, b - a + 1, 1, c).put(a + 1, y, r[3] if hi_tone else r[2]).put(a, y, KitArt.ink()).put(b, y, KitArt.ink())


static func _tabs(g: KitBuf, upper: bool, y0: int, h: Dictionary) -> void:
	var r := _ramp_of(h)
	var tone := String(h.get("tone", "open"))
	var white := bool(h.get("white", false))
	for c: Array in _cells(upper, y0):
		g.put(c[0], c[1], tooth_col(upper, tone, r, white, c[2], c[0], c[3], c[4]))


## The swap preview, would link: the dashed bright lime footprint of the 5-row seam that would form
## (56 px, dashes mirrored about the band's centre) and a lime +. 56 x 7, the box on rows 1..5;
## drawn at (TBX0, the box's top - 1).
static func ghost() -> KitBuf:
	var w := TBX1 - TBX0 + 1
	var g := KitBuf.new(w, 7)
	var per: Array[Vector2i] = []
	for i in range(w / 2, w):
		per.append(Vector2i(i, 1))
	for i in range(1, 5):
		per.append(Vector2i(w - 1, 1 + i))
	for i in range(w - 2, -1, -1):
		per.append(Vector2i(i, 5))
	for i in range(3, 0, -1):
		per.append(Vector2i(0, 1 + i))
	for i in range(0, w / 2):
		per.append(Vector2i(i, 1))
	var n := per.size()
	var lime := KitArt.c("lime", 4)
	for j in n:
		if mini(j, n - 1 - j) % 4 < 2:
			g.put(per[j].x, per[j].y, lime)
	var cx := CX - TBX0
	var k := KitArt.ink()
	g.rect(cx - 4, 2, 8, 3, k).rect(cx - 2, 0, 4, 7, k)
	g.rect(cx - 3, 3, 6, 1, KitArt.c("lime", 3)).rect(cx - 1, 1, 2, 5, KitArt.c("lime", 3))
	return g


## The swap preview, would break: today's red X with an amber core over the seam, 12 x 9 (drawn at
## x 28, the seam's centre row - 4).
static func crack() -> KitBuf:
	var g := KitBuf.new(12, 9)
	var k := KitArt.ink()
	g.rect(1, 0, 10, 9, k).rect(0, 1, 12, 7, k)
	for i in 7:
		g.put(2 + i, 1 + i, KitArt.c("red", 3)).put(9 - i, 1 + i, KitArt.c("red", 3))
	g.rect(5, 3, 2, 3, KitArt.c("orange", 3)).rect(5, 4, 2, 1, KitArt.c("orange", 4))
	return g


## M83: a combo's name in an ink tag (13 rows; ink outline, bevel), `col` its text. `struck`: a
## line through it (a combo the drop would lose). `pointer`: a 3-row ink pointer on its left (the
## tag outside the tower, beside the seam's row 6).
static func tag(name: String, col: Color, struck := false, pointer := false) -> KitBuf:
	var tw := KitArt.text_width(name)
	var w := tw + 6
	var px := 2 if pointer else 0
	var g := KitBuf.new(w + px, GAP_H)
	var k := KitArt.ink()
	if pointer:
		g.put(0, 6, k).rect(1, 5, 1, 3, k)
	g.rect(px, 0, w, GAP_H, k).rect(px + 1, 1, w - 2, GAP_H - 2, KitArt.c("ink", 1)).rect(px + 1, 1, w - 2, 1, KitArt.c("ink", 2))
	KitArt.text(g, name, px + 3, 2, col)
	if struck:
		g.rect(px + 2, 6, tw + 2, 1, col)
	return g


## M83: a moved module's lines bend toward it. `src` is the strip as drawn with the module at home
## (BEND_W x BEND_H, its left at tower x BEND_X0, its row BEND_TOP the unit's top): the traces, the
## jumper wires or the tubes. `oc`: tubes (their collar x 67..68 rides with them; they never jog
## down). `d` the module's offset (art px, + down). Returns only the pixels that change. Up to 4
## rows the whole bundle bends as one parallel ribbon from one shared column; past that a mitred L
## per line, its columns stepped right going up the bundle, so no line crosses another.
static func bend(src: KitBuf, oc: bool, d: int) -> KitBuf:
	var s := clampi(d, -BEND_UP, 0 if oc else BEND_DN)
	var dst := src.copy()
	if s != 0:
		_bend_into(src, dst, oc, s)
	var out := KitBuf.new(src.w, src.h)
	for y in src.h:
		for x in src.w:
			var c := dst.at(x, y)
			if c.to_rgba32() != src.at(x, y).to_rgba32():
				out.put(x, y, c)
	return out


static func _is_board(c: Color) -> bool:
	return c.to_rgba32() == KitArt.c("mint", 0).to_rgba32() or c.to_rgba32() == KitArt.BOARD_SPECK.to_rgba32() or c.a == 0.0


static func _bend_into(src: KitBuf, g: KitBuf, oc: bool, s: int) -> void:
	var bd := KitArt.c("mint", 0)
	var k := KitArt.ink()
	var y_a := BEND_TOP + 1
	var y_b := BEND_TOP + 15
	var xs := (69 if oc else 66) - BEND_X0
	var sg := 1 if s > 0 else -1
	if oc:
		var band: Array[int] = []
		for y in range(y_a, y_b + 1):
			if src.at(67 - BEND_X0, y).to_rgba32() == k.to_rgba32():
				band.append(y)
		for y in band:
			g.rect(67 - BEND_X0, y, 2, 1, bd)
		for y in band:
			g.rect(67 - BEND_X0, y + s, 2, 1, k)
	# The lines leaving the module, read at x 70: runs of non-board rows.
	var lx := 70 - BEND_X0
	var lines: Array = []
	var y := y_a
	while y <= y_b:
		if not _is_board(src.at(lx, y)):
			var a := y
			while y <= y_b and not _is_board(src.at(lx, y)):
				y += 1
			lines.append({"y": a, "n": y - a})
		else:
			y += 1
	var small := absi(s) <= 4
	var j0 := (70 if oc else 69) - BEND_X0
	var jj := j0
	for i in range(lines.size() - 1, -1, -1):
		lines[i]["j"] = j0 if small else jj
		jj += int(lines[i]["n"]) + 1
	for ln: Dictionary in lines:
		var n := int(ln["n"])
		var sh := small or absi(s) < n
		var x_end := (int(ln["j"]) + absi(s) - 1) if sh else (int(ln["j"]) + n - 1)
		g.rect(xs, int(ln["y"]), x_end - xs + 1, n, bd)
	for ln: Dictionary in lines:
		var y0 := int(ln["y"])
		var n := int(ln["n"])
		var j := int(ln["j"])
		# The cross-section: per row the most common colour along the straight run.
		var p: Array[Color] = []
		for r in n:
			var cnt := {}
			var best := src.at(xs, y0 + r)
			var bn := 0
			for x in range(xs, j + n):
				var c := src.at(x, y0 + r)
				var key := c.to_rgba32()
				cnt[key] = int(cnt.get(key, 0)) + 1
				if int(cnt[key]) > bn:
					bn = int(cnt[key])
					best = c
			p.append(best)
		if small or absi(s) < n:
			for x in range(xs, j + absi(s)):
				var o := s if x < j else s - sg * (x - j + 1)
				for r in n:
					g.put(x, y0 + o + r, src.at(x, y0 + r) if x < j else p[r])
			continue
		for x in range(xs, j):
			for r in n:
				g.put(x, y0 + s + r, src.at(x, y0 + r))
		var top := mini(y0, y0 + s)
		var bot := maxi(y0, y0 + s)
		for yy in range(top + n, bot):
			for q in n:
				g.put(j + q, yy, p[q])
		for r in n:
			for q in n:
				if s > 0:
					g.put(j + q, y0 + r, p[mini(q, r)]).put(j + q, y0 + s + r, p[maxi(q, r)])
				else:
					var aa: Color = p[r] if q + r < n - 1 else p[q]
					var bb: Color = p[q] if q + r < n - 1 else p[r]
					g.put(j + q, y0 + s + r, aa).put(j + q, y0 + r, bb)


## Evolve's conduit (9 x 13): `lit` the chevron lit now (0 top .. 2 bottom; -1 all steady, the
## reduce_flashing look), `flash` the 1-2 frames of an evolution (white over orange).
static func conduit(lit: int, flash: bool) -> KitBuf:
	var g := KitBuf.new(9, GAP_H)
	var k := KitArt.ink()
	var cu := KitArt.ramp("orange")
	var o := KitArt.ramp("orange")
	g.rect(0, 0, 9, 1, k)
	for px: int in [2, 4, 6]:
		g.put(px, 1, Color.WHITE if flash else cu[4]).put(px, 2, Color.WHITE if flash else cu[2])
	g.rect(1, 1, 1, 10, k).rect(7, 1, 1, 10, k)
	g.rect(2, 3, 5, 8, o[4] if flash else KitArt.c("ink", 0))
	g.rect(2, 3, 5, 1, Color.WHITE if flash else KitArt.c("ink", 1))
	for c in 3:
		var cy := 4 + c * 2 + (c - 1 if c > 0 else 0)
		var col: Color = Color.WHITE if flash else (o[3] if lit < 0 else (o[4] if c == lit else o[1]))
		g.put(3, cy, col).put(5, cy, col).put(4, cy + 1, col)
		if not flash and lit >= 0 and c == lit:
			g.put(4, cy, o[3])
	g.rect(0, 11, 9, 2, k)
	g.rect(2, 11, 5, 1, Color.WHITE if flash else cu[1]).put(2, 11, cu[3]).put(6, 11, cu[3])
	return g


## The lime corner fold on Evolve's target (6 x 6, the widget's top-right corner).
static func fold() -> KitBuf:
	var g := KitBuf.new(6, 6)
	g.grid(FOLD, {"k": KitArt.ink(), "L": KitArt.c("lime", 4), "l": KitArt.c("lime", 3)})
	return g


## The combo's name in one ink tag (13 rows; M78a's, kept for the font check).
static func name_tag(name: String) -> KitBuf:
	var w := KitArt.text_width(name)
	var g := KitBuf.new(w + 5, GAP_H)
	g.rect(0, 0, w + 5, GAP_H, KitArt.ink()).rect(1, 1, w + 3, GAP_H - 2, KitArt.c("ink", 1)).rect(1, 1, w + 3, 1, KitArt.c("ink", 3))
	KitArt.text(g, name, 3, 2, KitArt.c("bone", 4))
	return g
