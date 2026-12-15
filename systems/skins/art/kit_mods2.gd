class_name KitMods2
extends RefCounted
## M75 (PLAN 0.16.4): the art of the third batch of modules: the icons and the 64 x 44 widgets
## of Quick-draw, Grapple, Flask, Mutation, Bank and Shop (live: each takes its module's state),
## and what they put in the run: the holstered gun's charge ring on its weapon card, the hook's
## chain and claw, the stun stars, the Flask's shield ring, the room rules' icons, door badge,
## banner and frost, the Bank's memory-bank chip (M82: was a piggy), its crypto rounds, the shop's kiosks and its map icon.
## Presentation only: every function takes plain values and returns pixels. No RNG, no rules.

const IDS: Array[String] = ["bank", "flask", "grapple", "mutation", "quick_draw", "shop"]
const ICONS := {
	# M75b (owner: "logos need polish"): a pistol out of the holster, speed lines behind it.
	"quick_draw": ["", "", ".....wWWWWWWWWW.", ".ww..XXXXXXXXXX.", ".....XXXXXXXXXX.", "..www.XXXXooooo.", "......XXXX.o.o..",
		".ww..XXXX..oo...", ".....XXXX.......", "....XXXX........", "....XXXX........", "....oooo........"],
	# M75b: a grappling hook (two barbed flukes) on its chain.
	"grapple": [".......Wx.......", ".......Xx.......", "......XWWX......", ".....XX..XX.....", "......XXXX......", ".......WX.......",
		".......WX.......", "..W....WX....W..", ".XWX...WX...XWX.", ".XXX...WX...XXX.", "..XXX..WX..XXX..", "...XXXXXXXXXX...",
		".....oXXXXo....."],
	"flask": ["", "......XXXX", "......XwwX", ".......XX", "......XWWX", ".....XooooX", "....XooooooX", "...XxxxxxxxxX", "...XxWxxxxxxX",
		"...XxWxxxxxxX", "...XxxxxxxxxX", "....XxxxxxxX", ".....XXXXXX"],
	# Polish (owner 2026-12-15: "not centred"): 10 wide (cols 3..12), mirrored on the window's centre;
	# it was 9 wide on col 7 (half a px left).
	"mutation": ["", "...X........X", "...XX......XX", "....XWWWWWWX", ".....X....X", "......XWWX", ".......XX", "......XWWX", ".....X....X",
		"....XWWWWWWX", "...XX......XX", "...X........X"],
	# M75b: a market stall, centred: a striped awning, two posts, goods on the counter.
	"shop": ["", "..oooooooooooo..", ".WWXXWWXXWWXXWW.", ".WWXXWWXXWWXXWW.", ".wwxxwwxxwwxxww.", "..oooooooooooo..",
		"..x....WW....x..", "..x...WwwW...x..", "..x....WW....x..", ".wwwwwwwwwwwwww.", ".XXXXXXXXXXXXXX.", ".oooooooooooooo."],
}
## The room rules' 9 x 9 icons (X their colour, W white) and their colours.
const RULE_ICONS := {
	"rush": ["X...X....", "XX..XX...", ".XX..XX..", "..XX..XX.", "...XX..XX", "..XX..XX.", ".XX..XX..", "XX..XX...", "X...X...."],
	"mitosis": ["", "..XX.XX..", ".XWXXXWX.", "XWXXXWXXX", "XXXXXXXXX", "XXXX.XXXX", ".XXX.XXX.", "..X...X..", ""],
	"bounce": ["........X", "XX.....XX", "XWX...X.X", ".XX..X..X", "....X...X", "...X....X", "..X.....X", ".X......X", "........X"],
	"ice": ["....X....", ".X..X..X.", "..X.X.X..", "...XXX...", "XXXXWXXXX", "...XXX...", "..X.X.X..", ".X..X..X.", "....X...."],
	"giants": ["X.......X", ".X.XXX.X.", "..XXXXX..", ".XWkXkWX.", "XXXXXXXXX", ".XXXXXXX.", "XX.XXX.XX", "X..X.X..X", "........."],
	"big_shots": ["...XXX...", "..XWWXX..", ".XWWXXXX.", ".XWXXXXX.", ".XXXXXXX.", ".XXXXXXX.", "..XXXXX..", "...XXX...", "........."],
	"burst": ["X...X...X", ".X..X..X.", "...XXX...", "..XWWXX..", "XXXWXXXXX", "..XXXXX..", "...XXX...", ".X..X..X.", "X...X...X"],
}
const RULE_COLOUR := {"rush": "orange", "mitosis": "lime", "bounce": "cyan", "ice": "cyan", "giants": "red", "big_shots": "gold", "burst": "mint"}
## The six rules of every state, then the 1.0 bonus rule (owner, M75 review).
const RULES: Array[String] = ["big_shots", "bounce", "giants", "ice", "mitosis", "rush", "burst"]
const STARS := ["..X......X......X..", ".XWX....XWX....XWX.", "..X......X......X.."]


static func has(id: String) -> bool:
	return id in IDS


# --- icons -------------------------------------------------------------------------------------

## A module's 16 x 16 icon in its tag's ramp `r`.
static func icon(id: String, r: Array) -> KitBuf:
	var b := KitBuf.new(16, 16)
	if id == "bank":
		return _bank_icon(b)
	if ICONS.has(id):
		b.grid(ICONS[id], {"X": r[3], "x": r[2], "o": r[1], "w": r[4], "W": Color.WHITE, "k": KitArt.ink()}, 0, 1)
	return b


## M82 (v17 batch 2): the Bank's icon, the memory-bank chip (its own colours in every state: grey
## ceramic, 5 tin pins a side, the quartz window with a glowing bit, the label), y 1..13.
static func _bank_icon(b: KitBuf) -> KitBuf:
	var gy := KitArt.ramp("grey")
	var m := KitArt.ramp("mint")
	var k := KitArt.ink()
	for i in 5:
		var ly := 3 + 2 * i
		b.rect(1, ly, 2, 1, gy[4]).rect(13, ly, 2, 1, gy[3])
	b.rect(3, 1, 10, 13, k).rect(4, 2, 8, 11, gy[3]).rect(4, 2, 8, 1, gy[4]).rect(4, 2, 1, 11, gy[4]).rect(4, 12, 8, 1, gy[2]).rect(11, 3, 1, 10, gy[2])
	b.put(7, 2, k).put(8, 2, k)
	b.rect(5, 4, 6, 6, k).put(5, 4, gy[3]).put(10, 4, gy[3]).put(5, 9, gy[3]).put(10, 9, gy[3])
	b.grid(["qMMq", "MWMd", "MMMd", "qddq"], {"M": m[3], "W": Color.WHITE, "d": m[2], "q": m[1]}, 6, 5)
	return b.rect(6, 11, 4, 1, gy[1])


## A room rule's 9 x 9 icon at (x, y).
static func rule_icon(g: KitBuf, rule: String, x: int, y: int, s := 1) -> void:
	var r := KitArt.ramp(String(RULE_COLOUR.get(rule, "magenta")))
	var rows: Array = RULE_ICONS.get(rule, ["", "..XXXXX..", ".XX...XX.", "......XX.", "....XX...", "....X....", "", "....X...."])
	KitCard._grid_s(g, rows, {"X": r[3], "W": Color.WHITE, "k": KitArt.ink()}, x, y, s)


# --- widgets -----------------------------------------------------------------------------------

static func widget(g: KitBuf, id: String, s: Dictionary, t: float) -> void:
	match id:
		"quick_draw":
			_quick_draw(g, s, t)
		"grapple":
			_grapple(g, s, t)
		"flask":
			_flask(g, s, t)
		"mutation":
			_mutation(g, s, t)
		"bank":
			_bank(g, s, t)
		"shop":
			_shop(g, s, t)


## A widget's state `u` (0..1) through its one install sweep.
static func sweep(id: String, s: Dictionary, u: float) -> Dictionary:
	var o := s.duplicate()
	match id:
		"quick_draw":
			o["on"] = u > 0.15       # M90: a switch, then the boost drains
			o["boost"] = clampf(1.0 - (u - 0.15) / 0.85, 0.0, 1.0)
		"grapple":
			o["ready"] = u
			o["out"] = u > 0.3 and u < 0.7
		"flask":
			o["charges"] = 2 if u > 0.5 else 1
			o["max"] = 2
			o["kills"] = u
		"mutation":
			o["rule"] = RULES[mini(RULES.size() - 1, int(u * RULES.size()))]
			o["on"] = true
			o["burst"] = true
		"bank":
			o["balance"] = int(u * 30.0)      # M84: up to just past the Investor tier (25)
			o["tier"] = 1 if u > 0.83 else 0
		"shop":
			o["open"] = u > 0.3
			o["bought"] = int(u * 3.0)
	return o


## QUICK-DRAW (M90: a switch boosts the damage for a few seconds; one layout a state, each shows
## its own numbers). The dial: a ring of cells round the multiplier, one cell a half second (4 cells
## at the prototype's 2 s, 8 from 1.0's 4 s; M103), all lit as a switch starts the boost and going out
## clockwise as it drains; the multiplier in its middle ("x2"; overclocked "x3" on a gold core).
## The right column: the swap sign (two guns trading places: what starts it) in a small window, the
## seconds ("2S" / "4S") and the boost bar, one notch a second. s: boost (1..0 left), on, mult,
## secs, level (the module's state).
const SWAP := ["...X.....", "..XX.....", ".XXXXXXXX", "..XX.....", "...X.X...", ".....XX..", "XXXXXXXX.", ".....XX..", ".....X..."]


static func _quick_draw(g: KitBuf, s: Dictionary, t: float) -> void:
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var secs := int(s.get("secs", 2 if lv <= 0 else 4))
	var mult := int(s.get("mult", 3 if lv >= 2 else 2))
	var on := bool(s.get("on", false))
	var boost := clampf(float(s.get("boost", 0.0)), 0.0, 1.0) if on else 0.0
	var hot := mult >= 3
	var pulse := on and not bool(s.get("still", false)) and floori(t * 6.0) % 2 == 0
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, cy[0], cy[2], KitArt.plate_lo(cy), cy[1])
	var cx := 19
	var c2 := 21
	g.disc_i(cx, c2, 16, k).disc_i(cx, c2, 15, cy[1]).disc_i(cx, c2, 9, k).disc_i(cx, c2, 8, gd[1] if hot else KitArt.c("ink", 1))
	var n := clampi(secs * 2, 2, 16)
	var lit := ceili(boost * n - 0.001)
	var live: Color = gd[4] if hot else cy[4]
	for i in n:
		var a := -PI / 2.0 + TAU * i / float(n)
		var p := Vector2i(roundi(cx + cos(a) * 12.0), roundi(c2 + sin(a) * 12.0))
		var col: Color = (Color.WHITE if pulse and i == lit - 1 else live) if i < lit else KitArt.c("ink", 2)
		if n <= 8:
			g.rect(p.x - 2, p.y - 2, 5, 5, k).rect(p.x - 1, p.y - 1, 3, 3, col)
		else:
			g.rect(p.x - 1, p.y - 1, 3, 3, k).rect(p.x - 1, p.y - 1, 2, 2, col)
	var m := "x%d" % mult
	var mc: Color = (Color.WHITE if on else gd[4]) if hot else (Color.WHITE if on else cy[3])
	KitArt.text(g, m, cx - KitArt.text_width(m) / 2, c2 - 3, mc)
	# The swap sign, the seconds and the boost bar.
	KitCard._lcd(g, 39, 4, 21, 13)
	g.grid(SWAP, {"X": live if on else cy[2]}, 45, 6)
	var st := "%dS" % secs
	KitArt.text(g, st, 50 - KitArt.text_width(st) / 2, 19, gd[4] if hot else cy[4])
	g.rect(39, 27, 21, 6, k).rect(40, 28, 19, 4, KitArt.c("ink", 1))
	var rw := roundi(19.0 * boost)
	if rw > 0:
		g.rect(40, 28, rw, 4, gd[3] if hot else cy[3]).rect(40, 28, rw, 1, Color.WHITE)
	for i in range(1, secs):
		g.rect(40 + roundi(19.0 * i / float(secs)), 30, 1, 2, k)
	KitCard.screw(g, 41, 37)
	KitCard.screw(g, 56, 37)


## GRAPPLE: the winch (its drum and rope), the hook out on the rope or home on its rest, the
## cooldown bar, the chain lamp (overclocked). s: ready (0..1), out (the hook flies), caught,
## chain.
static func _grapple(g: KitBuf, s: Dictionary, t: float) -> void:
	var l := KitArt.ramp("lime")
	var gy := KitArt.ramp("grey")
	var k := KitArt.ink()
	var ready := clampf(float(s.get("ready", 1.0)), 0.0, 1.0)
	var out := bool(s.get("out", false))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, l[0], l[2], KitArt.plate_lo(l), l[1])
	g.rect(3, 3, 58, 28, k).rect(4, 4, 56, 26, KitArt.c("ink", 1)).rect(4, 4, 56, 1, KitArt.c("ink", 0))
	# The drum.
	g.disc_i(14, 17, 9, k).disc_i(14, 17, 8, gy[2]).disc_i(14, 17, 6, l[1])
	var turn := floori(t * (10.0 if out else 1.0)) % 4
	for i in 4:
		var a := TAU * (i + turn * 0.25) / 4.0
		g.rect(14 + roundi(cos(a) * 4.0), 17 + roundi(sin(a) * 4.0), 1, 1, l[4])
	g.disc_i(14, 17, 2, k).put(14, 17, gy[4])
	# The rope and the hook: out (far right, swinging) or home.
	var hx := 50 if out else 30
	var hy := 17 + (roundi(sin(t * 14.0) * 2.0) if out else 0)
	g.line(22, 17, hx - 3, hy, gy[3])
	if out:
		for i in range(25, hx - 4, 4):
			g.put(i, 17 + roundi(float(i - 22) / float(hx - 25) * float(hy - 17)), gy[4])
	g.grid(["..LL...", "...LL..", "kkkkLLL", "WLLLLLL", "kkkkLLL", "...LL..", "..LL..."], {"L": l[3], "k": l[1], "W": gy[4]}, hx - 3, hy - 3)
	# M91.2: what the state adds, on the target: from 1.0 stun stars over it; overclocked a second
	# target the hook jumps to (a gold dashed link). Idle, the targets are ghosts.
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var caught := bool(s.get("caught", false))
	var gd := KitArt.ramp("gold")
	var bx := hx + 4 if out else 46
	var by := hy - 2 if out else 15
	if caught:
		g.grid(KitMods.BUG, {"X": KitArt.c("red", 3), "k": k}, bx, by)
	elif lv >= 1 and not out:
		g.grid(KitMods.BUG, {"X": KitArt.c("ink", 3), "k": KitArt.c("ink", 1)}, bx, by)
	if lv >= 1 and (caught or not out):
		var sc: Color = gd[4] if caught else gd[2]
		g.grid([".X.", "XXX", ".X."], {"X": sc}, bx - 2, by - 5).grid([".X.", "XXX", ".X."], {"X": sc}, bx + 3, by - 6)
	if lv >= 2 and (caught or not out):
		var x2 := bx - 9 if out else bx + 7
		for i in 3:
			g.put(bx + 2 + (x2 - bx) * (i + 1) / 4, by + 5 + i, gd[4] if caught else gd[2])
		g.grid(KitMods.BUG, {"X": KitArt.c("red", 3) if caught else KitArt.c("ink", 3), "k": k if caught else KitArt.c("ink", 1)}, x2, by + 8)
	# The cooldown bar and its lamps.
	var w := roundi(40.0 * ready)
	g.rect(3, 34, 44, 7, k).rect(4, 35, 42, 5, KitArt.c("ink", 1))
	if w > 0:
		g.rect(5, 36, w, 3, l[3] if ready < 1.0 else l[4]).rect(5, 36, w, 1, Color.WHITE if ready >= 1.0 else l[4])
	KitTower._led(g, 51, 36, l, ready >= 1.0)
	KitTower._led(g, 57, 36, KitArt.ramp("gold"), bool(s.get("chain", false)))


## FLASK: the potions on their shelf (full ones glow, the next one fills with the kills), the C
## key cap, the shield bar (overclocked). s: charges, max, kills (0..1 toward the next), no (a
## refused drink: the shelf shakes, a red cross), shield (0..1 left).
static func _flask(g: KitBuf, s: Dictionary, t: float) -> void:
	var v := KitArt.ramp("violet")
	var rd := KitArt.ramp("red")
	var k := KitArt.ink()
	var n := int(s.get("charges", 1))
	var mx := maxi(1, int(s.get("max", 1)))
	var no := bool(s.get("no", false))
	var shake := (1 if floori(t * 30.0) % 2 == 0 else -1) if no else 0
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, v[0], v[2], KitArt.plate_lo(v), v[1])
	g.rect(3, 3, 43, 31, k).rect(4, 4, 41, 29, KitArt.c("ink", 1)).rect(4, 4, 41, 1, KitArt.c("ink", 0))
	g.rect(4, 29, 41, 4, v[1]).rect(4, 29, 41, 1, v[3])
	for i in 2:
		var x := 9 + i * 19 + shake
		var on := i < mx
		var full := i < n
		var fill := 1.0 if full else (clampf(float(s.get("kills", 0.0)), 0.0, 1.0) if i == n and on else 0.0)
		_potion(g, x, 6, full, fill, on, t)
	if no:
		g.line(12, 10, 37, 27, rd[3]).line(13, 10, 38, 27, rd[3]).line(37, 10, 12, 27, rd[3]).line(38, 10, 13, 27, rd[3])
	KitCard.key(g, 50, 4, KitCard.mod_key("flask", "SPACE"), n > 0 and not no)
	# The shield bar (overclocked: the time left of a drink's shield).
	var sw := roundi(41.0 * clampf(float(s.get("shield", 0.0)), 0.0, 1.0))
	g.rect(3, 36, 43, 5, k).rect(4, 37, 41, 3, KitArt.c("ink", 1))
	if sw > 0:
		g.rect(4, 37, sw, 3, v[3]).rect(4, 37, sw, 1, Color.WHITE)
	KitTower._led(g, 50, 21, v, n > 0)
	KitTower._led(g, 56, 21, rd, n <= 0)
	# M91.2: overclocked, a shield beside its bar (a drink blocks hits); an empty socket before.
	if int(s.get("level", 1)) >= 2:
		var lit := sw > 0
		var gd := KitArt.ramp("gold")
		g.grid(["XXXXXXX", "XwXXXXo", "XwXXXXo", "XXXXXXo", ".XXXXo.", "..XXo..", "...o..."], {"X": gd[4] if lit else gd[2], "w": Color.WHITE if lit else gd[3], "o": gd[3] if lit else gd[1]}, 48, 34)
	else:
		g.rect(49, 35, 5, 5, KitArt.c("ink", 1)).rect(50, 36, 3, 3, KitArt.c("ink", 2))
	KitCard.screw(g, 57, 36)


## One potion (12 x 22) at (x, y): `fill` of it in violet (a full one bubbles), an empty glass
## when 0, a dark outline when the state has no such charge (`on` false).
static func _potion(g: KitBuf, x: int, y: int, full: bool, fill: float, on: bool, t: float) -> void:
	var v := KitArt.ramp("violet")
	var k := KitArt.ink()
	var glass := KitArt.c("ink", 3) if on else KitArt.c("ink", 2)
	g.rect(x + 3, y, 6, 3, k).rect(x + 4, y + 1, 4, 1, KitArt.c("bone", 2) if on else glass)
	g.rect(x + 4, y + 3, 4, 4, k).rect(x + 5, y + 3, 2, 4, glass)
	g.disc_i(x + 6, y + 14, 7, k).disc_i(x + 6, y + 14, 6, KitArt.c("ink", 1))
	if not on:
		return
	var top := y + 8 + roundi((1.0 - fill) * 12.0)
	for yy in range(maxi(top, y + 8), y + 21):
		for xx in range(x, x + 13):
			if Vector2(xx - (x + 6), yy - (y + 14)).length() <= 5.6:
				g.put(xx, yy, v[3] if full else v[2])
	if full:
		g.rect(x + 2, y + 11, 1, 4, Color.WHITE)
		var b := floori(t * 4.0) % 3
		g.put(x + 5 + b, y + 17 - b * 2, v[4]).put(x + 8 - b, y + 15 - b, v[4])
	g.rect(x + 1, y + 9, 1, 1, KitArt.c("ink", 4))


## MUTATION: the room rule's icon big in a glass, a double helix beside it, a lamp per rule.
## s: rule ("" none: a "?"), on, burst (1.0 and up: the bonus rule's lamp is in the pool).
static func _mutation(g: KitBuf, s: Dictionary, t: float) -> void:
	var m := KitArt.ramp("magenta")
	var k := KitArt.ink()
	var rule := String(s.get("rule", ""))
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, m[0], m[2], KitArt.plate_lo(m), m[1])
	# The helix.
	g.rect(3, 3, 14, 38, k).rect(4, 4, 12, 36, KitArt.c("ink", 1))
	var ph := t * (6.0 if rule != "" else 1.5)
	for y in range(5, 39):
		var a := ph + y * 0.38
		var x1 := 10 + roundi(sin(a) * 4.0)
		var x2 := 10 - roundi(sin(a) * 4.0)
		# M91.3 (owner): overclocked the helix itself changes: gold and white strands (it drops cores).
		var oc := int(s.get("level", 1)) >= 2
		var s1: Array = KitArt.ramp("gold") if oc else m
		var s2a: Color = Color.WHITE if oc else KitArt.c("lime", 3)
		var s2b: Color = KitArt.c("bone", 2) if oc else KitArt.c("lime", 2)
		g.put(x1, y, s1[4] if cos(a) > 0.0 else s1[2]).put(x2, y, s2a if cos(a) <= 0.0 else s2b)
		if y % 4 == 0 and absi(x1 - x2) > 1:
			g.rect(mini(x1, x2) + 1, y, absi(x1 - x2) - 1, 1, KitArt.c("ink", 3))
	# The glass with the rule.
	g.rect(20, 3, 41, 27, k).rect(21, 4, 39, 25, KitArt.c("ink", 1)).rect(21, 4, 39, 1, KitArt.c("ink", 0))
	if rule != "":
		rule_icon(g, rule, 27, 8, 2)
		var sweep := floori(t * 3.0) % 12
		if sweep < 2:
			g.tint(21, 4 + sweep * 12, 39, 1, KitArt.alpha(Color.WHITE, 0.4))
	else:
		KitArt.text(g, "?", 38, 12, m[3])
	# A lamp per rule (the one on lit); the bonus rule's lamp is dark until 1.0 puts it in.
	for i in RULES.size():
		var r := KitArt.ramp(String(RULE_COLOUR[RULES[i]]))
		if RULES[i] == "burst" and not bool(s.get("burst", false)):
			g.rect(20 + i * 6, 34, 4, 4, KitArt.ink()).rect(21 + i * 6, 35, 2, 2, KitArt.c("ink", 2))
			continue
		KitTower._led(g, 21 + i * 6, 35, r, RULES[i] == rule)


## BANK. M82 (v17 batch 2): the piggy became the memory-bank chip (a ceramic EPROM, the "vault ROM":
## a quartz window where the saved bits glow), escalating with the state: a bare DIP-10 with tin pins
## and one bit (prototype), a DIP-14 with the "01" bits mark and a label (1.0), gold pins and a glowing
## die with the hex mark (overclocked). The chip bay x 3..24, y 3..30; the balance LCD x 28..60, y
## 3..18 (closed-corner seg digits, a "1" kerned to its stroke, centred; no ghost segments); the tier
## strip x 28..60, y 22..30; the bar x 3..60, y 34..40: the way to the next tier (full at the last);
## in debt the digits, the die and the bar turn red.
## M90 (owner 2026-12-07): the tiers only make the chip shoot faster and harder, so the strip is four
## rising bars (a signal meter: lit up to the tier reached, no padlock: every tier at every state),
## and each state shows what it adds in the chip bay: a reach ruler over the chip (a short double
## arrow at the prototype, the bay's width from 1.0: it reaches further) and, overclocked, gold
## chevrons under it (faster, harder). s: balance, debt, limit, tier, next, shoot (the chip just
## shot: its die flashes), level (the module's state).
const BITS01 := ["###..#", "#.#.##", "#.#..#", "#.#..#", "###..#"]
const HEX65 := [".####.", "#....#", "#.##.#", "#....#", ".####."]


static func _bank(g: KitBuf, s: Dictionary, _t: float) -> void:
	var mn := KitArt.ramp("mint")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var bal := int(s.get("balance", 0))
	var debt := int(s.get("debt", 0))
	var in_debt := debt > 0
	var tier := int(s.get("tier", 0))
	var nxt := int(s.get("next", 25))   # M84: the Investor tier's bits
	var mood := "debt" if in_debt else ("lit" if bool(s.get("shoot", false)) else "")
	KitCard._plate_c(g, 0, 0, KitCard.WW, KitCard.WH, mn[0], mn[2], KitArt.plate_lo(mn), mn[1])
	# The chip bay (both chips 16 wide: 2 | 16 | 2 in it).
	KitCard._box(g, 3, 3, 22, 28, KitArt.DEEP, KitArt.c("ink", 0))
	if lv <= 0:
		eprom(g, 6, 11, false, false, mood)
	else:
		eprom(g, 6, 9, true, lv >= 2, mood)
	# M90: the reach ruler (row 6) and, overclocked, the chevrons (rows 27..29).
	var rc: Color = KitArt.c("gold", 4) if lv >= 2 else (mn[4] if lv == 1 else mn[2])
	var rx0 := 11 if lv <= 0 else 5
	var rx1 := 16 if lv <= 0 else 22
	g.rect(rx0, 6, rx1 - rx0 + 1, 1, rc)
	g.put(rx0 + 1, 5, rc).put(rx0 + 1, 7, rc).put(rx1 - 1, 5, rc).put(rx1 - 1, 7, rc)
	if lv >= 2:
		for i in 3:
			g.grid(["X.", ".X", "X."], {"X": KitArt.c("gold", 4 if i == 2 else 3)}, 9 + 4 * i, 27)
	# The balance.
	KitCard._box(g, 28, 3, 33, 16, KitArt.c("ink", 1), KitArt.c("ink", 0))
	var txt := ("-%d" % mini(debt, 999)) if in_debt else str(mini(bal, 9999))
	var on: Color = KitArt.c("red", 3) if in_debt else mn[3]
	var dw := 0
	for i in txt.length():
		dw += (2 if txt[i] == "1" else 6) + (1 if i > 0 else 0)
	var dx := 29 + (31 - dw) / 2
	for i in txt.length():
		if txt[i] == "1":
			KitCard.seg_c(g, "1", dx - 4, 6, 6, 11, 2, on)
			dx += 3
		else:
			KitCard.seg_c(g, txt[i], dx, 6, 6, 11, 2, on)
			dx += 7
	# The tiers.
	g.rect(28, 22, 33, 9, k)
	for i in 4:
		var fx := 29 + 8 * i
		var lit := not in_debt and i <= tier
		g.rect(fx, 23, 7, 7, KitArt.c("ink", 1))
		var bh := 2 + i   # M90: a rising bar a tier (2..5 px)
		g.rect(fx + 2, 29 - bh, 3, bh, mn[3] if lit else mn[1])
		if lit:
			g.rect(fx + 2, 29 - bh, 3, 1, Color.WHITE if i == tier else mn[4])
	# The bar.
	KitCard._box(g, 3, 34, 58, 7, KitArt.c("ink", 1))
	var empty := KitArt.c("ink", 1).lerp(mn[0], 0.6)
	if in_debt:
		var rd := KitArt.ramp("red")
		var w := roundi(56.0 * minf(1.0, float(debt) / float(maxi(1, int(s.get("limit", 40))))))
		g.rect(4, 35, 56, 5, KitArt.c("ink", 1).lerp(rd[0], 0.6))
		if w > 0:
			g.rect(4, 35, w, 5, rd[2]).rect(4, 35, w, 1, rd[3]).rect(4, 39, w, 1, rd[1])
	else:
		var w2 := 56 if nxt <= 0 else roundi(56.0 * clampf(float(bal) / float(nxt), 0.0, 1.0))
		g.rect(4, 35, 56, 5, empty)
		if w2 > 0:
			g.rect(4, 35, w2, 5, mn[3]).rect(4, 35, w2, 1, mn[4]).rect(4, 39, w2, 1, mn[2])


## The memory-bank chip, top left (x, y) of its pins and body, 16 wide: `big` a DIP-14 (16 x 17: the
## 8 x 9 quartz window with the "01" bits mark, a printed label), else a bare DIP-10 (16 x 13: a 6 x 6
## window, one bit). Pins at y + 2 + 2i, tin; `oc` gold pins, the whole die glowing, the crypto hex.
## `mood`: "debt" (a red die), "lit" (it just saved / shot: the die flashes) or "".
static func eprom(g: KitBuf, x: int, y: int, big: bool, oc: bool, mood: String) -> void:
	var gy := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var bw := 12
	var bh := 17 if big else 13
	var bx := x + 2
	var die := KitArt.ramp("red") if mood == "debt" else KitArt.ramp("mint")
	var pl: Color = gd[3] if oc else gy[4]
	var pr: Color = gd[2] if oc else gy[3]
	for i in (7 if big else 5):
		var ly := y + 2 + 2 * i
		g.rect(x, ly, 2, 1, pl).rect(bx + bw, ly, 2, 1, pr)
	g.rect(bx, y, bw, bh, k).rect(bx + 1, y + 1, bw - 2, bh - 2, gy[3])
	g.rect(bx + 1, y + 1, bw - 2, 1, gy[4]).rect(bx + 1, y + 1, 1, bh - 2, gy[4])
	g.rect(bx + 1, y + bh - 2, bw - 2, 1, gy[2]).rect(bx + bw - 2, y + 2, 1, bh - 3, gy[2])
	g.put(bx + 5, y + 1, k).put(bx + 6, y + 1, k)   # the notch, on the centre line
	if big:
		var wx := bx + 2
		var wy := y + 3
		g.rect(wx, wy, 8, 9, KitArt.c("mint", 3) if oc else k)
		for c: Vector2i in [Vector2i(wx, wy), Vector2i(wx + 7, wy), Vector2i(wx, wy + 8), Vector2i(wx + 7, wy + 8)]:
			g.put(c.x, c.y, gy[3])
		var lit := mood == "lit" or oc
		g.rect(wx + 1, wy + 1, 6, 7, die[1] if lit else die[0])
		g.grid(HEX65 if oc else BITS01, {"#": die[4] if lit else die[3]}, wx + 1, wy + 2)
		if lit:
			g.put(wx + (2 if oc else 1), wy + 2, Color.WHITE)
		g.rect(bx + 3, y + 13, 6, 1, KitArt.c("mint", 2) if oc else gy[1])   # the label (it glows overclocked)
	else:
		var sx := bx + 3
		var sy := y + 3
		g.rect(sx, sy, 6, 6, k).put(sx, sy, gy[3]).put(sx + 5, sy, gy[3]).put(sx, sy + 5, gy[3]).put(sx + 5, sy + 5, gy[3])
		g.rect(sx + 1, sy + 1, 4, 4, die[0])
		g.rect(sx + 2, sy + 2, 2, 2, die[3]).put(sx + 2, sy + 2, Color.WHITE if mood == "lit" else die[4])


## SHOP: an awning over a counter, the open sign, a coin on the counter, the bought count as
## lamps, the price tag. s: open (the player is in the shop room), bought, no (a refused purchase),
## sale (1.0: prices `off` % lower), free (overclocked: everything costs 0).
## M82 (v17 HUD polish): the stall on the content box (awning and counter x 3..39, glass x 4..30),
## a 7 x 7 coin resting on the counter (1 px clear of the glass), a punched price tag on the
## counter's rows: "30%" (3 x 5 digits and a 5 x 5 percent, all white) at 1.0, green with a coin and
## a 0 when overclocked; the lone screw is gone.
const PCT := ["##..#", "##.#.", "..#..", ".#.##", "#..##"]


static func _shop(g: KitBuf, s: Dictionary, t: float) -> void:
	var b := KitArt.ramp("bone")
	var rd := KitArt.ramp("red")
	var k := KitArt.ink()
	var open := bool(s.get("open", false))
	KitCard._plate(g, 0, 0, KitCard.WW, KitCard.WH, b)
	# The stall: awning (7 stripes of 5, a scallop row), glass, counter.
	g.rect(3, 3, 37, 8, k)
	for i in 7:
		g.rect(4 + i * 5, 4, 5, 5, rd[2] if i % 2 == 0 else Color.WHITE)
		g.rect(4 + i * 5, 9, 5, 1, rd[1] if i % 2 == 0 else b[3])
	g.rect(4, 11, 27, 21, k).rect(5, 12, 25, 19, KitTerm.SCREEN)
	var sign := "OPEN" if open else "SHOP"
	KitArt.text(g, sign, 5 + (25 - KitArt.text_width(sign)) / 2, 18, KitArt.c("mint", 3) if open else KitArt.c("mint", 1))
	if open and floori(t * 2.0) % 2 == 0:
		g.rect(7, 14, 2, 2, KitArt.c("mint", 4))
	if bool(s.get("no", false)):
		g.rect(5, 12, 25, 19, KitArt.alpha(rd[1], 0.85))
		KitArt.text(g, "NO", 5 + (25 - KitArt.text_width("NO")) / 2, 18, Color.WHITE)
	g.rect(3, 32, 37, 9, k).rect(4, 33, 35, 7, b[1]).rect(4, 33, 35, 1, b[3]).rect(4, 39, 35, 1, b[0])
	KitCard.coin(g, 7, 32, 25)
	# The purchases, as lamps (x 50..53: 7 | 4 | 7 in the column).
	var n := int(s.get("bought", 0))
	for i in 4:
		KitTower._led(g, 51, 4 + i * 7, KitArt.ramp("mint"), i < n)
	if bool(s.get("free", false)):
		var m := KitArt.ramp("mint")
		_tag(g, m[1], m[2], m[0], b[2])
		KitCard.coin(g, 5, 48, 34)
		KitCard.digits3(g, "0", 54, 34, Color.WHITE)
	elif bool(s.get("sale", false)):
		_tag(g, rd[2], rd[3], rd[1], b[2])
		var num := str(clampi(int(s.get("off", 30)), 0, 99))
		var w := num.length() * 4 + 5
		var x := 45 + (15 - w) / 2
		KitCard.digits3(g, num, x, 34, Color.WHITE)
		g.grid(PCT, {"#": Color.WHITE}, x + num.length() * 4, 34)


## The price tag (rows 32..40): a pointed left end (x 42..44) with a punched hole, its body x 45..60.
static func _tag(g: KitBuf, f: Color, hi: Color, lo: Color, plate: Color) -> void:
	var k := KitArt.ink()
	g.rect(44, 32, 17, 9, k).rect(43, 34, 1, 5, k).rect(42, 35, 1, 3, k)
	g.rect(45, 33, 15, 7, f).rect(44, 34, 1, 5, f).rect(43, 35, 1, 3, f)
	g.rect(45, 33, 15, 1, hi).put(44, 34, hi).put(43, 35, hi)
	g.rect(45, 39, 15, 1, lo).put(44, 38, lo).put(43, 37, lo)
	g.put(44, 36, k)
	g.put(60, 32, plate).put(60, 40, plate).put(44, 32, plate).put(44, 40, plate)


# --- in the run --------------------------------------------------------------------------------

## A link of the hook's chain (3 x 3).
static func hook_link() -> KitBuf:
	return KitBuf.new(3, 3).grid([".X.", "XoX", ".X."], {"X": KitArt.c("grey", 3), "o": KitArt.ink()})


## The hook's claw (9 x 9), pointing right turned `q` quarter turns.
static func hook_claw(q: int) -> KitBuf:
	var l := KitArt.ramp("lime")
	var g := KitBuf.new(9, 9).grid(["...LL....", "....LL...", ".kkkkLLL.", "WWLLLLLLL", ".kkkkLLL.", "....LL...", "...LL...."],
			{"L": l[3], "k": l[1], "W": KitArt.c("grey", 4)}, 0, 1)
	g = g.outlined(KitArt.ink())
	for i in posmod(q, 4):
		g = g.rot90()
	return g


## A stunned enemy's three stars (19 x 3).
static func stun_stars() -> KitBuf:
	return KitBuf.new(19, 3).grid(STARS, {"X": KitArt.c("gold", 4), "W": Color.WHITE})


## The Flask's shield (26 x 32): a dotted violet ellipse, its dots turned by `turn` (0..3).
static func shield_ring(turn: int) -> KitBuf:
	var g := KitBuf.new(26, 32)
	var v := KitArt.ramp("violet")
	for i in 40:
		if (i + turn) % 4 >= 2:
			continue
		var a := TAU * i / 40.0
		var p := Vector2i(roundi(12.5 + cos(a) * 11.5), roundi(15.5 + sin(a) * 14.5))
		g.put(p.x, p.y, v[4] if i % 8 == 0 else v[3])
	return g


## The Bank's mascot in the run (M82, v17 batch 2: the memory-bank chip, the widget's, in place of the
## piggy; still called piggy, as the follower is): it walks on its pins (frame `f` steps every other
## pin 1 px out), a bare DIP-10 at the prototype, the DIP-14 from 1.0, gold pins and the crypto hex
## overclocked. `lit` (it just shot): the die flashes; `grumpy` (the bank is in debt): a red die.
## `tier` is kept for the callers' keys (the chip shows the state, the widget shows the tier).
static func piggy(f: int, _tier: int, _flip: bool, lit: bool, grumpy := false, state := 1) -> KitBuf:
	var big := state >= 1
	var g := KitBuf.new(18, 17 if big else 13)
	eprom(g, 1, 0, big, state >= 2, "debt" if grumpy else ("lit" if lit else ""))
	var gd := KitArt.ramp("gold")
	var gy := KitArt.ramp("grey")
	for i in (7 if big else 5):
		if (i + f) % 2 == 0:
			g.put(0, 2 + 2 * i, gd[3] if state >= 2 else gy[4]).put(17, 2 + 2 * i, gd[2] if state >= 2 else gy[3])
	# `_flip` is ignored: a chip has no facing, and mirrored its "01" would read "10".
	return g.outlined(KitArt.ink())


## The banner as a room with a rule opens: the icon, "ROOM RULE" small, the rule's name. M75b:
## `stars` (its danger) gold stars after "ROOM RULE".
## M77d review: `dim` is Mutation evolved's other rule: opaque, its plate a step darker (the
## magenta's deep end, grey title), not see-through; the red danger bars stay red.
static func rule_banner(rule: String, title: String, stars := 0, dim := false) -> KitBuf:
	var m := KitArt.ramp("magenta")
	if dim:
		m = [KitArt.ink(), m[0], m[0], m[2], m[3]]
	var k := KitArt.ink()
	var head := "ROOM RULE"
	var sw := 19 if stars > 0 else 0   # M77c: the danger as Path's red bars (15 px), not gold stars
	var w := maxi(KitArt.text_width(title, true), KitArt.text_width(head) + sw) + 36
	var h := 27
	var g := KitBuf.new(w + 2, h + 2)
	g.tint(2, 2, w, h, KitArt.SHADE)
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k).rect(1, 1, w - 2, h - 2, m[1]).rect(1, 1, w - 2, 1, m[3]).rect(1, h - 2, w - 2, 1, m[0])
	g.rect(3, 3, 22, 21, k).rect(4, 4, 20, 19, KitArt.c("ink", 1))
	rule_icon(g, rule, 5, 5, 2)
	KitArt.text(g, head, 30, 3, m[4])
	if stars > 0:
		KitPath.danger_small(g, 30 + KitArt.text_width(head) + 4, 1, stars, false)
	KitArt.text(g, title, 30, 12, KitArt.c("grey", 4) if dim else Color.WHITE, true, null, k)
	return g


## M138.2 MUTAGEN: the plate under the player's feet: the rule's 9 x 9 icon and what it does for you
## (lime), on the banner's magenta; `dim` (GIANTS' first hit taken): the text grey.
static func mutagen_tag(rule: String, text: String, dim := false) -> KitBuf:
	var m := KitArt.ramp("magenta")
	var k := KitArt.ink()
	var w := KitArt.text_width(text) + 17
	var h := 13
	var g := KitBuf.new(w, h)
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k).rect(1, 1, w - 2, h - 2, m[1]).rect(1, 1, w - 2, 1, m[3]).rect(1, h - 2, w - 2, 1, m[0])
	rule_icon(g, rule, 2, 2)
	KitArt.text(g, text, 13, 3, KitArt.c("grey", 3) if dim else KitArt.c("lime", 4), false, null, k)
	return g


## The ice rule's frost over the floor of a `w` x `h` room (art px): a pale wash, frost streaks
## and glints placed by KitArt.hash3 (no RNG).
static func frost(w: int, h: int) -> KitBuf:
	var g := KitBuf.new(w, h)
	var c := KitArt.ramp("cyan")
	var x0 := 16
	var y0 := 32
	var fw := w - 32
	var fh := h - 48
	g.rect(x0, y0, fw, fh, KitArt.alpha(c[4], 0.12))
	for i in 90:
		var hh := KitArt.hash3(i, 7, 75)
		var x := x0 + hh % maxi(1, fw - 12)
		var y := y0 + (hh >> 10) % maxi(1, fh - 4)
		var n := 4 + (hh >> 20) % 9
		g.rect(x, y, n, 1, KitArt.alpha(Color.WHITE, 0.28))
		if (hh >> 25) % 3 == 0:
			g.rect(x + n / 2, y - 1, 1, 3, KitArt.alpha(Color.WHITE, 0.45))
	return g


## M75b: a weapon's big drawing (the armory's) as its own buffer: the SELL kiosk's weapon, and
## the weapon dragged to it.
static func gun_buf(gun: String) -> KitBuf:
	var rows: Array = KitGuns.big_rows(gun)
	var g := KitBuf.new(String(rows[0]).length(), rows.size())
	g.grid(rows, KitGuns.map(KitGuns.kind_of(gun)), 0, 0)
	return g


## A shop kiosk (44 x 50; its body 40 x 46 at (2, 2)) from `v` (plain values): kind ("heart",
## "weapon", "mod", "reroll"), item (the gun or the card's mod id), price, can, sold, near (white
## brackets), no (a refused purchase: the pill red), flash (just bought).
static func kiosk(v: Dictionary) -> KitBuf:
	var g := KitBuf.new(44, 50)
	var gy := KitArt.ramp("grey")
	var rd := KitArt.ramp("red")
	var k := KitArt.ink()
	var x := 2
	var y := 2
	var kind := String(v.get("kind", "heart"))
	var item := String(v.get("item", ""))
	var sold := bool(v.get("sold", false))
	# The awning (the SELL kiosk's is mint: it pays you), the cabinet, the screen. M75b (owner:
	# the stripes ran a px past the awning's outline): 3 + 8 x 4 + 3 px of stripes inside the
	# ink, each with a lit top row.
	var aw := KitArt.ramp("mint") if kind == "sell" else rd
	g.rect(x, y, 40, 7, k)
	var sx := x + 1
	for i in 10:
		var sw := 3 if i == 0 or i == 9 else 4
		g.rect(sx, y + 1, sw, 5, aw[2] if i % 2 == 0 else Color.WHITE).rect(sx, y + 1, sw, 1, aw[3] if i % 2 == 0 else KitArt.c("bone", 4))
		sx += sw
	g.rect(x + 2, y + 7, 36, 39, k).rect(x + 3, y + 7, 34, 38, gy[1]).rect(x + 3, y + 7, 1, 38, gy[3]).rect(x + 36, y + 7, 1, 38, gy[0])
	g.rect(x + 4, y + 9, 32, 22, k).rect(x + 5, y + 10, 30, 20, KitTerm.SCREEN)
	var cx := x + 20
	var cy := y + 20
	if sold:
		KitArt.text(g, "SOLD", cx - KitArt.text_width("SOLD") / 2, cy - 3, KitArt.c("ink", 4))
	else:
		match kind:
			"heart":
				KitTerm._blit_s(g, KitArt.sprite("heart"), cx - KitArt.size("heart").x, cy - KitArt.size("heart").y, 2)
			"weapon":
				if item != "":
					var rows: Array = KitGuns.big_rows(item)
					var gw := String(rows[0]).length()
					g.grid(rows, KitGuns.map(KitGuns.kind_of(item)), cx - gw / 2, cy - rows.size() / 2)
			"mod":
				if item != "":
					var mc := KitCard.mod_card(item, false)
					g.blit(mc, cx - mc.w / 2, cy - mc.h / 2)
			"reroll":
				KitTerm.dice(g, cx - 6, cy - 6)
			"sell":
				if item != "" and bool(v.get("gun", false)):
					var gb := gun_buf(item)
					g.blit(gb, cx - gb.w / 2, cy - gb.h / 2)   # M75b: a weapon for sale
				elif item != "":
					var ch := KitCard.chip(item, String(v.get("tag", "")), int(v.get("st", 0)))
					g.blit(ch, cx - ch.w / 2, cy - ch.h / 2)
				else:
					# An empty socket with an arrow down into it (M75b: the word SELL only on the
					# pill under it, not twice).
					g.rect(cx - 8, cy - 1, 16, 9, KitArt.c("mint", 2)).rect(cx - 7, cy, 14, 7, KitTerm.SCREEN).rect(cx - 5, cy + 3, 10, 1, KitArt.c("mint", 1))
					g.grid(["XXXXX", ".XXX.", "..X.."], {"X": KitArt.c("mint", 3)}, cx - 2, cy - 6)
	for yy in range(y + 11, y + 30, 2):
		g.tint(x + 5, yy, 30, 1, KitArt.alpha(KitArt.c("mint", 3), 0.05))
	# The price (the SELL kiosk: what it pays).
	if kind == "sell":
		KitTerm.label_pill(g, x + 3, y + 33, 34, "+%d" % int(v.get("price", 0)) if item != "" else "SELL")
	elif sold:
		KitTerm.label_pill(g, x + 3, y + 33, 34, "SOLD")
	elif int(v.get("price", 0)) == 0:
		KitTerm.label_pill(g, x + 3, y + 33, 34, "FREE")
	else:
		KitTerm.pill(g, x + 3, y + 33, 34, int(v.get("price", 0)), bool(v.get("can", false)) and not bool(v.get("no", false)), bool(v.get("near", false)))
	g.rect(x + 4, y + 46, 4, 2, k).rect(x + 32, y + 46, 4, 2, k)
	if bool(v.get("flash", false)):
		g.tint(x + 5, y + 10, 30, 20, KitArt.alpha(Color.WHITE, 0.6))
	if bool(v.get("near", false)):
		KitTerm.brackets(g, Rect2i(0, 0, 44, 50), Color.WHITE)
	return g
