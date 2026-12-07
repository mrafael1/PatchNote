class_name KitRoute
extends RefCounted
## M93 (a mockup for review; tools/card_m93_preview.gd only): the art of two ideas.
## 1. Edge pins: a module chip in its socket with a pin for every module it snaps with, on its
##    top and its bottom edge (a snap works either way up, so both edges carry the same pins). A
##    pin's tip is its partner's colour: "this pin wants the cyan module". Lit when that partner
##    sits against that edge. The green [+] bridge between two sockets, and the energized frame of
##    a module whose two bridges are both live (the "sandwich").
## 2. The buff bar: 16 x 16 status chips on a board strip beside the status bar (green rim: a
##    secret combo; orange: a snap; a module's colour and a 2 px bar: a timed buff).
## Presentation only: no RNG, no Tuning, no rules. Callers pass ids' colours and states in.

const SOCKET := Vector2i(28, 38)      ## a socket: the frame, the pins, the chip (22 x 26)
const BRIDGE := Vector2i(13, 9)
const CHIP := 16                      ## a buff chip's side
const SLOT := 18                      ## from one buff chip to the next
const MAX_PINS := 4


## One edge's pins on a 22 px strip, 3 rows: `cols` the partners' ramps (4 at most), `lit` which
## of them are live, `up` the tips on the top row (a top edge) or the bottom one, `glint` a hint
## (a compatible chip is in the hand): the dim pins' tips go white.
static func pins(cols: Array, lit: Array, up: bool, glint := false) -> KitBuf:
	var g := KitBuf.new(22, 3)
	var gd := KitArt.ramp("gold")
	var n := mini(cols.size(), MAX_PINS)
	var x0 := (22 - (n * 5 - 2)) / 2
	for i in n:
		var r: Array = cols[i]
		var on := i < lit.size() and bool(lit[i])
		var x := x0 + i * 5
		var tip_y := 0 if up else 2
		g.rect(x, 1 if up else 0, 3, 2, gd[4] if on else gd[1])
		g.rect(x, tip_y, 3, 1, r[4] if on else (KitArt.WHITE if glint else r[2]))
		if on:
			g.put(x + 1, tip_y, KitArt.WHITE)
	return g


## A socket holding `chip` (a KitCard chip, or null: empty): the board frame, the top and bottom
## pins. `energized`: both bridges live, the frame runs lime with white corners (`pulse` 0/1).
static func socket(chip: KitBuf, cols: Array, lit_top: Array, lit_bottom: Array, energized := false, pulse := 0,
		glint_top := false, glint_bottom := false) -> KitBuf:
	var g := KitBuf.new(SOCKET.x, SOCKET.y)
	var m := KitArt.ramp("mint")
	var k := KitArt.ink()
	g.rect(1, 0, SOCKET.x - 2, SOCKET.y, k).rect(0, 1, SOCKET.x, SOCKET.y - 2, k)
	g.rect(1, 1, SOCKET.x - 2, SOCKET.y - 2, m[0])
	var rim: Color = m[1]
	if energized:
		rim = KitArt.c("lime", 4 if pulse == 1 else 3)
	g.rect(1, 1, SOCKET.x - 2, 1, rim).rect(1, SOCKET.y - 2, SOCKET.x - 2, 1, rim).rect(1, 1, 1, SOCKET.y - 2, rim).rect(SOCKET.x - 2, 1, 1, SOCKET.y - 2, rim)
	if energized:
		for q: Array in [[1, 1], [SOCKET.x - 2, 1], [1, SOCKET.y - 2], [SOCKET.x - 2, SOCKET.y - 2]]:
			g.put(q[0], q[1], KitArt.WHITE)
		g.rect(2, 2, SOCKET.x - 4, 1, KitArt.c("lime", 1)).rect(2, SOCKET.y - 3, SOCKET.x - 4, 1, KitArt.c("lime", 1))
	if chip == null:
		g.rect(3, 6, 22, 26, KitArt.c("ink", 1)).rect(4, 7, 20, 24, k)
		return g
	g.blit(pins(cols, lit_top, true, glint_top), 3, 2)
	g.blit(chip, 3, 6)
	g.blit(pins(cols, lit_bottom, false, glint_bottom), 3, 33)
	return g


## The [+] bridge between two sockets: dark and dim when open, lime when live (`pulse` 0/1: its
## bus pulse, a white core on the beat).
static func bridge(on: bool, pulse := 0) -> KitBuf:
	var g := KitBuf.new(BRIDGE.x, BRIDGE.y)
	var l := KitArt.ramp("lime")
	var k := KitArt.ink()
	g.rect(1, 0, BRIDGE.x - 2, BRIDGE.y, k).rect(0, 1, BRIDGE.x, BRIDGE.y - 2, k)
	g.rect(1, 1, BRIDGE.x - 2, BRIDGE.y - 2, l[2] if on else KitArt.c("mint", 0))
	if on:
		g.rect(1, 1, BRIDGE.x - 2, 1, l[4]).rect(1, BRIDGE.y - 2, BRIDGE.x - 2, 1, l[1])
	var plus: Color = (KitArt.WHITE if pulse == 1 else l[4]) if on else KitArt.c("mint", 1)
	var cx := BRIDGE.x / 2
	g.rect(cx - 2, 4, 5, 1, k if on else plus).rect(cx, 2, 1, 5, k if on else plus)
	if on and pulse == 1:
		g.rect(cx - 2, 4, 5, 1, plus).rect(cx, 2, 1, 5, plus)
	return g


## A chip on the floor (a pickup) with its pins showing: the chip and both pin strips, no socket.
static func floor_chip(chip: KitBuf, cols: Array) -> KitBuf:
	var g := KitBuf.new(22, 34)
	g.blit(pins(cols, [], true), 0, 0)
	g.blit(chip, 0, 4)
	g.blit(pins(cols, [], false), 0, 31)
	return g


## A buff chip, 16 x 16: `icon` (a 16 x 16 module icon; its middle shows), the rim in `rim`
## (5 colours), `frac` >= 0: a timed buff, a 2 px bar of its time left along the bottom.
static func buff_chip(icon: KitBuf, rim: Array, frac := -1.0, white := false) -> KitBuf:
	var g := KitBuf.new(CHIP, CHIP)
	var k := KitArt.ink()
	g.rect(1, 0, CHIP - 2, CHIP, k).rect(0, 1, CHIP, CHIP - 2, k)
	g.rect(1, 1, CHIP - 2, CHIP - 2, rim[3]).rect(1, 1, CHIP - 2, 1, rim[4]).rect(1, CHIP - 2, CHIP - 2, 1, rim[1])
	g.rect(2, 2, CHIP - 4, CHIP - 4, KitArt.c("ink", 1))
	if icon != null:
		g.img.blend_rect(icon.img, Rect2i(2, 2, 12, 12), Vector2i(2, 2))
	if frac >= 0.0:
		g.rect(2, CHIP - 4, CHIP - 4, 2, k)
		g.rect(2, CHIP - 4, clampi(ceili(frac * (CHIP - 4)), 0, CHIP - 4), 2, rim[4])
	return g.flashed() if white else g


static func bar_size(slots: int) -> Vector2i:
	return Vector2i(8 + slots * SLOT + 6, KitReadout.BAR_H)


## Slot `i`'s chip place on the bar (art px from its top-left).
static func slot_at(i: int) -> Vector2i:
	return Vector2i(8 + i * SLOT, 2)


## The buff bar's board: the status bar's look (mint board, bevel, a rivet at each end, the brass
## rail), an empty dark seat per slot.
static func bar_case(slots: int) -> KitBuf:
	var sz := bar_size(slots)
	var g := KitBuf.new(sz.x, sz.y + 1)
	g.tint(1, 1, sz.x, sz.y, KitArt.SHADE)
	KitReadout.board(g, 0, 0, sz.x, sz.y, false)
	KitTower.screw(g, 2, 2)
	KitTower.screw(g, 2, sz.y - 5)
	KitTower.screw(g, sz.x - 5, 2)
	KitTower.screw(g, sz.x - 5, sz.y - 5)
	for i in slots:
		var p := slot_at(i)
		g.rect(p.x, p.y, CHIP, CHIP, KitArt.ink()).rect(p.x + 1, p.y + 1, CHIP - 2, CHIP - 2, KitArt.c("ink", 1))
		g.rect(p.x + 1, p.y + CHIP - 1, CHIP - 2, 1, KitArt.c("mint", 1))
	g.rect(8, sz.y - 2, sz.x - 16, 1, KitArt.c("gold", 1))
	return g


# --- M94: the HUD's connectors and the live rack's edge pins ---------------------------------------

## The USB port recessed in the rack's wall (5 x 12): an ink well in a grey collar.
static func usb_port() -> KitBuf:
	var g := KitBuf.new(5, 12)
	var gr := KitArt.ramp("grey")
	g.rect(0, 1, 5, 10, KitArt.ink()).rect(1, 0, 3, 12, KitArt.ink())
	g.rect(1, 2, 3, 8, gr[1]).rect(1, 2, 3, 1, gr[2]).rect(2, 3, 2, 6, KitArt.ink())
	return g


## The USB plug (8 x 10): a metal shell with its two square holes, gold contacts at its tip (the
## right: they enter the status bar), an LED on top. `led` 0 off, 1 red, 2 mint. `lit`: a surge
## is arriving, the contacts go white.
static func usb_plug(led: int, lit := false) -> KitBuf:
	var g := KitBuf.new(8, 10)
	var gr := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(0, 1, 6, 8, k).rect(1, 0, 4, 10, k)
	g.rect(1, 1, 4, 8, gr[2]).rect(1, 1, 4, 1, gr[4]).rect(1, 8, 4, 1, gr[1]).rect(1, 1, 1, 8, gr[3])
	g.rect(2, 3, 2, 2, k).rect(2, 6, 2, 2, k)
	g.rect(5, 2, 3, 6, k)
	for j in 3:
		g.rect(6, 2 + j * 2, 2, 1, KitArt.WHITE if lit else gd[3 if j != 1 else 4])
	var col: Color = [KitArt.c("ink", 3), KitArt.c("red", 3), KitArt.c("mint", 3)][clampi(led, 0, 2)]
	g.rect(4, 1, 1, 1, col)
	return g


## M94: where an edge's five pins sit on a 22 px chip (x of each, 2 px wide): the old contacts'.
const PIN_XS: Array[int] = [2, 6, 10, 14, 18]


## M94: one edge's five pins on the live rack, 20 x 2 (drawn from the chip's x 1): one colour, the
## partner's (`r`, its ramp). `lit`: the snap on this edge is live (bright). `hint`: a
## drop would make it (white).
static func edge_pins(r: Array, lit: bool, hint := false) -> KitBuf:
	var g := KitBuf.new(20, 2)
	g.rect(0, 0, 20, 2, KitArt.c("ink", 2))
	for x: int in PIN_XS:
		if hint:
			g.rect(x - 1, 0, 2, 2, KitArt.WHITE)
		elif lit:
			g.rect(x - 1, 0, 2, 2, r[3]).rect(x - 1, 0, 2, 1, r[4])
		else:
			g.rect(x - 1, 0, 2, 2, r[1]).rect(x - 1, 1, 2, 1, r[0])
	return g
