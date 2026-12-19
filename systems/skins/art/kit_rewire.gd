class_name KitRewire
extends RefCounted
## The armory's REWIRE overlay: what opens when the player talks to the cable serpent. One steel
## panel on the right of the room (the tower's rack on the left of the frame stays as it is, its
## chips are dragged from it; the wall's bits count stays in view left of the panel, so the panel
## shows no bits count of its own).
## The panel keeps to the room's bottom-right corner and stops short of the wall's PASSIVES
## display, which stays lit over it.
## - Top left, the module upgrades: two boxes kept apart by an OR bar. TARGETED: a chip socket (the
##   drop target), the state it goes to, its price, CONFIRM. RANDOM: the dice, its price, ROLL.
## - Bottom left, LINK BOOST +1%: three colour-coded cards, each one link colour's boost a point
##   higher; one price for all, in the header.
## - Right: the serpent's portrait, its name, what it says, and the way out (E).
## The frame is one still buffer (frame()); everything that changes is a small buffer of its own
## that the node draws over it at the rects below. Art px; rects are in the room's px (`w`: the
## room's width; the panel keeps to its right edge). Presentation only: plain values in.

const PANEL := Vector2i(304, 238)   ## short enough to sit under the wall's PASSIVES display
const ROOM_H := 288                  ## the room's height: the panel keeps to its bottom edge
const SOCKET := Rect2i(14, 32, 44, 44)       ## panel px, as all below
const SIDE := Rect2i(62, 32, 50, 44)         ## right of the socket: what to do, then the state's step
const PICK_PILL := Rect2i(40, 80, 44, 12)       ## centred over CONFIRM
const CONFIRM := Rect2i(12, 96, 100, 19)
const DICE := Rect2i(133, 32, 52, 44)
const RANDOM_PILL := Rect2i(137, 80, 44, 12)
const ROLL := Rect2i(132, 96, 54, 19)
const LINK_PILL := Rect2i(146, 123, 44, 12)
const CARD := Vector2i(58, 92)
const CARDS_AT := Vector2i(6, 140)
const CARD_STEP := 64
const PORTRAIT := Rect2i(198, 6, 100, 74)
const SPEECH := Rect2i(198, 98, 100, 106)
const LEAVE := Rect2i(198, 208, 100, 22)


static func panel_at(w: int) -> Vector2i:
	return Vector2i(w - PANEL.x - 6, ROOM_H - PANEL.y - 2)


static func panel_rect(w: int) -> Rect2i:
	return Rect2i(panel_at(w), PANEL)


static func _at(w: int, r: Rect2i) -> Rect2i:
	return Rect2i(panel_at(w) + r.position, r.size)


static func socket_rect(w: int) -> Rect2i:
	return _at(w, SOCKET)


static func confirm_rect(w: int) -> Rect2i:
	return _at(w, CONFIRM)


## RANDOM's whole column (the dice, its price, ROLL): a click anywhere on it rolls.
static func dice_rect(w: int) -> Rect2i:
	return _at(w, DICE.merge(ROLL))


static func link_rect(w: int, i: int) -> Rect2i:
	return Rect2i(panel_at(w) + CARDS_AT + Vector2i(i * CARD_STEP, 0), CARD)


static func leave_rect(w: int) -> Rect2i:
	return _at(w, LEAVE)


# --- small parts -----------------------------------------------------------------------------------

static func _plate(g: KitBuf, x: int, y: int, w: int, h: int, label: String, col: Color) -> void:
	var k := KitArt.ink()
	g.rect(x, y, w, h, k).rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("ink", 1)).rect(x + 1, y + 1, w - 2, 1, KitArt.c("ink", 3))
	KitArt.text(g, label, x + (w - KitArt.text_width(label)) / 2, y + (h - 9) / 2 + 1, col, false, null, k)


static func _box(g: KitBuf, x: int, y: int, w: int, h: int, r: Array) -> void:
	var k := KitArt.ink()
	g.rect(x + 1, y, w - 2, h, k).rect(x, y + 1, w, h - 2, k)
	g.rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("ink", 2)).rect(x + 1, y + 1, w - 2, 1, r[2]).rect(x + 1, y + 2, w - 2, 1, r[0])
	g.rect(x + 1, y + h - 2, w - 2, 1, KitArt.c("ink", 1)).rect(x + w - 2, y + 2, 1, h - 3, KitArt.c("ink", 1))


static func _centre(g: KitBuf, s: String, cx: int, y: int, col: Color) -> void:
	KitArt.text(g, s, cx - KitArt.text_width(s) / 2, y, col, false, null, KitArt.ink())


## `s` broken into lines no wider than `width` px (the small font), at spaces.
static func wrap_text(s: String, width: int) -> String:
	var out: Array[String] = []
	var line := ""
	for word in s.split(" ", false):
		var next := word if line == "" else line + " " + word
		if line != "" and KitArt.text_width(next) > width:
			out.append(line)
			line = word
		else:
			line = next
	if line != "":
		out.append(line)
	return "\n".join(out)


# --- the still frame -------------------------------------------------------------------------------

## The panel with everything that never changes: the steel, the two sections' headers, the
## TARGETED and RANDOM boxes with their names, the OR bar, the portrait's bezel, the name plate.
static func frame() -> KitBuf:
	var g := KitBuf.new(PANEL.x, PANEL.y)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var w := PANEL.x
	var h := PANEL.y
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k)
	g.rect(1, 1, w - 2, h - 2, gy[1]).rect(1, 1, w - 2, 1, gy[3]).rect(1, 1, 1, h - 2, gy[3])
	g.rect(1, h - 3, w - 2, 2, gy[0]).rect(w - 2, 1, 1, h - 2, gy[0])
	for q: Array in [[2, 2], [w - 4, 2], [2, h - 5], [w - 4, h - 5], [193, 2], [193, h - 5]]:
		g.rect(int(q[0]), int(q[1]), 2, 2, k).put(int(q[0]), int(q[1]), gy[4])
	# The seam between the shop (left) and the serpent (right).
	g.rect(194, 6, 1, h - 12, gy[0]).rect(195, 6, 1, h - 12, gy[2])
	# UPGRADE MODULE.
	_box(g, 6, 5, 112, 114, KitArt.ramp("cyan"))
	_centre(g, "TARGETED", 62, 9, KitArt.WHITE)
	_centre(g, "+1 TIER", 62, 19, gd[3])
	_box(g, 126, 5, 66, 114, gd)
	_centre(g, "RANDOM", 159, 9, KitArt.WHITE)
	_centre(g, "+1 TIER", 159, 19, gd[3])
	# The OR bar between the two.
	for y in range(9, 115, 4):
		g.rect(122, y, 1, 2, gy[0])
	g.rect(113, 58, 19, 15, k).rect(114, 59, 17, 13, gy[2]).rect(114, 59, 17, 1, gy[4]).rect(114, 71, 17, 1, gy[1])
	KitArt.text(g, "OR", 114 + (17 - KitArt.text_width("OR") + 1) / 2, 62, k)
	# LINK BOOST.
	g.rect(6, 122, 186, 15, k).rect(7, 123, 184, 13, KitArt.c("ink", 1)).rect(7, 123, 184, 1, KitArt.c("ink", 3))
	KitArt.text(g, "LINK BOOST +1%", 12, 126, KitArt.c("mint", 3), false, null, k)
	# The portrait's bezel and the name plate.
	var p := PORTRAIT
	g.rect(p.position.x, p.position.y, p.size.x, p.size.y, k).rect(p.position.x + 1, p.position.y + 1, p.size.x - 2, p.size.y - 2, gy[0])
	_plate(g, 198, 82, 100, 13, "CABLE-SERPENT", KitArt.c("cyan", 3))
	return g


# --- what changes ----------------------------------------------------------------------------------

## The socket (48 x 48; the node draws it 2 px up-left of SOCKET): the chip's well, lit and
## bracketed while a chip is in the mouse's hand (`k`: the blink).
static func socket(lit: bool, k: int) -> KitBuf:
	var g := KitBuf.new(48, 48)
	KitTerm.well(g, 2, 2, lit, k, false)
	if lit:
		KitTerm.brackets(g, Rect2i(0, 0, 48, 48), KitArt.WHITE if k % 4 < 2 else KitArt.c("mint", 3))
	return g


## Right of the socket (SIDE's size). `o`: mode "idle" | "target" | "loaded" | "flash" | "done",
## from / to (the two states' names), from_i (the state before, 0..1), k. Idle: "DRAG A CHIP
## HERE" and chevrons toward the socket (bright while one is dragged); else the state's step.
static func side(o: Dictionary) -> KitBuf:
	var g := KitBuf.new(SIDE.size.x, SIDE.size.y)
	var m := KitArt.ramp("mint")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var mode := String(o.get("mode", "idle"))
	var tick := int(o.get("k", 0))
	if mode == "idle" or mode == "target":
		var col: Color = m[4] if mode == "target" else m[2]
		KitArt.text(g, Mobile.copy("DRAG A\nCHIP\nHERE", "TAP TO\nPICK A\nCHIP"), 6, 2, col, false, null, k)
		for i in 3:
			KitProps.chevron(g, 8 + i * 9, 38, 3, KitArt.WHITE if (tick >> 1) % 3 == 2 - i else col, 1)
		return g
	var done := mode == "done"
	var from_i := int(o.get("from_i", 0))
	KitArt.text(g, String(o.get("from", "")), 4, 1, m[2] if not done else KitArt.c("grey", 2), false, null, k)
	g.blit(KitCard.state_pips(from_i), 4, 11)
	KitTerm.chev2(g, 4, 18, gd[4] if tick % 4 < 2 else gd[2])
	KitArt.text(g, String(o.get("to", "")), 4, 26, gd[4] if done else m[4], false, null, k)
	g.blit(KitCard.state_pips(from_i + 1, done and tick % 2 == 0), 4, 37)
	if done:
		g.grid(KitTerm.CHECK, {"X": m[3]}, 36, 28)
	return g


## A price (w x 12).
static func price(w: int, n: int, can: bool, lit := false) -> KitBuf:
	var g := KitBuf.new(w, 12)
	KitTerm.pill(g, 0, 0, w, n, can, lit)
	return g


## A button (w x 19). `on`: it can be pressed now (green; else dark steel, its label sunk); `hot`: its
## blink's bright phase; `check`: a tick before the label.
static func button(label: String, w: int, on: bool, hot := false, check := false) -> KitBuf:
	var g := KitBuf.new(w, 19)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var lime := KitArt.ramp("lime")
	g.rect(1, 0, w - 2, 19, k).rect(0, 1, w, 17, k)
	g.rect(1, 1, w - 2, 17, (lime[3] if hot else lime[2]) if on else gy[1])
	g.rect(1, 1, w - 2, 1, lime[4] if on else gy[2]).rect(1, 16, w - 2, 2, lime[1] if on else gy[0])
	var tw := KitArt.text_width(label) + (10 if check else 0)
	var x := (w - tw) / 2
	if check:
		g.grid(KitTerm.CHECK, {"X": k if on else gy[0]}, x, 6)
		x += 10
	KitArt.text(g, label, x, 5, k if on else gy[0])
	return g


## The dice's window (DICE's size): the dice at twice its size, bobbing while it waits (`k`; -1:
## still), four glints round it.
static func dice_win(k: int, can: bool) -> KitBuf:
	var g := KitBuf.new(DICE.size.x, DICE.size.y)
	var ink := KitArt.ink()
	var gd := KitArt.ramp("gold")
	g.rect(0, 0, g.w, g.h, ink).rect(1, 1, g.w - 2, g.h - 2, KitArt.c("ink", 1)).rect(1, 1, g.w - 2, 1, KitArt.c("ink", 0))
	var d := KitBuf.new(16, 16)
	KitTerm.dice(d, 2, 2)
	KitTerm._blit_s(g, d, 10, 5 + (0 if k < 0 else (k >> 2) % 2) * 2, 2)
	var n := 0
	for q: Array in [[5, 8], [45, 11], [6, 31], [46, 33]]:
		g.rect(int(q[0]), int(q[1]), 1, 3, gd[4] if can and k >= 0 and (k + n) % 4 < 2 else KitArt.c("grey", 1))
		n += 1
	return g


## One LINK BOOST card (CARD's size). `o`: ramp (the link's colour, a KitArt ramp's name), rows
## (the link's glyph, KitRoute.GLYPHS rows), plus ("+1%"), stat ("FIRE RATE"), now ("+15%": the
## link's boost as it stands), can (the bits are there), hot (the pointer is on it).
static func card(o: Dictionary) -> KitBuf:
	var g := KitBuf.new(CARD.x, CARD.y)
	var k := KitArt.ink()
	var r: Array = KitArt.ramp(String(o.get("ramp", "cyan")))
	var can := bool(o.get("can", true))
	var w := CARD.x
	var h := CARD.y
	# The chip card: a clipped top-right corner, the colour's body, a dark window for the glyph.
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k)
	g.rect(1, 1, w - 2, h - 2, r[1]).rect(1, 1, w - 2, 1, r[3]).rect(1, 1, 1, h - 2, r[2]).rect(1, h - 3, w - 2, 2, r[0]).rect(w - 2, 1, 1, h - 2, r[0])
	for i in 6:
		g.rect(w - 6 + i, 0, 6 - i, i + 1, KitBuf.CLEAR)
		g.put(w - 7 + i, i, k)
	g.rect(5, 5, w - 10, 30, k).rect(6, 6, w - 12, 28, KitArt.SLOT_DARK)
	var rows: Array = o.get("rows", [])
	var z := 3
	var map := {"#": r[3], "+": r[4], "-": r[2]}
	var gx := (w - (String(rows[0]).length() if not rows.is_empty() else 0) * z) / 2
	var gy := 6 + (28 - rows.size() * z) / 2
	for j in mini(rows.size(), 8):
		var line := String(rows[j])
		for i in mini(line.length(), 8):
			if map.has(line[i]):
				g.rect(gx + i * z, gy + j * z, z, z, map[line[i]])
	# The gold pins under the window.
	for i in 6:
		g.rect(7 + i * 8, 37, 4, 3, k).rect(8 + i * 8, 37, 2, 2, KitArt.c("gold", 3))
	var plus := String(o.get("plus", "+1%"))
	# The small font at twice its size (it has the % sign), a 1 px ink line round it, centred on its pixels.
	var small := KitArt.text_buf(plus, KitArt.WHITE)
	var big := KitBuf.new(small.w * 2, small.h * 2)
	KitTerm._blit_s(big, small, 0, 0, 2)
	big = big.outlined(k)
	var bu := big.img.get_used_rect()
	g.blit(big, (w - bu.size.x) / 2 - bu.position.x, 41 - bu.position.y)
	var stat := wrap_text(String(o.get("stat", "")), w - 6)
	var y := 58
	for line in stat.split("\n"):
		_centre(g, line, w / 2, y, r[4])
		y += 9
	var now := "NOW " + String(o.get("now", ""))
	g.rect(4, h - 15, w - 8, 12, k).rect(5, h - 14, w - 10, 10, KitArt.c("ink", 1)).rect(5, h - 14, w - 10, 1, KitArt.c("ink", 0))
	var nb := KitArt.text_buf(now, r[3] if can else KitArt.c("grey", 2))
	var nu := nb.img.get_used_rect()   # centred on the pixels it draws, both ways
	g.blit(nb, (w - nu.size.x) / 2 - nu.position.x, h - 14 + (11 - nu.size.y) / 2 - nu.position.y)
	if bool(o.get("hot", false)):
		KitTerm.brackets(g, Rect2i(0, 0, w, h), KitArt.WHITE)
	return g


## The serpent's portrait (PORTRAIT's inside: 98 x 72): its face at twice the room's size on a dark
## screen with scan lines.
static func portrait(eye: int, tongue: int) -> KitBuf:
	var g := KitBuf.new(PORTRAIT.size.x - 2, PORTRAIT.size.y - 2)
	var m := KitArt.ramp("mint")
	g.rect(0, 0, g.w, g.h, KitArt.DEEP)
	g.rect(0, 0, g.w, 1, m[0])
	for i in range(8, g.w, 12):
		g.rect(i, 0, 1, g.h, KitArt.alpha(m[1], 0.25))
	KitTerm._blit_s(g, KitSerpent.bust(eye, tongue), 1, 4, 2)
	for y in range(1, g.h, 2):
		g.tint(0, y, g.w, 1, KitArt.alpha(m[3], 0.06))
	return g


## What the serpent says (SPEECH's size): a paper box with a tail up to the portrait, the line
## wrapped to it.
static func speech(s: String) -> KitBuf:
	var g := KitBuf.new(SPEECH.size.x, SPEECH.size.y)
	KitArt.panel(g, 0, 5, g.w, g.h - 5, "paper")
	var paper := KitArt.c("bone", 3)
	for j in 5:
		g.rect(20 - j, 5 - j - 1 + 1, j * 2 + 2, 1, KitArt.ink())
		if j > 0:
			g.rect(21 - j, 5 - j + 1, j * 2, 1, paper)
	g.rect(17, 6, 8, 1, KitArt.c("bone", 4))
	KitArt.text(g, wrap_text(s, g.w - 12), 6, 11, KitArt.ink())
	return g


## The way out (LEAVE's size): the E key and LEAVE.
static func leave(lit: bool) -> KitBuf:
	var g := KitBuf.new(LEAVE.size.x, LEAVE.size.y)
	var k := KitArt.ink()
	g.rect(1, 0, g.w - 2, g.h, k).rect(0, 1, g.w, g.h - 2, k)
	g.rect(1, 1, g.w - 2, g.h - 2, KitArt.c("ink", 2)).rect(1, 1, g.w - 2, 1, KitArt.c("ink", 4) if lit else KitArt.c("ink", 3))
	KitCard.key(g, 24, (g.h - KitCard.KEY.y) / 2, KitCard.use_key, lit)
	KitArt.text(g, "LEAVE", 24 + KitCard.KEY.x + 6, 7, KitArt.WHITE if lit else KitArt.c("grey", 3), false, null, k)
	return g
