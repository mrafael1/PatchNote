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


## The drawing a weapon id shows ("other" for one the kit has no drawing of).
static func kind_of(weapon_id: String) -> String:
	return weapon_id if HELD.has(weapon_id) and weapon_id != "other" else "other"


static func map(kind: String, dim := false) -> Dictionary:
	var d: Dictionary = HELD[kind_of(kind)]
	var a := KitArt.ramp(d["a"])
	var b := KitArt.ramp(d["b"])
	var g := KitArt.ramp("grey")
	if dim:
		return {"W": g[3], "w": g[2], "d": g[1], "k": KitArt.ink(), "a": a[1], "A": a[2], "b": b[1], "B": b[2]}
	return {"W": Color.WHITE, "w": g[3], "d": g[2], "k": KitArt.ink(), "a": a[3], "A": a[4], "b": b[2], "B": b[3]}


## The hand is held this far out from the body's middle (art px); the gun goes on from there.
const HAND := 4


## From the body's middle to the barrel's tip (art px): the hand, then the gun's length.
static func reach(weapon_id: String) -> int:
	var d: Dictionary = HELD[kind_of(weapon_id)]
	return HAND + (d["tip"] as Vector2i).x - (d["grip"] as Vector2i).x


## The big drawing's rows (the weapon cards).
static func big_rows(weapon_id: String) -> Array:
	return BIG[kind_of(weapon_id)]


## The big drawing with its ink outline, in a buffer 1 px larger each side.
static func big(weapon_id: String, dim := false) -> KitBuf:
	var rows := big_rows(weapon_id)
	var g := KitBuf.new(String(rows[0]).length(), rows.size())
	g.grid(rows, map(weapon_id, dim))
	return g.outlined(KitArt.ink())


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
	var d: Dictionary = HELD[kind]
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
