class_name GamePointer
extends Node
## M135.1 (owner 2026-12-15: "there is no game pointer currently: take the mockup and use A"): the
## game's own mouse pointer, mockup v45 set A "bone and gold", drawn in code from the art ramps
## (KitArt) with the ink outline round every glyph:
## POINT the cream arrow (menus, the title, the hub, panels, the left HUD); TAKE the same arrow in gold
## over something clickable (a title / pause menu button, a hub icon, a chip that can move, the
## passives bar); GRAB the shut claw (a chip in the hand, the armory's or the Shop's drag, the CURSOR
## module's drag, a press on a movable chip); AIM four gold ticks round a white dot in the room (a
## shot kicks the ticks out 2 then 1 art px; steady under reduce_flashing); ON TARGET red, tighter
## ticks over an enemy; RELOAD a gold ring that fills with the reload (grey for the rest); NO a red
## no-sign over a chip that cannot move now (a fight is on).
## M136: with the CLOCK module on the card the AIM ticks turn violet while the beat's window is open
## (AIM's arg + BEAT; not under reduce_flashing, not in a STRATEGY MODE turn fight).
## It is the hardware (OS) cursor, set with Input.set_custom_mouse_cursor from an Image scaled by the
## run's whole art scale `CardGame.k` (2 at 1280x720, 3 at 1080p): the game draws its own integer
## scaled frame (content scale off), so the pointer's pixels match the art's exactly, and a hardware
## cursor has no frame of lag (the aim) and sits over every layer with no z-order to keep.
## Looks only: it reads the run and sets the cursor; it changes nothing, draws no RNG.

const POINT := &"point"
const TAKE := &"take"
const GRAB := &"grab"
const AIM := &"aim"
const ON_TARGET := &"on_target"
const RELOAD := &"reload"
const NO := &"no"
const STATES: Array[StringName] = [POINT, TAKE, GRAB, AIM, ON_TARGET, RELOAD, NO]

## The mockup's glyphs (rows of fill letters; "." is clear). w white, c / s the bone ramp's 4 / 2,
## g / G / o the gold ramp's 4 / 2 / 1, r red 3, e grey 1. The ink outline is added round them.
const ARROW: Array[String] = ["w", "ww", "wcw", "wccw", "wcccw", "wccccw", "wcccccw", "wccccccw", "wcccccsss",
	"wccsws", "wcs.wcs", "ws..wcs", ".....wcs", ".....sss"]
const CLAW_SHUT: Array[String] = ["..c..w..c..", "..cc.c.cc..", "...ccccc...", "...cGGGc...", "....ooo....", "....ooo...."]
const NO_SIGN: Array[String] = ["..rrrrr..", ".rr...rr.", "rr....rrr", "r....rr.r", "r...rr..r", "r..rr...r", "rrr....rr",
	".rr...rr.", "..rrrrr.."]
const RING_STEPS := 16        ## the reload ring's fill is drawn in this many steps
const KICK_S := 0.1           ## real seconds a shot's kick lasts (2 px the first half, then 1)
const TARGET_R := 8.0         ## art px: the aim within this of an enemy's middle is ON TARGET
const BEAT := 10              ## M136: AIM's arg plus this: the CLOCK's beat is on (violet ticks)

var game: CardGame
var state := POINT            ## the state shown now
var arg := 0                  ## AIM: the kick (0-2); RELOAD: the ring's filled steps (0-RING_STEPS)
var scale_k := 0              ## the art scale the cursor was drawn at (0: none yet)
var hotspot := Vector2i.ZERO  ## the shown cursor's hotspot, screen px
var applied := 0              ## cursors set (tests)
var intro_hidden := false          ## M139: hidden while the hub's intro plays
var _key := ""
var _cache := {}
var _shot_at := -100.0
var _shots := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Mobile Port Phase 1: on a phone there is no pointer (TouchControls draws the aim's reticle in the
## room); the desktop preview (`-- --mobile`) keeps the OS arrow, the stand-in finger.
var touch_off := false


func _process(_delta: float) -> void:
	if game == null or not is_instance_valid(game):
		return
	if Mobile.is_mobile():
		if not touch_off:
			touch_off = true
			_key = ""
			Input.set_custom_mouse_cursor(null)
			if Mobile.native():
				Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		return
	var n := RunState.count(&"player_projectile")
	if n > _shots:
		_shot_at = RunState.real_time()
	_shots = n
	var want := want_at(game.mouse_ui(), Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	show_state(want[0], int(want[1]), game.k)
	# M139: the hub's intro draws SYSOP's own pointer; the player's comes back when it ends.
	# M141: a pad's selector lights the buttons itself: the pointer hides while the pad is played.
	var hide := (is_instance_valid(game.hub) and game.hub.intro_on()) or (is_instance_valid(game.pad) and game.pad.hides_pointer())
	if hide != intro_hidden:
		intro_hidden = hide
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if hide else Input.MOUSE_MODE_VISIBLE


## Sets the cursor to state `st` (its `a`) at art scale `k`, if it changed.
func show_state(st: StringName, a: int, k: int) -> void:
	var key := "%s:%d:%d" % [st, a, k]
	if key == _key:
		return
	_key = key
	if k != scale_k:
		_cache = {}
	state = st
	arg = a
	scale_k = k
	var g := glyph_of(st, a)
	hotspot = hot_of(g, st, k)
	Input.set_custom_mouse_cursor(texture(st, a, k), Input.CURSOR_ARROW, hotspot)
	applied += 1


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)   # the OS arrow again, once no run is there to keep it
	if intro_hidden:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The state the pointer wants at art px `ui` of the frame (INF: never seen), `down` the left button.
## Returns [state, arg].
func want_at(ui: Vector2, down: bool) -> Array:
	var g := game
	if g == null or g.card == null:
		return [POINT, 0]
	# Something in the hand.
	if g.dragging_module() or (g.terminal != null and g.terminal.drag_active()) or _shop_drag() or _cursor_holds():
		return [GRAB, 0]
	# A menu, a panel, the title, the hub: the arrow (gold over what a click takes).
	if menu_up():
		return [TAKE if menu_take(ui) else POINT, 0]
	if ui == Vector2.INF:
		return [POINT, 0]
	# The left HUD (the tower) and the passives bar.
	if g.hud_at(ui):
		if g.bar_hit(ui):
			return [TAKE, 0]   # M117.4: a click opens the LINKS chart (Polish 2026-12-16: on its button)
		var bay := g.tower.bay_at(ui) if is_instance_valid(g.tower) else -1
		if bay >= 0 and g.card.at(bay) != null:
			if not g.can_swap_units():
				return [NO, 0]   # M138.1: CURSOR 1.0+ moves chips in a fight too
			return [GRAB if down else TAKE, 0]
		return [POINT, 0]
	if g.strategy != null and g.strategy.holding():
		return [POINT, 0]   # STRATEGY MODE: your turn's clicks pick
	# The room: the aim.
	var w: Weapon = g.loadout().current() if is_instance_valid(g.player) and g.loadout() != null else null
	if w != null and not g.endless and w.reloading():
		return [RELOAD, clampi(roundi(maxf(0.0, w.reload_frac()) * RING_STEPS), 0, RING_STEPS)]
	if foe_at((ui - Vector2(g.room_at)) * CardGame.WORLD_PX):
		return [ON_TARGET, 0]
	return [AIM, kick() + (BEAT if beat() else 0)]


## M136: the CLOCK module is on the card and its beat's window is open now (never under reduce_flashing
## nor in a turn fight).
func beat() -> bool:
	var c := game.card.module("clock") if game != null and game.card != null else null
	if c == null or SaveGame.reduce_flashing() or game.turn_fight():
		return false
	if game.quantize != null and game.quantize.snapped:
		return game.quantize.in_window()   # M138: QUANTIZE's own window (the step's)
	return bool(c.call(&"on_beat"))


## The shot's kick now: 2 art px, then 1, then none (always none under reduce_flashing).
func kick() -> int:
	if SaveGame.reduce_flashing():
		return 0
	var age := RunState.real_time() - _shot_at
	if age < 0.0 or age >= KICK_S:
		return 0
	return 2 if age < KICK_S * 0.5 else 1


## An enemy (not an ally, not dying) has its middle within TARGET_R art px of world point `at`.
func foe_at(at: Vector2) -> bool:
	var r := TARGET_R * CardGame.WORLD_PX
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or foe.is_queued_for_deletion() or foe.has_meta(&"card_ally") or not EnemyCommon.targetable(foe):
			continue
		if foe.global_position.distance_to(at) <= r:
			return true
	return false


## A menu, a panel or a screen is over the run (the run waits, or it ended).
func menu_up() -> bool:
	var g := game
	if not is_inside_tree() or g == null or not is_instance_valid(g):
		return true   # M153.1: the pointer left the tree (a scene change) while the pad cursor still asked
	# M141 (owner 2026-12-15: "during quantize with controller, aim cursor is removed"): QUANTIZE holds
	# the tree between beats; that alone is play (the aim reticle, the pad's right stick), not a menu.
	var held := get_tree().paused and not RunState.paused_only_for(CardQuantize.PAUSE)
	if held or g.ended != &"" or g.panels.mode != &"" or is_instance_valid(g.route):
		return true
	for n: Variant in [g.title, g.hub, g.menu, g.pick, g.setmenu, g.links_chart, g.patch_board, g.workshop, g.settings,
			g.controls, g.feedback, g.whats_new]:
		if is_instance_valid(n):
			return true
	return g.legend_show != null and g.legend_show.on


## Over a menu: a button or an icon a click takes is under `ui`. The overlays the run's input sees
## first (CardGame._unhandled_input) hide the ones under them.
func menu_take(ui: Vector2) -> bool:
	var g := game
	if ui == Vector2.INF:
		return false
	for n: Variant in [g.links_chart, g.patch_board, g.workshop, g.settings, g.controls, g.feedback, g.whats_new, g.pick]:
		if is_instance_valid(n):
			return false
	if is_instance_valid(g.setmenu):
		return g.setmenu.button_under(ui - g.setmenu.position) >= 0   # M141
	if g.ended != &"" and is_instance_valid(g.end_card):
		return g.end_card.button_at(ui - g.end_card.position) >= 0   # M144: the report window's buttons
	if is_instance_valid(g.hub):
		return g.hub.take_at(ui - g.hub.position)   # M139: a folder or a file
	if is_instance_valid(g.title):
		return not g.title.zoomed and g.title.button_under(ui - g.title.position) >= 0
	if is_instance_valid(g.menu):
		return g.menu.button_under(ui - g.menu.position) >= 0
	return false


func _cursor_holds() -> bool:
	var c := game.card.module("cursor")
	return c != null and String(c.get(&"grab_kind")) != ""


func _shop_drag() -> bool:
	var shop := game.card.module("shop")
	return shop != null and not (shop.get(&"dragging") as Dictionary).is_empty()


# --- the art (static: tests and the capture tool draw it too) ------------------------------------

## A fill letter's colour.
static func colour(ch: String) -> Color:
	match ch:
		"w":
			return Color.WHITE
		"c":
			return KitArt.c("bone", 4)
		"s":
			return KitArt.c("bone", 2)
		"g":
			return KitArt.c("gold", 4)
		"G":
			return KitArt.c("gold", 2)
		"o":
			return KitArt.c("gold", 1)
		"r":
			return KitArt.c("red", 3)
		"e":
			return KitArt.c("grey", 1)
		"v":
			return KitArt.c("violet", 4)
	return KitArt.ink()


static func _fill(rows: Array, x: int, y: int) -> String:
	if y < 0 or y >= rows.size() or x < 0 or x >= (rows[y] as String).length():
		return ""
	var ch := (rows[y] as String)[x]
	return "" if ch == "." else ch


## A glyph: `rows` filled, the ink outline round them (8 neighbours), 1 art px per pixel. `hot` the
## fill's pointing pixel. Returns {img, hot} (hot moved by the outline).
static func glyph(rows: Array, hot: Vector2i) -> Dictionary:
	var h := rows.size()
	var w := 0
	for r: String in rows:
		w = maxi(w, r.length())
	var img := Image.create_empty(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	var ink := KitArt.ink()
	for y in range(-1, h + 1):
		for x in range(-1, w + 1):
			var ch := _fill(rows, x, y)
			if ch != "":
				img.set_pixel(x + 1, y + 1, colour(ch))
				continue
			var near := false
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if _fill(rows, x + dx, y + dy) != "":
						near = true
			if near:
				img.set_pixel(x + 1, y + 1, ink)
	return {"img": img, "hot": hot + Vector2i(1, 1)}


## `rows` with the letters of `map` swapped.
static func tint(rows: Array, map: Dictionary) -> Array:
	var out: Array = []
	for r: String in rows:
		var s := ""
		for ch in r:
			s += String(map.get(ch, ch))
		out.append(s)
	return out


## Four ticks of `length` px round a centre dot, `gap` px clear of it (the mockup's ticks()).
static func ticks(col: String, gap: int, length: int, dot: String) -> Dictionary:
	var n := (gap + length) * 2 + 1
	var c := gap + length
	var m := _blank(n)
	for i in length:
		for d: int in [-1, 1]:
			var o: int = c + d * (gap + i)
			_put(m, o, c, col)
			_put(m, c, o, col)
	if dot != "":
		_put(m, c, c, dot)
	return {"rows": _rows(m), "hot": Vector2i(c, c)}


## A ring of radius `r`, `fill` (0-1, clockwise from the top) of it in `col`, the rest `col2`
## (the mockup's ringG()).
static func ring(col: String, r: int, dot: String, fill: float, col2: String) -> Dictionary:
	var n := r * 2 + 1
	var m := _blank(n)
	for y in n:
		for x in n:
			var d := Vector2(x - r, y - r).length()
			if absf(d - r + 0.3) < 0.55:
				var a := fposmod(atan2(float(x - r), float(r - y)), TAU) / TAU
				_put(m, x, y, col if a <= fill else col2)
	if dot != "":
		_put(m, r, r, dot)
	return {"rows": _rows(m), "hot": Vector2i(r, r)}


static func _blank(n: int) -> Array:
	var m: Array = []
	for y in n:
		var row: Array[String] = []
		row.resize(n)
		row.fill(".")
		m.append(row)
	return m


static func _put(m: Array, x: int, y: int, ch: String) -> void:
	(m[y] as Array)[x] = ch


static func _rows(m: Array) -> Array:
	var out: Array = []
	for row: Array in m:
		out.append("".join(PackedStringArray(row)))
	return out


## The glyph of state `st` (`a`: AIM's kick, RELOAD's filled steps), 1 art px per pixel: {img, hot}.
static func glyph_of(st: StringName, a := 0) -> Dictionary:
	match st:
		TAKE:
			return glyph(tint(ARROW, {"c": "g", "s": "G"}), Vector2i.ZERO)
		GRAB:
			return glyph(CLAW_SHUT, Vector2i(5, 0))
		AIM:
			var t := ticks("v" if a >= BEAT else "g", 2 + a % BEAT, 3, "w")
			return glyph(t["rows"], t["hot"])
		ON_TARGET:
			var t := ticks("r", 1, 3, "w")
			return glyph(t["rows"], t["hot"])
		RELOAD:
			var q := ring("g", 5, "w", float(a) / RING_STEPS, "e")
			return glyph(q["rows"], q["hot"])
		NO:
			return glyph(NO_SIGN, Vector2i(4, 4))
	return glyph(ARROW, Vector2i.ZERO)


## True for the glyphs whose hotspot is a pixel's middle (the reticles and the no-sign), false for the
## ones that point with a pixel's corner (the arrows' tip, the claw's).
static func centred(st: StringName) -> bool:
	return st in [AIM, ON_TARGET, RELOAD, NO]


## The hotspot, screen px, of glyph `g` (state `st`) drawn at art scale `k`.
static func hot_of(g: Dictionary, st: StringName, k: int) -> Vector2i:
	var hot: Vector2i = g["hot"]
	return hot * k + (Vector2i(k / 2, k / 2) if centred(st) else Vector2i.ZERO)


## The cursor image of state `st` at art scale `k` (nearest, whole pixels).
static func image_of(st: StringName, a: int, k: int) -> Image:
	var img := (glyph_of(st, a)["img"] as Image).duplicate() as Image
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	return img


func texture(st: StringName, a: int, k: int) -> ImageTexture:
	var key := "%s:%d:%d" % [st, a, k]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(image_of(st, a, k))
	return _cache[key]
