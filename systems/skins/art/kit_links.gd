class_name KitLinks
extends RefCounted
## M117.4 (mockup v37f, the owner's pick B): the LINKS chart, a reference card over the paused run
## (LinksChart opens it from the passives bar or Tab). Four pages on one panel, the game's 640 x 360
## art frame: 1 EDGES (two rack pairs, a link and none, and a floor chip becoming its widget), 2
## COLOURS (each link colour, its x1 / x2 / x3), 3 STACKING (a rack of three seams of one colour and
## the bar chip at x1..x3), 4 LEVELS (the levelled chip, its hover tags, the sum and the LV table).
## Every picture is the game's own art (widgets, teeth, chips, passive chips, the 5x7 font).
## Presentation only: the numbers come in `d` (LinksChart.data: the links, the modules' edges and
## tags, the boost per LV); no RNG, nothing of the run's rules is read here.

const W := 640
const H := 360
const PANEL := Rect2i(0, 0, 640, 360)   ## M118: the whole frame, as CODEX's board (was 12, 24, 616 x 330)
const TABS_X := 176                ## M118: right of the section tabs (was 120, right of the title)
const TAB_Y := 12                  ## M118: beside the section tabs (was 28)
const TAB_H := 15
const TAB_GAP := 4
const PAGES: Array[String] = ["EDGES", "COLOURS", "STACKING", "LEVELS"]
const FOOT := "TAB: BACK"
## M118 (owner 2026-12-13: "let's put it on TAB"): the chart's two sections, big tabs where the
## LINKS title was; CODEX is the Patch Notes board (KitBoard draws the same tabs in its header).
const SECTIONS: Array[String] = ["LINKS", "CODEX"]
const SECTION_X := 20
const SECTION_Y := 9               ## the same in both sections (the board's header)
const SECTION_H := 20
const SECTION_GAP := 4
## Page 2's x1 / x2 / x3 columns (their middles).
const COLX: Array[int] = [430, 490, 550]
## Page 1's pairs and page 3's rack (module ids; their colours are the data's edges).
const PAIR_LINK: Array[String] = ["infinite_ammo", "auto_fire"]
const PAIR_NONE: Array[String] = ["crates", "grapple"]
const FLOOR_ID := "crates"
const STACK: Array[String] = ["quick_draw", "champion", "fusion", "trainer"]
## Page 4's example: a link of two seams at LV 3, and the table's levels.
const EX_N := 2
const EX_LV := 3
const LV_ROWS := 6
const SPACE := 4                   ## a space in the 5x7 font, px (the rich lines' gap)


## The page `p` (0..3) on the panel, W x H, its tab lit; the rest of the frame left clear.
static func page(p: int, d: Dictionary) -> KitBuf:
	var b := KitBuf.new(W, H)
	_frame(b, p)
	match p:
		0:
			_edges(b, d)
		1:
			_colours(b, d)
		2:
			_stacking(b, d)
		_:
			_levels(b, d)
	return b


## M118: section `i`'s tab box, its top at `y` (clicks; the chart's at SECTION_Y, the board's at 9).
static func section_rect(i: int, y := SECTION_Y) -> Rect2i:
	var x := SECTION_X
	for j in SECTIONS.size():
		var w := KitArt.text_width(SECTIONS[j]) * 2 + 12
		if j == i:
			return Rect2i(x, y, w, SECTION_H)
		x += w + SECTION_GAP
	return Rect2i()


## Mobile: the open section's underline (board / chart px).
static func underline_rect(i: int, y := SECTION_Y) -> Rect2:
	var r := section_rect(i, y)
	return Rect2(r.position.x + 6, r.position.y + r.size.y - 2, KitArt.text_width(SECTIONS[i]) * 2, 2)


## Mobile: the open section's underline breathes (a brighter mint fading in and out over it; `calm`,
## reduce_flashing: it stays as baked), so it reads as a tab to switch.
static func breathe(on: CanvasItem, active: int, at: Vector2, t: float, calm: bool) -> void:
	if calm:
		return
	var r := underline_rect(active)
	var a := 0.5 + 0.5 * sin(t * 2.6)
	on.draw_rect(Rect2(at + r.position, r.size), KitArt.alpha(KitArt.c("mint", 4), a))
	on.draw_rect(Rect2(at + r.position + Vector2(0, -1), Vector2(r.size.x, 1)), KitArt.alpha(KitArt.c("mint", 3), a * 0.35))


## M118: the two section tabs, `active` lit (mint), the other dark; their tops at `y`.
static func section_tabs(b: KitBuf, active: int, y: int) -> void:
	# Polish (owner 2026-12-15: "underline the current section"): no boxes (a filled box read as a
	# button). The open section's name is bright with a 2 px mint underline (an ink edge under it);
	# the other's is dim. The boxes stay as the click areas (section_rect).
	var ink := KitArt.ink()
	for i in SECTIONS.size():
		var r := section_rect(i, y)
		var on := i == active
		text(b, SECTIONS[i], r.position.x + 6, r.position.y + 2, KitArt.c("bone", 4) if on else KitArt.c("grey", 2), 2)
		if on:
			var w := KitArt.text_width(SECTIONS[i]) * 2
			b.rect(r.position.x + 5, r.position.y + r.size.y - 2, w + 2, 3, ink)
			b.rect(r.position.x + 6, r.position.y + r.size.y - 2, w, 2, KitArt.c("mint", 3))


## Tab `i`'s box on the frame (clicks).
static func tab_rect(i: int) -> Rect2i:
	var x := TABS_X
	for j in PAGES.size():
		var w := KitArt.text_width(_tab_label(j)) + 10
		if j == i:
			return Rect2i(x, TAB_Y, w, TAB_H)
		x += w + TAB_GAP
	return Rect2i()


static func _tab_label(i: int) -> String:
	return "%d %s" % [i + 1, PAGES[i]]


# --- the frame ----------------------------------------------------------------------------------

static func _frame(b: KitBuf, p: int) -> void:
	var ink := KitArt.ink()
	# M118 (owner: "links should be fullscreen"): the whole frame, laid out as CODEX's board (an ink
	# edge, a 3 px rim, the face), in LINKS' own colours: a mint rim, the old see-through face made solid.
	var mint := KitArt.ramp("mint")
	b.rect(0, 0, W, H, ink)
	b.rect(2, 2, W - 4, H - 4, mint[0]).rect(2, 2, W - 4, 1, mint[2]).rect(2, H - 3, W - 4, 1, KitArt.plate_lo(mint))
	b.rect(5, 5, W - 10, H - 10, ink).rect(6, 6, W - 12, H - 12, ink.lerp(KitArt.c("ink", 1), 0.6))
	section_tabs(b, 0, SECTION_Y)
	for i in PAGES.size():
		var t := tab_rect(i)
		var on := i == p
		b.rect(t.position.x, t.position.y, t.size.x, t.size.y, ink)
		b.rect(t.position.x + 1, t.position.y + 1, t.size.x - 2, t.size.y - 2, KitArt.c("gold", 2) if on else KitArt.c("ink", 1))
		if on:
			b.rect(t.position.x + 1, t.position.y + 1, t.size.x - 2, 1, KitArt.c("gold", 4))
		if on:
			KitArt.text(b, _tab_label(i), t.position.x + 5, t.position.y + 3, ink)
		else:
			text(b, _tab_label(i), t.position.x + 5, t.position.y + 3, KitArt.c("bone", 3))
	text(b, FOOT, 612 - KitArt.text_width(FOOT), 16, KitArt.c("bone", 2))
	b.rect(14, 35, 612, 1, KitArt.c("ink", 2))   # M118: the board's header line


# --- page 1: EDGES ------------------------------------------------------------------------------

static func _edges(b: KitBuf, d: Dictionary) -> void:
	var edges: Dictionary = d["edges"]
	var link := stack(PAIR_LINK, edges)
	var none := stack(PAIR_NONE, edges)
	blit_s(b, link["buf"], 40, 60, 2)
	blit_s(b, none["buf"], 464, 54, 2)
	var sy := 13 + KitCard.WH            # a pair's seam row in its own buffer
	var ly := 60 + sy * 2
	var ny := 54 + sy * 2
	# The link: the two edges that touch ringed in their colour, arrows to the words.
	var lc := String((edges[PAIR_LINK[0]] as Array)[1])
	var cy := KitArt.c(lc, 3)
	side_ring(b, 41, ly - 5, 134, 11, cy)
	side_ring(b, 41, ly + 8, 134, 11, cy)
	arrow_l(b, 180, 196, ly, cy)
	arrow_l(b, 180, 196, ly + 13, cy)
	b.rect(196, ly, 2, 15, cy)
	text(b, "THESE TOUCH", 204, ly - 2, KitArt.c("bone", 4))
	text(b, "SAME COLOUR", 204, ly + 9, cy, 2)
	tick(b, 206, ly + 32)
	text(b, "= LINK", 222, ly + 29, KitArt.c("lime", 4), 2)
	# No link: the gap's two colours.
	var up := String((edges[PAIR_NONE[0]] as Array)[1])
	var dn := String((edges[PAIR_NONE[1]] as Array)[0])
	arrow_r(b, 436, 458, ny + 11, KitArt.c("red", 3))
	text(b, up.to_upper(), 430 - KitArt.text_width(up.to_upper()) * 2, ny - 2, KitArt.c(up, 3), 2)
	text(b, dn.to_upper(), 430 - KitArt.text_width(dn.to_upper()) * 2, ny + 20, KitArt.c(dn, 3), 2)
	cross(b, 441, ny + 18)
	text(b, "NO LINK", 430 - KitArt.text_width("NO LINK") * 2, ny + 42, KitArt.c("red", 4), 2)
	# The floor chip left of its widget, on the widget's axis; an arrow to it, and a dotted lead from
	# each of its bars to the widget's teeth of that colour.
	var fc := floor_chip(FLOOR_ID, String(d["tags"].get(FLOOR_ID, "")), edges, int(d.get("heat", -1)))
	var s := 2
	var wtop := 54 + 13 * 2                      # the Crates widget's top row (under its top teeth)
	var wmid := wtop + KitCard.WH                # its middle row (44 rows at 2x)
	var top := wmid - fc.h * s / 2
	var cx := 384
	b.tint(cx + 4, top + fc.h * s + 2, fc.w * s - 8, 3, KitArt.alpha(KitArt.ink(), 0.5))   # its shadow
	blit_s(b, fc, cx, top, s)
	arrow_r(b, cx + fc.w * s + 5, 459, wmid - 1, KitArt.c("bone", 3))
	var bar_c := cx + (roundi((fc.w - 6) / 2.0) + 3) * s
	var t_top := wtop - 4                         # the widget's top teeth row (its bracket touches the case)
	var t_bot := wtop + KitCard.WH * 2 + 4        # its bottom teeth row
	var e: Array = edges[FLOOR_ID]
	dot_lead(b, [Vector2i(bar_c, top - 2), Vector2i(bar_c, t_top), Vector2i(471, t_top)], KitArt.c(String(e[0]), 3))
	var below := top + fc.h * s
	dot_lead(b, [Vector2i(bar_c, below + 1), Vector2i(bar_c, below + 9), Vector2i(452, below + 9), Vector2i(452, t_bot),
		Vector2i(471, t_bot)], KitArt.c(String(e[1]), 3))
	centred(b, Mobile.copy("DRAG MODULES ON THE RACK TO MATCH", "SWAP MODULES IN THE LEFT TAB TO MATCH"), 320, 330, KitArt.c("bone", 3))


# --- page 2: COLOURS ----------------------------------------------------------------------------

static func _colours(b: KitBuf, d: Dictionary) -> void:
	for n in 3:
		centred(b, "x%d" % (n + 1), COLX[n], 51, KitArt.c("bone", 4 if n == 0 else 3))
	var head := "LINKS OF ONE COLOUR:"
	text(b, head, 398 - KitArt.text_width(head), 51, KitArt.c("bone", 2))
	var links: Array = d["links"]
	for i in links.size():
		var l: Dictionary = links[i]
		var y := 62 + i * 57
		var c := String(l["colour"])
		box(b, 40, y, 560, 53)
		blit_s(b, KitSlots.joint(KitSlots.MESH_D, {"pin": c, "tone": "hi"}, {"pin": c, "tone": "hi"}), 52, y + 20, 2)
		blit_s(b, link_chip(l, 1, false), 200, y + 6, 3)
		text(b, String(l["name"]), 250, y + 9, KitArt.c(c, 4), 2)
		text(b, stat_of(l), 250, y + 31, KitArt.c("bone", 3))
		for n in 3:
			count_text(b, total(l, n + 1), COLX[n], y + 19, c, n + 1, 2, true)


# --- page 3: STACKING ---------------------------------------------------------------------------

static func _stacking(b: KitBuf, d: Dictionary) -> void:
	var st := stack(STACK, d["edges"])
	var buf: KitBuf = st["buf"]
	var ry := roundi((60 + 326) / 2.0 - buf.h / 2.0)   # the rack centred on the three rows
	var links: Array = d["links"]
	var l: Dictionary = links[0]
	var c := String(l["colour"])
	for s: Dictionary in st["seams"]:
		glow(b, 46, ry + int(s["y"]), 56, int(s["h"]), KitArt.c(c, 3), 0.45, 4)
	b.blit(buf, 40, ry)
	var k := 0
	for s: Dictionary in st["seams"]:
		var mid := ry + int(s["y"]) + int(s["h"]) / 2
		b.rect(110, mid - 1, 8, 2, KitArt.c(c, 4))
		text(b, str(k + 1), 122, mid - 7, KitArt.c(c, 4), 2)
		k += 1
	for n in range(1, 4):
		var y := 60 + (n - 1) * 92
		var x := 200
		var mid := y + 13 + 28
		box(b, x, y, 400, 82)
		if n == 3:
			glow(b, x + 16, y + 13, 52, 56, KitArt.c(c, 3), 0.5, 6)
		blit_s(b, link_chip(l, n, false), x + 16, y + 13, 4)
		count_text(b, "x%d" % n, x + 88, mid - 12, c, n, 3, false)
		var pw := count_text(b, total(l, n), x + 160, mid - 12, c, n, 3, false)
		text(b, stat_of(l), x + 160 + pw + 8, mid + 3, KitArt.c("bone", 3))
		var hint := "1 LINK: 1 PIP" if n == 1 else ("2 LINKS: 2 PIPS" if n == 2 else "3 LINKS: RIM GLOWS")
		text(b, hint, x + 88, y + 68, KitArt.c("bone", 2))
	centred(b, "ON THE BAR", 400, 336, KitArt.c("bone", 2))


# --- page 4: LEVELS -----------------------------------------------------------------------------

static func _levels(b: KitBuf, d: Dictionary) -> void:
	var links: Array = d["links"]
	var l: Dictionary = links[0]
	var c := String(l["colour"])
	var step := float(d["step"])
	var gold := KitArt.ramp("gold")
	blit_s(b, link_chip(l, EX_N, true), 40, 58, 5)
	text(b, "GOLD CORNER", 112, 60, gold[4])
	text(b, "= LEVEL", 112, 71, gold[4])
	count_text(b, "x%d" % EX_N, 112, 98, c, EX_N, 2, false)
	var tips: Array = d.get("tips", [])
	for j in tips.size():
		blit_s(b, tip_tag(tips[j]), 40, 140 + j * 28, 2)
	# The sum.
	box(b, 40, 236, 396, 82)
	var base := pct(float(l["amount"]))
	var add := pct(step * EX_LV)
	var x := 52
	x = rich(b, [["(" + base, KitArt.c(c, 4)], ["+", KitArt.c("bone", 4)], [add, gold[4]], ["(LV %d))" % EX_LV, gold[3]]], x, 244, 2)
	x = 52
	x = rich(b, [["x %d" % EX_N, KitArt.c(c, 4)], ["=", KitArt.c("bone", 4)], [total(l, EX_N, step * EX_LV), KitArt.c("bone", 4)]], x, 268, 3)
	text(b, "EACH LV: %s ON EVERY LINK OF ITS COLOUR, FOR THE RUN" % ("+" + pct(step)), 52, 302, KitArt.c("bone", 3))
	b.blit(KitArt.link_chip(c, 0), 40, 330)
	text(b, "LV FROM THE ARMORY (LINK BOOST) OR A LINK CHIP", 56, 329, KitArt.c("bone", 2))
	# The LV table: per link (base + n x step), then the x2 total.
	box(b, 446, 56, 154, 262)
	text(b, "%s x%d" % [String(l["name"]), EX_N], 454, 62, KitArt.c(c, 4))
	text(b, "LV", 456, 76, KitArt.c("bone", 2))
	text(b, "PER LINK", 482, 76, KitArt.c("bone", 2))
	centred(b, "x%d" % EX_N, 572, 76, KitArt.c(c, 4))
	for lv in LV_ROWS:
		var y := 90 + lv * 36
		text(b, str(lv), 458, y, gold[4] if lv > 0 else KitArt.c("bone", 3), 2)
		text(b, base if lv == 0 else "%s + %s" % [base, pct(step * lv)], 482, y + 4, gold[3] if lv > 0 else KitArt.c("bone", 3))
		count_text(b, total(l, EX_N, step * lv), 572, y, c, EX_N, 2, true)
		if lv == EX_LV:
			KitTerm.brackets(b, Rect2i(450, y - 4, 146, 22), KitArt.WHITE)


# --- the numbers --------------------------------------------------------------------------------

## "15%" for 0.15 (no sign).
static func pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


## Link `l`'s total with `n` seams, each raised by `extra`: "+30%", "-45%" (its readout's sign).
static func total(l: Dictionary, n: int, extra := 0.0) -> String:
	var sg := "-" if String(l["readout"]).begins_with("-") else "+"
	return sg + "%d%%" % roundi((float(l["amount"]) + extra) * n * 100.0)


## What link `l` raises ("FIRE RATE"): its readout past the amount.
static func stat_of(l: Dictionary) -> String:
	var r := String(l["readout"])
	return r.substr(r.find(" ") + 1)


# --- the pictures -------------------------------------------------------------------------------

## A rack of `ids` as the tower draws it: an open top edge, each widget, each seam meshed (6 rows)
## when the upper's bottom colour is the lower's top colour, else open (12 rows), an open bottom.
## {buf, seams: [{y, h, colour ("" none)}]}.
static func stack(ids: Array, edges: Dictionary) -> Dictionary:
	var h := 26 + KitCard.WH * ids.size()
	for i in ids.size() - 1:
		h += 7 if _link(ids[i], ids[i + 1], edges) != "" else 13
	var b := KitBuf.new(KitSlots.JW, h)
	var seams: Array = []
	var wy := 13
	b.blit(KitSlots.joint(KitSlots.OPEN_D, {}, {"pin": String((edges[ids[0]] as Array)[0]), "tone": "open"}), 0, 0)
	for i in ids.size():
		b.blit(KitCard.widget(String(ids[i]), {}, 0.0, 1, false), KitTower.UX, wy)
		var fa := wy + KitCard.WH
		var bot := String((edges[ids[i]] as Array)[1])
		if i + 1 < ids.size():
			var c := _link(ids[i], ids[i + 1], edges)
			if c != "":
				b.blit(KitSlots.joint(KitSlots.MESH_D, {"pin": c, "tone": "hi"}, {"pin": c, "tone": "hi"}), 0, fa)
				seams.append({"y": fa, "h": 7, "colour": c})
				wy = fa + 7
			else:
				var top := String((edges[ids[i + 1]] as Array)[0])
				b.blit(KitSlots.joint(KitSlots.OPEN_D, {"pin": bot, "tone": "open"}, {"pin": top, "tone": "open"}), 0, fa)
				seams.append({"y": fa, "h": 13, "colour": ""})
				wy = fa + 13
		else:
			b.blit(KitSlots.joint(KitSlots.OPEN_D, {"pin": bot, "tone": "open"}, {}), 0, fa)
	return {"buf": b, "seams": seams}


static func _link(upper: String, lower: String, edges: Dictionary) -> String:
	var u: Array = edges.get(upper, ["", ""])
	var l: Array = edges.get(lower, ["", ""])
	return String(u[1]) if String(u[1]) != "" and String(u[1]) == String(l[0]) else ""


## A V0.1 chip as it lies on the floor (ChipDrop): the chip outlined, a 6 x 2 bar of its top colour
## over its top border and of its bottom colour over its bottom border (no glow).
static func floor_chip(id: String, tag: String, edges: Dictionary, heat := -1) -> KitBuf:
	var b := KitCard.chip(id, tag, 0, heat).outlined(KitArt.ink())
	var e: Array = edges.get(id, ["", ""])
	var x := roundi((b.w - 6) / 2.0)
	for i in 2:
		if String(e[i]) == "":
			continue
		var r := KitArt.ramp(String(e[i]))
		var y := b.h - 2 if i == 1 else 0
		b.rect(x - 1, y, 8, 2, KitArt.ink()).rect(x, y, 6, 2, r[2]).rect(x, y, 6, 1, r[3])
	return b


## Link `l`'s chip on the passives bar: `n` foot pips lit, `boosted` its gold corner.
static func link_chip(l: Dictionary, n: int, boosted: bool) -> KitBuf:
	var r: Array = l["ramp"]
	return KitRoute.buff_chip(l["glyph"], r, r, -1.0, false, "snap", n, boosted)


## One of the bar's hover tags ([text, colour] or [text, colour, tail, tail colour]), as BuffBar
## draws it: the rack's dark tag, its tail in its own colour.
static func tip_tag(line: Array) -> KitBuf:
	var t := String(line[0])
	var tail := String(line[2]) if line.size() > 3 else ""
	var g := KitSlots.tag(t + tail, line[1])
	if tail != "":
		KitArt.text(g, tail, 3 + KitArt.text_width(t + tail) - KitArt.text_width(tail), 2, line[3])
	return g


## `src` laid on `b` at `s` times its size.
static func blit_s(b: KitBuf, src: KitBuf, x: int, y: int, s: int) -> void:
	if s == 1:
		b.blit(src, x, y)
		return
	for j in src.h:
		for i in src.w:
			var c := src.at(i, j)
			if c.a <= 0.0:
				continue
			if c.a >= 1.0:
				b.rect(x + i * s, y + j * s, s, s, c)
			else:
				b.tint(x + i * s, y + j * s, s, s, c)


## Text in the 5x7 font at `s` times its size, an ink shadow `s` px down-right. Returns its width.
static func text(b: KitBuf, s: String, x: int, y: int, col: Color, sc := 1) -> int:
	if sc == 1:
		KitArt.text(b, s, x, y, col, false, null, KitArt.ink())
		return KitArt.text_width(s)
	blit_s(b, KitArt.text_buf(s, KitArt.ink()), x + sc, y + sc, sc)
	blit_s(b, KitArt.text_buf(s, col), x, y, sc)
	return KitArt.text_width(s) * sc


static func centred(b: KitBuf, s: String, cx: int, y: int, col: Color, sc := 1) -> int:
	return text(b, s, roundi(cx - KitArt.text_width(s) * sc / 2.0), y, col, sc)


## Parts [[text, colour], ...] one after another, a space between; returns the x after the last.
static func rich(b: KitBuf, parts: Array, x: int, y: int, sc := 1) -> int:
	for p: Array in parts:
		x += text(b, String(p[0]), x, y, p[1], sc) + SPACE * sc
	return x


## A count's number (M117.4, the owner's pick B): x1 in its colour's light step, x2 its lightest,
## x3 white with a 1 px glow in the colour (the bar chip's rim brightens at three). Returns its width.
static func count_text(b: KitBuf, s: String, x: int, y: int, colour: String, n: int, sc: int, centre: bool) -> int:
	var r := KitArt.ramp(colour)
	if centre:
		x = roundi(x - KitArt.text_width(s) * sc / 2.0)
	if n < 3:
		return text(b, s, x, y, r[3] if n <= 1 else r[4], sc)
	var ink := KitArt.text_buf(s, KitArt.ink())
	var halo := KitArt.text_buf(s, r[2])
	blit_s(b, ink, x + sc, y + sc, sc)
	for o: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		blit_s(b, halo, x + o.x, y + o.y, sc)
	blit_s(b, KitArt.text_buf(s, KitArt.WHITE), x, y, sc)
	return KitArt.text_width(s) * sc


static func box(b: KitBuf, x: int, y: int, w: int, h: int) -> void:
	b.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("ink", 1)).rect(x + 1, y + 1, w - 2, 1, KitArt.c("ink", 2))


## A soft halo: `r` see-through rects, each 1 px wider.
static func glow(b: KitBuf, x: int, y: int, w: int, h: int, col: Color, a: float, r: int) -> void:
	for i in range(r, 0, -1):
		b.tint(x - i, y - i, w + 2 * i, h + 2 * i, KitArt.alpha(col, a / r))


## An arrow pointing right, x1 to its tip at x2 (2 rows thick).
static func arrow_r(b: KitBuf, x1: int, x2: int, y: int, col: Color) -> void:
	b.rect(x1, y, x2 - x1 - 3, 2, col)
	for i in 4:
		b.rect(x2 - 4 + i, y - 3 + i, 1, 8 - 2 * i, col)


## An arrow pointing left, its tip at x1, its tail at x2.
static func arrow_l(b: KitBuf, x1: int, x2: int, y: int, col: Color) -> void:
	b.rect(x1 + 3, y, x2 - x1 - 3, 2, col)
	for i in 4:
		b.rect(x1 + i, y + 1 - i, 1, 2 * i, col)
	b.rect(x1, y, 1, 2, col)


## A ring that stays off the art: a [ on the left and a ] on the right, ink-lined.
static func side_ring(b: KitBuf, x: int, y: int, w: int, h: int, col: Color) -> void:
	var ink := KitArt.ink()
	for side in 2:
		var a := x if side == 0 else x + w - 2
		var arm := a + 2 if side == 0 else a - 3
		var arm_c := a + 2 if side == 0 else a - 2
		b.rect(a - 1, y - 1, 4, h + 2, ink).rect(a, y, 2, h, col)
		b.rect(arm, y - 1, 4, 4, ink).rect(arm, y + h - 3, 4, 4, ink)
		b.rect(arm_c, y, 3, 2, col).rect(arm_c, y + h - 2, 3, 2, col)


## A dotted lead along `pts` (straight runs), a dot every 3 px, ending in a small [ (7 rows) whose
## right side touches what it points at.
static func dot_lead(b: KitBuf, pts: Array, col: Color) -> void:
	var k := 0
	for i in pts.size() - 1:
		var p0: Vector2i = pts[i]
		var p1: Vector2i = pts[i + 1]
		var n := maxi(absi(p1.x - p0.x), absi(p1.y - p0.y))
		for j in n:
			if k % 3 == 0:
				b.put(p0.x + signi(p1.x - p0.x) * j, p0.y + signi(p1.y - p0.y) * j, col)
			k += 1
	var e: Vector2i = pts[pts.size() - 1]
	b.rect(e.x + 1, e.y - 3, 1, 7, col).rect(e.x + 2, e.y - 3, 2, 1, col).rect(e.x + 2, e.y + 3, 2, 1, col)


## A tick (11 x 9), ink-lined.
static func tick(b: KitBuf, x: int, y: int) -> void:
	var px: Array[Vector2i] = [Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7), Vector2i(4, 6), Vector2i(5, 5),
		Vector2i(6, 4), Vector2i(7, 3), Vector2i(8, 2), Vector2i(9, 1), Vector2i(10, 0)]
	for p in px:
		b.rect(x + p.x - 1, y + p.y - 1, 3, 3, KitArt.ink())
	for p in px:
		b.rect(x + p.x, y + p.y, 1, 2, KitArt.c("lime", 4))


## The swap preview's red X with an amber core (12 x 9).
static func cross(b: KitBuf, x: int, y: int) -> void:
	b.blit(KitSlots.crack(), x, y)
