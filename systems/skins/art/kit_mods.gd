class_name KitMods
extends RefCounted
## M73 (PLAN 0.16.4): the art of the second batch of modules, ported from the v13 kit and the
## cabinet mockup (round 3): the icons of Auto-fire, Teleport, Crates, Swarm, Champion, Locked
## room and Timer, their seven widgets (64 x 44, live: each takes its module's state), and what
## they put in a room: the loot crate, the data cache, the champion's crown, the blink ring
## under the player, the room buffs' small icons, the par clock.
## Presentation only: every function takes plain values and returns pixels. No RNG, no rules.

const IDS: Array[String] = ["auto_fire", "champion", "crates", "locked_room", "swarm", "teleport", "timer"]
## Sprites KitArt serves by name (frames in KitArt.FRAMES).
const NAMES: Array[String] = ["cache", "loot_crate", "crown"]
const ICONS := {
	"crates": ["", "", "..wwwwwwwwwwww", "..wXXXXXXXXXXo", "..wXWXooooXWXo", "..wXoWXooXWoXo", "..wXooWXXWooXo", "..wXoooWWoooXo",
		"..wXooWXXWooXo", "..wXoWXooXWoXo", "..wXWXooooXWXo", "..wXXXXXXXXXXo", "..oooooooooooo"],
	"auto_fire": [".......XX", ".....XXXXXX", "....XX.XX.XX", "...XX..XX..XX", "...X........X", "..XX........XX", ".XXXXX.WW.XXXXX",
		".XXXXX.WW.XXXXX", "..XX........XX", "...X........X", "...XX..XX..XX", "....XX.XX.XX", ".....XXXXXX", ".......XX"],
	"swarm": ["", "....X.X", "...XXXXX", "...XWXWX..X.X", "...XXXXX.XXXXX", "....X.X..XWXWX", ".........XXXXX", "..X.X.....X.X",
		".XXXXX", ".XWXWX...X.X", ".XXXXX..XXXXX", "..X.X...XWXWX", "........XXXXX", ".........X.X"],
	"champion": ["", "", "", "..W....WW....W", "..XX..XXXX..XX", "..XXX.XXXX.XXX", "..XXXXXXXXXXXX", "..XXXXXXXXXXXX", "..XWXXWXXWXXWX",
		"..XXXXXXXXXXXX", "..oooooooooooo", "..XXXXXXXXXXXX"],
	"locked_room": ["", ".....XXXXXX", "....XX....XX", "....XX....XX", "....XX....XX", "...wwwwwwwwww", "...XXXXXXXXXX", "...XXXXkkXXXX",
		"...XXXXkkXXXX", "...XXXXXkXXXX", "...XXXXXkXXXX", "...XXXXXXXXXX", "...oooooooooo"],
}
const BUG := ["X.X.X", ".XXX.", "XkXkX", ".XXX.", "X...X"]
const STAR := ["....X....", "...XXX...", "XXXXXXXXX", ".XXXXXXX.", "..XXXXX..", ".XXX.XXX.", ".X.....X."]
const CACHE_ICON := [".......", "GGGGGGG", "gcCCCcg", "GGGwGGG", "gcCwCcg", "gcCCCcg", "ggggggg"]
const CROWN := ["w...w...w", "D..DED..C", "DD.DED.CC", "DEDDEDDCC", "DDrDsDCrC", "CCCCCCCBB"]
const BOOT := ["XXX...", "XwX...", "XXX...", "XXXXX.", "XXXXXX", "oooooo"]
const MAG := [".XXXX.", ".XwwX.", ".XXXX.", ".XwwX.", ".XXXX.", ".oooo."]
const LCD_NIGHT := Color(0.086, 0.043, 0.2)      ## the timer's glass (#160b33)
const LCD_ALARM := Color(0.165, 0.039, 0.086)    ## ...when time runs out (#2a0a16)
const SHADE := Color(0.031, 0.024, 0.094, 0.5)


static func has(id: String) -> bool:
	return id in IDS


# --- icons -------------------------------------------------------------------------------------

## A module's 16 x 16 icon in its tag's ramp `r`.
static func icon(id: String, r: Array) -> KitBuf:
	var b := KitBuf.new(16, 16)
	if ICONS.has(id):
		return b.grid(ICONS[id], {"X": r[3], "x": r[2], "o": r[1], "w": r[4], "W": Color.WHITE, "k": KitArt.ink()}, 0, 1)
	if id == "teleport":
		b.ell(4.5, 10.5, 3.6, 4.6, r[3]).ell(4.5, 10.5, 2.1, 3.1, KitBuf.CLEAR).ell(11.5, 5.5, 3.6, 4.6, r[3]).ell(11.5, 5.5, 2.1, 3.1, KitBuf.CLEAR)
		b.rect(4, 10, 1, 2, Color.WHITE).rect(11, 5, 1, 2, Color.WHITE).put(7, 8, r[4]).put(8, 7, r[4])
		b.put(13, 12, Color.WHITE).put(12, 13, r[4]).put(14, 13, r[4]).put(13, 14, r[4]).put(13, 13, Color.WHITE)
	elif id == "timer":
		b.rect(7, 1, 2, 2, r[3]).rect(6, 1, 4, 1, r[4]).put(12, 3, r[3]).put(13, 4, r[3])
		b.disc(8, 9, 5.6, r[3]).disc(8, 9, 4.3, KitArt.ink()).rect(8, 6, 1, 4, Color.WHITE).rect(8, 9, 3, 1, r[4]).put(8, 9, Color.WHITE)
	return b


# --- widgets -----------------------------------------------------------------------------------

static func widget(g: KitBuf, id: String, s: Dictionary, t: float) -> void:
	match id:
		"auto_fire":
			_auto_fire(g, s, t)
		"teleport":
			_teleport(g, s, t)
		"crates":
			_crates(g, s, t)
		"swarm":
			_swarm(g, s, t)
		"champion":
			_champion(g, s, t)
		"locked_room":
			_locked_room(g, s, t)
		"timer":
			_timer(g, s, t)


## A widget's state `u` (0..1) through its one install sweep.
static func sweep(id: String, s: Dictionary, u: float) -> Dictionary:
	var o := s.duplicate()
	match id:
		"auto_fire":
			o["off"] = false
			o["fire"] = true
		"teleport":
			o["charges"] = mini(3, int(u * 4.0))
			o["side"] = int(u * 4.0) % 2
		"crates":
			o["left"] = mini(3, int(u * 4.0))
			o["ang"] = u * TAU
		"swarm":
			o["n"] = int(u * 20.0)
		"champion":
			o["hp"] = u
			o["stars"] = mini(3, int(u * 4.0))
		"locked_room":
			o["open"] = u >= 0.8   # the bars drop, then lift at the end
			o["cache"] = u > 0.4
		"timer":
			o["ticks"] = int(u * 11.0)
			o["txt"] = "0:%02d" % int(u * 59.0)
			o["on"] = true
	return o


## AUTO-FIRE: a scope that locks, the belt that feeds it, its lever. s: off (no target), fire.
static func _auto_fire(g: KitBuf, s: Dictionary, t: float) -> void:
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	var gy := KitArt.ramp("grey")
	var k := KitArt.ink()
	var on := not bool(s.get("off", false))
	var cx := 18
	var c2 := 18
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, cy[0], cy[2], KitArt.plate_lo(cy), cy[1])
	g.disc_i(cx, c2, 13, k).disc_i(cx, c2, 12, cy[2] if on else cy[1]).disc_i(cx, c2, 11, cy[3] if on else cy[1]).disc_i(cx, c2, 9, k).disc_i(cx, c2, 8, KitArt.c("ink", 0))
	g.rect(cx - 14, c2, 29, 1, k).rect(cx, c2 - 14, 1, 29, k)
	g.rect(cx - 14, c2, 7, 1, cy[4]).rect(cx + 8, c2, 7, 1, cy[4]).rect(cx, c2 - 14, 1, 7, cy[4]).rect(cx, c2 + 8, 1, 7, cy[4])
	var pp := floori(t * 8) % 2 if on else 0
	g.rect(cx - 2, c2 - 2, 5, 5, k).rect(cx - 1, c2 - 1, 3, 3, (Color.WHITE if pp else gd[4]) if on else cy[1])
	if on:
		var rr := 4 + (floori(t * 8) % 3)
		for q: Array in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
			g.rect(cx + int(q[0]) * rr, c2 + int(q[1]) * rr, 1, 1, cy[4])
	# The belt: it runs while the gun fires.
	g.rect(3, 34, 34, 7, k).rect(4, 35, 32, 5, KitArt.c("ink", 1))
	var off := floori(t * 12) % 5 if on and bool(s.get("fire", false)) else 0
	var belt := KitBuf.new(32, 5)
	for i in range(-1, 8):
		belt.rect(i * 5 + off, 1, 3, 3, gd[3]).rect(i * 5 + off, 1, 1, 3, KitArt.c("orange", 3)).rect(2 + i * 5 + off, 1, 1, 1, gd[4])
	g.blit(belt, 4, 35)
	# M91.2: overclocked, a second small gold scope: the holstered gun fires too.
	if int(s.get("level", 1)) >= 2:
		g.disc_i(32, 27, 5, k).disc_i(32, 27, 4, gd[3]).disc_i(32, 27, 3, k).disc_i(32, 27, 2, KitArt.c("ink", 0))
		g.rect(28, 27, 9, 1, gd[4]).rect(32, 23, 1, 9, gd[4]).rect(31, 26, 3, 3, k).put(32, 27, Color.WHITE if pp else gd[4])
	# The lever.
	var bx := 39
	g.rect(bx, 12, 18, 20, k).rect(bx + 1, 13, 16, 18, gy[2]).rect(bx + 1, 13, 16, 1, gy[4]).rect(bx + 1, 30, 16, 1, gy[1]).rect(bx + 6, 16, 6, 12, k)
	var tx := bx + 9
	var ty := 9 if on else 35
	g.line(bx + 8, 22, tx - 1, ty, k).line(bx + 9, 22, tx, ty, gy[4]).line(bx + 10, 22, tx + 1, ty, k)
	g.disc_i(tx, ty, 4, k).disc_i(tx, ty, 3, cy[3] if on else gy[2]).rect(tx - 2, ty - 2, 2, 1, Color.WHITE)
	KitTower._led(g, 59, 5, KitArt.ramp("lime"), on)
	KitTower._led(g, 59, 37, KitArt.ramp("red"), not on)


## TELEPORT: two pads; the figure stands on one, the other crackles. s: charges (0..3: the
## cooldown in thirds), side (the pad it stands on).
static func _teleport(g: KitBuf, s: Dictionary, t: float) -> void:
	var l := KitArt.ramp("lime")
	var k := KitArt.ink()
	var n := int(s.get("charges", 3))
	var side := int(s.get("side", 0)) % 2
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var ph := floori(t * 6) % 7
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, l[0], l[2], KitArt.plate_lo(l), l[1])
	g.rect(3, 3, 58, 28, k).rect(4, 4, 56, 26, KitArt.c("ink", 1)).rect(4, 4, 56, 1, KitArt.c("ink", 0))
	for q in 2:
		var cx := 15 if q == 0 else 48
		var here := q == side
		g.rect(cx - 9, 23, 18, 4, l[1]).rect(cx - 7, 22, 14, 6, l[1]).rect(cx - 7, 23, 14, 3, l[3] if here else l[2]).rect(cx - 5, 24, 10, 1, l[4] if here else l[1])
		if here:
			g.rect(cx - 3, 9, 6, 6, k).rect(cx - 2, 10, 4, 4, Color.WHITE).rect(cx - 4, 15, 8, 8, k).rect(cx - 3, 15, 6, 7, KitArt.c("cyan", 2))
			g.rect(cx - 3, 15, 2, 7, KitArt.c("cyan", 3)).rect(cx - 1, 11, 3, 2, k)
		else:
			for i in 6:
				var h := KitArt.hash3(i, floori(t * 6), q)
				g.rect(cx - 4 + h % 8, 8 + (h >> 4) % 14, 1, 2, l[4] if (h >> 9) % 2 else l[2])
			if lv >= 1:
				# M91: from 1.0 the pad you leave blasts: an orange burst on it.
				var o := KitArt.ramp("orange")
				var big := 0 if bool(s.get("still", false)) else floori(t * 6) % 2
				g.rect(cx - 1, 13, 3, 5, o[3]).rect(cx - 2, 14, 5, 3, o[3]).rect(cx, 14, 1, 3, Color.WHITE).rect(cx - 1, 15, 3, 1, Color.WHITE)
				for d: Array in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
					g.rect(cx + int(d[0]) * (4 + big), 15 + int(d[1]) * (4 + big), 1, 1, o[4])
				g.rect(cx, 9 - big, 1, 2, o[4]).rect(cx, 20 + big, 1, 2, o[4]).rect(cx - 7 - big, 15, 2, 1, o[4]).rect(cx + 6 + big, 15, 2, 1, o[4])
	for i in 7:
		var u := i / 6.0
		var at := i if side == 0 else 6 - i
		g.rect(22 + roundi(u * 19), 12 - roundi(sin(u * PI) * 5), 2, 1, Color.WHITE if at == ph else l[2])
	if lv >= 2:
		# M91: overclocked holds two charges: two batteries (the second fills in thirds while it cools).
		var held := int(s.get("held", 2))
		for i in 2:
			g.rect(4 + i * 20, 33, 18, 8, k).rect(5 + i * 20, 34, 16, 6, KitArt.c("ink", 2)).rect(22 + i * 20, 35, 1, 4, k)
			var w := 16 if i < held else (roundi(16 * clampi(n, 0, 3) / 3.0) if i == held and n < 3 else 0)
			if w > 0:
				g.rect(5 + i * 20, 34, w, 6, l[3]).rect(5 + i * 20, 34, w, 1, l[4]).rect(5 + i * 20, 39, w, 1, l[1])
	else:
		for i in 3:
			var on := i < n
			g.rect(4 + i * 13, 33, 12, 8, k).rect(5 + i * 13, 34, 10, 6, l[3] if on else KitArt.c("ink", 2))
			if on:
				g.rect(5 + i * 13, 34, 10, 1, l[4]).rect(5 + i * 13, 39, 10, 1, l[1])
	KitCard.screw(g, 46, 36)
	KitCard.screw(g, 57, 36)


## CRATES: a crate on its shelf, the finder dial, the crates left in this room. s: left (0..3),
## open (one just broke), ang (toward the nearest crate; absent: none), buff ("" / "feet" / "hands").
static func _crates(g: KitBuf, s: Dictionary, t: float) -> void:
	var gd := KitArt.ramp("gold")
	var b := KitArt.ramp("bone")
	var k := KitArt.ink()
	var n := int(s.get("left", 0))
	var open := bool(s.get("open", false))
	var cx := 7
	var cy := 6 + (0 if open or n <= 0 else (-1 if floori(t * 3) % 6 == 0 else 0))
	KitCard._plate(g, 0, 0, KitCard.WW, KitCard.WH, gd)
	g.rect(3, 3, 37, 38, k).rect(4, 4, 35, 36, KitArt.c("ink", 1)).rect(4, 4, 35, 2, KitArt.c("ink", 0))
	for i in 35:
		for j in 5:
			g.rect(4 + i, 35 + j, 1, 1, gd[2] if ((i + j) >> 2) & 1 else k)
	g.rect(4, 34, 35, 1, gd[4])
	g.tint(cx + 2, cy + 27, 27, 2, SHADE)
	g.rect(cx, cy + 2, 29, 25, k).rect(cx + 1, cy + 3, 27, 23, b[2])
	for i in 4:
		g.rect(cx + 1, cy + 8 + i * 5, 27, 1, b[1])
	g.line(cx + 4, cy + 6, cx + 24, cy + 23, b[0]).line(cx + 5, cy + 6, cx + 25, cy + 23, b[0]).line(cx + 24, cy + 6, cx + 4, cy + 23, b[0]).line(cx + 23, cy + 6, cx + 3, cy + 23, b[0])
	g.rect(cx + 1, cy + 3, 4, 23, b[1]).rect(cx + 24, cy + 3, 4, 23, b[1]).rect(cx + 1, cy + 3, 27, 3, b[3]).rect(cx + 1, cy + 23, 27, 3, b[1])
	for q: Array in [[1, 3], [25, 3], [1, 23], [25, 23]]:
		g.rect(cx + int(q[0]), cy + int(q[1]), 3, 3, KitArt.c("grey", 3)).rect(cx + int(q[0]) + 1, cy + int(q[1]) + 1, 1, 1, k)
	g.rect(cx + 11, cy + 11, 7, 7, k).rect(cx + 12, cy + 12, 5, 5, gd[3]).rect(cx + 12, cy + 12, 5, 1, gd[4]).rect(cx + 14, cy + 14, 1, 2, k)
	if open:
		g.rect(cx - 1, cy - 3, 31, 5, k).rect(cx, cy - 2, 29, 3, b[3])
		g.blit(KitArt.sprite("bit", floori(t * 8) % 4), cx + 11, cy - 9)
	else:
		g.rect(cx - 1, cy, 31, 4, k).rect(cx, cy + 1, 29, 2, b[4])
	if n <= 0 and not open:
		g.tint(4, 6, 35, 28, KitArt.alpha(KitArt.c("ink", 1), 0.6))
	# The finder dial.
	var dx := 51
	var dy := 14
	# M82 (v17): the dial 19 px (x 42..60), 1 px off the bevel.
	g.disc_i(dx, dy, 9, k).disc_i(dx, dy, 8, gd[4]).disc_i(dx, dy, 7, b[4]).disc_i(dx, dy, 6, b[3])
	for i in 8:
		g.rect(roundi(dx + cos(i * PI / 4.0) * 7), roundi(dy + sin(i * PI / 4.0) * 7), 1, 1, k)
	if s.has("ang"):
		var a := float(s["ang"]) + sin(t * 5.0) * 0.12
		g.line(dx, dy, dx + cos(a) * 6, dy + sin(a) * 6, KitArt.c("red", 2)).line(dx, dy, dx - cos(a) * 4, dy - sin(a) * 4, KitArt.c("ink", 2))
	g.rect(dx - 1, dy - 1, 3, 3, k).rect(dx, dy, 1, 1, gd[3])
	# M91.2: the prototype has one crate a room (one pip) and no buff; from 1.0 three pips and the
	# buff's socket (empty until a crate gives one); overclocked the crate blasts (orange rays beside
	# it).
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	for i in (3 if lv >= 1 else 1):
		g.rect(43 + i * 6, 28, 5, 5, k).rect(44 + i * 6, 29, 3, 3, gd[3] if i < n else KitArt.c("ink", 2))
		if i < n:
			g.rect(44 + i * 6, 29, 1, 1, Color.WHITE)
	var buff := String(s.get("buff", ""))
	if lv >= 1 or buff != "":
		g.rect(47, 34, 8, 8, k).rect(48, 35, 6, 6, KitArt.c("ink", 1))
	if buff != "":
		buff_icon(g, buff, 48, 35)
	if lv >= 2:
		var o := KitArt.ramp("orange")
		for j in 3:
			g.rect(4, 13 + j * 6, 2, 1, o[4] if j == 1 else o[3]).rect(37, 13 + j * 6, 2, 1, o[4] if j == 1 else o[3])
	KitCard.screw(g, 42, 37)
	KitCard.screw(g, 58, 37)


## A room buff's 6 x 6 icon: "feet" a boot (faster), "hands" a magazine (quicker reload).
static func buff_icon(g: KitBuf, kind: String, x: int, y: int) -> void:
	var r := KitArt.ramp("lime" if kind == "feet" else "cyan")
	g.grid(BOOT if kind == "feet" else MAG, {"X": r[3], "w": Color.WHITE, "o": r[1]}, x, y)


static func buff_buf(kind: String) -> KitBuf:
	var g := KitBuf.new(6, 6)
	buff_icon(g, kind, 0, 0)
	return g.outlined(KitArt.ink())


## SWARM: the hive screen fills with the room's bugs; the digit is how many came on top.
## s: n (bugs alive, 0..20), extra (0..9).
static func _swarm(g: KitBuf, s: Dictionary, t: float) -> void:
	var m := KitArt.ramp("red")
	var k := KitArt.ink()
	var n := clampi(int(s.get("n", 0)), 0, 20)
	var extra := clampi(int(s.get("extra", 0)), 0, 9)
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, m[0], m[2], KitArt.plate_lo(m), m[1])
	g.rect(3, 3, 40, 38, k).rect(4, 4, 38, 36, KitArt.c("ink", 1)).rect(4, 4, 38, 1, KitArt.c("ink", 0))
	for i in 20:
		var on := i < n
		var bx := 6 + (i % 5) * 7
		var by := 6 + (i / 5) * 8 + (1 if on and (i + floori(t * 4)) % 2 else 0)
		g.grid(BUG, {"X": (Color.WHITE if i == n - 1 else m[3]) if on else KitArt.c("ink", 2), "k": k if on else KitArt.c("ink", 2)}, bx, by)
	g.grid([".X.", "XXX", ".X."], {"X": m[4]}, 46, 12)
	KitCard._lcd(g, 50, 4, 12, 19)
	g.rect(51, 5, 10, 17, m[0])
	KitArt.seg(g, 52, 6, str(extra), m[4], 8, 15, 2)
	for i in 3:
		KitTower._led(g, 48 + i * 5, 28, m, i < (n + 5) / 6)
	# M91.2: what an extra gives, under its counter: from 1.0 bits (they pay double: two bits);
	# overclocked a blast when it dies. An empty socket before.
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	if lv >= 1:
		# M91.3 (owner: the stacked bits looked clipped): two whole bits side by side (they share one
		# outline column), the burst clear of them where the screw was.
		g.blit(KitArt.sprite("bit", 0), 43, 33).blit(KitArt.sprite("bit", 0), 49, 33)
	else:
		g.rect(45, 35, 5, 5, k).rect(46, 36, 3, 3, KitArt.c("ink", 2))
	if lv >= 2:
		var o := KitArt.ramp("orange")
		# M91.4: a plain spark at (57, 36), clear of the screw's spot (x 58.., y 37..: KitCard._margin_fix
		# moves that square down a row, which tore the first burst).
		g.rect(57, 34, 1, 5, o[4]).rect(56, 36, 3, 1, o[4]).put(57, 36, Color.WHITE)
	else:
		KitCard.screw(g, 58, 37)


## CHAMPION: a wanted poster. s: hp (0..1 of the room's champion; 0: none stands), stars (0..3
## bounties paid).
static func _champion(g: KitBuf, s: Dictionary, t: float) -> void:
	var rd := KitArt.ramp("red")
	var gd := KitArt.ramp("gold")
	var b := KitArt.ramp("bone")
	var k := KitArt.ink()
	var hp := clampf(float(s.get("hp", 0.0)), 0.0, 1.0)
	KitCard._plate(g, 0, 0, KitCard.WW, KitCard.WH, rd)
	g.rect(3, 3, 32, 38, k).rect(4, 4, 30, 36, b[3]).rect(4, 4, 30, 1, b[4]).rect(4, 38, 30, 2, b[2])
	g.rect(17, 2, 4, 4, k).rect(18, 2, 2, 3, rd[3])
	g.grid(["X..X..X..X", "X.XXX.XX.X", "XXXXXXXXXX", "XyXXyXXyXX", "XXXXXXXXXX"], {"X": gd[3], "y": rd[3]}, 14, 8)
	KitCard._grid_s(g, KitCard.SKULL, {"W": rd[0] if hp > 0.0 else b[1], "k": b[4]}, 10, 14, 2)
	for i in 5:
		g.rect(7 + i * 5, 32, 3, 1, b[1])
	g.rect(6, 35, 24, 3, k)
	if hp > 0.0:
		g.rect(7, 36, maxi(1, roundi(22 * hp)), 1, rd[2])
	g.rect(38, 3, 23, 38, k).rect(39, 4, 21, 36, rd[0])
	# M91: the right column is what a bounty gives, one more by state: bits; from 1.0 a heart;
	# overclocked three crowns (every enemy is a champion). An unreached slot is an empty socket.
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var paid := int(s.get("stars", 0)) > 0 and not bool(s.get("still", false)) and floori(t * 3) % 4 == 0
	for i in 3:
		g.rect(41, 5 + i * 12, 17, 11, k).rect(42, 6 + i * 12, 15, 9, rd[1] if i <= lv else KitArt.c("ink", 1))
	# M91.1 (owner): bits, not coins (the game's money); the heart symmetrical; the crowns centred
	# (each slot's inside is x 42..56, centre 49).
	# (the sprite carries a 1 px outline: the bodies sit at x 44..48 and 50..54, y 8..12)
	g.blit(KitArt.sprite("bit", 1 if paid else 0), 43, 7).blit(KitArt.sprite("bit", 1 if paid else 0), 49, 7)
	if lv >= 1:
		g.grid([".XX.XX.", "XwXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...o..."], {"X": KitArt.c("red", 3), "w": Color.WHITE, "o": KitArt.c("red", 2)}, 46, 19)
	else:
		g.rect(48, 21, 3, 3, KitArt.c("ink", 2))
	if lv >= 2:
		for j in 3:
			g.grid(["X.X", "X.X", "XXX", "XXX", "ooo"], {"X": gd[3], "o": gd[2]}, 43 + j * 5, 32)
	else:
		g.rect(48, 33, 3, 3, KitArt.c("ink", 2))


## LOCKED ROOM: a barred door with its padlock; open, two chevrons. The lamp is red while the
## room is sealed. s: open, cache (one waits in this room), n (caches opened).
static func _locked_room(g: KitBuf, s: Dictionary, t: float) -> void:
	var b := KitArt.ramp("bone")
	var rd := KitArt.ramp("red")
	var mt := KitArt.ramp("mint")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var open := bool(s.get("open", true))
	var dx := 4
	var dy := 4
	KitCard._plate(g, 0, 0, KitCard.WW, KitCard.WH, b)
	g.rect(dx - 1, dy - 1, 34, 38, k).rect(dx, dy, 32, 36, KitArt.c("floor", 1)).rect(dx, dy, 32, 3, KitArt.c("brick", 2)).rect(dx, dy + 3, 32, 1, KitArt.c("brick", 0))
	g.rect(dx, dy + 33, 32, 3, KitArt.c("floor", 0))
	if not open:
		for i in 5:
			g.rect(dx + 2 + i * 6, dy + 4, 4, 29, k).rect(dx + 3 + i * 6, dy + 4, 2, 29, rd[3] if floori(t * 4) % 4 < 3 else rd[2])
			g.rect(dx + 3 + i * 6, dy + 5 + (floori(t * 9) + i * 5) % 26, 2, 2, Color.WHITE)
		g.rect(dx + 9, dy + 9, 14, 8, k).rect(dx + 11, dy + 10, 10, 7, KitArt.c("grey", 3)).rect(dx + 13, dy + 12, 6, 5, KitArt.c("floor", 1))
		g.rect(dx + 7, dy + 16, 18, 13, k).rect(dx + 8, dy + 17, 16, 11, gd[3]).rect(dx + 8, dy + 17, 16, 1, gd[4]).rect(dx + 8, dy + 26, 16, 2, gd[1]).rect(dx + 15, dy + 20, 2, 5, k)
	else:
		for i in 5:
			g.rect(dx + 3 + i * 6, dy + 4, 2, 3, rd[1])
		# M82 (v17): on the door's centre line: x 13..26 (9 | 14 | 9 in the door's x 4..35) and the
		# pair y 15..32 (4 | 18 | 4 in the clear wall under the bar stubs).
		KitProps.chevron(g, dx + 15, dy + 13, 0, mt[4], 2)
		KitProps.chevron(g, dx + 15, dy + 23, 0, mt[2], 2)
	# M82: the right column x 40..60 (3 px after the door, on the content edge): the lamp y 3..17,
	# the cache and the counter y 23..32, screws on row 38 under the boxes' edges.
	g.disc_i(50, 10, 7, k).disc_i(50, 10, 6, mt[2] if open else rd[2]).disc_i(50, 9, 4, mt[3] if open else rd[3]).rect(47, 6, 2, 2, Color.WHITE)
	# The prize: the cache (lit while one waits here; a 6 x 6 chest, 1 | 6 | 1 in its box) and how
	# many were opened.
	# M91: the cache's tray is what it holds, one more by state: bits; from 1.0 a heart; overclocked
	# a gun. An unreached slot is an empty socket. While a cache waits in the room the tray's top
	# edge blinks (the chest and the opened counter went: less to read).
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	g.rect(40, 22, 21, 11, k).rect(41, 23, 19, 9, KitArt.c("ink", 1))
	# M91.1 (owner): a bit, not a coin; three 5 x 5 cells 1 px apart and 1 px off the tray's edge
	# (x 42..46, 48..52, 54..58, y 25..29).
	g.blit(KitArt.sprite("bit", 0), 41, 24)   # the sprite carries a 1 px outline
	if lv >= 1:
		g.grid([".X.X.", "XwXXX", "XXXXX", ".XXX.", "..o.."], {"X": rd[3], "w": Color.WHITE, "o": rd[2]}, 48, 25)
	else:
		g.rect(49, 26, 3, 3, KitArt.c("ink", 2))
	if lv >= 2:
		g.grid(["XXXXw", "XXXXX", "Xo.o.", "Xo...", "Xo..."], {"X": KitArt.c("grey", 4), "o": KitArt.c("grey", 2), "w": Color.WHITE}, 54, 25)
	else:
		g.rect(55, 26, 3, 3, KitArt.c("ink", 2))
	if bool(s.get("cache", false)) and not bool(s.get("still", false)) and floori(t * 4) % 2 == 0:
		g.rect(41, 23, 19, 1, gd[4])
	KitCard.screw(g, 40, 38)
	KitCard.screw(g, 58, 38)


## M82: the chest redrawn 6 x 6 so it centres in the Locked room's cache box.
const CACHE6 := ["GGGGGG", "gcCCcg", "GGwwGG", "gcwwcg", "gcCCcg", "gggggg"]
static func cache_icon6(g: KitBuf, x: int, y: int) -> void:
	g.grid(CACHE6, {"G": KitArt.c("gold", 3), "g": KitArt.c("gold", 2), "c": KitArt.c("cyan", 2), "C": KitArt.c("cyan", 3), "w": Color.WHITE}, x, y)


static func cache_icon(g: KitBuf, x: int, y: int) -> void:
	g.grid(CACHE_ICON, {"G": KitArt.c("gold", 3), "g": KitArt.c("gold", 2), "c": KitArt.c("cyan", 2), "C": KitArt.c("cyan", 3), "w": Color.WHITE}, x, y)


## TIMER: an alarm clock. s: txt ("m:ss" left), low (the last seconds: red, the bells ring),
## ticks (0..11 of the par left), on (a clock runs), won (the par was beaten: gold, steady).
static func _timer(g: KitBuf, s: Dictionary, t: float) -> void:
	var b := KitArt.ramp("bone")
	var v := KitArt.ramp("red")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var on := bool(s.get("on", false))
	var low := bool(s.get("low", false)) and on
	var won := bool(s.get("won", false))
	var txt := String(s.get("txt", "0:00"))
	var col: Color = KitArt.c("red", 4) if low else gd[4]
	if not on and not won:
		col = KitArt.c("ink", 3)
	var ring := low and floori(t * 8) % 2 == 1
	for q in 2:
		var bx := (13 if q == 0 else 50) + ((1 if q else -1) if ring else 0)
		g.disc_i(bx, 5, 5, k).disc_i(bx, 5, 4, gd[2]).disc_i(bx, 4, 3, gd[3]).rect(bx - 2, 2, 2, 1, gd[4])
	g.rect(28, 1, 8, 6, k).rect(29, 2, 6, 4, KitArt.c("red", 2)).rect(29, 2, 6, 1, KitArt.c("red", 4))
	var body := KitBuf.new(KitCard.WW, KitCard.WH - 7)
	KitCard._plate(body, 0, 0, KitCard.WW, KitCard.WH - 7, b)
	g.blit(body, 0, 7)
	g.rect(3, 10, 58, 23, k).rect(4, 11, 56, 21, LCD_ALARM if low else LCD_NIGHT).rect(4, 11, 56, 1, k)
	KitArt.seg(g, 9, 14, txt.substr(0, 1), col, 11, 15, 3)
	if low or won or not on or floori(t * 2) % 2 == 0:
		g.rect(23, 17, 3, 3, col).rect(23, 24, 3, 3, col)
	KitArt.seg(g, 29, 14, txt.substr(2, 1), col, 11, 15, 3)
	KitArt.seg(g, 43, 14, txt.substr(3, 1), col, 11, 15, 3)
	# M91.2: from 1.0 the streak ladder along the screen's bottom edge (four dashes: consecutive pars
	# multiply the pay); overclocked the first half of the par's ticks are gold (a clear there
	# pays double).
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	if lv >= 1:
		var streak := clampi(int(s.get("streak", 0)), 0, 4)
		for i in 4:
			g.rect(40 + i * 5, 30, 4, 2, KitArt.c("mint", 3) if i < streak else KitArt.c("ink", 3))   # under the seconds, not beside them (it read as a colon)
	var tk := int(s.get("ticks", 0))
	for i in 11:
		var lit := i < tk
		g.rect(4 + i * 5, 35, 4, 5, k).rect(5 + i * 5, 36, 2, 3, (gd[3] if won else v[2]) if lit else b[1])
		if lv >= 2 and i >= 6:
			# M91.3 (owner: the gold frames read as one block): the frames stay ink; the bonus half's
			# ticks are gold inside (lit) or dim gold (spent).
			g.rect(5 + i * 5, 36, 2, 3, gd[3] if lit else gd[1])
		if lit:
			g.rect(5 + i * 5, 36, 2, 1, gd[4] if won else v[4])
	g.rect(59, 36, 2, 2, KitArt.c("grey", 1))
	if bool(s.get("stamp", false)):
		# M74f: a par beaten: a mint PAR stamp across the screen (the module blinks it).
		g.rect(10, 15, 44, 15, k).rect(11, 16, 42, 13, KitArt.c("mint", 3)).rect(11, 16, 42, 1, KitArt.c("mint", 4))
		KitArt.text(g, "PAR", 21, 18, Color.WHITE, false, null, KitArt.c("mint", 1))


# --- in the room -------------------------------------------------------------------------------

static func draw(name: String, f: int) -> KitBuf:
	match name:
		"cache":
			return cache(f)
		"loot_crate":
			return loot_crate(f)
	var b := KitBuf.new(9, 6)
	var gd := KitArt.ramp("gold")
	return b.grid(CROWN, {"w": Color.WHITE, "D": gd[3], "E": gd[4], "C": gd[2], "B": gd[1], "r": KitArt.c("red", 3), "s": KitArt.c("cyan", 3)}, 0, 0)


## The data cache (20 x 19): 0 closed, 1 open (the lid thrown back, the data glowing inside).
static func cache(f: int) -> KitBuf:
	var b := KitBuf.new(20, 19)
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	var c := KitArt.ramp("cyan")
	var k := KitArt.ink()
	if f == 0:
		b.rect(1, 5, 18, 6, c[2]).rect(2, 4, 16, 1, c[3]).rect(1, 5, 18, 1, c[4]).rect(1, 6, 1, 5, c[3]).rect(18, 6, 1, 5, c[1])
		b.rect(0, 11, 20, 1, k)
		b.rect(1, 12, 18, 6, c[1]).rect(1, 12, 1, 6, c[2]).rect(1, 17, 18, 1, c[0]).rect(1, 12, 18, 1, c[2])
		for x: int in [3, 14]:
			b.rect(x, 4, 3, 14, gd[2]).rect(x, 4, 1, 14, gd[4]).rect(x + 2, 5, 1, 13, gd[1]).rect(x, 11, 3, 1, k)
		b.rect(8, 9, 4, 6, gd[3]).rect(8, 9, 4, 1, gd[4]).rect(8, 14, 4, 1, gd[1]).rect(9, 11, 2, 2, m[3]).put(9, 11, Color.WHITE)
	else:
		b.rect(2, 0, 16, 4, c[0]).rect(1, 1, 18, 3, c[0]).rect(2, 0, 16, 1, c[3]).rect(1, 1, 1, 3, c[2]).rect(18, 1, 1, 3, c[1])
		b.rect(3, 1, 3, 3, gd[1]).rect(14, 1, 3, 3, gd[1]).rect(3, 0, 3, 1, gd[3]).rect(14, 0, 3, 1, gd[3])
		b.rect(1, 4, 18, 8, k).rect(2, 5, 16, 7, m[1]).rect(3, 7, 14, 5, m[2]).rect(5, 9, 10, 3, m[3]).rect(7, 10, 6, 2, m[4])
		b.rect(1, 12, 18, 6, c[1]).rect(1, 12, 18, 1, c[3]).rect(1, 12, 1, 6, c[2]).rect(1, 17, 18, 1, c[0])
		for x: int in [3, 14]:
			b.rect(x, 12, 3, 6, gd[2]).rect(x, 12, 1, 6, gd[4]).rect(x + 2, 13, 1, 5, gd[1])
		b.rect(8, 13, 4, 3, gd[3]).rect(9, 14, 2, 1, k)
		b.rect(6, 5, 2, 2, m[4]).put(6, 5, Color.WHITE).rect(12, 6, 2, 2, m[4]).put(10, 4, Color.WHITE).put(15, 8, m[4]).put(4, 8, m[4])
	return b


## A loot crate (15 x 14): the widget's wooden crate, small. Frame 1: hit (its lid jumps).
static func loot_crate(f: int) -> KitBuf:
	var g := KitBuf.new(15, 14)
	var b := KitArt.ramp("bone")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(0, 3, 15, 11, b[2])
	g.rect(0, 6, 15, 1, b[1]).rect(0, 10, 15, 1, b[1])
	g.line(3, 5, 11, 12, b[0]).line(11, 5, 3, 12, b[0])
	g.rect(0, 3, 2, 11, b[1]).rect(13, 3, 2, 11, b[1]).rect(0, 3, 15, 1, b[3]).rect(0, 12, 15, 2, b[1])
	for q: Array in [[0, 4], [13, 4], [0, 12], [13, 12]]:
		g.rect(int(q[0]), int(q[1]), 2, 1, KitArt.c("grey", 3))
	g.rect(5, 6, 5, 5, k).rect(6, 7, 3, 3, gd[3]).rect(6, 7, 3, 1, gd[4]).put(7, 8, k)
	var ly := 0 if f == 1 else 1
	g.rect(0, ly, 15, 2, b[4]).rect(0, ly + 1, 15, 1, b[3])
	if f == 0:
		g.rect(0, 0, 15, 1, KitBuf.CLEAR)
	else:
		g.rect(0, 2, 15, 1, k)
	return g


## The blink ring under the player (the dash ring's place, in MOVE's lime): v 0..1 swept while
## the teleport cools, full with a walking sparkle when ready.
static func blink_ring(v: float, k: int) -> KitBuf:
	var g := KitBuf.new(KitProps.RING_W, KitProps.RING_H)
	var px := KitProps.RING_W / 2
	var py := KitProps.RING_H / 2
	var n := 44
	var l := KitArt.ramp("lime")
	for i in n:
		var f := (i + 0.5) / n
		var a := PI - f * TAU
		var x := roundi(px + cos(a) * 11) - 1
		var y := roundi(py - 1 + sin(a) * 5)
		g.tint(x, y + 1, 2, 1, KitArt.alpha(KitArt.ink(), 0.7))
		var col := KitArt.c("ink", 3)
		if f < v:
			col = l[2]
			if v >= 1.0:
				col = Color.WHITE if i == (k * 3) % n or i == (k * 3 + 1) % n else l[3]
		g.rect(x, y, 2, 1, col)
	return g


## A blast ring's frame (0..3) of radius r art px in a ramp: where a teleport left.
static func ring_burst(r: int, f: int, ramp_name: String) -> KitBuf:
	var b := KitBuf.new(r * 2 + 2, r * 2 + 2)
	var c := r + 1.0
	var rr: float = r * [0.45, 0.7, 0.9, 1.0][clampi(f, 0, 3)]
	var l := KitArt.ramp(ramp_name)
	match f:
		0:
			b.disc(c, c, rr, l[4]).disc(c, c, rr - 1, Color.WHITE).disc(c, c, rr - 3, KitBuf.CLEAR)
		1:
			b.disc(c, c, rr, l[2]).disc(c, c, rr - 1, l[4]).disc(c, c, rr - 3, KitBuf.CLEAR)
		2:
			b.disc(c, c, rr, l[2]).disc(c, c, rr - 2, l[3]).disc(c, c, rr - 4, KitBuf.CLEAR)
		_:
			b.disc(c, c, rr, l[1]).disc(c, c, rr - 2, KitBuf.CLEAR)
			for j in b.h:
				for i in b.w:
					if (i + j) % 2 == 0:
						b.put(i, j, KitBuf.CLEAR)
	return b


## The par clock in the room (a small clock and its seconds), in a state's colour: "run",
## "low", "won", "lost".
const PAR_H := 11   ## the par tag's height (M116.2: CardGame centres it on the status bar)


static func par_tag(txt: String, state: String) -> KitBuf:
	var w := 9 + KitArt.text_width(txt) + 3
	var g := KitBuf.new(w, PAR_H)
	var k := KitArt.ink()
	var col: Color = KitArt.c("gold", 4)
	match state:
		"low":
			col = KitArt.c("red", 4)
		"won":
			col = KitArt.c("mint", 4)
		"lost":
			col = KitArt.c("grey", 2)
	g.rect(1, 0, w - 2, 11, k).rect(0, 1, w, 9, k)
	g.rect(1, 1, w - 2, 9, KitArt.c("ink", 1))
	g.disc(4.5, 5.5, 3.2, col).disc(4.5, 5.5, 2.0, k).rect(4, 4, 1, 2, col).rect(4, 5, 2, 1, col)
	KitArt.text(g, txt, 9, 2, col)
	return g


## M74e (owner playtest): the boss's upgrade core, an overclock core lying on the floor (16 x 16,
## outlined by the caller): a dark carrier with gold pins on its four sides and a pin-1 dot, a
## heat-sink comb on its top, the die in its middle with a hot cyan heart. `f` (0..3) pulses the
## heart: 0 cyan, 1 bright, 2 white-hot, 3 bright.
## M113.6: `grey`: a spent core (nothing it can raise): grey pins and a dark die, its heart out.
static func core_item(f: int, grey := false) -> KitBuf:
	var g := KitBuf.new(16, 16)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var gd := gy if grey else KitArt.ramp("gold")
	var cy := [gy[0], gy[1], gy[1], gy[2], gy[2]] if grey else KitArt.ramp("cyan")
	if grey:
		f = 0
	# The pins: four a side.
	for i in 4:
		var p := 4 + i * 2
		g.rect(p, 0, 1, 2, gd[3]).rect(p, 14, 1, 2, gd[2]).rect(0, p, 2, 1, gd[3]).rect(14, p, 2, 1, gd[2])
	# The carrier.
	g.rect(2, 2, 12, 12, k).rect(3, 3, 10, 10, gy[1]).rect(3, 3, 10, 1, gy[3]).rect(3, 3, 1, 10, gy[2]).rect(3, 12, 10, 1, gy[0])
	# The heat-sink comb on its top edge.
	for i in 4:
		g.rect(5 + i * 2, 3, 1, 2, gy[4])
	g.put(4, 11, gd[4])
	# The die and its heart.
	var heart: Color = [cy[3], cy[4], Color.WHITE, cy[4]][posmod(f, 4)]
	g.rect(5, 6, 6, 6, k).rect(6, 7, 4, 4, cy[1]).rect(6, 7, 4, 1, cy[2])
	g.rect(7, 8, 2, 2, heart)
	if posmod(f, 4) == 2:
		g.put(6, 8, cy[3]).put(9, 9, cy[3])
	return g


## M113.6: the plate under a core on the floor: its cap, "V1.0" (bone on ink), or for a spent
## core what it pays instead ("+75", gold). The small font, a 1 px ink border.
static func core_tag(label: String, paid: bool) -> KitBuf:
	var w := KitArt.text_width(label) + 4
	var g := KitBuf.new(w, 11)
	g.rect(0, 0, w, 11, KitArt.ink())
	var col: Color = KitArt.c("gold", 4) if paid else KitArt.c("bone", 4)
	KitArt.text(g, label, 2, 1, col)
	return g


## M113.6: the lock beside a 1.0+ chip's pips while a core lies in the stage (a core cannot raise
## it): a 5x6 padlock, grey on an ink outline.
static func lock_pip() -> KitBuf:
	var gy := KitArt.ramp("grey")
	var g := KitBuf.new(5, 6)
	g.rect(1, 0, 3, 1, gy[3]).put(1, 1, gy[3]).put(3, 1, gy[3])
	g.rect(0, 2, 5, 4, gy[3]).rect(0, 5, 5, 1, gy[2]).put(2, 3, KitArt.ink()).put(2, 4, KitArt.ink())
	return g.outlined(KitArt.ink())


## M74e: the "LVL UP" a level pops over the player's head: the small font in gold-white with an
## ink outline (so it reads on any floor).
## M74f: the MAX beat (a gun reached rank 6 and its new mechanic): white-gold letters on a gold
## plate.
static func lvl_max_text() -> KitBuf:
	var s := "MAX"
	var w := KitArt.text_width(s) + 8
	var g := KitBuf.new(w, 15)
	g.rect(0, 0, w, 15, KitArt.c("gold", 2)).rect(1, 1, w - 2, 1, KitArt.c("gold", 4)).rect(1, 13, w - 2, 1, KitArt.c("orange", 1))
	KitArt.text(g, s, 4, 3, Color.WHITE, false, null, KitArt.c("orange", 1))
	return g.outlined(KitArt.ink())


static func lvl_up_text() -> KitBuf:
	var s := "LVL UP"
	var g := KitBuf.new(KitArt.text_width(s) + 4, 13)
	KitArt.text(g, s, 2, 2, KitArt.c("gold", 4), false, null, KitArt.c("orange", 1))
	return g.outlined(KitArt.ink())
