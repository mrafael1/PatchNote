class_name KitSlots
extends RefCounted
## M78a (PLAN 0.17, v16 "position is the combo"): the tower's coupler art, the approved mockup
## (.check/mockups/v15 slots_base.js) ported. Everything sits in the 13-row gap between two
## widgets (rows 0..12 of the gap; row 0 the upper widget's lip side, row 12 the lower one's):
##   - the coupler (12 x 13, its left at tower x GAP_X): two 4-pin headers (dark metal pins, 1 x 2)
##     on the facing lips, and when two touching modules link, ONE PCB jumper for every module,
##     state and tag: a black housing 12 x 7, 4 copper contacts (copper, never gold: gold means
##     maxed) and a 2 x 2 LED, dim lime. States: open, formed, the form's two frames, the LED
##     blink / flare, the break's two frames, the swap preview's bright lime dashed outline and
##     its would-break red X with an amber core.
##   - Evolve's conduit (9 x 13 at CONDUIT_X): an ink strip with 3 copper emitter pins on Evolve's
##     lip, a dark recessed bus, a receiving port (ink lip, copper rim) on the target's top edge,
##     3 FORGE-orange chevrons inside (orange + copper only, no gold).
##   - the lime corner fold on Evolve's target, the combo's name tag (mouse resting on a jumper).
## Presentation only: every function takes plain values and returns pixels.

const GAP_H := 13
const GAP_X := KitTower.UX + 26   ## the coupler's left (tower art px): x 28..39, centred on the widget (M82: +1 with the unit)
const CONDUIT_X := KitTower.UX + 28   ## the conduit's left: x 30..38
const PINS: Array[int] = [2, 4, 7, 9]   ## the 4 pin columns, coupler-local (two each side of the LED)
const FOLD: Array[String] = ["kLLLLL", ".kLLLl", "..kLLl", "...kLl", "....kl", ".....k"]
const FOLD_AT := Vector2i(57, 1)        ## the fold's top-left on the widget (its top-right corner)
## M82 (v17): on an overclocked widget, inside the tube and the 1 px inset ring (content box x 3..60, y 3..).
const FOLD_AT_OC := Vector2i(55, 3)   ## FOLD_AT moved in by the 2 px tube

const COUPLER_STATES: Array[String] = ["open", "formed", "blink", "flare", "form1", "form2", "retract1", "retract2",
	"dash", "crack"]


## The coupler in state `st` (one of COUPLER_STATES), 12 x 13:
##   open      the two bare headers (no link)
##   formed    the jumper seated, its LED dim
##   blink     seated, the LED lit (the snap's blink; the reduce_flashing fire: lit 0.3 s)
##   flare     seated, the LED white (the spark passing)
##   form1/2   the jumper coming down, 2 px then 1 px high (the halves sliding together)
##   retract1  the jumper popping off, 3 px high, its LED dark
##   retract2  bare headers and two dull bits falling
##   dash      the swap preview: a link would form here (bright lime dashed outline, a small +)
##   crack     the swap preview: this link would break (the jumper under a red X, amber core)
static func coupler(st: String) -> KitBuf:
	var g := KitBuf.new(12, GAP_H)
	_headers(g)
	match st:
		"formed":
			_housing(g, 0, KitArt.c("lime", 1))
		"blink":
			_housing(g, 0, KitArt.c("lime", 4))
		"flare":
			_housing(g, 0, Color.WHITE)
		"form1":
			_housing(g, -2, KitArt.c("lime", 1))
		"form2":
			_housing(g, -1, KitArt.c("lime", 1))
		"retract1":
			_housing(g, -3, KitArt.c("ink", 2))
		"retract2":
			var dull := KitArt.c("grey", 1)
			g.rect(3, 9, 2, 2, dull).rect(8, 10, 2, 2, dull)
		"dash":
			var lime := KitArt.c("lime", 4)
			g.rect(1, 4, 10, 5, KitArt.c("ink", 0))
			for i in 12:
				if (i >> 1) % 2 == 0:
					g.put(i, 3, lime).put(11 - i, 9, lime)
			for j in 7:
				if (j >> 1) % 2 == 0:
					g.put(0, 3 + j, lime).put(11, 9 - j, lime)
			g.rect(5, 5, 2, 3, KitArt.c("lime", 3)).rect(4, 6, 4, 1, KitArt.c("lime", 3))
		"crack":
			_housing(g, 0, KitArt.c("lime", 1))
			_x_mark(g)
	return g


## A header on each facing lip: an ink strip and 4 dark-metal pins 2 px into the gap.
static func _headers(g: KitBuf) -> void:
	var k := KitArt.ink()
	g.rect(2, 0, 9, 1, k).rect(2, GAP_H - 1, 9, 1, k)
	for px in PINS:
		g.put(px, 1, KitArt.c("grey", 2)).put(px, 2, KitArt.c("grey", 3))
		g.put(px, GAP_H - 2, KitArt.c("grey", 2)).put(px, GAP_H - 3, KitArt.c("grey", 3))


## The jumper: black plastic over the headers, 4 copper contacts, the LED (`led` its colour).
static func _housing(g: KitBuf, dy: int, led: Color) -> void:
	var y := 3 + dy
	var cu := KitArt.ramp("orange")
	g.rect(0, y, 12, 7, KitArt.ink()).rect(1, y + 1, 10, 5, KitArt.c("ink", 1)).rect(1, y + 1, 10, 1, KitArt.c("ink", 2))
	for px in PINS:
		g.rect(px, y + 1, 1, 5, cu[2]).put(px, y + 1, cu[4]).put(px, y + 5, cu[1])
	g.rect(5, y + 2, 2, 2, led)


## The would-break X: 7 x 7, red rim, amber core, ink outline, over the jumper.
static func _x_mark(g: KitBuf) -> void:
	var cx := 2
	var cy := 3
	var k := KitArt.ink()
	for i in range(-1, 8):
		g.rect(cx + i, cy + i - 1, 2, 3, k).rect(cx + 6 - i, cy + i - 1, 2, 3, k)
	for i in 7:
		g.rect(cx + i, cy + i, 2, 1, KitArt.c("red", 3)).rect(cx + 6 - i, cy + i, 2, 1, KitArt.c("red", 3))
	var am := KitArt.c("orange", 3)
	g.rect(cx + 3, cy + 3, 2, 1, KitArt.c("orange", 4)).put(cx + 2, cy + 2, am).put(cx + 5, cy + 2, am).put(cx + 2, cy + 4, am).put(cx + 5, cy + 4, am)


## Where a coupler's LED is, coupler-local (the spark crosses it).
static func led_at() -> Vector2i:
	return Vector2i(5, 5)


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


## The combo's name in one ink tag (13 rows: it sits beside the gap).
static func name_tag(name: String) -> KitBuf:
	var w := KitArt.text_width(name)
	var g := KitBuf.new(w + 5, GAP_H)
	g.rect(0, 0, w + 5, GAP_H, KitArt.ink()).rect(1, 1, w + 3, GAP_H - 2, KitArt.c("ink", 1)).rect(1, 1, w + 3, 1, KitArt.c("ink", 3))
	KitArt.text(g, name, 3, 2, KitArt.c("bone", 4))
	return g
