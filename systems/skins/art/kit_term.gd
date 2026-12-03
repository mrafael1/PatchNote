class_name KitTerm
extends RefCounted
## M71c (PLAN 0.16.6): the diagnostic terminal's screen, after the v13 map mockup's scene 9:
## the CRT with one row per thing to buy (the two weapons' ranks, a heart), the module socket
## and the next stage's plate on the right, the console under the CRT, the floor strip with the
## scan pad. One buffer per state, w x h art px (the game view right of the tower). Icons over
## words: a row is its picture, its pips and its price. Presentation only.
##
## M74: the rows are two weapons on sale ("weapon": gun, sold), the heart ("heal"), an upgrade
## for a random module ("up_random": a chip, a die, the up arrow) and one for a module you
## choose ("up_pick": a chip, a pointing hand's arrow at a bay, the up arrow; `choosing`: it
## waits for its bay). No rank rows.
## `st` (plain values): bits; rows: [{kind, gun, price, can, sold, hearts, max}]; module: {id, tag, title, price, can, sold} ({}: the socket is empty);
## sel: the chosen item (rows, then the module, then DEPLOY); stage_no: the stage just cleaned.

const FLOOR_H := 84       ## M71c.1: more of the room: the floor, the pad and the player under the computer
const ROWS := 3            ## the CRT is laid out for three rows (two weapons or one and the empty slot, the heart)
const ROW_GAP := 4
const PLATE_H := 54       ## the next stage's plate
const HEAD_H := 34        ## the CRT's top band: the bits, big
const SCREEN := Color(0.031, 0.184, 0.2)        ## the CRT's glass (#082f33)
const SCREEN_LINE := Color(0.043, 0.224, 0.235) ## its scan lines (#0b393c)


## The CRT's rect: about 62% of the view's width and 56% of its height (M71c.1: it was most of
## the view), left of the middle so the module can float beside it.
static func crt_rect(w: int, h: int) -> Rect2i:
	return Rect2i(52, 12, w * 62 / 100, h * 56 / 100)


## The column right of the CRT (x, width): the floating module, the next stage's plate, DEPLOY.
static func side(w: int, h: int) -> Vector2i:
	var crt := crt_rect(w, h)
	return Vector2i(crt.end.x + 12, w - crt.end.x - 18)


## The clickable rect of item `i` of `n_rows` rows (rows, then the module, then DEPLOY).
static func item_rect(w: int, h: int, i: int, n_rows: int) -> Rect2i:
	var crt := crt_rect(w, h)
	var sd := side(w, h)
	if i < n_rows:
		# The rows fill the glass under the bits, whatever the view's height.
		var rh := (crt.size.y - HEAD_H - 8 - (ROWS - 1) * ROW_GAP) / maxi(ROWS, n_rows)
		return Rect2i(crt.position.x + 8, crt.position.y + HEAD_H + i * (rh + ROW_GAP), crt.size.x - 16, rh)
	if i == n_rows:
		return Rect2i(sd.x, 14, sd.y, 78)
	return Rect2i(sd.x, 14 + 78 + 8 + PLATE_H + 8, sd.y, 18)


## The module's chip floating beside the computer (its top-left, before its bob): the flight to
## the bay starts there.
static func chip_at(w: int, h := 300) -> Vector2i:
	var sd := side(w, h)
	return Vector2i(sd.x + (sd.y - 22) / 2, 26)


## Where the bits' count starts on the CRT (the spent bits fly from there).
static func bits_at(w: int, h: int) -> Vector2i:
	var crt := crt_rect(w, h)
	return crt.position + Vector2i(10, 8)


## The scan pad on the floor (its middle).
static func pad_at(_w: int, h: int) -> Vector2i:
	return Vector2i(30, h - FLOOR_H + 44)


## A price: bright gold when the bits are there, dimmed when not; a label instead ("MAX").
static func _price(g: KitBuf, x: int, y: int, w: int, price: int, can: bool, label := "") -> void:
	var gd := KitArt.ramp("gold")
	var ink := KitArt.ramp("ink")
	var k := KitArt.ink()
	if label != "":
		g.rect(x, y, w, 15, KitArt.c("mint", 1)).rect(x + 1, y + 1, w - 2, 13, k)
		KitArt.text(g, label, x + (w - KitArt.text_width(label)) / 2, y + 4, KitArt.c("mint", 3))
		return
	g.rect(x, y, w, 15, gd[3] if can else ink[3]).rect(x + 1, y + 1, w - 2, 13, gd[0] if can else ink[1])
	var tw := 9 + KitArt.text_width(str(price))
	var tx := x + (w - tw) / 2
	if can:
		g.blit(KitArt.sprite("bit", 0), tx, y + 4)
	else:
		g.blit(KitArt.sprite("bit", 0).mapped(func(_c: Color, _i: int, _j: int) -> Color: return ink[3]), tx, y + 4)
	KitArt.text(g, str(price), tx + 9, y + 4, gd[4] if can else ink[4])


static func _blit_s(g: KitBuf, b: KitBuf, x: int, y: int, s: int) -> void:
	for j in b.h:
		for i in b.w:
			if b.filled(i, j):
				g.rect(x + i * s, y + j * s, s, s, b.at(i, j))


static func _gun(g: KitBuf, gun: String, x: int, y: int, w: int, h: int) -> void:
	var art := KitGuns.big(gun)
	g.blit(art, x + (w - art.w) / 2, y + (h - art.h) / 2)


static func screen(w: int, h: int, st: Dictionary) -> KitBuf:
	var g := KitBuf.new(w, h)
	var ink := KitArt.ramp("ink")
	var grey := KitArt.ramp("grey")
	var m := KitArt.ramp("mint")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var rows: Array = st.get("rows", [])
	var sel := int(st.get("sel", 0))
	var fy := h - FLOOR_H
	# The room's back wall: plates and seams, cables hung across the top, racks either side.
	g.rect(0, 0, w, fy, ink[1])
	for y in range(0, fy, 54):
		g.rect(0, y, w, 1, k)
		for x in range(-20, w, 90):
			g.rect(x + (45 if (y / 54) % 2 else 0), y, 1, 54, k)
	g.rect(0, fy - 8, w, 8, ink[0]).rect(0, fy - 8, w, 1, ink[2])
	for q: Array in [[0, 4, w * 2 / 5, "red"], [w * 3 / 5, 3, w, "cyan"]]:
		var pts: Array = []
		for i in 9:
			var p := i / 8.0
			pts.append([lerpf(q[0], q[2], p), q[1] + sin(p * PI) * 7.0])
		KitProps.cable(g, pts, KitArt.c(q[3], 1))
	KitProps.rack(g, 6, fy - 38)
	KitProps.rack(g, 27, fy - 38)
	KitProps.monitor(g, 8, 22, "ok")
	KitProps.vent(g, 10, 70)
	# The floor: tiles, the hazard tape under the wall, the scan pad, crates.
	for x in range(0, w, 16):
		for y in range(fy, h, 16):
			g.blit(KitArt.tile(KitArt._floor_name(x / 16, y / 16, 5)), x, y)
	KitProps.tape(g, 0, fy, w, 3, gd[2], k)
	var pad := pad_at(w, h)
	KitStage._ell(g, k, pad.x, pad.y + 1, 26, 8)
	KitStage._ell(g, grey[2], pad.x, pad.y, 25, 7)
	KitStage._ell(g, grey[3], pad.x, pad.y - 1, 23, 6)
	KitStage._ell(g, m[1], pad.x, pad.y - 1, 17, 4)
	for p: Array in KitStage._ring(pad.x, pad.y - 1, 21, 5):
		if (int(p[0]) + int(p[1])) % 3 == 0:
			g.put(p[0], p[1], m[3])
	var crt := crt_rect(w, h)
	var cx := crt.position.x
	var cyy := crt.position.y
	var cw := crt.size.x
	var ch := crt.size.y
	KitProps.cable(g, [[pad.x + 26, pad.y], [cx + 40, pad.y + 4], [cx + 60, fy + 14], [cx + 60, fy + 2]])
	KitProps.crate(g, w - 70, fy + 30, KitArt.c("cyan", 2))
	KitProps.canister(g, w - 44, fy + 22, "orange")
	KitProps.crate(g, cx + cw - 30, fy + 50)
	# The computer's stand: two legs to the floor and the console under the CRT.
	var by := cyy + ch + 4
	for lx: int in [cx + 14, cx + cw - 26]:
		g.rect(lx, by + 16, 12, fy - by - 12, k).rect(lx + 1, by + 16, 10, fy - by - 13, grey[1]).rect(lx + 1, by + 16, 3, fy - by - 13, grey[2])
		g.rect(lx - 4, fy + 2, 20, 5, k).rect(lx - 3, fy + 3, 18, 3, grey[2])
	g.rect(cx - 4, by, cw + 8, 18, k).rect(cx - 3, by + 1, cw + 6, 16, grey[2]).rect(cx - 3, by + 1, cw + 6, 1, grey[4]).rect(cx - 3, by + 15, cw + 6, 2, grey[1])
	for i in 4:
		g.disc_i(cx + 14 + i * 14, by + 9, 3, k).disc_i(cx + 14 + i * 14, by + 9, 2, grey[4])
	for i in range(0, 40, 4):
		g.rect(cx + cw - 48 + i, by + 4, 2, 10, k)
	# The CRT: bezel, glass, scan lines.
	g.rect(cx - 4, cyy - 4, cw + 8, ch + 8, k).rect(cx - 3, cyy - 3, cw + 6, ch + 6, grey[2])
	g.rect(cx - 3, cyy - 3, cw + 6, 1, grey[4]).rect(cx - 3, cyy - 3, 1, ch + 6, grey[3]).rect(cx + cw + 2, cyy - 3, 1, ch + 6, grey[1]).rect(cx - 3, cyy + ch + 2, cw + 6, 1, grey[1])
	for q: Array in [[cx - 2, cyy - 2], [cx + cw, cyy - 2], [cx - 2, cyy + ch], [cx + cw, cyy + ch]]:
		g.rect(q[0], q[1], 2, 2, k).put(q[0], q[1], grey[4])
	g.rect(cx, cyy, cw, ch, k).rect(cx + 1, cyy + 1, cw - 2, ch - 2, SCREEN)
	for y in range(cyy + 2, cyy + ch - 1, 2):
		g.rect(cx + 1, y, cw - 2, 1, SCREEN_LINE)
	# The bits: big and bright at the top, red for a moment when a price was too high.
	var deny := bool(st.get("deny", false))
	var ba := bits_at(w, h)
	_blit_s(g, KitArt.sprite("bit", 0), ba.x, ba.y, 2)
	var bcol: Color = KitArt.c("red", 3) if deny else gd[3]
	KitArt.text(g, str(int(st.get("bits", 0))), ba.x + 20, ba.y + 1, bcol, true, KitArt.c("red", 4) if deny else Color.WHITE)
	g.rect(cx + 8, cyy + HEAD_H - 6, cw - 16, 1, m[2])
	# The rows: a key, a picture, the pips (the next one marked), a price.
	for i in rows.size():
		var r: Dictionary = rows[i]
		var rr := item_rect(w, h, i, rows.size())
		var on := sel == i
		var x := rr.position.x
		var y := rr.position.y
		var kind := String(r.get("kind", ""))
		g.rect(x, y, rr.size.x, rr.size.y, Color.WHITE if on else m[1]).rect(x + 1, y + 1, rr.size.x - 2, rr.size.y - 2, m[0] if on else SCREEN)
		if on:
			g.rect(x - 1, y - 1, rr.size.x + 2, rr.size.y + 2, Color.WHITE).rect(x + 1, y + 1, rr.size.x - 2, rr.size.y - 2, m[0])
			for yy in range(y + 2, y + rr.size.y - 1, 2):
				g.rect(x + 1, yy, rr.size.x - 2, 1, SCREEN)
		KitCard.key(g, x + 4, y + (rr.size.y - KitCard.KEY.y) / 2, str(i + 1), on)
		var bx := x + 18
		g.rect(bx, y + 4, 52, rr.size.y - 8, k).rect(bx + 1, y + 5, 50, 1, m[1]).rect(bx + 1, y + rr.size.y - 6, 50, 1, m[1])
		var px := bx + 60
		var py := y + (rr.size.y - 12) / 2
		if kind == "rank":
			_gun(g, String(r.get("gun", "")), bx, y + 4, 52, rr.size.y - 8)
			var cap := int(r.get("cap", 3))
			var rank := int(r.get("rank", 1))
			for p in cap:
				var lit := p < rank
				g.rect(px + p * 11, py, 9, 12, k).rect(px + 1 + p * 11, py + 1, 7, 10, gd[3] if lit else ink[2])
				if lit:
					g.rect(px + 1 + p * 11, py + 1, 7, 2, gd[4]).rect(px + 1 + p * 11, py + 9, 7, 2, gd[1])
				elif p == rank:
					# The rank on sale.
					g.rect(px + 1 + p * 11, py + 1, 7, 10, m[3] if on else m[2]).rect(px + 2 + p * 11, py + 2, 5, 8, ink[2])
					g.grid([".X.", "XXX", ".X."], {"X": m[4] if on else m[2]}, px + 3 + p * 11, py + 5)
		elif kind == "weapon":
			_gun(g, String(r.get("gun", "")), bx, y + 4, 52, rr.size.y - 8)
			# A new weapon, rank 1: one lit pip and the plus.
			g.rect(px, py, 9, 12, k).rect(px + 1, py + 1, 7, 10, m[3] if on else m[2]).rect(px + 2, py + 2, 5, 8, ink[2])
			g.grid([".X.", "XXX", ".X."], {"X": m[4] if on else m[2]}, px + 3, py + 5)
			KitArt.text(g, String(r.get("gun", "")).to_upper(), px + 14, py + 3, KitArt.c("bone", 3))
		elif kind == "up_random" or kind == "up_pick":
			# A small chip going one state up: the three pips, the arrow; a die (random) or a
			# bay bracket with its pointer (chosen).
			var ux := bx + 8
			var uy := y + (rr.size.y - 12) / 2
			g.rect(ux, uy, 12, 12, m[1]).rect(ux, uy, 12, 1, m[3]).rect(ux + 2, uy + 2, 8, 6, k).rect(ux + 1, uy + 10, 10, 2, gd[2])
			g.grid(["..X..", ".XXX.", "XXXXX", "..X..", "..X.."], {"X": gd[4] if on else gd[3]}, ux + 16, uy + 3)
			if kind == "up_random":
				g.rect(ux + 28, uy + 1, 11, 11, KitArt.c("bone", 4)).rect(ux + 28, uy + 11, 11, 1, KitArt.c("bone", 2))
				for q: Array in [[2, 2], [8, 2], [5, 5], [2, 8], [8, 8]]:
					g.put(ux + 28 + int(q[0]), uy + 1 + int(q[1]), k)
			else:
				for q: Array in [[0, 0, 4, 1], [0, 0, 1, 4], [7, 0, 4, 1], [10, 0, 1, 4], [0, 10, 4, 1], [0, 7, 1, 4], [7, 10, 4, 1], [10, 7, 1, 4]]:
					g.rect(ux + 28 + int(q[0]), uy + 1 + int(q[1]), q[2], q[3], Color.WHITE)
				g.rect(ux + 31, uy + 4, 5, 5, m[3])
			g.blit(KitCard.state_pips(1), px, py + 4)
			g.grid(["X..", "XX.", "XXX", "XX.", "X.."], {"X": KitArt.c("bone", 3)}, px + 16, py + 3)
			g.blit(KitCard.state_pips(2), px + 22, py + 4)
			if bool(r.get("choosing", false)):
				KitArt.text(g, "PICK A BAY", px + 40, py + 3, Color.WHITE)
		else:
			KitCard.heart_icon(g, bx + 19, y + (rr.size.y - 12) / 2, 2)
			var have := int(r.get("hearts", 0))
			for p in int(r.get("max", 0)):
				if p < have:
					g.blit(KitArt.sprite("heart"), px + p * 11, py + 2)
				else:
					g.blit(KitProps.heart_empty(), px + p * 11 - 2, py)
		var price := int(r.get("price", -1))
		_price(g, x + rr.size.x - 56, y + (rr.size.y - 15) / 2, 50, price, bool(r.get("can", false)), ("SOLD" if bool(r.get("sold", false)) else ("FULL" if kind == "heal" else "MAX")) if price < 0 else "")
	# Beside the computer: the module on sale floats (the node draws the chip, bobbing); here
	# its shadow, its price tag and its key.
	var sd := side(w, h)
	var mod: Dictionary = st.get("module", {})
	var mr := item_rect(w, h, rows.size(), rows.size())
	var mon := sel == rows.size()
	var chip := chip_at(w, h)
	var has_mod := not mod.is_empty() and not bool(mod.get("sold", false))
	KitStage._ell(g, ink[0], chip.x + 11, chip.y + 34, 12, 3)
	if has_mod:
		_price(g, sd.x + (sd.y - 50) / 2, chip.y + 44, 50, int(mod.get("price", 0)), bool(mod.get("can", false)))
		KitCard.key(g, sd.x + (sd.y - 50) / 2 - 12, chip.y + 45, str(rows.size() + 1), mon)
		if mon:
			# Brackets round the chip.
			for q: Array in [[0, 0, 5, 1], [0, 0, 1, 5], [mr.size.x - 5, 0, 5, 1], [mr.size.x - 1, 0, 1, 5],
					[0, mr.size.y - 1, 5, 1], [0, mr.size.y - 5, 1, 5], [mr.size.x - 5, mr.size.y - 1, 5, 1], [mr.size.x - 1, mr.size.y - 5, 1, 5]]:
				g.rect(mr.position.x + int(q[0]), mr.position.y + int(q[1]), q[2], q[3], Color.WHITE)
	# The next stage: a small plate, its number and three of its enemies standing on one line.
	var ny := mr.end.y + 8
	var dr := item_rect(w, h, rows.size() + 1, rows.size())
	var nh := PLATE_H
	g.rect(sd.x, ny, sd.y, nh, k).rect(sd.x + 1, ny + 1, sd.y - 2, nh - 2, ink[0]).rect(sd.x + 1, ny + 1, sd.y - 2, 1, KitArt.c("violet", 1))
	var last := bool(st.get("last", false))   # M73: behind the last stage there is the way out
	var next_s := "EXIT" if last else "STAGE %d" % (int(st.get("stage_no", 1)) + 1)
	KitArt.text(g, next_s, sd.x + (sd.y - KitArt.text_width(next_s)) / 2, ny + 5, gd[3])
	var base := ny + nh - 8
	var foes := ["blob"] if last else ["glitch", "spy", "bomb"]
	var cell := (sd.y - 8) / 3
	for i in foes.size():
		var sp := KitArt.sprite(foes[i], 0)
		g.blit(sp, sd.x + 4 + i * cell + (cell - sp.w) / 2, base - sp.h)
	g.rect(sd.x + 6, base, sd.y - 12, 1, ink[3])
	# DEPLOY.
	var don := sel == rows.size() + 1
	var lime := KitArt.ramp("lime")
	g.rect(dr.position.x - 1, dr.position.y - 1, dr.size.x + 2, dr.size.y + 2, Color.WHITE if don else k)
	g.rect(dr.position.x, dr.position.y, dr.size.x, dr.size.y, lime[2]).rect(dr.position.x, dr.position.y, dr.size.x, 1, lime[4]).rect(dr.position.x, dr.position.y + dr.size.y - 2, dr.size.x, 2, lime[1])
	KitCard.key(g, dr.position.x + 4, dr.position.y + 3, str(rows.size() + 2), don)
	KitArt.text(g, "DEPLOY", dr.position.x + 16 + (dr.size.x - 18 - KitArt.text_width("DEPLOY")) / 2, dr.position.y + 5, lime[0])
	return g
