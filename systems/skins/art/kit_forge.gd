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
	var r := KitArt.ramp("magenta")
	var k := KitArt.ink()
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], k, r[1])
	KitCard._lcd(g, 3, 3, 58, 28)
	var guns: Array = s.get("guns", [])
	var oks: Array = s.get("ok", [])
	var ready := bool(s.get("ready", false))
	for i in 2:
		var y := 5 + i * 12
		var has_gun := i < guns.size() and String(guns[i]) != ""
		var on := has_gun and i < oks.size() and bool(oks[i])
		_slot(g, 5, y, 22, 11, CardGuns.tier(String(guns[i])) if has_gun else 0, on)
		if has_gun:
			_blit_c(g, gun_small(String(guns[i]), not on), 16, y + 5)
		# The wire to the merge point.
		var wc: Color = r[4] if on else KitArt.c("ink", 3)
		g.rect(27, y + 5, 5, 1, wc).rect(32, mini(y + 5, 16), 1, absi(y + 5 - 16) + 1, wc)
	g.rect(32, 16, 4, 1, r[4] if ready else KitArt.c("ink", 3))
	var res := String(s.get("result", ""))
	_slot(g, 36, 7, 23, 19, CardGuns.LEGENDARY, ready)
	if res != "":
		_blit_c(g, gun_small(res, not ready), 47, 16)
	else:
		KitArt.text(g, "?", 45, 11, KitArt.c("ink", 4))
	if ready and int(t * 4.0) % 2 == 0 and not bool(s.get("calm", false)):
		g.rect(37, 8, 21, 1, Color.WHITE)
	# The key and what it waits for.
	var lit := ready and int(t * 3.0) % 2 == 0
	g.blit(KitCard.key_buf("G", lit), 4, 32)
	var need := String(s.get("need", ""))
	KitArt.text(g, "FUSE" if ready else need, 16, 32, Color.WHITE if ready else KitArt.c("ink", 4))
	var fused := int(s.get("fused", 0))
	for i in mini(fused, 3):
		KitTower._led(g, 50 + i * 4, 36, KitArt.ramp("magenta"), true)


static func _evolve(g: KitBuf, s: Dictionary, t: float) -> void:
	var r := KitArt.ramp("lime")
	var k := KitArt.ink()
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, r[0], r[2], k, r[1])
	KitCard._lcd(g, 3, 3, 58, 28)
	var gun := String(s.get("gun", ""))
	var done := bool(s.get("evolved", false))
	if gun != "":
		_blit_c(g, gun_small(gun, done), 15, 12)
		_blit_c(g, gun_small(gun + KitGuns.EVO, not done), 47, 12)
	# The arrow between them.
	var ac: Color = r[4] if done or int(t * 3.0) % 3 == 0 else r[2]
	g.rect(28, 12, 6, 1, ac).put(33, 11, ac).put(33, 13, ac).put(32, 10, ac).put(32, 14, ac)
	# The rank bar to the cap.
	var frac := clampf(float(s.get("frac", 0.0)), 0.0, 1.0)
	if frac >= 1.0 or done:
		# M77b: full, the bar becomes a plate the word sits in (the word used to be drawn across
		# the 3 px bar, so the bar ran through its letters).
		g.rect(6, 20, 52, 9, k).rect(7, 21, 50, 7, KitArt.c("magenta", 1)).rect(7, 21, 50, 1, KitArt.c("magenta", 2))
		KitArt.text(g, "EVO", 32 - KitArt.text_width("EVO") / 2, 21, Color.WHITE)
	else:
		g.rect(6, 23, 52, 5, k).rect(7, 24, 50, 3, KitArt.c("ink", 2))
		g.rect(7, 24, roundi(50 * frac), 3, r[3])
	# Three lamps: the gun, the dash (1.0 and up), a module (overclocked). An unlit one the state
	# has not reached is a plug.
	var lamps: Array = s.get("lamps", [done, false, false])
	var open := int(s.get("open", 1))
	var labels := ["G", "D", "M"]
	for i in 3:
		var x := 6 + i * 18
		if i < open:
			KitTower._led(g, x, 36, r, i < lamps.size() and bool(lamps[i]))
		else:
			g.rect(x - 1, 35, 4, 4, k).rect(x, 36, 2, 2, KitArt.c("ink", 2))
		KitArt.text(g, labels[i], x + 5, 32, KitArt.c("ink", 4) if i >= open else Color.WHITE)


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


## The "EVOLVED" tab an evolved module's widget wears (Evolve overclocked): lime on ink.
## M77b: 11 px tall with the 7 px letters one px clear of the ink edge (at 9 px the word's top
## row was cut off and its strokes ran into the border).
static func evolved_tab() -> KitBuf:
	var t := KitArt.text_buf("EVOLVED", KitArt.ink())
	var g := KitBuf.new(t.w + 4, 11)
	g.rect(0, 0, g.w, 11, KitArt.ink()).rect(1, 1, g.w - 2, 9, KitArt.c("lime", 4))
	g.blit(t, 2, 2)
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
		o["gun"] = "pistol"
		o["frac"] = clampf(u * 1.4, 0.0, 1.0)
		o["evolved"] = u > 0.75
		o["lamps"] = [u > 0.75, false, false]
	return o
