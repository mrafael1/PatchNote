class_name KitForge
extends RefCounted
## M77 (PLAN 0.16.14): the art of the two FORGE modules of the weapons milestone: Fusion and
## Evolve. Their icons, their 1.0 widgets (icons over text) and their install sweeps; the small
## side view of a gun the widgets show. Presentation only: plain values in, pixels out. No RNG,
## no rules.

const IDS: Array[String] = ["evolve", "fusion"]
## Two guns (rings) whose lines meet in one bright gem.
const FUSION := ["", "...XX......XX...", "..XooX....XooX..", "..XooX....XooX..", "...XX......XX...", "....X......X....",
	".....X....X.....", "......X..X......", ".......XX.......", "......XwwX......", ".....XwWWwX.....", ".....XwWWwX.....",
	"......XwwX......", ".......XX......."]
## An arrow rising out of a base, two sparks beside it.
const EVOLVE := ["", ".......W.......", "......XWX......", ".....XXwXX.....", "....XXXwXXX....", "...XXXXwXXXX...", "......XwX......",
	"......XwX......", "..o...XwX...o..", ".ooo..XwX..ooo.", "..o...XwX...o..", "......XXX......", ".....XXXXX.....",
	"....XXXXXXX...."]


static func has(id: String) -> bool:
	return id in IDS


## The module's 16 x 16 icon in its tag's ramp `r`.
static func icon(id: String, r: Array) -> KitBuf:
	var rows: Array = FUSION if id == "fusion" else EVOLVE
	return KitBuf.new(16, 16).grid(rows, {"X": r[3], "x": r[2], "o": r[1], "w": r[4], "W": Color.WHITE, "k": KitArt.ink()}, 0, 1)


## Gun `id`'s small side view ("@evo": evolved), outlined: the held drawing, not turned.
static func gun_small(id: String, dim := false) -> KitBuf:
	var kind := KitGuns.kind_of(id)
	var rows: Array = (KitGuns.HELD[kind.trim_suffix(KitGuns.EVO)] as Dictionary)["rows"]
	return KitBuf.new(String(rows[0]).length(), rows.size()).grid(rows, KitGuns.map(kind, dim)).outlined(KitArt.ink())


## A small rarity tile (a gun's slot on a widget): its rarity's ramp, lit when `on`.
static func _slot(g: KitBuf, x: int, y: int, w: int, h: int, tier: int, on: bool) -> void:
	var r := KitArt.ramp(CardGuns.RAMPS[clampi(tier, 0, 3)])
	g.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, r[2] if on else KitArt.c("ink", 2))
	g.rect(x + 1, y + 1, w - 2, 1, r[4] if on else KitArt.c("ink", 3))


static func _blit_c(g: KitBuf, b: KitBuf, cx: int, cy: int) -> void:
	g.blit(b, cx - b.w / 2, cy - b.h / 2)


## The 1.0 widget. Fusion: the two held guns (each lit when it qualifies) wired into the gun they
## would fuse into (dim until both qualify), the G key cap; Evolve: the gun in hand turning into
## its evolved self, its rank bar to the cap, three lamps (the gun, the dash, a module).
static func widget(g: KitBuf, id: String, s: Dictionary, t: float) -> void:
	if id == "fusion":
		_fusion(g, s, t)
	else:
		_evolve(g, s, t)


static func _fusion(g: KitBuf, s: Dictionary, t: float) -> void:
	# M82 (v17 HUD polish): the key off the frame (it sat on the bottom border). LCD 25 rows with no
	# shade row; the two slots share an ink row (y 5..25), the result slot y 6..24; key 9 x 12 at
	# (3, 29): 1 px under the LCD and over the bevel; label 2 px after it; lamps 1 px apart.
	var r := KitArt.ramp("magenta")
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	KitCard._lcd(g, 3, 3, 58, 25, true)
	var guns: Array = s.get("guns", [])
	var oks: Array = s.get("ok", [])
	var ready := bool(s.get("ready", false))
	for i in 2:
		var y := 5 + i * 10
		var has_gun := i < guns.size() and String(guns[i]) != ""
		var on := has_gun and i < oks.size() and bool(oks[i])
		_slot(g, 5, y, 22, 11, CardGuns.tier(String(guns[i])) if has_gun else 0, on)
		if has_gun:
			_blit_c(g, gun_small(String(guns[i]), not on), 16, y + 5)
		# The wire to the merge point (y 15).
		var wc: Color = r[4] if on else KitArt.c("ink", 3)
		g.rect(27, y + 5, 5, 1, wc).rect(32, mini(y + 5, 15), 1, 6, wc)
	g.rect(33, 15, 3, 1, r[4] if ready else KitArt.c("ink", 3))
	var res := String(s.get("result", ""))
	_slot(g, 36, 6, 23, 19, CardGuns.LEGENDARY, ready)
	if res != "":
		_blit_c(g, gun_small(res, not ready), 47, 15)
	else:
		KitArt.text(g, "?", 45, 10, KitArt.c("ink", 4))
	if ready and int(t * 4.0) % 2 == 0 and not bool(s.get("calm", false)):
		g.rect(37, 7, 21, 1, Color.WHITE)
	# The key and what it waits for.
	var lit := ready and int(t * 3.0) % 2 == 0
	g.blit(KitCard.key_buf("G", lit), 3, 29)
	var need := String(s.get("need", ""))
	KitArt.text(g, "FUSE" if ready else need, 14, 31, Color.WHITE if ready else r[3])
	var fused := int(s.get("fused", 0))
	for i in 3:
		if i < fused or ready:
			KitTower._led(g, 48 + i * 5, 34, r, i < fused)


## M82 (v17): the bottom row reads D G M (the dash, the gun, a module). Three equal 20 x 12 cells
## sharing their ink columns (x 3..22 / 22..41 / 41..60, y 29..40): a cell the state has not
## reached is a sunken well (empty socket, engraved letter); a reached one is raised: dark with its
## lamp off while it waits, lit with a white letter once evolved.
const EVO_LABELS: Array[String] = ["D", "G", "M"]


## M90 (owner 2026-12-07: the prototype showed a gun, so players waited for their gun to evolve):
## the screen shows what THIS state evolves, plain on the left, evolved on the right, an arrow
## between: the prototype the DASH (the player's dash frame; evolved: lit, speed lines behind it),
## 1.0 the GUN in hand (its evolved drawing), overclocked the MODULE right below (its icon on a chip
## tile; evolved: lit, the lime corner fold; "?" while no overclocked chip sits there). The right
## side is dim until that evolution is live (lamps[level]). The EVO plate and its bar are gone.
## s: level (the module's state), gun, evolved (the gun in hand is), lamps, reach, mod / mod_tag
## (the module it evolves now, "" none).
static func _evolve(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("lime")
	var k := KitArt.ink()
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], KitArt.plate_lo(r), r[1])
	KitCard._lcd(g, 3, 3, 58, 25, true)
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var gun := String(s.get("gun", ""))
	var lamps: Array = s.get("lamps", [false, bool(s.get("evolved", false)), false])
	var done := lv < lamps.size() and bool(lamps[lv])
	var still := bool(s.get("still", false))
	match lv:
		0:
			var run := KitArt.sprite("player", 6)
			if run != null:
				_blit_c(g, _dim(run), 15, 15)
				_blit_c(g, run if done else _dim(run), 48, 15)
			if done:
				var sh := 0 if still else floori(t * 8.0) % 3
				for i in 3:
					g.rect(35 - (sh + i) % 3, 10 + i * 5, 3, 1, r[4])
		1:
			if gun != "":
				_blit_c(g, gun_small(gun, true), 15, 15)
				_blit_c(g, gun_small(gun + KitGuns.EVO, not done), 48, 15)
		_:
			var mod := String(s.get("mod", ""))
			var tag := String(s.get("mod_tag", ""))
			_evo_tile(g, 4, 6, mod, tag, false, r)
			_evo_tile(g, 36, 6, mod, tag, done, r)
	# The arrow between them.
	var ac: Color = r[4] if done or still or int(t * 3.0) % 3 == 0 else r[2]
	g.rect(27, 15, 6, 1, ac).put(32, 14, ac).put(32, 16, ac).put(31, 13, ac).put(31, 17, ac)
	var reach: Array = s.get("reach", [false, false, false])   # none given (an offer, the breadboard's mask): all locked
	for i in 3:
		g.rect(3 + i * 19, 29, 20, 12, k)
	for i in 3:
		var st := "locked"
		if i < reach.size() and bool(reach[i]):
			st = "done" if i < lamps.size() and bool(lamps[i]) else "open"
		_evo_cell(g, 3 + i * 19, 29, EVO_LABELS[i], st, r)


## M90: `b` faded toward the screen (the "before" side, or an evolution not live yet).
static func _dim(b: KitBuf) -> KitBuf:
	var d := KitArt.c("ink", 1)
	return b.mapped(func(c: Color, _x: int, _y: int) -> Color: return c.lerp(d, 0.6))


## M90: a small module (22 x 19 at x, y) in the colour of `mod` ("" a "?" on its screen); `evo` lit
## with the lime corner fold and a white top edge, else dim.
static func _evo_tile(g: KitBuf, x: int, y: int, mod: String, tag: String, evo: bool, r: Array) -> void:
	# M90.1 (owner: the icon tile "doesn't look like a module"): a small widget, 22 x 15 with its
	# copper teeth above and below: the module's colour on the case, a screen with a readout, two
	# lamps, a bar. Dim before; lit, white-edged and folded once evolved.
	var k := KitArt.ink()
	var m: Array = KitStates.ramp(mod, tag) if mod != "" else KitArt.ramp("lime")
	var cu := KitArt.ramp("orange")
	var b := KitBuf.new(22, 19)
	for i in 3:
		b.rect(3 + i * 7, 0, 3, 2, cu[2]).rect(3 + i * 7, 17, 3, 2, cu[2])
	b.rect(0, 2, 22, 15, k).rect(1, 3, 20, 13, m[2]).rect(1, 15, 20, 1, m[1])
	b.rect(3, 5, 11, 7, k)
	if mod != "":
		b.rect(4, 9, 2, 2, m[4]).rect(7, 8, 2, 3, m[4]).rect(10, 6, 2, 5, m[4])
	else:
		KitArt.text(b, "?", 8 - KitArt.text_width("?") / 2, 6, Color.WHITE)
	b.rect(16, 5, 3, 3, k).put(17, 6, m[4]).rect(16, 9, 3, 3, k).put(17, 10, m[3])
	b.rect(3, 13, 16, 1, k)
	if evo:
		b.rect(1, 3, 20, 1, Color.WHITE)
		for j in 5:
			b.rect(16 + j, 3 + j, 5 - j, 1, r[4])
		b.put(19, 4, Color.WHITE)
		b.rect(3, 13, 16, 1, r[4])
	g.blit(b if evo else _dim(b), x, y)


## One D / G / M cell's face (x+1..x+18, y+1..y+10): a 3 x 3 lamp, 2 px, the 5 x 7 letter.
static func _evo_cell(g: KitBuf, x: int, y: int, ch: String, st: String, r: Array) -> void:
	var lx := x + 5
	var ly := y + 4
	var gx := x + 10
	var gy := y + 2
	var ink := KitArt.ramp("ink")
	match st:
		"locked":
			g.rect(x + 1, y + 1, 18, 10, ink[1]).rect(x + 1, y + 1, 18, 1, ink[0]).rect(x + 1, y + 1, 1, 10, ink[0])
			g.rect(x + 2, y + 10, 17, 1, ink[2]).rect(x + 18, y + 2, 1, 9, ink[2])
			g.rect(lx, ly, 3, 3, ink[2]).put(lx + 1, ly + 1, ink[0])
			KitArt.text(g, ch, gx, gy, ink[4])
		"open":
			g.rect(x + 1, y + 1, 18, 10, r[0]).rect(x + 1, y + 1, 18, 1, r[1]).rect(x + 1, y + 10, 18, 1, ink[0])
			g.rect(lx, ly, 3, 3, r[1]).put(lx + 1, ly + 1, ink[0])
			KitArt.text(g, ch, gx, gy + 1, ink[0])
			KitArt.text(g, ch, gx, gy, r[3])
		_:
			g.rect(x + 1, y + 1, 18, 10, r[1]).rect(x + 1, y + 1, 18, 1, r[2]).rect(x + 1, y + 10, 18, 1, r[0])
			g.rect(lx, ly, 3, 3, r[3]).put(lx, ly, r[4]).put(lx + 1, ly + 1, Color.WHITE)
			KitArt.text(g, ch, gx, gy + 1, r[0])
			KitArt.text(g, ch, gx, gy, Color.WHITE)


## The FUSE prompt on the tower (26 x 20): a magenta plate (a prism edge when `lit`) holding the
## result's small drawing, the key cap in its corner.
static func fuse_prompt(result: String, cap: String, lit: bool) -> KitBuf:
	var g := KitBuf.new(26, 20)
	var m := KitArt.ramp("magenta")
	var k := KitArt.ink()
	g.rect(0, 0, 26, 17, k).rect(1, 1, 24, 15, m[1]).rect(1, 1, 24, 1, Color.WHITE if lit else m[4])
	g.rect(1, 15, 24, 1, KitArt.c("cyan", 4) if lit else m[2])
	if result != "":
		var gun := gun_small(result)
		g.blit(gun, 13 - gun.w / 2, 8 - gun.h / 2)
	g.blit(KitCard.key_buf(cap, lit), 0, 9)
	return g


## M77d review: Teleport's decoy: the player's frame as an opaque lime hologram (its shades
## stepped onto the lime ramp, every other row one step darker as scanlines) with a white rim,
## so it reads as a copy of the player and not as an ally's lime ring.
static func decoy() -> KitBuf:
	var src := KitArt.sprite("player", 0)
	if src == null:
		return KitBuf.new(1, 1)
	var lime := KitArt.ramp("lime")
	var holo := src.mapped(func(c: Color, _x: int, y: int) -> Color:
		var i := clampi(1 + int(c.get_luminance() * 4.0) - (y % 2), 0, 4)
		return lime[i])
	return holo.outlined(Color.WHITE)


## An evolved module's sign (M77d review): its icon on a small ink plate with a lime rim, so the
## sign says which module's extra fired (two can be evolved at once).
static func evo_badge(id: String, tag: String) -> KitBuf:
	var g := KitBuf.new(20, 20)
	g.rect(1, 0, 18, 20, KitArt.ink()).rect(0, 1, 20, 18, KitArt.ink())
	g.rect(1, 1, 18, 18, KitArt.c("lime", 4)).rect(2, 2, 16, 16, KitArt.ink())
	g.blit(KitCard.icon(id, tag), 2, 2)
	return g


## M77d review: the stamp on an evolved gun's card (held or holstered): a lime corner fold, 9 px,
## its diagonal edge in ink, a white glint, for the window's top-right corner (a word tag hid the
## gun's drawing on a 44 px card).
static func evo_pip() -> KitBuf:
	var n := 9
	var lime := KitArt.ramp("lime")
	var g := KitBuf.new(n, n)
	for y in n:
		for x in n:
			if x == y:
				g.put(x, y, KitArt.ink())
			elif x > y:
				g.put(x, y, lime[4] if x - y > 2 else lime[2])
	g.put(n - 2, 1, Color.WHITE).put(n - 3, 1, lime[4]).put(n - 2, 2, lime[4])
	return g


## The widget's state `u` (0..1) through its one install sweep.
static func sweep(id: String, s: Dictionary, u: float) -> Dictionary:
	var o := s.duplicate()
	if id == "fusion":
		o["guns"] = ["pistol", "laser"]
		o["ok"] = [u > 0.3, u > 0.6]
		o["ready"] = u > 0.6
		o["result"] = "bit_gun"
	else:
		# M82 review: the sweep follows the state's own reach (the Evolve swap): a prototype lights
		# only D (it boosts the dash); the gun's bar, G and the EVO plate from 1.0. No reach given
		# (an offer, a test): the prototype's.
		var reach: Array = s.get("reach", [true, false, false])
		var gun_on := reach.size() > 1 and bool(reach[1])
		o["gun"] = String(s.get("gun", "")) if String(s.get("gun", "")) != "" else "pistol"
		o["frac"] = clampf(u * 1.4, 0.0, 1.0) if gun_on else 0.0
		o["evolved"] = gun_on and u > 0.75
		o["lamps"] = [u > 0.75, gun_on and u > 0.75, reach.size() > 2 and bool(reach[2]) and u > 0.75]   # M90: the module too
		o["reach"] = reach.duplicate()
	return o
