class_name KitRoute
extends RefCounted
## M93 (a mockup for review; tools/card_m93_preview.gd only): the art of two ideas.
## 1. Edge pins: a module chip in its socket with a pin for every module it snaps with, on its
##    top and its bottom edge (a snap works either way up, so both edges carry the same pins). A
##    pin's tip is its partner's colour: "this pin wants the cyan module". Lit when that partner
##    sits against that edge. The green [+] bridge between two sockets, and the energized frame of
##    a module whose two bridges are both live (the "sandwich").
## 2. The buff bar: 16 x 16 status chips on a board strip beside the status bar (green rim: a
##    secret combo; orange: a snap; a module's colour and a 2 px bar: a timed buff).
## Presentation only: no RNG, no Tuning, no rules. Callers pass ids' colours and states in.

const SOCKET := Vector2i(28, 38)      ## a socket: the frame, the pins, the chip (22 x 26)
const BRIDGE := Vector2i(13, 9)
const CHIP := 13                      ## a buff chip's width (M98: 13 x 14; M94.2: 12 x 12)
const CHIP_H := 14                    ## ...its height: the 9 x 9 seat over a 2 px foot strip
const SLOT := 15                      ## from one buff chip to the next
const BUFF_H := 18                    ## the buff bar's height (lower than the status bar's 20)
const GLYPH := 7                      ## a buff glyph's grid: 7 x 7, in the middle of the 9 x 9 seat
const MAX_PINS := 4


## One edge's pins on a 22 px strip, 3 rows: `cols` the partners' ramps (4 at most), `lit` which
## of them are live, `up` the tips on the top row (a top edge) or the bottom one, `glint` a hint
## (a compatible chip is in the hand): the dim pins' tips go white.
static func pins(cols: Array, lit: Array, up: bool, glint := false) -> KitBuf:
	var g := KitBuf.new(22, 3)
	var gd := KitArt.ramp("gold")
	var n := mini(cols.size(), MAX_PINS)
	var x0 := (22 - (n * 5 - 2)) / 2
	for i in n:
		var r: Array = cols[i]
		var on := i < lit.size() and bool(lit[i])
		var x := x0 + i * 5
		var tip_y := 0 if up else 2
		g.rect(x, 1 if up else 0, 3, 2, gd[4] if on else gd[1])
		g.rect(x, tip_y, 3, 1, r[4] if on else (KitArt.WHITE if glint else r[2]))
		if on:
			g.put(x + 1, tip_y, KitArt.WHITE)
	return g


## A socket holding `chip` (a KitCard chip, or null: empty): the board frame, the top and bottom
## pins. `energized`: both bridges live, the frame runs lime with white corners (`pulse` 0/1).
static func socket(chip: KitBuf, cols: Array, lit_top: Array, lit_bottom: Array, energized := false, pulse := 0,
		glint_top := false, glint_bottom := false) -> KitBuf:
	var g := KitBuf.new(SOCKET.x, SOCKET.y)
	var m := KitArt.ramp("mint")
	var k := KitArt.ink()
	g.rect(1, 0, SOCKET.x - 2, SOCKET.y, k).rect(0, 1, SOCKET.x, SOCKET.y - 2, k)
	g.rect(1, 1, SOCKET.x - 2, SOCKET.y - 2, m[0])
	var rim: Color = m[1]
	if energized:
		rim = KitArt.c("lime", 4 if pulse == 1 else 3)
	g.rect(1, 1, SOCKET.x - 2, 1, rim).rect(1, SOCKET.y - 2, SOCKET.x - 2, 1, rim).rect(1, 1, 1, SOCKET.y - 2, rim).rect(SOCKET.x - 2, 1, 1, SOCKET.y - 2, rim)
	if energized:
		for q: Array in [[1, 1], [SOCKET.x - 2, 1], [1, SOCKET.y - 2], [SOCKET.x - 2, SOCKET.y - 2]]:
			g.put(q[0], q[1], KitArt.WHITE)
		g.rect(2, 2, SOCKET.x - 4, 1, KitArt.c("lime", 1)).rect(2, SOCKET.y - 3, SOCKET.x - 4, 1, KitArt.c("lime", 1))
	if chip == null:
		g.rect(3, 6, 22, 26, KitArt.c("ink", 1)).rect(4, 7, 20, 24, k)
		return g
	g.blit(pins(cols, lit_top, true, glint_top), 3, 2)
	g.blit(chip, 3, 6)
	g.blit(pins(cols, lit_bottom, false, glint_bottom), 3, 33)
	return g


## The [+] bridge between two sockets: dark and dim when open, lime when live (`pulse` 0/1: its
## bus pulse, a white core on the beat).
static func bridge(on: bool, pulse := 0) -> KitBuf:
	var g := KitBuf.new(BRIDGE.x, BRIDGE.y)
	var l := KitArt.ramp("lime")
	var k := KitArt.ink()
	g.rect(1, 0, BRIDGE.x - 2, BRIDGE.y, k).rect(0, 1, BRIDGE.x, BRIDGE.y - 2, k)
	g.rect(1, 1, BRIDGE.x - 2, BRIDGE.y - 2, l[2] if on else KitArt.c("mint", 0))
	if on:
		g.rect(1, 1, BRIDGE.x - 2, 1, l[4]).rect(1, BRIDGE.y - 2, BRIDGE.x - 2, 1, l[1])
	var plus: Color = (KitArt.WHITE if pulse == 1 else l[4]) if on else KitArt.c("mint", 1)
	var cx := BRIDGE.x / 2
	g.rect(cx - 2, 4, 5, 1, k if on else plus).rect(cx, 2, 1, 5, k if on else plus)
	if on and pulse == 1:
		g.rect(cx - 2, 4, 5, 1, plus).rect(cx, 2, 1, 5, plus)
	return g


## A chip on the floor (a pickup) with its pins showing: the chip and both pin strips, no socket.
static func floor_chip(chip: KitBuf, cols: Array) -> KitBuf:
	var g := KitBuf.new(22, 34)
	g.blit(pins(cols, [], true), 0, 0)
	g.blit(chip, 0, 4)
	g.blit(pins(cols, [], false), 0, 31)
	return g


## M94.2: a buff's glyph ("#" the body, "+" a highlight, "-" a shade). One a snap stat
## ("stat:<stat>"; a snap that shares its stat with another has its own, by name), one a secret
## combo, one a timed buff, "" for anything else. No two are the same drawing.
## M98 (owner 2026-12-09): redrawn on a 7 x 7 grid, each one its tight box (no padding), odd wide
## and odd high (7, 5 or 3), so it has a middle pixel and sits exactly centred on the 9 x 9 seat
## with a 1 px gutter all round.
const GLYPHS := {
	# Snaps, by stat.
	"stat:fire_rate": ["#..#...", ".#..#..", "..#..#.", "...#..#", "..#..#.", ".#..#..", "#..#..."],
	"stat:draw_time": ["...##", "..##.", ".##..", "#####", "..##.", ".##..", "#...."],
	"stat:autofire_range": ["...#...", "..###..", ".#...#.", "##.+.##", ".#...#.", "..###..", "...#..."],
	"stat:damage": ["#..#..#", ".#.#.#.", "..###..", "###+###", "..###..", ".#.#.#.", "#..#..#"],
	"stat:reload": ["#####", "#+++#", "#####", "#+++#", "#####", "#+++#", "#####"],
	"stat:draw_damage": ["..+..", ".###.", ".###.", ".###.", ".###.", "-----", ".###."],
	"stat:par_time": ["..###..", ".#...#.", "#..+..#", "#..+..#", "#..++.#", ".#...#.", "..###.."],
	"stat:slow_meter": ["#####", "#...#", ".#.#.", "..#..", ".#.#.", "#+++#", "#####"],
	"stat:dash_cooldown": ["....#..", ".....#.", "+.#####", ".....#.", "....#.."],
	"stat:blink_radius": [".....+.", "....-..", "..###..", ".#####.", "#######", ".#####.", "..###.."],
	"stat:crate_throw": ["#######", "##...##", "#.#.#.#", "#..#..#", "#.#.#.#", "##...##", "#######"],
	"stat:champion_bits": ["#..#..#", "#.###.#", "#######", ".......", "+++++++"],
	"stat:move_speed": ["...#...", "##..#..", ".....#.", "####..#", ".....#.", "##..#..", "...#..."],
	"stat:xp": ["...+...", "..###..", ".#####.", "#######", "..###..", "..###..", "..###.."],
	"stat:forged_damage": ["######+", ".#####.", "..###..", "..###..", ".#####."],
	"stat:skull_cut": [".#####.", "#######", "#..#..#", "#..#..#", "#######", ".##.##.", ".#.#.#."],
	"stat:bank_share": ["##..#", "##.#.", "..#..", ".#.##", "#..##"],
	"stat:pack_gauge": ["..#####", ".#####+", "#####++", "#...#+.", "#...#+.", "#...#..", "#####.."],
	"stat:gold_bits": ["..###..", ".#+++#.", "#+.#.+#", "#+.#.+#", "#+.#.+#", ".#+++#.", "..###.."],
	"stat:flask_clear": ["..###..", "...#...", "..###..", ".#####.", "#+###+#", "#######", ".#####."],
	"stat:kill_bits": [".#.#.#.", "#######", ".#...#.", "##.+.##", ".#...#.", "#######", ".#.#.#."],
	# Snaps that share a stat with another: their own glyph (a hook, an ingot, a padlock).
	"REEL-IN": [".##..", "#..#.", ".##..", ".#...", ".#..#", ".#..#", "..##."],
	"GILDED": ["..#####", ".#+++##", "#######", "#----#.", "######."],
	"LOCKDOWN": ["..###..", ".#...#.", ".#...#.", "#######", "###+###", "###+###", "#######"],
	# Secret combos.
	"BULLET TIME": ["-.-.###", ".-.####", "-.-.###"],
	"HOT LOOP": [".##.##.", "#..#..#", "#..#..#", "#..#..#", ".##.##."],
	"FISHING BOT": [".###..#", "#####.#", "+######", "#####.#", ".###..#"],
	"CARD COUNTING": ["#####", "#+..#", "#..+#", "#.+.#", "#+..#", "#..+#", "#####"],
	"PARRY BLINK": ["#######", "#..#..#", "#..#..#", "#######", ".#.#.#.", "..###..", "...#..."],
	"DEAD-EYE": ["..###..", ".#...#.", "#.....#", "#..+..#", "#.....#", ".#...#.", "..###.."],
	"ROULETTE ROUTE": ["..###..", ".#.#.#.", "#..#..#", "###+###", "#..#..#", ".#.#.#.", "..###.."],
	"IDENTITY THEFT": ["##...##", "#######", "#.+#+.#", "###.###", ".#...#."],
	"YEET": ["..###..", ".#...#.", "#.....#", "......#", "....#.#", ".....##", "....###"],
	"PAY TO WIN": ["...#...", ".#####.", "#..#...", ".#####.", "...#..#", ".#####.", "...#..."],
	"HIGH NOON": ["...#...", "#.....#", "..###..", "#.#+#.#", "..###..", "#.....#", "...#..."],
	"PANIC ROOM": ["...#...", "..#.#..", "..#+#..", ".#.+.#.", ".#...#.", "#..+..#", "#######"],
	"ONE CUT": ["......#", ".....#.", "....#..", "#..+...", ".##....", ".##....", "#..#..."],   # M108
	"FOCUS": ["##...##", "#.....#", ".......", "...+...", ".......", "#.....#", "##...##"],   # M108.7
	"ALPHA": ["#.....#", "##...##", "#+###+#", ".#####.", ".##+##.", "..###..", "...#..."],   # M109: a beast's head
	"HIGH ROLLER": ["#######", "#.#.#.#", "#+#+#+#", "#.#.#.#", "#######", "..#.#..", ".#####."],   # M117.6: three reels on a stand
	"CHEATER": ["..###..", ".#+++#.", "#+#+#+#", "#++#++#", "#+#+#+#", ".#+++#.", "..###.."],   # M117.6: a loaded coin
	"STRATEGY MODE": ["...#...", "..###..", "..###..", "...#...", "..###..", ".#####.", "#######"],   # M128: a pawn on its base
	"SPIN CYCLE": ["..###..", ".#...##", "#....##", "#..+..#", "#.....#", ".#...#.", "..###.."],   # M129: a turn round a point
	"LAST CALL": ["#.#.#.#", "#######", "..###..", "..#.#..", ".#+++#.", "#+++++#", ".#####."],   # M129: a crowned flask
	"HIVE MIND": [".#...#.", "#+#.#+#", ".#.#.#.", "..#+#..", ".#.#.#.", "#+#.#+#", ".#...#."],   # M129: a pack of four
	"PATIENT ZERO": ["#..#..#", ".......", "...#...", "#.#+#.#", "...#...", ".......", "#..#..#"],   # M129: one spreads to its neighbours
	"RICOCHET": ["#.....#", ".#...#.", "..#.#..", "...#...", "+.+.+.+"],   # M129: a bounce and its burst
	"PIGGYBACK": ["#.....#", "#######", "#+###+#", "###+###", "##+.+##", "#######", ".#...#."],   # M129: the piggy's face
	"TIME BOMB": ["....#.#", ".....#.", "..###..", ".#####.", "##+####", ".#####.", "..###.."],   # M129: a bomb and its fuse
	"DOUBLE OR NOTHING": ["###.###", "#+#.#.#", "###.###", ".......", "###.###", "#.#.#+#", "###.###"],   # M129: two caches, one empty
	"SPEED LOADER": ["..###..", ".#+#+#.", "##...##", "#+.#.+#", "##...##", ".#+#+#.", "..###.."],   # M129: a speed loader's six rounds
	"STAMPEDE": ["#.....#", "#.....#", ".#...#.", "..###..", ".#+#+#.", ".#####.", "..#.#.."],   # M129: a bull's head, horns up
	"BLADE DANCE": ["..#...#", ".#...#.", "#...#..", "...#...", "..#...#", ".#...#.", "#...#.."],   # M129: three cuts in a row
	"POLARITY": ["###.+..", "#....+.", "#.....+", "#......", "#.....+", "#....+.", "###.+.."],   # M130: a magnet's poles and its field
	"COLD STORAGE": ["...#...", "#.###.#", ".#.#.#.", "###+###", ".#.#.#.", "#.###.#", "...#..."],   # M130: a snowflake (the bank's vault, cold)
	"LIGHTNING ROD": ["..#...+", ".###.+.", "..#.+..", "..#..+.", "..#.+..", "..#+...", "#####.."],   # M130: a rod and the bolt it draws
	"SCRAPYARD": ["##...##", "#+#.#+#", ".#...#.", "...#...", ".#...#.", "#+#.#+#", "##...##"],   # M130: a crate in four flying pieces
	"COOLANT": ["...#...", "..#.#..", ".#...#.", "#..+..#", "#.+++.#", ".#...#.", "..###.."],   # M132: a drop of coolant, the cold in it
	"RED HOT": ["...+...", "..#+#..", "..#+#..", ".#+++#.", "#++#++#", "#+###+#", ".#####."],   # M132: a flame, its hot core
	"HOTFIX": ["#####..", "#...##.", "#+##.##", "#.....#", "#+###.#", "#.....#", "#######"],   # M137: a page of patch notes, its corner folded
	"CLICK TO HOOK": ["#......", "##.....", "#+#....", "#++#...", "###..#.", "....#.#", ".....##"],   # M137.2: the pointer, the hook's claw at its tip
	"COPY PASTE": ["####...", "#++#...", "#++#...", "#######", "...#++#", "...#++#", "...####"],   # M137.2: a crate and its copy
	"IN TIME": ["..###..", ".#.+.#.", "#..+..#", "#..+..#", "#.....#", ".#...#.", "..###.."],   # M137.2: a clock face, its hand on the beat
	"MUTAGEN": ["#.....#", ".#...#.", "..+++..", "...#...", "..+++..", ".#...#.", "#.....#"],   # M138.2: a twist of two strands (the rule, and yours)
	"GUN DOG": ["#####..", "#+####.", "..##...", "..#..#.", "....#.#", "...#+#.", "...###."],   # M138.2: a gun over a paw
	"BLOWBACK": ["#..#..#", ".#.#.#.", "..+++..", "###+###", "..+++..", ".#.#.#.", "#..#..#"],   # M138.2: the vent's burst
	"CTRL+Z": ["..###..", ".#...#.", "+++..#.", ".+.####", "...#++#", "...#++#", "...####"],   # M138.2: the rewind arrow over a crate
	"QUANTIZE": ["+.#.#.#", ".+.....", "#.+.#.#", "...+...", "#.#.+.#", ".....+.", "#.#.#.+"],   # M138: the tile grid's corners, a step on each beat down it
	# Timed buffs.
	"OVERDRIVE": ["#...#..", ".#...#.", "..+...+", ".#...#.", "#...#.."],   # M108: Parry overclocked
	"QUICK-DRAW": ["######+", "######.", ".##.#..", ".##....", ".##...."],
	"CRATE BOOTS": [".###...", ".###...", ".####..", ".######", "#######"],
	"CRATE MAG": ["###.###", "#+#.#+#", "###.###", "#+#.#+#", "###.###", "#+#.#+#", "###.###"],
	# Anything else.
	"": ["...#...", "..###..", ".##+##.", "###+###", ".#####.", "..###..", "...#..."],
}


## M94.2: which glyph the buff `name` wears (a key of GLYPHS): its own by name, else by the stat
## it gives (`stat`, the caller's: a snap's), else "".
static func glyph_key(name: String, stat := "") -> String:
	if name != "" and GLYPHS.has(name):
		return name
	if stat != "" and GLYPHS.has("stat:" + stat):
		return "stat:" + stat
	return ""


## A buff chip, CHIP x CHIP_H (M98, owner 2026-12-09): an ink line, a 1 px rim in `rim` (5
## colours, one tone under the glyph's so the glyph reads first), a dark 9 x 9 seat, and `rows`
## (a glyph, GLYPHS) in `tones` in its middle: a 1 px gutter keeps it off the rim. Under the seat
## a 2 px foot strip carries the state, so nothing covers the glyph: a snap's (`kind` "snap")
## three pips, `n` of them lit (its link's seams; at three the rim brightens too); a timed buff's
## (`frac` >= 0) time left; solid for the rest. A secret combo (`kind` "secret") has cut
## corners. `boosted`: the armory's LINK BOOST raised it, a gold corner.
static func buff_chip(rows: Array, tones: Array, rim: Array, frac := -1.0, white := false, kind := "", n := 1, boosted := false) -> KitBuf:
	var g := KitBuf.new(CHIP, CHIP_H)
	var k := KitArt.ink()
	var hot := (kind == "snap" or kind == "legend") and n >= 3   # M127: a legendary's pulse lights it the same way
	g.rect(1, 0, CHIP - 2, CHIP_H, k).rect(0, 1, CHIP, CHIP_H - 2, k)
	g.rect(1, 1, CHIP - 2, CHIP_H - 2, rim[3] if hot else rim[2]).rect(1, 1, CHIP - 2, 1, rim[4] if hot else rim[3])
	g.rect(2, 2, GLYPH + 2, GLYPH + 2, KitArt.c("ink", 1))
	var at := glyph_origin(rows)
	g.grid(rows, {"#": tones[3], "+": tones[4], "-": tones[2]}, 3 + at.x, 3 + at.y)
	var fy := CHIP_H - 3
	if kind == "snap":
		for i in 3:
			g.rect(1 + i * 4, fy, 3, 2, rim[4] if i < n else rim[0])
			if i < n:
				g.rect(1 + i * 4, fy + 1, 3, 1, rim[3])
		g.rect(4, fy, 1, 2, k).rect(8, fy, 1, 2, k)
	elif frac >= 0.0:
		var lit := clampi(ceili(frac * (CHIP - 2)), 0, CHIP - 2)
		g.rect(1, fy, CHIP - 2, 2, k).rect(1, fy, lit, 2, rim[4]).rect(1, fy + 1, lit, 1, rim[3])
	else:
		g.rect(1, fy + 1, CHIP - 2, 1, rim[1])
	if kind == "secret" or kind == "legend":   # M127: a legendary (gold) is a secret combo too
		cut_corners(g)
	if boosted:
		var gd := KitArt.ramp("gold")
		g.put(CHIP - 4, 1, gd[2]).put(CHIP - 3, 1, gd[3]).put(CHIP - 2, 1, gd[4]).put(CHIP - 2, 2, gd[3]).put(CHIP - 2, 3, gd[2])
	return g.flashed() if white else g


## A secret combo's frame: the buffer's four corners cut (its outline one step in).
static func cut_corners(g: KitBuf) -> void:
	var k := KitArt.ink()
	for q: Array in [[0, 0, 1, 1], [g.w - 1, 0, -1, 1], [0, g.h - 1, 1, -1], [g.w - 1, g.h - 1, -1, -1]]:
		var x := int(q[0])
		var y := int(q[1])
		g.put(x + int(q[2]), y, KitBuf.CLEAR).put(x, y + int(q[3]), KitBuf.CLEAR)
		g.put(x + int(q[2]), y + int(q[3]), k)


## M95.2 (owner 2026-12-08): the box a glyph's drawn pixels fill on its grid (ZERO size: empty).
static func glyph_box(rows: Array) -> Rect2i:
	var x0 := GLYPH
	var y0 := GLYPH
	var x1 := -1
	var y1 := -1
	for y in mini(rows.size(), GLYPH):
		var line := String(rows[y])
		for x in mini(line.length(), GLYPH):
			if line[x] != ".":
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1) if x1 >= 0 else Rect2i()


## Where a glyph's grid goes on the GLYPH x GLYPH middle of the seat so that its drawn box is
## centred (M98: every glyph is odd wide and odd high, so the margins are equal).
static func glyph_origin(rows: Array) -> Vector2i:
	var box := glyph_box(rows)
	if box.size == Vector2i.ZERO:
		return Vector2i.ZERO
	return Vector2i(maxi(0, GLYPH - box.size.x) / 2 - box.position.x, maxi(0, GLYPH - box.size.y) / 2 - box.position.y)


static func bar_size(slots: int) -> Vector2i:
	return Vector2i(7 + slots * SLOT + 5, BUFF_H)


## Slot `i`'s chip place on the bar (art px from its top-left).
static func slot_at(i: int) -> Vector2i:
	return Vector2i(7 + i * SLOT, 2)


## The buff bar's board: the status bar's look (mint board, bevel, the brass rail), lower, an
## empty dark seat per slot.
static func bar_case(slots: int) -> KitBuf:
	var sz := bar_size(slots)
	var g := KitBuf.new(sz.x, sz.y + 1)
	g.tint(1, 1, sz.x, sz.y, KitArt.SHADE)
	KitReadout.board(g, 0, 0, sz.x, sz.y, false)
	for i in slots:
		var p := slot_at(i)
		g.rect(p.x + 1, p.y, CHIP - 2, CHIP_H, KitArt.ink()).rect(p.x, p.y + 1, CHIP, CHIP_H - 2, KitArt.ink())
		g.rect(p.x + 1, p.y + 1, CHIP - 2, CHIP_H - 2, KitArt.c("ink", 1))
	g.rect(7, sz.y - 2, sz.x - 14, 1, KitArt.c("gold", 1))
	return g


# --- M94: the HUD's connectors and the live rack's edge pins ---------------------------------------

## M94.4 (owner 2026-12-07): the status bar plugs into the rack like an M.2 card: a dark slot
## socket on the rack's gold border (7 x 18: ink body, a grey lip, a gold retention clip at each
## end, a status LED; `led` 0 off, 1 red, 2 mint), drawn from the border's x - 1.
static func m2_slot(led: int) -> KitBuf:
	var g := KitBuf.new(7, 18)
	var gr := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(0, 1, 7, 16, k).rect(1, 0, 5, 18, k)
	g.rect(1, 2, 5, 14, KitArt.c("ink", 1))
	g.rect(1, 1, 5, 1, gr[2]).rect(1, 16, 5, 1, gr[1])
	g.rect(1, 1, 2, 2, gd[3]).put(1, 1, gd[4]).rect(1, 15, 2, 2, gd[2]).put(1, 15, gd[3])
	g.put(5, 1, [KitArt.c("ink", 3), KitArt.c("red", 3), KitArt.c("mint", 3)][clampi(led, 0, 2)])
	# M113: the mouth the fingers go into (the socket now sits over them): a lit metal lip.
	g.rect(5, 3, 1, 12, gr[2]).rect(4, 3, 1, 12, gr[0])
	return g


## M94.4: the status bar's tongue seated in the slot (5 x 14): a strip of its board with five gold
## contact fingers (2 px each, 1 px apart) and the key notch between the third and the fourth.
## `lit`: the finger a pickup's pulse is on (0..4; 5: all of them; -1: none) goes white.
static func m2_fingers(lit := -1) -> KitBuf:
	var g := KitBuf.new(5, 14)
	var gd := KitArt.ramp("gold")
	g.rect(0, 0, 5, 14, KitArt.c("mint", 1))
	for j in 5:
		var on := lit == j or lit == 5
		g.rect(0, j * 3, 5, 2, KitArt.WHITE if on else gd[3])
		if not on:
			g.rect(0, j * 3, 5, 1, gd[4]).put(4, j * 3 + 1, gd[2])
	g.rect(0, 8, 2, 1, KitArt.ink())
	return g


## M94: the USB port (5 x 12; M94.4: no longer drawn, the M.2 slot took its place).
static func usb_port() -> KitBuf:
	var g := KitBuf.new(5, 12)
	var gr := KitArt.ramp("grey")
	g.rect(0, 1, 5, 10, KitArt.ink()).rect(1, 0, 3, 12, KitArt.ink())
	g.rect(1, 2, 3, 8, gr[1]).rect(1, 2, 3, 1, gr[2]).rect(2, 3, 2, 6, KitArt.ink())
	return g


## The USB plug (8 x 10): a metal shell with its two square holes, gold contacts at its tip (the
## right: they enter the status bar), an LED on top. `led` 0 off, 1 red, 2 mint. `lit`: a surge
## is arriving, the contacts go white.
static func usb_plug(led: int, lit := false) -> KitBuf:
	var g := KitBuf.new(8, 10)
	var gr := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(0, 1, 6, 8, k).rect(1, 0, 4, 10, k)
	g.rect(1, 1, 4, 8, gr[2]).rect(1, 1, 4, 1, gr[4]).rect(1, 8, 4, 1, gr[1]).rect(1, 1, 1, 8, gr[3])
	g.rect(2, 3, 2, 2, k).rect(2, 6, 2, 2, k)
	g.rect(5, 2, 3, 6, k)
	for j in 3:
		g.rect(6, 2 + j * 2, 2, 1, KitArt.WHITE if lit else gd[3 if j != 1 else 4])
	var col: Color = [KitArt.c("ink", 3), KitArt.c("red", 3), KitArt.c("mint", 3)][clampi(led, 0, 2)]
	g.rect(4, 1, 1, 1, col)
	return g
