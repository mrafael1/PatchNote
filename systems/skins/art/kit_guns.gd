class_name KitGuns
extends RefCounted
## M71c.1 (PLAN 0.16, owner 2026-12-03): the weapon in the player's hand. One small side view
## a weapon (barrel to the right), turned to 16 directions by nearest sampling around its grip,
## mirrored on the left half so it is never upside down, then outlined in ink, with a glove
## pixel on the grip. Whole art pixels. ART ONLY: the shot keeps the exact aim; nothing here
## is read by gameplay. The big drawings for the weapon cards live here too (KitTower shows
## them), so the hand, the tower, the pick and the terminal agree.

const DIRS := 16
## Small side views. Letters: W body light, w its shade, d dark, k ink, a / A the weapon's
## accent (mid / light), b / B its second colour.
const HELD := {
	"pistol": {"rows": [
		".WWWWWWWW",
		"aWWWWWWWW",
		"aWwwwwwdd",
		".AaWddd..",
		".WWk.....",
		".Wd......",
		".dd......"], "grip": Vector2i(2, 4), "tip": Vector2i(9, 1), "a": "cyan", "b": "grey"},
	"revolver": {"rows": [
		"..WWWWWWWW",
		"WWaaaWWWWW",
		"WWaAawwwdd",
		".WWaaWd...",
		".bbk......",
		".bB.......",
		".bb......."], "grip": Vector2i(2, 4), "tip": Vector2i(10, 1), "a": "gold", "b": "orange"},
	"shotgun": {"rows": [
		"....WWWWWWWWWWW",
		"bbWWWWWWWWWWWWW",
		"bBbWwwwwwwwwwdd",
		"bbbWWaaaaakd...",
		"bb.Wk.AAAA.....",
		"b.............."], "grip": Vector2i(4, 3), "tip": Vector2i(15, 1), "a": "gold", "b": "orange"},
	"launcher": {"rows": [
		"..dWWWWWWWWaa.",
		".dWWwwwwwwwaAa",
		".dWWWWWWWWWaAa",
		"..dddWkddddaa.",
		".....WW.......",
		".....Wd......."], "grip": Vector2i(6, 3), "tip": Vector2i(14, 2), "a": "red", "b": "grey"},
	"laser": {"rows": [
		"..WWWWWWWW...",
		"WWWaAAAAaWWaA",
		"bWWWWWWWWW...",
		".dWk.bb......",
		".Wd..........",
		".dd.........."], "grip": Vector2i(2, 3), "tip": Vector2i(13, 1), "a": "cyan", "b": "violet"},
	# M77: the epics and the fused (legendary) guns. Their big drawings are these at 2x (BIG2X).
	"packet_smg": {"rows": [
		"..WWWWWWWWW.",
		"aWWWWWWWWWWA",
		"aWwwwwwwwdd.",
		".WWkbbd.....",
		".Wd.bBd.....",
		".dd.bbd....."], "grip": Vector2i(2, 3), "tip": Vector2i(12, 1), "a": "lime", "b": "grey"},
	"overflow_rail": {"rows": [
		"...WWWWWWWWWWWWW.",
		"bWWWaAaAaAaWWWWWA",
		"bWWWWWWWWWWWWWdd.",
		".dWk.bb..........",
		".Wd..............",
		".dd.............."], "grip": Vector2i(2, 3), "tip": Vector2i(17, 1), "a": "cyan", "b": "magenta"},
	"firewall": {"rows": [
		"..bbbb..........",
		".bBBbbWWWWWWWaa.",
		".bbbbWWwwwwwwaAa",
		"..WWWWWWWWWWWaa.",
		"..Wk.dd.........",
		".Wd.............",
		".dd............."], "grip": Vector2i(2, 4), "tip": Vector2i(16, 2), "a": "orange", "b": "red"},
	"bit_gun": {"rows": [
		".WWWWWWWWWW.",
		"aWAWaWAWaWWA",
		"aWwwwwwwwwdd",
		".WWkbb......",
		".Wd.........",
		".dd........."], "grip": Vector2i(2, 3), "tip": Vector2i(12, 1), "a": "lime", "b": "cyan"},
	"ram_launcher": {"rows": [
		"..dWWWWWWWWWaa.",
		".dWbBbBbBWWaAa.",
		".dWWwwwwwwWWaAa",
		"..dddWkdddddaa.",
		".....WW........",
		".....Wd........"], "grip": Vector2i(6, 3), "tip": Vector2i(15, 2), "a": "lime", "b": "violet"},
	"tesla_gun": {"rows": [
		"..WWWWWWW.A.A",
		"WWWbBbBWWWaAa",
		"bWWWWWWWWWA.A",
		".dWk.........",
		".Wd..........",
		".dd.........."], "grip": Vector2i(2, 3), "tip": Vector2i(13, 1), "a": "cyan", "b": "violet"},
	"glitch_gun": {"rows": [
		"..WWWWW.WWW.",
		"aWWAwWWWWWWa",
		"WWwwwbwwwdd.",
		".WWk.B......",
		".Wd.........",
		".dd........."], "grip": Vector2i(2, 3), "tip": Vector2i(12, 1), "a": "magenta", "b": "lime"},
	# M108 / M108.3: the Katana module's blade (a: the long wrapped handle, b: the small round guard):
	# a thin single-edged blade, its bright edge under a darker back, the far half one pixel up (the
	# curve). The weapon card shows a shorter one (CARD_ROWS).
	"katana": {"rows": [
		".....b.......dddd.",
		"aAaAabdddddddWWWWW",
		"aaaaabWWWWWWW.....",
		".....b............"], "grip": Vector2i(3, 1), "tip": Vector2i(18, 1), "a": "red", "b": "gold"},   # M108.4: a fifth shorter (owner: "a bit too big")
	"other": {"rows": [
		"..WWWWWWWWW",
		"WWWwwwwwwwW",
		"WWdaaadd...",
		"Wd.k.......",
		"d.........."], "grip": Vector2i(3, 2), "tip": Vector2i(11, 1), "a": "gold", "b": "grey"},
}
## The big drawings (the weapon cards, the pick, the terminal). Same letters.
const BIG := {
	"pistol": [
		".WWWWWWWWWWWWWWWWW..",
		"WWwwwwwwwwwwwwwwWWk.",
		"WWWWWWWWWWWWWWWWWWk.",
		"WaaWWWAAAAAAAWWWWW..",
		".WWWWWWWWWWWWdddd...",
		"..WWWWWk..kW........",
		"..WWWWWk.akW........",
		"..WWWWWkkkk.........",
		"..WWWWd.............",
		".WWWWWd.............",
		".WWWWWd.............",
		".ddddd.............."],
	"revolver": [
		"....WWWWWWWWWWWWWWWW",
		"..WWWWwwwwwwwwwwwwWk",
		".WWaaaaaaWWWWWWWWWW.",
		"WWWaAaaAaWWdddddd...",
		"WWWaaaaaaWd.........",
		".WWaAaaAaWk.........",
		".WWWaaaaWkak........",
		".bbbbWkkkk..........",
		".bBbbd..............",
		".bBbbd..............",
		".bbbbd..............",
		"..ddd..............."],
	"shotgun": [
		"..........WWWWWWWWWWWWWWWWWWWW",
		".....WWWWWWwwwwwwwwwwwwwwwwwWk",
		".bbbbWWWWWWWWWWWWWWWWWWWWWWWW.",
		"bbBBbbbWWWWkaaaaaaaaakWWWWWW..",
		"bbBbbbbdWWWkaAaaaaaaak........",
		"bbbbbddkaWk.kkkkkkkkk.........",
		"bbbbd..kkk....................",
		"bbbd..........................",
		"ddd..........................."],
	"launcher": [
		"...dWWWWWWWWWWWWWWWWWWaaaa..",
		"..dWWwwwwwwwwwwwwwwwwWaAAaa.",
		".dWWWWWWWWWWWWWWWWWWWWaAAAaa",
		".dWWWWWWWWWWWWWWWWWWWWaAAAaa",
		"..dWWbbbbbbWWWWWWWWWWWaAAaa.",
		"...ddddddWWkdddddddddaaaa...",
		".........WWk.kW.............",
		".........WWkkkW.............",
		".........WWWd...............",
		".........WWWd...............",
		".........dddd..............."],
	"laser": [
		"....WWWWWWWWWWWWWWWW......",
		"..WWWwwwwwwwwwwwwwwWWW....",
		"WWWWaaAAAAAAAAAAAaaWWWaaAA",
		"WWWWaAAAAAAAAAAAAAaWWWaAAA",
		"bWWWWWWWWWWWWWWWWWWWWW....",
		"bbWWWWk.kWbbbbbbdd........",
		".dWWWWkakWd...............",
		"..WWWWkkk.................",
		"..WWWd....................",
		".WWWWd....................",
		".dddd....................."],
	"other": [
		".....WWWWWWWWWWWWWWWWW",
		"..WWWWwwwwwwwwwwwwwwWk",
		"WWWWWWWWWWWWWWWWWWWWW.",
		"WWWWWkaaaaaakWWWWWWWW.",
		"WWWdkaaaaaaakwwwwwwWk.",
		"WWd.kk.kkkkk.WWWWWWW..",
		"dd...................."],
}

static var _held := {}
## M77: the guns whose big drawing is their held one at 2x.
const BIG2X: Array[String] = ["bit_gun", "firewall", "glitch_gun", "katana", "overflow_rail", "packet_smg", "ram_launcher", "tesla_gun"]
## M108.2: the blade in hand is longer than a weapon card is wide: the card keeps this shorter one
## (M108.3: the same katana: long handle, small guard, curved single edge).
const CARD_ROWS := {"katana": [
	".....b......ddd.",
	"aAaAabddddddWWWW",
	"aaaaabWWWWWW....",
	".....b.........."]}
## M77 (the Evolve module): "<id>@evo" is gun <id> evolved: the same shape in its accent's
## colours (body tinted, the accent turned magenta) with a spark on the barrel (EVO_SPARK).
const EVO := "@evo"


## The drawing a weapon id shows ("other" for one the kit has no drawing of). M77: "@evo" kept.
static func kind_of(weapon_id: String) -> String:
	var evo := weapon_id.ends_with(EVO)
	var base := weapon_id.trim_suffix(EVO)
	var kind := base if HELD.has(base) and base != "other" else "other"
	return kind + (EVO if evo else "")


static func map(kind: String, dim := false) -> Dictionary:
	var evo := kind.ends_with(EVO)
	var d: Dictionary = HELD[kind_of(kind).trim_suffix(EVO)]
	var a := KitArt.ramp(d["a"])
	var b := KitArt.ramp(d["b"])
	var g := KitArt.ramp("grey")
	if dim:
		return {"W": g[3], "w": g[2], "d": g[1], "k": KitArt.ink(), "a": a[1], "A": a[2], "b": b[1], "B": b[2]}
	if evo:
		var m := KitArt.ramp("magenta" if String(d["a"]) != "magenta" else "lime")
		return {"W": a[4], "w": a[3], "d": a[1], "k": KitArt.ink(), "a": m[3], "A": Color.WHITE, "b": m[2], "B": m[4]}
	return {"W": Color.WHITE, "w": g[3], "d": g[2], "k": KitArt.ink(), "a": a[3], "A": a[4], "b": b[2], "B": b[3]}


static func _base(weapon_id: String) -> String:
	return kind_of(weapon_id).trim_suffix(EVO)


## The hand is held this far out from the body's middle (art px); the gun goes on from there.
const HAND := 4


## From the body's middle to the barrel's tip (art px): the hand, then the gun's length.
static func reach(weapon_id: String) -> int:
	var d: Dictionary = HELD[_base(weapon_id)]
	return HAND + (d["tip"] as Vector2i).x - (d["grip"] as Vector2i).x


## The big drawing's rows (the weapon cards).
static func big_rows(weapon_id: String) -> Array:
	var base := _base(weapon_id)
	if base in BIG2X:
		var out: Array = []
		for r: String in (CARD_ROWS[base] if CARD_ROWS.has(base) else (HELD[base] as Dictionary)["rows"]):
			var wide := ""
			for ch in r:
				wide += ch + ch
			out.append(wide)
			out.append(wide)
		return out
	return BIG[base]


## The big drawing with its ink outline, in a buffer 1 px larger each side. M77: an evolved
## gun ("@evo") wears a four-point spark at its barrel's end.
static func big(weapon_id: String, dim := false) -> KitBuf:
	var rows := big_rows(weapon_id)
	var w := String(rows[0]).length()
	if not weapon_id.ends_with(EVO) or dim:
		var g := KitBuf.new(w, rows.size())
		g.grid(rows, map(kind_of(weapon_id), dim))
		return g.outlined(KitArt.ink())
	var e := KitBuf.new(w + 3, rows.size() + 2)
	e.grid(rows, map(kind_of(weapon_id)), 0, 2)
	var s := KitArt.c("magenta", 4)
	e.put(w + 1, 1, Color.WHITE).put(w, 1, s).put(w + 2, 1, s).put(w + 1, 0, s).put(w + 1, 2, s)
	return e.outlined(KitArt.ink())


## The direction index (0 = right, 4 = down, 8 = left, 12 = up: the screen's y points down)
## nearest to `dir`.
static func dir_index(dir: Vector2) -> int:
	return posmod(roundi(dir.angle() / (TAU / DIRS)), DIRS)


static func dir_of(index: int) -> Vector2:
	return Vector2.from_angle(index * TAU / DIRS)


## True when the gun is drawn behind the body (it points up).
static func behind(index: int) -> bool:
	return index >= 10 and index <= 14


## The weapon held toward direction `index`: {buf, grip (the grip in the buffer), tip (the
## barrel's end in the buffer)}. Cached.
static func held(weapon_id: String, index: int) -> Dictionary:
	var kind := kind_of(weapon_id)
	var key := "%s|%d" % [kind, index]
	if _held.has(key):
		return _held[key]
	var d: Dictionary = HELD[kind.trim_suffix(EVO)]
	var rows: Array = d["rows"]
	var src := KitBuf.new(String(rows[0]).length(), rows.size()).grid(rows, map(kind))
	var grip: Vector2i = d["grip"]
	var tip: Vector2i = d["tip"]
	var dir := dir_of(index)
	var left := dir.x < -0.01
	# The left half is the right half mirrored: the gun never hangs upside down.
	var a := Vector2(-dir.x, dir.y).angle() if left else dir.angle()
	var reach := 0
	for q: Vector2i in [Vector2i.ZERO, Vector2i(src.w, 0), Vector2i(0, src.h), Vector2i(src.w, src.h)]:
		reach = maxi(reach, ceili(Vector2(q - grip).length()))
	var s := reach * 2 + 5
	var c := s / 2
	var out := KitBuf.new(s, s)
	var ca := cos(a)
	var sa := sin(a)
	for y in s:
		for x in s:
			var p := Vector2(x - c, y - c)
			# Back through the turn, to the middle of a source pixel.
			var sx := floori(p.x * ca + p.y * sa + grip.x + 0.5)
			var sy := floori(-p.x * sa + p.y * ca + grip.y + 0.5)
			if sx >= 0 and sy >= 0 and sx < src.w and sy < src.h and src.filled(sx, sy):
				out.put(x, y, src.at(sx, sy))
	out = out.outlined(KitArt.ink())   # one pixel larger on every side
	s += 2
	c += 1
	# The glove on the grip.
	var glove := KitArt.ramp("orange")
	out.put(c, c, glove[3]).put(c, c + 1, glove[2])
	var t := Vector2(tip - grip).rotated(a)
	var tip_at := Vector2i(c + roundi(t.x), c + roundi(t.y))
	if left:
		out = out.flip_x()
		tip_at.x = s - 1 - tip_at.x
	var res := {"buf": out, "grip": Vector2i(s - 1 - c if left else c, c), "tip": tip_at}
	_held[key] = res
	return res


static func held_tex(weapon_id: String, index: int) -> Texture2D:
	var kind := kind_of(weapon_id)
	return KitArt.tex_of("heldgun|%s|%d" % [kind, index], func() -> KitBuf: return held(kind, index)["buf"])


## M77e (owner playtest 2026-12-04): a gun lying on the floor: its small side view (the hand's
## size, barrel to the right, no glove) with a 1 px outline in `edge` (its rarity's colour; ink
## for a common one).
static func floor_gun(weapon_id: String, edge: Color) -> KitBuf:
	var kind := kind_of(weapon_id)
	var rows: Array = (HELD[kind.trim_suffix(EVO)] as Dictionary)["rows"]
	return KitBuf.new(String(rows[0]).length(), rows.size()).grid(rows, map(kind)).outlined(edge)


# --- M77: the new guns' shots, the Firewall's floor ----------------------------------------------

## A player shot's look (CardGuns.shot_look): "packet", "rail", "flame", "bit0", "bit1", "ram",
## "tesla". Drawn pointing right (the shot turns with its flight).
static func shot(look: String, f := 0) -> KitBuf:
	var k := KitArt.ink()
	match look:
		"packet":
			var l := KitArt.ramp("lime")
			return KitBuf.new(4, 4).rect(0, 0, 4, 4, k).rect(1, 1, 2, 2, l[3]).put(1, 1, l[4])
		"rail":
			var c := KitArt.ramp("cyan")
			return KitBuf.new(14, 4).rect(0, 0, 14, 4, k).rect(1, 1, 12, 2, c[3]).rect(4, 1, 9, 1, Color.WHITE)
		"flame":
			# M149: orange round a gold heart (was red round orange): a player's shot never reads as theirs.
			var o := KitArt.ramp("orange")
			var gd := KitArt.ramp("gold")
			var g := KitBuf.new(6, 6)
			g.disc(3, 3, 2.6, o[2]).disc(3 + (f % 2), 3, 1.8, gd[3]).put(3 + (f % 2), 2, gd[4])
			return g
		"bit0", "bit1":
			var l := KitArt.ramp("lime")
			var g := KitBuf.new(5, 7).rect(0, 0, 5, 7, k)
			if look == "bit1":
				g.rect(2, 1, 1, 5, l[4]).put(1, 2, l[3]).rect(1, 5, 3, 1, l[3])
			else:
				g.rect(1, 1, 3, 5, l[3]).rect(2, 2, 1, 3, k).put(1, 1, l[4])
			return g
		"ram":
			var l := KitArt.ramp("lime")
			var v := KitArt.ramp("violet")
			var g := KitBuf.new(9, 7).rect(0, 1, 9, 5, k).rect(1, 2, 7, 3, v[3]).rect(2, 3, 2, 1, l[4]).rect(5, 3, 2, 1, l[4])
			for x in [1, 3, 5, 7]:
				g.put(x, 0, KitArt.c("gold", 3)).put(x, 6, KitArt.c("gold", 3))
			return g
		"tesla":
			var c := KitArt.ramp("cyan")
			var g := KitBuf.new(7, 7)
			g.rect(3, 0, 1, 7, c[3]).rect(0, 3, 7, 1, c[3]).rect(2, 2, 3, 3, c[4]).put(3, 3, Color.WHITE)
			return g.outlined(k)
		"wave":
			return KitMods3.wave_shot(f)   # M108: the Katana's sword wave
	return KitBuf.new(3, 3).rect(0, 0, 3, 3, Color.WHITE)


## A burning floor tile (frame f of 3): low flames on a scorched patch; `wall`: tall flames, a
## wall of fire (the Firewall's rank-6 mechanic). 16 px wide.
static func fire_tile(f: int, wall: bool) -> KitBuf:
	var h := 14 if wall else 8
	var g := KitBuf.new(16, h)
	var o := KitArt.ramp("orange")
	var r := KitArt.ramp("red")
	var gd := KitArt.ramp("gold")
	g.rect(0, h - 2, 16, 2, KitArt.alpha(KitArt.ink(), 0.5))
	var tops: Array = [[3, 6, 4, 7, 2], [5, 3, 7, 4, 6], [4, 7, 3, 5, 6]][f % 3]
	for i in 5:
		var x := 1 + i * 3
		var t := int(tops[i]) * (2 if wall else 1) / 2 + (2 if wall else 1)
		t = mini(t, h - 1)
		g.rect(x, h - 1 - t, 2, t, r[2])
		g.rect(x, h - 1 - maxi(1, t - 2), 2, maxi(1, t - 2), o[3])
		g.put(x, h - 2, gd[4])
	return g
