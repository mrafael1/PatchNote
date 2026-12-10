class_name KitMods4
extends RefCounted
## M109 (owner 2026-12-09 / 2026-12-10, the v21 mockup): the art of the Transform and the Trainer
## modules: their icons, their widgets (a layout per state: KitStates.BY_LEVEL) and install sweeps,
## and what they draw in the room: the beast (idle, swipe, slam), its claws' arcs, the form's bar,
## a captured monster in the team's mint, its bar, the capture ring, the small signs. Presentation
## only: plain values in, pixels out. No RNG, no rules.

const IDS: Array[String] = ["trainer", "transform"]
const BEAST_W := 36
const BEAST_H := 26
## An egg, cracked, a claw out of it.
const TRANSFORM := ["", ".....XXXXX......", "....XwwwwwX.....", "...XwWWwwwwX....", "..XwWWwwwwwwX...", "..XwwwwxwwwwX...",
	".XwwwwxwxwwwwX..", ".XwwxwwwwxwwwX..", ".XwxwxwwxwxwwXo.", ".XwwwwxxwwwwwXo.", ".XwwwwwwwwwwwXo.", "..XwwwwwwwwwX.o.",
	"..XwwwwwwwwwX...", "...XXwwwwwXX....", ".....XXXXX......"]
## A cage, a small bug in it.
const TRAINER := ["", ".XXXXXXXXXXXXXX.", ".X............X.", ".X.X..X..X..X.X.", ".X.X.wwwww..X.X.", ".X.XwwwwwwwX..X.", ".X.wwWwwwWww..X.",
	".X.wwwwwwwww..X.", ".X.XwwwwwwwX..X.", ".X.X.w.w.w..X.X.", ".X.X..X..X..X.X.", ".X............X.", ".XXXXXXXXXXXXXX.",
	"..oo........oo..", "..oo........oo.."]
const LOCK := [".XXX.", "X...X", "X...X", "XXXXX", "XXoXX", "XXoXX", "XXXXX"]
const STAR := ["..X..", ".XXX.", "XXXXX", ".XXX.", "X...X"]
const LEAP := ["..X..", "..X..", "X.X.X", ".XXX.", "..X..", ".....", "XXXXX"]
const ROAR := ["X..X..X", ".X..X..", ".X..X..", ".X..X..", "X..X..X"]


static func has(id: String) -> bool:
	return id in IDS


## The module's 16 x 16 icon in its tag's ramp `r`.
static func icon(id: String, r: Array) -> KitBuf:
	var b := KitBuf.new(16, 16)
	if id == "transform":
		return b.grid(TRANSFORM, {"X": r[1], "w": KitArt.c("bone", 3), "W": Color.WHITE, "x": r[3], "o": KitArt.c("cyan", 3)}, 0, 0)
	return b.grid(TRAINER, {"X": r[3], "w": KitArt.c("mint", 3), "W": KitArt.ink(), "o": r[1]}, 0, 0)


static func widget(g: KitBuf, id: String, s: Dictionary, t: float) -> void:
	if id == "transform":
		_transform(g, s, t)
	else:
		_trainer(g, s, t)


## A widget's state `u` (0..1) through its install sweep: the gauge fills; the cages light.
static func sweep(id: String, s: Dictionary, u: float) -> Dictionary:
	var out := s.duplicate()
	if id == "transform":
		out["gauge"] = u
		out["form"] = -1.0
		out["full"] = u >= 1.0
	else:
		out["near"] = u > 0.3 and u < 0.7
	return out


# --- Transform ------------------------------------------------------------------------------

## The egg in its vat (art px, 15 x 17 around cx, cy). `crack` 0 whole, 1 cracked with claws.
static func _egg(g: KitBuf, cx: int, cy: int, crack: int, lit: bool) -> void:
	var k := KitArt.ink()
	var bn := KitArt.ramp("bone")
	var mg := KitArt.ramp("magenta")
	g.ell(cx, cy, 7.5, 9.5, k).ell(cx, cy, 6.5, 8.5, bn[3]).ell(cx - 1, cy - 1, 5.0, 7.0, bn[4])
	g.rect(cx - 3, cy - 5, 2, 3, Color.WHITE)
	g.put(cx + 2, cy + 3, mg[3]).put(cx - 3, cy + 4, mg[3]).put(cx + 3, cy - 2, mg[3])
	if crack >= 1:
		var c: Color = mg[1] if lit else k
		for p: Vector2i in [Vector2i(-4, -1), Vector2i(-3, 0), Vector2i(-2, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(2, 1),
				Vector2i(3, 0), Vector2i(4, 1), Vector2i(-1, 1), Vector2i(-1, 2), Vector2i(2, 2)]:
			g.put(cx + p.x, cy + p.y, c)
		# Two claws through the shell.
		var cy3 := KitArt.ramp("cyan")
		for i in 3:
			var x := cx + 5 + i * 2
			var y := cy - 6 + i * 3
			g.rect(x - 1, y - 1, 5, 3, k).rect(x, y, 3, 1, cy3[3]).put(x + 2, y, Color.WHITE)


## The beast's eye, open (art px, 21 x 13 around cx, cy). `hot`: the form runs (a cyan iris).
static func _eye(g: KitBuf, cx: int, cy: int, hot: bool, blink: bool) -> void:
	var k := KitArt.ink()
	var mg := KitArt.ramp("magenta")
	var iris: Array = KitArt.ramp("cyan") if hot else mg
	if blink:
		g.rect(cx - 9, cy, 19, 1, Color.WHITE).rect(cx - 7, cy + 1, 15, 1, KitArt.c("grey", 3))
		return
	g.ell(cx, cy, 10.5, 6.5, k).ell(cx, cy, 9.5, 5.5, Color.WHITE)
	g.disc(cx, cy, 4.5, iris[1]).disc(cx, cy, 3.5, iris[3])
	g.rect(cx, cy - 4, 1, 9, k).rect(cx - 1, cy - 2, 3, 5, k)
	g.put(cx - 2, cy - 2, Color.WHITE)


## Transform. s: level, gauge (0..1), full, form (0..1 of the form left; -1: none), secs, leap
## (the leap is ready), elite (evolved: an elite's attack is held).
## PROTOTYPE: an egg in the vat, the gauge's six cells, the SPACE key. 1.0: the egg cracks, claws show,
## + the leap lamp. OVERCLOCKED: the beast's eye open, + the roar lamp.
static func _transform(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("magenta")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	var form := float(s.get("form", -1.0))
	var hot := form >= 0.0
	var full := bool(s.get("full", false))
	var still := bool(s.get("still", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	# The vat: a dark window, the liquid's line, what grows in it.
	KitCard._lcd(g, 3, 3, 33, 38, true)
	g.rect(4, 33, 31, 7, r[1] if not hot else cy[1]).rect(4, 33, 31, 1, r[2] if not hot else cy[2])
	if lv >= 2:
		_eye(g, 19, 19, hot, not still and not hot and int(t * 8.0) % 24 == 0)
	else:
		_egg(g, 19, 20, lv, full or hot)
		if hot:
			g.rect(4, 4, 31, 1, cy[3])
	# The gauge: six cells, filled from the bottom (magenta; white-topped when full; cyan and
	# draining in form).
	var cells := 6
	var v := clampf(form if hot else float(s.get("gauge", 0.0)), 0.0, 1.0)
	var on := ceili(v * cells - 0.001) if v > 0.0 else 0
	g.rect(38, 3, 9, 38, k)
	for i in cells:
		var y := 4 + (cells - 1 - i) * 6
		var c: Color = KitArt.c("ink", 2)
		if i < on:
			c = cy[3] if hot else (gd[3] if full else r[3])
		g.rect(39, y, 7, 5, c)
		if i < on:
			g.rect(39, y, 7, 1, cy[4] if hot else (gd[4] if full else r[4]))
	# The key: lit when the gauge is full (and, evolved, while an elite's attack is held).
	# (SPACE: a wide cap with the space bar's bracket.)
	var key_lit: bool = (full and not hot) or (hot and bool(s.get("elite", false)))
	var face := "gold" if key_lit else "bone"
	g.rect(49, 3, 12, 12, k).rect(50, 4, 10, 9, KitArt.c(face, 4 if key_lit else 3)).rect(50, 4, 10, 1, Color.WHITE)
	g.rect(50, 12, 10, 1, KitArt.c(face, 2)).rect(50, 13, 10, 1, KitArt.c(face, 1))
	g.rect(52, 9, 6, 1, k).put(52, 8, k).put(57, 8, k)
	# The form's seconds.
	g.rect(49, 17, 12, 11, k).rect(50, 18, 10, 9, KitArt.c("ink", 1))
	if hot:
		KitArt.text(g, str(clampi(int(s.get("secs", 0)), 0, 9)), 53, 19, cy[4])
	else:
		g.rect(53, 22, 4, 1, KitArt.c("ink", 3))
	# 1.0: the leap lamp; overclocked: the roar lamp.
	if lv >= 1:
		var ready := bool(s.get("leap", true))
		g.rect(49, 30, 6 if lv >= 2 else 12, 11, k).rect(50, 31, 4 if lv >= 2 else 10, 9, KitArt.c("ink", 1))
		g.grid(LEAP, {"X": (cy[4] if ready else cy[1]) if hot else r[3]}, 50 if lv >= 2 else 53, 32)
		if lv >= 2:
			g.rect(55, 30, 6, 11, k).rect(56, 31, 4, 9, KitArt.c("ink", 1))
			var ph := 0 if still or not hot else int(t * 6.0) % 2
			g.grid(["X.X.", ".X.X", ".X.X", ".X.X", "X.X."], {"X": gd[4] if hot and ph == 0 else gd[2]}, 56, 33)
	else:
		KitCard.screw(g, 50, 32)
		KitCard.screw(g, 57, 37)


# --- Trainer --------------------------------------------------------------------------------

## One cage (art px): a dark screen; empty, a dashed frame and a cross; held, the monster's
## portrait in the team's mint, its HP pips and its level. `m`: {look, hp, max, lv, asleep, big}.
static func _cage(g: KitBuf, x: int, y: int, w: int, h: int, m: Dictionary, t: float, still: bool) -> void:
	var k := KitArt.ink()
	var cy := KitArt.ramp("cyan")
	var mt := KitArt.ramp("mint")
	g.rect(x, y, w, h, k).rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("ink", 1))
	if m.is_empty():
		for i in range(2, w - 2, 2):
			g.put(x + i, y + 2, cy[1]).put(x + i, y + h - 3, cy[1])
		for j in range(2, h - 2, 2):
			g.put(x + 2, y + j, cy[1]).put(x + w - 3, y + j, cy[1])
		var mx := x + w / 2
		var my := y + h / 2
		g.rect(mx - 1, my, 3, 1, cy[2]).rect(mx, my - 1, 1, 3, cy[2])
		return
	var asleep := bool(m.get("asleep", false))
	var look := String(m.get("look", "beetle"))
	var f := 0 if still or asleep else int(t * 4.0) % 2
	var sp := recolour(KitArt.sprite(look, f), "grey" if asleep else "mint")
	# The portrait: the sprite's middle, cut to the cage.
	var pw := mini(w - 2, sp.w)
	var ph := mini(h - 14, sp.h)
	var sx := (sp.w - pw) / 2
	var sy := maxi(0, (sp.h - ph) / 2)
	var ox := x + 1 + (w - 2 - pw) / 2
	var oy := y + 2 + (h - 14 - ph) / 2
	for j in ph:
		for i in pw:
			var c := sp.at(sx + i, sy + j)
			if c.a > 0.0:
				g.put(ox + i, oy + j, c)
	if asleep:
		g.grid(["XXX", "..X", ".X.", "XXX"], {"X": Color.WHITE}, x + w - 6, y + 3)
	elif bool(m.get("big", false)):
		g.grid(STAR, {"X": KitArt.c("gold", 4)}, x + 2, y + 2)
	# The HP pips.
	var mx2 := clampi(int(m.get("max", 3)), 1, 5)
	var hp := clampi(int(m.get("hp", 0)), 0, mx2)
	var pw2 := 2 if w < 24 else 3
	var px0 := x + (w - (mx2 * (pw2 + 1) - 1)) / 2
	for i in mx2:
		g.rect(px0 + i * (pw2 + 1), y + h - 11, pw2, 2, (mt[3] if not asleep else KitArt.c("grey", 2)) if i < hp else KitArt.c("ink", 3))
	# The level.
	var lv := clampi(int(m.get("lv", 1)), 1, 5)
	var col: Color = KitArt.c("gold", 4) if lv >= 5 else (Color.WHITE if not asleep else KitArt.c("grey", 3))
	if w >= 24:
		KitArt.text(g, "LV", x + 3, y + h - 8, cy[3])
		KitArt.text(g, str(lv), x + w - 7, y + h - 8, col)
	else:
		KitArt.text(g, str(lv), x + w / 2 - 2, y + h - 8, col)


## Trainer. s: level, team ([{look, hp, max, lv, asleep, big}]), cap (the team's size), near (a
## capturable enemy is beside the player), full.
## PROTOTYPE: one cage, the E key, the capture lamp. 1.0: two cages. OVERCLOCKED: three, a star on
## a level-5 monster.
static func _trainer(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("cyan")
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var mt := KitArt.ramp("mint")
	var team: Array = s.get("team", [])
	var still := bool(s.get("still", false))
	var near := bool(s.get("near", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	var n := lv + 1
	var x0 := 3
	var total := 58 if lv >= 1 else 43
	var w := (total - (n - 1)) / n
	for i in n:
		var m: Dictionary = team[i] if i < team.size() else {}
		_cage(g, x0 + i * (w + 1), 3, w, 38, m, t, still)
	if lv == 0:
		# The key and the capture lamp: a dashed ring, lit (mint) when an enemy can be captured.
		KitCard.key(g, 50, 3, "E", near)
		var c: Color = mt[4] if near else mt[1]
		var ph := 0 if still or not near else int(t * 6.0) % 2
		for i in 12:
			if (i + ph) % 2 == 0:
				var a := TAU * i / 12.0
				g.put(roundi(54.0 + cos(a) * 5.0), roundi(26.0 + sin(a) * 5.0), c)
		g.rect(53, 25, 3, 3, c)
		KitCard.screw(g, 57, 37)
	elif near:
		# A capturable enemy near: the free cage's frame blinks mint.
		for i in n:
			if i >= team.size():
				var cx := x0 + i * (w + 1)
				g.rect(cx + 1, 4, w - 2, 1, mt[3]).rect(cx + 1, 3 + 38 - 2, w - 2, 1, mt[3])
				break


# --- in the room ----------------------------------------------------------------------------

## A sprite in one ramp's colours, by each pixel's light (the ink and the clear stay): the team's
## mint, a sleeper's grey, ALPHA's beast in cyan.
static func recolour(b: KitBuf, ramp_name: String) -> KitBuf:
	var rp := KitArt.ramp(ramp_name)
	var ink := KitArt.ink()
	return b.mapped(func(c: Color, _x: int, _y: int) -> Color:
		if c.a < 1.0 or c.is_equal_approx(ink):
			return c
		var l := c.get_luminance()
		if l > 0.9:
			return c   # a white stays white (an eye, a visor's glint)
		return rp[4] if l > 0.7 else (rp[3] if l > 0.42 else (rp[2] if l > 0.22 else (rp[1] if l > 0.09 else rp[0]))))


## ALPHA's beast: monster `look` in the beast's cyan, the suit's orange band across it.
static func alpha(look: String, frame: int, flash: bool, flip: bool) -> KitBuf:
	var b := recolour(KitArt.sprite(look, frame, false, flip), "cyan")
	var og := KitArt.ramp("orange")
	var y := b.h / 2 + 1
	for x in b.w:
		if b.filled(x, y) and not b.at(x, y).is_equal_approx(KitArt.ink()):
			b.put(x, y, og[3])
	return b.flashed() if flash else b


## The beast (BEAST_W x BEAST_H, facing right): the player's suit, grown: cyan plating, the white
## helmet and its visor as a head, the orange scarf as a mane, white spikes, bone claws.
## `pose`: 0 idle (two frames `f`), 1 swipe (the front arm up, claws out), 2 slam (crouched).
static func beast(pose: int, f: int, flash := false, flip := false) -> KitBuf:
	var g := KitBuf.new(BEAST_W, BEAST_H)
	var cy := KitArt.ramp("cyan")
	var og := KitArt.ramp("orange")
	var bn := KitArt.ramp("bone")
	var gy := KitArt.ramp("grey")
	var k := KitArt.ink()
	var bob := 1 if pose == 0 and f == 1 else 0
	var low := 2 if pose == 2 else 0
	var by := 14 + bob + low
	# The scarf: a mane behind the neck, its tail back.
	g.rect(3, by - 5, 7, 2, og[3]).rect(1, by - 4, 3, 2, og[2]).rect(3, by - 5, 7, 1, og[4])
	# The legs (four, the far pair darker).
	var spread := 1 if pose == 2 else 0
	for i in 4:
		var lx: int = [7 - spread, 12, 18, 23 + spread][i]
		var far := i % 2 == 1
		var ly := 21 + (1 if far and pose == 0 and f == 1 else 0)
		g.rect(lx, ly - 2, 4, 5 - (ly - 21), cy[0] if far else cy[1])
		g.rect(lx - (0 if i < 2 else -1), 24, 4, 1, bn[3])
	# The body: a plated dome, its belly band.
	g.ell(15, by, 11.5, 7.5, cy[1]).ell(15, by - 1, 10.5, 6.5, cy[2]).ell(13, by - 2, 7.0, 4.0, cy[3])
	g.rect(8, by - 5, 6, 1, cy[4])
	g.rect(6, by + 2, 19, 1, og[3]).rect(8, by + 3, 15, 1, cy[1])
	# The spikes along the back.
	for i in 4:
		var sx := 8 + i * 4
		g.put(sx, by - 8, Color.WHITE).rect(sx - 1, by - 7, 3, 1, Color.WHITE)
	# The rear arm and its claws.
	g.rect(3, by + 1, 4, 4, cy[1])
	for i in 3:
		g.rect(0, by + 1 + i * 2, 3, 1, bn[4])
	# The head: the helmet, its visor, two horns.
	var hx := 22
	var hy := by - 11 + (1 if pose == 2 else 0)
	g.rect(hx, hy, 11, 8, Color.WHITE).rect(hx, hy + 7, 11, 1, gy[3]).rect(hx, hy, 1, 8, gy[3])
	g.rect(hx + 3, hy + 3, 8, 3, k).rect(hx + 4, hy + 4, 2, 1, cy[3]).rect(hx + 7, hy + 4, 2, 1, cy[3])
	g.rect(hx + 3, hy + 8, 8, 1, gy[2])
	for i in 4:
		g.put(hx + 4 + i * 2, hy + 8, k)
	g.put(hx + 2, hy - 1, Color.WHITE).put(hx + 1, hy - 2, Color.WHITE).put(hx + 1, hy - 3, bn[3])
	g.put(hx + 8, hy - 1, Color.WHITE).put(hx + 9, hy - 2, Color.WHITE).put(hx + 9, hy - 3, bn[3])
	# The front arm and its claws: at rest, raised for the swipe, planted for the slam.
	if pose == 1:
		g.rect(26, by - 3, 5, 4, cy[2]).rect(26, by - 3, 5, 1, cy[4]).rect(30, by - 5, 4, 4, cy[1])
		for i in 3:
			g.rect(33, by - 6 + i * 2, 3, 1, bn[4])
	else:
		g.rect(26, by + 1, 4, 4, cy[2]).rect(26, by + 1, 4, 1, cy[4])
		for i in 3:
			g.rect(30, by + 1 + i * 2, 3, 1, bn[4])
	var out := g.outlined(k)
	if flip:
		out = out.flip_x()
	return out.flashed() if flash else out


## The claws' swipe: three nested arcs of `r` art px, frame `f` (0 white and full, then thinning).
## Drawn toward +x; the caller turns it.
static func claw_arc(r: int, f: int) -> KitBuf:
	var b := KitBuf.new(r * 2 + 3, r * 2 + 3)
	var c := r + 1.0
	var span := deg_to_rad(120.0 - f * 14.0)
	var cyn := KitArt.ramp("cyan")
	var col: Color = Color.WHITE if f <= 1 else (cyn[4] if f == 2 else cyn[3])
	for j in 3:
		var rr := float(r) - j * 4.0
		if rr < 4.0:
			break
		var steps := maxi(12, int(rr * span * 1.5))
		for i in steps + 1:
			var a := -span / 2.0 + span * i / steps
			# The stroke is thick in its middle and thin at its ends.
			var th := (3 if f <= 1 else 2) if absf(a) < span * 0.32 else (2 if f <= 2 else 1)
			for q in th:
				b.put(roundi(c + cos(a) * (rr - q)), roundi(c + sin(a) * (rr - q)), col)
	return b


## The form's bar over the beast: `n` of 20 cells, cyan (gold: ALPHA).
static func form_bar(n: int, gold := false) -> KitBuf:
	var g := KitBuf.new(24, 5).rect(0, 0, 24, 5, KitArt.ink())
	g.rect(1, 1, 22, 3, KitArt.c("ink", 3))
	var rp := KitArt.ramp("gold" if gold else "cyan")
	n = clampi(n, 0, 22)
	if n > 0:
		g.rect(1, 1, n, 3, rp[3]).rect(1, 1, n, 1, rp[4])
	return g


## A monster's bar over its head: its HP pips, its level in a small box (gold at 5).
static func monster_bar(hp: int, max_hp: int, lv: int) -> KitBuf:
	max_hp = clampi(max_hp, 1, 6)
	var w := max_hp * 3 + 1 + 7
	var g := KitBuf.new(w, 9)
	var mt := KitArt.ramp("mint")
	g.rect(0, 3, max_hp * 3 + 1, 4, KitArt.ink())
	for i in max_hp:
		g.rect(1 + i * 3, 4, 2, 2, mt[3] if i < hp else KitArt.c("ink", 3))
	g.rect(max_hp * 3 + 1, 0, 7, 9, KitArt.ink())
	KitArt.text(g, str(clampi(lv, 1, 9)), max_hp * 3 + 3, 1, KitArt.c("gold", 4) if lv >= 5 else Color.WHITE)
	return g


## The ring at a monster's feet (dashed, mint), or round an enemy that can be captured (white and
## mint, turning with `f`; `grey`: the team is full).
static func dash_ring(rx: int, ry: int, f: int, grey := false, bright := false) -> KitBuf:
	var b := KitBuf.new(rx * 2 + 3, ry * 2 + 3)
	var mt := KitArt.ramp("mint")
	var steps := maxi(24, int(TAU * maxi(rx, ry) * 1.4))
	var dashes := maxi(6, (rx + ry) / 3)   # each dash as long as its gap
	for i in steps:
		var u := float(i) / steps * dashes + f * 0.25
		if u - floorf(u) >= 0.5:
			continue
		var a := TAU * i / steps
		var c: Color = KitArt.c("grey", 2) if grey else (Color.WHITE if bright and int(floorf(u)) % 2 == 0 else mt[3])
		b.put(roundi(rx + 1 + cos(a) * rx), roundi(ry + 1 + sin(a) * ry), c)
	return b


## A sleeping monster's "z" (two frames).
static func sleep_z(f: int) -> KitBuf:
	var g := KitBuf.new(9, 9)
	g.grid(["XXXX", "..X.", ".X..", "XXXX"], {"X": Color.WHITE}, 0, 4 - f)
	g.grid(["XXX", ".X.", "XXX"], {"X": KitArt.c("grey", 3)}, 5, 1 - f + 1)
	return g


## ALPHA's frenzy over a monster: two orange chevrons, rising with `f`.
static func frenzy_mark(f: int) -> KitBuf:
	var g := KitBuf.new(7, 8)
	var og := KitArt.ramp("orange")
	for i in 2:
		g.grid(["...X...", "..X.X..", ".X...X."], {"X": og[4] if i == 0 else og[3]}, 0, i * 4 + (1 - f))
	return g


## A small sign on ink ("TEAM FULL", "-1 S", "+1.5 S", "LV 3"): the text in a ramp's light.
static func sign(text: String, ramp_name: String) -> KitBuf:
	var tw := KitArt.text_width(text)
	var g := KitBuf.new(tw + 4, 11).rect(0, 0, tw + 4, 11, KitArt.ink())
	KitArt.text(g, text, 2, 2, KitArt.c(ramp_name, 4))
	return g


## The capture key over an enemy.
static func key_e() -> KitBuf:
	var g := KitBuf.new(9, 12)
	KitCard.key(g, 0, 0, "E", true)
	return g


## The lock on a weapon card while the beast form runs.
static func lock() -> KitBuf:
	var g := KitBuf.new(5, 7)
	g.grid(LOCK, {"X": KitArt.c("cyan", 3), "o": KitArt.ink()}, 0, 0)
	return g.outlined(KitArt.ink())
