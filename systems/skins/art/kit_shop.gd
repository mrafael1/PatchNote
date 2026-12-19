class_name KitShop
extends RefCounted
## M117.6 (mockup v36h, owner 2026-12-13): the Shop module's room, drawn.
##   - The tail: the far end of the armory's cable serpent (KitSerpent's harness: three wires in the
##     link colours, zip ties) standing up out of a floor cable gland in the middle of the room,
##     about two players tall, with a USB plug at its tip. It sways a little and leans toward the
##     player when they are close (`sway`, `lean`: whole px, so every pose is one cached buffer);
##     M117.6.1 a sale nods it (`dip`: its tip a px or two lower; no white wash).
##   - The gland: a floor pass-through, a steel collar, rubber brush lips round the hole, orange
##     ticks on the collar like the walls' trim.
##   - The dialogue: ONE panel over the lower half of the room: the tail's USB head on the line (its
##     portrait, the name CABLE), what it says, a BUY / SELL tab, the offers as cells with their prices
##     (the chosen one in white brackets), the keys.
##   - The slot machine (HIGH ROLLER: Shop + Gold): three of the room's wall racks with gold caps, one
##     reel each, a breaker beside them, a price tag under them; CHEATER (+ Lucky 7) gilds the reel
##     windows and shows the SUSPICION meter (five pips); caught: the racks go dark red, LOCKED.
## Art px, the room's texel scale. Presentation only: plain values in, no RNG, no Tuning, no rules.

const TAIL := Vector2i(36, 62)
const FOOT := Vector2i(18, 56)          ## where the tail leaves the gland, in the tail buffer
const GLAND := Vector2i(34, 13)
const GLAND_C := Vector2(17.0, 6.0)     ## the hole's centre in the gland buffer (= the foot)

const PANEL := Vector2i(300, 124)
const PORTRAIT := Rect2i(6, 6, 70, 52)
const NAME := Rect2i(6, 60, 70, 12)
const SPEECH := Rect2i(82, 6, 212, 22)
const TAB := Vector2i(44, 12)
const TABS_AT := Vector2i(82, 31)
const CELL := Vector2i(40, 58)
const CELLS_AT := Vector2i(82, 48)
const CELL_STEP := 42
const CELLS_MAX := 5                    ## cells shown at once (the SELL page scrolls past five)
const KEYS_AT := Vector2i(8, 77)

const RACK := Vector2i(18, 30)
const RACK_STEP := 19
const WINDOW := Rect2i(2, 7, 13, 11)    ## a rack's reel window (inside its frame): odd by odd, a true centre
const BREAKER := Rect2i(60, 8, 7, 16)
const MACHINE := Vector2i(70, 50)       ## three racks and the breaker; the meter and the tag under them
const RACKS_W := RACK_STEP * 2 + RACK.x  ## the three racks' span (the tag centres under it)
const TAG := Rect2i(12, 34, 32, 13)        ## centred under the racks (RACKS_W)
const SYM_H := 11                        ## the reel strip's pitch: one window, so a stopped reel shows one symbol whole
const LAMP := Vector2i(11, 10)           ## an alarm lamp (caught)
const SYMS := 5                          ## KitCard.sym: coin, seven, gem, heart, skull


# --- the gland and the tail ------------------------------------------------------------------------

## The floor cable gland (GLAND): a steel collar round a dark hole with rubber brush lips, orange
## ticks on the collar.
static func gland() -> KitBuf:
	var g := KitBuf.new(GLAND.x, GLAND.y)
	var gy := KitArt.ramp("grey")
	var o := KitArt.ramp("orange")
	var cx := GLAND_C.x
	var cy := GLAND_C.y
	g.ell(cx, cy + 1.0, 16.5, 6.0, KitArt.SHADE)
	g.ell(cx, cy, 16.0, 5.5, KitArt.ink())
	g.ell(cx, cy, 15.0, 4.6, gy[3])
	g.ell(cx, cy + 0.6, 15.0, 4.2, gy[2])
	g.ell(cx, cy + 1.2, 14.0, 3.4, gy[1])
	# The orange ticks round the collar (the walls' trim).
	for i in 10:
		var a := TAU * i / 10.0 + 0.3
		var p := Vector2(cx + cos(a) * 12.6, cy + sin(a) * 3.9)
		g.rect(roundf(p.x) - 1.0, roundf(p.y), 2, 1, o[3])
	# The hole and its rubber brush lips, bristles pointing in.
	g.ell(cx, cy, 9.0, 2.9, KitArt.ink())
	var ib := KitArt.ramp("ink")
	for i in 16:
		var a := TAU * i / 16.0
		var p0 := Vector2(cx + cos(a) * 8.6, cy + sin(a) * 2.7)
		var p1 := Vector2(cx + cos(a) * 5.0, cy + sin(a) * 1.4)
		g.line(p0.x, p0.y, p1.x, p1.y, ib[2] if i % 2 == 0 else ib[3])
	g.ell(cx, cy, 4.0, 1.2, KitArt.ink())
	return g


## The tail (TAIL): the harness rising from FOOT, its tip `sway` + `lean` px aside and `dip` px lower
## (a nod), the USB plug on top.
static func tail(sway := 0, lean := 0, dip := 0) -> KitBuf:
	var g := KitBuf.new(TAIL.x, TAIL.y)
	var top := Vector2(FOOT.x + sway + lean, 19 + dip)
	var pts := KitSerpent.bez(Vector2(FOOT.x, FOOT.y + 4), Vector2(FOOT.x, FOOT.y - 16), Vector2(FOOT.x + lean * 0.5 - sway, 34),
			top, 70, 0.0, 0.0, 3.4, 3.0)
	KitSerpent.tube(g, pts)
	_plug(g, roundi(top.x), roundi(top.y))
	return g


## The portrait's head: the tail's top (the plug and a length of harness), upright.
static func head() -> KitBuf:
	var t := tail(0, 0, 0)
	var g := KitBuf.new(20, 30)
	for j in g.h:
		for i in g.w:
			if t.filled(FOOT.x - 10 + i, j):
				g.put(i, j, t.at(FOOT.x - 10 + i, j))
	return g


## The USB plug on the tail's tip: a dark strain relief, the steel shell with its two holes, the
## bone tongue in its mouth. (x, y): the relief's bottom middle.
static func _plug(g: KitBuf, x: int, y: int) -> void:
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var bn := KitArt.ramp("bone")
	# The strain relief (the harness's sleeve).
	g.rect(x - 4, y - 6, 8, 7, k).rect(x - 3, y - 5, 6, 5, gy[0]).rect(x - 3, y - 5, 1, 5, gy[1])
	g.rect(x - 3, y - 3, 6, 1, gy[1])
	# The shell.
	var sy := y - 17
	g.rect(x - 5, sy, 10, 12, k)
	g.rect(x - 4, sy + 1, 8, 10, gy[3]).rect(x - 4, sy + 1, 1, 10, gy[4]).rect(x + 3, sy + 1, 1, 10, gy[1])
	g.rect(x - 4, sy + 10, 8, 1, gy[2])
	g.rect(x - 3, sy + 3, 2, 2, k).rect(x + 1, sy + 3, 2, 2, k)
	# The mouth: the tongue's bone edge.
	g.rect(x - 4, sy + 1, 8, 1, bn[3]).rect(x - 3, sy + 1, 6, 1, bn[4])
	g.rect(x - 4, sy + 7, 8, 1, gy[2])


# --- the dialogue ------------------------------------------------------------------------------------

## The panel's still frame (PANEL): the plate, the portrait (the tail's head), the name, the speech
## box with `line`, the BUY / SELL tabs (`page` lit), the keys.
## M120.3: `tabs` / `keys` (the training ground's cable: MODULES, GUNS, LINKS; its own key rows
## [[cap, word]]); empty: the run's Shop (BUY, SELL; E buys, Q flips, ESC leaves). The tab named
## `page` (upper case) is lit.
static func frame(line: String, page: String, tabs: Array = [], keys: Array = []) -> KitBuf:
	var g := KitBuf.new(PANEL.x, PANEL.y)
	KitArt.panel(g, 0, 0, PANEL.x, PANEL.y, "plum")
	var m := KitArt.ramp("mint")
	var cy := KitArt.ramp("cyan")
	# The portrait: the head on the line, on a dark screen with scan lines.
	var p := PORTRAIT
	g.rect(p.position.x, p.position.y, p.size.x, p.size.y, KitArt.ink())
	g.rect(p.position.x + 1, p.position.y + 1, p.size.x - 2, p.size.y - 2, KitArt.DEEP)
	g.rect(p.position.x + 1, p.position.y + 1, p.size.x - 2, 1, m[0])
	var hd := head()   # M117.6.1 (owner): the tail's USB head, as in the room
	KitTerm._blit_s(g, hd, p.position.x + (p.size.x - hd.w * 2) / 2, p.position.y + 2, 2)
	for y in range(p.position.y + 2, p.end.y - 1, 2):
		g.tint(p.position.x + 1, y, p.size.x - 2, 1, KitArt.alpha(m[3], 0.06))
	# Its name.
	var n := NAME
	g.rect(n.position.x, n.position.y, n.size.x, n.size.y, KitArt.ink()).rect(n.position.x + 1, n.position.y + 1, n.size.x - 2, n.size.y - 2, KitArt.c("ink", 1))
	KitArt.text(g, "CABLE", n.position.x + (n.size.x - KitArt.text_width("CABLE")) / 2, n.position.y + 2, cy[3])
	# What it says.
	var s := SPEECH
	KitArt.panel(g, s.position.x, s.position.y, s.size.x, s.size.y, "paper")
	g.rect(s.position.x - 4, s.position.y + 8, 5, 5, KitArt.ink()).rect(s.position.x - 3, s.position.y + 9, 4, 3, KitArt.c("bone", 3))
	KitArt.text(g, line, s.position.x + 6, s.position.y + 6, KitArt.ink())
	# The tabs.
	var names: Array = tabs if not tabs.is_empty() else ["BUY", "SELL"]
	for i in names.size():
		var name := String(names[i])
		var on := name == page.to_upper()
		var tx := TABS_AT.x + i * (TAB.x + 4)
		g.rect(tx, TABS_AT.y, TAB.x, TAB.y, KitArt.ink())
		g.rect(tx + 1, TABS_AT.y + 1, TAB.x - 2, TAB.y - 1, KitArt.c("bone", 3) if on else KitArt.c("ink", 2))
		if on:
			g.rect(tx + 1, TABS_AT.y + 1, TAB.x - 2, 1, KitArt.c("bone", 4))
		KitArt.text(g, name, tx + (TAB.x - KitArt.text_width(name)) / 2, TABS_AT.y + 2, KitArt.ink() if on else KitArt.c("ink", 4))
	# The keys: E buys (sells), Q flips the page, ESC leaves.
	var rows: Array = keys if not keys.is_empty() else [[KitCard.use_key, "SELL" if page == "sell" else "BUY"], ["Q", "BUY" if page == "sell" else "SELL"], ["", "ESC LEAVE"]]
	if keys.is_empty() and Mobile.is_mobile():   # a phone: the tap, the tabs, the room behind (no key)
		rows = [[KitCard.use_key, "SELL" if page == "sell" else "BUY"], ["", "TAP A TAB"], ["", "OUTSIDE: LEAVE"]]
	for i in rows.size():
		var y := KEYS_AT.y + i * 15
		var cap := String(rows[i][0])
		if cap != "":
			KitCard.key(g, KEYS_AT.x, y, cap, i == 0)
			KitArt.text(g, String(rows[i][1]), KEYS_AT.x + 13, y + 2, KitArt.c("bone", 3))
		else:
			KitArt.text(g, String(rows[i][1]), KEYS_AT.x, y + 2, KitArt.c("ink", 4))
	return g


## One offer cell (CELL) from `v` (plain values): kind ("heart", "weapon", "mod", "reroll", "chip",
## "gun", "none"), item (the gun, the card's mod, the chip's module), tag / st (a chip's), price,
## pays (a sale: "+n"), can, sold, free, sel (white brackets), no (a refused one: the pill red),
## flash (just bought or sold).
static func cell(v: Dictionary) -> KitBuf:
	var g := KitBuf.new(CELL.x, CELL.y)
	var k := KitArt.ink()
	var kind := String(v.get("kind", "heart"))
	var item := String(v.get("item", ""))
	var sold := bool(v.get("sold", false))
	var sw := CELL.x - 4
	g.rect(2, 2, sw, 40, k).rect(3, 3, sw - 2, 38, KitTerm.SCREEN)
	var cx := CELL.x / 2
	var cy := 22
	if sold:
		KitArt.text(g, "SOLD", cx - KitArt.text_width("SOLD") / 2, cy - 4, KitArt.c("ink", 4))
	else:
		match kind:
			"heart":
				var hs := KitArt.size("heart")
				KitTerm._blit_s(g, KitArt.sprite("heart"), cx - hs.x, cy - hs.y, 2)
			"weapon", "gun":
				if item != "":
					var gb := KitMods2.gun_buf(item)
					g.blit(gb, cx - gb.w / 2, cy - gb.h / 2)
			"mod":
				if item != "":
					var mc := KitCard.mod_card(item, false)
					g.blit(mc, cx - mc.w / 2, cy - mc.h / 2)
			"reroll":
				KitTerm.dice(g, cx - 6, cy - 6)
			"link":
				_link_lv(g, cx, cy, String(v.get("ramp", "cyan")), String(v.get("short", "")))
			"chip":
				if item != "":
					var ch := KitCard.chip(item, String(v.get("tag", "")), int(v.get("st", 0)))
					g.blit(ch, cx - ch.w / 2, cy - ch.h / 2)
	for yy in range(4, 41, 2):
		g.tint(3, yy, sw - 2, 1, KitArt.alpha(KitArt.c("mint", 3), 0.05))
	g.rect(2, 2, sw, 1, k).rect(2, 2, 1, 40, k)   # the screen's ink frame stays over the item
	g.rect(2, 41, sw, 1, k).rect(CELL.x - 3, 2, 1, 40, k)
	var py := 44
	if v.has("label"):   # M120.3: the training ground's cells (a module's state, FREE)
		KitTerm.label_pill(g, 2, py, sw, String(v["label"]))
	elif kind == "chip" or kind == "gun":
		KitTerm.label_pill(g, 2, py, sw, "+%d" % int(v.get("pays", 0)))
	elif sold:
		KitTerm.label_pill(g, 2, py, sw, "SOLD")
	elif bool(v.get("free", false)) or int(v.get("price", 0)) == 0:
		KitTerm.label_pill(g, 2, py, sw, "FREE")
	else:
		KitTerm.pill(g, 2, py, sw, int(v.get("price", 0)), bool(v.get("can", false)) and not bool(v.get("no", false)), bool(v.get("sel", false)))
	if bool(v.get("flash", false)):
		g.tint(3, 3, sw - 2, 38, KitArt.alpha(Color.WHITE, 0.6))
	if bool(v.get("sel", false)):
		KitTerm.brackets(g, Rect2i(0, 0, CELL.x, CELL.y), Color.WHITE)
	return g


## M117.6.1 (OC): a LINK LV UP: two chain links in the link's colour, "LV+" under them, its name.
static func _link_lv(g: KitBuf, cx: int, cy: int, ramp_name: String, short: String) -> void:
	var r := KitArt.ramp(ramp_name)
	var k := KitArt.ink()
	for i in 2:
		var x := cx - 9 + i * 7
		var y := cy - 12 + i * 3
		g.rect(x, y, 11, 7, k).rect(x + 1, y + 1, 9, 5, r[3]).rect(x + 3, y + 3, 5, 1, k).rect(x + 1, y + 1, 9, 1, r[4])
		g.rect(x + 3, y + 2, 5, 3, k).rect(x + 4, y + 3, 3, 1, KitTerm.SCREEN)
	KitArt.text(g, "LV+", cx - KitArt.text_width("LV+") / 2, cy + 1, r[4])
	if short != "":
		KitArt.text(g, short, cx - KitArt.text_width(short) / 2, cy + 10, r[3])


## The SELL page with nothing on it.
static func empty_note(s := "NOTHING TO SELL") -> KitBuf:
	var g := KitBuf.new(KitArt.text_width(s) + 2, 11)
	KitArt.text(g, s, 1, 1, KitArt.c("ink", 4))
	return g


# --- the slot machine ------------------------------------------------------------------------------

## The machine without its reels (MACHINE): three wall racks (gold caps; CHEATER: gold window
## frames), the breaker (`pulled`: down), the price tag (`price`); `caught`: dark red windows, red
## LEDs, a dead tag. `win`: the windows' frames lit gold. (CHEATER's suspicion is never drawn.)
static func machine(cheat: bool, caught: bool, pulled: bool, win: bool, price: int) -> KitBuf:
	var g := KitBuf.new(MACHINE.x, MACHINE.y)
	var k := KitArt.ink()
	var ib := KitArt.ramp("ink")
	var gd := KitArt.ramp("gold")
	var gy := KitArt.ramp("grey")
	var rd := KitArt.ramp("red")
	var mt := KitArt.ramp("mint")
	for r in 3:
		var x := r * RACK_STEP
		g.rect(x, 0, RACK.x, RACK.y, k)
		g.rect(x + 1, 1, RACK.x - 2, RACK.y - 2, ib[2]).rect(x + 1, 1, 1, RACK.y - 2, ib[3])
		# The gold cap: the rack is awake.
		g.rect(x + 1, 1, RACK.x - 2, 4, gd[3]).rect(x + 1, 1, RACK.x - 2, 1, gd[4]).rect(x + 1, 4, RACK.x - 2, 1, gd[1])
		for i in 4:
			g.put(x + 3 + i * 4, 2, gd[4]).put(x + 3 + i * 4, 3, gd[2])
		g.rect(x + 1, 5, RACK.x - 2, 1, gy[1])
		# The reel window's frame (the reel itself is drawn by the node, in the hole).
		var fr: Color = gd[4] if win else (gd[2] if cheat else k)
		if caught:
			fr = rd[1]
		g.rect(x + WINDOW.position.x - 1, WINDOW.position.y - 1, WINDOW.size.x + 2, WINDOW.size.y + 2, fr)
		g.rect(x + WINDOW.position.x, WINDOW.position.y, WINDOW.size.x, WINDOW.size.y, KitBuf.CLEAR)
		# Two drive bays with their LEDs under the window.
		for b in 2:
			var by := 21 + b * 4
			g.rect(x + 3, by, 9, 2, gy[1]).rect(x + 3, by, 9, 1, gy[2])
			var led: Color = rd[3] if caught else (mt[3] if b == 0 else gd[3])
			g.put(x + 13, by, led).put(x + 14, by, mt[1] if not caught else rd[1])
		g.rect(x + 1, RACK.y - 2, RACK.x - 2, 1, ib[1])
	# The breaker beside them: a handle in its slot, up or down.
	var bk := BREAKER
	g.rect(bk.position.x, bk.position.y, bk.size.x, bk.size.y, k).rect(bk.position.x + 1, bk.position.y + 1, bk.size.x - 2, bk.size.y - 2, ib[2])
	g.rect(bk.position.x + 1, bk.position.y + 1, bk.size.x - 2, 1, gy[2])
	var hy := bk.position.y + (9 if pulled or caught else 3)
	var o := KitArt.ramp("orange")
	g.rect(bk.position.x + 1, hy, 5, 4, o[2] if not caught else rd[1]).rect(bk.position.x + 1, hy, 5, 1, o[4] if not caught else rd[2])
	g.blit(price_tag(price, caught), TAG.position.x, TAG.position.y)
	return g


## The price tag (TAG.size), centred under the racks: an ink plate with a bevel, a bit and the cost
## in 5 x 7 digits, both on one centre line; dead (caught): dark, two dashes.
static func price_tag(price: int, dead := false) -> KitBuf:
	var g := KitBuf.new(TAG.size.x, TAG.size.y)
	var k := KitArt.ink()
	var br := KitArt.ramp("brick")
	var rd := KitArt.ramp("red")
	var gd := KitArt.ramp("gold")
	g.rect(0, 0, g.w, g.h, k)
	if dead:
		g.rect(1, 1, g.w - 2, g.h - 2, KitArt.c("ink", 1))
		g.rect(g.w / 2 - 6, g.h / 2, 5, 1, KitArt.c("grey", 1)).rect(g.w / 2 + 2, g.h / 2, 5, 1, KitArt.c("grey", 1))
		return g
	g.rect(1, 1, g.w - 2, g.h - 2, br[1])
	g.rect(1, 1, g.w - 2, 1, rd[3]).rect(1, 2, 1, g.h - 3, rd[2])
	g.rect(1, g.h - 2, g.w - 2, 1, br[0]).rect(g.w - 2, 2, 1, g.h - 4, br[0])
	# The bit and the digits, the pair centred.
	var bit := KitArt.sprite("bit", 0)
	var txt := str(price)
	var dw := txt.length() * 6 - 1   # the board's 5 x 7 silk digits, 1 px apart
	var w := bit.w + 3 + dw
	var x := (g.w - w) / 2
	g.blit(bit, x, (g.h - bit.h) / 2)
	for i in txt.length():
		KitArt.seg(g, x + bit.w + 3 + i * 6, (g.h - 7) / 2, txt[i], gd[4], 5, 7, 1)
	return g


## A reel's strip (WINDOW.size.x wide, SYM_H a symbol): the five symbols, each centred in its cell
## by its drawn pixels (equal margins; 1 px off only where an even size leaves no middle), the first
## again at the bottom so a turning window wraps. `cheat`: the seven is the jackpot's gold one.
static func strip(cheat: bool) -> KitBuf:
	var g := KitBuf.new(WINDOW.size.x, SYM_H * (SYMS + 1))
	g.rect(0, 0, g.w, g.h, KitArt.DEEP)
	for i in SYMS + 1:
		var b := symbol(i % SYMS, cheat)
		g.blit(b, (g.w - b.w) / 2, i * SYM_H + (SYM_H - b.h) / 2)
	return g


## Symbol `k` (KitCard.sym) trimmed to its drawn pixels.
static func symbol(k: int, cheat := false) -> KitBuf:
	var t := KitBuf.new(16, 16)
	KitCard.sym(t, k, 2, 2, 1, cheat)
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-1, -1)
	for j in t.h:
		for i in t.w:
			if t.filled(i, j):
				lo = Vector2i(mini(lo.x, i), mini(lo.y, j))
				hi = Vector2i(maxi(hi.x, i), maxi(hi.y, j))
	var g := KitBuf.new(hi.x - lo.x + 1, hi.y - lo.y + 1)
	for j in g.h:
		for i in g.w:
			if t.filled(lo.x + i, lo.y + j):
				g.put(i, j, t.at(lo.x + i, lo.y + j))
	return g


## Where symbol `sym` stands in the strip (its window's top row).
static func strip_y(sym: int) -> int:
	return posmod(sym, SYMS) * SYM_H


## A rack's dead window (caught): a red cross on dark red.
static func dead_window() -> KitBuf:
	var g := KitBuf.new(WINDOW.size.x, WINDOW.size.y)
	var rd := KitArt.ramp("red")
	g.rect(0, 0, g.w, g.h, rd[0])
	g.line(2, 2, g.w - 3, g.h - 3, rd[3]).line(g.w - 3, 2, 2, g.h - 3, rd[3])
	return g


## M117.6.1 (caught): an alarm lamp on the wall (LAMP): a steel base, a red dome; `frame` (0-3) is
## where its turning mirror throws the light (the dome's lit side); `lit` false: dark.
static func alarm_lamp(frame: int, lit: bool) -> KitBuf:
	var g := KitBuf.new(LAMP.x, LAMP.y)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var rd := KitArt.ramp("red")
	g.rect(0, LAMP.y - 3, LAMP.x, 3, k).rect(1, LAMP.y - 2, LAMP.x - 2, 1, gy[2])
	g.ell(LAMP.x / 2.0, 5.0, 4.6, 4.6, k)
	g.ell(LAMP.x / 2.0, 5.0, 3.6, 3.6, rd[2] if lit else rd[0])
	if lit:
		var spots := [Vector2i(3, 3), Vector2i(6, 2), Vector2i(7, 4), Vector2i(4, 5)]
		var sp: Vector2i = spots[posmod(frame, 4)]
		g.rect(sp.x, sp.y, 2, 2, rd[4]).put(sp.x, sp.y, Color.WHITE)
	g.rect(2, LAMP.y - 3, LAMP.x - 4, 1, gy[1])
	return g
