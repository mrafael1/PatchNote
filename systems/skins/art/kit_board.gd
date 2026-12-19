class_name KitBoard
extends RefCounted
## M118 (mockup v38d, owner 2026-12-13: "I like this 1st iteration"): the Patch Notes board, a
## hardware diagnostic PCB (cobalt grid, copper border, cream name tags) at the game's 640 x 360 art
## frame. Each secret combo sits in paired IC sockets: a found one shows its chips seated, bridged by
## lit gold traces, its name on a cream tag; an unfound one shows empty sockets on dead traces,
## hinted only by its members' tag colours (a pad in each socket). FOCUS's two recipes share one
## cell: KATANA, ANTICIPATION, an OR plate, SLOW MOTION. One board holds PER pairs and a row of
## BIG_PER combos of 3+ chips; more combos make more boards (PatchBoard flips them).
## Also the WHAT'S NEW card (mockup v38c): a cream digest over the title, 5 rows at most.
## Presentation only: the combos, the modules' tags and titles come in `d` (PatchBoard.data); no
## RNG, nothing of the run's rules is read here.

const W := 640
const H := 360
const SW := 26                     ## a socket
const SH := 30
const GAP := 14                    ## between two sockets (the traces)
const OR_GAP := 26                 ## before an OR socket (the plate)
const PER := 20                    ## pairs on one board (5 columns, 4 rows)
const BIG_PER := 3                 ## 3+ chip combos on one board (one row)
const COL0 := 15
const COLW := 122
const ROW0 := 42
const ROWH := 53
const BIGY := ROW0 + 4 * ROWH + 4
const READ := Rect2i(24, 308, 592, 44)   ## SYSOP's readout
const ARROW_Y := 158                      ## the side arrows' top
const TITLE := "CODEX"                    ## Polish (owner 2026-12-15): was PATCH NOTES (the hub's folder says CODEX)
const PAGER_Y := 16                       ## the board plate's arrows' top
const NEWS_W := 320                       ## the WHAT'S NEW card
const NEWS_ROW := 40


static func col(name: String) -> Color:
	match name:
		"board":
			return Color.html("#10173f")
		"grid":
			return Color.html("#18225a")
		"grid2":
			return Color.html("#1f2c68")
		"dead":
			return Color.html("#263a7e")
		"copper":
			return Color.html("#d2691e")
		"screen":
			return Color.html("#0a1512")
	return KitArt.ink()


# --- layout ---------------------------------------------------------------------------------------

## The sockets of entry `e`: its members, then its OR alternative.
static func sockets(e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for m: String in e["mem"]:
		out.append(m)
	if String(e.get("alt", "")) != "":
		out.append(String(e["alt"]))
	return out


## The gap before socket `i` of `e`.
static func gap_at(e: Dictionary, i: int) -> int:
	return OR_GAP if String(e.get("alt", "")) != "" and i == sockets(e).size() - 1 else GAP


## Socket `i`'s x from the cell's left.
static func sx(e: Dictionary, i: int) -> int:
	var x := 0
	for k in range(1, i + 1):
		x += SW + gap_at(e, k)
	return x


static func cell_w(e: Dictionary) -> int:
	return sx(e, sockets(e).size() - 1) + SW


## Places `entries` (pairs and 3+ combos, in table order) on boards: each gets "ref" (U01...),
## "page", "cx", "y", "box" (the hover / pick box). Returns the number of boards.
static func layout(entries: Array) -> int:
	var p := 0
	var b := 0
	var rows := {}
	var top := 0
	for v: Variant in CardCombos.REFS.values():
		top = maxi(top, int(v))
	var extra := 0
	for i in entries.size():
		var e: Dictionary = entries[i]
		# M138.2: the frozen number (CardCombos.REFS); a row without one (a test's made-up row) after them all.
		var n := CardCombos.ref_of(String(e.get("name", "")))
		if n <= 0:
			extra += 1
			n = top + extra
		e["ref"] = "U%02d" % n
		if (e["mem"] as Array).size() == 2:
			var k := p % PER
			e["page"] = p / PER
			p += 1
			e["cx"] = COL0 + (k % 5) * COLW + COLW / 2
			e["y"] = ROW0 + (k / 5) * ROWH
			e["w"] = COLW - 4
		else:
			e["page"] = b / BIG_PER
			b += 1
			if not rows.has(e["page"]):
				rows[e["page"]] = []
			(rows[e["page"]] as Array).append(e)
	for pg: int in rows:
		var row: Array = rows[pg]
		var tot := 0
		for e: Dictionary in row:
			tot += cell_w(e)
		var sp := (610 - tot) / (row.size() + 1)
		var x := COL0 + sp
		for e: Dictionary in row:
			var w := cell_w(e)
			e["cx"] = x + w / 2
			e["y"] = BIGY
			e["w"] = w + 12
			x += w + sp
	var pages := 1
	for e: Dictionary in entries:
		e["box"] = Rect2i(int(e["cx"]) - int(e["w"]) / 2, int(e["y"]) - 3, int(e["w"]), 50)
		pages = maxi(pages, int(e["page"]) + 1)
	return pages


## The live traces of a found entry (gold, between seated sockets): [x, y, length] rows, board px.
static func live_traces(e: Dictionary) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var ids := sockets(e)
	var x0 := int(e["cx"]) - cell_w(e) / 2
	for i in range(1, ids.size()):
		if String(e.get("alt", "")) != "" and i == ids.size() - 1:
			continue   # the OR plate
		var gp := gap_at(e, i)
		var gx := x0 + sx(e, i) - gp
		for k in 3:
			out.append(Vector3i(gx + 1, int(e["y"]) + 9 + k * 5, gp - 2))
	return out


## Where entry `e`'s NEW flag sits (23 x 9).
static func new_at(e: Dictionary) -> Vector2i:
	return Vector2i(int(e["cx"]) - cell_w(e) / 2 + cell_w(e) - 10, int(e["y"]) - 6)


## The side arrow toward board `dir` (-1 left, 1 right), 7 x 25 (clicks: a little wider).
static func arrow_rect(dir: int) -> Rect2i:
	# Polish (owner 2026-12-15): 1 px of board between each arrow's ink and the border's (they touched).
	return Rect2i(8 if dir < 0 else 625, ARROW_Y, 7, 25)


# --- the board ------------------------------------------------------------------------------------

## Board `page`, everything that stands still. `d`: "entries" (laid out), "found" / "fresh"
## ({name: true}), "pages", "build", "keyl" (the label of the physical Q key), "mods"
## ({id: {tag, ramp, title}}).
static func board(page: int, d: Dictionary) -> KitBuf:
	var b := KitBuf.new(W, H)
	var k := KitArt.ink()
	var cu := KitArt.ramp("orange")
	b.rect(0, 0, W, H, k)
	b.rect(2, 2, 636, 356, cu[1]).rect(2, 2, 636, 1, cu[3]).rect(2, 357, 636, 1, cu[0])
	b.rect(5, 5, 630, 350, k).rect(6, 6, 628, 348, col("board"))
	for x in range(14, 634, 8):
		b.rect(x, 6, 1, 348, col("grid"))
	for y in range(10, 354, 8):
		b.rect(6, y, 628, 1, col("grid"))
	for x in range(14, 634, 32):
		for y in range(10, 354, 32):
			b.put(x, y, col("grid2"))
	for hole: Vector2i in [Vector2i(13, 13), Vector2i(626, 13), Vector2i(13, 346), Vector2i(626, 346)]:
		b.rect(hole.x - 3, hole.y - 4, 7, 9, cu[0]).rect(hole.x - 4, hole.y - 3, 9, 7, cu[0])
		b.rect(hole.x - 3, hole.y - 3, 7, 7, col("copper")).rect(hole.x - 3, hole.y - 3, 7, 1, cu[3]).rect(hole.x - 1, hole.y - 1, 3, 3, k)
	_header(b, page, d)
	b.rect(14, 35, 612, 1, col("grid2"))
	var entries: Array = d["entries"]
	var cells: Array = entries.filter(func(e: Dictionary) -> bool: return int(e["page"]) == page)
	var pairs := cells.filter(func(e: Dictionary) -> bool: return (e["mem"] as Array).size() == 2).size()
	if pairs < cells.size():   # the bus between the pair rows and the 3+ row
		b.rect(14, BIGY - 7, 612, 1, col("dead"))
		_via(b, 18, BIGY - 7)
		_via(b, 622, BIGY - 7)
		var lab := "3+ CHIPS"
		var lw := KitArt.text_width(lab)
		b.rect(320 - lw / 2 - 4, BIGY - 11, lw + 8, 9, col("board"))
		KitLinks.centred(b, lab, 320, BIGY - 10, KitArt.c("floor", 4))
	for k2 in range(pairs, PER):   # free pair spots: unpopulated footprints
		var cx := COL0 + (k2 % 5) * COLW + COLW / 2
		var y := ROW0 + (k2 / 5) * ROWH
		for x: int in [cx - 33, cx + 7]:
			for dd in range(0, SW, 4):
				b.rect(x + dd, y, 2, 1, col("dead")).rect(x + dd, y + SH - 1, 2, 1, col("dead"))
			for dd in range(0, SH, 4):
				b.rect(x, y + dd, 1, 2, col("dead")).rect(x + SW - 1, y + dd, 1, 2, col("dead"))
	var pages := int(d.get("pages", 1))
	if pages > 1 and not Mobile.is_mobile():   # a phone: big arrows outside the frame (PatchBoard.out_arrow_rect)
		if page > 0:
			_side_arrow(b, -1)
		if page < pages - 1:
			_side_arrow(b, 1)
	for e: Dictionary in cells:
		_cell(b, e, d)
	# The readout's frame (PatchBoard lays SYSOP and the lines on it).
	var r := READ
	b.rect(r.position.x + 1, r.position.y, r.size.x - 2, r.size.y, k).rect(r.position.x, r.position.y + 1, r.size.x, r.size.y - 2, k)
	b.rect(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, col("screen")).rect(r.position.x + 1, r.position.y + 1, r.size.x - 2, 1, KitArt.c("mint", 0))
	return b


## The header: the silk title, the board's rev, a LED per combo (this board's a step brighter), the
## board plate (two boards or more) and the counter.
static func _header(b: KitBuf, page: int, d: Dictionary) -> void:
	var k := KitArt.ink()
	var found: Dictionary = d["found"]
	var entries: Array = d["entries"]
	var hx := 164
	if bool(d.get("sections", false)):   # M118: in the Tab chart, its LINKS | CODEX tabs take the title's place
		KitLinks.section_tabs(b, 1, KitLinks.SECTION_Y)
		hx = KitLinks.section_rect(1).end.x + 8
	else:
		KitLinks.text(b, TITLE, 24, 11, KitArt.c("bone", 4), 2)
	KitLinks.text(b, "DIAG BOARD REV " + String(d.get("build", "")), hx, 11, KitArt.c("floor", 4))
	var pages := int(d.get("pages", 1))
	var xr := 486
	var s := "BOARD %d/%d" % [page + 1, pages]
	var w := KitArt.text_width(s)
	# Polish (owner 2026-12-15: "the board plate hides combo lights"): the lights end 4 px before the
	# board plate (or the counter): their pitch shrinks from 7 to 5 px (neighbours share an ink edge)
	# to fit. 44 combos at 7 px ran 8 lights under the plate.
	var stop := (xr - w - 34 if pages > 1 else 496) - 4
	var pitch := clampi((stop - hx) / maxi(entries.size(), 1), 5, 7)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var on := found.has(String(e["name"]))
		var x := hx + i * pitch   # M151: led_x says the same (the reveal lights them one by one)
		b.rect(x - 1, 21, 6, 6, k).rect(x, 22, 4, 4, KitArt.c("gold", 2) if on else KitArt.c("ink", 3 if int(e["page"]) == page else 2))
		if on:
			b.rect(x, 22, 4, 1, KitArt.c("gold", 4))
	if pages > 1:
		b.rect(xr - w - 34, 13, w + 36, 13, k).rect(xr - w - 33, 14, w + 34, 11, KitArt.c("ink", 1))
		# Polish (owner 2026-12-15): arrows, not key letters (Q / E, A / D and the arrow keys all turn the
		# board): a left and a right triangle, gold when that way has a board.
		_pager_arrow(b, pager_rect(-1, page, pages).position.x, PAGER_Y, -1, KitArt.c("gold", 3) if page > 0 else KitArt.c("ink", 3))
		KitArt.text(b, s, xr - w - 16, 16, KitArt.c("bone", 4))
		_pager_arrow(b, pager_rect(1, page, pages).position.x, PAGER_Y, 1, KitArt.c("gold", 3) if page < pages - 1 else KitArt.c("ink", 3))
	b.rect(496, 9, 116, 21, k).rect(497, 10, 114, 19, KitArt.c("lime", 0)).rect(497, 10, 114, 1, KitArt.c("mint", 1))
	KitArt.text(b, "COMBOS", 503, 16, KitArt.c("lime", 2))
	var n := "%02d/%d" % [found.size(), entries.size()]
	var tb := KitArt.text_buf(n, KitArt.c("lime", 4))
	KitLinks.blit_s(b, tb, 606 - KitArt.text_width(n) * 2, 13, 2)


## M151: the x of entry `i`'s header light on board `page` (its 4 x 4 lit square; _header's layout,
## not in the Tab chart's header).
static func led_x(i: int, page: int, d: Dictionary) -> int:
	var hx := 164
	var pages := int(d.get("pages", 1))
	var w := KitArt.text_width("BOARD %d/%d" % [page + 1, pages])
	var stop := (486 - w - 34 if pages > 1 else 496) - 4
	var pitch := clampi((stop - hx) / maxi((d["entries"] as Array).size(), 1), 5, 7)
	return hx + i * pitch


## Polish (owner 2026-12-15: "clicking the arrows by BOARD x/2 should turn the board too"): the board
## plate's arrow toward `dir` (4 x 7, board px; PatchBoard widens it for clicks).
static func pager_rect(dir: int, page: int, pages: int) -> Rect2i:
	var w := KitArt.text_width("BOARD %d/%d" % [page + 1, pages])
	return Rect2i(486 - w - 28 if dir < 0 else 486 - 8, PAGER_Y, 4, 7)


## A 4 x 7 triangle pointing `dir` (-1 left, 1 right), its left column at x.
static func _pager_arrow(b: KitBuf, x: int, y: int, dir: int, col: Color) -> void:
	for i in 4:
		var cx := x + (i if dir > 0 else 3 - i)
		b.rect(cx, y + i, 1, 7 - 2 * i, col)


static func _via(b: KitBuf, x: int, y: int) -> void:
	var cu := KitArt.ramp("orange")
	b.rect(x - 1, y - 2, 3, 5, cu[0]).rect(x - 2, y - 1, 5, 3, cu[0]).rect(x - 1, y - 1, 3, 3, cu[1]).put(x, y, KitArt.ink())


static func _side_arrow(b: KitBuf, dir: int) -> void:
	var r := arrow_rect(dir)
	b.blit(side_arrow(dir, 0), r.position.x - 1, r.position.y - 1)


## Mobile: the big arrow outside the frame toward board `dir`: a gold chevron, inked (OUT_ARROW).
const OUT_ARROW := Vector2i(16, 30)


static func out_arrow(dir: int) -> KitBuf:
	var g := KitBuf.new(OUT_ARROW.x, OUT_ARROW.y)
	var mid := (OUT_ARROW.y - 1) / 2.0
	for pass_i in 2:
		for y in OUT_ARROW.y:
			var d := int(absf(y - mid) * 0.5)   # 0 at the tip's row .. 7 at the ends
			var x := d if dir < 0 else OUT_ARROW.x - 8 - d
			if pass_i == 0:
				g.rect(x, y, 8, 1, KitArt.ink())
			elif y > 0 and y < OUT_ARROW.y - 1:
				g.rect(x + 1, y, 6, 1, KitArt.c("gold", 4) if y < mid else KitArt.c("gold", 3))
	return g


## The side arrow toward board `dir` with its ink edge (9 x 27; drawn at arrow_rect's position - 1).
## Polish (owner 2026-12-15: "should the arrow move?"): `nudge` 1 steps the chevron 1 px toward the
## next board inside its gold tab (PatchBoard taps it now and then); the tab never moves, so it keeps
## its 1 px off the border.
static func side_arrow(dir: int, nudge: int) -> KitBuf:
	var b := KitBuf.new(9, 27)
	var g := KitArt.ramp("gold")
	b.rect(0, 0, 9, 27, KitArt.ink()).rect(1, 1, 7, 25, g[1]).rect(1, 1, 7, 1, g[3])
	var x0 := (2 + nudge) if dir > 0 else (2 - nudge)
	for i in 4:
		b.rect(x0 + (i if dir > 0 else 4 - i), 10 + i, 1, 7 - 2 * i, g[4])
	return b


## An IC socket at (x, y): `id`'s chip seated, or empty pins round its tag colour's pad.
static func _socket(b: KitBuf, x: int, y: int, id: String, seated: bool, d: Dictionary) -> void:
	var k := KitArt.ink()
	var gr := KitArt.ramp("grey")
	b.rect(x + 1, y, SW - 2, SH, k).rect(x, y + 1, SW, SH - 2, k)
	b.rect(x + 1, y + 1, SW - 2, SH - 2, gr[0]).rect(x + 1, y + 1, SW - 2, 1, gr[1])
	for py in range(y + 3, y + SH - 2, 3):   # the legs
		b.rect(x - 2, py, 3, 1, KitArt.c("orange", 1)).rect(x + SW - 1, py, 3, 1, KitArt.c("orange", 1))
	var m: Dictionary = (d["mods"] as Dictionary).get(id, {})
	if seated:
		b.blit(KitCard.chip(id, String(m.get("tag", "")), 1), x + 2, y + 2)
		return
	b.rect(x + 2, y + 2, SW - 4, SH - 4, k)
	b.rect(x + 10, y + 2, 6, 2, gr[0])   # the notch
	for py in range(y + 5, y + SH - 4, 3):   # pin holes
		b.put(x + 4, py, gr[1]).put(x + SW - 5, py, gr[1])
	var r := KitArt.ramp(String(m.get("ramp", "grey")))
	b.rect(x + 9, y + 11, 8, 8, r[0]).rect(x + 10, y + 12, 6, 6, r[1]).rect(x + 12, y + 14, 2, 2, r[2])   # the tag-colour pad


static func _cell(b: KitBuf, e: Dictionary, d: Dictionary) -> void:
	var k := KitArt.ink()
	var g := KitArt.ramp("gold")
	var name := String(e["name"])
	var found := (d["found"] as Dictionary).has(name)
	var ids := sockets(e)
	var w := cell_w(e)
	var cx := int(e["cx"])
	var x0 := cx - w / 2
	var y := int(e["y"])
	var alt := String(e.get("alt", "")) != ""
	for i in range(1, ids.size()):
		var gp := gap_at(e, i)
		var gx := x0 + sx(e, i) - gp
		if alt and i == ids.size() - 1:   # the OR plate: a 2-way jumper between the two recipes
			var c2: Color = g[2] if found else col("dead")
			b.rect(gx + 1, y + 14, 3, 1, c2).rect(gx + gp - 4, y + 14, 3, 1, c2)
			b.rect(gx + 4, y + 7, gp - 8, 15, k).rect(gx + 3, y + 8, gp - 6, 13, k)
			b.rect(gx + 4, y + 8, gp - 8, 13, g[1] if found else KitArt.c("ink", 2)).rect(gx + 4, y + 8, gp - 8, 1, g[3] if found else KitArt.c("ink", 4))
			KitArt.text(b, "OR", gx + gp / 2 - KitArt.text_width("OR") / 2, y + 11, g[4] if found else KitArt.c("bone", 4), false, null, k)
			continue
		for t in 3:
			b.rect(gx + 1, y + 9 + t * 5, gp - 2, 1, g[2] if found else col("dead"))
	for i in ids.size():
		_socket(b, x0 + sx(e, i), y, ids[i], found, d)
	var ty := y + 34
	if found:
		var bone := KitArt.ramp("bone")
		var tw := KitArt.text_width(name) + 13
		var tx := cx - tw / 2
		b.rect(tx + 1, ty - 1, tw - 2, 11, k).rect(tx, ty, tw, 9, k)
		b.rect(tx + 1, ty, tw - 2, 9, bone[3]).rect(tx + 1, ty, tw - 2, 1, bone[4]).rect(tx + 1, ty + 8, tw - 2, 1, bone[2])
		b.rect(tx + 3, ty + 3, 3, 3, KitArt.c("ink", 2)).put(tx + 4, ty + 4, col("board"))
		KitArt.text(b, name, tx + 9, ty + 1, k)
		b.rect(cx, y + SH, 1, 3, g[2])
	else:
		KitArt.text(b, String(e["ref"]), cx - KitArt.text_width(String(e["ref"])) / 2, ty + 1, col("dead"))
	if found and (d["fresh"] as Dictionary).has(name):
		b.blit(new_flag(true), new_at(e).x - 1, new_at(e).y - 1)


## The NEW flag, 25 x 11 (its ink rim included): lit, or its dim blink step.
static func new_flag(lit: bool) -> KitBuf:
	var f := KitBuf.new(25, 11)
	f.rect(0, 0, 25, 11, KitArt.ink()).rect(1, 1, 23, 9, KitArt.c("gold", 3 if lit else 1))
	KitArt.text(f, "NEW", 4, 2, KitArt.ink())
	return f


## SYSOP's readout lines for `e` (READ's size, clear where SYSOP stands): the name (or "U07: NOT
## FOUND"), its modules (their titles, or "A TIME MODULE"), what it does or how to find it.
static func readout(e: Dictionary, d: Dictionary) -> KitBuf:
	var b := KitBuf.new(READ.size.x, READ.size.y)
	var name := String(e["name"])
	var found := (d["found"] as Dictionary).has(name)
	var mods: Dictionary = d["mods"]
	var tx := 44
	KitLinks.text(b, name if found else String(e["ref"]) + ": NOT FOUND", tx, 5, KitArt.c("gold", 3) if found else KitArt.c("grey", 2), 2)
	var x := tx
	var ids := sockets(e)
	for i in ids.size():
		var m: Dictionary = mods.get(ids[i], {})
		var r := KitArt.ramp(String(m.get("ramp", "grey")))
		var is_or := String(e.get("alt", "")) != "" and i == ids.size() - 1
		if i > 0:
			x += KitLinks.text(b, "OR" if is_or else "+", x, 23, KitArt.c("bone", 4) if is_or else KitArt.c("grey", 2)) + 5
		b.rect(x, 23, 5, 7, r[2]).rect(x, 23, 5, 1, r[4])
		x += 8
		x += KitLinks.text(b, String(m.get("title", ids[i])) if found else "A %s MODULE" % String(m.get("tag", "")), x, 23, r[3]) + 5
	var line := ""
	if found:
		line = String((d.get("desc", {}) as Dictionary).get(name, "")) + "."
	else:
		line = "PLUG THEM ON ONE CARD%s TO FIND IT." % (", BAYS TOUCHING," if bool(e.get("run", false)) else "")
	KitLinks.text(b, line, tx, 33, KitArt.c("mint", 3) if found else KitArt.c("mint", 1))
	var back := String(d.get("back", "ESC: BACK"))
	var touch := bool(d.get("touch", false))   # a phone: BACK is a bright tap target, no key hints
	KitLinks.text(b, back, READ.size.x - 8 - KitArt.text_width(back), 6, KitArt.c("bone", 4) if touch else KitArt.c("grey", 2))
	if touch:
		return b
	var keys := "ARROWS / MOUSE"
	if int(d.get("pages", 1)) > 1:
		keys += "   %s / E: BOARD" % String(d.get("keyl", "Q"))
	KitLinks.text(b, keys, READ.size.x - 8 - KitArt.text_width(keys), 33, KitArt.c("grey", 1))
	return b


# --- M151: the CODEX reveal (mockup v53 section 3) ------------------------------------------------
# PatchBoard links each new combo on the board after a run: the sockets' legs light, copper traces
# grow leg to leg and SNAP, the chips' art comes in through a Bayer dither, the name types in. These
# are the still pieces and the cell geometry it draws with (board px).

const DITHER_STEPS := 8
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const ART_ROWS := 37                      ## a cell's part above the drop to its plate (y - 7 .. y + 29)
const LEG_ROWS := 9                       ## a socket's legs, every 3 px from y + 3
const LOCK_TEXT := "???"
const SKIP_TEXT := "ANY KEY: SKIP"
const SKIP_TOUCH := "TAP: SKIP"   ## Mobile


static func skip_text() -> String:
	return Mobile.copy(SKIP_TEXT, SKIP_TOUCH)


## The board px a cell's reveal repaints: its NEW flag (y - 7) down to its name plate (y + 46).
static func reveal_rect(e: Dictionary) -> Rect2i:
	var box: Rect2i = e["box"]
	return Rect2i(box.position.x, int(e["y"]) - 7, box.size.x, 54)


## The cell's left edge (its first socket's x).
static func cell_x(e: Dictionary) -> int:
	return int(e["cx"]) - cell_w(e) / 2


## The gaps the link grows across (each gap's left x; the OR plate's gap is not one).
static func link_gaps(e: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var ids := sockets(e)
	for i in range(1, ids.size()):
		if String(e.get("alt", "")) != "" and i == ids.size() - 1:
			continue
		out.append(cell_x(e) + sx(e, i) - gap_at(e, i))
	return out


## Every socket's leg columns (3 px each): left ones at x - 2, right ones at x + SW - 1.
static func leg_cols(e: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for i in sockets(e).size():
		var x := cell_x(e) + sx(e, i)
		out.append(x - 2)
		out.append(x + SW - 1)
	return out


## `src`'s region `r` shown through a 4 x 4 Bayer mask at `level` (1 .. DITHER_STEPS; the mask runs
## on board px, so the steps line up across cells). No alpha: a pixel is there or not.
static func dithered(src: KitBuf, r: Rect2i, level: int) -> KitBuf:
	var o := KitBuf.new(r.size.x, r.size.y)
	var cut := level * 16 / DITHER_STEPS
	for j in r.size.y:
		for i in r.size.x:
			var x := r.position.x + i
			var y := r.position.y + j
			if BAYER4[(y & 3) * 4 + (x & 3)] < cut:
				o.img.set_pixel(i, j, src.at(x, y))
	return o


## An unrevealed new combo's plate: "???" on a dark plate over its U number (board under its edges).
static func locked_plate() -> KitBuf:
	var w := KitArt.text_width(LOCK_TEXT) + 8
	var b := KitBuf.new(w + 12, 12)
	var ink := KitArt.ramp("ink")
	b.rect(0, 0, w + 12, 12, col("board"))
	b.rect(7, 1, w - 2, 11, KitArt.ink()).rect(6, 2, w, 9, KitArt.ink())
	b.rect(7, 2, w - 2, 9, ink[2]).rect(7, 2, w - 2, 1, ink[3])
	KitArt.text(b, LOCK_TEXT, 10, 3, KitArt.c("bone", 2))
	return b


## Where locked_plate sits for `e`.
static func locked_at(e: Dictionary) -> Vector2i:
	var w := KitArt.text_width(LOCK_TEXT) + 8
	return Vector2i(int(e["cx"]) - w / 2 - 6, int(e["y"]) + 32)


## The name plate of a found `e`: its left x, its width (as _cell draws it), its top row.
static func plate_of(e: Dictionary) -> Vector3i:
	var tw := KitArt.text_width(String(e["name"])) + 13
	return Vector3i(int(e["cx"]) - tw / 2, tw, int(e["y"]) + 34)


## The header's counter, "nn/total" in its lime window (drawn at COUNTER_AT over the board's).
const COUNTER_AT := Vector2i(540, 11)
static func counter(n: int, total: int) -> KitBuf:
	var b := KitBuf.new(70, 17)
	b.rect(0, 0, 70, 17, KitArt.c("lime", 0))
	var s := "%02d/%d" % [n, total]
	KitLinks.blit_s(b, KitArt.text_buf(s, KitArt.c("lime", 4)), 606 - KitArt.text_width(s) * 2 - COUNTER_AT.x, 13 - COUNTER_AT.y, 2)
	return b


## The gold "NEW: n" plate by the CODEX title ("NEW: 3+k" past the cap), drawn at NEW_AT.
const NEW_AT := Vector2i(90, 12)
static func new_plate(s: String) -> KitBuf:
	var w := KitArt.text_width(s) + 8
	var b := KitBuf.new(w, 13)
	var g := KitArt.ramp("gold")
	b.rect(1, 0, w - 2, 13, KitArt.ink()).rect(0, 1, w, 11, KitArt.ink())
	b.rect(1, 1, w - 2, 11, g[3]).rect(1, 1, w - 2, 1, g[4]).rect(1, 11, w - 2, 1, g[1])
	KitArt.text(b, s, 4, 2, KitArt.ink())
	return b


## "ANY KEY: SKIP" on the readout's screen, over its ESC: BACK (drawn at skip_at()).
static func skip_prompt() -> KitBuf:
	var w := KitArt.text_width(skip_text())
	var b := KitBuf.new(w + 7, 12)
	b.rect(0, 0, w + 7, 12, col("screen"))
	KitArt.text(b, skip_text(), 3, 1, KitArt.c("bone", 4))
	return b


static func skip_at() -> Vector2i:
	return Vector2i(READ.end.x - 8 - KitArt.text_width(skip_text()) - 3, READ.position.y + 3)


## SYSOP's readout while the first combo links (nothing named yet: no spoiler).
static func linking_readout() -> KitBuf:
	var b := KitBuf.new(READ.size.x, READ.size.y)
	KitLinks.text(b, "LINKING NEW COMBOS", 44, 5, KitArt.c("bone", 3), 2)
	KitLinks.text(b, "THE BOARD WIRES WHAT YOU FOUND.", 44, 33, KitArt.c("mint", 1))
	return b


# --- WHAT'S NEW -----------------------------------------------------------------------------------

## The WHAT'S NEW card (NEWS_W wide): a cream digest, `rows` [icon, headline, line] (5 at most), the
## build tag, ENTER: OK. `mods`: {id: {tag}} for the chip icons.
static func news(rows: Array, build: String, mods: Dictionary) -> KitBuf:
	var n := mini(rows.size(), 5)
	var w := NEWS_W
	var h := 42 + n * NEWS_ROW + 38
	var b := KitBuf.new(w + 4, h + 5)
	var k := KitArt.ink()
	var bone := KitArt.ramp("bone")
	b.tint(4, 5, w, h, KitArt.alpha(k, 0.5))
	b.rect(1, 0, w - 2, h + 2, k).rect(0, 1, w, h, k)
	b.rect(1, 1, w - 2, h, bone[3]).rect(1, 1, w - 2, 1, bone[4]).rect(1, h, w - 2, 1, bone[2]).rect(w - 2, 1, 1, h, bone[2])
	b.rect(w - 8, 1, 7, 7, k).rect(w - 8, 7, 7, 1, bone[2]).rect(w - 9, 1, 1, 7, bone[2])   # a folded corner
	KitLinks.blit_s(b, KitArt.text_buf("WHAT'S NEW", k), 15, 13, 2)
	var bx := w - 14 - 44 - 6 - KitArt.text_width(build)
	b.rect(bx, 15, 44, 11, KitArt.c("red", 1))
	KitArt.text(b, "BUILD", bx + 3, 17, bone[4])
	KitArt.text(b, build, bx + 50, 17, KitArt.c("red", 1))
	for x in range(15, w - 14, 3):
		b.rect(x, 35, 2, 1, bone[2])
	for i in n:
		var row: Array = rows[i]
		var ry := 43 + i * NEWS_ROW
		b.rect(15, ry, 58, 34, bone[2]).rect(16, ry + 1, 56, 32, bone[4])
		_news_icon(b, String(row[0]), 19, ry + 2, mods)
		KitLinks.blit_s(b, KitArt.text_buf(String(row[1]), k), 83, ry + 4, 2)
		KitArt.text(b, String(row[2]), 83, ry + 23, bone[1])
	var bw := 70
	var bx2 := w / 2 - bw / 2
	var by := h - 24
	b.rect(bx2 + 1, by - 1, bw - 2, 15, k).rect(bx2, by, bw, 13, k)
	b.rect(bx2 + 1, by, bw - 2, 12, KitArt.c("gold", 2)).rect(bx2 + 1, by, bw - 2, 1, KitArt.c("gold", 4))
	var ok := Mobile.copy("ENTER: OK", "TAP: OK")
	KitArt.text(b, ok, w / 2 - KitArt.text_width(ok) / 2, by + 3, k)
	return b


## The card's OK button (clicks), in the card's px.
static func news_ok(rows: int) -> Rect2i:
	var h := 42 + mini(rows, 5) * NEWS_ROW + 38
	return Rect2i(NEWS_W / 2 - 35, h - 25, 70, 15)


## A row's icon in a 50 x 30 box: two chips bridged (the board), SYSOP, the seven stages' bars,
## two chips with a plus, the TAB key.
static func _news_icon(b: KitBuf, kind: String, x: int, y: int, mods: Dictionary) -> void:
	var k := KitArt.ink()
	var chip := func(id: String, at: int) -> void:
		b.blit(KitCard.chip(id, String((mods.get(id, {}) as Dictionary).get("tag", "")), 1), x + at, y + 2)
	match kind:
		"board":
			chip.call("grapple", 0)
			chip.call("crates", 28)
			for t in 3:
				b.rect(x + 22, y + 10 + t * 5, 6, 1, KitArt.c("gold", 2))
		"shop":
			chip.call("shop", 0)
			chip.call("gold", 28)
			KitArt.text(b, "+", x + 23, y + 11, k)
		"sysop":
			b.blit(KitSysop.body("happy", "", 3, 0, true, 0), x + 12, y - 1)
		"stages":
			var ramps: Array[String] = ["bios", "heap", "kernel", "raster", "network", "source", "red"]
			for i in ramps.size():
				var px := x + 1 + i * 7
				var hh := 8 + i * 3
				b.rect(px - 1, y + 28 - hh - 1, 7, hh + 2, k).rect(px, y + 28 - hh, 5, hh, KitArt.c(ramps[i], 3)).rect(px, y + 28 - hh, 5, 1, KitArt.c(ramps[i], 4))
		"workshop":   # M126: the robot on the teleporter's pad, a byte beside it
			var cu := KitArt.ramp("orange")
			b.rect(x + 3, y + 23, 30, 6, k).rect(x + 4, y + 24, 28, 4, cu[2]).rect(x + 4, y + 24, 28, 1, cu[4]).rect(x + 9, y + 25, 18, 2, KitArt.c("cyan", 3))
			b.blit(KitArt.sprite("player", 0), x + 9, y + 9)
			b.rect(x + 37, y + 10, 11, 7, k)
			for i in 4:
				for j in 2:
					b.rect(x + 38 + i * 2 + (1 if i > 1 else 0), y + 11 + j * 3, 2, 2, KitArt.c("cyan", 3))
		"tab":
			var gr := KitArt.ramp("grey")
			b.rect(x + 6, y + 6, 38, 20, k).rect(x + 7, y + 6, 36, 17, gr[3]).rect(x + 7, y + 6, 36, 1, gr[4]).rect(x + 7, y + 22, 36, 3, gr[1])
			KitArt.text(b, "TAB", x + 25 - KitArt.text_width("TAB") / 2, y + 11, k)
