class_name KitStates
extends RefCounted
## M74c (owner 2026-12-03, the v14 round 3-4 mockups): a module's widget by its state.
##   PROTOTYPE   "P2 breadboard": the widget is a piece of brown perfboard with loose parts (LEDs,
##               an LED bar, a 7-segment display, tape, solder blobs, a resistor); three coloured
##               jumper wires arc from it to the bay. Its read-outs keep their colours and place.
##   1.0         today's widget, untouched.
##   OVERCLOCKED "O3a liquid-cooled": the 1.0 widget exaggerated in its own colours (a white top
##               bevel and a rim in its plate's colour, an ink ring one px out, chrome corner
##               bolts, a short drop shadow, the plate a notch brighter, the screens tinted in the
##               module's colour, the read-outs a notch hotter with white-hot cores, a scan line
##               passing); two translucent cooling tubes in the module's colour run to the bay with
##               coolant flowing, chrome fittings and a small pump (impeller, red temp LED).
## Time-reload, Slow motion and Auto-fire have the mockup's hand-made breadboards (M82: Booster's went); the
## other modules get the general one (their 1.0 plate turned perfboard, loose parts on free board).
## The overclock is general (the mockup's is too). Presentation only: plain values in, pixels out.

const WW := 64
const WH := 44
## Where the wires / tubes buffer sits from a unit's top-left (tower art px) and its size: it
## covers the board between the widget and the bay (the 1.0 traces), nothing else.
const WIRES_AT := Vector2i(KitTower.UX + 59, 0)
## The tower x the jumpers' and tubes' points are written for (a unit at x 1): their buffer-local x
## is a point's x minus this, so they follow the unit (M82: it moved 1 px right).
const WIRES_X0 := 60
const WIRES_SIZE := Vector2i(34, 16)
## The overclocked case round the 64 x 44 widget, from mount - (1, 1). M82 (v17): the tube's ink
## casing, one px all round (the drop shadow is gone, so it never touches the bay).
const CASE_SIZE := Vector2i(WW + 2, WH + 2)
## The module's own colour: its tubes, its screens' tint and its overclocked chip's casing. The
## tag's colour, except the LOOT modules (gold tag: the owner wants no new gold), which take
## their widget's own accent (Booster its pink packs, Lucky 7 its red seven, Crates its wood).
const COLOUR := {
	"anticipation": "violet", "auto_fire": "cyan", "booster": "magenta", "champion": "red", "crates": "bone",
	"gold": "red", "infinite_ammo": "cyan", "level_up": "orange", "locked_room": "red", "lucky_7": "red",
	"slow_motion": "violet", "swarm": "red", "teleport": "lime", "time_reload": "cyan", "timer": "red",
	# M75: Bank (LOOT) takes mint, its widget's own colour (no new gold).
	"quick_draw": "cyan", "grapple": "lime", "flask": "violet", "mutation": "magenta", "bank": "mint", "shop": "bone",
	"path": "bone",   # M76
	"fusion": "magenta", "evolve": "lime",   # M77
	"katana": "orange", "parry": "violet",   # M108
	"transform": "magenta", "trainer": "cyan",   # M109
	"magnet": "red",   # M130: a LOOT module in its widget's own accent (the horseshoe's red), no new gold
	"trace": "orange",   # M131: copper
	"overheat": "red",   # M132: red hot
	"undo": "violet",   # M133: TIME's violet (the rewind itself is cyan on its screen)
	"cursor": "cyan",   # M134: CONTROL's cyan
	"port_forwarding": "cyan",   # M135: CONTROL's cyan (its ports are orange and cyan on its screen)
	"clock": "violet",   # M136: TIME's violet
}
## Each widget's plate: its ramp and how it is drawn ("p": KitCard._plate, base 2 / hi 4 / mid 3
## / lo 1; "c": _plate_c(r0, r2, KitArt.plate_lo, r1) (M82: was ink); "g": Level-up's grey plate, base 1 / hi 3 / mid 2 / lo 0).
const PLATES := {
	"booster": ["gold", "p"], "lucky_7": ["gold", "p"], "crates": ["gold", "p"],
	"gold": ["red", "p"], "champion": ["red", "p"],
	"anticipation": ["bone", "p"], "locked_room": ["bone", "p"], "timer": ["bone", "p"],
	"time_reload": ["cyan", "c"], "infinite_ammo": ["cyan", "c"], "auto_fire": ["cyan", "c"],
	"slow_motion": ["violet", "c"], "teleport": ["lime", "c"], "swarm": ["red", "c"],
	"level_up": ["grey", "g"],
	"quick_draw": ["cyan", "c"], "grapple": ["lime", "c"], "flask": ["violet", "c"], "mutation": ["magenta", "c"],
	"bank": ["mint", "c"], "shop": ["bone", "p"], "path": ["bone", "p"],
	"fusion": ["magenta", "c"], "evolve": ["lime", "c"],   # M77
	"katana": ["orange", "c"], "parry": ["violet", "c"],   # M108
	"transform": ["magenta", "c"], "trainer": ["cyan", "c"],   # M109
	"magnet": ["red", "c"],   # M130
	"trace": ["orange", "c"],   # M131
	"overheat": ["red", "c"],   # M132
	"undo": ["violet", "c"],   # M133
	"cursor": ["cyan", "c"],   # M134
	"port_forwarding": ["cyan", "c"],   # M135
	"clock": ["violet", "c"],   # M136
}
## [base, hi, mid, lo (-1: ink), rim light, rim dark] ramp steps per plate style.
const STYLE := {"p": [2, 4, 3, 1, 4, 1], "c": [0, 2, 1, -1, 3, 1], "g": [1, 3, 2, 0, 3, 0]}
## Key caps the overclock never touches (widget px).
## M82 (v17 batch 2): Time-reload's R key x 52, Booster's F key on its gauge's bottom line.
const KEYS := {"time_reload": [Rect2i(52, 3, 9, 12)], "slow_motion": [Rect2i(47, 4, 9, 12)], "booster": [Rect2i(52, 29, 9, 12)],
	"flask": [Rect2i(50, 4, 9, 12)],
	"undo": [Rect2i(50, 4, 9, 12)],   # M133: its module key
	"cursor": [Rect2i(50, 4, 9, 12)],   # M134: its drag key
	"port_forwarding": [Rect2i(50, 4, 9, 12)],   # M135: its module key
	"transform": [Rect2i(50, 3, 9, 12)],   # M109: the Q key
	"locked_room": [Rect2i(40, 22, 21, 11)]}   # M91.1: the cache's tray keeps its dark face and its prizes' colours
## M82 (v17): widgets whose layout changes with the module's state (s.level).
## Batch 2: the Bank (its chip), Booster (cards per pack, mod slots), Level-up (cap, hearts), Gold (the
## paytable) and Infinite ammo (the rate scale).
## M90: Quick-draw (the seconds and the multiplier) and Evolve (what it evolves: dash, gun, module).
const BY_LEVEL: Array[String] = ["lucky_7", "bank", "booster", "level_up", "gold", "infinite_ammo", "quick_draw", "evolve",
	"teleport", "champion", "locked_room",   # M91 (first batch): one added part per state
	"auto_fire", "time_reload", "grapple", "slow_motion", "anticipation", "flask", "crates", "swarm", "timer",
	"path", "mutation",
	"katana", "parry",
	"transform", "trainer",
	"magnet", "trace", "overheat", "undo", "cursor", "port_forwarding", "clock"]   # M136; M135; M134; M133; M132; M131; M130; M109; M108; M91.2: the rest (M91.3: not Fusion: its effect is reworked first)
## The mockup's own breadboards. M82 (v17 batch 2): Booster's went: its prototype is the dressed 1.0.
const HAND_MADE: Array[String] = ["auto_fire", "slow_motion", "time_reload"]
const ARROWS := ["..X..X", ".XX.XX", "XXXXXX", ".XX.XX", "..X..X"]
const HOURGLASS := ["XXXXXXX", ".XXXXX.", "..XXX..", "...X...", "..X.X..", ".X.X.X.", "XXXXXXX"]

static var _info := {}
static var _memo := {}


static func colour(id: String, tag := "") -> String:
	return String(COLOUR.get(id, KitCard.TAGS.get(tag, "grey")))


static func ramp(id: String, tag := "") -> Array:
	return KitArt.ramp(colour(id, tag))


## M82 (v17): the tube colour (the overclocked widget's tube, the pipe's tubes, the 1.0 traces):
## the module colour, but gold where it would vanish on its own plate (Shop, Path, Gold, Champion)
## or read as an alarm (red on a bone plate: Locked room, Timer); Crates (bone on gold) takes orange.
const HUE := {"shop": "gold", "path": "gold", "gold": "gold", "champion": "gold", "locked_room": "gold", "timer": "gold",
	"crates": "orange"}
## Where a widget's plate starts when it is not row 0 (the Timer's sits under its bells): its tube
## wraps the plate.
const TOP := {"timer": 7}
## The tube's weight (px) on an overclocked widget (v17 default: 2, the 66 x 46 case).
const TUBE_W := 2


static func hue(id: String, tag := "") -> String:
	return String(HUE.get(id, colour(id, tag)))


static func hue_ramp(id: String, tag := "") -> Array:
	return KitArt.ramp(hue(id, tag))


static var _q_img: Image
## A mixed colour as a buffer stores it (8 bits a channel), so it compares equal to what is read back.
static func _q(c: Color) -> Color:
	if _q_img == null:
		_q_img = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	_q_img.set_pixel(0, 0, c)
	return _q_img.get_pixel(0, 0)


static func perf() -> Color:
	return KitArt.c("bone", 1).lerp(KitArt.c("bone", 0), 0.25)


static func board() -> Color:
	return KitArt.c("mint", 0)


## The widget in `state` (0 / 1 / 2) from its 1.0 drawing `g` (drawn by KitCard.widget). `anim`
## false (reduce_flashing): the overclock's coolant stands still and its LED stays lit.
static func dress(id: String, g: KitBuf, s: Dictionary, t: float, state: int, anim: bool) -> KitBuf:
	if state == 1 or not PLATES.has(id):
		return g
	if state <= 0:
		if id in HAND_MADE:
			var b := KitBuf.new(WW, WH)
			_frame(b)
			match id:
				"time_reload":
					_time_reload(b, s, t)
				"slow_motion":
					_slow_motion(b, s, t)
				"auto_fire":
					_auto_fire(b, s, t)
			return b
		return _remap(id, g, 0, -1)
	var out := _remap(id, g, 2, 0)
	_tube_ring(out, id, floori(t * 8.0) if anim else -1)
	return out


# --- the general transforms -------------------------------------------------------------------

## Per widget: its plate mask (pixels of the 1.0 plate, flood-filled from its edges), its plate
## colours and, for the breadboard, the free board spots its loose parts go.
## M82: `state` picks the layout where a widget draws one per state (Lucky 7's `level`).
static func info(id: String, state := 1) -> Dictionary:
	var lv := state if id in BY_LEVEL else 1
	var ik := "%s|%d" % [id, lv]
	if _info.has(ik):
		return _info[ik]
	var src := KitCard.widget(id, {"level": lv} if id in BY_LEVEL else {}, 0.0)
	var pl: Array = PLATES[id]
	var r := KitArt.ramp(String(pl[0]))
	var st: Array = STYLE[String(pl[1])]
	var base: Color = r[st[0]]
	var hi: Color = r[st[1]]
	var mid: Color = r[st[2]]
	# M82: the dark plates' lo is a dark bevel now (KitArt.plate_lo), part of the plate.
	var lo: Color = _q(KitArt.plate_lo(r)) if int(st[3]) < 0 else r[st[3]]
	var set := {base.to_rgba32(): true, hi.to_rgba32(): true, mid.to_rgba32(): true, _q(lo).to_rgba32(): true}
	var mask := PackedByteArray()
	mask.resize(WW * WH)
	var todo: Array[Vector2i] = []
	for y in WH:
		for x: int in [1, WW - 2]:
			if set.has(src.at(x, y).to_rgba32()):
				todo.append(Vector2i(x, y))
	for x in WW:
		for y: int in [1, WH - 2]:
			if set.has(src.at(x, y).to_rgba32()):
				todo.append(Vector2i(x, y))
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= WW or p.y >= WH or mask[p.y * WW + p.x] == 1:
			continue
		if not set.has(src.at(p.x, p.y).to_rgba32()):
			continue
		mask[p.y * WW + p.x] = 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(p + d)
	# M77c: a letter's closed counter in the plate's colour (the Evolve lamp label "D") is plate too:
	# left out, it kept the 1.0 plate's colour inside the letter on the perfboard.
	# M82: only the plate's base colour (Evolve's lit D G M cells are faced in its mid colour: a
	# letter's counter there belongs to the cell, not the plate).
	_counters(src, {base.to_rgba32(): true}, mask)
	var keys: Array = KEYS.get(id, [])
	var nxt: Color = r[mini(int(st[0]) + 1, 4)]
	var o := {"mask": mask, "base": base, "hi": hi, "mid": mid, "lo": lo, "keys": keys,
		"lift": base.lerp(nxt, 0.25 if String(pl[0]) == "gold" else 0.6),
		"rim_hi": r[st[4]], "rim_lo": r[st[5]]}
	# M75b (owner: the general breadboards read "weird and unpolished, especially bottom right"):
	# the plate's own box (the Timer's starts under its bells), its corner screws, the read-outs'
	# pin legs, then the loose parts on what is left.
	var box := _box(mask)
	var comps := _comps(mask)
	var pins: Array[Vector2i] = []
	var screws: Array = []
	for cm: Dictionary in comps:
		var cr: Rect2i = cm["rect"]
		if int(cm["n"]) <= 9 and _near_corner(cr, box):   # a screw (3 x 3 at most; a lamp is bigger)
			screws.append(cm["px"])
		elif cr.size.x >= 10 and cr.size.y >= 6:
			pins.append_array(_legs(mask, cr))
	o["box"] = box
	o["screws"] = screws
	o["pins"] = pins
	o["spots"] = _spots(mask, box, pins)
	_info[ik] = o
	return o


## M77c: small regions (COUNTER_MAX px at most) in a plate colour that the edge flood did not
## reach join the mask: a letter's counter, never a read-out's glass.
const COUNTER_MAX := 16
static func _counters(src: KitBuf, set: Dictionary, mask: PackedByteArray) -> void:
	var seen := PackedByteArray()
	seen.resize(WW * WH)
	for sy in range(1, WH - 1):
		for sx in range(1, WW - 1):
			var i0 := sy * WW + sx
			if mask[i0] == 1 or seen[i0] == 1 or not set.has(src.at(sx, sy).to_rgba32()):
				continue
			var px: Array[Vector2i] = []
			var todo: Array[Vector2i] = [Vector2i(sx, sy)]
			seen[i0] = 1
			while not todo.is_empty():
				var p: Vector2i = todo.pop_back()
				px.append(p)
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var q := p + d
					if q.x < 0 or q.y < 0 or q.x >= WW or q.y >= WH:
						continue
					var i := q.y * WW + q.x
					if mask[i] == 0 and seen[i] == 0 and set.has(src.at(q.x, q.y).to_rgba32()):
						seen[i] = 1
						todo.append(q)
			if px.size() <= COUNTER_MAX:
				for p in px:
					mask[p.y * WW + p.x] = 1


## The plate's bounding box (mask pixels).
static func _box(mask: PackedByteArray) -> Rect2i:
	var x0 := WW
	var y0 := WH
	var x1 := -1
	var y1 := -1
	for y in WH:
		for x in WW:
			if mask[y * WW + x] == 1:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


## The things on the plate: 4-connected non-plate pixels inside the widget's ink ring, each
## {rect, n, px}; anything touching the widget's edge (the frame, the Timer's bells) is left out.
static func _comps(mask: PackedByteArray) -> Array:
	var seen := PackedByteArray()
	seen.resize(WW * WH)
	var out: Array = []
	for sy in WH:
		for sx in WW:
			if mask[sy * WW + sx] == 1 or seen[sy * WW + sx] == 1:
				continue
			var px: Array[Vector2i] = []
			var edge := false
			var todo: Array[Vector2i] = [Vector2i(sx, sy)]
			seen[sy * WW + sx] = 1
			while not todo.is_empty():
				var p: Vector2i = todo.pop_back()
				px.append(p)
				if p.x == 0 or p.y == 0 or p.x == WW - 1 or p.y == WH - 1:
					edge = true
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var q := p + d
					if q.x < 0 or q.y < 0 or q.x >= WW or q.y >= WH:
						continue
					var i := q.y * WW + q.x
					if mask[i] == 0 and seen[i] == 0:
						seen[i] = 1
						todo.append(q)
			if edge:
				continue
			var r := Rect2i(px[0], Vector2i.ONE)
			for p in px:
				r = r.merge(Rect2i(p, Vector2i.ONE))
			out.append({"rect": r, "n": px.size(), "px": px})
	return out


static func _near_corner(r: Rect2i, box: Rect2i) -> bool:
	var c := r.get_center()
	for q: Vector2i in [box.position, Vector2i(box.end.x, box.position.y), Vector2i(box.position.x, box.end.y), box.end]:
		if absi(c.x - q.x) <= 6 and absi(c.y - q.y) <= 6:
			return true
	return false


## A read-out's pin legs: two px of grey under it on every hole column, where the board under it
## is free (and a free row under the legs).
static func _legs(mask: PackedByteArray, r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var y := r.end.y
	if not _all_plate(mask, Rect2i(r.position.x, y, r.size.x, 3)):
		return out
	for x in range(r.position.x + 2, r.end.x - 2):
		if x % 4 == 3:
			out.append(Vector2i(x, y))
	return out


## Free board for the loose parts: [kind, x, y, w, h]. A resistor with its solder at both ends,
## then a strip of tape; each on the plate's lower half, one px clear of every read-out, pin and
## part, never in the bottom-right corner (the bay's jumpers start there), left first.
static func _spots(mask: PackedByteArray, box: Rect2i, pins: Array[Vector2i]) -> Array:
	var out: Array = []
	var used: Array[Rect2i] = []
	for p in pins:
		used.append(Rect2i(p, Vector2i(1, 2)))
	var corner := Rect2i(box.end.x - 16, box.end.y - 12, 16, 12)
	for part: Array in [["resistor", 21, 5], ["tape", 12, 6]]:
		var w: int = part[1]
		var h: int = part[2]
		var done := false
		for y in range(box.end.y - 3 - h, box.position.y + box.size.y / 2 - 1, -1):
			for x in range(box.position.x + 2, box.end.x - 2 - w):
				var r := Rect2i(x - 1, y - 1, w + 2, h + 2)
				if r.intersects(corner):
					continue
				var ok := true
				for u in used:
					if u.intersects(r):
						ok = false
						break
				if ok:
					ok = _all_plate(mask, r)
				if ok:
					out.append([part[0], x, y, w, h])
					used.append(r)
					done = true
					break
			if done:
				break
	return out


static func _all_plate(mask: PackedByteArray, r: Rect2i) -> bool:
	for j in range(r.position.y, r.end.y):
		for i in range(r.position.x, r.end.x):
			if i < 0 or j < 0 or i >= WW or j >= WH or mask[j * WW + i] == 0:
				return false
	return true


## The pixel pass: 0 the general breadboard (the plate turns perfboard), 2 the overclock.
static func _remap(id: String, src: KitBuf, state: int, scan: int) -> KitBuf:
	var data := src.img.get_data()
	var key := "%s|%d|%d|%d" % [id, state, scan, hash(data)]
	if _memo.has(key):
		return (_memo[key] as KitBuf).copy()
	if _memo.size() > 512:
		_memo.clear()
	var inf := info(id, state)
	var out := _overclock(id, src, inf) if state >= 2 else _breadboard(src, inf, id not in HOT_REMAP)
	_memo[key] = out.copy()
	return out


## M82 (v17): `polished` (the widgets the mockup redraws: its perfDress) keeps the 1.0 screws and adds
## no pin legs, resistor or tape: plain perfboard and its holes.
static func _breadboard(src: KitBuf, inf: Dictionary, polished := false) -> KitBuf:
	var g := src.copy()
	var mask: PackedByteArray = inf["mask"]
	var b := KitArt.ramp("bone")
	var pf := perf()
	var lo_c: Color = inf["lo"]
	var box: Rect2i = inf["box"]
	# M82 review: the mask is the plate of the empty widget (info renders it with no state), so a
	# read-out the live state draws there (Fusion's FUSE / 2 GUNS and its lamps) is not plate: keep
	# every pixel that is not one of the plate's own colours.
	var plate := {_q(inf["base"]).to_rgba32(): true, _q(inf["hi"]).to_rgba32(): true,
		_q(inf["mid"]).to_rgba32(): true, _q(lo_c).to_rgba32(): true}
	for y in WH:
		for x in WW:
			if mask[y * WW + x] == 0:
				continue
			var c := src.at(x, y)
			if not plate.has(c.to_rgba32()):
				continue
			if y == box.position.y:
				g.put(x, y, b[1])
			elif c.is_equal_approx(lo_c) and (y == box.end.y - 1 or x == box.end.x - 1):
				g.put(x, y, b[0])
			elif x % 4 == 3 and y % 4 == 0 and _clear(mask, x, y):
				g.put(x, y, b[0])   # the perfboard's holes (none touching a read-out)
			else:
				g.put(x, y, pf)
	if polished:
		_notch(g, box)
		return g
	# M75b: the 1.0 plate's corner screws are not on a perfboard.
	for px: Array in inf["screws"]:
		for p: Vector2i in px:
			g.put(p.x, p.y, pf)
	var gy3 := KitArt.c("grey", 3)
	for p: Vector2i in inf["pins"]:
		g.rect(p.x, p.y, 1, 2, gy3)
	for p: Array in inf["spots"]:
		match String(p[0]):
			"resistor":
				resistor(g, p[1] + 1, p[2], p[3] - 3)
				blob(g, p[1], p[2] + 1)
				blob(g, p[1] + p[3] - 3, p[2] + 1)
			"tape":
				tape(g, p[1], p[2], p[3], p[4])
	_notch(g, box)
	return g


## A hole only where its eight neighbours are board (M82, v17: was four, so a hole could touch a
## glyph diagonally).
static func _clear(mask: PackedByteArray, x: int, y: int) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var q := Vector2i(x, y) + d
		if q.x < 0 or q.y < 0 or q.x >= WW or q.y >= WH or mask[q.y * WW + q.x] == 0:
			return false
	return true


## M82 (v17 OVERCLOCK, "a boosted 1.0 in the pipe's language"): the plate face lifted one step
## (flood-filled from the 1 px inset ring, so only the plate's own base turns), the screens in the
## content box tinted toward the tube colour; the read-outs keep their colours (the old hot remap
## turned Lucky 7's seven salmon). The tube round it is _tube_ring (it moves; this pass is memoised).
## The widgets the mockup does not redraw (HOT_REMAP) take its section 11 "OC new" instead: _hot_remap.
static func _overclock(id: String, src: KitBuf, inf: Dictionary) -> KitBuf:
	var g := src.copy()
	var top := int(TOP.get(id, 0))
	var base: Color = inf["base"]
	var lift: Color = inf["lift"]
	var seen := PackedByteArray()
	seen.resize(WW * WH)
	var todo: Array[Vector2i] = []
	for x in range(2, WW - 2):
		todo.append(Vector2i(x, top + 2))
		todo.append(Vector2i(x, WH - 3))
	for y in range(top + 2, WH - 2):
		todo.append(Vector2i(2, y))
		todo.append(Vector2i(WW - 3, y))
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if p.x < 1 or p.y < top + 1 or p.x > WW - 2 or p.y > WH - 2 or seen[p.y * WW + p.x] == 1:
			continue
		seen[p.y * WW + p.x] = 1
		if not src.at(p.x, p.y).is_equal_approx(base):
			continue
		g.put(p.x, p.y, lift)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(p + d)
	var ink1 := KitArt.c("ink", 1)
	if id in HOT_REMAP:
		_hot_remap(id, src, g, inf, top)
		return g
	var scr := ink1.lerp(hue_ramp(id)[1], 0.4)
	for y in range(top + 3, WH - 3):
		for x in range(3, WW - 3):
			if src.at(x, y).is_equal_approx(ink1) and not _in_keys(inf["keys"], x, y):   # M91.1: KEYS here too
				g.put(x, y, scr)
	return g


## M82 (v17 section 11, "OC new" for the widgets the mockup does not redraw: its W.ocContent): the
## overclock these widgets had before v17, minus its rim, bolts and scan line (the tube replaces
## them). Off the plate (KitStates.info's mask): ink1 screens OC_SCREEN_<hue> (ink1 50% toward the
## module colour's step 1), ink0 (screens and outlines) 70% toward its step 0, and every read-out
## colour of a hot ramp one step hotter (the top step white); key caps (KEYS) are left alone.
const HOT_REMAP: Array[String] = ["anticipation", "auto_fire", "champion", "crates", "flask", "grapple", "mutation",
	"path", "quick_draw", "slow_motion", "swarm", "teleport", "time_reload", "timer"]
const HOT: Array[String] = ["red", "gold", "orange", "mint", "violet", "magenta", "cyan", "lime"]
static func _hot_remap(id: String, src: KitBuf, g: KitBuf, inf: Dictionary, top: int) -> void:
	var mask: PackedByteArray = inf["mask"]
	var keys: Array = inf["keys"]
	var m := ramp(id)
	var ink1 := KitArt.c("ink", 1)
	var ink0 := KitArt.c("ink", 0)
	var scr := _q(ink1.lerp(m[1], 0.5))
	var scr0 := _q(ink0.lerp(m[0], 0.7))
	var steps := _steps()
	for y in range(top + 2, WH - 2):
		for x in range(2, WW - 2):
			if mask[y * WW + x] == 1 or _in_keys(keys, x, y):
				continue
			var c := src.at(x, y)
			if c.a <= 0.0:
				continue
			if c.is_equal_approx(ink1):
				g.put(x, y, scr)
			elif c.is_equal_approx(ink0):
				g.put(x, y, scr0)
			else:
				var s: Variant = steps.get(c.to_rgba32())
				if s != null:
					g.put(x, y, s)


static func _in_keys(keys: Array, x: int, y: int) -> bool:
	for k: Rect2i in keys:
		if k.has_point(Vector2i(x, y)):
			return true
	return false


static var _step_map := {}
## Every hot ramp's colour -> the next one up (the top one: white).
static func _steps() -> Dictionary:
	if _step_map.is_empty():
		for n in HOT:
			var r := KitArt.ramp(n)
			for i in 5:
				_step_map[(r[i] as Color).to_rgba32()] = r[i + 1] if i < 4 else Color.WHITE
	return _step_map


## The overclocked widget's tube, in the frame ring (the widget's ink and bevel; its casing is the
## px outside, oc_case): a pale highlight row outside and the body inside on the lit runs (top,
## left), a step darker on the shaded runs, coolant slugs with a white head on the body row (2 px
## a frame at 8 fps: `f`; -1 still), chrome elbows on the four bends, the pump's temp LED (a 3 x 3
## chrome housing, one red core) on the top run.
static func _tube_ring(g: KitBuf, id: String, f: int) -> void:
	var r := hue_ramp(id)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var top := int(TOP.get(id, 0))
	var wt := TUBE_W
	var x0 := -1
	var y0 := top - 1
	var x1 := WW
	var y1 := WH
	if top > 0:
		g.rect(0, y0, WW, 1, k)
	var lit := [r[4], r[3], r[2]]
	var shd := [r[3], r[2], r[1]]
	for n in range(1, wt + 1):
		var a := x0 + n
		var b := y0 + n
		var c := x1 - n
		var d := y1 - n
		g.rect(a, b, c - a + 1, 1, lit[n - 1]).rect(a, d, c - a + 1, 1, shd[n - 1])
		g.rect(a, b + 1, 1, d - b - 1, lit[n - 1]).rect(c, b + 1, 1, d - b - 1, shd[n - 1])
		g.put(c, b, shd[n - 1])
	# The coolant on the body row.
	var body := _ring(x0 + wt, y0 + wt, x1 - wt, y1 - wt)
	var sp := body.size() / 5
	var fr := 3 if f < 0 else f
	for i in body.size():
		var u := posmod(i - fr * 2, sp)
		if u < 3:
			g.put(body[i].x, body[i].y, Color.WHITE if u == 2 else r[4])
	# Chrome elbows, lit from the top left.
	var ch := [gy[4], gy[3], gy[2], gy[1], gy[1]]
	for q: Vector2i in [Vector2i(x0 + 1, y0 + 1), Vector2i(x1 - wt, y0 + 1), Vector2i(x0 + 1, y1 - wt), Vector2i(x1 - wt, y1 - wt)]:
		for j in wt:
			for i in wt:
				g.put(q.x + i, q.y + j, ch[i + j])
	# The pump's temp LED on the top run (its housing's top row is outside: oc_case).
	var hx := x1 - wt - 7
	var hot := f < 0 or f % 8 < 5
	g.rect(hx - 1, y0 + 1, 1, wt, k).rect(hx + 3, y0 + 1, 1, wt, k)
	g.grid(["abc", "b.d", "cdd"], {"a": gy[4], "b": gy[3], "c": gy[2], "d": gy[1]}, hx, y0)
	g.put(hx + 1, y0 + 1, KitArt.c("red", 3) if hot else KitArt.c("red", 1))


## A rectangle's outline as one path, clockwise from its top-left.
static func _ring(ax: int, ay: int, bx: int, by: int) -> Array[Vector2i]:
	var p: Array[Vector2i] = []
	for x in range(ax, bx + 1):
		p.append(Vector2i(x, ay))
	for y in range(ay + 1, by + 1):
		p.append(Vector2i(bx, y))
	for x in range(bx - 1, ax - 1, -1):
		p.append(Vector2i(x, by))
	for y in range(by - 1, ay, -1):
		p.append(Vector2i(ax, y))
	return p


# --- loose parts --------------------------------------------------------------------------------

static func blob(g: KitBuf, x: int, y: int) -> void:
	var gy := KitArt.ramp("grey")
	g.rect(x, y + 1, 3, 1, gy[2]).rect(x + 1, y, 1, 3, gy[2]).rect(x, y, 2, 2, gy[4]).put(x, y, Color.WHITE)


static func resistor(g: KitBuf, x: int, y: int, w: int) -> void:
	g.rect(x, y + 2, w, 1, KitArt.c("grey", 3)).rect(x + 3, y, w - 6, 5, KitArt.ink()).rect(x + 4, y + 1, w - 8, 3, KitArt.c("bone", 3))
	g.rect(x + 5, y + 1, 1, 3, KitArt.c("red", 2)).rect(x + 7, y + 1, 1, 3, KitArt.c("violet", 2)).rect(x + w - 6, y + 1, 1, 3, KitArt.c("gold", 2))


static func tape(g: KitBuf, x: int, y: int, w: int, h: int) -> void:
	var k := KitArt.ink()
	g.rect(x, y, w, h, k).rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("bone", 3)).rect(x + 1, y + 1, w - 2, 1, KitArt.c("bone", 4))
	g.put(x + 1, y + (h >> 1), k).put(x + w - 2, y + 1, k).put(x + w - 2, y + h - 2, k)


## A dashed outline (silk for what is not fitted yet).
static func dbox(g: KitBuf, x: int, y: int, w: int, h: int, c: Color) -> void:
	for i in range(0, w, 3):
		g.rect(x + i, y, mini(2, w - i), 1, c).rect(x + i, y + h - 1, mini(2, w - i), 1, c)
	for i in range(0, h, 3):
		g.rect(x, y + i, 1, mini(2, h - i), c).rect(x + w - 1, y + i, 1, mini(2, h - i), c)


## The perfboard's cut corner (top right): the board shows through.
## M75b: at the plate's own top (`box`, the plate's pixels; the Timer's sits under its bells).
static func _notch(g: KitBuf, box := Rect2i(1, 1, WW - 2, WH - 2)) -> void:
	var k := KitArt.ink()
	var bd := board()
	var y := box.position.y - 1
	# M82 (v17): the inner ink steps diagonally, so the 1 px inset ring (x 61, y 2) stays plate.
	g.rect(WW - 6, y, 6, 1, bd).rect(WW - 2, y + 1, 2, 1, bd).rect(WW - 1, y + 2, 1, 2, bd)
	g.rect(WW - 6, y + 1, 4, 1, k).put(WW - 2, y + 2, k).rect(WW - 2, y + 3, 1, 2, k)


## The bare perfboard (the hand-made breadboards' base).
static func _frame(g: KitBuf) -> void:
	var k := KitArt.ink()
	var b := KitArt.ramp("bone")
	g.rect(1, 0, WW - 2, WH, k).rect(0, 1, WW, WH - 2, k)
	g.rect(1, 1, WW - 2, WH - 2, perf()).rect(1, 1, WW - 2, 1, b[1]).rect(1, WH - 2, WW - 2, 1, b[0])
	for j in range(4, WH - 3, 4):
		for i in range(3, WW - 2, 4):
			g.put(i, j, b[0])
	_notch(g)


## Two digits of a 7-segment display with its unlit segments.
static func _seg(g: KitBuf, x: int, y: int, ch: String, on: Color, off: Color, w: int, h: int, th: int) -> void:
	KitArt.seg(g, x, y, "8", off, w, h, th)
	KitArt.seg(g, x, y, ch, on, w, h, th)


# --- the four hand-made breadboards (mod3_base.js, D.P2) -----------------------------------------

## TIME-RELOAD: six loose LEDs for the rounds (hot ones orange), the R key, a 13-LED bar for the
## timing (the gold zone lit), the marker while reloading.
static func _time_reload(g: KitBuf, s: Dictionary, t: float) -> void:
	var k := KitArt.ink()
	var gy3 := KitArt.c("grey", 3)
	var am := int(s.get("ammo", 0))
	var hot := int(s.get("hot", 0))
	var on := bool(s.get("on", false))
	for i in 6:
		var sx := 4 + i * 7
		var live := i < am
		var is_hot := live and i >= am - hot
		var r := KitArt.ramp("orange") if is_hot else KitArt.ramp("gold")
		g.rect(sx + 1, 13, 1, 4, gy3).rect(sx + 4, 13, 1, 4, gy3)
		g.rect(sx + 1, 3, 4, 1, k).rect(sx, 4, 6, 10, k)
		g.rect(sx + 1, 4, 4, 8, r[3] if live else KitArt.c("ink", 2)).rect(sx + 1, 12, 4, 1, r[1] if live else KitArt.c("ink", 1))
		if live:
			g.rect(sx + 1, 4, 1, 8, r[4])
			if is_hot:
				g.rect(sx + 2, 5, 2, 3, Color.WHITE)
		if i >= 4:
			# M91.2: the two rounds a perfect reload makes hot. M91.4 (owner: easier to tell apart): an
			# orange tip on them (the 1.0's rounds all have one) and a 4 px mark.
			g.rect(sx + 1, 17, 4, 1, KitArt.c("orange", 4))
			g.rect(sx + 1, 4, 4, 3, KitArt.c("orange", 3) if live else KitArt.c("orange", 1))
			if live:
				g.rect(sx + 1, 4, 4, 1, KitArt.c("orange", 4))
	KitCard.key(g, 50, 3, "R", bool(s.get("hit", false)) or (on and floori(t * 6) % 2 == 0))
	g.rect(3, 19, 58, 14, k).rect(4, 20, 56, 12, KitArt.c("ink", 1))
	var from := float(s.get("from", 0.55))
	var to := float(s.get("to", 0.8))
	var mid := clampi(roundi((from + to) * 6.0), 0, 12)
	var gd := KitArt.ramp("gold")
	for i in 13:
		var u := i / 12.0
		var z := (u >= from - 0.001 and u <= to + 0.001) or i == mid
		var bx := 6 + i * 4
		g.rect(bx, 22, 3, 8, gd[3] if z else KitArt.c("ink", 2))
		if z:
			g.rect(bx, 22, 3, 2, gd[4])
	if on:
		var mx := 6 + roundi(clampf(float(s.get("pos", 0.0)), 0.0, 1.0) * 12) * 4
		g.rect(mx - 1, 18, 5, 16, k).rect(mx, 19, 3, 14, Color.WHITE).rect(mx + 2, 19, 1, 14, gy3)
	resistor(g, 4, 36, 18)
	blob(g, 3, 37)
	blob(g, 21, 37)
	g.rect(27, 37, 24, 4, k).rect(28, 38, 22, 2, KitArt.c("ink", 3))
	for i in 5:
		g.rect(29 + i * 5, 41, 2, 1, gy3)
	tape(g, 31, 35, 15, 7)
	blob(g, 57, 38)


## SLOW MOTION: the time left on a 7-segment display, a capacitor and the hourglass on tape,
## five loose cells, the key, the arrows (or the pause bars while time stops).
static func _slow_motion(g: KitBuf, s: Dictionary, _t: float) -> void:
	var v := KitArt.ramp("violet")
	var k := KitArt.ink()
	var gy3 := KitArt.c("grey", 3)
	var f := clampf(float(s.get("fill", 1.0)), 0.0, 1.0)
	var active := bool(s.get("active", false))
	var stop := bool(s.get("stop", false))
	var hx := 4
	var hy := 3
	var n := roundi(f * 50.0)
	g.rect(hx, hy + 1, 24, 21, k).rect(hx + 1, hy + 2, 22, 19, v[0])
	_seg(g, hx + 2, hy + 5, str(n / 10 % 10), v[4], v[1], 8, 13, 2)
	g.rect(hx + 11, hy + 16, 2, 2, v[4])
	_seg(g, hx + 14, hy + 5, str(n % 10), v[4], v[1], 8, 13, 2)
	for i in 6:
		g.rect(hx + 2 + i * 4, hy + 22, 2, 2, gy3)
	g.disc_i(hx + 5, hy + 32, 4, k).disc_i(hx + 5, hy + 32, 3, KitArt.c("cyan", 2))
	g.rect(hx + 3, hy + 32, 5, 1, k).rect(hx + 3, hy + 30, 2, 1, KitArt.c("cyan", 4))
	tape(g, hx + 11, hy + 26, 13, 12)
	g.grid(HOURGLASS, {"X": k}, hx + 14, hy + 29)
	for i in 5:
		var on := (4 - i) < roundi(f * 5)
		var cy := 4 + i * 7
		g.rect(30, cy + 2, 12, 1, gy3).rect(31, cy, 10, 6, k).rect(32, cy + 1, 8, 4, v[3] if on else KitArt.c("ink", 2))
		if on:
			g.rect(32, cy + 1, 8, 1, v[4])
			if stop:
				g.rect(34, cy + 2, 4, 2, Color.WHITE)
	KitCard.key(g, 47, 4, String(s.get("key", "^")), active)
	g.rect(45, 22, 15, 14, k).rect(46, 23, 13, 12, KitArt.c("ink", 1))
	if stop:
		for d: int in [0, 7]:
			g.rect(47 + d, 24, 4, 10, Color.WHITE if active else v[4])
	else:
		KitCard._grid_s(g, ARROWS, {"X": v[4] if active else v[2]}, 46, 24, 2)
	for i in 3:
		g.rect(47 + i * 5, 36, 2, 2, gy3)
	blob(g, 59, 39)


## AUTO-FIRE: a ring of loose LEDs for the scope, the centre lamp, the belt as a row of LEDs (a
## chase while it fires), the lever switch, the two lamps, a resistor and tape.
static func _auto_fire(g: KitBuf, s: Dictionary, t: float) -> void:
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	var gy := KitArt.ramp("grey")
	var b := KitArt.ramp("bone")
	var k := KitArt.ink()
	var on := not bool(s.get("off", false))
	var c := 18
	var k8 := floori(t * 8)
	var pp := k8 % 2 if on else 0
	g.rect(c - 13, c, 27, 1, b[0]).rect(c, c - 13, 1, 27, b[0])
	for i in 8:
		var a := i * PI / 4.0 - PI / 2.0
		var lx := roundi(c + cos(a) * 11) - 1
		var ly := roundi(c + sin(a) * 11) - 1
		var br := on and ((i + (k8 >> 1)) & 1) == 1
		g.rect(lx - 1, ly - 1, 5, 5, k).rect(lx, ly, 3, 3, (cy[4] if br else cy[2]) if on else cy[0])
		if br:
			g.put(lx, ly, Color.WHITE)
	g.rect(c - 3, c - 3, 7, 7, k).rect(c - 2, c - 2, 5, 5, (Color.WHITE if pp else gd[4]) if on else KitArt.c("ink", 2))
	g.rect(3, 34, 34, 7, k).rect(4, 35, 32, 5, KitArt.c("ink", 1))
	var fire := on and bool(s.get("fire", false))
	for i in 8:
		var l := fire and (i + 8 - floori(t * 12) % 4) % 4 == 0
		if i % 4 == 3:
			g.rect(5 + i * 4, 36, 3, 3, KitArt.c("ink", 2))   # M91.2: 3 rounds of 4: the prototype fires at 75%
			continue
		g.rect(5 + i * 4, 36, 3, 3, gd[4] if l else gd[2])
		if l:
			g.put(5 + i * 4, 36, Color.WHITE)
	var bx := 39
	g.rect(bx, 12, 18, 20, k).rect(bx + 1, 13, 16, 18, gy[2]).rect(bx + 1, 13, 16, 1, gy[4]).rect(bx + 1, 30, 16, 1, gy[1]).rect(bx + 6, 15, 6, 14, k)
	var ky := 15 if on else 23
	g.rect(bx + 4, ky, 10, 6, k).rect(bx + 5, ky + 1, 8, 4, cy[3] if on else gy[3]).rect(bx + 5, ky + 1, 8, 1, Color.WHITE)
	for i in 3:
		g.rect(bx + 3 + i * 5, 32, 2, 2, gy[3])
	KitTower._led(g, 59, 5, KitArt.ramp("lime"), on)
	KitTower._led(g, 59, 37, KitArt.ramp("red"), not on)
	resistor(g, 38, 4, 17)
	blob(g, 37, 5)
	tape(g, 40, 36, 14, 6)


# --- round the unit: jumpers, tubes, the case ------------------------------------------------------

## The board between the widget and the bay, cleared of the 1.0 traces (WIRES_SIZE at WIRES_AT).
static func _clean(g: KitBuf) -> void:
	g.rect(5, 3, WIRES_SIZE.x - 6, 13, board())


static func _bez(g: KitBuf, p0: Vector2, p1: Vector2, p2: Vector2, c: Color, fat: bool) -> void:
	var prev := p0
	for i in range(1, 23):
		var u := i / 22.0
		var p := (p0 * (1.0 - u) * (1.0 - u) + p1 * 2.0 * u * (1.0 - u) + p2 * u * u).round()
		if fat:
			for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				g.line(prev.x + d.x, prev.y + d.y, p.x + d.x, p.y + d.y, c)
		else:
			g.line(prev.x, prev.y, p.x, p.y, c)
		prev = p


## PROTOTYPE: three jumper wires (red, gold, cyan) arcing from the widget's edge into the bay's
## top, in place of the traces. `n` the bay (the arcs alternate a little). WIRES_SIZE buffer.
## M97: `lift` rows the widget moved (a snap; negative up): the wires leave its edge that much
## higher or lower and still land in the bay.
static func jumpers(n: int, lift := 0) -> KitBuf:
	var g := KitBuf.new(WIRES_SIZE.x, WIRES_SIZE.y)
	_clean(g)
	var k := KitArt.ink()
	var cols := [KitArt.c("red", 3), KitArt.c("gold", 3), KitArt.c("cyan", 3)]
	var pts: Array = []
	# Unit-relative points (widget at x 1..64, the bay's top at y 16), shifted into the buffer.
	for j in 3:
		pts.append([Vector2(63 - WIRES_X0, clampi(14 - j * 2 + lift, 1, 14)), Vector2(69 + j * 7 - WIRES_X0, -6 + j * 3 + (n % 2) + lift),
			Vector2(73 + j * 7 - WIRES_X0, 15)])
	for q: Array in pts:
		_bez(g, q[0], q[1], q[2], k, true)
	for j in 3:
		var q: Array = pts[j]
		_bez(g, q[0], q[1], q[2], cols[j], false)
		var e: Vector2 = q[2]
		var s: Vector2 = q[0]
		g.rect(e.x - 1, 13, 3, 3, k).rect(e.x, 13, 1, 2, KitArt.c("grey", 4))
		g.rect(s.x - 1, s.y - 1, 3, 3, k).put(s.x, s.y, KitArt.c("grey", 4))
	return g


## OVERCLOCKED: two translucent cooling tubes in the module's colour from the widget's edge to the
## bay, coolant flowing (`f` 0..11: a 4-frame flow, a 2-frame impeller, a 6-frame LED), chrome
## fittings and the pump (9 x 10, its outlet into the bay). WIRES_SIZE buffer, unit-relative
## points shifted by WIRES_AT. Everything stays above the bay's top (y 16) and left of x 94.
static func tubes(id: String, f: int) -> KitBuf:
	var g := KitBuf.new(WIRES_SIZE.x, WIRES_SIZE.y)
	_clean(g)
	var r := hue_ramp(id)   # M82: the tube colour (Shop, Locked room... gold)
	var ox := WIRES_X0
	# Tube A at y 5 from the widget's edge into the pump; tube B at y 11, then down into the bay.
	var a_path: Array = []
	var b_path: Array = []
	for x in range(67, 85):
		a_path.append([x - ox, 5, true])
	for x in range(67, 77):
		b_path.append([x - ox, 11, true])
	for y in range(12, 16):
		b_path.append([76 - ox, y, false])
	_tube(g, b_path, r, f, 3)
	_tube(g, a_path, r, f, 0)
	# M82 (v17 section 12, T.std('oc')): no chrome flange at the widget: a 2 px ink joint off the
	# case's casing over both tubes (rows 2..14), the tubes from the next column.
	g.rect(66 - ox, 2, 2, 13, KitArt.ink())
	_fitting(g, 73 - ox, 13, 7, 3, r, true)
	_pump(g, 84 - ox, 2, r, f)
	return g


static func _tube(g: KitBuf, path: Array, r: Array, f: int, ph: int) -> void:
	var k := KitArt.ink()
	var bd := board()
	var lite: Color = r[4]
	var mid := bd.lerp(r[2], 0.75)
	var dark := bd.lerp(r[1], 0.8)
	for p: Array in path:
		g.rect(int(p[0]) - 2, int(p[1]) - 2, 5, 5, k)
	for p: Array in path:
		var x: int = p[0]
		var y: int = p[1]
		if bool(p[2]):
			g.rect(x - 1, y - 1, 3, 1, lite).rect(x - 1, y, 3, 1, mid).rect(x - 1, y + 1, 3, 1, dark)
		else:
			g.rect(x - 1, y - 1, 1, 3, lite).rect(x, y - 1, 1, 3, mid).rect(x + 1, y - 1, 1, 3, dark)
	# The coolant: a bright 3 px slug every 8 px, 2 px a frame, a white bubble at its head.
	for i in path.size():
		var p: Array = path[i]
		var u := posmod(i - (f % 4) * 2 - ph, 8)
		if u < 3:
			var x: int = p[0]
			var y: int = p[1]
			g.put(x, y, Color.WHITE if u == 0 else r[3])
			if bool(p[2]):
				g.put(x, y + 1, r[2])
			else:
				g.put(x + 1, y, r[2])


static func _fitting(g: KitBuf, x: int, y: int, w: int, h: int, r: Array, ring: bool) -> void:
	var gy := KitArt.ramp("grey")
	g.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, gy[2]).rect(x + 1, y + 1, w - 2, 1, gy[4]).rect(x + 1, y + h - 2, w - 2, 1, gy[1]).put(x + 1, y + 1, Color.WHITE)
	if ring:
		if w > h:
			g.rect(x + (w >> 1), y + 1, 1, h - 2, r[3])
		else:
			g.rect(x + 1, y + (h >> 1), w - 2, 1, r[3])


## The pump (9 x 10): a chrome block, the impeller's window (2 frames), the red temp LED, and a
## short outlet stub down into the bay (to y + 15).
static func _pump(g: KitBuf, x: int, y: int, r: Array, f: int) -> void:
	var gy := KitArt.ramp("grey")
	var k := KitArt.ink()
	g.rect(x, y, 9, 10, k).rect(x + 1, y + 1, 7, 8, gy[2]).rect(x + 1, y + 1, 7, 1, gy[4]).rect(x + 1, y + 1, 1, 8, gy[3]).rect(x + 1, y + 8, 7, 1, gy[1])
	g.rect(x + 2, y + 3, 5, 5, k).rect(x + 3, y + 4, 3, 3, r[1])
	var c: Color = r[4]
	if f % 2 == 1:
		g.rect(x + 4, y + 4, 1, 3, c).rect(x + 3, y + 5, 3, 1, c)
	else:
		g.put(x + 3, y + 4, c).put(x + 5, y + 4, c).put(x + 3, y + 6, c).put(x + 5, y + 6, c)
	g.put(x + 4, y + 5, Color.WHITE)
	var hot := f % 6 < 3
	g.rect(x + 6, y + 1, 2, 2, KitArt.c("red", 3) if hot else KitArt.c("red", 1))
	if hot:
		g.put(x + 6, y + 1, KitArt.c("red", 4))
	# The outlet into the bay.
	g.rect(x + 2, y + 10, 5, 15 - y - 9, k).rect(x + 3, y + 10, 1, 15 - y - 9, r[4]).rect(x + 4, y + 10, 1, 15 - y - 9, r[3] if f % 4 < 2 else r[2])
	g.rect(x + 5, y + 10, 1, 15 - y - 9, r[1])


## OVERCLOCKED: the tube's ink casing one px round the widget (M82, v17: no drop shadow; corners
## cut) and the top row of the pump's housing, which sits on the casing. CASE_SIZE buffer at
## mount - (1, 1); the Timer's casing starts under its bells.
static func oc_case(id := "") -> KitBuf:
	var g := KitBuf.new(CASE_SIZE.x, CASE_SIZE.y)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var top := int(TOP.get(id, 0))
	g.rect(1, top, WW, 1, k).rect(1, WH + 1, WW, 1, k).rect(0, top + 1, 1, WH - top, k).rect(WW + 1, top + 1, 1, WH - top, k)
	if top == 0:
		var hx := WW - TUBE_W - 7 + 1
		g.put(hx, 0, gy[4]).put(hx + 1, 0, gy[3]).put(hx + 2, 0, gy[2])
	return g
