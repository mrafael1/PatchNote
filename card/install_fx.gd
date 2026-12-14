class_name InstallFx
extends Node2D
## M74b (owner 2026-12-03, the v14 mockup's scenes 4a-4d): the acquiring effect. Every time a
## module goes into a bay (a first slot, a swap, a chip taken back from the floor) a small
## terminal-style install plate unfolds from the tower's edge beside that bay, types "> TITLE",
## shows a row of two or three icons that hint at what it does, then breaks up in scan lines. In
## the room, one hint per module plays round the player (Time-reload: a ring sweeps through its
## gold window; Auto-fire: a bracket flies from the player to the nearest enemy; Infinite ammo:
## the rounds row rolls into an infinity belt; the others a smaller sign). Under a second, after
## the chip seats; nothing pauses and the room's middle stays clear. Under reduce_flashing the
## plate just appears and goes (no typing, no break-up) and the room shows nothing.
## On the machine's art layer (art px of the frame). Presentation only: it reads the run.
## M74d (owner playtest): the plate stays readable, about two seconds in all: it types as before,
## then holds whole (Tuning.card_install_hold), then breaks up; the room's hint keeps the old
## 8 fps timeline. Under reduce_flashing it just shows for Tuning.card_install_plain. The plate
## shows the module's state (V0.1 / 1.0 / OC). `hover`: the plate of a module unit under the
## mouse (whole at once, no hint, held while `held`, gone Tuning.card_hover_linger after).

const TICK := 0.125          ## the mockup's 8 fps
const TICKS := 7             ## the room's hint: f0 0-1, f1 2-3, f2 4-5, f3 6
const BREAK := 2             ## M74d: the plate's break-up, in ticks
const STATE_TAGS: Array[String] = ["V0.1", "1.0", "OC"]
const PLATE_X := 108         ## the frame's x of the plate (the tower's edge is 102)
## M117.5: the HUD's infinity mark (KitCard.INFINITY) at 19 x 9, 1 px strokes, the loops crossing.
const INF_MARK := ["..XXXX.......XXXX..", ".X....X.....X....X.", "X......X...X......X", "X.......X.X.......X", "X........X........X",
	"X.......X.X.......X", "X......X...X......X", ".X....X.....X....X.", "..XXXX.......XXXX.."]
const HOURGLASS := ["XXXXXXX", ".XoooX.", "..XoX..", "...X...", "..XoX..", ".XoooX.", "XXXXXXX"]
const ARROW := ["X..", ".X.", "..X", ".X.", "X.."]
## The modules whose effect shows in the room (the rest: the plate and an icon pop over the head).
const ROOM_HINTS := ["time_reload", "auto_fire", "infinite_ammo", "slow_motion", "teleport", "booster", "gold", "lucky_7"]

var id := ""
var bay := 0
var game: CardGame
var plain := false
var delay := Tower.FLY       ## the chip seats first
var time_shift := 0          ## msec (tests)
var state := -1              ## M74d: the module's state on the plate (-1: none)
var hover := false           ## M74d: the plate of the unit under the mouse
var held := true             ## ...while the mouse is on it
var upgrade := false         ## M74e: the boss core's upgrade: the plate of the new state at once, no room hint
var _t0 := 0
var _left_at := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4
	_t0 = Time.get_ticks_msec()
	plain = SaveGame.reduce_flashing()
	if hover or upgrade:
		delay = 0.0
	elif plain:
		delay = Tower.PLAIN_FLY


## Seconds since the chip seated (negative before).
func age() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0 - delay


## How long the effect lasts once the chip has seated.
func duration() -> float:
	return Tuning.card_install_plain if plain else TICK * (4 + BREAK) + Tuning.card_install_hold


## M74d: the mouse left a hover plate: it goes Tuning.card_hover_linger later.
func release() -> void:
	if held:
		held = false
		_left_at = Time.get_ticks_msec() + time_shift


func done() -> bool:
	if hover:
		return not held and (Time.get_ticks_msec() + time_shift - _left_at) / 1000.0 >= Tuning.card_hover_linger
	return age() >= duration()


## The plate's frame: 0 it opens, 1 the name types, 2 whole with its hints (held), 3 it breaks
## up. -1 before the chip seats or after the end.
func frame() -> int:
	if hover:
		return -1 if done() else 2
	var a := age()
	if a < 0.0 or a >= duration():
		return -1
	if plain:
		return 2
	if a < TICK * 2:
		return 0
	if a < TICK * 4:
		return 1
	return 2 if a < duration() - TICK * BREAK else 3


## The room hint's frame on the mockup's 8 fps timeline (0..3; -1 none).
func hint_frame() -> int:
	var a := age()
	if hover or upgrade or plain or a < 0.0 or a >= TICK * TICKS:
		return -1
	var u := int(a / TICK)
	return 0 if u < 2 else (1 if u < 4 else (2 if u < 6 else 3))


## The letters typed so far.
func typed() -> String:
	var name := CardModules.title_of(id).to_upper()
	match frame():
		0:
			return ""
		1:
			return name.substr(0, ceili(name.length() * 0.55))
	return name


## True when the room shows this module's hint now (never under reduce_flashing).
func hint_shown() -> bool:
	return hint_frame() >= 0 and id in ROOM_HINTS and _hint_at() != Vector2.INF


func _process(_delta: float) -> void:
	if done():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var f := frame()
	if f < 0 or id == "":
		return
	var k := int(Time.get_ticks_msec() / 125.0)
	var y := KitTower.unit_y(bay) + 10
	var r := KitCard.tag_ramp(CardModules.tag_of(id))
	# The connector tab on the tower's edge.
	var k_ink := KitArt.ink()
	draw_rect(Rect2(102, y + 4, 6, 7), k_ink)
	draw_rect(Rect2(102, y + 5, 6, 5), r[2])
	draw_rect(Rect2(102, y + 5, 6, 1), r[4])
	var pid := id
	var cursor := f < 3 and (f < 2 or k % 2 == 0) and not hover
	var st := state
	var plate := KitArt.tex_of("iplate|%s|%d|%d|%d|%s" % [pid, f, int(cursor), st, KitCard.mod_key(pid, "")], func() -> KitBuf: return InstallFx.plate_buf(pid, f, cursor, st))
	if f < 3:
		draw_texture(plate, Vector2(PLATE_X, y))
	else:
		for j in plate.get_height():
			if (j + (k >> 1)) % 2:
				draw_texture_rect_region(plate, Rect2(PLATE_X, y + j, plate.get_width(), 1), Rect2(0, j, plate.get_width(), 1))
	if hint_shown():
		_draw_hint(hint_frame(), k)


# --- the plate ---------------------------------------------------------------------------------

## The plate at frame `f` (0..3): a dark terminal tag in its tag's colour, "> " and the typed
## name, a cursor while it types, the icon row from frame 2 (the mockup's plate()). M74d:
## `state` (0..2; -1 none) shows as a tag at the title row's end from frame 1.
static func plate_buf(id: String, f: int, cursor: bool, state := -1) -> KitBuf:
	var r := KitCard.tag_ramp(CardModules.tag_of(id))
	var name := CardModules.title_of(id).to_upper()
	var tag: String = STATE_TAGS[state] if state >= 0 and state < STATE_TAGS.size() and f >= 1 else ""
	var tag_w := KitArt.text_width(tag) + 4 if tag != "" else 0
	var w := 24 if f == 0 else maxi(KitArt.text_width(name) + 26 + (tag_w + 4 if tag != "" else 0), 66)
	# M117.5: the icon row, cropped to what it draws; the plate is wide enough for it (5 px clear on its right).
	var row: KitBuf = hint_row(id) if f >= 2 else null
	if row != null:
		w = maxi(w, ROW_X + row.w + 6)
	var h := 32 if f >= 2 else 15   # M117.5: 32 (was 31): the tallest icons (14 rows) keep 1 px each side
	var n := 0 if f == 0 else (ceili(name.length() * 0.55) if f == 1 else name.length())
	var shown := name.substr(0, n)
	var m := KitArt.ramp("mint")
	var g := KitBuf.new(w, h)
	var k := KitArt.ink()
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k).rect(1, 1, w - 2, h - 2, KitArt.DEEP).rect(1, 1, w - 2, 1, m[1])
	g.rect(1, 1, 3, h - 2, r[2]).rect(1, 1, 3, 1, r[4])
	for j in range(3, h - 1, 2):
		g.tint(4, j, w - 5, 1, KitArt.alpha(m[3], 0.05))
	g.grid(ARROW, {"X": m[3]}, 7, 5)
	if shown != "":
		KitArt.text(g, shown, 13, 4, Color.WHITE)
	if cursor:
		g.rect(13 + (KitArt.text_width(shown) + 2 if n > 0 else 0), 4, 4, 7, m[3])
	elif f < 3:
		g.rect(13 + (KitArt.text_width(shown) + 2 if n > 0 else 0), 4, 4, 7, m[1])
	if tag != "":
		var tc: Color = [KitArt.c("bone", 3), m[3], KitArt.c("gold", 4)][state]
		g.rect(w - tag_w - 4, 2, tag_w, 11, k).rect(w - tag_w - 3, 3, tag_w - 2, 9, KitArt.c("ink", 1))
		KitArt.text(g, tag, w - tag_w - 2, 4, tc)
	if f >= 2:
		g.rect(5, 14, w - 7, 1, m[0])
		# M117.5 (owner): the row at its old left anchor (ROW_X) and centred in rows 16..29, the same
		# margin top and bottom, 1 px clear above the bottom ink (row 31).
		g.blit(row, ROW_X, ROW_Y + (ROW_H - row.h) / 2)
	return g


const ROW_X := 9             ## M117.5: the icon row's left anchor (as before)
const ROW_Y := 16            ## M117.5: the icon row's band on the plate, rows 16..29
const ROW_H := 14
const GAP := 4               ## between the icon, the chevron and the sign


## M117.5: a buffer cropped to what it draws (a 1 x 1 clear one when it draws nothing).
static func _crop(b: KitBuf) -> KitBuf:
	var r := b.img.get_used_rect()
	if r.size.x <= 0 or r.size.y <= 0:
		return KitBuf.new(1, 1)
	var o := KitBuf.new(r.size.x, r.size.y)
	o.img.blit_rect(b.img, r, Vector2i.ZERO)
	return o


## M117.5: the plate's icon row as one buffer, cropped, at most ROW_H tall: the module's icon (its
## content, not its 16 px cell), a chevron, the sign, each centred on the row's middle.
static func hint_row(id: String) -> KitBuf:
	var t := KitBuf.new(120, 16)
	hints(t, id, 0, 1)
	var row := _crop(t)
	if row.h > ROW_H:
		push_warning("InstallFx: %s's icon row is %d px tall" % [id, row.h])
	return row


static func _round(g: KitBuf, x: int, y: int, hot: bool) -> void:
	g.rect(x, y, 6, 11, KitArt.ink()).rect(x + 1, y + 3, 4, 7, KitArt.c("red", 2) if hot else KitArt.c("gold", 3))
	g.rect(x + 1, y + 3, 1, 7, KitArt.c("red", 4) if hot else KitArt.c("gold", 4))
	g.rect(x + 1, y + 1, 4, 2, Color.WHITE if hot else KitArt.c("orange", 3))


static func _chev(g: KitBuf, x: int, y: int) -> void:
	g.grid(["X..", ".X.", "..X", ".X.", "X.."], {"X": KitArt.c("bone", 3)}, x, y - 2)


## The plate's icon row (12 px tall) at x, y: what goes in, an arrow, what comes out.
static func hints(g: KitBuf, id: String, x: int, y: int) -> void:
	var k := KitArt.ink()
	var r := KitCard.tag_ramp(CardModules.tag_of(id))
	match id:
		"time_reload":
			# A timing bar with its gold window -> three hot rounds.
			g.rect(x, y + 2, 24, 8, k).rect(x + 1, y + 3, 22, 6, KitArt.c("ink", 1)).rect(x + 9, y + 3, 8, 6, KitArt.c("mint", 2)).rect(x + 9, y + 3, 8, 1, KitArt.c("mint", 4))
			g.rect(x + 17, y + 3, 4, 6, KitArt.c("gold", 3)).rect(x + 17, y + 3, 4, 1, KitArt.c("gold", 4))
			g.rect(x + 17, y, 4, 12, k).rect(x + 18, y + 1, 2, 10, Color.WHITE)
			_chev(g, x + 28, y + 5)
			for i in 3:
				_round(g, x + 35 + i * 6, y, true)
		"auto_fire":
			# A crosshair -> a stream of shots.
			g.disc(x + 6, y + 6, 6.0, k).disc(x + 6, y + 6, 5.0, KitArt.c("cyan", 3)).disc(x + 6, y + 6, 3.0, KitArt.c("ink", 1))
			g.rect(x, y + 6, 13, 1, k).rect(x + 6, y, 1, 13, k).rect(x + 5, y + 5, 3, 3, KitArt.c("gold", 4))
			_chev(g, x + 17, y + 6)
			for i in 3:
				g.rect(x + 24 + i * 9, y + 3, 7, 6, k).rect(x + 25 + i * 9, y + 4, 5, 4, KitArt.c("gold", 3))
				g.rect(x + 25 + i * 9, y + 4, 5, 1, KitArt.c("gold", 4)).rect(x + 25 + i * 9, y + 4, 1, 4, KitArt.c("orange", 3))
		"infinite_ammo":
			# Rounds -> infinity.
			for i in 2:
				_round(g, x + i * 6, y, false)
			_chev(g, x + 16, y + 5)
			# M117.5 (owner: it read as glasses): the HUD's infinity mark (KitCard.INFINITY), redrawn at
			# 19 x 9 with 1 px strokes so its crossing shows (x2 blocks read as two rings), on its ink shadow.
			g.grid(INF_MARK, {"X": k}, x + 24, y + 3).grid(INF_MARK, {"X": Color.WHITE}, x + 23, y + 2)
		_:
			# The module's icon -> the sign of what it does.
			# M117.5: the icon's content (never cropped) and the sign, each centred on the row's middle
			# (y + 6.5 of a 14 px band); the chevron GAP px after the icon, the sign GAP px after it.
			var ic := _crop(KitCard.icon(id, CardModules.tag_of(id)))
			g.blit(ic, x, y + (ROW_H - ic.h) / 2)
			var cx := x + ic.w + GAP
			_chev(g, cx, y + 6)
			var sb := KitBuf.new(48, 16)
			_sign(sb, id, 0, 1, r)
			var sg := _crop(sb)
			g.blit(sg, cx + 3 + GAP, y + (ROW_H - sg.h) / 2)


## The small sign after the arrow (12 px tall).
static func _sign(g: KitBuf, id: String, x: int, y: int, r: Array) -> void:
	var k := KitArt.ink()
	match id:
		"slow_motion":
			g.grid(HOURGLASS, {"X": r[3], "o": KitArt.c("gold", 4)}, x, y + 2)
			g.rect(x + 10, y + 3, 9, 1, r[2]).rect(x + 10, y + 7, 6, 1, r[2])
		"teleport":
			for i in 2:
				g.rect(x + i * 12, y + 1, 7, 10, k).rect(x + 1 + i * 12, y + 2, 5, 8, r[3] if i == 1 else KitArt.c("ink", 2))
			g.rect(x + 8, y + 5, 3, 1, r[4])
		"booster":
			var mg := KitArt.ramp("magenta")
			g.rect(x, y, 9, 12, k).rect(x + 1, y + 1, 7, 10, mg[2]).rect(x + 1, y + 1, 7, 2, mg[3]).rect(x + 4, y + 4, 1, 5, KitArt.c("gold", 4)).rect(x + 2, y + 6, 5, 1, KitArt.c("gold", 4))
			g.rect(x + 11, y + 2, 7, 9, k).rect(x + 12, y + 3, 5, 7, KitArt.c("bone", 3))
		"gold":
			KitCard.sym(g, 0, x, y + 1)
			g.rect(x + 12, y + 1, 1, 5, Color.WHITE).rect(x + 10, y + 3, 5, 1, Color.WHITE)
		"lucky_7":
			# M134.1 (the clover icon): a draw made better: a skull struck out, then a gem.
			g.grid(KitCard.SKULL, {"W": KitArt.c("ink", 3), "k": KitArt.c("bone", 2)}, x, y + 2)
			for i in 9:
				g.put(x + i, y + 10 - i, KitArt.c("red", 3))
			_chev(g, x + 12, y + 6)
			KitCard.sym(g, 2, x + 17, y + 1)
		"level_up":
			for i in 2:
				g.grid(["...X...", "..XXX..", ".XXXXX.", "XXXXXXX"], {"X": r[3 - i]}, x, y + 2 + i * 5)
		# M75.
		"quick_draw":
			# Switch -> a big round.
			g.grid(["X...X", "XX.XX", ".XXX.", "XX.XX", "X...X"], {"X": r[3]}, x, y + 3)
			g.rect(x + 9, y + 2, 9, 8, k).rect(x + 10, y + 3, 4, 6, KitArt.c("orange", 3)).rect(x + 14, y + 3, 3, 6, KitArt.c("gold", 3)).rect(x + 10, y + 3, 7, 1, Color.WHITE)
		"grapple":
			# A bug pulled in.
			g.grid(KitMods.BUG, {"X": KitArt.c("red", 3), "k": k}, x, y + 3)
			for i in 3:
				g.rect(x + 7 + i * 4, y + 5, 2, 1, KitArt.c("grey", 3))
			g.grid(["X..", ".X.", "..X", ".X.", "X.."], {"X": r[3]}, x + 15, y + 3)
		"flask":
			# A heart, refilling.
			KitCard.heart_icon(g, x, y + 3)
			g.rect(x + 10, y + 5, 5, 1, Color.WHITE).rect(x + 12, y + 3, 1, 5, Color.WHITE)
		# M130.
		"magnet":
			# A bit flying into the poles.
			g.blit(KitMods5.horseshoe(7, 7, 3, 2), x, y + 1)
			for i in 2:
				g.rect(x + 10 + i * 3, y + 5, 2, 1, KitArt.c("cyan", 3))
			KitCard.sym(g, 0, x + 16, y + 1)
		# M132.
		"overheat":
			# A thermometer in the red, heat rising off it.
			KitMods6.thermo(g, x + 1, y, 12, 0.85)
			KitMods6.wave(g, x + 9, y + 1, 8, 0, KitArt.c("orange", 4))
			KitMods6.wave(g, x + 13, y + 3, 6, 3, KitArt.c("orange", 2))
		# M133.
		"undo":
			# A double back arrow, the dotted path it runs back along, the player at its end.
			KitMods6.undo_sign(g, x, y)
		# M134.
		"cursor":
			# A bug, the pointer poking it, a spark at its tip.
			KitMods6.cursor_sign(g, x, y)
		# M135.
		"port_forwarding":
			# Port A, a dotted link, port B, a shot leaving it.
			KitMods6.port_sign(g, x, y)
		# M136.
		"clock":
			# The metronome, then three beats (the third the burst's gold).
			KitMods6.clock_sign(g, x, y)
		# M131.
		"trace":
			# A loop of copper closing round a bug, a spark on it.
			KitMods5.loop(g, x, y + 1, 11, 10, KitArt.ramp("orange"), true)
			g.grid(KitMods.BUG, {"X": KitArt.c("red", 3), "k": k}, x + 3, y + 4)
			g.grid(["..X", ".X.", "XXX", ".X.", "X.."], {"X": KitArt.c("cyan", 4)}, x + 14, y + 3)
		# M109.
		"trainer":
			# Its key: E (M114: the interact key on the player's layout).
			KitCard.key(g, x, y, KitCard.use_key, true)
		# M108.
		"katana":
			# M108.3: one strong slash: a long cut, its diamond at the end.
			g.rect(x, y + 6, 13, 1, r[3]).rect(x + 3, y + 5, 8, 1, Color.WHITE)
			g.grid(KitMods3.CUT, {"X": KitArt.c("gold", 4)}, x + 13, y + 4)
		"parry", "transform":
			# Its key (M109.2: the module key it holds now; SPACE spelled out).
			var cap := KitCard.mod_key(id, "SPACE")
			if cap != "SPACE":
				KitCard.key(g, x, y, cap, true)
				return
			var tw := KitArt.text_width("SPACE")
			g.rect(x, y, tw + 4, 12, k).rect(x + 1, y + 1, tw + 2, 9, KitArt.c("bone", 3)).rect(x + 1, y + 1, tw + 2, 1, Color.WHITE)
			g.rect(x + 1, y + 10, tw + 2, 1, KitArt.c("bone", 1))
			KitArt.text(g, "SPACE", x + 2, y + 2, k)
		"mutation":
			# A door with a rule on it.
			g.rect(x, y, 10, 12, k).rect(x + 1, y + 1, 8, 11, KitArt.c("ink", 2))
			KitMods2.rule_icon(g, "ice", x + 12, y + 1)
		"bank":
			# A coin into the bank (M82, v17: the memory-bank chip, its icon's rows 1..13).
			KitCard.sym(g, 0, x, y + 1)
			g.blit(KitMods2.icon("bank", []), x + 10, y - 2)
		"shop":
			# Bits -> a heart.
			KitCard.sym(g, 0, x, y + 1)
			KitCard.heart_icon(g, x + 11, y + 3)
		"path":
			# M76: a door -> the room you choose (two cards, one of them gold).
			g.rect(x, y, 8, 12, k).rect(x + 1, y + 1, 6, 11, KitArt.c("ink", 2))
			g.rect(x + 10, y + 1, 9, 11, KitArt.c("gold", 3)).rect(x + 11, y + 2, 7, 9, KitArt.c("ink", 2))
			KitProps.icon(g, KitStage.ELITE, x + 11, y + 3)
		"fusion":
			# M77: two guns -> one legendary (magenta).
			g.rect(x, y, 6, 5, KitArt.c("bone", 3)).rect(x, y + 7, 6, 5, KitArt.c("cyan", 3))
			g.rect(x + 7, y + 5, 3, 1, r[4]).rect(x + 7, y + 6, 3, 1, r[4])
			g.rect(x + 11, y + 2, 8, 8, k).rect(x + 12, y + 3, 6, 6, KitArt.c("magenta", 3)).put(x + 13, y + 4, Color.WHITE)
		"evolve":
			# M82 (the Evolve swap: a fresh chip is a PROTOTYPE, which boosts the dash): speed lines, a
			# lime dash arrow and a spark (the dash recovering faster). Revert with the swap commit.
			g.rect(x, y + 4, 5, 1, KitArt.c("bone", 2)).rect(x + 2, y + 6, 5, 1, KitArt.c("bone", 3)).rect(x, y + 8, 5, 1, KitArt.c("bone", 2))
			g.grid(["X..X..", "XX.XX.", "XXXXXX", "XX.XX.", "X..X.."], {"X": KitArt.c("lime", 4)}, x + 8, y + 4)
			g.grid([".l.", "lWl", ".l."], {"l": KitArt.c("lime", 3), "W": Color.WHITE}, x + 15, y)
		# M117.5 (owner: no more cross on these six).
		"anticipation":
			# The attack's tell: a red warning sign (a white !), then the shot's dotted path before it flies.
			var rd := KitArt.ramp("red")
			g.grid(["....X....", "...XXX...", "...XkX...", "..XXkXX..", "..XXkXX..", ".XXXXXXX.", ".XXXkXXX.", "XXXXXXXXX"],
					{"X": rd[3], "k": Color.WHITE}, x, y + 2)
			for i in 3:
				g.rect(x + 11 + i * 3, y + 6, 2, 1, rd[2])
			g.rect(x + 20, y + 5, 3, 3, k).put(x + 21, y + 6, rd[4])
		"champion":
			# A crowned enemy, then the bits it pays.
			var gd := KitArt.ramp("gold")
			g.grid(["X.X.X", "XXXXX"], {"X": gd[4]}, x, y + 2)
			g.grid(KitMods.BUG, {"X": KitArt.c("red", 3), "k": k}, x, y + 5)
			KitCard.sym(g, 0, x + 8, y + 2)
		"crates":
			# What a broken crate gives: bits or a heart.
			KitCard.sym(g, 0, x, y + 2)
			g.line(x + 11, y + 9, x + 13, y + 3, KitArt.c("bone", 3))
			KitCard.heart_icon(g, x + 15, y + 4)
		"locked_room":
			# The data cache the cleared room opens, its lid glinting.
			var gd := KitArt.ramp("gold")
			g.rect(x, y + 3, 13, 9, k).rect(x + 1, y + 4, 11, 7, gd[2]).rect(x + 1, y + 4, 11, 2, gd[3]).rect(x + 1, y + 4, 11, 1, gd[4])
			g.rect(x + 1, y + 6, 11, 1, k).rect(x + 5, y + 6, 3, 3, k).put(x + 6, y + 7, KitArt.c("mint", 4))
			g.grid([".W.", "WWW", ".W."], {"W": Color.WHITE}, x + 11, y + 1)
		"swarm":
			# More, smaller enemies, each with its mint mark.
			for p: Vector2i in [Vector2i(0, 6), Vector2i(6, 1), Vector2i(12, 6)]:
				g.grid(KitMods.BUG, {"X": KitArt.c("red", 3), "k": k}, x + p.x, y + p.y)
				g.put(x + p.x + 2, y + p.y - 1, KitArt.c("mint", 4))
		"timer":
			# Under par: PAR, then the bits it pays.
			KitArt.text(g, "PAR", x, y + 3, KitArt.c("mint", 4))
			KitCard.sym(g, 0, x + KitArt.text_width("PAR") + 2, y + 2)
		_:
			g.rect(x + 3, y + 1, 3, 10, r[3]).rect(x, y + 4, 9, 3, r[3]).rect(x + 4, y + 5, 1, 1, Color.WHITE)


# --- the room's hint ---------------------------------------------------------------------------

func _player_at() -> Vector2:
	if game == null or not is_instance_valid(game.player):
		return Vector2.INF
	return Vector2(game.room_at) + (game.player.global_position / CardGame.WORLD_PX).round()


func _enemy_at() -> Vector2:
	var p := _player_at()
	if p == Vector2.INF:
		return Vector2.INF
	var best := Vector2.INF
	var best_d := INF
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var q := Vector2(game.room_at) + ((e as Node2D).global_position / CardGame.WORLD_PX).round()
		if p.distance_to(q) < best_d:
			best_d = p.distance_to(q)
			best = q
	return best


## Where the hint plays (the player; Gold: the nearest enemy); INF: nowhere (no enemy for Gold).
func _hint_at() -> Vector2:
	if id == "gold":
		return _enemy_at()
	return _player_at()


func _draw_hint(f: int, k: int) -> void:
	var p := _player_at()
	match id:
		"time_reload":
			_reload_ring(p, f, k)
		"auto_fire":
			_auto_bracket(p, f, k)
		"infinite_ammo":
			_belt(p, f, k)
		"slow_motion":
			# The dash ring's ticks, slowing: the hourglass turns over the head.
			var fill: float = [0.25, 0.5, 0.75, 1.0][f]
			_ring(p, 17, 8, fill, KitArt.c("violet", 3), f)
			var hg := KitArt.tex_of("ifx_hourglass", func() -> KitBuf: return KitBuf.new(7, 7).grid(HOURGLASS, {"X": KitArt.c("violet", 3), "o": KitArt.c("gold", 4)}, 0, 0))
			var at := p + Vector2(-3, -34)
			if f == 1 or f == 3:
				draw_set_transform(at + Vector2(3, 3), PI if f == 3 else PI / 2.0, Vector2.ONE)
				draw_texture(hg, Vector2(-3, -3))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_texture(hg, at)
		"teleport":
			# A ghost of the player blinks ahead, then back.
			var dx: int = [10, 22, 30, 30][f]
			for s: int in [-1, 1]:
				if (k + (1 if s > 0 else 0)) % 2 == 0 or f == 2:
					_ghost(p + Vector2(dx * s, 0), KitArt.c("lime", 3), 0.55 if f < 3 else 0.3)
		"booster":
			var y: int = [-24, -30, -36, -38][f]
			var pk := KitArt.tex_of("ifx_pack", InstallFx._pack_buf)
			draw_texture(pk, p + Vector2(-6, y - 19))
			if f >= 1:
				_pop_ring(p + Vector2(0, y - 10), f - 1, Color.WHITE)
		"gold":
			var e := _hint_at()
			var gd := KitArt.ramp("gold")
			var s: int = [2, 4, 6, 3][f]
			draw_rect(Rect2(e.x - s, e.y - 10, s * 2 + 1, 1), gd[4] if f != 2 else Color.WHITE)
			draw_rect(Rect2(e.x, e.y - 10 - s, 1, s * 2 + 1), gd[4] if f != 2 else Color.WHITE)
			if f >= 1:
				_pop_ring(e + Vector2(0, -10), f - 1, gd[3])
		"lucky_7":
			# A clover flips over the head (M134.1: was a 7).
			var seven := KitArt.tex_of("ifx_clover", InstallFx._seven_buf)
			var sx: float = [0.2, 1.0, -1.0, 1.0][f]
			var c := p + Vector2(0, -42)
			draw_set_transform(c, 0.0, Vector2(sx, 1.0))
			draw_texture(seven, Vector2(-9, -9))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if f == 2:
				_pop_ring(c, 1, KitArt.c("lime", 3))


static func _pack_buf() -> KitBuf:
	var b := KitBuf.new(13, 19)
	KitCard.big_pack(b, 0, 0)
	return b


## M134.1: the Lucky Charm's clover, 18 x 18 (13 cells, centred; was the reel's 7 at x2).
static func _seven_buf() -> KitBuf:
	var b := KitBuf.new(18, 18)
	KitCard.clover(b, 2, 2)
	return b


## An ellipse of dots round the feet, filled to `head` (0..1) from the top.
func _ring(p: Vector2, rx: float, ry: float, head: float, col: Color, f: int) -> void:
	var n := 48
	for i in n:
		var fr := float(i) / n
		var a := -PI / 2.0 + fr * TAU
		var q := Vector2(roundf(p.x + cos(a) * rx) - 1, roundf(p.y - 1 + sin(a) * ry))
		draw_rect(Rect2(q + Vector2(0, 1), Vector2(2, 1)), KitArt.alpha(KitArt.ink(), 0.7))
		draw_rect(Rect2(q, Vector2(2, 1)), col if fr <= head else KitArt.c("ink", 3))
		if fr <= head and head - fr < 0.06 and f < 3:
			draw_rect(Rect2(q, Vector2(2, 1)), Color.WHITE)


## Time-reload: the ring sweeps round the feet and through its gold window (the mockup's
## reloadRing): the window flashes white as the head crosses it, then stays lit.
func _reload_ring(p: Vector2, f: int, k: int) -> void:
	var n := 64
	var head: float = [0.1, 0.27, 0.4, 1.0][f]
	for i in n:
		var fr := float(i) / n
		var a := -PI / 2.0 + fr * TAU
		var q := Vector2(roundf(p.x + cos(a) * 17.0) - 1, roundf(p.y - 1 + sin(a) * 8.0))
		var win := fr >= 0.31 and fr < 0.46
		var col: Color = KitArt.c("cyan", 3) if fr <= head else KitArt.c("ink", 3)
		if fr <= head and head - fr < 0.06 and f < 3:
			col = Color.WHITE
		if win:
			col = Color.WHITE if f == 2 else (KitArt.c("gold", 4 if k % 2 else 3) if f >= 3 else KitArt.c("gold", 1))
		draw_rect(Rect2(q + Vector2(0, 1), Vector2(2, 1)), KitArt.alpha(KitArt.ink(), 0.7))
		if win:
			draw_rect(Rect2(q - Vector2(1, 1), Vector2(4, 3)), KitArt.ink())
		draw_rect(Rect2(q, Vector2(2, 1)), col)
		if win:
			draw_rect(Rect2(q + Vector2(0, -1 + (0 if f == 2 else 1)), Vector2(2, 3 if f == 2 else 1)), col)
	if f == 3:
		draw_rect(Rect2(p + Vector2(12, 4), Vector2(3, 1)), Color.WHITE)
		draw_rect(Rect2(p + Vector2(13, 3), Vector2(1, 3)), KitArt.c("gold", 4))


## Four corner brackets round a box at `c`, w x h.
func _bracket(c: Vector2, w: float, h: float, col: Color, ink := true) -> void:
	var x := roundf(c.x - w / 2.0)
	var y := roundf(c.y - h / 2.0)
	var l := 5.0
	for q: Array in [[x, y, 1, 1], [x + w, y, -1, 1], [x, y + h, 1, -1], [x + w, y + h, -1, -1]]:
		var hx: float = q[0] if q[2] > 0 else q[0] - l + 1
		var vy: float = q[1] if q[3] > 0 else q[1] - l + 1
		if ink:
			draw_rect(Rect2(hx - 1, q[1] - 1, l + 2, 3), KitArt.ink())
			draw_rect(Rect2(q[0] - 1, vy - 1, 3, l + 2), KitArt.ink())
		draw_rect(Rect2(hx, q[1], l, 1), col)
		draw_rect(Rect2(q[0], vy, 1, l), col)


## Auto-fire: a targeting bracket closes on the player, flies along a dotted line, snaps on the
## nearest enemy, locks (no enemy: it locks a little ahead of the player).
func _auto_bracket(p: Vector2, f: int, k: int) -> void:
	var pc := p + Vector2(0, -10)
	var t := _enemy_at()
	t = pc + Vector2(60, -6) if t == Vector2.INF else t + Vector2(0, -7)
	var cy := KitArt.ramp("cyan")
	match f:
		0:
			_bracket(pc, 22, 26, cy[4])
		1:
			var n := int(pc.distance_to(t) / 4.0)
			for i in n:
				if (i + k) % 3 != 0:
					draw_rect(Rect2(pc.lerp(t, float(i) / maxf(1.0, n)).round(), Vector2(2, 1)), cy[2])
			_bracket(pc.lerp(t, 0.2), 22, 26, KitArt.alpha(cy[3], 0.45), false)
			_bracket(pc.lerp(t, 0.62), 26, 24, Color.WHITE)
		2:
			_bracket(t, 32, 28, Color.WHITE)
			_pop_ring(t, 1, cy[4])
		_:
			_bracket(t, 24, 20, cy[4])
			draw_rect(Rect2(t + Vector2(-1, -14), Vector2(3, 3)), KitArt.ink())
			draw_rect(Rect2(t + Vector2(0, -13), Vector2(1, 1)), KitArt.c("gold", 4))


func _lem(c: Vector2, th: float) -> Vector2:
	var s := sin(th)
	var co := cos(th)
	var d := 1.0 + s * s
	return Vector2(roundf(c.x + 11.0 * co / d), roundf(c.y + 15.0 * s * co / d))


## Infinite ammo: the rounds row over the head lifts, bends and closes into an infinity belt
## with gold rounds running round it.
func _belt(p: Vector2, f: int, k: int) -> void:
	var c := p + Vector2(0, -30)
	var n := 44
	if f == 0:
		for i in 4:
			draw_rect(Rect2(p + Vector2(-9 + i * 5 - 1, -28), Vector2(4, 6)), KitArt.ink())
			draw_rect(Rect2(p + Vector2(-9 + i * 5, -27), Vector2(2, 4)), KitArt.c("gold", 3))
		return
	if f == 1:
		for i in 6:
			var a := _lem(c, PI * (1.0 - (i + 0.5) / 6.0) * 2.0 - PI / 2.0)
			var x0 := p.x - 9 + i * 3
			var q := Vector2(roundf(x0 + (a.x - x0) * 0.6), roundf(p.y - 29 + (a.y - p.y + 29) * 0.6) - (2 if i == 0 or i == 5 else 0))
			draw_rect(Rect2(q - Vector2(1, 1), Vector2(4, 6)), KitArt.ink())
			draw_rect(Rect2(q, Vector2(2, 4)), KitArt.c("gold", 3) if i < 4 else Color.WHITE)
			draw_rect(Rect2(q, Vector2(2, 1)), Color.WHITE)
		return
	for i in n:
		var q := _lem(c, float(i) / n * TAU)
		draw_rect(Rect2(q - Vector2(1, 1), Vector2(4 if f == 2 else 3, 3)), KitArt.ink())
	for i in n:
		var q := _lem(c, float(i) / n * TAU)
		draw_rect(Rect2(q, Vector2(2 if f == 2 else 1, 1)), Color.WHITE if f == 2 else KitArt.c("cyan", 2))
	if f == 2:
		_pop_ring(c, 1, KitArt.c("cyan", 4))
		return
	for i in 6:
		var q := _lem(c, float((i * 7 + k * 2) % n) / n * TAU)
		draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 3)), KitArt.ink())
		draw_rect(Rect2(q + Vector2(0, -1), Vector2(1, 3)), KitArt.c("gold", 3))
		draw_rect(Rect2(q + Vector2(-1, 0), Vector2(3, 1)), KitArt.c("gold", 3))
		draw_rect(Rect2(q, Vector2(1, 1)), KitArt.c("gold", 4))


## A ring of eight dashes, `f` 0..2 growing.
func _pop_ring(c: Vector2, f: int, col: Color) -> void:
	var r := 6.0 + f * 5.0
	for i in 8:
		var a := i * TAU / 8.0
		var q := (c + Vector2(cos(a), sin(a)) * r).round()
		draw_rect(Rect2(q - Vector2(1, 0), Vector2(2 if i % 2 == 0 else 1, 1 if i % 2 == 0 else 2)), col)


## A ghost of the player: a hollow outline its size.
func _ghost(c: Vector2, col: Color, a: float) -> void:
	var r := Rect2((c + Vector2(-6, -20)).round(), Vector2(12, 20))
	draw_rect(r, KitArt.alpha(col, a), false, 1.0)
	draw_rect(Rect2(r.position + Vector2(3, 4), Vector2(2, 2)), KitArt.alpha(col, a))
	draw_rect(Rect2(r.position + Vector2(7, 4), Vector2(2, 2)), KitArt.alpha(col, a))
