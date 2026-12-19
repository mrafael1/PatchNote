class_name KitCard
extends RefCounted
## M71b (PLAN 0.16): the Game Card's art, the v13 cabinet mockup (round 3) ported: a module's
## chip and icon, the six first widgets (64 x 44, live: each takes its module's state), the
## offer's name card, the swap panel, the pick cards (a pack, a level-up), the door sign
## and the tell markers of Anticipation, the violet cell ring of Slow motion.
## Presentation only: every function takes plain values and returns pixels.

const WW := 64
const WH := 44
const CHIP := Vector2i(22, 26)
const PICK_W := 54          ## M71c.1: a pick card (its key cap sits under it)
const PICK_H := 60
const RANK_PIPS := 5        ## M71c: a weapon's rank pips, the card run's rank cap (Loadout.MAX_RANK)
## Tag -> the palette ramp its chips and name cards wear.
const TAGS := {"LOOT": "gold", "FORGE": "orange", "CONTROL": "cyan", "TIME": "violet", "MOVE": "lime", "RISK": "red",
	"MAP": "bone", "CHAOS": "magenta"}
const GLASS := Color(1, 1, 1, 0.4)
const SKULL := [".WWWWWWW.", "WWWWWWWWW", "WkkWWWkkW", "WkkWWWkkW", "WWWWkWWWW", ".WWWWWWW.", ".WkWkWkW."]
const ICONS := {
	"booster": ["", "....XXXXXXXX", "...wXxXxXxXxo", "...wXXXXXXXXo", "...wXXXWWXXXo", "...wXXXWWXXXo", "...wXWWWWWWXo", "...wXWWWWWWXo",
		"...wXXXWWXXXo", "...wXXXWWXXXo", "...wXXXXXXXXo", "...wXXXXXXXXo", "...wXxXxXxXxo", "....oooooooo"],
	"level_up": [".......WW", "......WwwW", ".....WwXXwW", "....WwXooXwW", "...WwXo..oXwW", "...XXo.WW.oXX", "...oo.WwwW.oo",
		".....WwXXwW", "....WwXooXwW", "...WwXo..oXwW", "...XXo....oXX", "...oo......oo", "", "...XXXXXXXXXX"],
	"time_reload": [".....XXXXXX", "....XX....XX.W", "...XX......WWW", "...X......WWWW", "..XX...ww", "..XX..wWWw", "..XX..wWWw",
		"..XX..XXXX", "..XX..XXXX..XX", "...X..oooo..X", "...XX......XX", "....XX....XX", ".....XXXXXX"],
	"slow_motion": ["...XXXXXXXXXX", "...oXXXXXXXXo", "....XwwwwwwX", "....XwWWWWwX", ".....XWWWWX", "......XWWX", ".......XX",
		"......X.WX", ".....X..W.X", "....X...W..X", "....X..WWW.X", "...oXWWWWWWXo", "...XXXXXXXXXX"],
	"anticipation": ["", ".....XXXXXX", "...XXwwwwwwXX", "..XwwwXXXXwwwX", ".XwwwXXkkXXwwwX", ".XwwwXkWkXXwwwX", ".XwwwXXkkXXwwwX",
		"..XwwwXXXXwwwX", "...XXwwwwwwXX", ".....XXXXXX", "", ".W..W..W..W..WW", ".............WW"],
	# M74.
	# M117.5 (owner: "looks like glasses"): the rings are an infinity mark, two loops crossing in the middle
	# (the HUD's INFINITY drawn at 13 x 6, cols 1..13, rows 2..7: centred with the rounds), no bridge bar.
	"infinite_ammo": ["", "", "..XXX......XXX..", ".XW..X....X..WX.", ".X....X..X....X.", ".X.....XX.....X.", ".x....x..x....x.", ".x...x....x...x.",
		"..xxx......xxx..", "", ".wX.wX.wX.wX", ".XX.XX.XX.XX", ".XX.XX.XX.XX", ".oo.oo.oo.oo"],
}
## M134.1 (owner 2026-12-15: "the Lucky charm icon becomes a four-leaf clover"; M90's horseshoe is
## gone): four heart leaves round a lit middle, each leaf's notch outward and an ink gap between them,
## the stem down the gap to the bottom right. 13 x 13 at cols 1..13, rows 1..13 (the id stays lucky_7).
## K ink, L the leaf (lime 2), w its light (lime 4), M its shade (lime 1), v the middle (lime 3),
## s the stem (lime 1).
const CLOVER := ["....KK.KK....", "...KwLKLLK...", "...KLLLLMK...", ".KK.KLLMK.KK.", "KwLK.KLK.KLLK", "KLLLKLLLKLLLK",
	".KLLLLvLLLLK.", "KLLMKLLLKMLLK", "KLMK.KLK.KMLK", ".KK.KLLMKsKK.", "...KLLLLMKs..", "...KLLKLLK.s.", "....KK.KK..s."]


## M134.1: the clover at `s` px a cell, its top-left at x, y (13 x 13 cells).
static func clover(g: KitBuf, x: int, y: int, s := 1) -> void:
	var lm := KitArt.ramp("lime")
	_grid_s(g, CLOVER, {"K": KitArt.ink(), "L": lm[2], "w": lm[4], "M": lm[1], "v": lm[3], "s": lm[1]}, x, y, s)


## M74: the infinity mark (11 x 5 cells) and the prototype tape's 3 x 5 letters.
const INFINITY := [".XXX...XXX.", "X...X.X...X", "X....X....X", "X...X.X...X", ".XXX...XXX."]
const TAPE := {"V": ["X.X", "X.X", "X.X", "X.X", ".X."], "0": ["XXX", "X.X", "X.X", "X.X", "XXX"], ".": [".", ".", ".", ".", "X"],
	"1": [".X.", "XX.", ".X.", ".X.", "XXX"]}
## M74: the six bullet mods' 7 x 7 icons (CardBullets.IDS).
const MOD_ICONS := {
	"pierce": ["", "...g...", "...g.X.", "XXXgXXX", "...g.X.", "...g...", ""],
	"ricochet": ["", ".....XX", "c...X.X", ".c.X...", "..X....", "ggggggg", ""],
	"split": ["", "....XX.", "...X...", "ccXXXXX", "...X...", "....XX.", ""],
	"explosive": ["o.....o", ".o.o.o.", "XXXwo..", "XXwwwo.", "XXXwo..", ".o.o.o.", "o.....o"],
	"chain": ["cc.....", "cc.XX..", "..XX...", ".XXXX..", "...XX..", "..XX.cc", ".....cc"],
	"big_mag": [".XXX...", ".ooo.m.", ".XXXmmm", ".ooo.m.", ".XXX...", ".ooo...", ".XXX..."],
}


static func tag_ramp(tag: String) -> Array:
	return KitArt.ramp(String(TAGS.get(tag, "gold")))


# --- small parts -------------------------------------------------------------------------------

static func _plate_c(g: KitBuf, x: int, y: int, w: int, h: int, base: Color, hi: Color, lo: Color, mid: Color) -> void:
	g.rect(x + 1, y, w - 2, h, KitArt.ink()).rect(x, y + 1, w, h - 2, KitArt.ink())
	g.rect(x + 1, y + 1, w - 2, h - 2, base).rect(x + 1, y + 1, w - 2, 1, hi).rect(x + 1, y + 1, 1, h - 2, mid)
	g.rect(x + 1, y + h - 2, w - 2, 1, lo).rect(x + w - 2, y + 1, 1, h - 2, lo)


static func _plate(g: KitBuf, x: int, y: int, w: int, h: int, r: Array) -> void:
	_plate_c(g, x, y, w, h, r[2], r[4], r[1], r[3])


## `flat` (M82): no shade row under the top ink.
static func _lcd(g: KitBuf, x: int, y: int, w: int, h: int, flat := false) -> void:
	g.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("ink", 1))
	if not flat:
		g.rect(x + 1, y + 1, w - 2, 1, KitArt.c("ink", 0))


## Letter rows at `s` px a cell.
static func _grid_s(g: KitBuf, rows: Array, map: Dictionary, x: int, y: int, s: int) -> void:
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			if map.has(row[i]):
				g.rect(x + i * s, y + j * s, s, s, map[row[i]])


## A key cap (9 x 12) with its letter. M71c.1: the face is 7 x 9 so a 5 x 7 letter sits in its
## middle with a pixel of cap all round (it used to touch the cap's top).
const KEY := Vector2i(9, 12)
## M109.2: the module keys' caps, module id -> label ("SPACE", "Q", ...): CardGame writes it every
## tick, the widgets and the install plates draw it.
static var mod_keys := {}
## M114: the interact key's cap ("E" on QWERTY and AZERTY; the layout's letter at that spot): CardGame
## writes it from the input map at its boot, every "take / use" cap draws it.
static var use_key := "E"
const TOUCH_CAP := "TAP"   ## Mobile: use_key on a phone; key() draws it as a tap
const BUTTON_CAP := "BTN"  ## Mobile: a keyed module's cap on a phone: its round button on the screen, no key


static func mod_key(id: String, fallback: String) -> String:
	if fallback != "" and Mobile.is_mobile():
		return BUTTON_CAP   # a phone: never a key's name (a widget, an install or inspect plate)
	return String(mod_keys.get(id, fallback))


## A key cap. A label longer than a letter ("SPACE") is drawn as the space bar's bracket.
static func key(g: KitBuf, x: int, y: int, ch: String, lit: bool) -> void:
	g.rect(x, y, KEY.x, KEY.y, KitArt.ink()).rect(x + 1, y + 1, 7, 9, KitArt.c("gold", 4) if lit else KitArt.c("bone", 3)).rect(x + 1, y + 1, 7, 1, Color.WHITE)
	g.rect(x + 1, y + 10, 7, 1, KitArt.c("gold", 1) if lit else KitArt.c("bone", 1)).rect(x + 1, y + 9, 7, 1, KitArt.c("gold", 2) if lit else KitArt.c("bone", 2))
	if ch == BUTTON_CAP:   # a phone: the module's round button (TouchControls), not a keyboard key
		g.grid([".XXX.", "XXXXX", "XXXXX", "XXXXX", ".XXX."], {"X": KitArt.ink()}, x + 2, y + 3)
		g.grid(["XXX", "XXX", "XXX"], {"X": KitArt.c("cyan", 3)}, x + 3, y + 4)
		return
	if ch == TOUCH_CAP:   # a phone: a fingertip's ring in place of the key's letter
		g.grid([".XXX.", "X...X", "X.X.X", "X...X", ".XXX."], {"X": KitArt.ink()}, x + 2, y + 3)
		return
	if ch.length() > 1:
		g.rect(x + 2, y + 6, 5, 1, KitArt.ink()).put(x + 2, y + 5, KitArt.ink()).put(x + 6, y + 5, KitArt.ink())
		return
	var at := key_glyph_at(ch)
	KitArt.text(g, ch, x + at.x, y + at.y, KitArt.ink())


## Where a key cap's letter goes in the cap: centred on the 7 px face, a cap pixel above and
## below it (the small font's capitals and digits are 7 tall).
static func key_glyph_at(ch: String) -> Vector2i:
	return Vector2i(1 + (7 - KitArt.text_width(ch)) / 2, 2)


static func key_buf(ch: String, lit: bool) -> KitBuf:
	var g := KitBuf.new(KEY.x, KEY.y)
	key(g, 0, 0, ch, lit)
	return g


static func skull(g: KitBuf, x: int, y: int, col: Color) -> void:
	g.grid(SKULL, {"W": col, "k": KitArt.ink()}, x, y)


static func heart_icon(g: KitBuf, x: int, y: int, s := 1) -> void:
	_grid_s(g, [".XX.XX.", "XwXXXXX", "XXXXXXo", ".XXXXo.", "..XXo..", "...o..."],
			{"X": KitArt.c("red", 2), "w": KitArt.c("red", 4), "o": KitArt.c("red", 1)}, x, y, s)


static func screw(g: KitBuf, x: int, y: int) -> void:
	KitTower.screw(g, x, y)


## The 13 x 19 foil booster.
static func big_pack(g: KitBuf, x: int, y: int) -> void:
	var m := KitArt.ramp("magenta")
	g.rect(x, y, 13, 19, KitArt.ink()).rect(x + 1, y + 1, 11, 17, m[2]).rect(x + 1, y + 1, 11, 3, m[3]).rect(x + 1, y + 1, 1, 17, m[3]).rect(x + 1, y + 16, 11, 2, m[1])
	for k in 5:
		g.rect(x + 2 + k * 2, y + 2, 1, 1, m[1]).rect(x + 2 + k * 2, y + 16, 1, 1, m[0])
	g.rect(x + 6, y + 6, 1, 8, KitArt.c("gold", 4)).rect(x + 3, y + 9, 7, 2, KitArt.c("gold", 4)).rect(x + 6, y + 9, 1, 2, Color.WHITE).rect(x + 10, y + 5, 1, 9, m[1])


## A reel symbol at `s` px a cell (9 x 9 cells): 0 coin, 1 seven, 2 gem, 3 heart, 4 skull.
## M82 (v17 Lucky 7): `jackpot` draws the seven as the overclocked jackpot (the red body, its core
## lit lemon, one white specular pixel).
static func sym(g: KitBuf, k: int, x: int, y: int, s := 1, jackpot := false) -> void:
	match posmod(k, 5):
		0:
			# M82 (v17 batch 2): the coin family's reel size (COIN9), so every coin in the game is one family.
			_grid_s(g, COIN9, _coin_map(), x, y, s)
		1:
			if jackpot:
				_grid_s(g, [".XXXXXXX.", ".XwhhhhX.", ".XXXXXhX.", ".....XhX.", "....XhX..", "...XhX...", "..XhX....", "..XhX....", "..XXX...."],
						{"X": KitArt.c("red", 2), "h": KitArt.c("gold", 3), "w": Color.WHITE}, x, y, s)
			else:
				_grid_s(g, [".XXXXXXX.", ".XhhhhhX.", ".XXXXXhX.", ".....XhX.", "....XhX..", "...XhX...", "..XhX....", "..XhX....", "..XXX...."],
						{"X": KitArt.c("red", 2), "h": KitArt.c("red", 3)}, x, y, s)
		2:
			var m := KitArt.ramp("mint")
			_grid_s(g, ["....m....", "...mMm...", "..mMWMm..", ".mMWMMMm.", "mMMMMMMMd", ".mMMMMMd.", "..mMMMd..", "...mMd...", "....d...."],
					{"m": m[2], "M": m[3], "W": Color.WHITE, "d": m[1]}, x, y, s)
		3:
			heart_icon(g, x + s, y + 2 * s, s)
		_:
			_grid_s(g, SKULL, {"W": KitArt.c("ink", 2), "k": KitArt.c("bone", 4)}, x, y + s, s)


## M82 (v17): the coin family (an odd size, so a true centre column): a corner-cut dark-orange
## outline, a lemon rim on the top left, a white specular, the stamped centre, an orange shade.
const COIN7 := [".kkkkk.", "kHWYYMk", "kHYOYMk", "kYYOYOk", "kYYOYOk", "kMYYOOk", ".kkkkk."]
const COIN5 := [".kkk.", "kWYYk", "kYMOk", "kYYOk", ".kkk."]
## M82 (v17 batch 2): the reel coin (sym 0) and the Gold icon's coin, the same family.
const COIN9 := ["..kkkkk..", ".kHHHHMk.", "kHWYYYYMk", "kHYYOYYMk", "kHYYOYYMk", "kHYYOYYMk", "kMYYYYYOk", ".kMMMOOk.", "..kkkkk.."]
const COIN13 := ["....kkkkk....", "..kkHHHHMkk..", ".kHWHYYYYMMk.", ".kHWYYYYYYMk.", "kHHYYYOHYYYMk", "kHYYYYOHYYYMk", "kHYYYYOHYYYMk",
	"kHYYYYOHYYYOk", "kHYYYYOHYYYOk", ".kMYYYYYYYOk.", ".kMMYYYYYOOk.", "..kkMMMOOkk..", "....kkkkk...."]
static func coin(g: KitBuf, size: int, x: int, y: int) -> void:
	var rows: Array = COIN5 if size <= 5 else (COIN7 if size <= 7 else (COIN9 if size <= 9 else COIN13))
	g.grid(rows, _coin_map(), x, y)


static func _coin_map() -> Dictionary:
	var gd := KitArt.ramp("gold")
	return {"k": gd[0], "W": Color.WHITE, "H": gd[4], "Y": gd[3], "M": gd[2], "O": gd[1]}


## M82: 3 x 5 digits (the smallest readable numerals: the Shop's price tag).
const DIGITS3 := {"0": "####.##.##.####", "1": ".#.##..#..#.###", "2": "###..#####..###", "3": "###..####..####",
	"4": "#.##.####..#..#", "5": "####..###..####", "6": "####..####.####", "7": "###..#..#..#..#",
	"8": "####.#####.####", "9": "####.####..####"}
static func digits3(g: KitBuf, txt: String, x: int, y: int, col: Color) -> int:
	for ch in txt:
		var m: String = DIGITS3.get(ch, "")
		for i in m.length():
			if m[i] == "#":
				g.put(x + i % 3, y + i / 3, col)
		x += 4
	return txt.length() * 4 - 1


# --- chips -------------------------------------------------------------------------------------

## A module's 16 x 16 icon in its tag's ramp.
static func icon(id: String, tag: String) -> KitBuf:
	var r := tag_ramp(tag)
	var b := KitBuf.new(16, 16)
	if id == "lucky_7":
		# M134.1: the four-leaf clover (M77c's red seven, then M90's red horseshoe, before it).
		clover(b, 1, 1)
		return b
	if id == "gold":
		# M82 (v17 batch 2): the name and the icon match: a 13 px gold coin from the coin family (y 1..13:
		# 1 | 13 | 1 on the chip's screen), a sparkle on its free top-right rim (1 px clear of the screen).
		coin(b, 13, 1, 1)
		return b.grid([".W.", "WWW", ".W."], {"W": Color.WHITE}, 12, 1)
	if id == "infinite_ammo":
		# M82 (v17 batch 2, option A): the rings (module colour) 1 px up, four rounds in the HUD's pistol
		# colours (orange3 tip, gold4 | gold3 body, gold1 base), tips up: rings and rounds y 2..12.
		var rows: Array = ICONS[id]
		# M117.6 (owner: still glasses): a lying 8, the loops cross in a 3-row X (rows 2..8), rounds y 10..13;
		# M117.6b (owner: centre it): 14 wide at cols 1..14 (1 px each side), the X on the two middle columns.
		b.grid(rows.slice(0, 9), {"X": r[3], "x": r[2], "o": r[1], "w": r[4], "W": Color.WHITE}, 0, 0)
		var gd := KitArt.ramp("gold")
		for i in 4:
			var x := 1 + 4 * i
			b.rect(x, 10, 2, 1, KitArt.c("orange", 3)).rect(x, 11, 1, 2, gd[4]).rect(x + 1, 11, 1, 2, gd[3]).rect(x, 13, 2, 1, gd[1])
		return b
	if id == "booster":
		# M82 (v17 batch 2): the pack 1 row up (y 1..13: 1 | 13 | 1 on the chip's screen, off its lip).
		return b.grid(ICONS[id], {"X": r[3], "x": r[2], "o": r[1], "w": r[4], "W": Color.WHITE, "k": KitArt.ink()}, 0, 0)
	if ICONS.has(id):
		return b.grid(ICONS[id], {"X": r[3], "x": r[2], "o": r[1], "w": r[4], "W": Color.WHITE, "k": KitArt.ink()}, 0, 1)
	if KitMods.has(id):
		return KitMods.icon(id, r)   # M73
	if KitMods2.has(id):
		return KitMods2.icon(id, r)   # M75
	if KitPath.has(id):
		return KitPath.icon(id, r)   # M76
	if KitForge.has(id):
		return KitForge.icon(id, r)   # M77
	if KitMods3.has(id):
		return KitMods3.icon(id, r)   # M108
	if KitMods4.has(id):
		return KitMods4.icon(id, r)   # M109
	if KitMods5.has(id):
		return KitMods5.icon(id, r)   # M130
	if KitMods6.has(id):
		return KitMods6.icon(id, r)   # M132
	b.rect(4, 4, 8, 8, r[3]).rect(6, 6, 4, 4, Color.WHITE)
	return b


## A module's chip (22 x 26): the tag-coloured shell, its icon in the label window, the contacts.
## M74: `state` 0 a PROTOTYPE (a bare green dev board with a small "V0.1" tape strip in its
## corner: how a module is found, offered and sold), 1 the cased chip ("1.0"), 2 OVERCLOCKED.
## M74b: overclocked is the v14 mockup's design A (_chip_oc); `heat` is its heat line's step
## (0..7 rising over the die, -1 none: heat_phase gives it from the clock).
static func chip(id: String, tag: String, state := 0, heat := -1) -> KitBuf:
	if state <= 0:
		return _chip_proto(id, tag)
	if state >= 2:
		return _chip_oc(id, tag, heat)
	# Polish (owner 2026-12-15): the casing takes the module's own colour (KitStates.hue_ramp, as the
	# overclocked chip's casing and its widget's tubes do), so a chip keeps one colour from 1.0 to
	# OVERCLOCKED; it was the tag's colour (14 modules changed colour at the overclock). The icon
	# keeps its tag's ramp.
	var r := KitStates.hue_ramp(id, tag) if id != "" else tag_ramp(tag)
	var b := KitBuf.new(CHIP.x, CHIP.y)
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	b.rect(0, 0, 22, 22, r[2]).rect(0, 0, 22, 1, r[4]).rect(0, 0, 1, 22, r[3]).rect(1, 1, 20, 1, r[3]).rect(21, 1, 1, 21, r[1]).rect(1, 21, 21, 1, r[1]).rect(20, 2, 1, 19, r[1])
	for p: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(21, 0), Vector2i(20, 0), Vector2i(21, 1)]:
		b.put(p.x, p.y, KitBuf.CLEAR)
	b.put(1, 1, r[4]).put(20, 1, r[2])
	b.rect(2, 2, 18, 18, k).rect(3, 3, 16, 16, KitArt.c("ink", 1)).rect(3, 18, 16, 1, KitArt.c("ink", 2))
	b.blit(icon(id, tag), 3, 3)
	b.rect(1, 22, 20, 4, KitArt.c("ink", 2)).rect(1, 22, 20, 1, k)
	for i in 5:
		b.rect(2 + i * 4, 23, 2, 3, gd[3]).put(2 + i * 4, 23, gd[4]).put(3 + i * 4, 25, gd[1])
	b.put(0, 25, KitBuf.CLEAR).put(21, 25, KitBuf.CLEAR).rect(0, 22, 1, 3, KitArt.c("ink", 3))
	return b


## M85 (PLAN 0.18): the mascot's UPGRADE chip (no module: dropped on a module, it goes one state
## up). The 1.0 chip's body and gold contacts, call for call, in lime (the casing every chip wears in
## its tag's ramp), its screen a white up-arrow over a gold "+1". Same size as a module chip.
const UPGRADE_ICON := ["", ".......WW", "......WWWW", ".....WWWWWW", "....WWWWWWWW", "...LLLWWWWLLL", "......WWWW", "......WWWW",
	"......LLLL", "", "....g.....g", "...ggg...gg", "....g.....g", "..........g", ".........ggg"]


static func upgrade_chip() -> KitBuf:
	var r := KitArt.ramp("lime")
	var b := KitBuf.new(CHIP.x, CHIP.y)
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	b.rect(0, 0, 22, 22, r[2]).rect(0, 0, 22, 1, r[4]).rect(0, 0, 1, 22, r[3]).rect(1, 1, 20, 1, r[3]).rect(21, 1, 1, 21, r[1]).rect(1, 21, 21, 1, r[1]).rect(20, 2, 1, 19, r[1])
	for p: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(21, 0), Vector2i(20, 0), Vector2i(21, 1)]:
		b.put(p.x, p.y, KitBuf.CLEAR)
	b.put(1, 1, r[4]).put(20, 1, r[2])
	b.rect(2, 2, 18, 18, k).rect(3, 3, 16, 16, KitArt.c("ink", 1)).rect(3, 18, 16, 1, KitArt.c("ink", 2))
	var cols := {"W": Color.WHITE, "L": r[3], "g": gd[4]}
	for j in UPGRADE_ICON.size():
		var row := String(UPGRADE_ICON[j])
		for i in row.length():
			if cols.has(row[i]):
				b.put(3 + i, 3 + j, cols[row[i]])
	b.rect(1, 22, 20, 4, KitArt.c("ink", 2)).rect(1, 22, 20, 1, k)
	for i in 5:
		b.rect(2 + i * 4, 23, 2, 3, gd[3]).put(2 + i * 4, 23, gd[4]).put(3 + i * 4, 25, gd[1])
	b.put(0, 25, KitBuf.CLEAR).put(21, 25, KitBuf.CLEAR).rect(0, 22, 1, 3, KitArt.c("ink", 3))
	return b


## The 8 fps step of an overclocked chip's heat line at `msec` (0..7 rising over the die, then
## eight steps of nothing: "now and then"); `salt` shifts chips apart. The caller passes -1
## instead under reduce_flashing.
## M82 (v17 batch 2, the one OC chip rule): the heat line is gone (the tube and the gold comb carry
## the tier), so this is always -1; kept so the callers' cache keys stay put.
static func heat_phase(_msec: int, _salt := 0) -> int:
	return -1


## M74b: the overclocked chip, the v14 mockup's OVERCLOCK A: the 1.0 chip remapped to gold
## (casing and pins by brightness, the ink kept), the die window in the tag's colour behind the
## icon turned white-hot, a tag-coloured bezel round the die, a solid gold comb of contacts and
## a gold pin on each side every four rows. `heat` 0..7: a thin line in the tag's light colour
## climbs the die's window (-1: none).
## M74c (owner: "chip in module colour is better"): the casing, the die's bezel and the side pins
## are in the module's own colour (KitStates.colour), not gold; the comb of contacts stays gold.
## M82 (v17 batch 2, THE ONE OC CHIP RULE, all 24 chips): the casing, the bezel and the side pins take
## the tube colour (KitStates.hue_ramp: Shop, Path, Gold, Champion, Locked room, Timer gold; Crates
## orange; the others their module colour); the screen drops to ink1, flat (the heat line is gone:
## `_heat` is ignored); the icon keeps its 1.0 colours (no luminance-to-gold remap). The gold comb
## and the white corner glints stay.
static func _chip_oc(id: String, tag: String, _heat := -1) -> KitBuf:
	var gd := KitArt.ramp("gold")
	var cs := KitStates.hue_ramp(id, tag)
	var k := KitArt.ink()
	var src := chip(id, tag, 1)
	var bg1 := KitArt.c("ink", 1)
	var b := KitBuf.new(CHIP.x, CHIP.y)
	for y in CHIP.y:
		for x in CHIP.x:
			if not src.filled(x, y):
				continue
			var c := src.at(x, y)
			var lum := (c.r * 3.0 + c.g * 6.0 + c.b) / 10.0 * 255.0
			if x >= 3 and x < 19 and y >= 3 and y < 19:
				b.put(x, y, bg1 if y >= 18 or c.is_equal_approx(bg1) else c)
				continue
			if lum < 34.0:
				b.put(x, y, c)
			else:
				b.put(x, y, cs[1] if lum < 80.0 else (cs[2] if lum < 125.0 else (cs[3] if lum < 185.0 else cs[4])))
	# The die's bezel in the module's colour.
	b.rect(2, 2, 18, 1, cs[3]).rect(2, 2, 1, 17, cs[3]).rect(2, 18, 18, 1, cs[2]).rect(19, 2, 1, 17, cs[2]).rect(2, 2, 2, 1, Color.WHITE)
	# Gold contacts: a solid comb under it; a pin in the module's colour each side every four rows.
	b.rect(1, 21, 20, 1, k).rect(1, 22, 20, 4, gd[1])
	for i in 5:
		b.rect(1 + i * 4, 22, 3, 4, gd[3]).rect(1 + i * 4, 22, 2, 2, gd[4]).put(1 + i * 4, 22, Color.WHITE)
	for i in 5:
		b.rect(0, 2 + i * 4, 1, 3, k).put(0, 3 + i * 4, cs[4]).rect(21, 2 + i * 4, 1, 3, k).put(21, 3 + i * 4, cs[3])
	b.rect(1, 0, 3, 1, Color.WHITE).rect(0, 1, 1, 1, Color.WHITE)
	return b


## M74: a prototype's chip: the bare dev board. Green board, the icon on its dark die, solder
## pads down its left side, a red jumper at its corner, three copper pads for contacts. M74b: the
## paper tape "V0.1" is a small strip in the lower-left corner, under the die (the icon whole).
## M77c: redrawn after the v14 mockup's prototype (modules4.html, mod2_base.js `protoCanvas`), as
## far as 22 x 26 allows: one mint board down to the bottom row (no dark contact strip), the die a
## DIP package (18 wide, its 16 x 15 window holding the icon one row lower, four grey pins on each
## side), a thin red jumper wire looping round the top-right corner (was a 2 px block), a socketed
## orange LED with mint traces to the pads (was a gold square), gold pads on the board, ink nicks
## at two corners. The tape's two ink nicks beside the "1" are gone (owner: stray pixels).
static func _chip_proto(id: String, tag: String) -> KitBuf:
	var b := KitBuf.new(CHIP.x, CHIP.y)
	var m := KitArt.ramp("mint")
	var gd := KitArt.ramp("gold")
	var rd := KitArt.ramp("red")
	var k := KitArt.ink()
	b.rect(0, 0, 22, 26, m[1]).rect(0, 0, 22, 1, m[2]).rect(0, 0, 1, 26, m[2]).rect(0, 25, 22, 1, m[0]).rect(21, 0, 1, 26, m[0])
	b.put(21, 0, KitBuf.CLEAR).put(1, 1, k)
	# The die: a DIP package, its window the 1.0 chip's (the icon's rows 0..14, one row down).
	b.rect(2, 1, 18, 17, k).rect(3, 2, 16, 15, KitArt.c("ink", 1))
	var ic := icon(id, tag)
	for y in 15:
		for x in 16:
			if ic.filled(x, y):
				b.put(3 + x, 2 + y, ic.at(x, y))
	for j in 4:
		b.rect(2, 3 + j * 4, 1, 2, KitArt.c("grey", 4)).rect(19, 4 + j * 4, 1, 2, KitArt.c("grey", 3))
	# Exposed traces, the pads, the LED in its socket.
	b.rect(16, 18, 1, 5, m[3]).rect(20, 18, 1, 3, m[3]).rect(17, 22, 2, 1, m[3])
	for i in 5:
		b.rect(2 + i * 4, 23, 2, 3, gd[1]).rect(2 + i * 4, 23, 2, 1, gd[3])
	b.rect(17, 18, 4, 4, k).rect(18, 19, 2, 2, KitArt.c("orange", 4)).put(18, 19, Color.WHITE)
	# A jumper wire looping round the top-right corner (inside the board: the outline goes round it).
	for p: Vector2i in [Vector2i(19, 0), Vector2i(20, 0)]:
		b.put(p.x, p.y, rd[3])
	for p: Vector2i in [Vector2i(21, 1), Vector2i(21, 2), Vector2i(21, 3), Vector2i(21, 4), Vector2i(21, 5), Vector2i(21, 6), Vector2i(20, 7), Vector2i(20, 8)]:
		b.put(p.x, p.y, rd[2])
	# The tape: a small strip in the lower-left corner, under the die.
	b.rect(0, 17, 16, 9, k).rect(0, 18, 15, 7, KitArt.c("bone", 3)).rect(0, 24, 15, 1, KitArt.c("bone", 2))
	var x := 1
	for ch: String in ["V", "0", ".", "1"]:
		var rows: Array = TAPE[ch]
		b.grid(rows, {"X": k}, x, 19)
		x += String(rows[0]).length() + 1
	return b


## M74: a module's state as three small pips under its bay (13 x 4): one orange (a prototype),
## two mint ("1.0"), three gold (overclocked). `lit`: a blink frame (all white).
static func state_pips(state: int, lit := false) -> KitBuf:
	var g := KitBuf.new(13, 4)
	var k := KitArt.ink()
	var on: Color = [KitArt.c("orange", 3), KitArt.c("mint", 3), KitArt.c("gold", 4)][clampi(state, 0, 2)]
	g.rect(0, 0, 13, 4, k)
	for i in 3:
		g.rect(1 + i * 4, 1, 3, 2, (Color.WHITE if lit else on) if i <= state else KitArt.c("ink", 2))
	return g


## M74: a bullet mod's small tile (9 x 9): its 7 x 7 icon in a silver or gold frame (a weapon
## card's corner on the tower).
static func mod_tile(id: String, gold: bool) -> KitBuf:
	var g := KitBuf.new(9, 9)
	var f := KitArt.ramp("gold") if gold else KitArt.ramp("grey")
	g.rect(0, 0, 9, 9, f[3]).rect(0, 0, 9, 1, f[4]).rect(0, 8, 9, 1, f[2]).rect(1, 1, 7, 7, KitArt.c("brick", 0) if gold else KitArt.c("ink", 1))
	_mod_icon(g, id, 1, 1)
	return g


static func _mod_icon(g: KitBuf, id: String, x: int, y: int) -> void:
	g.grid(MOD_ICONS.get(id, ["", "", "..XXX..", "..XXX..", "..XXX.."]), {"X": KitArt.c("bone", 4), "c": KitArt.c("cyan", 3), "o": KitArt.c("orange", 3),
		"w": Color.WHITE, "g": KitArt.c("grey", 3), "m": KitArt.c("mint", 3)}, x, y)


## M74: a bullet-mod card as it lies on the floor (13 x 17): the icon in its window, a silver
## frame with one slot, or a gold frame with three studs (a stronger roll of the same mod).
static func mod_card(id: String, gold: bool) -> KitBuf:
	var g := KitBuf.new(13, 17)
	var f := KitArt.ramp("gold") if gold else KitArt.ramp("grey")
	var k := KitArt.ink()
	g.rect(0, 0, 13, 17, f[3]).rect(0, 0, 13, 1, Color.WHITE if not gold else f[4]).rect(0, 0, 1, 17, f[4]).rect(12, 1, 1, 16, f[2]).rect(1, 16, 12, 1, f[2])
	g.rect(1, 1, 11, 11, k).rect(2, 2, 9, 9, KitArt.c("brick", 0) if gold else KitArt.c("ink", 1))
	_mod_icon(g, id, 3, 3)
	g.rect(2, 13, 9, 2, f[2] if not gold else f[1])
	if gold:
		for i in 3:
			g.rect(3 + i * 3, 13, 1, 2, Color.WHITE)
	else:
		g.rect(5, 13, 3, 2, k)
	return g


## M74 (Infinite ammo): what a weapon card's rounds tray shows while nothing is spent (36 x 8):
## the belt's rounds and the infinity mark.
static func endless_tray() -> KitBuf:
	var g := KitBuf.new(36, 8)
	var gd := KitArt.ramp("gold")
	g.rect(0, 0, 36, 8, KitArt.c("ink", 1))
	for x: int in [1, 6, 27, 32]:
		g.rect(x, 1, 3, 6, gd[2]).rect(x, 1, 1, 6, gd[4]).rect(x, 1, 3, 2, KitArt.c("orange", 3))
	g.grid(INFINITY, {"X": Color.WHITE}, 12, 2)
	return g


## A bay (28 x 32, in a 34 x 38 buffer with 3 px around it) holding a chip `lift` px above its
## seat (0: seated; the slot-in and the eject move it), with the front lip over it. `mark`:
## "" none, "hl" (the swap's chosen bay: white corners), "swap" (a bay that could be chosen).
## M74: `state` is the chip's (KitCard.chip).
static func bay_with_chip(id: String, tag: String, n: int, lift: int, mark := "", blink := false, state := 0, heat := -1) -> KitBuf:
	var g := KitBuf.new(34, 38 + 8)
	var x := 3
	var y := 3 + 8
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(x + 1, y, 26, 32, k).rect(x, y + 1, 28, 30, k)
	g.rect(x + 1, y + 1, 26, 30, gd[1]).rect(x + 1, y + 1, 26, 1, gd[3]).rect(x + 1, y + 1, 1, 30, gd[2]).rect(x + 2, y + 30, 25, 1, gd[0]).rect(x + 26, y + 2, 1, 29, gd[0])
	g.rect(x + 2, y + 2, 24, 27, k).rect(x + 3, y + 3, 22, 25, KitArt.c("ink", 0))
	if id != "":
		g.blit(chip(id, tag, state, heat), x + 3, y + 2 - lift)
	g.rect(x + 1, y + 27, 26, 4, k).rect(x + 2, y + 28, 24, 2, gd[2]).rect(x + 2, y + 28, 24, 1, gd[4])
	if id != "" and state >= 2 and lift == 0:
		# M82 (v17 section 12): the overclocked chip's gold comb runs down to the lip (its last row sits
		# on the lip's ink row, so no dark line between them).
		var cb := chip(id, tag, state, heat)
		for i in range(1, CHIP.x - 1):
			if cb.filled(i, CHIP.y - 1):
				g.put(x + 3 + i, y + 27, cb.at(i, CHIP.y - 1))
	for i in n + 1:
		g.rect(x + 3 + i * 2, y + 29, 1, 1, k)
	g.rect(x + 20, y + 28, 5, 2, k).rect(x + 21, y + 28, 3, 1, tag_ramp(tag)[3] if id != "" else KitArt.c("mint", 1))
	if mark == "swap":
		var c: Color = Color.WHITE if blink else gd[4]
		var q := [[x - 2, y - 2], [x + 23, y - 2], [x - 2, y + 27], [x + 23, y + 27]]
		for i in 4:
			g.rect(q[i][0], q[i][1], 7, 7, k).rect(q[i][0] + (4 if i % 2 else 1), q[i][1] + 1, 2, 5, c).rect(q[i][0] + 1, q[i][1] + (4 if i > 1 else 1), 5, 2, c)
	elif mark == "hl":
		var c := Color.WHITE
		g.rect(x - 2, y - 2, 6, 1, c).rect(x - 2, y - 2, 1, 6, c).rect(x + 24, y - 2, 6, 1, c).rect(x + 29, y - 2, 1, 6, c)
		g.rect(x - 2, y + 33, 6, 1, c).rect(x - 2, y + 28, 1, 6, c).rect(x + 24, y + 33, 6, 1, c).rect(x + 29, y + 28, 1, 6, c)
	return g


const BAY_PAD := Vector2i(3, 11)   ## where the bay's corner sits in bay_with_chip's buffer


# --- the widgets -------------------------------------------------------------------------------

## A module's widget at time t (seconds), from its state. Unknown ids get a blank plate.
## M74c: `state` is the module's (0 the breadboard, 1 today's widget, 2 liquid-cooled: KitStates);
## `anim` false (reduce_flashing): the overclock's scan line stays off.
static func widget(id: String, s: Dictionary, t: float, state := 1, anim := true) -> KitBuf:
	if id in KitStates.BY_LEVEL and not s.has("level"):
		s = s.duplicate()
		s["level"] = state   # M82: a widget drawn per state (Lucky 7) follows the state asked for
	if not anim and not s.has("still"):
		s = s.duplicate()
		s["still"] = true    # M82 batch 2: reduce_flashing freezes the widgets' own motion (bobs, chases)
	var g := _widget_1(id, s, t)
	if state != 1:
		g = KitStates.dress(id, g, s, t, state, anim)
	if bool(s.get("asleep", false)):
		# M73: a dash-replacing module that does not own the dash key (M78a: one higher on the tower does).
		g.tint(0, 0, WW, WH, KitArt.alpha(KitArt.c("ink", 0), 0.6))
	return g


static func _widget_1(id: String, s: Dictionary, t: float) -> KitBuf:
	var g := KitBuf.new(WW, WH)
	match id:
		"booster":
			_booster(g, s, t)
		"level_up":
			_level_up(g, s, t)
		"time_reload":
			_time_reload(g, s, t)
		"slow_motion":
			_slow_motion(g, s, t)
		"gold":
			_gold(g, s, t)
		"anticipation":
			_anticipation(g, s, t)
		"infinite_ammo":
			_infinite_ammo(g, s, t)
		"lucky_7":
			_lucky_7(g, s, t)
		_:
			if KitMods.has(id):
				KitMods.widget(g, id, s, t)   # M73: the second batch
			elif KitMods2.has(id):
				KitMods2.widget(g, id, s, t)   # M75: the third batch
			elif KitPath.has(id):
				KitPath.widget(g, id, s, t)   # M76
			elif KitForge.has(id):
				KitForge.widget(g, id, s, t)   # M77
			elif KitMods3.has(id):
				KitMods3.widget(g, id, s, t)   # M108
			elif KitMods4.has(id):
				KitMods4.widget(g, id, s, t)   # M109
			elif KitMods5.has(id):
				KitMods5.widget(g, id, s, t)   # M130
			elif KitMods6.has(id):
				KitMods6.widget(g, id, s, t)   # M132
			else:
				_plate(g, 0, 0, WW, WH, KitArt.ramp("grey"))
	_margin_fix(g, id)
	return g


## M82 (v17 spacing grid, margin_audit.md section 3): content that touched the 1 px inset ring (the
## overclocked widget's tube sits right outside it) moves into the content box x 3..60, y 3..40.
## Ported move for move from the mockup's MFIX table; Anticipation's radar, Crates' reel and the
## Bank's cells are redrawn smaller where they are drawn.
static func _margin_fix(g: KitBuf, id: String) -> void:
	match id:
		"anticipation":
			var bs := KitArt.c("bone", 2)
			_mv(g, 45, 4, 15, 35, 0, -1, bs)   # the alarm column up 1 (y 3..37)
			_mv(g, 44, 39, 3, 3, 0, -1, bs)    # screws to row 38
			_mv(g, 58, 39, 3, 3, 0, -1, bs)
		"auto_fire":
			var bs := KitArt.c("cyan", 0)
			_mv(g, 58, 4, 4, 4, -1, 0, bs)     # corner lamps x 57..60
			_mv(g, 58, 36, 4, 4, -1, 0, bs)
		"champion":
			g.rect(17, 2, 4, 1, KitArt.c("red", 2))   # the hanger starts on row 3
		"crates":
			var bs := KitArt.c("gold", 2)
			_mv(g, 42, 37, 3, 3, 0, 1, bs)     # screws to row 38
			_mv(g, 58, 37, 3, 3, 0, 1, bs)
		"swarm":
			var bs := KitArt.c("red", 0)
			_mv(g, 50, 4, 12, 19, -1, 0, bs)   # the counter x 49..60
			_mv(g, 58, 37, 3, 3, 0, 1, bs)     # the screw to row 38
		"timer":
			var bs := KitArt.c("bone", 2)
			g.rect(59, 36, 2, 2, bs)           # the stray 2 x 2
			_mv(g, 4, 35, 54, 5, 1, 0, bs)     # 11 cells x 5..58: 2 | 54 | 2
		# Batch 2: the seven small alignment fixes (margin_audit.md B2.6; Level-up, Gold, Booster and
		# Infinite ammo are redrawn on the grid).
		"flask":
			var bs := KitArt.c("violet", 0)
			_mv(g, 50, 36, 3, 3, 0, 2, bs)     # screws (50, 38) (58, 38)
			_mv(g, 57, 36, 3, 3, 1, 2, bs)
		"quick_draw":
			var bs := KitArt.c("cyan", 0)
			_mv(g, 39, 4, 21, 29, 1, -1, bs)   # the right column x 40..60 from y 3
			_mv(g, 41, 37, 3, 3, -1, 1, bs)    # screws (40, 38) (58, 38)
			_mv(g, 56, 37, 3, 3, 2, 1, bs)
		"teleport":
			var bs := KitArt.c("lime", 0)
			_mv(g, 4, 33, 38, 8, -1, 0, bs)    # cells at x 3 + 13i
			_mv(g, 46, 36, 3, 3, -1, 2, bs)    # screws (45, 38) (58, 38)
			_mv(g, 57, 36, 3, 3, 1, 2, bs)
		"path":
			var bs := KitArt.c("bone", 2)
			_mv(g, 4, 34, 32, 4, -1, 0, bs)    # the LEDs from x 3
			g.rect(52, 37, 3, 3, bs)           # the lone screw goes
		"grapple":
			_mv(g, 50, 35, 10, 4, 1, 0, KitArt.c("lime", 0))   # the LEDs x 51..54 / 57..60
		"time_reload":
			var bs := KitArt.c("cyan", 0)
			_mv(g, 4, 3, 41, 13, -1, 0, bs)    # the rounds at x 3 + 7i
			_mv(g, 50, 3, 9, 12, 2, 0, bs)     # the R key x 52..60
		"slow_motion":
			_mv(g, 4, 3, 24, 38, -1, 0, KitArt.c("violet", 0))   # the hourglass from x 3


## Moves a block of a widget by (dx, dy), its old place filled with `fill` (the plate).
static func _mv(g: KitBuf, x: int, y: int, w: int, h: int, dx: int, dy: int, fill: Color) -> void:
	var t := g.img.get_region(Rect2i(x, y, w, h))
	g.rect(x, y, w, h, fill)
	g.img.blend_rect(t, Rect2i(0, 0, w, h), Vector2i(x + dx, y + dy))


## The widget powered down (an eject, the swap's "lose"): dimmed, with a red dashed edge if lost.
static func widget_off(id: String, s: Dictionary, lose: bool, state := 1) -> KitBuf:
	var g := widget(id, s, 0.0, state, false)
	g.tint(0, 0, WW, WH, KitArt.alpha(KitArt.c("ink", 0), 0.45 if lose else 0.66))
	if lose:
		var r := KitArt.c("red", 3)
		for i in range(0, WW, 4):
			g.rect(i, 0, 2, 1, r).rect(i + 1, WH - 1, 2, 1, r)
		for i in range(0, WH, 4):
			g.rect(0, i, 1, 2, r).rect(WW - 1, i + 1, 1, 2, r)
	return g


## M74. INFINITE AMMO: an endless belt of rounds round a dark glass, the infinity mark in its
## middle, the fire-rate bar under it. s: fire (the belt runs), ramp (0..1, overclocked), hot
## (hot rounds left: the mark glows), slow (a prototype: the red lamp).
## M82 (v17 batch 2, margin_audit B2.5): the glass x 3..60, y 3..31 (GAP-S 3 to the bar), the belts
## 1 px off its shade row and floor, the mark between them; the fire-rate bar x 3..48 shows the state:
## 0.5x..2.0x over its 44 px interior, flush with its ink, a white tick at 1.0x (x 19), the part over
## 1.0 orange (hot); 1.0 adds the scale (2-row marks every 0.25x). The lamps centred on the bar rows,
## x 52..55 / 57..60. s: rate (the fire rate's multiplier; else from slow / ramp), level.
static func _infinite_ammo(g: KitBuf, s: Dictionary, t: float) -> void:
	var cy := KitArt.ramp("cyan")
	var o := KitArt.ramp("orange")
	var k := KitArt.ink()
	var fire := bool(s.get("fire", false))
	var slow := bool(s.get("slow", false))
	var lv := int(s.get("level", 1))
	var rate := float(s.get("rate", 0.8 if slow else 1.0 + 0.8 * clampf(float(s.get("ramp", 0.0)), 0.0, 1.0)))
	_plate_c(g, 0, 0, WW, WH, cy[0], cy[2], KitArt.plate_lo(cy), cy[1])
	_box(g, 3, 3, 58, 29, KitArt.c("ink", 1), KitArt.c("ink", 0))
	var sh := 0 if bool(s.get("still", false)) else floori(t * (14.0 if fire else 2.0)) % 6
	for i in range(-1, 11):
		_belt_round(g, 5 + 6 * i - sh, 6, true)
		_belt_round(g, 8 + 6 * i + sh, 26, false)
	var mark: Color = o[4] if int(s.get("hot", 0)) > 0 else Color.WHITE
	_grid_s(g, INFINITY, {"X": k}, 22, 14, 2)
	_grid_s(g, INFINITY, {"X": mark}, 21, 13, 2)
	_box(g, 3, 35, 46, 6, KitArt.c("ink", 1))
	var px := clampi(roundi((rate - 0.5) / 1.5 * 44.0), 0, 44)
	var base := 15
	g.rect(4, 36, mini(px, base), 4, cy[3]).rect(4, 36, mini(px, base), 1, cy[4])
	if px > base:
		g.rect(4 + base, 36, px - base, 4, o[3]).rect(4 + base, 36, px - base, 1, o[4])
	if lv > 0:
		for tx: int in [11, 26, 33, 41]:
			g.rect(tx, 38, 1, 2, KitArt.c("ink", 3) if tx >= 4 + px else (cy[1] if tx < 4 + base else o[1]))
	g.rect(4 + base, 36, 1, 4, Color.WHITE)
	KitTower._led(g, 53, 37, KitArt.ramp("red"), rate < 1.0)
	KitTower._led(g, 58, 37, KitArt.ramp("lime"), true)


## A belt's round (3 x 4), clipped to the glass (x 4..59): orange3 tip, gold4 | gold3 body.
static func _belt_round(g: KitBuf, x: int, y: int, up: bool) -> void:
	var gd := KitArt.ramp("gold")
	for j in 4:
		var tip := j == 0 if up else j == 3
		for i in 3:
			if x + i < 4 or x + i > 59:
				continue
			g.put(x + i, y + j, KitArt.c("orange", 3) if tip else (gd[4] if i == 0 else gd[3]))


## A box: an ink rim round `fill`, a `shade` row under its top (the v17 batch-2 panels).
static func _box(g: KitBuf, x: int, y: int, w: int, h: int, fill: Color, shade: Variant = null) -> void:
	g.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, fill)
	if shade != null:
		g.rect(x + 1, y + 1, w - 2, 1, shade)


## M82 (v17 batch 2): seven segments with closed corners (the Bank balance and the Level-up drum: one
## seg style, no ghost segments), stroke `th` in a w x h cell.
static func seg_c(g: KitBuf, ch: String, x: int, y: int, w: int, h: int, th: int, col: Color) -> void:
	var m := (h - th) / 2
	var on: String = "g" if ch == "-" else String(KitArt.SEG.get(ch, ""))
	for key in on:
		match key:
			"a":
				g.rect(x, y, w, th, col)
			"g":
				g.rect(x, y + m, w, th, col)
			"d":
				g.rect(x, y + h - th, w, th, col)
			"f":
				g.rect(x, y, th, m + th, col)
			"b":
				g.rect(x + w - th, y, th, m + th, col)
			"e":
				g.rect(x, y + m, th, h - m, col)
			"c":
				g.rect(x + w - th, y + m, th, h - m, col)


## M74. LUCKY 7. s: blink (it just improved a draw: the window's rim blinks once), level (the
## module's state). M82 (v17 HUD polish): each tier shows its rule. PROTOTYPE (rolls twice, keeps
## the best): one reel with the big seven, the strip's coin and skull peeking above and below, an
## "x2" plate and a coin slot. 1.0 (never the skull): three reels in a cabinet, the payline with
## its pins, the "x2" badge and the struck-out skull, the lever. OVERCLOCKED (always the jackpot):
## 7 7 7 on the line (the jackpot seven), the payline white, a gold knob.
const SKULL5 := [".###.", "#####", "#.#.#", "#####", ".#.#."]
const X3 := ["#.#", ".#.", "#.#"]


static func _lucky_7(g: KitBuf, s: Dictionary, t: float) -> void:
	var gd := KitArt.ramp("gold")
	var rd := KitArt.ramp("red")
	var bn := KitArt.ramp("bone")
	var k := KitArt.ink()
	var lv := int(s.get("level", 1))
	var on := bool(s.get("blink", false)) and floori(t * 10) % 2 == 0
	_plate(g, 0, 0, WW, WH, gd)
	if lv <= 0:
		# One reel x 21..42, the seven at 2x; the strip's neighbours peek 2 px, faded.
		g.rect(21, 4, 22, 36, k)
		_reel_shade(g, 22, 41, 5, 38)
		_clip_blit(g, _sym_buf(0, 2, bn[3]), 23, -7, Rect2i(22, 5, 20, 34))
		_clip_blit(g, _sym_buf(4, 2, bn[3]), 23, 31, Rect2i(22, 5, 20, 34))
		g.blit(_sym_buf(1, 2), 23, 13)
		if on:
			_rim(g, 21, 4, 22, 36)
		# The "x2" plate (left bay) and the coin slot (right bay), 1 | 16 | 1 each.
		for px: int in [4, 44]:
			g.rect(px, 16, 16, 11, k).rect(px + 1, 17, 14, 9, bn[3]).rect(px + 1, 17, 14, 1, bn[4]).rect(px + 1, 25, 14, 1, bn[2])
		g.grid(X3, {"#": KitArt.c("ink", 2)}, 8, 21)
		digits3(g, "2", 13, 19, KitArt.c("ink", 2))
		g.grid([".kkkk.", "kHWYYk", "kYYYOk"], {"k": gd[0], "H": gd[4], "W": Color.WHITE, "Y": gd[3], "O": gd[2]}, 49, 18)
		g.rect(47, 21, 10, 3, k).rect(48, 22, 8, 1, KitArt.c("ink", 1)).rect(49, 22, 6, 1, gd[1]).rect(47, 24, 10, 1, bn[4])
		return
	# Three reels 11 wide sharing 1 px ink dividers: the window x 13..49, y 4..39.
	g.rect(13, 4, 37, 36, k)
	var oc := lv >= 2
	var rx: Array[int] = [14, 26, 38]
	var top: Array = [2, 3, 2] if oc else [3, 0, 1]
	var mid: Array = [1, 1, 1] if oc else [0, 1, 2]
	var bot: Array = [3, 2, 3] if oc else [2, 3, 0]
	var fade: Color = (bn[2] as Color).lerp(bn[3], 0.3)
	for i in 3:
		_reel_shade(g, rx[i], rx[i] + 10, 5, 38)
		_clip_blit(g, _sym_buf(top[i], 1, fade, false, 0.45), rx[i] + 1, 6, Rect2i(rx[i], 5, 11, 34))
		_clip_blit(g, _sym_buf(bot[i], 1, fade, false, 0.45), rx[i] + 1, 29, Rect2i(rx[i], 5, 11, 34))
		# The payline symbol and its 1 px drop shadow.
		var sb := _sym_buf(mid[i], 1, null, oc)
		g.blit(sb.mapped(func(_c: Color, _x: int, _y: int) -> Color: return bn[2]), rx[i] + 1, 18)
		g.blit(sb, rx[i] + 1, 17)
	if on:
		_rim(g, 13, 4, 37, 36)
	# The payline (row 21): ticks at each reel's edges and the pins outside.
	var pl: Color = Color.WHITE if oc else rd[3]
	for i in 3:
		g.put(rx[i], 21, pl).put(rx[i] + 10, 21, pl)
	g.rect(10, 20, 1, 3, pl).put(11, 21, pl).rect(52, 20, 1, 3, pl).put(51, 21, pl)
	# The rules so far, badges sharing the window's ink column (x 3..13): "x2", the skull struck out.
	g.rect(3, 6, 11, 11, k).rect(4, 7, 9, 9, bn[3]).rect(4, 7, 9, 1, bn[4]).rect(4, 15, 9, 1, bn[2])
	g.grid(X3, {"#": KitArt.c("ink", 2)}, 5, 11)
	digits3(g, "2", 9, 9, KitArt.c("ink", 2))
	g.rect(3, 26, 11, 11, k).rect(4, 27, 9, 9, KitArt.c("ink", 1))
	g.grid(SKULL5, {"#": bn[3]}, 6, 29)
	for i in 7:
		g.put(5 + i, 34 - i, rd[3])
	# The lever (x 55..60, y 6..36 like the badges).
	var knob: Color = gd[3] if oc else rd[2]
	var knob_lo: Color = gd[1] if oc else rd[1]
	g.rect(55, 6, 6, 6, k).rect(56, 7, 4, 4, knob).rect(56, 10, 4, 1, knob_lo).put(56, 7, Color.WHITE)
	g.put(55, 6, gd[2]).put(60, 6, gd[2]).put(55, 11, gd[2]).put(60, 11, gd[2])
	g.rect(57, 12, 2, 20, k).rect(57, 12, 1, 20, KitArt.c("grey", 3))
	g.rect(55, 32, 6, 5, k).rect(56, 33, 4, 3, KitArt.c("grey", 3)).rect(56, 35, 4, 1, KitArt.c("grey", 1))


## A reel's face as a cylinder: darker rows at its top and bottom.
static func _reel_shade(g: KitBuf, x0: int, x1: int, y0: int, y1: int) -> void:
	var bn := KitArt.ramp("bone")
	for y in range(y0, y1 + 1):
		var d := mini(y - y0, y1 - y)
		g.rect(x0, y, x1 - x0 + 1, 1, bn[2] if d < 2 else (bn[3] if d < 4 else bn[4]))


## A reel symbol in its own buffer; `dim` fades it toward the reel (55 %, then `more` again).
static func _sym_buf(kind: int, s: int, dim: Variant = null, jackpot := false, more := 0.0) -> KitBuf:
	var b := KitBuf.new(9 * s, 9 * s)
	sym(b, kind, 0, 0, s, jackpot)
	if dim == null:
		return b
	var d: Color = dim
	return b.mapped(func(c: Color, _x: int, _y: int) -> Color:
		var o := c.lerp(d, 0.55)
		return o.lerp(d, more) if more > 0.0 else o)


## `src` laid at (x, y), only inside `clip`.
static func _clip_blit(g: KitBuf, src: KitBuf, x: int, y: int, clip: Rect2i) -> void:
	for j in src.h:
		for i in src.w:
			var c := src.at(i, j)
			if c.a > 0.0 and clip.has_point(Vector2i(x + i, y + j)):
				g.put(x + i, y + j, c)


## The blink: the window's ink rim turns white for a frame.
static func _rim(g: KitBuf, x: int, y: int, w: int, h: int) -> void:
	g.rect(x, y, w, 1, Color.WHITE).rect(x, y + h - 1, w, 1, Color.WHITE).rect(x, y, 1, h, Color.WHITE).rect(x + w - 1, y, 1, h, Color.WHITE)


## BOOSTER: a brass pack dispenser. s: packs (waiting), fill (0..1 toward the next).
## M82 (v17 batch 2): one layout in every state (the hand-made V0.1 board is gone): the window x 3..48,
## y 3..31; the cards peeking over the pack are the cards per pack (1 at the prototype, 2 from 1.0, the
## back one a ramp step darker; gold pips overclocked); the count a cream digit with an ink shadow on a
## dark box (ink3 at 0); the kill gauge steps one kill at a time onto marks at a 7 px pitch (x 11..39,
## ends 7 | 8); the right column x 52..60: skull, the two mod-slot sockets (the 2nd seated only when
## overclocked: 2 slots a gun), the F key on the gauge's bottom line. The bob goes down (reduce_flashing
## freezes it). s: packs, fill (0..1), level, still.
static func _booster(g: KitBuf, s: Dictionary, t: float) -> void:
	var gd := KitArt.ramp("gold")
	var mg := KitArt.ramp("magenta")
	var mn := KitArt.ramp("mint")
	var k := KitArt.ink()
	var n := int(s.get("packs", 0))
	var fill := clampf(float(s.get("fill", 0.0)), 0.0, 1.0)
	var lv := int(s.get("level", 1))
	var still := bool(s.get("still", false))
	_plate(g, 0, 0, WW, WH, gd)
	_box(g, 3, 3, 46, 29, KitArt.c("ink", 1), KitArt.c("ink", 0))
	var pk := KitBuf.new(15, 23)
	if lv <= 0:
		_pack_card(pk, 3, 0, false, false)
	else:
		_pack_card(pk, 0, 1, lv >= 2, true)
		_pack_card(pk, 6, 0, lv >= 2, false)
	big_pack(pk, 1, 4)
	if n <= 0:
		var dim := KitArt.c("ink", 1)
		pk = pk.mapped(func(c: Color, _x: int, _y: int) -> Color: return c.lerp(dim, 0.62))
	var bob := 1 if n > 0 and not still and floori(t * 2.0) % 2 == 0 else 0
	g.blit(pk, 12, 6 + bob)
	_box(g, 30, 14, 9, 11, KitArt.c("ink", 1))
	var num := str(mini(9, n))
	if n > 0:
		KitArt.text(g, num, 32, 17, k)
	KitArt.text(g, num, 32, 16, KitArt.c("bone", 4) if n > 0 else KitArt.c("ink", 3))
	# The kill gauge: a pack every 6 kills.
	_box(g, 3, 35, 46, 6, KitArt.c("ink", 1))
	var kills := roundi(6.0 * fill)
	var w := 44 if kills >= 6 else 7 * kills
	if w > 0:
		g.rect(4, 36, w, 4, mn[3]).rect(4, 36, w, 1, mn[4]).rect(4, 39, w, 1, mn[2])
	for i in range(1, 6):
		var tx := 4 + 7 * i
		g.rect(tx, 38, 1, 2, mn[1] if tx < 4 + w else KitArt.c("ink", 2))
	skull(g, 52, 3, KitArt.c("bone", 4))
	for i in 2:
		var sy := 13 + 7 * i
		_box(g, 52, sy, 9, 6, KitArt.c("ink", 1))
		if i == 0 or lv >= 2:
			g.rect(54, sy + 2, 5, 2, mg[2]).rect(54, sy + 2, 5, 1, mg[3]).put(54, sy + 2, Color.WHITE).rect(53, sy + 4, 7, 1, gd[2])
		else:
			g.grid([".#.", "###"], {"#": KitArt.c("ink", 3)}, 55, sy + 2)
	key(g, 52, 29, mod_key("booster", "SPACE"), n > 0 and (still or floori(t * 3) % 2 == 0))


## A card over the booster (9 x 8): `back` one ramp step darker (bone3 face, bone2 edge, no white
## corner), so 1 card against 2 reads at 1:1; a gold pip overclocked, else a magenta one.
static func _pack_card(g: KitBuf, x: int, y: int, gold: bool, back: bool) -> void:
	var bn := KitArt.ramp("bone")
	g.rect(x, y, 9, 8, KitArt.ink()).rect(x + 1, y + 1, 7, 7, bn[3] if back else bn[4]).rect(x + 7, y + 1, 1, 7, bn[2] if back else bn[3])
	if not back:
		g.put(x + 1, y + 1, Color.WHITE)
	g.grid([".#.", "###", ".#."], {"#": KitArt.c("gold", 2) if gold else KitArt.c("magenta", 2)}, x + 3, y + 2)


## LEVEL-UP: a heat bar and a level drum on a steel plate. s: xp (0..1), lv, pips (picks waiting).
## M82 (v17 batch 2): the state shows: the XP bar x 3..60, y 3..11 (ticks at a 7 px pitch, x 10..52;
## blocked: full, with a 5 x 5 lock on its fill at x 54..58); the level drum x 3..20 (a cylinder: rim
## rows, the gold lugs, a closed-corner seg digit); three chevrons x 24..37 = the levels waiting (bright
## orange; idle ink3 with a grey highlight climbing them; blocked dim orange, frozen); the state panel
## x 41..60: the rank cap as 6 pips (the 6th gold with a lemon ring: the gun's mechanic) and the bonus
## hearts (heart x N). s: xp, lv, pips (waiting), flash, blocked, cap, hearts, level, still.
const CHEV := ["...#...", "..###..", ".##.##.", "##...##"]
const LOCK5 := [".kkk.", ".k.k.", "kYYYk", "kYkYk", "kkkkk"]


static func _level_up(g: KitBuf, s: Dictionary, t: float) -> void:
	var o := KitArt.ramp("orange")
	var gy := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var cap := int(s.get("cap", [3, 5, 6][lv]))
	var hearts := int(s.get("hearts", lv + 1))
	var blocked := bool(s.get("blocked", false))
	var pips := int(s.get("pips", 0))
	var wait := clampi(maxi(pips, 1) if blocked else pips, 0, 3)
	var still := bool(s.get("still", false))
	_plate_c(g, 0, 0, WW, WH, gy[1], gy[3], gy[0], gy[2])
	# The XP bar.
	_box(g, 3, 3, 58, 9, KitArt.c("ink", 1))
	var w := roundi(56.0 * (1.0 if blocked else clampf(float(s.get("xp", 0.0)), 0.0, 1.0)))
	if w > 0:
		g.rect(4, 4, w, 7, o[3]).rect(4, 4, w, 1, o[4]).rect(4, 9, w, 2, o[2])
	if bool(s.get("flash", false)) and not still:
		g.rect(4, 4, 56, 7, Color.WHITE)   # a level was answered: the bar flashes white as it resets
	for i in range(1, 8):
		var tx := 3 + 7 * i
		g.rect(tx, 9, 1, 2, o[1] if tx < 4 + w else KitArt.c("ink", 2))
	if blocked:
		g.grid(LOCK5, {"k": k, "Y": gd[3]}, 54, 5)
	# The level drum.
	_box(g, 3, 15, 18, 26, (o[0] as Color).lerp(k, 0.45))
	var dk: Color = (o[0] as Color).lerp(k, 0.75)
	g.rect(4, 16, 16, 1, o[1]).rect(4, 17, 16, 1, dk).rect(4, 18, 16, 1, o[0])
	g.rect(4, 38, 16, 1, dk).rect(4, 39, 16, 1, o[1])
	for lx: int in [3, 19]:
		g.rect(lx, 26, 2, 4, gd[2]).rect(lx, 26, 2, 1, gd[4]).rect(lx, 27, 1, 2, gd[3])
	seg_c(g, str(int(s.get("lv", 1)) % 10), 7, 21, 10, 14, 2, o[4])
	for y in range(29, 35):
		for x in range(7, 17):
			if g.at(x, y).is_equal_approx(o[4]):
				g.put(x, y, o[3])
	# The chevrons: the levels waiting, bottom up.
	for i in 3:
		var cy := 33 - 9 * i
		var lit := i < wait
		var trav := not lit and not still and not blocked and floori(t * 8.0 / 3.0) % 4 == i
		var c: Color = (o[1] if blocked else o[3]) if lit else KitArt.c("ink", 3)
		var hi: Color = (o[2] if blocked else o[4]) if lit else (gy[3] if trav else KitArt.c("ink", 4))
		for j in 4:
			var row: String = CHEV[j]
			for q in 7:
				if row[q] == "#":
					g.rect(24 + 2 * q, cy + 2 * j, 2, 2, c).rect(24 + 2 * q, cy + 2 * j, 2, 1, hi)
	# The state panel: the rank cap, the bonus hearts.
	_box(g, 41, 15, 20, 26, KitArt.c("ink", 1))
	for i in 6:
		_rank_pip(g, 43 + 6 * (i % 3), 19 + 6 * (i / 3), ("gold" if i == 5 else "on") if i < cap else "off")
	_heart5(g, 43, 32)
	g.grid(["#.#", ".#.", "#.#"], {"#": KitArt.c("bone", 4)}, 50, 33)
	digits3(g, str(clampi(hearts, 0, 9)), 55, 32, KitArt.c("bone", 4))


## A rank pip (4 x 4): lit orange, the 6th (the gun's mechanic) gold with a lemon ring round a white
## core (a second channel besides its hue), or an empty ring.
static func _rank_pip(g: KitBuf, x: int, y: int, st: String) -> void:
	var o := KitArt.ramp("orange")
	var gd := KitArt.ramp("gold")
	match st:
		"gold":
			g.grid([".HH.", "HWYH", "HYOH", ".HH."], {"W": Color.WHITE, "H": gd[4], "Y": gd[3], "O": gd[1]}, x, y)
		"on":
			g.grid([".HH.", "HMMD", "HMMD", ".DD."], {"H": o[4], "M": o[3], "D": o[2]}, x, y)
		_:
			g.grid([".rr.", "r00r", "r00r", ".rr."], {"r": KitArt.c("ink", 3), "0": KitArt.c("ink", 0)}, x, y)


const HEART5 := [".R.R.", "RWRRR", "RRRRD", ".RRD.", "..D.."]
static func _heart5(g: KitBuf, x: int, y: int) -> void:
	g.grid(HEART5, {"R": KitArt.c("red", 3), "W": KitArt.c("red", 4), "D": KitArt.c("red", 2)}, x, y)


## TIME-RELOAD: the rounds, the R key and the timing bar. s: ammo, max, on (reloading), pos
## (0..1 along the bar), from / to (the gold zone, 0..1), hit (a perfect one just landed), hot.
static func _time_reload(g: KitBuf, s: Dictionary, t: float) -> void:
	var cy := KitArt.ramp("cyan")
	var k := KitArt.ink()
	var am := int(s.get("ammo", 0))
	var hot := int(s.get("hot", 0))
	_plate_c(g, 0, 0, WW, WH, cy[0], cy[2], KitArt.plate_lo(cy), cy[1])
	for i in 6:
		var live := i < am
		var is_hot := live and i >= am - hot
		var sx := 4 + i * 7
		var body: Color = KitArt.c("orange", 3) if is_hot else KitArt.c("gold", 3)
		g.rect(sx, 3, 6, 13, k).rect(sx + 1, 6, 4, 9, body if live else KitArt.c("ink", 2)).rect(sx + 1, 6, 1, 9, KitArt.c("gold", 4) if live else KitArt.c("ink", 3))
		g.rect(sx + 1, 4, 4, 2, (Color.WHITE if is_hot else KitArt.c("orange", 3)) if live else KitArt.c("ink", 2)).rect(sx + 1, 13, 4, 1, KitArt.c("gold", 1) if live else KitArt.c("ink", 1))
		# M91.2: an orange mark under every round a perfect reload makes hot (the whole magazine at
		# 1.0; the prototype's two are on its own board); overclocked the rounds are BIG: full width,
		# and the mark is gold.
		var rl := int(s.get("level", 1))
		# M91.3: 2 px on the round's centre line. M91.4: at sx + 1: _margin_fix moves the rounds (not this
		# row) 1 px left, so sx + 2 sat off centre on the finished widget.
		g.rect(sx + 1, 17, 2, 1, KitArt.c("gold", 4) if rl >= 2 else KitArt.c("orange", 4))
		if rl >= 2 and live:
			g.rect(sx, 6, 6, 8, body).rect(sx, 6, 1, 8, KitArt.c("gold", 4)).rect(sx, 4, 6, 2, Color.WHITE if is_hot else KitArt.c("orange", 3))
	key(g, 50, 3, "R", bool(s.get("hit", false)) or (bool(s.get("on", false)) and floori(t * 6) % 2 == 0))
	g.rect(3, 19, 58, 14, k).rect(4, 20, 56, 12, KitArt.c("ink", 1)).rect(4, 20, 56, 2, KitArt.c("ink", 0))
	for i in range(1, 8):
		g.rect(4 + i * 7, 30, 1, 2, KitArt.c("ink", 3))
	var zx := 4 + roundi(53 * float(s.get("from", 0.55)))
	var zw := maxi(4, roundi(53 * (float(s.get("to", 0.8)) - float(s.get("from", 0.55)))))
	g.rect(zx, 20, zw, 12, KitArt.c("gold", 3)).rect(zx, 20, zw, 2, KitArt.c("gold", 4)).rect(zx, 30, zw, 2, KitArt.c("gold", 1))
	if bool(s.get("on", false)):
		var mx := 4 + roundi(53 * clampf(float(s.get("pos", 0.0)), 0.0, 1.0))
		g.rect(mx - 1, 17, 5, 18, k).rect(mx, 18, 3, 16, Color.WHITE).rect(mx + 2, 18, 1, 16, KitArt.c("grey", 3))
	g.grid([".XXXX.", "X....X", "X..XXX", "X...X.", ".XXX.."], {"X": cy[3]}, 5, 36)
	g.rect(14, 38, 30, 1, cy[1])
	if bool(s.get("on", false)):
		g.rect(14 + (floori(t * 20) % 28), 38, 3, 1, cy[4])
	screw(g, 58, 38)


static func _hourglass_w(i: int) -> int:
	return 10 - floori(i * 9 / 15.0) if i < 16 else 1 + floori((i - 16) * 9 / 15.0)


## SLOW MOTION: an hourglass and five cells. s: fill (0..1), active, key.
static func _slow_motion(g: KitBuf, s: Dictionary, t: float) -> void:
	var v := KitArt.ramp("violet")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var f := clampf(float(s.get("fill", 1.0)), 0.0, 1.0)
	var active := bool(s.get("active", false))
	var hx := 4
	var hy := 3
	var mid := hx + 12
	_plate_c(g, 0, 0, WW, WH, v[0], v[2], KitArt.plate_lo(v), v[1])
	for i in 32:
		g.rect(mid - _hourglass_w(i) - 1, hy + 3 + i, _hourglass_w(i) * 2 + 2, 1, k)
	for i in 32:
		g.rect(mid - _hourglass_w(i), hy + 3 + i, _hourglass_w(i) * 2, 1, KitArt.c("ink", 1))
	var top_from := roundi(15 * (1.0 - f))
	var bot_from := 31 - roundi(13 * (1.0 - f))
	for i in range(top_from, 16):
		var w2 := _hourglass_w(i) - 1
		if w2 > 0:
			g.rect(mid - w2, hy + 3 + i, w2 * 2, 1, v[3] if i == top_from else v[4])
	for i in range(bot_from, 32):
		var w3 := _hourglass_w(i) - 1
		if w3 > 0 and f < 1.0:
			g.rect(mid - w3, hy + 3 + i, w3 * 2, 1, v[4] if i == bot_from else v[3])
	if active and f > 0.0:
		g.rect(mid - 1, hy + 19 + (floori(t * 10) % 6) * 2, 1, 2, Color.WHITE)
	g.tint(mid - 8, hy + 5, 1, 7, GLASS).tint(mid - 7, hy + 5, 2, 1, GLASS)
	g.rect(hx, hy, 24, 4, k).rect(hx + 1, hy + 1, 22, 2, gd[3]).rect(hx + 1, hy + 1, 22, 1, gd[4])
	g.rect(hx, hy + 34, 24, 4, k).rect(hx + 1, hy + 35, 22, 2, gd[2]).rect(hx + 1, hy + 35, 22, 1, gd[4])
	g.rect(hx + 1, hy + 4, 2, 30, gd[1]).rect(hx + 21, hy + 4, 2, 30, gd[1]).rect(hx + 1, hy + 4, 1, 30, gd[3])
	for i in 5:
		var on := (4 - i) < roundi(f * 5)
		var cy := 4 + i * 7
		g.rect(31, cy, 10, 6, k).rect(32, cy + 1, 8, 4, v[3] if on else KitArt.c("ink", 1))
		if on:
			g.rect(32, cy + 1, 8, 1, v[4]).rect(32, cy + 4, 8, 1, v[2])
	g.rect(41, 6, 2, 30, k).rect(41, 7, 1, 28, v[2])
	key(g, 47, 4, String(s.get("key", "^")), active)
	# M91.2: overclocked a skull with a gold chevron under the arrows (a kill gives meter back).
	# M117.6: no state stops time any more: the slow arrows at every state; the pause bars only
	# while STEP MODE holds the world (s.stop).
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	if bool(s.get("stop", false)):
		for d: int in [0, 7]:
			g.rect(46 + d, 24, 5, 10, k).rect(47 + d, 25, 3, 8, Color.WHITE if active else v[4])
	else:
		_grid_s(g, ["..X..X", ".XX.XX", "XXXXXX", ".XX.XX", "..X..X"], {"X": v[4] if active else v[2]}, 46, 24, 2)
	if lv >= 2:
		g.grid(SKULL5, {"#": Color.WHITE}, 45, 36)
		g.grid(["..X..", ".XXX.", "XX.XX"], {"X": gd[4]}, 51, 37)
	screw(g, 58, 38)


## GOLD: one slot reel, its lever and the payout hopper. s: spin (bool), sym (the shown symbol),
## paid (payouts so far).
## M82 (v17 batch 2, margin_audit B2.4): the marquee x 3..60, y 3..6 (14 bulbs: dark at the prototype,
## every other lit at 1.0, a chase overclocked or while the reel turns); the reel window x 3..32, y
## 10..40 (the payline symbol at 2x with its shadow, the strip's neighbours peeking 3 drawn rows each,
## faded; the idle reel shows the coin, mod_gold.gd); gold arrows inside it; the lever x 36..42 (a gold
## knob); the hopper x 46..60: what this state pays (the prototype's 7 under an X, 7 > 77, 7 > 154 and a
## heart) over the paid coin stacks. s: spin, sym, paid, hit, pays (the seven's bits), level, still.
const SEVEN5 := ["#####", "...#.", "..#..", ".#...", ".#..."]


static func _gold(g: KitBuf, s: Dictionary, t: float) -> void:
	var rd := KitArt.ramp("red")
	var gd := KitArt.ramp("gold")
	var bn := KitArt.ramp("bone")
	var k := KitArt.ink()
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	var spin := bool(s.get("spin", false))
	var sy := int(s.get("sym", 0))
	var hit := bool(s.get("hit", false))
	var still := bool(s.get("still", false))
	var f8 := floori(t * 8.0)
	_plate(g, 0, 0, WW, WH, rd)
	# The marquee.
	_box(g, 3, 3, 58, 4, KitArt.c("ink", 1))
	for i in 14:
		var bx := 5 + 4 * i
		var on := hit or (lv == 1 and i % 2 == 0)
		if (lv == 2 or spin) and not still:
			on = (i + f8) % 3 == 0
		elif lv == 2:
			on = i % 2 == 0
		if on:
			g.rect(bx, 4, 2, 2, gd[3]).put(bx, 4, gd[4])
		else:
			g.rect(bx, 4, 2, 2, rd[1])
	# The reel.
	_box(g, 3, 10, 30, 31, bn[4])
	for y in range(11, 40):
		var dd := mini(y - 11, 39 - y)
		g.rect(4, y, 28, 1, bn[2] if dd < 2 else (bn[3] if dd < 4 else bn[4]))
	var clip := Rect2i(4, 11, 28, 29)
	var jack := lv == 2
	if spin and not still:
		var off := floori(t * 60.0) % 22
		var base := floori(t * 60.0 / 22.0)
		for i in range(-1, 2):
			_clip_blit(g, _sym_buf(_reel_sym(sy + base - i, lv), 2, null, jack), 9, 16 + i * 22 + off, clip)
		for i in 6:
			g.tint(5 + i * 5, 11 + (i * 11 + floori(t * 40.0)) % 26, 1, 6, KitArt.alpha(k, 0.22))
	else:
		var up := _sym_buf(_reel_sym(sy - 1, lv), 2, bn[3], jack)
		var dn := _sym_buf(_reel_sym(sy + 1, lv), 2, bn[3], jack)
		_clip_blit(g, up, 9, 13 - _drawn_rows(up).y, clip)
		_clip_blit(g, dn, 9, 37 - _drawn_rows(dn).x, clip)
		var main := _sym_buf(posmod(sy, 5), 2, null, jack and posmod(sy, 5) == 1)
		g.blit(main.mapped(func(_c: Color, _x: int, _y: int) -> Color: return bn[2]), 9, 17)
		g.blit(main, 9, 16)
	var ac: Color = gd[3] if hit or lv == 2 else gd[2]
	var ar := ["#..", "##.", "###", "###", "##.", "#.."]
	for y in 6:
		for i in 3:
			if String(ar[y])[i] == "#":
				g.put(5 + i, 22 + y, ac).put(30 - i, 22 + y, ac)
	g.put(5, 22, gd[4]).put(30, 22, gd[4])
	# The lever (pulled down while the reel turns).
	var ky := 22 if spin else 10
	g.grid([".kkkkk.", "kWHYYYk", "kHYYYYk", "kYYYYMk", "kYYYMOk", "kMMMOOk", ".kkkkk."], {"k": k, "W": Color.WHITE, "H": gd[4], "Y": gd[3], "M": gd[2], "O": gd[1]}, 36, ky)
	g.rect(38, ky + 7, 3, 29 - ky, k).rect(39, ky + 7, 1, 29 - ky, KitArt.c("grey", 3))
	_box(g, 36, 36, 7, 5, KitArt.c("grey", 2))
	g.rect(37, 37, 5, 1, KitArt.c("grey", 3))
	# The hopper: the paytable, then the paid coin stacks.
	_box(g, 46, 10, 15, 31, KitArt.c("ink", 1), KitArt.c("ink", 0))
	var pays := str(int(s.get("pays", [0, 77, 154][lv])))
	var arw := ["###", ".#."]
	if lv <= 0:
		g.grid(SEVEN5, {"#": KitArt.c("ink", 3)}, 51, 13)   # no seven on the prototype's strip
		for i in 5:
			g.put(51 + i, 13 + i, rd[3]).put(55 - i, 13 + i, rd[3])
	else:
		g.grid(SEVEN5, {"#": gd[3] if lv >= 2 else rd[3]}, 51, 13)
		if lv >= 2:
			g.put(51, 13, Color.WHITE)
		g.grid(arw, {"#": KitArt.c("ink", 4)}, 52, 19)
		digits3(g, pays, 53 - (pays.length() * 4 - 2) / 2, 22, Color.WHITE if hit else bn[4])
		if lv >= 2:
			_heart5(g, 51, 28)
	var cap := 2 if lv >= 2 else 5
	var paid := int(s.get("paid", 0))
	for c in 2:
		var nh := clampi((paid + 1 - c) / 2 + 1, 1, cap)
		if spin and c == 1 and not still:
			nh = clampi(nh + floori(t * 6.0) % 2, 1, cap)
		for i in nh:
			var cx := 48 + 6 * c
			var cyy := 37 - 2 * i
			g.rect(cx, cyy, 5, 1, gd[3]).put(cx, cyy, gd[4]).rect(cx, cyy + 1, 5, 1, gd[1])
			if i == nh - 1:
				g.rect(cx + 1, cyy, 3, 1, gd[4])


## The reel strip's symbol `k` at this state: the prototype's strip has no seven (a coin there).
static func _reel_sym(k: int, lv: int) -> int:
	var q := posmod(k, 5)
	return 0 if q == 1 and lv <= 0 else q


## A buffer's first and last drawn rows (x, y).
static func _drawn_rows(b: KitBuf) -> Vector2i:
	var top := b.h
	var bot := -1
	for j in b.h:
		for i in b.w:
			if b.filled(i, j):
				top = mini(top, j)
				bot = maxi(bot, j)
	return Vector2i(top, bot)


## ANTICIPATION: a radar and three warning lamps. s: blips [[dx, dy]] (-1..1 around the player),
## tells (enemies telling now, 0..3 lamps).
static func _anticipation(g: KitBuf, s: Dictionary, t: float) -> void:
	var v := KitArt.ramp("violet")
	var k := KitArt.ink()
	var cx := 22
	var cy := 22
	_plate(g, 0, 0, WW, WH, KitArt.ramp("bone"))
	# M82 (v17): r18 (y 4..40, was r19 down to the inset ring): a 1 px bezel less.
	g.disc_i(cx, cy, 18, k).disc_i(cx, cy, 17, KitArt.c("grey", 1)).disc_i(cx, cy - 1, 16, KitArt.c("grey", 2)).disc_i(cx, cy, 16, k).disc_i(cx, cy, 15, v[0])
	for i in 24:
		var a := i * PI / 12.0
		g.rect(roundi(cx + cos(a) * 9), roundi(cy + sin(a) * 9), 1, 1, v[1])
		if i % 2 == 0:
			g.rect(roundi(cx + cos(a) * 14), roundi(cy + sin(a) * 14), 1, 1, v[2])
	g.rect(cx - 14, cy, 29, 1, v[1]).rect(cx, cy - 14, 1, 29, v[1])
	var ang := t * 2.4
	for i in range(3, -1, -1):
		g.line(cx, cy, cx + cos(ang - i * 0.16) * 14, cy + sin(ang - i * 0.16) * 14, [v[4], v[3], v[2], v[1]][i])
	var blips: Array = s.get("blips", [])
	for n in blips.size():
		var q: Array = blips[n]
		var bx := cx + roundi(clampf(float(q[0]), -1.0, 1.0) * 12)
		var by := cy + roundi(clampf(float(q[1]), -1.0, 1.0) * 12)
		var on := (floori(t * 4) + n) % 3 != 0
		g.rect(bx - 1, by - 1, 3, 3, KitArt.c("red", 3) if on else KitArt.c("red", 1))
		if on:
			g.rect(bx, by, 1, 1, Color.WHITE)
	g.rect(cx - 1, cy - 1, 3, 3, KitArt.c("cyan", 3)).rect(cx, cy, 1, 1, Color.WHITE)
	g.tint(cx - 11, cy - 11, 3, 1, GLASS).tint(cx - 12, cy - 10, 1, 3, GLASS)
	var tells := int(s.get("tells", 0))
	for i in 3:
		var ly := 4 + i * 12
		var on2 := i < tells and (i > 0 or floori(t * 4) % 2 == 0)
		g.rect(45, ly, 15, 11, k).rect(46, ly + 1, 13, 9, KitArt.c("red", 2) if on2 else KitArt.c("red", 0))
		if on2:
			g.rect(46, ly + 1, 13, 1, KitArt.c("red", 4))
		g.rect(52, ly + 2, 2, 4, Color.WHITE if on2 else KitArt.c("red", 1)).rect(52, ly + 7, 2, 2, Color.WHITE if on2 else KitArt.c("red", 1))
	# M91.2: one lamp a power: the "!" (attack tells: it blinks while one is told); from 1.0 a door
	# (door signs); overclocked an hourglass (the auto-slow before a hit). Unreached: an empty socket.
	var lv := clampi(int(s.get("level", 1)), 0, 2)
	for i: int in [1, 2]:
		var ly := 4 + i * 12
		var have: bool = lv >= i
		g.rect(45, ly, 15, 11, k).rect(46, ly + 1, 13, 9, v[1] if have else KitArt.c("ink", 1))
		if not have:
			g.rect(51, ly + 4, 3, 3, KitArt.c("ink", 2))
		elif i == 1:
			g.rect(46, ly + 1, 13, 1, v[3])
			g.rect(49, ly + 2, 7, 8, v[4]).rect(50, ly + 3, 5, 7, k).put(53, ly + 6, v[4])
		else:
			g.rect(46, ly + 1, 13, 1, v[3])
			g.grid(["XXXXXXX", ".XXXXX.", "..XXX..", "...X...", "..X.X..", ".X.X.X.", "XXXXXXX"], {"X": Color.WHITE}, 49, ly + 2)
	screw(g, 44, 39)
	screw(g, 58, 39)


# --- the offer ---------------------------------------------------------------------------------

## The offer's name card: the module's name on paper with its tag's stripe. (M78a: the "x2" pair
## row is gone with the tag pairs.)
static func name_card(title: String, tag: String) -> KitBuf:
	var r := tag_ramp(tag)
	var name := title.to_upper()
	var w := KitArt.text_width(name, true) + 18
	var h := 19
	var g := KitBuf.new(w + 2, h + 2)
	var k := KitArt.ink()
	g.tint(2, 2, w, h, KitArt.SHADE)
	KitArt.panel(g, 0, 0, w, h, "paper")
	g.rect(1, 1, 5, h - 2, r[2]).rect(1, 1, 5, 1, r[4]).rect(6, 1, 1, h - 2, k)
	KitArt.text(g, name, 11, 5, k, true)
	return g


## The chip the mascot holds out: on a small brass stand, lifted `bob` px.
static func offered_chip(id: String, tag: String, bob: int) -> KitBuf:
	var g := KitBuf.new(26, 32)
	g.tint(3, 28, 22, 3, KitArt.SHADE)
	g.rect(1, 1 - bob + 1, 24, 28, KitArt.ink())
	g.blit(chip(id, tag), 2, 3 - bob)
	return g


## One cartridge's width in the row (art px, its ink outline shared with the next).
static func round_width(kind: String) -> int:
	return {"shotgun": 4, "launcher": 5, "packet_smg": 2, "firewall": 2, "ram_launcher": 5}.get(kind, 3)   # M77: the new guns


## One round of weapon `kind` at (x, y), 7 px tall: a pistol round (casing and tip), a fatter
## shotgun shell, a rocket for the launcher, a cell for the laser. `live` false: a dim outline.
static func round_shape(g: KitBuf, kind: String, x: int, y: int, live: bool, hot: bool) -> void:
	var k := KitArt.ink()
	var w := round_width(kind)
	if not live:
		var dim := KitArt.c("ink", 3)
		g.rect(x, y + 1, w + 1, 6, KitArt.alpha(k, 0.55))
		g.rect(x, y + 1, 1, 6, dim).rect(x + w, y + 1, 1, 6, dim).rect(x, y + 1, w + 1, 1, dim).rect(x, y + 6, w + 1, 1, dim)
		return
	match kind:
		"shotgun":
			var r := KitArt.ramp("red")
			g.rect(x, y, w + 1, 7, k)
			g.rect(x + 1, y + 1, 3, 3, Color.WHITE if hot else r[3]).rect(x + 1, y + 1, 1, 3, Color.WHITE if hot else r[4])
			g.rect(x + 1, y + 4, 3, 2, KitArt.c("gold", 3)).rect(x + 1, y + 4, 3, 1, KitArt.c("gold", 4))
		"launcher":
			var o := KitArt.ramp("orange")
			g.rect(x + 1, y, 3, 7, k).rect(x, y + 4, 5, 3, k)
			g.rect(x + 2, y, 1, 1, k).rect(x + 2, y + 1, 1, 2, Color.WHITE if hot else o[3])
			g.rect(x + 2, y + 3, 1, 3, KitArt.c("grey", 3)).rect(x + 1, y + 5, 1, 1, o[2]).rect(x + 3, y + 5, 1, 1, o[2])
		"laser":
			var c := KitArt.ramp("cyan")
			g.rect(x, y, w + 1, 7, k)
			g.rect(x + 1, y + 1, 2, 5, Color.WHITE if hot else c[3]).rect(x + 1, y + 1, 1, 5, c[4]).rect(x + 1, y + 3, 2, 1, c[1])
		"packet_smg", "bit_gun":   # M77: a data packet
			var l := KitArt.ramp("lime")
			g.rect(x, y + 2, w + 1, 4, k).rect(x + 1, y + 3, 1, 2, Color.WHITE if hot else l[3])
		"firewall":
			var o := KitArt.ramp("orange")
			g.rect(x, y + 1, w + 1, 6, k).rect(x + 1, y + 2, 1, 4, Color.WHITE if hot else o[3]).put(x + 1, y + 2, KitArt.c("gold", 4))
		"overflow_rail", "tesla_gun":
			var c := KitArt.ramp("cyan" if kind == "overflow_rail" else "violet")
			g.rect(x, y, w + 1, 7, k)
			g.rect(x + 1, y + 1, 2, 5, Color.WHITE if hot else c[3]).rect(x + 1, y + 2, 2, 1, KitArt.c("magenta", 3)).rect(x + 1, y + 4, 2, 1, KitArt.c("magenta", 3))
		"ram_launcher":
			var v := KitArt.ramp("violet")
			g.rect(x, y + 1, w + 1, 6, k).rect(x + 1, y + 2, 3, 4, Color.WHITE if hot else v[3]).rect(x + 2, y + 3, 1, 2, KitArt.c("lime", 4))
		"glitch_gun":
			var m := KitArt.ramp("magenta")
			g.rect(x, y + 1, w + 1, 6, k).rect(x + 1, y + 2, 2, 2, Color.WHITE if hot else m[3]).rect(x + 1, y + 4, 2, 2, KitArt.c("lime", 3))
		_:
			var gd := KitArt.ramp("gold")
			g.rect(x, y + 1, w + 1, 6, k).rect(x + 1, y, 2, 1, k)
			g.rect(x + 1, y + 1, 2, 2, Color.WHITE if hot else KitArt.c("orange", 3))
			g.rect(x + 1, y + 3, 2, 3, gd[3]).rect(x + 1, y + 3, 1, 3, gd[4])


## The rounds over the player's head, as bullets of the weapon in hand (`kind`: its id). `hot` of
## them, the next to fire, have white tips; spent ones are not drawn (owner: no empty boxes).
static func ammo_row(kind: String, rounds: int, size: int, hot: int) -> KitBuf:
	var n := clampi(size, 1, 12)
	var w := round_width(kind)
	var g := KitBuf.new(n * w + 1, 7)
	for i in mini(rounds, n):
		round_shape(g, kind, i * w, 0, true, i >= rounds - hot)
	return g


## A single live round (the one that pops off the row when fired).
static func round_buf(kind: String) -> KitBuf:
	var g := KitBuf.new(round_width(kind) + 1, 7)
	round_shape(g, kind, 0, 0, true, false)
	return g


## The colour a weapon's reload ring fills with.
static func round_color(kind: String) -> Color:
	return KitArt.c({"shotgun": "red", "launcher": "orange", "laser": "cyan", "packet_smg": "lime", "overflow_rail": "cyan", "firewall": "orange",
		"bit_gun": "lime", "ram_launcher": "violet", "tesla_gun": "violet", "glitch_gun": "magenta"}.get(kind, "gold"), 3)


## M117.6 (owner: "make it easier to see (maybe a line instead of a circle)"): the reload over
## the player's head is a horizontal bar, BAR_W x BAR_H art px. Its track is BAR_W - 2 cells
## (x 1..BAR_W - 2, rows 2..4) in an ink frame (rows 1..5); the marker stands one px proud of it
## above and below (rows 0 and 6).
const BAR_W := 30
const BAR_H := 7


## The marker's x (art px) at `frac` (0..1) along the bar.
static func bar_x(frac: float) -> int:
	return 1 + clampi(floori(clampf(frac, 0.0, 1.0) * (BAR_W - 2)), 0, BAR_W - 3)


## The reload bar: plain, it fills left to right in the weapon's colour on a dark track with a white
## edge at `frac`. With the timing window (`from` < `to`, 0..1 of the reload): the window is a
## bright gold zone (gold ticks over and under its ends), the run so far a dim fill and a white
## marker with an ink outline crosses at `frac`. `jam`: the track goes red (no marker).
## M138.1 IN TIME (Clock + Time-reload): `beats` ([Vector2(u0, u1)], 0..1 of the reload) are the Clock's
## beat windows: violet zones on the track (the gold window drawn over them), a violet tick over and
## under each (an R press inside one is a perfect reload too).
static func reload_bar(kind: String, frac: float, from := 0.0, to := 0.0, jam := false, beats: Array = []) -> KitBuf:
	var g := KitBuf.new(BAR_W, BAR_H)
	var k := KitArt.ink()
	var gd := KitArt.ramp("gold")
	var n := BAR_W - 2
	g.rect(0, 1, BAR_W, 5, k)
	var window := to > from
	var at := bar_x(frac)
	for i in n:
		var x := 1 + i
		var u := (i + 0.5) / n
		var col: Color = KitArt.c("ink", 2)
		var hi: Color = KitArt.c("ink", 3)
		if jam:
			col = KitArt.c("red", 3) if x <= at else KitArt.c("red", 1)
			hi = KitArt.c("red", 4) if x <= at else KitArt.c("red", 2)
		elif window:
			if u >= from and u <= to:
				col = gd[3]
				hi = gd[4]
			elif _in_beat(u, n, beats):
				col = KitArt.c("violet", 3) if x >= at else KitArt.c("violet", 2)
				hi = KitArt.c("violet", 4)
			elif x < at:
				col = KitArt.c("ink", 3)
				hi = KitArt.c("bone", 2)
		elif x <= at:
			col = round_color(kind)
			hi = col.lerp(Color.WHITE, 0.35)
		g.rect(x, 2, 1, 3, col).put(x, 2, hi)
	if window and not jam:
		for b: Vector2 in beats:
			var bx0 := 1 + clampi(floori(b.x * n), 0, n - 1)
			var bx1 := 1 + clampi(ceili(b.y * n) - 1, 0, n - 1)
			g.rect(bx0, 1, bx1 - bx0 + 1, 1, KitArt.c("violet", 4)).rect(bx0, 5, bx1 - bx0 + 1, 1, KitArt.c("violet", 2))
		var gx0 := 1 + clampi(floori(from * n), 0, n - 1)
		var gx1 := 1 + clampi(ceili(to * n) - 1, 0, n - 1)
		# The zone stands a px proud of the track over and under (it reads at a glance).
		g.rect(gx0, 1, gx1 - gx0 + 1, 1, gd[4]).rect(gx0, 5, gx1 - gx0 + 1, 1, gd[2])
		for gx: int in [gx0 - 1, gx1 + 1]:
			g.rect(gx, 0, 1, BAR_H, k)
		g.rect(gx0, 0, gx1 - gx0 + 1, 1, k).rect(gx0, 6, gx1 - gx0 + 1, 1, k)
		g.rect(at - 1, 0, 3, BAR_H, k).rect(at, 0, 1, BAR_H, Color.WHITE)
	elif not jam:
		g.rect(at, 1, 1, 5, Color.WHITE)
	return g


## M138.1: cell `u` (its middle, 0..1) of an `n`-cell track lies in one of the beat windows.
static func _in_beat(u: float, n: int, beats: Array) -> bool:
	for b: Vector2 in beats:
		if u >= b.x - 0.5 / n and u <= b.y + 0.5 / n:
			return true
	return false


## M117.6: the "PERFECT" pop over the player after a perfect reload: the small font in bright gold
## with a white top row, outlined in ink all round so it reads on any floor.
static func perfect_word() -> KitBuf:
	var word := "PERFECT"
	var w := KitArt.text_width(word) + 2
	var g := KitBuf.new(w, 11)
	var k := KitArt.ink()
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		KitArt.text(g, word, 1 + d.x, 1 + d.y, k)
	KitArt.text(g, word, 1, 1, KitArt.c("gold", 4), false, Color.WHITE)
	return g


## A thin ring of radius r (art px) in a tag's colour: the flash under the player when a module
## seats. A pixel outline, nothing filled.
static func tag_ring(tag: String, r: int) -> KitBuf:
	var g := KitBuf.new(r * 2 + 3, r + 3)
	var col: Color = tag_ramp(tag)[4]
	var n := maxi(16, r * 5)
	for i in n:
		if i % 4 == 3:
			continue
		var a := TAU * i / n
		g.put(roundi(r + 1 + cos(a) * r), roundi((r + 1) / 2.0 + sin(a) * r / 2.0), col)
	return g


## A widget's state `u` (0..1) through its one install sweep: the gauge runs up (and the
## booster's empties again), the reel turns, the lamps come on one by one.
static func sweep_state(id: String, s: Dictionary, u: float) -> Dictionary:
	if KitMods.has(id):
		return KitMods.sweep(id, s, u)
	if KitMods2.has(id):
		return KitMods2.sweep(id, s, u)
	if KitPath.has(id):
		return KitPath.sweep(id, s, u)
	if KitForge.has(id):
		return KitForge.sweep(id, s, u)
	if KitMods3.has(id):
		return KitMods3.sweep(id, s, u)
	if KitMods4.has(id):
		return KitMods4.sweep(id, s, u)
	if KitMods5.has(id):
		return KitMods5.sweep(id, s, u)   # M130
	if KitMods6.has(id):
		return KitMods6.sweep(id, s, u)   # M132
	var o := s.duplicate()
	var up := sin(u * PI)
	match id:
		"booster":
			o["fill"] = up
		"level_up":
			o["xp"] = up
		"slow_motion":
			o["fill"] = u
			o["active"] = true
		"time_reload":
			o["on"] = true
			o["pos"] = u
		"gold":
			o["spin"] = u < 0.85
		"anticipation":
			o["tells"] = mini(3, int(u * 4.0))
		"infinite_ammo":
			o["fire"] = true
			o["ramp"] = up
		"lucky_7":
			o["blink"] = u < 0.6
	return o


## The hop's trail from the ledge to the offer's spot: [[x, y, w, h, Color]] around (0, 0) = from.
static func hop_trail(to: Vector2i) -> Array:
	var out: Array = []
	var n := maxi(2, roundi(absf(to.x) / 55.0))
	var m := KitArt.ramp("mint")
	for j in n:
		var a := Vector2(to) * j / float(n)
		var b := Vector2(to) * (j + 1) / float(n)
		for i in range(1, 8):
			var u := i / 8.0
			var p := a.lerp(b, u) - Vector2(0, sin(u * PI) * 16.0)
			out.append([roundi(p.x), roundi(p.y) + 1, 2, 2, KitArt.SHADE])
			out.append([roundi(p.x), roundi(p.y), 2, 2, m[4] if j == n - 1 else m[3]])
	return out


static func badge(plus: bool) -> KitBuf:
	var g := KitBuf.new(11, 11)
	var k := KitArt.ink()
	if plus:
		g.rect(0, 0, 11, 11, k).rect(1, 1, 9, 9, KitArt.c("mint", 2)).rect(1, 1, 9, 1, KitArt.c("mint", 4)).rect(3, 5, 5, 2, k).rect(5, 3, 2, 5, k)
	else:
		g.rect(0, 0, 11, 11, k).rect(1, 1, 9, 9, KitArt.c("red", 2)).rect(1, 1, 9, 1, KitArt.c("red", 4)).rect(3, 5, 5, 2, Color.WHITE)
	return g


## The swap's panel (122 x 66): what goes (minus row) and what comes (plus row), in icons. Each
## side: {id, tag, dash (the module replaces the dash)}. (M78a: no pair hint: links are positional.)
static func swap_panel(lose: Dictionary, gain: Dictionary) -> KitBuf:
	var w := 122
	var h := 66
	var g := KitBuf.new(w + 3, h + 3)
	var k := KitArt.ink()
	g.tint(3, 3, w, h, KitArt.SHADE)
	KitArt.panel(g, 0, 0, w, h, "plum")
	g.rect(6, 32, w - 12, 1, KitArt.c("ink", 3))
	for row in 2:
		var d: Dictionary = lose if row == 0 else gain
		var y := 4 + row * 31
		g.blit(badge(row == 1), 6, y + 8)
		g.blit(chip(String(d.get("id", "")), String(d.get("tag", "")), int(d.get("state", 0))), 22, y + 1)
		g.rect(49, y + 4, 20, 20, k).rect(50, y + 5, 18, 18, KitArt.c("bone", 4) if row == 0 else KitArt.c("ink", 1))
		g.blit(icon(String(d.get("id", "")), String(d.get("tag", ""))), 51, y + 6)
		if row == 0:
			for i in 18:
				g.rect(50 + i, y + 22 - i, 2, 1, KitArt.c("red", 3))
		var x := 74
		if bool(d.get("dash", false)) or (row == 0 and bool(gain.get("dash", false))) or (row == 1 and bool(lose.get("dash", false))):
			# The feet ring: what the dash is on this side of the swap.
			var cells := bool(d.get("dash", false))
			var ring := cell_ring(1.0, 0, false) if cells else KitProps.dash_ring(1.0, 0)
			if cells and String(d.get("id", "")) in ["teleport", "grapple"]:
				ring = KitMods.blink_ring(1.0, 0)   # M73: Teleport's ring is the blink's
			g.blit(ring, x, y + 8)
			if row == 0:
				for i in 14:
					g.rect(x + 4 + i, y + 21 - i, 2, 1, KitArt.c("red", 3))
			x += 28
	return g


## A pick card (46 x 60): a pack's or a level-up's choice. c: {title, kind ("upgrade", "new",
## "hp", "boost"), gun (a weapon id or ""), from, rank}; `num` its key; `hot` it is under the
## cursor.
static func pick_card(c: Dictionary, num: int, hot: bool) -> KitBuf:
	var w := PICK_W
	var h := PICK_H
	var g := KitBuf.new(w + 4, h + 8 + KEY.y)
	var k := KitArt.ink()
	var x := 2
	var y := 3
	var kind := String(c.get("kind", "upgrade"))
	var gun := String(c.get("gun", ""))
	var col: Array = KitArt.ramp("red")
	if gun != "":
		col = KitArt.ramp("orange") if gun == "shotgun" else KitArt.ramp(String(KitGuns.HELD[KitGuns.kind_of(gun)]["a"]))
	elif kind != "hp":
		col = KitArt.ramp("gold")
	g.tint(x + 2, y + 2, w, h, KitArt.SHADE)
	# The frame: ink, then bright when the card is under the cursor.
	g.rect(x - 1, y, w + 2, h, k).rect(x, y - 1, w, h + 2, k)
	if hot:
		g.rect(x, y, w, h, Color.WHITE)
	else:
		g.rect(x, y, w, h, KitArt.c("bone", 1))
	g.rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("bone", 3)).rect(x + 1, y + h - 3, w - 2, 2, KitArt.c("bone", 2))
	# The header strip in the card's colour: the name, nothing more.
	g.rect(x + 1, y + 1, w - 2, 11, col[2]).rect(x + 1, y + 1, w - 2, 1, col[4]).rect(x + 1, y + 11, w - 2, 1, col[0])
	var title := String(c.get("title", "")).to_upper()
	KitArt.text(g, title, x + (w - KitArt.text_width(title)) / 2, y + 3, k)
	# The window and its pictogram.
	var wy := y + 13
	var wh := 28
	g.rect(x + 2, wy, w - 4, wh, k).rect(x + 3, wy + 1, w - 6, wh - 2, col[1]).rect(x + 3, wy + 1, w - 6, 1, col[0])
	g.rect(x + 3, wy + wh - 6, w - 6, 5, col[0])
	if gun != "":
		var art := KitGuns.big(gun)
		g.blit(art, x + (w - art.w) / 2, wy + (wh - art.h) / 2)
	elif kind == "hp":
		heart_icon(g, x + (w - 14) / 2, wy + 7, 2)
	else:
		_grid_s(g, ["..X..", ".XXX.", "XXXXX", "..X..", "..X.."], {"X": KitArt.c("gold", 4)}, x + (w - 15) / 2, wy + 6, 3)
	# Under the window: a new weapon's magazine as rounds; or the rank, before -> after, the
	# gained pip lit; or the gain in two glyphs.
	var py := y + h - 13
	var mag := int(c.get("mag", 0))
	if mag > 0:
		var slim := mag > 4
		var bw := 5 if slim else 8
		var bx := x + (w - mag * bw + 1) / 2
		g.rect(bx - 2, py - 1, mag * bw + 3, 10, k).rect(bx - 1, py, mag * bw + 1, 8, KitArt.c("ink", 1))
		for i in mag:
			if slim:
				g.rect(bx + i * bw, py + 1, 4, 6, KitArt.c("gold", 2)).rect(bx + i * bw, py + 1, 1, 6, KitArt.c("gold", 4)).rect(bx + i * bw, py + 1, 4, 2, KitArt.c("orange", 3))
			else:
				g.rect(bx + i * bw, py + 1, 7, 6, KitArt.c("red", 2)).rect(bx + i * bw, py + 1, 7, 1, KitArt.c("red", 4)).rect(bx + i * bw, py + 5, 7, 2, KitArt.c("gold", 3))
		_new_stamp(g, x + w, wy)
		# M71c.2: the rank it arrives at (the stage's number), as pips in the window's foot.
		var n_pips := int(c.get("pips", RANK_PIPS))
		var rx := x + (w - n_pips * 6 + 1) / 2
		for i in n_pips:
			g.rect(rx + i * 6, wy + wh - 6, 5, 4, k).rect(rx + 1 + i * 6, wy + wh - 5, 3, 2, KitArt.c("gold", 4) if i < int(c.get("rank", 1)) else KitArt.c("ink", 2))
	elif kind == "upgrade" or kind == "new":
		var from := int(c.get("from", 0))
		var rank := int(c.get("rank", 1))
		var pips := int(c.get("pips", RANK_PIPS))
		var pw := 7 if pips <= 5 else 5
		var px := x + (w - pips * pw + 1) / 2
		for i in pips:
			var on := i < rank
			var fresh := on and i >= from
			g.rect(px + i * pw, py + (0 if fresh else 1), pw - 1, 7 if fresh else 5, k)
			g.rect(px + 1 + i * pw, py + (1 if fresh else 2), pw - 3, 5 if fresh else 3,
					(KitArt.c("mint", 3) if fresh else KitArt.c("gold", 3)) if on else KitArt.c("ink", 2))
			if on:
				g.rect(px + 1 + i * pw, py + (1 if fresh else 2), pw - 3, 1, Color.WHITE if fresh else KitArt.c("gold", 4))
		if kind == "new":
			_new_stamp(g, x + w, wy)
	else:
		var gain := "+1"
		KitArt.text(g, gain, x + (w - KitArt.text_width(gain)) / 2, py - 1, k)
	# The key, centred under the card (none for a card that is only shown).
	if num > 0:
		key(g, x + (w - KEY.x) / 2, y + h + 3, str(num), hot)
	return g


## The stamp on a weapon the hand does not hold yet (its right edge at `xr`).
static func _new_stamp(g: KitBuf, xr: int, wy: int) -> void:
	var sw := KitArt.text_width("NEW") + 4
	g.rect(xr - sw - 1, wy - 2, sw + 2, 12, KitArt.ink()).rect(xr - sw, wy - 1, sw, 10, KitArt.c("red", 3)).rect(xr - sw, wy - 1, sw, 1, KitArt.c("red", 4))
	KitArt.text(g, "NEW", xr - sw + 2, wy, Color.WHITE)


## A pack card's back (the same buffer size as its face).
static func pick_back() -> KitBuf:
	var g := KitBuf.new(PICK_W + 4, PICK_H + 8 + KEY.y)
	var m := KitArt.ramp("magenta")
	var k := KitArt.ink()
	g.rect(1, 3, PICK_W + 2, PICK_H, k).rect(2, 2, PICK_W, PICK_H + 2, k).rect(2, 3, PICK_W, PICK_H, m[1]).rect(4, 5, PICK_W - 4, PICK_H - 4, m[2])
	for j in range(0, PICK_H - 8, 6):
		for i in range(0, PICK_W - 8, 6):
			g.rect(6 + i + (3 if (j / 6) % 2 == 1 else 0), 7 + j, 2, 2, m[3])
	g.rect(PICK_W / 2 + 1, PICK_H / 2 - 5, 2, 14, KitArt.c("gold", 4)).rect(PICK_W / 2 - 4, PICK_H / 2, 12, 3, KitArt.c("gold", 4))
	return g


# --- in the room -------------------------------------------------------------------------------

## Slow motion's meter under the player's feet (the dash ring's place): five violet cells on the
## ring, `v` 0..1 full, brighter while time is slowed.
static func cell_ring(v: float, k: int, active: bool) -> KitBuf:
	var g := KitBuf.new(KitProps.RING_W, KitProps.RING_H)
	var px := KitProps.RING_W / 2
	var py := KitProps.RING_H / 2
	var n := 45
	var vi := KitArt.ramp("violet")
	var lit := roundi(clampf(v, 0.0, 1.0) * 5.0)
	for i in n:
		if i % 9 == 8:
			continue   # the gap between two cells
		var f := (i + 0.5) / n
		var a := PI - f * TAU
		var x := roundi(px + cos(a) * 11) - 1
		var y := roundi(py - 1 + sin(a) * 5)
		g.tint(x, y + 1, 2, 1, KitArt.alpha(KitArt.ink(), 0.7))
		var col := KitArt.c("ink", 3)
		if i / 9 < lit:
			col = vi[4] if active and (i + k) % 3 == 0 else vi[3]
		g.rect(x, y, 2, 1, col)
	return g


## Anticipation's sign by a door (22 x 13): the enemies waiting behind it, or a tick for a room
## with nothing to fight. `kind`: "normal", "start", "exit".
static func door_sign(count: int, safe: bool, kind: String) -> KitBuf:
	var w := 22
	var h := 13
	var g := KitBuf.new(w, h)
	var cy := KitArt.ramp("cyan")
	var k := KitArt.ink()
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k).rect(1, 1, w - 2, h - 2, KitArt.c("floor", 0))
	g.rect(1, 1, w - 2, 1, cy[2]).rect(1, h - 2, w - 2, 1, cy[1]).rect(1, 1, 1, h - 2, cy[2]).rect(w - 2, 1, 1, h - 2, cy[1])
	if kind == "exit":
		g.grid(["..X..", ".XXX.", "XXXXX", ".XXX.", ".XXX."], {"X": KitArt.c("lime", 3)}, 3, 4)
		g.grid(["X.X", "XXX", "X.X"], {"X": cy[3]}, 12, 5)
	elif kind == "fountain":
		KitProps.icon(g, "fountain", 7, 3)   # M71c: the restore station waits there
	elif kind == "shop":
		KitProps.icon(g, "shop", 7, 3)   # M75: the Shop module's room
	elif kind == "boss":
		KitProps.icon(g, "boss", 3, 3)
		KitProps.icon(g, "skull", 12, 3)
	elif kind == "elite" and not safe:
		KitProps.icon(g, "elite", 3, 3)
		KitProps.icon(g, "key", 12, 3)
	elif safe:
		g.grid(["......X", ".....XX", "X...XX.", "XX.XX..", ".XXX...", "..X...."], {"X": KitArt.c("mint", 3)}, 7, 4)
	else:
		skull(g, 2, 3, KitArt.c("red", 3))
		KitArt.digits(g, str(mini(count, 9)), 14, 4, Color.WHITE)
	return g


## The pin over an enemy that is about to attack (5 x 9).
static func tell_pin(blink: bool) -> KitBuf:
	var g := KitBuf.new(7, 11)
	var c := KitArt.c("gold", 4) if blink else KitArt.c("gold", 3)
	g.rect(1, 0, 5, 8, KitArt.ink()).rect(2, 8, 3, 3, KitArt.ink())
	g.rect(2, 1, 3, 6, c).rect(3, 8, 1, 2, c)
	return g


## The red of a tell's dashed line and circle.
static func tell_color() -> Color:
	return KitArt.c("red", 3)


## A sprite's frame turned gold (the Gold module's enemies): every filled pixel takes the gold
## ramp's step at its brightness; the ink stays ink.
static func gilded(b: KitBuf) -> KitBuf:
	var gd := KitArt.ramp("gold")
	var ink := KitArt.ink()
	return b.mapped(func(c: Color, _x: int, _y: int) -> Color:
		if c.a < 1.0 or c.is_equal_approx(ink):
			return c
		var l := c.get_luminance()
		return gd[4] if l > 0.75 else (gd[3] if l > 0.45 else (gd[2] if l > 0.25 else (gd[1] if l > 0.1 else gd[0]))))


## Level-up's gem on the floor (9 x 9), two frames.
static func xp_gem(f: int) -> KitBuf:
	var o := KitArt.ramp("orange")
	var g := KitBuf.new(9, 9)
	g.grid(["...k...", "..kWk..", ".kWMMk.", "kWMMMdk", ".kMMdk.", "..kdk..", "...k..."],
			{"k": KitArt.ink(), "W": Color.WHITE if f == 1 else o[4], "M": o[3], "d": o[1]}, 1, 1)
	return g
