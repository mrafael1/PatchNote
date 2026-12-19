class_name KitPath
extends RefCounted
## M76 (PLAN 0.16.4): the art of the Path module (the v13 map mockup's scene 8) and of
## Anticipation's door plates (scene 7): the module's icon and widget, the route screen's pieces
## (the circuit backdrop, the small rooms behind and ahead, the room cards, the danger bars, the
## key caps of its footer) and the hologram plate a door projects. Presentation only: every
## function takes plain values and returns pixels. No RNG, no rules.

const IDS: Array[String] = ["path"]
## The mockup's icon (rows 2..13, columns 1..14: centred like the others, M75b).
const ICON := ["", ".WWWW......WWWW", ".WWW........WWW", ".WWXX......XXWW", ".W..XX....XX..W", ".....XX..XX", "......XXXX",
	".......XX", ".......XX", ".......XX", ".......XX", ".......XX", "......oXXo"]
## A room kind's colour (the mockup's TYPECOL; "unknown" is a room not dealt yet).
const TYPECOL := {"start": "lime", "normal": "bone", "elite": "magenta", "fountain": "mint", "boss": "gold", "cache": "cyan",
	"shop": "orange", "unknown": "grey"}
## The plate a door projects (art px), and where its art buffer puts the door's front.
const SIGN := Vector2i(40, 20)
const SIGN_BUF := Vector2i(112, 84)
const SIGN_FRONT := Vector2i(56, 42)
## A route card (art px).
const CARD := Vector2i(134, 66)
const CARD_NARROW := 118
const WIRE := "1a2458"


static func has(id: String) -> bool:
	return id in IDS


## The module's 16 x 16 icon in its tag's ramp `r`.
static func icon(_id: String, r: Array) -> KitBuf:
	return KitBuf.new(16, 16).grid(ICON, {"X": r[3], "x": r[2], "o": r[1], "w": r[4], "W": Color.WHITE, "k": KitArt.ink()}, 0, 1)


## The kind a room shows on a card or a plate as its 7 x 7 icon.
static func kind_icon(kind: String) -> String:
	if kind == "spin":
		return "unknown"   # M78b ROULETTE ROUTE: the reel picks it
	return kind if KitProps.ICON.has(kind) else "normal"


static func type_ramp(kind: String) -> Array:
	return KitArt.ramp(String(TYPECOL.get(kind, "cyan")))


# --- shared: danger bars ------------------------------------------------------------------------

## Three rising bars (21 x 14), `n` of them lit red; a safe room shows a big tick instead.
static func danger_bars(g: KitBuf, x: int, y: int, n: int, safe: bool) -> void:
	if safe:
		KitCard._grid_s(g, KitProps.ICON["tick"], {"T": KitArt.c("mint", 4), "t": KitArt.c("mint", 2)}, x, y, 2)
		return
	for k in 3:
		var on := k < n
		g.rect(x + k * 7, y, 7, 14, KitArt.ink())
		g.rect(x + 1 + k * 7, y + 1 + (2 - k) * 3, 5, 12 - (2 - k) * 3, KitArt.c("red", 2) if on else KitArt.c("ink", 2))
		if on:
			g.rect(x + 1 + k * 7, y + 1 + (2 - k) * 3, 5, 1, KitArt.c("red", 4))


## The same, small (15 x 10), for a door's plate.
static func danger_small(g: KitBuf, x: int, y: int, n: int, safe: bool) -> void:
	if safe:
		KitCard._grid_s(g, KitProps.ICON["tick"], {"T": KitArt.c("mint", 4), "t": KitArt.c("mint", 2)}, x + 1, y - 2, 2)
		return
	for k in 3:
		var on := k < n
		g.rect(x + k * 5, y, 5, 10, KitArt.ink())
		g.rect(x + 1 + k * 5, y + 1 + (2 - k) * 2, 3, 8 - (2 - k) * 2, KitArt.c("red", 2) if on else KitArt.c("ink", 2))
		if on:
			g.rect(x + 1 + k * 5, y + 1 + (2 - k) * 2, 3, 1, KitArt.c("red", 4))


## A 7 x 7 room icon at `s` px a cell, outlined in ink when `outline`.
static func room_icon(g: KitBuf, kind: String, x: int, y: int, s := 1, outline := false) -> void:
	var rows: Array = KitProps.ICON.get(kind, KitProps.ICON["unknown"])
	if outline:
		var m := {}
		for key: String in KitProps._map():
			m[key] = KitArt.ink()
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			KitCard._grid_s(g, rows, m, x + d.x * s, y + d.y * s, s)
	KitCard._grid_s(g, rows, KitProps._map(), x, y, s)


# --- Anticipation: the plate a door projects (scene 7) ---------------------------------------

## The hologram plate (40 x 20): the room's icon at 2x on its colour, then the danger bars (or
## a tick for a safe room). `f` (0..1) moves its scan lines; `kind` "unknown": a room the Path
## module has not dealt yet (a question mark, the bars unlit).
static func plate(kind: String, danger: int, safe: bool, f: int) -> KitBuf:
	var w := SIGN.x
	var h := SIGN.y
	var g := KitBuf.new(w, h)
	var k := KitArt.ink()
	var cy := KitArt.ramp("cyan")
	var deep := Color.html("#0b2244")
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k).rect(1, 1, w - 2, h - 2, deep)
	var scan := deep.lerp(cy[3], 0.10)
	for j in range(2 + f % 2, h - 1, 2):
		g.rect(1, j, w - 2, 1, scan)
	g.rect(1, 1, w - 2, 1, cy[2]).rect(1, h - 2, w - 2, 1, cy[1]).rect(1, 1, 1, h - 2, cy[2]).rect(w - 2, 1, 1, h - 2, cy[1])
	for q: Vector2i in [Vector2i(1, 1), Vector2i(w - 3, 1), Vector2i(1, h - 3), Vector2i(w - 3, h - 3)]:
		g.rect(q.x, q.y, 2, 2, cy[4])
	g.rect(3, 3, 16, 14, type_ramp(kind)[0])
	room_icon(g, kind_icon(kind), 4, 3, 2)
	danger_small(g, 22, 5, danger, safe)
	return g


## The plate in front of a door with its projector beams and its shadow, in a SIGN_BUF buffer
## whose SIGN_FRONT is the door's front (the middle of its opening, on the floor's edge). `dir`
## points into the room. `f` (0..3): the beams' dashes march and the scan lines move.
static func door_plate(dir: Vector2i, kind: String, danger: int, safe: bool, f: int) -> KitBuf:
	var g := KitBuf.new(SIGN_BUF.x, SIGN_BUF.y)
	var fr := SIGN_FRONT
	var c := fr + dir * (34 if dir.x != 0 else 22)
	var x := c.x - SIGN.x / 2
	var y := c.y - SIGN.y / 2
	var w := SIGN.x
	var h := SIGN.y
	# The projector's two beams, from either side of the door to the plate's near corners.
	var beam := KitArt.alpha(KitArt.c("cyan", 2), 0.5)
	var perp := Vector2i(absi(dir.y), absi(dir.x))
	var near := Vector2i(x + 2, y + 2) if dir.x == 0 else Vector2i(x if dir.x > 0 else x + w, y + 2)
	if dir.y != 0:
		near = Vector2i(x + 2, y if dir.y > 0 else y + h)
	var near2 := Vector2i(x + w - 3, near.y) if dir.x == 0 else Vector2i(near.x, y + h - 3)
	var a := fr + dir * 2 - perp * 10
	var b := fr + dir * 2 + perp * 10
	for pair: Array in [[a, near], [b, near2]]:
		var pts := KitBuf.points(pair[0].x, pair[0].y, pair[1].x, pair[1].y)
		for i in pts.size():
			if posmod(i + f, 4) < 2:
				g.put(pts[i].x, pts[i].y, beam)
	# Its shadow on the floor, then the plate.
	var sh := KitArt.alpha(KitArt.ink(), 0.42)
	for j in 4:
		var ny := (j + 0.5 - 2.0) / 2.0
		var hw := roundi(sqrt(maxf(0.0, 1.0 - ny * ny)) * 15.0)
		if hw > 0:
			g.rect(c.x - hw, c.y + 14 + j, hw * 2, 1, sh)
	g.blit(plate(kind, danger, safe, f), x, y)
	return g


# --- the route screen (scene 8) ----------------------------------------------------------------

## The circuit backdrop of a w x h route screen, its top bar (with the gold tape) and its footer
## bar. Drawn once a size and kept.
static func backdrop(w: int, h: int) -> KitBuf:
	var g := KitBuf.new(w, h)
	var f := KitArt.ramp("floor")
	var wire := Color.html(WIRE)
	g.rect(0, 0, w, h, f[0])
	var cols := maxi(1, (w - 12) / 12)
	var rows := maxi(1, (h - 12) / 12)
	for n in 70:
		var hh := KitArt.hash3(8, n, 1)
		var x := (hh % cols) * 12 + 6
		var y := ((hh >> 7) % rows) * 12 + 6
		var ln := 24 + ((hh >> 13) % 6) * 12
		var d := (hh >> 17) % 4
		var x1 := x + (ln if d == 0 else (-ln if d == 2 else 0))
		var y1 := y + (ln if d == 1 else (-ln if d == 3 else 0))
		var x2 := x1 + (12 if (hh >> 20) & 1 != 0 else -12)
		var y2 := y1 + (12 if (hh >> 21) & 1 != 0 else -12)
		g.line(x, y, x1, y1, wire).line(x1, y1, x2, y2, wire)
		g.rect(x - 1, y - 1, 3, 3, wire).rect(x2 - 1, y2 - 1, 3, 3, f[1]).put(x2, y2, f[0])
	for n in 40:
		var hh := KitArt.hash3(8, n, 2)
		g.rect(hh % w, (hh >> 10) % h, 2, 2, wire if (hh >> 9) % 5 != 0 else f[2])
	var k := KitArt.ink()
	g.rect(0, 0, w, 28, k).rect(0, 27, w, 1, KitArt.c("ink", 3))
	for j in 2:
		for i in w:
			g.put(i, 28 + j, KitArt.c("gold", 1) if ((i + j) >> 2) & 1 != 0 else k)
	g.rect(0, h - 22, w, 22, k).rect(0, h - 22, w, 1, KitArt.c("ink", 3))
	return g


## A small room (the mockup's miniRoom): brick walls, a tiled floor, the kind's mark on it, its
## doors (side -> "open", "boss", "locked"). `dim` darkens it (the rooms behind).
static func mini_room(g: KitBuf, x: int, y: int, w: int, h: int, kind: String, doors: Dictionary, dim := 0.0) -> Vector2i:
	var br := KitArt.ramp("brick")
	var f := KitArt.ramp("floor")
	var k := KitArt.ink()
	g.rect(x, y, w, h, k).rect(x + 1, y + 1, w - 2, h - 2, br[1]).rect(x + 1, y + 1, w - 2, 1, br[3]).rect(x + 1, y + 1, 1, h - 2, br[3])
	g.rect(x + 3, y + 3, w - 6, 3, br[2]).rect(x + 3, y + 5, w - 6, 1, br[0])
	var fx := x + 3
	var fy := y + 6
	var fw := w - 6
	var fh := h - 9
	var boss := kind == "boss"
	g.rect(fx, fy, fw, fh, f[1] if boss else f[2])
	for i in range(8, fw, 8):
		g.rect(fx + i, fy, 1, fh, f[0] if boss else f[1])
	for i in range(8, fh, 8):
		g.rect(fx, fy + i, fw, 1, f[0] if boss else f[1])
	g.rect(fx, fy, fw, 1, f[0])
	var cx := fx + fw / 2
	var cy := fy + fh / 2
	var rr := mini(fw, fh) / 2
	match kind:
		"elite":
			var n := roundi((rr + 4 + rr - 3) * 3.3)
			for i in n:
				var a := float(i) / n * TAU
				g.put(roundi(cx + cos(a) * (rr + 4)), roundi(cy + sin(a) * (rr - 3)), KitArt.c("magenta", 2) if (i >> 2) & 1 != 0 else KitArt.c("magenta", 0))
		"fountain":
			g.ell(cx, cy, rr + 2, maxf(1.0, rr - 4), KitArt.c("mint", 1)).ell(cx, cy, maxf(1.0, rr - 3), maxf(1.0, rr - 7), KitArt.c("mint", 0))
		"boss":
			_tape(g, fx + 1, fy + 1, fw - 2, 2, KitArt.c("red", 2))
			_tape(g, fx + 1, fy + fh - 3, fw - 2, 2, KitArt.c("red", 2))
		"cache":
			_tape(g, cx - 12, cy - 9, 24, 18, KitArt.c("gold", 1), f[1])
			g.rect(cx - 10, cy - 7, 20, 14, f[1])
	for side: String in doors:
		var dk := String(doors[side])
		var dc: Color = KitArt.c("gold", 3) if dk == "boss" else (KitArt.c("red", 2) if dk == "locked" else f[0])
		match side:
			"n":
				g.rect(cx - 6, y, 12, 6, k).rect(cx - 5, y + 1, 10, 5, dc)
			"s":
				g.rect(cx - 6, y + h - 3, 12, 3, k).rect(cx - 5, y + h - 3, 10, 2, dc)
			"w":
				g.rect(x, cy - 6, 3, 12, k).rect(x + 1, cy - 5, 2, 10, dc)
			"e":
				g.rect(x + w - 3, cy - 6, 3, 12, k).rect(x + w - 3, cy - 5, 2, 10, dc)
	if dim > 0.0:
		g.tint(x, y, w, h, KitArt.alpha(k, dim))
	return Vector2i(cx, cy)


static func _tape(g: KitBuf, x: int, y: int, w: int, h: int, c1: Color, c2: Variant = null) -> void:
	var dark: Color = c2 if c2 != null else KitArt.ink()
	for j in h:
		for i in w:
			g.put(x + i, y + j, c1 if ((i + j) >> 2) & 1 != 0 else dark)


## A sprite standing with its feet at (x, y).
static func stand(g: KitBuf, name: String, x: int, y: int, frame := 0) -> void:
	var s := KitArt.sprite(name, frame)
	if s != null:
		g.blit(s, x - s.w / 2, y - s.h)


## A sprite centred on (x, y).
static func centred(g: KitBuf, name: String, x: int, y: int, frame := 0) -> void:
	var s := KitArt.sprite(name, frame)
	if s != null:
		g.blit(s, x - s.w / 2, y - s.h / 2)


## A room behind the player (22 x 24, dimmed) with its mark: the start's flag, else a tick.
static func trail_cell(kind: String) -> KitBuf:
	var g := KitBuf.new(22, 24)
	mini_room(g, 0, 0, 22, 24, kind if kind in ["start", "cache", "elite", "fountain"] else "normal", {"e": "open", "w": "open"}, 0.35)
	room_icon(g, "start" if kind == "start" else "tick", 8, 9, 1, true)
	return g


## The room the player stands in (32 x 32).
static func node_cell(kind: String) -> KitBuf:
	var g := KitBuf.new(32, 32)
	mini_room(g, 0, 0, 32, 32, kind if kind in ["start", "cache", "elite", "fountain"] else "normal", {"w": "open", "e": "open"})
	return g


## A room of the stage not reached yet (22 x 20): a question mark.
static func unknown_cell() -> KitBuf:
	var g := KitBuf.new(22, 20)
	mini_room(g, 0, 0, 22, 20, "normal", {}, 0.6)
	room_icon(g, "unknown", 8, 7, 1, true)
	return g


## The boss's room (36 x 36), its door gold; `locked`: the lock on its way in.
static func boss_cell(locked: bool) -> KitBuf:
	var g := KitBuf.new(50, 36)
	mini_room(g, 12, 0, 36, 36, "boss", {"w": "boss"})
	room_icon(g, "boss", 23, 13, 2, true)
	if locked:
		g.rect(0, 11, 13, 13, KitArt.ink())
		room_icon(g, "lock", 3, 14)
	return g


## A soft light pool (the mockup's glow: two flat steps), radius `r`, as a buffer 2r + 1 wide.
static func glow(r: int, col: Color) -> KitBuf:
	var g := KitBuf.new(r * 2 + 1, r * 2 + 1)
	g.disc_i(r, r, r, KitArt.alpha(col, 0.09)).disc_i(r, r, roundi(r * 0.6), KitArt.alpha(col, 0.2))
	return g


## A room card: `v` {kind, name, danger, safe, reward ("bits", "key", "cache", "hearts"), amount,
## exact (overclocked: the number shows)}. `w`: the card's width (CARD.x, CARD_NARROW).
static func card(v: Dictionary, w := 134) -> KitBuf:
	var h := CARD.y
	var g := KitBuf.new(w, h)
	var kind := String(v.get("kind", "normal"))
	var ramp := type_ramp(kind)
	var k := KitArt.ink()
	var f := KitArt.ramp("floor")
	g.rect(0, 0, w, h, k).rect(1, 1, w - 2, h - 2, f[1]).rect(1, 1, w - 2, 1, f[2])
	g.rect(1, 2, w - 2, 5, ramp[1]).rect(1, 2, w - 2, 1, ramp[3]).rect(1, 7, w - 2, 1, k)
	var narrow := w < CARD.x
	var m := mini_room(g, 6, 13, 44 if narrow else 58, 46, kind, {"w": "open"})
	var danger := int(v.get("danger", 0))
	match kind:
		"elite":
			stand(g, "elite", m.x, m.y + 12)
		"cache":
			stand(g, "cache", m.x, m.y + 8)
			g.rect(6, m.y - 6, 3, 12, KitArt.c("red", 2))
		"fountain":
			g.blit(glow(14, KitArt.c("mint", 3)), m.x - 14, m.y - 14)
			stand(g, "station", m.x, m.y + 12)
		_:
			var foes := ["beetle", "worm", "trojan"]
			var step := 10 if narrow else 14
			for i in clampi(danger, 1, 3):
				stand(g, foes[i], m.x - step + i * step, m.y + 8 + (i % 2) * 4)
	var name := String(v.get("name", "?"))
	var tx := 54 if narrow else 70   # narrow (a 432 px room): a smaller room, the text fits
	KitArt.text(g, name, tx, 13, ramp[2], true, ramp[4], k)
	var safe := bool(v.get("safe", false))
	danger_bars(g, tx, 28, danger, safe)
	var rx := tx + 30
	var ry := 30
	g.rect(rx - 2, ry - 3, 30, 18, k).rect(rx - 1, ry - 2, 28, 16, KitArt.c("ink", 1))
	match String(v.get("reward", "bits")):
		"key":
			centred(g, "keycard", rx + 13, ry + 6)
		"cache":
			centred(g, "cache", rx + 13, ry + 6)
		"hearts":
			centred(g, "heart", rx + 8, ry + 6)
			centred(g, "heart", rx + 19, ry + 6)
		_:
			centred(g, "bit", rx + 8, ry + 6)
			centred(g, "bit", rx + 18, ry + 7, 1)
	var exact := bool(v.get("exact", false))
	var n := 0 if kind == "fountain" else danger + 1
	for i in n:
		g.blit(KitArt.sprite("bit", i), tx + i * 7, 48)
	if exact:
		var s := "+%d" % int(v.get("amount", 0))
		KitArt.text(g, s, tx + n * 7 + (2 if n > 0 else 0), 48, KitArt.c("mint", 3) if kind != "fountain" else KitArt.c("red", 3), false, null, k)
	return g


## M78b ROULETTE ROUTE: the SPIN card (Path's card when Gold touches it): a gold band, Gold's
## reel window with its symbols (coin, seven, heart) in the room's place, "SPIN" and a "?" for the
## reward: the reel picks the room.
static func spin_card(w := 134) -> KitBuf:
	var h := CARD.y
	var g := KitBuf.new(w, h)
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var f := KitArt.ramp("floor")
	g.rect(0, 0, w, h, k).rect(1, 1, w - 2, h - 2, f[1]).rect(1, 1, w - 2, 1, f[2])
	g.rect(1, 2, w - 2, 5, gd[1]).rect(1, 2, w - 2, 1, gd[3]).rect(1, 7, w - 2, 1, k)
	var narrow := w < CARD.x
	var rw := 44 if narrow else 58
	# The reel: an ink window, three cells, the middle one on the pay line.
	g.rect(6, 13, rw, 46, k).rect(7, 14, rw - 2, 44, KitArt.c("bone", 4)).rect(7, 14, rw - 2, 2, KitArt.c("bone", 2))
	var cw := (rw - 2) / 3
	for i in 3:
		var cx := 7 + i * cw + (cw - 9) / 2
		KitCard.sym(g, [0, 1, 3][i], cx, 31)
		if i > 0:
			g.rect(7 + i * cw, 16, 1, 40, KitArt.c("bone", 2))
	g.rect(7, 35, rw - 2, 1, KitArt.c("red", 3))
	var tx := 54 if narrow else 70
	KitArt.text(g, "SPIN", tx, 13, gd[2], true, gd[4], k)
	var rx := tx + 30
	var ry := 30
	g.rect(rx - 2, ry - 3, 30, 18, k).rect(rx - 1, ry - 2, 28, 16, KitArt.c("ink", 1))
	KitArt.text(g, "?", rx + 11, ry + 2, gd[3], false, null, k)
	for i in 3:
		g.rect(tx + i * 7, 30, 5, 12, KitArt.c("ink", 2)).rect(tx + i * 7, 30, 5, 1, gd[3])
	return g


## The STAGE n title of the route screen's top bar.
static func title(stage_no: int) -> KitBuf:
	var s := "STAGE %d" % stage_no
	var g := KitBuf.new(KitArt.text_width(s, true) + 2, 12)
	KitArt.text(g, s, 0, 0, KitArt.c("gold", 2), true, KitArt.c("gold", 4))
	return g


## A footer key cap (13 x 12): "u" / "d" an arrow, else its letter.
static func cap(g: KitBuf, x: int, y: int, s: String) -> void:
	var k := KitArt.ink()
	g.rect(x, y, 13, 12, k).rect(x + 1, y + 1, 11, 9, KitArt.c("bone", 4)).rect(x + 1, y + 9, 11, 1, KitArt.c("bone", 2))
	if s == "u":
		g.grid(["...X...", "..XXX..", ".XX.XX.", "XX...XX"], {"X": k}, x + 3, y + 3)
	elif s == "d":
		g.grid(["XX...XX", ".XX.XX.", "..XXX..", "...X..."], {"X": k}, x + 3, y + 3)
	elif s == KitCard.TOUCH_CAP:
		g.grid([".XXX.", "X...X", "X.X.X", "X...X", ".XXX."], {"X": k}, x + 4, y + 3)
	else:
		KitArt.text(g, s, x + 4, y + 1, k)


## The footer (w x 22): the mascot's "YOUR CALL.", the keys. `reroll`: R REROLL shows too.
static func footer(w: int, reroll: bool) -> KitBuf:
	var g := KitBuf.new(w, 22)
	centred(g, "blob", 20, 10, 1)
	KitArt.text(g, "YOUR CALL.", 36, 7, KitArt.c("mint", 3))   # M77c: capitals, the bubble's font
	var x := maxi(104, w / 2 - 84)
	cap(g, x, 5, "u")
	cap(g, x + 15, 5, "d")
	KitArt.text(g, "PICK", x + 33, 7, KitArt.c("bone", 3))
	cap(g, x + 82, 5, KitCard.use_key)
	KitArt.text(g, "GO", x + 100, 7, KitArt.c("gold", 3))
	if reroll:
		cap(g, x + 124, 5, "R")
		KitArt.text(g, "REROLL", x + 142, 7, KitArt.c("cyan", 3))
	return g


# --- the widget ----------------------------------------------------------------------------------

## PATH: a small map of the next step on a dark glass: the room the player stands in, the wire
## forking to the last hand's cards (their room icons), the one taken in gold. Under it the
## rooms dealt this stage as lamps and, overclocked, the reroll lamp. s: hand (kinds), pick (the
## card taken, -1 none), open (the route screen is up: the wire runs), dealt, reroll (0 none,
## 1 ready, 2 used).
static func widget(g: KitBuf, _id: String, s: Dictionary, t: float) -> void:
	var b := KitArt.ramp("bone")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	KitCard._plate(g, 0, 0, KitCard.WW, KitCard.WH, b)
	KitCard._lcd(g, 3, 3, 58, 28)
	var hand: Array = s.get("hand", [])
	var pick := int(s.get("pick", -1))
	var open := bool(s.get("open", false))
	# The room the player stands in.
	g.rect(6, 12, 11, 11, k).rect(7, 13, 9, 9, b[4]).rect(7, 21, 9, 1, b[2])
	g.rect(9, 15, 5, 5, k).rect(10, 16, 3, 3, KitArt.c("cyan", 2)).put(10, 16, Color.WHITE)
	# M91.2: with no hand yet, the fork still shows how many cards the state deals (2, then 3).
	var n := hand.size() if not hand.is_empty() else (2 if int(s.get("level", 1)) <= 0 else 3)
	for i in n:
		var cy := 16 + roundi((i - (n - 1) / 2.0) * 9.0)
		var on := i == pick
		var lit := on or (open and floori(t * 4.0) % n == i)
		var wc: Color = gd[3] if on else (KitArt.c("cyan", 2) if lit else KitArt.c("ink", 3))
		g.rect(17, 17, 6, 1, wc).rect(23, mini(17, cy), 1, absi(cy - 17) + 1, wc).rect(23, cy, 10, 1, wc)
		if n >= 3:
			# M91.3 (owner: three cards stuck to each other): no shared outline rows: each card is its
			# 7 rows, 2 px apart; the one taken keeps gold ends.
			g.rect(33, cy - 3, 25, 7, gd[3] if on else k).rect(34, cy - 3, 23, 7, KitArt.c("ink", 2) if not on else gd[1])
		else:
			g.rect(33, cy - 4, 25, 9, gd[3] if on else k).rect(34, cy - 3, 23, 7, KitArt.c("ink", 2) if not on else gd[1])
		if i < hand.size():
			room_icon(g, kind_icon(String(hand[i])), 35, cy - 3)
			var dl: Array = s.get("danger", [])
			var dn := int(dl[i]) if i < dl.size() else 0
			for d in 3:
				g.rect(44 + d * 4, cy - 1, 3, 3, KitArt.c("red", 2) if d < dn else KitArt.c("ink", 3))
		else:
			room_icon(g, "unknown", 35, cy - 3)
	# The rooms dealt this stage, as lamps; the reroll lamp.
	var dealt := int(s.get("dealt", 0))
	for i in 5:
		KitTower._led(g, 5 + i * 7, 35, KitArt.ramp("lime"), i < dealt)
	var rr := int(s.get("reroll", 0))
	if rr > 0:
		g.rect(42, 33, 19, 9, k).rect(43, 34, 17, 7, KitArt.c("cyan", 1) if rr == 1 else KitArt.c("ink", 2))
		KitArt.text(g, "R", 48, 33, Color.WHITE if rr == 1 else KitArt.c("ink", 4))
	else:
		KitCard.screw(g, 52, 37)


## The widget's state `u` (0..1) through its one install sweep: a hand is dealt, then taken.
static func sweep(_id: String, s: Dictionary, u: float) -> Dictionary:
	var o := s.duplicate()
	o["hand"] = ["elite", "cache", "fountain"]
	o["danger"] = [3, 2, 0]
	o["open"] = u < 0.7
	o["pick"] = -1 if u < 0.7 else 1
	o["dealt"] = int(u * 4.0)
	return o
