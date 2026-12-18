class_name KitArt
extends RefCounted
## M71a (PLAN 0.16): the Game Card look's art kit, the owner-approved v13 mockup kit ported
## shape for shape: its 13 five-step ramps, its actors, pickups, effects, tiles, the room builder
## (rim lip, corner posts, door jambs, interior blocks with their contact shadow) and its fonts.
## Drawn in code into KitBuf: no image file. One cell is one art pixel; the game shows an art
## pixel as a whole number of screen pixels (3 at 1602x900).
##
## Every colour of the new game comes from here (systems/skins/ is the colour lint's home), so
## the scripts under card/ carry no Color literal. Variation comes from hash() only: no RNG, no
## Tuning, no rules. Kept apart from grids.gd on purpose: ArtSkin.digest() hashes that file.

const PAL := {
	"ink": ["#0e0a18", "#1b1430", "#2c2148", "#443366", "#65508f"],
	"floor": ["#141a45", "#1f2c68", "#2a408a", "#3a5aae", "#5a82d6"],
	"brick": ["#3a1430", "#7a2440", "#c2463f", "#ee7b4d", "#ffbf7d"],
	"red": ["#4d0f33", "#961b3f", "#e0324a", "#ff6a5c", "#ffb199"],
	"orange": ["#5e1d26", "#a83c1e", "#ec6f1f", "#ff9d38", "#ffd27a"],
	"gold": ["#5e3312", "#b06a14", "#f0aa1e", "#ffd83d", "#fff7b0"],
	"lime": ["#0f4038", "#1b7d3c", "#58c93a", "#aaf04a", "#eaffa0"],
	"mint": ["#0c3d44", "#128268", "#27d08d", "#7af5b4", "#d8ffe4"],
	"cyan": ["#122a66", "#1763b5", "#1fb0ea", "#6ae4fa", "#d8fcff"],
	"violet": ["#2b1263", "#5727b5", "#8e4bf0", "#bd8cff", "#ead8ff"],
	"magenta": ["#4f0f57", "#a01a8c", "#ec3fb4", "#ff85d3", "#ffd0ee"],
	"bone": ["#4f3a4c", "#8f7269", "#cfb894", "#f3e6c4", "#fffcee"],
	"grey": ["#22222f", "#474a60", "#78809a", "#b0b9cf", "#e8eef8"],
	# M79a (v15 stages_design.md 3.1 / 4.1): stage 2's muted teal floor, stage 3's floor and its
	# near-white walls (the owner kept monolith).
	"heap": ["#0b2422", "#123630", "#1a4a40", "#256152", "#3d826c"],
	"kernel": ["#0c0918", "#161029", "#211838", "#30244f", "#4a3a78"],
	"monolith": ["#3a3048", "#6a5e78", "#a89cb0", "#d8d0d8", "#f6f2f6"],
	# M110a (v21 stages_design.md 3): stage 4's hot wine floor and its aluminium heat-sink walls.
	"raster": ["#1a0914", "#2a0f20", "#3b162e", "#55203f", "#7a3156"],
	"fin": ["#2a2630", "#565060", "#8c8796", "#c4c0ca", "#efecf2"],
	# M111a (v21 stages_design.md 4): stage 5's steel-blue cable-tray floor and its black rack walls.
	"network": ["#090e18", "#0f1724", "#162233", "#203148", "#324c6c"],
	"rack": ["#07080e", "#11141e", "#1c2130", "#2c3448", "#46526e"],
	# M112a (v21 stages_design.md 5): stage 6's neutral editor-dark floor and its pale gutter walls.
	"source": ["#101012", "#18181c", "#222228", "#31313a", "#4a4a57"],
	"gutter": ["#23262f", "#3a3f4d", "#59607a", "#8690ab", "#c0c8dc"],
	# M115 (owner 2026-12-10, mockup look A): stage 1's BIOS POST-screen blue floor (its walls wear "grey").
	"bios": ["#050a52", "#081283", "#0b1fa8", "#2238cc", "#4a64f0"],
	"olive": ["#2a2a14", "#4a4a24", "#6b6b34", "#8f8f4a", "#b8b874"],   # M115: the weapons wing's cases and cans
	# M159a (mockup v60): SANDBOX's flat dev-grid grey (THE RASTER's variant).
	"greybox": ["#30333a", "#3d4149", "#4c515b", "#626875", "#858c9b"],
	# M159b (mockup v60): THE CLOUD's sky floor and its white cloud walls (THE NETWORK's variant).
	# M159c (mockup v60): POWER SUPPLY's black steel (THE BOARD's variant).
	"psu": ["#15161b", "#202229", "#2c2f38", "#3c404b", "#5a5f6c"],
	# M159d (mockup v60): RECYCLE BIN's paper floor, its mesh walls and its manila folders.
	"binpaper": ["#26261c", "#36362a", "#4a4a3a", "#64644e", "#86866a"],
	"binmesh": ["#121610", "#1e2616", "#2c3822", "#3c4a2e", "#566a40"],
	"folder": ["#4a3416", "#6e4e1e", "#9a7030", "#c49a4a", "#e8c878"],
	"sky": ["#1c3354", "#244270", "#2f558e", "#4572ad", "#6e98cc"],
	"cloud": ["#8aa6c8", "#b4c8e0", "#d4e2f0", "#eaf2fa", "#ffffff"],
	# M162 (mockup v61): THE CLOUD's storm grey (THUNDERHEAD, its dark bank).
	"storm": ["#1b1430", "#2e2a48", "#474a60", "#6a7090", "#9aa2be"],
}
const T := 16                                   ## a tile, in art px
const WHITE := Color.WHITE
const SHADE := Color(0.031, 0.024, 0.094, 0.38)   ## the one flat contact-shadow tone
const SHADE_SOFT := Color(0.031, 0.024, 0.094, 0.42)   ## an actor's ground ellipse
const DEEP := Color(0.027, 0.149, 0.18)         ## the board's deepest green (#07262e)
const BOARD_SPECK := Color(0.047, 0.29, 0.286)  ## #0c4a49
const BAY_DOT := Color(0.051, 0.125, 0.322)     ## #0d2052
const CASE_LO := Color(0.141, 0.047, 0.125)     ## #240c20
const SLOT_DARK := Color(0.0511, 0.0943, 0.1178)  ## #0d181e: the armory's PASSIVES slots' screens

## Sprite name -> frame count. Enemies: frames 0, 1 move, 2 the attack tell.
const FRAMES := {
	"player": 8, "beetle": 3, "worm": 3, "trojan": 3, "glitch": 3, "spy": 3, "bomb": 3,
	"blob": 4, "bullet": 2, "bullet_enemy": 2, "bit": 4, "heart": 1,
	"fx_muzzle": 3, "fx_spark": 3, "fx_poof": 2, "fx_casing": 2, "fx_tell": 1,
	# M71c (KitStage): the elite, the boss and its cracked phase-2 body, the key card, the
	# restore station (frame 2: used), the terminal's cabinet, the glint.
	"elite": 3, "boss": 3, "boss2": 3, "keycard": 1, "stagekey": 1, "station": 3, "terminal": 2, "fx_glint": 3,
	# M73 (KitMods): the data cache (closed, open), a loot crate (whole, hit), the champion's crown.
	"cache": 2, "loot_crate": 2, "crown": 1,
	# M102: the LINK CHIP pickup, one per link colour (frame 1: its plus in the colour's light).
	"linkchip_red": 2, "linkchip_orange": 2, "linkchip_cyan": 2, "linkchip_violet": 2, "linkchip_mint": 2,
	# M149 (owner 2026-12-17, mockup v53 section 1): an enemy shot is a ringed orb (frame 1: the core
	# swells), a boss's heavy shot the bigger one. Their ink ring is drawn in, not outlined.
	"orb": 2, "orb_heavy": 2,
}
const NO_OUTLINE: Array[String] = ["fx_muzzle", "fx_spark", "fx_poof", "fx_glint", "orb", "orb_heavy"]
## M149: the player's bolt is turned on the art grid in this many steps a full turn.
const BOLT_STEPS := 32
## M149: the bolt's trail, art px behind its middle, back to front: 2 gold, 2 mint, 2 dithered mint.
const BOLT_TRAIL: Array[Array] = [["gold", 3], ["gold", 3], ["mint", 3], ["mint", 3], ["mint", 2], ["mint", 2]]
const BOLT_TRAIL_FROM := 6   ## the trail's first px, art px behind the bolt's middle (under its ink)
const ANIM_PLAYER := {"idle": [0, 1], "run": [2, 3, 4, 5], "dash": [6], "hit": [7]}
## The six common enemies of the pivot, in the design page's order.
const ENEMIES: Array[String] = ["beetle", "worm", "trojan", "glitch", "spy", "bomb"]
const BLOB_HAPPY := 0
const BLOB_THINKING := 1
const BLOB_WORRIED := 2
const BLOB_SURPRISED := 3
const TILES: Array[String] = ["floor_a", "floor_b", "floor_c", "floor_d", "floor_e",
	"wall_top", "wall_top_s", "wall_top_e", "wall_top_w", "wall_face", "wall_face_b", "wall_face_c",
	"wall_corner_nw", "wall_corner_ne", "wall_corner_sw", "wall_corner_se", "wall_post"]
const SIDES: Array[String] = ["n", "e", "s", "w"]
const DOOR_KINDS: Array[String] = ["open", "locked", "boss"]

static var _ramps := {}
static var _rev := {}
static var _bufs := {}
static var _tex := {}
static var _small := {}
## M74e (the owner's "small freezes"): what building cached textures cost. `built_us` sums every
## tex_of build of the process; with `profile` on, each build of at least `profile_ms` is kept
## in `slow` as [key, ms] (a debug run and the hitch tool read them).
static var built_us := 0
static var profile := false
static var profile_ms := 2.0
static var slow: Array = []


# --- palette -----------------------------------------------------------------------------

## A ramp's five colours, deepest first (2 is the base, 4 the hue-shifted highlight).
static func ramp(name: String) -> Array:
	if _ramps.is_empty():
		for key: String in PAL:
			var list: Array = []
			for i in 5:
				var col := Color.html(PAL[key][i])
				list.append(col)
				_rev[col.to_rgba32()] = [key, i]
			_ramps[key] = list
	return _ramps.get(name, _ramps["ink"])


static func c(name: String, i: int) -> Color:
	return ramp(name)[clampi(i, 0, 4)]


static func ink() -> Color:
	return c("ink", 0)


## M82 (v17 FRAME token): a dark ("c") plate's bottom / right bevel: its ramp's deepest step half
## way to ink (was a second ink row, so dark plates read 2 px of ink there against 1 + 1 on the
## light plates).
static func plate_lo(r: Array) -> Color:
	return (r[0] as Color).lerp(ink(), 0.5)


## A colour with another alpha (the game's fades and veils; the lint keeps literals here).
static func alpha(col: Color, a: float) -> Color:
	return Color(col.r, col.g, col.b, a)


## M143: a palette colour's [ramp name, index] ([] when it is none of the ramps').
static func ramp_of(col: Color) -> Array:
	ramp("ink")
	var r: Variant = _rev.get(col.to_rgba32())
	return r if r != null else []


## The kit's hash (the mockup's, bit for bit, so a room's floor matches its still).
static func hash3(a: int, b: int, d: int) -> int:
	var h := _imul(a, 374761393) ^ _imul(b, 668265263) ^ _imul(d + 7, 1274126177)
	h = _imul(h ^ (h >> 13), 1103515245)
	return (h ^ (h >> 16)) & 0xFFFFFFFF


static func _imul(a: int, b: int) -> int:
	var x := a & 0xFFFFFFFF
	var y := b & 0xFFFFFFFF
	var lo := (x & 0xFFFF) * y
	var hi := (((x >> 16) * y) & 0xFFFF) << 16
	return (lo + hi) & 0xFFFFFFFF


static func _char_map(ramps: Array) -> Dictionary:
	var m := {"k": ink(), "K": c("ink", 1), "w": WHITE}
	var sets := ["12345", "abcde", "ABCDE", "pqrst"]
	for s in sets.size():
		var r := ramp(ramps[s] if s < ramps.size() else ramps[0])
		for i in 5:
			m[sets[s][i]] = r[i]
	return m


## M102: a LINK CHIP on the floor, 11x7: a module chip in its link's colour, gold pins top and
## bottom, a white plus on its face (frame 1: the plus in the colour's light, a slow pulse).
static func link_chip(colour: String, f: int) -> KitBuf:
	var rows: Array = [".c.c.c.c.c.", "k333333333k", "k3444w4443k", "k344www443k", "k3444w4443k", "k222222222k", ".c.c.c.c.c."]
	if f == 1:
		rows = rows.map(func(r: String) -> String: return r.replace("w", "5"))
	return _g(rows, [colour, "gold"], 11, 7)


## M149 (owner 2026-12-17, mockup v53 section 1): the player's bolt, 11 x 3 pointing right (white
## tip), turned to `step` of BOLT_STEPS on the art grid (nearest neighbour), then inked: the ring
## stays whole at every angle. Square, its middle cell the shot's middle. Looks only. `big` (a big
## round's scale): the body scaled on the art grid before the turn (the ink stays 1 px).
static func bolt(step: int, big := 1.0) -> KitBuf:
	var body := scaled(_g(["..23344w...", "1233445wwww", "..23344w..."], ["gold"], 11, 3), big)
	return turned(body, TAU * posmod(step, BOLT_STEPS) / BOLT_STEPS).outlined(ink())


## M156 (owner 2026-12-18, mockup v57): the four guns that fired the pistol's bolt get their own
## round, pointing right, turned and inked as `bolt`: the shotgun's diamond pellet, the revolver's
## heavy bone-and-gold slug, the laser's white needle in a cyan jacket, the launcher's finned rocket
## (its warhead white on frame 1; callers pass 0 under reduce_flashing). Looks only.
const SHOT_ROWS := {
	"pellet": [[".d45.", "dd45w", ".d45."], ["gold", "orange"]],
	"slug": [["....d445......", "..dd44555444..", "dd445DDwwwwwDw", "..dd44555444..", "....d445......"], ["gold", "orange", "bone"]],
	"needle": [[".4444555555555..", "5555wwwwwwwwwwww", ".4444ddddddddd.."], ["cyan", "mint"]],
	"rocket": [["4d..........", ".dsDDDD444d.", ".dDDDDD445Td", ".dsDDDD444d.", "4d.........."], ["gold", "orange", "bone", "grey"]],
}
## M156: each round's trail (as BOLT_TRAIL) and the cell from which it dithers: the pellet a short
## amber-to-smoke tail, the slug a crisp bone-gold-mint contrail, the needle a solid cyan beam, the
## rocket gold exhaust then puffs of smoke.
const SHOT_TRAILS := {
	"bolt": [BOLT_TRAIL, 4],
	"pellet": [[["orange", 3], ["grey", 2], ["grey", 1]], 2],
	"slug": [[["bone", 4], ["bone", 4], ["gold", 3], ["gold", 3], ["mint", 3], ["mint", 2]], 99],
	"needle": [[["cyan", 4], ["cyan", 4], ["cyan", 3], ["cyan", 3], ["mint", 2], ["mint", 2]], 99],
	"rocket": [[["gold", 3], ["grey", 3], ["grey", 3], ["grey", 2], ["grey", 2], ["grey", 1]], 1],
}


## M156: the round of `kind` ("bolt" or a SHOT_ROWS key) at `step`, `big` and frame `f`.
static func shot_round(kind: String, step: int, big := 1.0, f := 0) -> KitBuf:
	if not SHOT_ROWS.has(kind):
		return bolt(step, big)
	var rows: Array = SHOT_ROWS[kind][0]
	if kind == "rocket":
		rows = rows.map(func(r: String) -> String: return r.replace("T", "w" if f == 1 else "5"))
	var body := scaled(_g(rows, SHOT_ROWS[kind][1]), big)
	return turned(body, TAU * posmod(step, BOLT_STEPS) / BOLT_STEPS).outlined(ink())


## M156: how far behind its middle a round's trail starts (art px): its half length, past the ink.
static func shot_trail_from(kind: String, big := 1.0) -> int:
	if not SHOT_ROWS.has(kind):
		return roundi(BOLT_TRAIL_FROM * big)
	return roundi(String(SHOT_ROWS[kind][0][0]).length() / 2.0 * big) + 1


## M149: `s` scaled by `k` on the art grid (nearest neighbour, whole art px): a big round stays on
## the grid instead of drawing bigger cells. `s` itself at 1.
static func scaled(s: KitBuf, k: float) -> KitBuf:
	if is_equal_approx(k, 1.0) or k <= 0.0:
		return s
	var w := maxi(1, roundi(s.w * k))
	var h := maxi(1, roundi(s.h * k))
	var o := KitBuf.new(w, h)
	for y in h:
		for x in w:
			var col := s.at(mini(s.w - 1, floori((x + 0.5) * s.w / w)), mini(s.h - 1, floori((y + 0.5) * s.h / h)))
			if col.a > 0.0:
				o.put(x, y, col)
	return o


## The bolt step nearest to a heading (radians).
static func bolt_step(angle: float) -> int:
	return posmod(roundi(angle / TAU * BOLT_STEPS), BOLT_STEPS)


## `s` turned by `ang` about its middle on the art grid (nearest neighbour, the mockup's rot()):
## a (2R + 1) square, R the half diagonal plus one.
static func turned(s: KitBuf, ang: float) -> KitBuf:
	var cx := (s.w - 1) / 2.0
	var cy := (s.h - 1) / 2.0
	var r := ceili(sqrt(float(s.w * s.w + s.h * s.h)) / 2.0) + 1
	var o := KitBuf.new(2 * r + 1, 2 * r + 1)
	var cs := cos(-ang)
	var sn := sin(-ang)
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var col := s.at(floori(cs * i - sn * j + cx + 0.5), floori(sn * i + cs * j + cy + 0.5))
			if col.a > 0.0:
				o.put(i + r, j + r, col)
	return o


## M149: the bolt's stepped trail behind a shot heading `angle`: up to `n` (of 6) cells, each
## [Vector2i art px from the shot's middle, Color], from `from` art px back. No alpha: gold, then
## mint, the last two on a checker (dithered).
static func bolt_trail(angle: float, n: int, from := BOLT_TRAIL_FROM, kind := "bolt") -> Array:
	var out: Array = []
	var u := Vector2.from_angle(angle)
	var spec: Array = SHOT_TRAILS.get(kind, SHOT_TRAILS["bolt"])   # M156: each round its own trail
	var cells: Array = spec[0]
	for i in mini(n, cells.size()):
		var d := float(from + i)
		var at := Vector2i(floori(-u.x * d + 0.5), floori(-u.y * d + 0.5))
		if i >= int(spec[1]) and ((at.x + at.y) & 1) != 0:
			continue
		out.append([at, c(String(cells[i][0]), int(cells[i][1]))])
	return out


static func _g(rows: Array, ramps: Array, w := 0, h := 0) -> KitBuf:
	var mw := 0
	for r: String in rows:
		mw = maxi(mw, r.length())
	return KitBuf.new(w if w > 0 else mw, h if h > 0 else rows.size()).grid(rows, _char_map(ramps))


static func _mirror(rows: Array) -> Array:
	var out: Array = []
	for r: String in rows:
		out.append(r + r.reverse())
	return out


## Ramp colours one step darker from column x0 rightwards (the kit's cheap side light).
static func _shade_right(b: KitBuf, x0: int) -> KitBuf:
	return b.mapped(func(col: Color, x: int, _y: int) -> Color:
		if x < x0:
			return col
		var r: Variant = _rev.get(col.to_rgba32())
		if r == null or int(r[1]) < 2 or String(r[0]) == "ink":
			return col
		return c(r[0], int(r[1]) - 1))


# --- sprites -----------------------------------------------------------------------------

static func frames(name: String) -> int:
	return int(FRAMES.get(name, KitHeap.FRAMES.get(name, KitKernel.FRAMES.get(name, KitRoot.FRAMES.get(name, KitRaster.FRAMES.get(name, KitNetwork.FRAMES.get(name, KitSource.FRAMES.get(name, KitTutorial.FRAMES.get(name, KitVariants.FRAMES.get(name, 0))))))))))


## A sprite frame as a buffer (outlined unless it is an effect). `flash` is the white hit
## frame, `flip` mirrors it. Cached; do not draw into the result.
static func sprite(name: String, frame := 0, flash := false, flip := false) -> KitBuf:
	var n := frames(name)
	if n <= 0:
		return null
	var f := posmod(frame, n)
	var key := "%s|%d|%d|%d" % [name, f, int(flash), int(flip)]
	if _bufs.has(key):
		return _bufs[key]
	ramp("ink")
	var b := _draw_sprite(name, f)
	if flash:
		b = b.flashed()
	if not name in NO_OUTLINE and not name in KitKernel.NO_OUTLINE and not name in KitRaster.NO_OUTLINE and not name in KitNetwork.NO_OUTLINE and not name in KitSource.NO_OUTLINE:
		b = b.outlined(ink())
	if flip:
		b = b.flip_x()
	_bufs[key] = b
	return b


static func tex(name: String, frame := 0, flash := false, flip := false) -> Texture2D:
	var key := "s|%s|%d|%d|%d" % [name, posmod(frame, maxi(1, frames(name))), int(flash), int(flip)]
	if not _tex.has(key):
		var b := sprite(name, frame, flash, flip)
		_tex[key] = b.texture() if b != null else null
	return _tex[key]


## Any buffer as a cached texture under a caller's key.
static func tex_of(key: String, make: Callable) -> Texture2D:
	if not _tex.has(key):
		var t0 := Time.get_ticks_usec()
		_tex[key] = (make.call() as KitBuf).texture()
		var us := Time.get_ticks_usec() - t0
		built_us += us
		if profile and us >= profile_ms * 1000.0:
			slow.append([key, us / 1000.0])
	return _tex[key]


## M74e: true once `key` has a cached texture (a pre-warm skips it).
static func has_tex(key: String) -> bool:
	return _tex.has(key)


static func size(name: String) -> Vector2i:
	var b := sprite(name, 0)
	return Vector2i(b.w, b.h) if b != null else Vector2i.ZERO


## The soft ground ellipse under an actor, as a texture (w x h art px).
static func shadow_tex(w: int, h: int) -> Texture2D:
	h = maxi(3, h)
	return tex_of("shadow|%d|%d" % [w, h], func() -> KitBuf:
		var b := KitBuf.new(maxi(2, w + 2), h)
		for j in h:
			var ny := (j + 0.5 - h / 2.0) / (h / 2.0)
			var hw := roundi(sqrt(maxf(0.0, 1.0 - ny * ny)) * w / 2.0)
			if hw > 0:
				b.rect(b.w / 2 - hw, j, hw * 2, 1, SHADE_SOFT)
		return b)


static func _draw_sprite(name: String, f: int) -> KitBuf:
	if name.begins_with("linkchip_"):
		return link_chip(name.trim_prefix("linkchip_"), f)
	match name:
		"player":
			return _player(f)
		"beetle":
			return _beetle(f)
		"worm":
			return _worm(f)
		"trojan":
			return _trojan(f)
		"glitch":
			return _glitch(f)
		"spy":
			return _spy(f)
		"bomb":
			return _bomb(f)
		"blob":
			return _blob(f)
		"bullet":
			if f == 0:
				return _g([".343.", "35w53", "4www4", "35w53", ".343."], ["gold"], 5, 5)
			return _g(["...343.", "B235w53", "AB4www4", "B235w53", "...343."], ["gold", "gold", "orange"], 7, 5)
		"orb":
			# M149: ink ring, magenta rim (r q s), red body, white core; frame 1 swells the core.
			if f == 0:
				return _g(["...kkk...", ".kkrrrkk.", ".kr434rk.", "kr43w34rk", "kr3www3rk", "kr43w34rk", ".kq333qk.",
					".kkqqqkk.", "...kkk..."], ["red", "red", "red", "magenta"], 9, 9)
			return _g(["...kkk...", ".kkrsrkk.", ".kr454rk.", "kr45w54rk", "ks5www5sk", "kr45w54rk", ".kq454qk.",
				".kkqqqkk.", "...kkk..."], ["red", "red", "red", "magenta"], 9, 9)
		"orb_heavy":
			if f == 0:
				return _g(["....kkk....", "..kkrrrkk..", ".krr343rrk.", ".kr34443rk.", "kr3445443rk", "kr344w443rk",
					"kr3445443rk", ".kq34443qk.", ".kqq333qqk.", "..kkqqqkk..", "....kkk...."], ["red", "red", "red", "magenta"], 11, 11)
			return _g(["....kkk....", "..kkrsrkk..", ".krr454rrk.", ".kr45w54rk.", "kr45www54rk", "ks4wwwww4sk",
				"kr45www54rk", ".kq45w54qk.", ".kqq454qqk.", "..kkqqqkk..", "....kkk...."], ["red", "red", "red", "magenta"], 11, 11)
		"bullet_enemy":
			if f == 0:
				# M124.7 (owner: "a tiny more pronounced"): the white core's outer layer turns red: a 2 px
				# red edge round a white middle.
				return _g([".ccc.", "ccdcc", "cdwdc", "ccdcc", ".ccc."], ["magenta", "red"], 5, 5)
			return _g([".333.", "33433", "34w43", "33433", ".333."], ["red"], 5, 5)
		"bit":
			return _g([
				["55554", "5w443", "54433", "54332", "43322"],
				["..5..", ".5w4.", "54443", ".433.", "..3.."],
				[".54..", ".w4..", ".44..", ".43..", ".32.."],
				["..5..", ".5w4.", "54443", ".433.", "..3.."]][f], ["mint"], 5, 5)
		"heart":
			return _g([".44...33.", "4w44.3333", "445433333", "444333332", ".4333332.", "..33332..",
				"...332...", "....2...."], ["red"])
		"fx_muzzle":
			var b := KitBuf.new(11, 9)
			if f == 0:
				b.blit(_g(["...4", "..454...4", ".45w5444", "45www55544", "5wwwwww5554", "45www55544",
					".45w5444", "..454...4", "...4"], ["gold"]), 0, 0)
			elif f == 1:
				b.blit(_g([".B4B", "B4w544", "4www554", "B4w544", ".B4B"], ["gold", "gold", "orange"]), 0, 2)
			else:
				b.blit(_g([".dd", "deed", "deeed", ".ded", "..d"], ["gold", "grey"]), 1, 2)
			return b
		"fx_spark":
			return _g([["...w...", ".4.w.4.", "..www..", "wwwwwww", "..www..", ".4.w.4.", "...w..."],
				["4..5..4", "", "...w...", "5.www.5", "...w...", "", "4..5..4"],
				["3.....3", "", "", "...4...", "", "", "3.....3"]][f], ["gold"], 7, 7)
		"fx_casing":
			return _g(["453"], ["gold"], 3, 2) if f == 0 else _g(["5", "4", "3"], ["gold"], 2, 3)
		"fx_tell":
			return _g(["454", "454", "454", ".4.", "...", ".5."], ["gold"])
		"fx_poof":
			var p := KitBuf.new(13, 13)
			var y := ramp("grey")
			if f == 0:
				p.disc(6.5, 6.5, 4.5, y[3]).disc(5.5, 5.5, 3, y[4]).disc(6.5, 6.5, 1.5, WHITE)
			else:
				p.disc(3.5, 4.5, 2.6, y[3]).disc(9.5, 3.5, 2.2, y[4]).disc(8.5, 9.5, 2.6, y[3])
				p.disc(3.5, 10, 1.6, y[4]).disc(6.5, 6.5, 1.2, KitBuf.CLEAR)
			return p
	if name in KitStage.NAMES:
		return KitStage.draw(name, f)
	if name in KitMods.NAMES:
		return KitMods.draw(name, f)
	if KitHeap.FRAMES.has(name):
		return KitHeap.draw(name, f)   # M79a: stage 2's actors
	if KitKernel.FRAMES.has(name):
		return KitKernel.draw(name, f)   # M81a: stage 3's actors
	if KitRoot.FRAMES.has(name):
		return KitRoot.draw(name, f)   # M81b: ROOT
	if KitRaster.FRAMES.has(name):
		return KitRaster.draw(name, f)   # M110a: stage 4's actors
	if KitNetwork.FRAMES.has(name):
		return KitNetwork.draw(name, f)   # M111a: stage 5's actors
	if KitSource.FRAMES.has(name):
		return KitSource.draw(name, f)   # M112a: stage 6's actors
	if KitVariants.FRAMES.has(name):
		return KitVariants.draw(name, f)   # M162: the M159 stages' own actors (mockup v61)
	if KitTutorial.FRAMES.has(name):
		return KitTutorial.draw(name, f)   # M117: the tutorial's INSTALLER.EXE
	return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)


## The player: a small antivirus agent. Cyan suit, white helmet, orange scarf.
static func _player(f: int) -> KitBuf:
	var r := ["cyan", "grey", "orange"]
	var head := [
		"..C...........",
		"..c.eeeee.....",
		"..ceeeeeeed...",
		"..eeeeeeeed...",
		"..eeeKKKKKKK..",
		"..eedK5wK5wK..",
		"..eddK54K54K..",
		"..dddKKKKKKK..",
		"...cdddddcc..."]
	var head_hit: Array = head.slice(0, 5) + ["..eedK5KKK5K..", "..eddKK5K5KK..", "..dddKKKKKKK..", "...cdddddcc..."]
	# M71c.1: no gun in the sprite: the weapon in hand is KitGuns' (KitActor draws it).
	var body_a := [".DDC334431....", "DC..33443.....", "....23333....."]
	var body_b := ["DDDC334431....", "....33443.....", "....23333....."]
	var legs := {
		"idle": ["....22.22.....", "...ddd.ddd...."],
		"a": ["...22...22....", "..dd....ddd..."],
		"b": [".....222......", ".....ddd......"],
		"c": ["....22.22.....", "...dd...dd...."],
		"hit": ["...22..22.....", "..ddd..ddd...."],
	}
	var dash := [
		"", "", "", "",
		".........eeeee....",
		"........eeeeeedd..",
		".......eeedKKKKKK.",
		".......dddK5wK5wK.",
		"CDDC...cddK54K54K.",
		".CDDDC33ddKKKKKK..",
		"...CD33344........",
		"..22233333........",
		".dd222............"]
	match f:
		0:
			return _g([""] + head + body_a + legs["idle"], r, 16, 15)
		1:
			return _g(["", ""] + head + [body_b[0], body_a[1]] + legs["idle"], r, 16, 15)
		2:
			return _g([""] + head + body_a + legs["a"], r, 16, 15)
		3, 5:
			return _g(head + body_b + legs["b"] + [""], r, 16, 15)
		4:
			return _g([""] + head + body_a + legs["c"], r, 16, 15)
		6:
			return _g(dash, r, 18, 15)
	return _g([""] + head_hit + [".DC.33443cdde.", "DC..33443b....", "....23333....."] + legs["hit"], r, 16, 15)


## 1 glitch beetle: wide red shell, gold pincers.
static func _beetle(f: int) -> KitBuf:
	var base := ["......444", "....44552", "...455542", "..4554442", "..4444432", "334444332", "..3443332",
		"33.33cccc", "...3cwDcc", "33.2cwDcc", "...2ccccc", "...D..ccc", "...C.....", "....CD..."]
	var alt := base.duplicate()
	alt[4] = "334444432"
	alt[5] = "..4444332"
	alt[6] = "333443332"
	alt[7] = "...33cccc"
	alt[8] = "33.3cwDcc"
	alt[9] = "...2cwDcc"
	alt[10] = "33.2ccccc"
	var tell := ["......555", "....55552", "...555542", "..5554442", "334444432", "..4444332", "333443332",
		"...33cccc", "33.3cwwcc", "...2cwwcc", "33.2ccccc", "..D...ccc", ".D.......", ".DE......"]
	return _shade_right(_g(_mirror([base, alt, tell][f]), ["red", "ink", "gold"], 18, 14), 12)


## 2 worm: lime segments, side view.
static func _worm(f: int) -> KitBuf:
	var b := KitBuf.new(21, 14)
	var l := ramp("lime")
	var d := [l[0], l[0], l[1], l[2], l[3]]
	var tell := f == 2
	var ph := 1.7 if f == 1 else 0.0
	b.put(0, 9, l[1]).put(1, 9, l[2])
	for i in 4:
		var x := 3.5 + i * 3.3
		var y := 9 + sin(ph + i * 1.4) * 1.5
		var r := 2.7 + i * 0.2
		if tell:
			y = 10 - i * 0.6
		b.ball(x, y, r, r, d if i % 2 else l)
	var hy := 5.5 if tell else 8 + sin(ph + 5.6) * 1.2
	var hx := 15.0 if tell else 15.5
	b.ball(hx, hy, 4.2, 4.2, l)
	b.put(hx - 2, hy - 5, l[2]).put(hx - 3, hy - 6, l[3]).put(hx + 1, hy - 5, l[2]).put(hx + 2, hy - 6, l[3])
	b.rect(hx, hy - 2, 2, 2, WHITE).put(hx + 1, hy - 1, ink()).put(hx - 1, hy - 3, l[0]).put(hx, hy - 3, l[0])
	if tell:
		b.rect(hx + 1, hy + 1, 3, 2, c("red", 1)).put(hx + 1, hy + 1, WHITE).put(hx + 3, hy + 1, WHITE)
		b.put(hx + 2, hy + 3, WHITE).rect(hx, hy - 2, 2, 2, c("gold", 4)).put(hx + 1, hy - 1, c("red", 2))
	else:
		b.put(hx + 2, hy + 2, WHITE).put(hx + 3, hy + 1, l[0]).put(hx + 2, hy + 1, l[0])
	return b


## 3 trojan: wooden horse on wheels, belly hatch.
static func _trojan(f: int) -> KitBuf:
	var a := [
		"..........d.....",
		".........4d4....",
		"........c44454..",
		".......cc4wk44..",
		".......c44444444",
		"......cc34443k43",
		"......c333333332",
		"......c3332.....",
		"..444443332.....",
		".4455444432.....",
		"34454444432.....",
		"34kkkkkk432.....",
		"34k2222k332.....",
		"33kkkkkk322.....",
		".3333333222.....",
		"..CD....CD......",
		".CECB..CECB.....",
		"..BB....BB......"]
	var b := a.duplicate()
	b[15] = "..DC....DC......"
	b[16] = ".CCEB..CCEB....."
	b[0] = "..........dd...."
	b[14] = "..33333332222..."
	var t := a.duplicate()
	t[3] = ".......cc4wE44.."
	t[11] = "34kwwwwk432....."
	t[12] = "34k5445k332....."
	t[13] = "33k....k322....."
	t[14] = ".33kkkkkk22....."
	return _g([a, b, t][f], ["orange", "gold", "grey"], 16, 18)


## 4 glitch: corrupted pixel block, torn and fragmented.
static func _glitch(f: int) -> KitBuf:
	var b := KitBuf.new(18, 17)
	var m := ramp("magenta")
	var cy := ramp("cyan")
	var tell := f == 2
	var x0 := 3 if tell else 4
	var y0 := 3 if tell else 4
	var s := 11 if tell else 9
	b.rect(x0, y0, s, s, m[2]).rect(x0, y0, s, 1, m[3]).rect(x0, y0, 1, s, m[3])
	b.put(x0, y0, m[4]).put(x0 + 1, y0, m[4]).put(x0, y0 + 1, m[4])
	b.rect(x0, y0 + s - 1, s, 1, m[1]).rect(x0 + s - 1, y0 + 1, 1, s - 1, m[1])
	# The tear: two rows slide sideways, cyan fringe.
	var ty := y0 + s - 4
	var sh := -2 if f == 1 else 2
	b.rect(x0, ty, s, 2, KitBuf.CLEAR).rect(x0 + sh, ty, s, 2, m[2]).rect(x0 + sh + s - 1, ty, 1, 2, m[1])
	b.rect(x0 + sh - 1 if sh > 0 else x0 + sh + s, ty, 1, 2, cy[3])
	var ex := x0 + 2
	var ey := y0 + 2
	if tell:
		b.rect(ex, ey, 3, 3, WHITE).rect(ex + 5, ey, 3, 3, WHITE).put(ex + 1, ey + 1, c("red", 2)).put(ex + 6, ey + 1, c("red", 2))
		b.rect(ex + 1, ey + 5, 6, 2, ink()).put(ex + 2, ey + 5, WHITE).put(ex + 4, ey + 5, WHITE).put(ex + 6, ey + 5, WHITE)
	else:
		b.rect(ex, ey, 2, 2, WHITE).rect(ex + 4, ey, 2, 2, WHITE).put(ex + 1, ey + 1, ink()).put(ex + 4, ey + 1, ink())
		b.put(ex - 1, ey - 1, m[0]).put(ex, ey - 1, m[0]).put(ex + 5, ey - 1, m[0]).put(ex + 6, ey - 1, m[0])
	var gold := ramp("gold")
	var fr: Array = [[[14, 1, 3, cy], [0, 12, 2, gold], [13, 14, 2, m], [1, 2, 2, cy]],
		[[15, 3, 3, cy], [1, 13, 2, gold], [12, 15, 2, m], [0, 4, 2, cy]],
		[[15, 0, 3, cy], [0, 15, 2, gold], [16, 14, 2, m], [0, 0, 2, cy]]][f]
	for q: Array in fr:
		b.rect(q[0], q[1], q[2], q[2], q[3][3]).put(q[0], q[1], q[3][4]).put(q[0] + q[2] - 1, q[1] + q[2] - 1, q[3][2])
	return b


## 5 spy: an eyeball on a tripod of thin legs.
static func _spy(f: int) -> KitBuf:
	var b := KitBuf.new(16, 17)
	var v := ramp("violet")
	var bone := ramp("bone")
	var tell := f == 2
	var k := 1 if f == 1 else 0
	b.line(5, 10, 1 + k, 16, v[2]).line(10, 10, 14 - k, 16, v[1]).line(7, 11, 7 + (1 if k else -1), 16, v[1])
	b.put(1 + k - 1, 16, v[3]).put(15 - k, 16, v[2]).put(7 + (2 if k else -2), 16, v[2])
	b.ball(8, 6.5, 6.5, 6.5, v)
	b.ell(8.5, 7, 4.6, 4.4 if tell else 3.6, bone[4]).rect(5, 9, 7, 1, bone[3])
	var ir := ramp("red") if tell else ramp("cyan")
	b.disc(9, 7, 2.6 if tell else 2.3, ir[2]).disc(9, 7, 1.2, ink()).put(8, 5, WHITE).put(9, 5, ir[3])
	if tell:
		b.put(10, 7, c("gold", 4)).put(9, 7, c("gold", 3))
	else:
		b.rect(4, 3, 9, 1, v[1]).rect(5, 4, 3, 1, v[1])
	b.put(3, 0, v[3]).put(4, 1, v[2]).put(12, 0, v[2]).put(11, 1, v[1])
	return b


## 6 logic bomb: bone-white ball, fuse, LED scowl, little feet.
static func _bomb(f: int) -> KitBuf:
	var b := KitBuf.new(16, 17)
	var n := ramp("bone")
	var tell := f == 2
	var r := 6.6 if tell else 5.6
	var cy := 9.4 if tell else 10.0
	var rmp: Array = [c("red", 1), c("red", 2), c("red", 4), n[4], WHITE] if tell else n
	b.rect(4 + (1 if f == 1 else 0), 15, 3, 2, c("orange", 2)).rect(9 + (-1 if f == 1 else 0), 15, 3, 2, c("orange", 1))
	b.ball(8, cy, r, r, rmp)
	b.rect(7, cy - r - 1, 3, 2, c("grey", 1)).put(7, cy - r - 1, c("grey", 3))
	b.put(10, cy - r - 2, c("gold", 1)).put(11, cy - r - 3, c("gold", 1)).put(12, cy - r - 3, c("gold", 2))
	var sx := 13
	var sy := floori(cy - r - 3)
	if f == 1 or tell:
		b.put(sx, sy, WHITE).put(sx + 1, sy - 1, c("gold", 3)).put(sx - 1, sy - 1, c("gold", 3))
		b.put(sx + 1, sy + 1, c("orange", 3)).put(sx, 0 if sy - 2 < 0 else sy - 2, c("gold", 4))
	else:
		b.put(sx, sy, c("gold", 4)).put(sx, sy - 1, c("orange", 3)).put(sx + 1, sy, c("orange", 3))
	var vy := floori(cy) - 1
	b.rect(4, vy, 9, 4, ink()).rect(5, vy - 1, 7, 1, ink())
	var e := WHITE if tell else c("red", 3)
	var e2 := WHITE if tell else c("red", 2)
	b.rect(5, vy + 1, 2, 2, e).rect(10, vy + 1, 2, 2, e).put(5, vy + 1, e2).put(11, vy + 1, e2)
	b.put(5, vy, e2).put(11, vy, e2)
	return b


## Blob, the in-game AI dev (0 happy, 1 thinking, 2 worried, 3 surprised).
static func _blob(f: int) -> KitBuf:
	var b := KitBuf.new(30, 26)
	var m := ramp("mint")
	var sur := f == 3
	var ry := 10.0 if sur else 8.5
	var rx := 10.5 if sur else 11.5
	var cy := 24 - ry
	var top := roundi(cy - ry)
	var k := ink()
	b.line(14, top + 1, 15, top - 2, m[1]).line(15, top + 1, 16, top - 2, m[2])
	b.ell(18.5, top - 2, 2.8, 1.7, m[3]).put(17, top - 3, m[4]).put(18, top - 3, m[4]).put(20, top - 1, m[2])
	b.ball(15, cy, rx, ry, m)
	b.rect(0, 24, 30, 2, KitBuf.CLEAR).rect(15 - rx + 4, 23, rx * 2 - 8, 1, m[1])
	b.rect(8, cy - ry + 3, 3, 1, m[4]).rect(7, cy - ry + 4, 2, 2, m[4]).put(11, cy - ry + 2, m[4])
	var ey := roundi(cy) + (-1 if sur else 0)
	var pink := c("magenta", 3)
	match f:
		0:
			b.rect(10, ey - 1, 2, 3, k).rect(18, ey - 1, 2, 3, k).put(10, ey - 1, WHITE).put(18, ey - 1, WHITE)
			b.put(13, ey + 3, k).put(14, ey + 4, k).put(15, ey + 4, k).put(16, ey + 3, k)
			b.rect(7, ey + 3, 2, 1, pink).rect(21, ey + 3, 2, 1, pink)
		1:
			b.rect(9, ey - 2, 3, 3, WHITE).rect(17, ey - 2, 3, 3, WHITE)
			b.put(11, ey - 2, k).put(19, ey - 2, k).put(11, ey - 1, k).put(19, ey - 1, k)
			b.rect(16, ey - 5, 4, 1, m[0]).rect(9, ey - 4, 3, 1, m[0])
			b.rect(15, ey + 4, 3, 1, k).put(18, ey + 3, k)
			b.rect(25, 7, 2, 2, m[4]).rect(27, 3, 2, 2, m[4]).put(24, 11, m[4])
		2:
			b.rect(10, ey - 1, 2, 3, k).rect(18, ey - 1, 2, 3, k).put(10, ey - 1, WHITE).put(18, ey - 1, WHITE)
			for q: Array in [[8, 3], [9, 3], [10, 4], [11, 4], [21, 3], [20, 3], [19, 4], [18, 4]]:
				b.put(q[0], ey - q[1], m[0])
			for q: Array in [[12, 4], [13, 3], [14, 4], [15, 3], [16, 4], [17, 3]]:
				b.put(q[0], ey + q[1], k)
			b.put(24, ey - 5, c("cyan", 4)).rect(23, ey - 4, 3, 2, c("cyan", 3)).put(24, ey - 2, c("cyan", 2)).put(23, ey - 4, WHITE)
		_:
			b.disc(10.5, ey, 2.4, WHITE).disc(19.5, ey, 2.4, WHITE).rect(10, ey - 1, 2, 2, k).rect(19, ey - 1, 2, 2, k)
			b.rect(14, ey + 4, 2, 3, k).put(13, ey + 5, k).put(16, ey + 5, k)
			b.rect(1, 8, 2, 1, m[4]).rect(2, 5, 1, 1, m[4]).rect(27, 8, 2, 1, m[4]).rect(27, 5, 1, 1, m[4])
	return b


# --- tiles -------------------------------------------------------------------------------

## A 16x16 tile (or the 7x7 `wall_post`). Cached; do not draw into the result.
static func tile(name: String) -> KitBuf:
	var key := "t|" + name
	if not _bufs.has(key):
		ramp("ink")
		_bufs[key] = _draw_tile(name)
	return _bufs[key]


static func _draw_tile(name: String) -> KitBuf:
	if name.begins_with("floor_"):
		return _floor(name.substr(6))
	if name.begins_with("wall_top"):
		return _cap(name.substr(9))
	if name.begins_with("wall_face"):
		return _face(name.substr(10))
	if name == "wall_post":
		return _post()
	if name.begins_with("wall_corner_"):
		var q := name.substr(12)
		var east := q[1] == "e"
		var b := tile("wall_top").copy()
		if q[0] == "n":
			b = tile("wall_top_e" if east else "wall_top_w").copy()
		b.blit(_post(), 0 if east else 9, 0)
		return b
	return KitBuf.new(T, T).rect(0, 0, T, T, Color.MAGENTA)


static func _floor(v: String) -> KitBuf:
	var b := KitBuf.new(T, T)
	var f := ramp("floor")
	b.rect(0, 0, 16, 16, f[2]).rect(15, 0, 1, 16, f[1]).rect(0, 15, 16, 1, f[1]).put(15, 15, f[0])
	b.rect(0, 0, 3, 1, f[3]).put(0, 1, f[3])
	match v:
		"b":
			b.rect(5, 3, 1, 6, f[3]).put(6, 9, f[3]).put(7, 10, f[3]).rect(8, 11, 4, 1, f[3])
			b.rect(4, 2, 3, 2, f[1]).rect(5, 2, 1, 1, c("mint", 1)).rect(12, 10, 2, 3, f[1]).put(12, 11, c("mint", 1))
		"c":
			b.rect(4, 4, 8, 8, f[1]).rect(4, 12, 8, 1, f[3]).rect(12, 5, 1, 7, f[3])
			b.rect(5, 5, 6, 1, f[0]).rect(5, 7, 6, 1, f[0]).rect(5, 9, 6, 1, f[0])
		"d":
			for q: Array in [[3, 5], [4, 6], [5, 6], [6, 7], [6, 8], [7, 9], [9, 9], [8, 9]]:
				b.put(q[0], q[1], f[1])
			b.put(4, 7, f[3]).put(7, 10, f[3]).rect(10, 4, 2, 2, c("magenta", 1)).put(10, 4, c("magenta", 2))
		"e":
			for q: Array in [[2, 3], [12, 3], [2, 12], [12, 12]]:
				b.put(q[0], q[1], f[1]).put(q[0] + 1, q[1], f[1]).put(q[0], q[1] + 1, f[3])
	return b


## A wall cap. The rim lip is 5 px: an ink line on the room side, a 3 px bead, a dark seam on
## the cap side. Light from the top-left: the west lip is the bright one.
static func _cap(side: String) -> KitBuf:
	var b := KitBuf.new(T, T)
	var i := ramp("ink")
	var k := ramp("brick")
	b.rect(0, 0, 16, 16, k[0])
	b.rect(3, 7, 4, 1, i[2]).rect(10, 11, 3, 1, i[1]).rect(11, 3, 2, 1, i[2]).put(5, 13, i[1])
	match side:
		"s":
			b.rect(0, 0, 16, 1, i[0]).rect(0, 1, 16, 1, k[3]).rect(0, 2, 16, 2, k[2]).rect(0, 4, 16, 1, k[1]).rect(15, 1, 1, 3, k[1])
		"e":
			b.rect(0, 0, 1, 16, i[0]).rect(1, 0, 1, 16, k[3]).rect(2, 0, 2, 16, k[2]).rect(4, 0, 1, 16, k[1]).rect(1, 15, 3, 1, k[1])
		"w":
			b.rect(15, 0, 1, 16, i[0]).rect(13, 0, 2, 16, k[3]).rect(12, 0, 1, 16, k[4]).rect(11, 0, 1, 16, k[1]).rect(12, 15, 3, 1, k[2])
	return b


## The 7x7 bevelled post where two lips meet.
static func _post() -> KitBuf:
	var b := KitBuf.new(7, 7)
	var k := ramp("brick")
	b.rect(0, 0, 7, 7, ink()).rect(1, 1, 5, 5, k[3])
	b.rect(1, 1, 4, 1, k[4]).rect(1, 1, 1, 4, k[4])
	b.rect(2, 5, 4, 1, k[2]).rect(5, 2, 1, 4, k[2]).put(5, 5, k[1]).put(3, 3, k[1]).put(2, 2, WHITE)
	return b


static func _face(v: String) -> KitBuf:
	var b := KitBuf.new(T, T)
	var k := ramp("brick")
	b.rect(0, 0, 16, 16, k[2]).rect(0, 0, 16, 1, k[4]).rect(0, 1, 16, 1, k[3])
	for r in 2:
		var y0 := 2 + r * 6
		b.rect(0, y0, 16, 1, k[3]).rect(0, y0 + 4, 16, 1, k[1]).rect(0, y0 + 5, 16, 1, k[0])
		for x in range(3 if r else 7, 16, 8):
			b.rect(x, y0, 1, 5, k[0]).rect(x + 1, y0, 1, 4, k[4])
	b.rect(0, 14, 16, 2, k[1]).rect(0, 15, 16, 1, k[0]).put(11, 4, k[1]).put(1, 10, k[3])
	if v == "b":
		b.rect(5, 5, 6, 5, ink()).rect(6, 6, 4, 3, c("mint", 0)).rect(6, 6, 2, 1, c("mint", 3)).rect(6, 8, 3, 1, c("mint", 2))
	if v == "c":
		b.rect(11, 2, 3, 12, c("gold", 1)).rect(11, 2, 1, 12, c("gold", 3)).rect(10, 6, 5, 2, c("gold", 2))
		b.rect(10, 6, 5, 1, c("gold", 4)).rect(13, 3, 1, 11, c("gold", 0))
	return b


## A door: gold posts, the dark passage, and its state (open: a faint mint chevron; locked:
## bars and a red lock box; boss: the red plate with its gold keyhole). `side` turns it.
static func door(side: String, kind := "open") -> KitBuf:
	var key := "d|%s|%s" % [side, kind]
	if not _bufs.has(key):
		ramp("ink")
		var b := _gate(32 if side == "n" else 16, kind)
		for i in SIDES.find(side):
			b = b.rot90()
		_bufs[key] = b
	return _bufs[key]


static func _gate(th: int, kind: String) -> KitBuf:
	var b := KitBuf.new(32, th)
	var gd := ramp("gold")
	var f := ramp("floor")
	var y := ramp("grey")
	var r := ramp("red")
	var k := ink()
	b.rect(0, 0, 32, th, k)
	var fh := mini(th, 14)
	b.rect(4, th - fh, 24, fh, f[0]).rect(4, th - 7, 24, 7, f[1]).rect(4, th - 3, 24, 3, f[2]).rect(4, th - 3, 24, 1, f[3])
	if kind == "open":
		for q: Array in [[15, 9], [16, 9], [14, 8], [17, 8], [13, 7], [18, 7], [15, 6], [16, 6], [14, 5], [17, 5]]:
			b.put(q[0], th - q[1] - 2, c("mint", 3 if q[1] > 6 else 1))
	var gh := mini(th - 1, 20)
	var gy := th - gh
	if kind == "locked":
		for x in range(5, 28, 4):
			b.rect(x, gy, 3, gh, y[2]).rect(x, gy, 1, gh, y[4]).rect(x + 2, gy, 1, gh, y[1])
		b.rect(4, th - 11, 24, 4, y[1]).rect(4, th - 11, 24, 1, y[3]).rect(4, th - 8, 24, 1, y[0])
		b.rect(12, th - 14, 8, 10, k).rect(13, th - 13, 6, 8, r[2]).rect(13, th - 13, 6, 1, r[4]).rect(13, th - 6, 6, 1, r[1])
		b.rect(14, th - 10, 4, 1, k).rect(14, th - 8, 2, 1, WHITE).put(17, th - 8, gd[3])
	if kind == "boss":
		b.rect(4, gy, 24, gh, r[1]).rect(4, gy, 24, 1, r[3]).rect(4, gy + 1, 1, gh - 1, r[2]).rect(27, gy, 1, gh, r[0]).rect(15, gy, 2, gh, r[0])
		# M71c.1: the gold threshold sits on the floor line, level with the jambs' feet.
		b.rect(4, th - 4, 24, 4, gd[2]).rect(4, th - 4, 24, 1, gd[4]).rect(4, th - 1, 24, 1, gd[0])
		for q: Array in [[6, gy + 2], [24, gy + 2], [6, th - 8], [24, th - 8]]:
			b.rect(q[0], q[1], 2, 2, gd[3]).put(q[0], q[1], gd[4])
		b.disc(16, th - 10, 4.6, k).disc(16, th - 10, 3.6, gd[3]).rect(13, th - 13, 3, 1, gd[4]).disc(16, th - 10.6, 1.5, k).rect(15, th - 10, 2, 3, k)
		for x in range(5, 27, 4):
			b.rect(x, maxi(0, gy - 2), 2, 2, c("bone", 3)).put(x, maxi(0, gy - 3), WHITE)
	for sx: int in [0, 28]:
		b.rect(sx, 0, 4, th, gd[1]).rect(sx, 0, 1, th, gd[3]).rect(sx + 3, 0, 1, th, gd[0])
		b.rect(sx, th - 4, 4, 4, gd[2]).rect(sx, th - 4, 4, 1, gd[4]).rect(sx, th - 1, 4, 1, gd[0])
		b.rect(sx + 1, th - 9, 2, 2, c("mint", 3) if kind == "open" else r[3]).put(sx + 1, th - 9, WHITE)
	return b


## An interior wall block (free-standing cover), tw x th tiles: a plated top and a slab-brick
## face one tile tall, light from the top-left. (c0, r0) is its tile spot: the vent, the LED and
## the chevrons land on hashed plates.
static func block(tw: int, thh: int, c0: int, r0: int) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var th := h - T
	var b := KitBuf.new(w, h)
	var k := ramp("brick")
	var i0 := ink()
	b.rect(0, 0, w, th, i0).rect(1, 1, w - 2, th - 1, k[1])
	b.rect(1, 1, w - 2, 1, k[3]).rect(1, 1, 1, th - 1, k[3]).put(1, 1, k[4])
	b.rect(2, 2, w - 4, 1, k[2]).rect(2, 2, 1, th - 3, k[2])
	b.rect(w - 3, 2, 2, th - 2, k[0]).rect(2, th - 2, w - 3, 2, k[0]).put(w - 2, 1, k[2]).put(w - 3, 2, k[1])
	b.rect(4, 4, w - 9, 1, k[0]).rect(4, 4, 1, th - 8, k[0])
	for i in range(1, tw):
		b.rect(i * 16, 5, 1, th - 7, k[0])
	for j in range(1, thh - 1):
		b.rect(5, j * 16, w - 8, 1, k[0])
	var np := tw * (thh - 1)
	var pv := hash3(c0, r0, 21) % np
	var pl := (pv + 1 + hash3(c0, r0, 22) % (np - 1)) % np if np > 1 else -1
	var used := {pv: true, pl: true}
	var x := (pv % tw) * 16
	var y := (pv / tw) * 16
	for i in 3:
		b.rect(x + 5, y + 6 + i * 2, 7, 1, i0).rect(x + 5, y + 7 + i * 2, 7, 1, k[0])
	if pl >= 0:
		x = (pl % tw) * 16
		y = (pl / tw) * 16
		var led := ramp("gold") if hash3(c0, r0, 23) % 3 == 0 else ramp("mint")
		b.rect(x + 7, y + 7, 4, 4, i0).rect(x + 8, y + 8, 2, 2, led[2]).put(x + 8, y + 8, led[4])
	if np >= 6:
		var pc := (pv + 3) % np if (pv + 2) % np == pl else (pv + 2) % np
		x = (pc % tw) * 16
		y = (pc / tw) * 16
		for i in 9:
			for j in 3:
				b.put(x + 4 + i, y + 7 + j, c("gold", 1) if ((i + j) >> 1) % 2 else i0)
		used[pc] = true
	var rivets: Array = [[6, 6, 0], [w - 8, 6, tw - 1], [6, th - 7, np - tw], [w - 8, th - 7, np - 1]] if th > 16 \
			else [[6, 8, 0], [w - 8, 8, tw - 1]]
	for q: Array in rivets:
		if used.has(q[2]):
			continue
		b.put(q[0], q[1], k[3]).put(q[0] + 1, q[1] + 1, k[0])
	# The face: lit lip, two courses of long slabs, dark base line.
	y = th
	b.rect(0, y, w, 16, i0).rect(1, y, w - 2, 1, k[4]).rect(1, y + 1, w - 2, 1, k[3])
	for r in 2:
		var y0 := y + 2 + r * 6
		b.rect(1, y0, w - 2, 5, k[2]).rect(1, y0, w - 2, 1, k[3]).rect(1, y0 + 4, w - 2, 1, k[1]).rect(1, y0 + 5, w - 2, 1, k[0])
		for sx in range(16 if r else 8, w - 6, 16):
			b.rect(sx, y0, 1, 5, k[0]).put(sx + 1, y0, k[4])
	b.rect(1, y + 14, w - 2, 1, k[0]).rect(1, y + 2, 1, 12, k[3]).rect(w - 2, y + 1, 1, 13, k[1]).put(1, y, WHITE)
	return b


# --- the room builder ------------------------------------------------------------------

## Where the doors sit: the north and south doors start at column door_col (2 tiles wide),
## the west and east doors at row door_row (2 tiles tall).
static func door_col(cols: int) -> int:
	return cols / 2 - 1


static func door_row(rows: int) -> int:
	return (rows + 1) / 2 - 1


## A door tile's top-left in room art px.
static func door_pos(side: String, cols: int, rows: int) -> Vector2i:
	match side:
		"n":
			return Vector2i(door_col(cols) * T, 0)
		"s":
			return Vector2i(door_col(cols) * T, (rows - 1) * T)
		"w":
			return Vector2i(0, door_row(rows) * T)
	return Vector2i((cols - 1) * T, door_row(rows) * T)


## The point on the floor in front of a door and the unit step into the room (art px).
static func door_front(side: String, cols: int, rows: int) -> Array:
	var mc := door_col(cols)
	var mr := door_row(rows)
	match side:
		"n":
			return [Vector2i(mc * T + 16, 32), Vector2i(0, 1)]
		"s":
			return [Vector2i(mc * T + 16, (rows - 1) * T), Vector2i(0, -1)]
		"w":
			return [Vector2i(T, mr * T + 16), Vector2i(1, 0)]
	return [Vector2i((cols - 1) * T, mr * T + 16), Vector2i(-1, 0)]


static func _floor_name(cl: int, r: int, salt: int) -> String:
	var h := hash3(cl + salt * 131, r, 5) % 48
	return "floor_b" if h < 2 else ("floor_c" if h == 2 else ("floor_d" if h == 3 else ("floor_e" if h < 9 else "floor_a")))


static func _face_name(cl: int, r: int, salt: int) -> String:
	var h := hash3(cl + salt * 131, r, 9) % 9
	return "wall_face_b" if h == 0 else ("wall_face_c" if h == 1 else "wall_face")


## A whole room, cols x rows tiles: row 0 the north cap, row 1 the north brick face, the last
## row and the first and last columns the caps with their lip, a post in each inner corner.
## `doors` lists the sides that have one (their jambs and collars; the door tile itself is
## door()), `blocks` is [[col, row, w, h]] in tiles (h >= 2: cap rows and one face row).
## `salt` varies the floor and face tiles per room (0 is the mockup's own room).
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var k := ramp("brick")
	var i0 := ink()
	for r in range(2, rows - 1):
		for cl in range(1, cols - 1):
			b.blit(tile(_floor_name(cl, r, salt)), cl * T, r * T)
	var x1 := (cols - 1) * T
	var y1 := (rows - 1) * T
	for cl in cols:
		b.blit(tile("wall_top"), cl * T, 0)
	for cl in range(1, cols - 1):
		b.blit(tile(_face_name(cl, 1, salt)), cl * T, T)
		b.blit(tile("wall_top_s"), cl * T, y1)
	for r in range(2, rows - 1):
		b.blit(tile("wall_top_w"), 0, r * T)
		b.blit(tile("wall_top_e"), x1, r * T)
	b.blit(tile("wall_corner_nw"), 0, T).blit(tile("wall_corner_ne"), x1, T)
	b.blit(tile("wall_corner_sw"), 0, y1).blit(tile("wall_corner_se"), x1, y1)
	# Contact shadows, one flat tone: 4 px cast by the north and west walls, a 1 px contact
	# line under the east and south lips.
	b.tint(T, 2 * T, (cols - 2) * T, 4, SHADE).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, SHADE)
	for i in 4:
		b.tint(T + i, T + 2 + i, 1, T - 2 - i, SHADE)
	b.tint(x1 - 1, 2 * T + 4, 1, (rows - 3) * T - 5, SHADE).tint(T + 4, y1 - 1, (cols - 2) * T - 4, 1, SHADE)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		var bw: int = q[2] * T
		var bh: int = q[3] * T
		for i in 4:
			b.tint(bx + bw + i, by + i + 1, 1, bh - i - 1, SHADE).tint(bx + i + 1, by + bh + i, bw + 3 - i, 1, SHADE)
		b.blit(block(q[2], q[3], q[0], q[1]), bx, by)
	var mc := door_col(cols)
	var mr := door_row(rows)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, i0).rect(mc * T + 32, T, 1, T, i0)
	if "s" in doors:
		_collar_h(b, mc * T - 4, y1, k)
		_collar_h(b, mc * T + 32, y1, k)
	if "w" in doors:
		_collar_v(b, 10, mr * T - 4, k)
		_collar_v(b, 10, mr * T + 32, k)
	if "e" in doors:
		_collar_v(b, x1, mr * T - 4, k)
		_collar_v(b, x1, mr * T + 32, k)
	return b


static func _collar_v(b: KitBuf, lx: int, cy: int, k: Array) -> void:
	b.rect(lx, cy, 6, 4, ink()).rect(lx + 1, cy + 1, 4, 1, k[4]).rect(lx + 1, cy + 2, 4, 1, k[2]).rect(lx + 4, cy + 2, 1, 1, k[1])


static func _collar_h(b: KitBuf, cx: int, ly: int, k: Array) -> void:
	b.rect(cx, ly, 4, 6, ink()).rect(cx + 1, ly + 1, 1, 4, k[4]).rect(cx + 2, ly + 1, 1, 4, k[2]).rect(cx + 2, ly + 4, 1, 1, k[1])


# --- text ----------------------------------------------------------------------------------

const F5 := "0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649552250 0005030000 001C224100 0041221C00 14083E0814 08083E0808 0050300000 0808080808 0060600000 2010080402 " \
	+ "3E5149453E 00427F4000 4261514946 2141454B31 1814127F10 2745454539 3C4A494930 0171090503 3649494936 064949291E 0036360000 0056360000 0814224100 1414141414 0041221408 0201510906 " \
	+ "324979413E 7E1111117E 7F49494936 3E41414122 7F4141221C 7F49494941 7F09090901 3E4149497A 7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F020C027F 7F0408107F 3E4141413E " \
	+ "7F09090906 3E4151215E 7F09192946 4649494931 01017F0101 3F4040403F 1F2040201F 3F4038403F 6314081463 0708700807 6151494543 007F414100 0204081020 0041417F00 0402010204 4040404040 " \
	+ "0001020400 2054545478 7F48444438 3844444420 384444487F 3854545418 087E090102 0C5252523E 7F08040478 00447D4000 2040443D00 7F10284400 00417F4000 7C04180478 7C08040478 3844444438 " \
	+ "7C14141408 081414187C 7C08040408 4854545420 043F444020 3C4040207C 1C2040201C 3C4030403C 4428102844 0C5050503C 4464544C44 0008364100 00007F0000 0041360800"
const DESC := {
	"g": ["", "", ".####", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
	"p": ["", "", "####.", "#...#", "#...#", "#...#", "####.", "#....", "#...."],
	"q": ["", "", ".####", "#...#", "#...#", "#...#", ".####", "....#", "....#"],
	"y": ["", "", "#...#", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
	"j": ["...#", "", "..##", "...#", "...#", "...#", "...#", "#..#", ".##."],
}
const BIG := {
	"A": "..###../.#####./##...##/##...##/#######/#######/##...##/##...##/##...##",
	"B": "######./#######/##...##/##...##/######./##...##/##...##/#######/######.",
	"C": ".#####./#######/##...##/##...../##...../##...../##...##/#######/.#####.",
	"D": "#####../######./##..###/##...##/##...##/##...##/##..###/######./#####..",
	"E": "#######/#######/##...../##...../#####../##...../##...../#######/#######",
	"F": "#######/#######/##...../##...../#####../#####../##...../##...../##.....",
	"G": ".#####./#######/##...##/##...../##.####/##..###/##...##/#######/.#####.",
	"H": "##...##/##...##/##...##/#######/#######/##...##/##...##/##...##/##...##",
	"I": "#####/#####/.###./.###./.###./.###./.###./#####/#####",
	"J": "....###/....###/.....##/.....##/.....##/.....##/##...##/#######/.#####.",
	"K": "##...##/##..###/##.###./#####../####.../#####../##.###./##..###/##...##",
	"L": "##...../##...../##...../##...../##...../##...../##...../#######/#######",
	"M": "##...##/###.###/#######/#######/##.#.##/##...##/##...##/##...##/##...##",
	"N": "##...##/###..##/####.##/#######/##.####/##..###/##...##/##...##/##...##",
	"O": ".#####./#######/##...##/##...##/##...##/##...##/##...##/#######/.#####.",
	"P": "######./#######/##...##/##...##/#######/######./##...../##...../##.....",
	"Q": ".#####./#######/##...##/##...##/##...##/##.#.##/##..##./######./.###.##",
	"R": "######./#######/##...##/##...##/######./#####../##.###./##..###/##...##",
	"S": ".#####./#######/##...##/###..../.#####./....###/##...##/#######/.#####.",
	"T": "#######/#######/..###../..###../..###../..###../..###../..###../..###..",
	"U": "##...##/##...##/##...##/##...##/##...##/##...##/##...##/#######/.#####.",
	"V": "##...##/##...##/##...##/##...##/##...##/###.###/.#####./..###../...#...",
	"W": "##...##/##...##/##...##/##...##/##.#.##/#######/#######/###.###/##...##",
	"X": "##...##/##...##/###.###/.#####./..###../.#####./###.###/##...##/##...##",
	"Y": "##...##/##...##/###.###/.#####./..###../..###../..###../..###../..###..",
	"Z": "#######/#######/....###/...###./..###../.###.../###..../#######/#######",
	"0": ".#####./#######/##..###/##.####/##.#.##/####.##/###..##/#######/.#####.",
	"1": "..###../.####../#####../..###../..###../..###../..###../#######/#######",
	"2": ".#####./#######/##...##/....###/..####./.####../###..../#######/#######",
	"3": "######./#######/.....##/.....##/..####./.....##/.....##/#######/######.",
	"4": "...####/..#####/.###.##/###..##/##...##/#######/#######/.....##/.....##",
	"5": "#######/#######/##...../######./#######/.....##/##...##/#######/.#####.",
	"6": ".#####./#######/##...../######./#######/##...##/##...##/#######/.#####.",
	"7": "#######/#######/.....##/....###/...###./..###../..##.../..##.../..##...",
	"8": ".#####./#######/##...##/##...##/.#####./##...##/##...##/#######/.#####.",
	"9": ".#####./#######/##...##/##...##/#######/.######/.....##/#######/.#####.",
	".": "../../../../../../../##/##", "!": "##/##/##/##/##/##/../##/##", ":": "../../##/##/../../##/##/..",
	"-": "...../...../...../...../#####/#####/...../...../.....",
	"+": "....../..##../..##../######/######/..##../..##../....../......",
	"?": ".#####./#######/##...##/....###/...###./..###../......./..###../..###..",
	"/": ".....##/....###/....##./...###./..###../.###.../.##..../###..../##.....",
	"'": "##/##/.#/#./../../../../..", " ": ".../.../.../.../.../.../.../.../...",
}
const LCD := {"0": "####.##.##.####", "1": "..#..#..#..#..#", "2": "###..#####..###", "3": "###..####..####",
	"4": "#.##.####..#..#", "5": "####..###..####", "6": "####..####.####", "7": "###..#..#..#..#",
	"8": "####.#####.####", "9": "####.####..####", "-": "......###......", " ": "..............."}
const SEG := {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc",
	"7": "abc", "8": "abcdefg", "9": "abcdfg"}


static func _small_glyphs() -> Dictionary:
	if not _small.is_empty():
		return _small
	var list := F5.split(" ")
	for i in list.size():
		var cols: Array[int] = []
		for cl in 5:
			cols.append(list[i].substr(cl * 2, 2).hex_to_int())
		var ch := String.chr(32 + i)
		if ch >= "0" and ch <= "9":
			_small[ch] = cols   # digits stay 5 wide
			continue
		while not cols.is_empty() and cols[0] == 0:
			cols.pop_front()
		while not cols.is_empty() and cols[-1] == 0:
			cols.pop_back()
		if cols.is_empty():
			cols = [0, 0, 0]
		_small[ch] = cols
	for key: String in DESC:
		var rows: Array = DESC[key]
		var w := 0
		for r: String in rows:
			w = maxi(w, r.length())
		var cols: Array[int] = []
		for cl in w:
			var v := 0
			for r in rows.size():
				if cl < String(rows[r]).length() and String(rows[r])[cl] == "#":
					v |= 1 << r
			cols.append(v)
		_small[key] = cols
	return _small


static func _big_glyph(ch: String) -> PackedStringArray:
	var src: String = BIG.get(ch, BIG.get(ch.to_upper(), BIG["?"]))
	return src.split("/")


## One line's width in art px. big: the 7x9 display caps; else the 5x7 proportional font.
static func text_width(s: String, big := false) -> int:
	var w := 0
	var glyphs := _small_glyphs()
	for line in s.split("\n"):
		var lw := 0
		for i in line.length():
			lw += (_big_glyph(line[i])[0].length() if big else (glyphs.get(line[i], glyphs["?"]) as Array).size()) + 1
		w = maxi(w, lw - 1)
	return maxi(0, w)


## Text stamped into a buffer at (x, y). The small font is 9 rows tall with its descenders;
## the big one takes `hi` for its upper half. `shadow` is drawn one pixel down-right.
static func text(b: KitBuf, s: String, x: int, y: int, col: Color, big := false, hi: Variant = null,
		shadow: Variant = null) -> int:
	var lines := s.split("\n")
	var lh := 11 if big else 10
	for li in lines.size():
		if shadow != null:
			_stamp(b, lines[li], x + 1, y + li * lh + 1, big, shadow, shadow)
		_stamp(b, lines[li], x, y + li * lh, big, hi if hi != null else col, col)
	return text_width(s, big)


static func _stamp(b: KitBuf, s: String, x: int, y: int, big: bool, c1: Color, c2: Color) -> void:
	var glyphs := _small_glyphs()
	for i in s.length():
		var ch := s[i]
		if big:
			var g := _big_glyph(ch)
			for r in g.size():
				for cl in g[r].length():
					if g[r][cl] == "#":
						b.put(x + cl, y + r, c1 if r < 4 else c2)
			x += g[0].length() + 1
		else:
			var cols: Array = glyphs.get(ch, glyphs["?"])
			for cl in cols.size():
				for r in 9:
					if int(cols[cl]) & (1 << r):
						b.put(x + cl, y + r, c2)
			x += cols.size() + 1


## A line of text as its own buffer (the game draws it as a texture).
static func text_buf(s: String, col: Color, big := false, hi: Variant = null, shadow: Variant = null) -> KitBuf:
	var lines := s.split("\n")
	var b := KitBuf.new(text_width(s, big) + 2, lines.size() * (11 if big else 10) + 1)
	text(b, s, 0, 0, col, big, hi, shadow)
	return b


## The 3x5 LCD digits. Returns the width drawn.
static func digits(b: KitBuf, s: String, x: int, y: int, col: Color) -> int:
	for i in s.length():
		var g: String = LCD.get(s[i], LCD[" "])
		for p in 15:
			if g[p] == "#":
				b.put(x + i * 4 + p % 3, y + p / 3, col)
	return s.length() * 4 - 1


## A seven-segment digit, w x h with strokes th thick (the board's silk numbers).
static func seg(b: KitBuf, x: int, y: int, ch: String, col: Color, w: int, h: int, th: int) -> void:
	var hh := (h - th) >> 1
	var on: String = SEG.get(ch, "")
	var m := {"a": [x + 1, y, w - 2, th], "g": [x + 1, y + hh, w - 2, th], "d": [x + 1, y + h - th, w - 2, th],
		"f": [x, y + 1, th, hh], "b": [x + w - th, y + 1, th, hh], "e": [x, y + hh + 1, th, hh],
		"c": [x + w - th, y + hh + 1, th, hh]}
	for key: String in m:
		if on.contains(key):
			var q: Array = m[key]
			b.rect(q[0], q[1], q[2], q[3], col)


# --- panels ----------------------------------------------------------------------------------

## A 9-slice machine plate: "paper" (the bubble), "plum" (a riveted plate) or "dark" (an inset).
static func panel(b: KitBuf, x: int, y: int, w: int, h: int, style := "paper") -> void:
	var out := ink()
	var hi := c("bone", 4)
	var base := c("bone", 3)
	var lo := c("bone", 2)
	if style == "plum":
		hi = c("ink", 4)
		base = c("ink", 2)
		lo = c("ink", 1)
	elif style == "dark":
		out = c("ink", 3)
		hi = c("ink", 0)
		base = c("ink", 0)
		lo = c("ink", 1)
	b.rect(x + 1, y, w - 2, h, out).rect(x, y + 1, w, h - 2, out)
	var ix := x + 1
	var iy := y + 1
	var iw := w - 2
	var ih := h - 2
	b.rect(ix, iy, iw, ih, base).rect(ix, iy, iw, 1, hi).rect(ix, iy, 1, ih, hi)
	b.rect(ix, iy + ih - 1, iw, 1, lo).rect(ix + iw - 1, iy, 1, ih, lo)
	if style != "dark" and ih > 6:
		b.rect(ix + 1, iy + ih - 2, iw - 2, 1, lo)
	if style == "plum" and w >= 16 and h >= 14:
		for q: Array in [[ix + 2, iy + 2], [ix + iw - 4, iy + 2], [ix + 2, iy + ih - 5], [ix + iw - 4, iy + ih - 5]]:
			b.rect(q[0], q[1], 2, 2, ink()).put(q[0], q[1], c("gold", 4)).put(q[0] + 1, q[1] + 1, c("gold", 2))
