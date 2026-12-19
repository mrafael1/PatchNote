class_name KitEnd
extends RefCounted
## M144 (mockup v49e, owner 2026-12-16: "perfect build it"): the run-end card as a SYSOP OS window,
## the hub's window style (KitIntro.file_window): a bar with the log's path and a close box, an ink
## frame, a hard shadow, the dark screen. Inside: the big title, the stage line, the strip of the
## run's stages; THE RUN pane (CRASH LOG on a crash) with TRASH's grey header, its rows on dotted
## leaders and the gold BYTES EARNED box; YOUR CARD's sockets and tags; SYSOP's pane (his face, his
## name, his line, NEW IN CODEX); the two OS buttons and the status line. The mockup's drawing code
## (.check/mockups/v49/end_art3_body.gd) ported as it is; EndCard says what to show and when.
## Art px, the window's top-left at (0, 0); every buffer here is drawn at a place these say.
## No RNG, no Tuning, no rules.

const W := 312
const H := 252
const PX := 8                 ## the panes' left
const LW := 150               ## THE RUN's width
const RX := 164               ## YOUR CARD's left
const RW := W - 8 - RX        ## ...its width (five sockets)
const ROW := 11
const ROWS: Array[String] = ["ROOMS CLEANED", "BUGS REMOVED", "BITS FOUND", "SECRET COMBOS", "TIME"]
## Each stage's own floor ramp, stage 0 (the BOOT SECTOR) first: FloorMarks.FLOOR_RAMP's by biome.
const STAGE_RAMPS: Array[String] = ["bios", "floor", "heap", "kernel", "raster", "network", "source"]
const PANE_Y := 71
const PANE_H := 12 + 4 + 5 * ROW + 2 + 16 + 4
const SYS_Y := PANE_Y + PANE_H + 6
const SYS_H := 38
const BTN_Y := SYS_Y + 44
const BTN_H := 16
const BTN_GAP := 6
const SOCK_STEP := 26
const TAG_H := 11
const TAG_GAP := 3
const TAG_ROW := 13
const PLATE_W := 15
const CODEX_MAX := 4          ## NEW IN CODEX shows this many icons, then "+N"


## The window (shadow included: (W + 3) x (H + 3)) without anything that counts or drops in.
## `d`: title, ramp, path, bar ("bar", "run_bar", "gold"), sub, stages, done, at, crash, pane,
## status, hint, sockets. `lit`: the row lit in the pick blue (ROWS.size(): the BYTES box; -1 none).
static func board(d: Dictionary, lit: int) -> KitBuf:
	var b := KitBuf.new(W + 3, H + 3)
	var k := KitArt.ink()
	var grey := KitArt.ramp("grey")
	var bone := KitArt.ramp("bone")
	var crash: bool = d.get("crash", false)
	# The window: shadow, the bar (path + close box), the screen.
	b.rect(3, 3, W, H, KitHub.col("black"))
	var bar := String(d.get("bar", "bar"))
	var bar_c: Color = KitArt.c("gold", 1) if bar == "gold" else KitHub.col(bar)
	var bar_hi: Color = KitArt.c("gold", 2) if bar == "gold" else (KitHub.col("run_bar_hi") if bar == "run_bar" else KitHub.col("bar_hi"))
	b.rect(0, 0, W, 14, bar_c).rect(0, 0, W, 1, bar_hi)
	KitIntro.text(b, String(d.get("path", "")), 5, 2, bone[4])
	b.rect(W - 13, 3, 9, 9, KitHub.col("black")).rect(W - 11, 7, 5, 1, KitHub.col("white"))
	b.rect(0, 14, W, H - 14, KitHub.col("screen"))
	# The title at x2, the line under it, the stage strip.
	var r := KitArt.ramp(String(d.get("ramp", "gold")))
	var t := KitArt.text_buf(String(d.get("title", "")), r[4], true, r[3], k)
	var ox: int = (W - t.img.get_width() * 2) / 2
	for yy in t.img.get_height():
		for xx in t.img.get_width():
			var col := t.img.get_pixel(xx, yy)
			if col.a > 0.0:
				b.rect(ox + xx * 2, 19 + yy * 2, 2, 2, col)
	var sub := String(d.get("sub", ""))
	KitArt.text(b, sub, (W - KitArt.text_width(sub)) / 2 + 1, 42, KitArt.c("mint", 3))
	_strip(b, int(d.get("stages", 7)), int(d.get("done", 0)), int(d.get("at", 0)), crash)
	# THE RUN pane: TRASH's list header, the rows on dotted leaders, the BYTES box.
	_pane(b, PX, PANE_Y, LW, PANE_H, String(d.get("pane", "THE RUN")))
	for i in ROWS.size():
		var ry := PANE_Y + 16 + i * ROW
		var on := i == lit
		if on:
			b.rect(PX + 2, ry - 2, LW - 4, ROW, KitHub.col("pick"))
		var lab := ROWS[i]
		KitArt.text(b, lab, PX + 6, ry, KitHub.col("white") if on else bone[3])
		var lx := PX + 8 + KitArt.text_width(lab)
		for x in range(lx, PX + LW - 8, 3):
			b.put(x, ry + 6, KitHub.col("white") if on else grey[1])
	var by := bytes_box_y()
	var bon := lit == ROWS.size()
	var g := KitArt.ramp("gold")
	b.rect(PX + 4, by, LW - 8, 16, k).rect(PX + 5, by + 1, LW - 10, 14, g[1] if bon else KitArt.c("ink", 1))
	b.rect(PX + 5, by + 1, LW - 10, 1, g[4] if bon else g[3]).rect(PX + 5, by + 14, LW - 10, 1, g[2])
	b.rect(PX + 5, by + 1, 1, 14, g[3]).rect(PX + LW - 6, by + 1, 1, 14, g[3])
	KitArt.text(b, "BYTES EARNED", PX + 9, by + 5, g[4])
	# YOUR CARD pane: one socket per card slot (5 with the workshop's EXPANSION BAY), then the tags.
	_pane(b, RX, PANE_Y, RW, PANE_H, "YOUR CARD")
	var n := int(d.get("sockets", 4))
	for i in n:
		var s := sock_at(i, n)
		b.rect(s.x, s.y, KitCard.CHIP.x + 2, KitCard.CHIP.y + 2, k).rect(s.x + 1, s.y + 1, KitCard.CHIP.x, KitCard.CHIP.y, KitArt.c("ink", 1))
		b.rect(s.x + 1, s.y + 1, KitCard.CHIP.x, 1, KitArt.c("ink", 2))
	# SYSOP's pane: black, a grey rim, his name (his terminal, line and codex corner are drawn on top).
	b.rect(PX, SYS_Y, W - 16, SYS_H, KitHub.col("black"))
	KitIntro.frame(b, PX, SYS_Y, W - 16, SYS_H, grey[1])
	KitArt.text(b, "SYSOP", PX + 38, SYS_Y + 7, KitArt.c("lime", 3))
	# The status line: the desktop's hint.
	b.rect(0, H - 13, W, 1, grey[1]).rect(0, H - 12, W, 12, KitHub.col("black"))
	var hint := String(d.get("hint", ""))
	KitArt.text(b, hint, W - 6 - KitArt.text_width(hint), H - 10, grey[3])
	KitArt.text(b, String(d.get("status", "")), 6, H - 10, KitArt.c("red", 3) if crash else KitArt.c("mint", 3))
	KitIntro.frame(b, 0, 0, W, H, KitHub.col("black"))
	return b


## The strip of the run's stages: one numbered plate each in its own ramp; cleared ones bright, the
## one the run ended on framed gold (red, filled red and cracked on a crash), the rest dark.
static func _strip(b: KitBuf, n: int, done: int, at: int, crash: bool) -> void:
	var k := KitArt.ink()
	var sx0 := (W - n * (PLATE_W + 2) + 2) / 2
	var sy := 53
	for i in n:
		var x := sx0 + i * (PLATE_W + 2)
		var sr := KitArt.ramp(STAGE_RAMPS[mini(i, STAGE_RAMPS.size() - 1)])
		var cleared := i < done
		var here := i + 1 == at
		var fill: Color = sr[2] if cleared else KitArt.c("ink", 1)
		if crash and here:
			fill = KitArt.c("red", 1)
		b.rect(x, sy, PLATE_W, 11, k).rect(x + 1, sy + 1, PLATE_W - 2, 9, fill)
		if cleared:
			b.rect(x + 1, sy + 1, PLATE_W - 2, 1, sr[3])
		if crash and here:
			# the crack: a jagged dark line down each side of the number
			var cr := KitArt.c("red", 0)
			for p: Vector2i in [Vector2i(2, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(2, 5), Vector2i(3, 6), Vector2i(4, 7), Vector2i(4, 8), Vector2i(3, 9),
					Vector2i(12, 1), Vector2i(11, 2), Vector2i(11, 3), Vector2i(12, 4), Vector2i(12, 5), Vector2i(11, 6)]:
				b.put(x + p.x, sy + p.y, cr)
		var num := str(i + 1)
		KitArt.text(b, num, x + (PLATE_W - KitArt.text_width(num)) / 2 + 1, sy + 2, KitArt.c("bone", 4) if cleared or here else KitArt.c("ink", 3))
		if here:
			var fr := KitArt.ramp("red") if crash else KitArt.ramp("gold")
			b.rect(x - 1, sy - 1, PLATE_W + 2, 1, fr[3]).rect(x - 1, sy + 11, PLATE_W + 2, 1, fr[3]).rect(x - 1, sy - 1, 1, 13, fr[3]).rect(x + PLATE_W, sy - 1, 1, 13, fr[3])


## A pane: TRASH's grey header strip with its name, an ink rule, the screen under it, a grey rim.
static func _pane(b: KitBuf, x: int, y: int, w: int, h: int, title: String) -> void:
	var grey := KitArt.ramp("grey")
	b.rect(x, y, w, h, KitHub.col("screen"))
	b.rect(x, y, w, 12, grey[1]).rect(x, y + 11, w, 1, KitArt.ink())
	KitArt.text(b, title, x + 5, y + 2, grey[4])
	KitIntro.frame(b, x, y, w, h, grey[1])


# --- where things go (art px from the window's top-left) --------------------------------------------

## Row `i`'s number: its right edge and its top.
static func row_at(i: int) -> Vector2i:
	return Vector2i(PX + LW - 6, PANE_Y + 16 + i * ROW)


static func bytes_box_y() -> int:
	return PANE_Y + 16 + ROWS.size() * ROW + 1


## The BYTES number: its right edge and its top.
static func bytes_at() -> Vector2i:
	return Vector2i(PX + LW - 9, bytes_box_y() + 3)


## Socket `i` of `n`'s top-left (its ink rim), the row centred in YOUR CARD.
static func sock_at(i: int, n: int) -> Vector2i:
	var s0 := RX + (RW - (n * SOCK_STEP - 2)) / 2
	return Vector2i(s0 + i * SOCK_STEP, PANE_Y + 16)


## The box the tags are centred in.
static func tag_box() -> Rect2i:
	var ty := PANE_Y + 16 + KitCard.CHIP.y + 5
	return Rect2i(RX + 4, ty, RW - 8, PANE_Y + PANE_H - 3 - ty)


## The tags' top-lefts for tags `widths` wide: rows that fit the box, each row and the block centred.
static func tag_layout(widths: Array) -> Array[Vector2i]:
	var box := tag_box()
	var rows: Array = []
	var cur: Array = []
	var cw := 0
	for w: int in widths:
		if not cur.is_empty() and cw + TAG_GAP + w > box.size.x:
			rows.append([cur, cw])
			cur = []
			cw = 0
		cw = cw + TAG_GAP + w if not cur.is_empty() else w
		cur.append(w)
	if not cur.is_empty():
		rows.append([cur, cw])
	var out: Array[Vector2i] = []
	var y := box.position.y + (box.size.y - (rows.size() * TAG_ROW - 2)) / 2
	for row: Array in rows:
		var x := box.position.x + (box.size.x - int(row[1])) / 2
		for w: int in row[0]:
			out.append(Vector2i(x, y))
			x += w + TAG_GAP
		y += TAG_ROW
	return out


static func sysop_at() -> Vector2i:
	return Vector2i(PX + 6, SYS_Y + 3)


static func line_at(k: int) -> Vector2i:
	return Vector2i(PX + 38, SYS_Y + 18 + k * 9)


## NEW IN CODEX: the label's right edge and top (the icons sit 9 px under it, right-aligned).
static func codex_at() -> Vector2i:
	return Vector2i(W - 14, SYS_Y + 4)


## Codex icon `i` of `n` shown: its top-left (the first is leftmost; the row ends at codex_at's x).
static func codex_icon_at(i: int, n: int) -> Vector2i:
	var c := codex_at()
	var x := c.x - (n - i) * KitTerm.PASSIVE_SLOT - (n - 1 - i) * 3
	return Vector2i(x, c.y + 9)


## Button `i` (0 RUN AGAIN, 1 HUB).
static func button_rect(i: int) -> Rect2i:
	var bw := (W - 16 - BTN_GAP) / 2
	return Rect2i(PX + i * (bw + BTN_GAP), BTN_Y, bw, BTN_H)


# --- the pieces drawn on top ------------------------------------------------------------------------

## A row's number, right-aligned on its leader, over a patch of the row's ground (`lit`: the pick
## blue, white figures). Drawn at (right - width - 2, top - 1).
static func number(s: String, lit: bool) -> KitBuf:
	var w := KitArt.text_width(s)
	var b := KitBuf.new(w + 3, 9)
	b.rect(0, 0, w + 3, 9, KitHub.col("pick") if lit else KitHub.col("screen"))
	KitArt.text(b, s, 2, 1, KitHub.col("white") if lit else KitArt.c("bone", 4))
	return b


## BYTES EARNED's figure: the big gold digits (drawn at (right - text_width(s, true), top)).
static func bytes(s: String) -> KitBuf:
	return KitArt.text_buf(s, KitArt.c("gold", 4), true, KitArt.c("gold", 3), KitArt.ink())


## A record fell: the gold BEST tag (drawn 3 px left of the number, 1 px up).
static func best() -> KitBuf:
	var w := KitArt.text_width("BEST") + 5
	var g := KitBuf.new(w, 9)
	g.rect(0, 0, w, 9, KitArt.c("gold", 3)).rect(0, 0, w, 1, KitArt.c("gold", 4))
	KitArt.text(g, "BEST", 3, 1, KitArt.ink())
	return g


## A module chip in its state's look (drawn at its socket's top-left).
static func chip(id: String, state: int) -> KitBuf:
	return KitCard.chip(id, CardModules.tag_of(id), state).outlined(KitArt.ink())


## A passive's name tag in `ramp` (a secret combo lime, a legendary gold, a snap its link's colour).
static func tag(name: String, ramp: String) -> KitBuf:
	var r := KitArt.ramp(ramp)
	var w := KitArt.text_width(name) + 9
	var g := KitBuf.new(w, TAG_H)
	g.rect(0, 0, w, TAG_H, KitArt.ink()).rect(1, 1, w - 2, 9, r[2]).rect(1, 1, w - 2, 1, r[3]).rect(1, 1, 2, 9, r[4])
	KitArt.text(g, name, 5, 2, KitArt.c("bone", 4), false, null, KitArt.ink())
	return g


static func tag_width(name: String) -> int:
	return KitArt.text_width(name) + 9


## A combo's codex icon: its passive slot (gold for a legendary).
static func codex_icon(name: String) -> KitBuf:
	var tones: Array = KitArt.ramp("gold") if CardCombos.legendary(name) else KitArt.ramp("bone")
	return KitTerm.passive_slot(BuffBar.glyph_of("secret", name), tones, BuffBar.rim_of("secret", "", name), -1.0, false, "secret", 1, false)


static func codex_label() -> KitBuf:
	return KitArt.text_buf("NEW IN CODEX", KitArt.c("gold", 4))


static func more(n: int) -> KitBuf:
	return KitArt.text_buf("+%d" % n, KitArt.c("gold", 4))


## A line of SYSOP's (typed out: drawn cut at its left part).
static func line(s: String) -> KitBuf:
	return KitArt.text_buf(s, KitArt.c("bone", 4))


static func sysop(face: String) -> KitBuf:
	return KitSysop.body(face, "", 3, 0, true, 0)


## The two OS buttons (W - 16 wide): a grey bevel; the picked one (`sel`) in the desktop's blue with
## a white rim. `caps`: their keycaps.
static func buttons(sel: int, caps: Array = ["ENTER", "SPACE"]) -> KitBuf:
	var gw := W - 16
	var bw := (gw - BTN_GAP) / 2
	var grey := KitArt.ramp("grey")
	var g := KitBuf.new(gw, BTN_H)
	for i in 2:
		var x := i * (bw + BTN_GAP)
		var on := i == sel
		g.rect(x, 0, bw, BTN_H, KitArt.ink())
		if on:
			g.rect(x + 1, 1, bw - 2, 14, KitHub.col("pick")).rect(x + 1, 1, bw - 2, 1, KitHub.col("white"))
			g.rect(x + 1, 14, bw - 2, 1, KitHub.col("white")).rect(x + 1, 1, 1, 14, KitHub.col("white")).rect(x + bw - 2, 1, 1, 14, KitHub.col("white"))
		else:
			g.rect(x + 1, 1, bw - 2, 14, grey[1]).rect(x + 1, 1, bw - 2, 1, grey[2]).rect(x + 1, 14, bw - 2, 1, grey[0])
		var key := String(caps[i])
		var lab := "RUN AGAIN" if i == 0 else "HUB"
		var kw := SettingsBoard.keycap_w(key) if key != "" else -4   # no cap: the label alone, centred
		var tw := kw + 4 + KitArt.text_width(lab)
		var kx := x + (bw - tw) / 2
		if key != "":
			SettingsBoard.keycap(g, kx, 2, key)
		KitArt.text(g, lab, kx + kw + 4, 4, KitHub.col("white") if on else KitArt.c("bone", 3))
	return g
