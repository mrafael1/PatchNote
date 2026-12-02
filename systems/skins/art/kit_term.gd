class_name KitTerm
extends RefCounted
## M71c (PLAN 0.16.6): the diagnostic terminal's screen, after the v13 map mockup's scene 9:
## the CRT with one row per thing to buy (the two weapons' ranks, a heart), the module socket
## and the next stage's plate on the right, the console under the CRT, the floor strip with the
## scan pad. One buffer per state, w x h art px (the game view right of the tower). Icons over
## words: a row is its picture, its pips and its price. Presentation only.
##
## `st` (plain values): bits; rows: [{kind ("rank" | "heal"), gun, name, rank, cap, price, can,
## hearts, max}]; module: {id, tag, title, price, can, sold} ({}: the socket is empty);
## sel: the chosen item (rows, then the module, then DEPLOY); stage_no: the stage just cleaned.

const FLOOR_H := 46
const SIDE_W := 104
const ROW_H := 42
const ROW_GAP := 4
const SCREEN := Color(0.031, 0.184, 0.2)        ## the CRT's glass (#082f33)
const SCREEN_LINE := Color(0.043, 0.224, 0.235) ## its scan lines (#0b393c)


## The CRT's rect.
static func crt_rect(w: int, h: int) -> Rect2i:
	return Rect2i(8, 10, w - SIDE_W - 24, h - FLOOR_H - 10 - 26)


## The clickable rect of item `i` of `n_rows` rows (rows, then the module, then DEPLOY).
static func item_rect(w: int, h: int, i: int, n_rows: int) -> Rect2i:
	var crt := crt_rect(w, h)
	if i < n_rows:
		return Rect2i(crt.position.x + 8, crt.position.y + 32 + i * (ROW_H + ROW_GAP), crt.size.x - 16, ROW_H)
	var sx := w - SIDE_W - 8
	if i == n_rows:
		return Rect2i(sx, 10, SIDE_W, 112)
	var ny := 128
	return Rect2i(sx + 6, ny + (h - FLOOR_H - 6 - ny) - 22, SIDE_W - 12, 16)


## The module's chip on its socket (its top-left): the flight to the bay starts there.
static func chip_at(w: int) -> Vector2i:
	return Vector2i(w - SIDE_W - 8 + (SIDE_W - 22) / 2, 36)


static func _price(g: KitBuf, x: int, y: int, w: int, price: int, can: bool, label := "") -> void:
	var gd := KitArt.ramp("gold")
	var red := KitArt.ramp("red")
	var k := KitArt.ink()
	var frame: Color = gd[2] if can else red[2]
	g.rect(x, y, w, 15, frame).rect(x + 1, y + 1, w - 2, 13, k)
	if label != "":
		KitArt.text(g, label, x + (w - KitArt.text_width(label)) / 2, y + 3, KitArt.c("mint", 3))
		return
	if can:
		g.rect(x + 1, y + 1, w - 2, 13, gd[0])
	g.blit(KitArt.sprite("bit", 0), x + 4, y + 4)
	KitArt.digits(g, str(price), x + 13, y + 5, gd[4] if can else red[3])
	if not can:
		for i in 5:
			g.put(x + w - 9 + i, y + 5 + i, red[2]).put(x + w - 5 - i, y + 5 + i, red[2])


static func _gun(g: KitBuf, gun: String, x: int, y: int, w: int, h: int) -> void:
	var rows: Array = KitTower.GUNS[KitTower.gun_of(gun)]
	var gx := x + (w - String(rows[0]).length()) / 2
	var gy := y + (h - rows.size()) / 2
	var ink_map := {}
	var map := KitTower._gun_map(false)
	for key_s: String in map:
		ink_map[key_s] = KitArt.ink()
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		g.grid(rows, ink_map, gx + d.x, gy + d.y)
	g.grid(rows, map, gx, gy)


static func screen(w: int, h: int, st: Dictionary) -> KitBuf:
	var g := KitBuf.new(w, h)
	var ink := KitArt.ramp("ink")
	var grey := KitArt.ramp("grey")
	var m := KitArt.ramp("mint")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var rows: Array = st.get("rows", [])
	var sel := int(st.get("sel", 0))
	# The wall: dark plates and their seams, two cables hung across the top.
	g.rect(0, 0, w, h, ink[1])
	for y in range(0, h - FLOOR_H, 62):
		g.rect(0, y, w, 1, k)
	for x in range(-20 + 0, w, 90):
		for y in range(0, h - FLOOR_H, 62):
			g.rect(x + (45 if (y / 62) % 2 else 0), y, 1, 62, k)
	for q: Array in [[0, 6, w * 2 / 5, "red"], [w * 3 / 5, 4, w, "cyan"]]:
		var pts: Array = []
		for i in 9:
			var p := i / 8.0
			pts.append([lerpf(q[0], q[2], p), q[1] + sin(p * PI) * 10.0])
		KitProps.cable(g, pts, KitArt.c(q[3], 1))
	# The floor strip: tiles, the hazard tape, the scan pad, a crate.
	var fy := h - FLOOR_H
	for x in range(0, w, 16):
		for y in range(fy, h, 16):
			g.blit(KitArt.tile(KitArt._floor_name(x / 16, y / 16, 5)), x, y)
	KitProps.tape(g, 0, fy - 3, w, 3, gd[2], k)
	var pad := Vector2i(54, fy + 26)
	KitStage._ell(g, k, pad.x, pad.y + 1, 26, 8)
	KitStage._ell(g, grey[2], pad.x, pad.y, 25, 7)
	KitStage._ell(g, grey[3], pad.x, pad.y - 1, 23, 6)
	KitStage._ell(g, m[1], pad.x, pad.y - 1, 17, 4)
	for p: Array in KitStage._ring(pad.x, pad.y - 1, 21, 5):
		if (int(p[0]) + int(p[1])) % 3 == 0:
			g.put(p[0], p[1], m[3])
	KitProps.cable(g, [[pad.x + 26, pad.y], [w / 3, pad.y + 2], [w / 3 + 20, fy + 6], [w / 3 + 20, fy - 2]])
	KitProps.crate(g, w - 60, fy + 12, KitArt.c("cyan", 2))
	KitProps.canister(g, w - 36, fy + 10, "orange")
	g.blit(KitArt.sprite("terminal", 0), w - 110, fy - 6)
	# The CRT: bezel, glass, scan lines.
	var crt := crt_rect(w, h)
	var cx := crt.position.x
	var cyy := crt.position.y
	var cw := crt.size.x
	var ch := crt.size.y
	g.rect(cx - 4, cyy - 4, cw + 8, ch + 8, k).rect(cx - 3, cyy - 3, cw + 6, ch + 6, grey[2])
	g.rect(cx - 3, cyy - 3, cw + 6, 1, grey[4]).rect(cx - 3, cyy - 3, 1, ch + 6, grey[3]).rect(cx + cw + 2, cyy - 3, 1, ch + 6, grey[1]).rect(cx - 3, cyy + ch + 2, cw + 6, 1, grey[1])
	for q: Array in [[cx - 2, cyy - 2], [cx + cw, cyy - 2], [cx - 2, cyy + ch], [cx + cw, cyy + ch]]:
		g.rect(q[0], q[1], 2, 2, k).put(q[0], q[1], grey[4])
	g.rect(cx, cyy, cw, ch, k).rect(cx + 1, cyy + 1, cw - 2, ch - 2, SCREEN)
	for y in range(cyy + 2, cyy + ch - 1, 2):
		g.rect(cx + 1, y, cw - 2, 1, SCREEN_LINE)
	KitArt.text(g, "DIAGNOSTIC", cx + 10, cyy + 9, m[2], true, m[3])
	g.rect(cx + 8, cyy + 24, cw - 16, 1, m[2]).rect(cx + 8 + (sel * 23) % maxi(1, cw - 40), cyy + 23, 12, 2, m[4])
	# The bits.
	g.rect(cx + cw - 52, cyy + 6, 44, 13, k).rect(cx + cw - 51, cyy + 7, 42, 11, ink[1])
	g.blit(KitArt.sprite("bit", 0), cx + cw - 47, cyy + 10)
	KitArt.digits(g, str(int(st.get("bits", 0))), cx + cw - 38, cyy + 10, m[4])
	# The rows.
	for i in rows.size():
		var r: Dictionary = rows[i]
		var rr := item_rect(w, h, i, rows.size())
		var on := sel == i
		var x := rr.position.x
		var y := rr.position.y
		g.rect(x, y, rr.size.x, rr.size.y, Color.WHITE if on else m[1]).rect(x + 1, y + 1, rr.size.x - 2, rr.size.y - 2, m[0] if on else SCREEN)
		if on:
			for yy in range(y + 2, y + rr.size.y - 1, 2):
				g.rect(x + 1, yy, rr.size.x - 2, 1, SCREEN)
			g.grid(["X..", ".X.", "..X", ".X.", "X.."], {"X": Color.WHITE}, x - 6, y + rr.size.y / 2 - 2)
		# The picture.
		g.rect(x + 6, y + 5, 52, rr.size.y - 10, k).rect(x + 7, y + 6, 50, 1, m[1]).rect(x + 7, y + rr.size.y - 7, 50, 1, m[1])
		var px := x + 68
		if String(r.get("kind", "")) == "rank":
			_gun(g, String(r.get("gun", "")), x + 6, y + 5, 52, rr.size.y - 10)
			KitArt.text(g, String(r.get("name", "")).to_upper(), px, y + 6, KitArt.c("bone", 3))
			var cap := int(r.get("cap", 3))
			var rank := int(r.get("rank", 1))
			for p in cap:
				var lit := p < rank
				var nxt := p == rank and on
				g.rect(px + p * 11, y + 21, 9, 12, k).rect(px + 1 + p * 11, y + 22, 7, 10, gd[3] if lit else ink[2])
				if lit:
					g.rect(px + 1 + p * 11, y + 22, 7, 2, gd[4]).rect(px + 1 + p * 11, y + 30, 7, 2, gd[1])
				elif nxt:
					g.rect(px + 1 + p * 11, y + 22, 7, 10, Color.WHITE).rect(px + 2 + p * 11, y + 23, 5, 8, ink[2])
					g.grid([".X.", "XXX", ".X.", ".X."], {"X": Color.WHITE}, px + 3 + p * 11, y + 25)
		else:
			KitCard.heart_icon(g, x + 25, y + 13, 2)
			KitCard.heart_icon(g, px, y + 6, 1)
			KitArt.text(g, "+1", px + 12, y + 5, KitArt.c("bone", 3))
			var have := int(r.get("hearts", 0))
			for p in int(r.get("max", 0)):
				if p < have:
					g.blit(KitArt.sprite("heart"), px + p * 11, y + 22)
				else:
					g.blit(KitProps.heart_empty(), px + p * 11 - 2, y + 20)
		var price := int(r.get("price", -1))
		var bw := 50
		_price(g, x + rr.size.x - bw - 6, y + (rr.size.y - 15) / 2, bw, price, bool(r.get("can", false)), "MAX" if price < 0 else "")
		KitCard.key(g, x + rr.size.x - 5, y - 4, str(i + 1), on)
	KitArt.text(g, "> " + String(st.get("line", "")), cx + 10, cyy + ch - 14, m[2])
	# The console under the CRT.
	var by := cyy + ch + 4
	g.rect(cx - 4, by, cw + 8, 22, k).rect(cx - 3, by + 1, cw + 6, 20, grey[2]).rect(cx - 3, by + 1, cw + 6, 1, grey[4]).rect(cx - 3, by + 19, cw + 6, 2, grey[1])
	for i in 5:
		g.disc_i(cx + 16 + i * 16, by + 11, 4, k).disc_i(cx + 16 + i * 16, by + 11, 3, grey[4]).rect(cx + 16 + i * 16, by + 8, 1, 4, k)
	g.rect(cx + 100, by + 4, 56, 14, k).rect(cx + 101, by + 5, 54, 12, KitArt.c("bone", 3))
	KitArt.text(g, "DIAG-0%d" % int(st.get("stage_no", 1)), cx + 106, by + 7, k)
	for i in range(0, 40, 4):
		g.rect(cx + cw - 50 + i, by + 5, 2, 12, k)
	# The module socket.
	var mod: Dictionary = st.get("module", {})
	var mr := item_rect(w, h, rows.size(), rows.size())
	var mon := sel == rows.size()
	var mx := mr.position.x
	var my := mr.position.y
	g.rect(mx - 1, my - 1, mr.size.x + 2, mr.size.y + 2, Color.WHITE if mon else k)
	KitArt.panel(g, mx, my, mr.size.x, mr.size.y, "plum")
	var head := "MODULE"
	KitArt.text(g, head, mx + (mr.size.x - KitArt.text_width(head)) / 2, my + 6, KitArt.c("bone", 3))
	var sock := Vector2i(chip_at(w)) + Vector2i(-13, -8)
	g.rect(sock.x, sock.y, 48, 44, k).rect(sock.x + 1, sock.y + 1, 46, 42, ink[1])
	for i in range(3, 44, 8):
		g.rect(sock.x + i, sock.y + 2, 3, 2, gd[2]).rect(sock.x + i, sock.y + 40, 3, 2, gd[2])
	KitStage._ell(g, ink[2], sock.x + 24, sock.y + 22, 20, 17)
	var has_mod := not mod.is_empty() and not bool(mod.get("sold", false))
	if has_mod:
		var id := String(mod["id"])
		var tag := String(mod["tag"])
		g.blit(KitCard.chip(id, tag).outlined(k), chip_at(w).x - 1, chip_at(w).y - 1)
		var title := String(mod.get("title", id)).to_upper()
		var tr := KitCard.tag_ramp(tag)
		g.rect(mx + 5, my + 70, mr.size.x - 10, 13, k).rect(mx + 6, my + 71, mr.size.x - 12, 11, tr[1]).rect(mx + 6, my + 71, mr.size.x - 12, 1, tr[3])
		KitArt.text(g, title, mx + (mr.size.x - KitArt.text_width(title)) / 2, my + 73, Color.WHITE)
		_price(g, mx + (mr.size.x - 50) / 2, my + 90, 50, int(mod.get("price", 0)), bool(mod.get("can", false)))
	else:
		g.rect(sock.x + 14, sock.y + 12, 20, 20, k).rect(sock.x + 15, sock.y + 13, 18, 18, ink[0])
		var none := "SOLD" if not mod.is_empty() else "EMPTY"
		KitArt.text(g, none, mx + (mr.size.x - KitArt.text_width(none)) / 2, my + 73, ink[4])
	KitCard.key(g, mx + mr.size.x - 7, my - 4, str(rows.size() + 1), mon)
	# The next stage's plate.
	var ny := 128
	var nh := h - FLOOR_H - 6 - ny
	g.rect(mx, ny, mr.size.x, nh, k).rect(mx + 1, ny + 1, mr.size.x - 2, nh - 2, ink[0]).rect(mx + 1, ny + 1, mr.size.x - 2, 1, KitArt.c("violet", 1)).rect(mx + 1, ny + 1, 1, nh - 2, KitArt.c("violet", 1))
	KitArt.text(g, "NEXT", mx + 8, ny + 6, KitArt.c("bone", 2))
	var next_no := int(st.get("stage_no", 1)) + 1
	for i in 3:
		var sx := mx + mr.size.x - 40 + i * 11
		g.rect(sx, ny + 5, 10, 9, ink[2])
		KitProps.icon(g, "skull", sx + 1, ny + 6, false, {"b": KitArt.c("bone", 3) if i < next_no else ink[3], "k": ink[2]})
	KitArt.text(g, "STAGE %d" % next_no, mx + 8, ny + 18, gd[2], true, gd[4])
	if nh >= 96:
		g.rect(mx + 5, ny + 32, mr.size.x - 10, nh - 32 - 28, ink[1])
		var foes := ["glitch", "spy", "bomb"]
		for i in foes.size():
			var sp := KitArt.sprite(foes[i], 0)
			g.blit(sp, mx + 10 + i * 30 + (20 - sp.w) / 2, ny + 32 + (nh - 60 - sp.h) / 2)
	var dr := item_rect(w, h, rows.size() + 1, rows.size())
	var don := sel == rows.size() + 1
	var lime := KitArt.ramp("lime")
	g.rect(dr.position.x - 1, dr.position.y - 1, dr.size.x + 2, dr.size.y + 2, Color.WHITE if don else k)
	g.rect(dr.position.x, dr.position.y, dr.size.x, dr.size.y, lime[2]).rect(dr.position.x, dr.position.y, dr.size.x, 1, lime[4]).rect(dr.position.x, dr.position.y + dr.size.y - 2, dr.size.x, 2, lime[1])
	KitArt.text(g, "DEPLOY", dr.position.x + (dr.size.x - KitArt.text_width("DEPLOY", true)) / 2, dr.position.y + 4, lime[0], true)
	KitCard.key(g, dr.position.x + dr.size.x - 6, dr.position.y - 8, str(rows.size() + 2), don)
	return g
