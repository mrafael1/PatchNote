class_name TouchControls
extends Node2D
## Mobile Port Phase 1 (owner 2026-12-18; the study's touch layout, .check/mobile_study): the thumbs'
## layer over the card run on a phone (Mobile.is_mobile(); never made on a desktop). Screen px, on its
## own CanvasLayer over the machine; drawn in the art's pixels at `u` screen px an art px (the run's
## k times 1.5, whole) so a button reads as the game's own hardware. It presses the run's existing
## actions, so Player, Loadout, Weapon and RunState see a pad-like player and change nothing:
## - MOVE: a floating stick where the left thumb lands (the bottom-left zone and the left margin):
##   `move_*` through Input.action_press(action, strength);
## - AIM + FIRE: a floating stick where the right thumb lands (the bottom-right zone): `aim_*` (so
##   HumanInput's stick aim and its M141.1 AIM ASSIST cone run as for a pad), and `shoot` held while
##   the stick is past FIRE_AT;
## - DASH (big, up and left of the aim stick); E (the context button: only while E would take or use something);
##   the module buttons (`card_key_%d`, one per KEYED module held, in bay order, its chip's glyph,
##   dimmed while it cools) stacked over the aim stick, in the side margin; R, LINKS and II (pause) top right;
## - the pull-tab on the left edge (MobileLayout: red LED in a fight, mint when the drawer may open;
##   a tap or a swipe right from the edge opens it) and the combat pill top left (the hearts, the
##   bits, the gun in hand, its rounds and its +N; a tap switches guns, as the wheel does).
## The aim's reticle is drawn in the room, where the aim points (there is no pointer on a phone).
## A finger is also Godot's emulated mouse (the first finger): the mouse buttons leave shoot, dash and
## the weapon switch while this layer lives (InputSetup.touch_mode), and an emulated click that lands
## on a stick or a button is eaten here so the room under it never takes it. In the desktop preview the
## real mouse plays the part of one finger.
## Looks and input only: no RNG, nothing a hashed or bot run reads.

const MOUSE := 99              ## the preview's mouse, as a finger's index
const STICK_R := 30            ## art px: a stick's travel (its ring)
const KNOB_R := 11
const FIRE_AT := 0.35          ## the aim stick past this fires (HumanInput aims past 0.3)
const DASH_R := 17
const BTN_R := 12              ## a module button
const SMALL_R := 9             ## R, LINKS, II
const E_SIZE := Vector2i(38, 18)
const TAB_SIZE := Vector2i(14, 44)   ## the pull-tab: a mini module card (art px)
const EDGE_W := 12             ## art px: a touch this close to the left edge may swipe the drawer out
const SWIPE := 14              ## art px right that opens it
const TAP := 6                 ## art px a tap may wander
const HAPTIC_MS := 12
const REST_A := 0.2            ## a stick's ring at rest: barely there until a thumb lands
const BTN_A := 0.65            ## a button at rest
const PRESS_SCALE := 0.92      ## a pressed button (not under reduce_flashing)
const GUN_SCALE := 1.5         ## the bare gun under the status bar, over the HUD's own scale
const PAD := 6                 ## art px from the safe area's edges
const IDLE_A := 0.45           ## a control not touched
const HELD_A := 0.9
const RETICLE_MS := 600        ## the reticle stays this long after the aim stick lets go
const RETICLE_D := 54.0        ## world px from the player's middle
## Mobile Port Phase 2: with CURSOR or PORT FORWARDING on the card the reticle is their pointer: it
## reaches from RETICLE_D out to REACH_FAR with the aim stick's throw, and stays where it was left
## (the right thumb lets go of the stick to press the module's button).
const REACH_FAR := 6.0 * 48.0  ## world px at the stick's full throw
const POINTER_MODULES: Array[String] = ["cursor", "port_forwarding"]
## The right thumb's cluster, art px from the aim stick's rest: all of it stays in a 20:9 phone's
## side margin (88 art px at k 2), stacked over the stick, never out over the room.
## Phone fix (a real 2712 x 1220 phone runs k 4, u 6: its side margin is ~40 art px of this layer,
## not 88): the cluster hugs the right and bottom edges. Art px from the safe area's bottom-right
## corner: DASH over the stick on the edge, R in the pocket left of it, the modules in two columns
## above (none on the east door's row by the wall), LINKS under pause at the top.
const PAD_R := 3               ## the right cluster's gap to the safe area's edges
const RIGHT_ROOM := 0.03       ## ...and this much of the screen's width more: a thumb clear of the bezel and a case
## Owner 2026-12-19: a wider arc round the aim stick (its middle at -33, -33): DASH over it, reload
## in the pocket down its left, the modules on an outer arc, none stacked on DASH. BTN_GAP at least
## between any two rims.
const BTN_GAP := 8
const DASH_OFF := Vector2(-27, -90)
const RELOAD_OFF := Vector2(-78, -68)
const MOD_OFF: Array[Vector2] = [Vector2(-86, -110), Vector2(-40, -134), Vector2(-116, -78), Vector2(-130, -120), Vector2(-84, -152)]
const TAP_MS := 250            ## a touch on the aim stick this short, never past the dead zone, is E
const TAP_HOLD_MS := 80        ## how long that tap holds `interact`
const DEAD := 0.3              ## the aim stick's dead zone (HumanInput aims past it)
const PILL_PAD := 3

var game: CardGame
var layout: MobileLayout
var move := Vector2.ZERO        ## the move stick now (unit disc)
var aim := Vector2.ZERO         ## the aim stick now (unit disc)
var _held := {}                 ## finger index -> {kind, id, start, last, base}
var _pressed := {}              ## action -> true: what this layer holds down
var _mouse_claim := false       ## an emulated (or the preview's) mouse press this layer took
var _aim_seen := -100000        ## msec the aim stick was last held
var _reticle_off := Vector2.ZERO   ## the reticle from the player's middle (world px), as last aimed


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.touch_mode(true)
	HumanInput.touch = true


func _exit_tree() -> void:
	release_all()
	InputSetup.touch_mode(false)
	HumanInput.touch = false
	HumanInput.drawer_open = false
	HumanInput.touch_auto = false
	HumanInput.touch_calm = false


## Screen px an art px of this layer (the run's k times 1.5, whole; 3 at k 2, 4 at k 3).
func u() -> int:
	# The thumbs' size goes by the screen's fit scale: the play zoom does not grow them.
	return maxi(1, roundi(maxi(2, floori(layout.fit_k(Vector2i(get_tree().root.size)) * 1.5)) / Mobile.zoom)) if game != null and layout != null else 3


func safe() -> Rect2:
	return Mobile.safe_rect(Mobile.view(get_tree().root))


# --- where things are (screen px) ---------------------------------------------------------------

func move_rest() -> Vector2:
	var s := safe()
	return Vector2(s.position.x + (PAD + 8 + STICK_R + 4) * u(), s.end.y - (PAD + STICK_R) * u())


func aim_rest() -> Vector2:
	var c := cluster_corner()
	return Vector2(c.x - (PAD_R + STICK_R) * u(), c.y - (PAD_R + STICK_R) * u())


## The right thumb's cluster hangs from here: the safe area's bottom right, stepped in from the edge.
func cluster_corner() -> Vector2:
	var s := safe()
	return s.end - Vector2(roundf(Mobile.view(get_tree().root).x * RIGHT_ROOM), 0.0)


## SETTINGS > JOYSTICKS: LOCKED: a stick stays on its rest spot and reads the thumb from there.
static func sticks_locked() -> bool:
	return bool(Settings.get_value("mobile_fixed_sticks"))


## Plugged into the screen's left edge (x 0: a cartridge in the bezel), under the gun and over the
## west door; with the drawer out, on the drawer's right edge (the tab pulls it).
func tab_rect() -> Rect2:
	var x := 0.0
	if layout != null and layout.slide > 0.0:
		var r := layout.drawer_rect()
		x = maxf(x, game.frame_rect().position.x + r.end.x * game.k)
	return Rect2(x, pill_rect().end.y + 2 * u(), TAB_SIZE.x * u(), TAB_SIZE.y * u())


## The tab's hit area: wider than it looks (a thumb).
func tab_hit() -> Rect2:
	return tab_rect().grow_individual(0, 0, 14 * u(), 6 * u())   # not upward: the gun is there


## The gun pill: docked right under the status bar, on its left edge, at the HUD's own scale (one
## block with the hearts, the bits and the passives).
func pill_rect() -> Rect2:
	var pu := pill_u()
	var size := (Vector2(_pill_buf().w, _pill_buf().h) * pu * GUN_SCALE).round()
	var bar := status_rect()
	return Rect2(Vector2(bar.position.x, bar.end.y + pu), size)


## The status bar on the screen (screen px).
func status_rect() -> Rect2:
	var at := game.hud.position + Vector2(game.hud.status_at)
	return Rect2(game.frame_rect().position + at * game.k, Vector2(game.hud.status.size()) * game.k)


## The room on the screen (screen px).
func room_rect() -> Rect2:
	return Rect2(game.frame_rect().position + Vector2(game.room_at) * game.k, Vector2(StageRoom.art_size()) * game.k)


## The minimap on the screen (screen px).
func map_rect() -> Rect2:
	var r := game.hud.map_rect()
	return Rect2(game.frame_rect().position + (game.hud.position + r.position) * game.k, r.size * game.k)


## Screen px an art px of the pill: the HUD's (the frame's k).
func pill_u() -> int:
	return maxi(1, game.k)


## Every button shown now: [{id, at (centre), r (art px), action or call}].
func buttons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := safe()
	var uu := u()
	var corner := cluster_corner()
	var turn := turn_held()
	if not turn:
		out.append({"id": "dash", "at": corner + DASH_OFF * uu, "r": DASH_R, "action": &"dash"})
		out.append({"id": "reload", "at": corner + RELOAD_OFF * uu, "r": SMALL_R, "action": &"reload"})
		var keyed := module_buttons()
		for i in mini(keyed.size(), MOD_OFF.size()):
			out.append({"id": "mod%d" % i, "at": corner + MOD_OFF[i] * uu, "r": BTN_R, "action": keyed[i]["action"], "module": keyed[i]["id"]})
	# E has no button: it is a quick tap on the aim stick (tap_interact). With the sticks away (the
	# Rewire overlay) the overlay's own LEAVE card is the way back.
	var top := s.position.y + (PAD_R + SMALL_R) * uu
	out.append({"id": "pause", "at": Vector2(s.end.x - (PAD_R + SMALL_R) * uu, top), "r": SMALL_R})
	# No LINKS button: LINKS / CODEX is in the pause menu, and pause carries the TAB button's "!".
	return out


## The keyed modules held, in bay order: [{id, action}] (the same order MODULE_KEYS gives them).
func module_buttons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if game == null or game.card == null:
		return out
	for id: String in game.card.ids():
		if id in CardGame.KEYED:
			var act := game.module_action(id)
			if act != &"":
				out.append({"id": id, "action": act})
	return out


func button(id: String) -> Dictionary:
	for b in buttons():
		if String(b["id"]) == id:
			return b
	return {}


func _button_hit(b: Dictionary, p: Vector2) -> bool:
	var uu := u()
	if b.has("word") or b.has("wide"):
		var half := Vector2((float(b["r"]) if b.has("word") else float(b["wide"])), E_SIZE.y / 2.0 if b.has("word") else float(b["r"])) * uu
		return Rect2(Vector2(b["at"]) - half, half * 2.0).grow(3 * uu).has_point(p)
	return p.distance_to(b["at"]) <= (float(b["r"]) + 3.0) * uu


# --- what shows ---------------------------------------------------------------------------------

## Mobile Port Phase 2: a screen is up over the run (the LINKS chart, the board, a menu, a dialogue,
## the feedback box...): every tap is that screen's, none a stick's, a button's or the tab's.
func covered() -> bool:
	var g := game
	for n: Variant in [g.menu, g.pick, g.setmenu, g.links_chart, g.patch_board, g.workshop, g.settings, g.controls, g.feedback, g.whats_new]:
		if is_instance_valid(n):
			return true
	if g.hotfix != null and g.hotfix.is_open():
		return true
	if g.training != null and g.training.panel_open():
		return true
	var shop := g.card.module("shop") if g.card != null else null
	var panel: Variant = shop.get(&"panel") if shop != null else null
	return is_instance_valid(panel) and not bool(panel.get(&"done"))


## Mobile Port Phase 2: STRATEGY MODE holds the world (your turn, the squad's): a tap on the room is
## the turn's target tile; the armory's Rewire overlay holds the body and takes taps on its cards.
## Either way the sticks, DASH and the module buttons step aside (pause, LINKS, E, the pill and the
## tab stay).
func turn_held() -> bool:
	if game == null:
		return false
	if game.terminal != null and game.terminal.rewire:
		return true
	return game.strategy != null and game.strategy.holding()


## The sticks and the buttons: a run in play, nothing over it, the drawer in.
func controls_shown() -> bool:
	return play_shown() and layout.slide <= 0.0 and not layout.open


## The room is in play with no screen over it (the drawer may be out over it): the play zoom's test.
func play_shown() -> bool:
	if game == null or game.card == null or game.ended != &"" or layout == null or layout.centred():
		return false
	if get_tree().paused or game.panels.mode != &"" or is_instance_valid(game.route) or covered():
		return false
	if game.legend_show != null and game.legend_show.on:
		return false
	return true


## The tab: a run in play (the drawer out or in), nothing paused over it.
func tab_shown() -> bool:
	if game == null or game.card == null or game.ended != &"" or layout == null or layout.centred():
		return false
	return not get_tree().paused and game.panels.mode == &"" and not covered()


## What E would do now ("" nothing): the context button's word.
func interact_word() -> String:
	if game == null or game.card == null or game.terminal == null:
		return ""
	var g := game
	if g.terminal.rewire:
		return "BACK"
	if g.offer_near() or g.drop_near() >= 0 or (g.floor_guns != null and g.floor_guns.near() >= 0):
		return "TAKE"
	if g.station_near():
		return "USE"
	if g.training != null and g.training.near_cable():
		return "USE"
	if g.terminal.is_open and g.terminal.near_item() >= 0:
		return "BUY"
	for id: String in ["locked_room", "path"]:
		var m := g.card.module(id)
		if m != null and ((m.has_method(&"cache_near") and bool(m.call(&"cache_near"))) or (m.has_method(&"gun_near") and bool(m.call(&"gun_near")))):
			return "OPEN"
	var shop := g.card.module("shop")
	if shop != null and is_instance_valid(shop.get(&"stalls")) and ((shop.has_method(&"near_slots") and bool(shop.call(&"near_slots"))) or (shop.has_method(&"near") and bool(shop.call(&"near")))):
		return "SHOP"
	return ""


# --- the actions --------------------------------------------------------------------------------

func _press(action: StringName, on: bool, strength := 1.0) -> void:
	if not InputMap.has_action(action):
		return
	if on:
		Input.action_press(action, strength)
		_pressed[action] = true
	elif _pressed.has(action):
		Input.action_release(action)
		_pressed.erase(action)


## The move stick at `v` (the unit disc): its four actions' strengths.
func set_move(v: Vector2) -> void:
	move = v.limit_length(1.0)
	_axis(&"move_left", &"move_right", move.x)
	_axis(&"move_up", &"move_down", move.y)


## The aim stick at `v`: its four actions, and the trigger past FIRE_AT.
func set_aim(v: Vector2) -> void:
	aim = v.limit_length(1.0)
	_axis(&"aim_left", &"aim_right", aim.x)
	_axis(&"aim_up", &"aim_down", aim.y)
	_press(&"shoot", aim.length() > FIRE_AT or _centre_fire())
	# On the middle, nothing to take: HumanInput aims at the nearest enemy; past the dead zone the thumb aims.
	HumanInput.touch_auto = _centre_fire() and aim.length() <= DEAD
	if aim != Vector2.ZERO:
		_aim_seen = Time.get_ticks_msec()


## A thumb rests on the aim stick's middle with nothing in reach to take: it fires where the body faces.
func _centre_fire() -> bool:
	for h: Dictionary in _held.values():
		if String(h["kind"]) == "aim" and bool(h.get("fire", false)):
			return true
	return false


func _axis(neg: StringName, pos: StringName, x: float) -> void:
	_press(neg, x < -0.001, absf(minf(x, 0.0)))
	_press(pos, x > 0.001, maxf(x, 0.0))


## Everything this layer holds goes up (a menu opened over the fight, the scene's exit).
func release_all() -> void:
	for a: StringName in _pressed.keys():
		if InputMap.has_action(a):
			Input.action_release(a)
	_pressed.clear()
	_held.clear()
	move = Vector2.ZERO
	aim = Vector2.ZERO
	_mouse_claim = false
	HumanInput.touch_auto = false


var taps := 0                   ## aim-stick taps that pressed E (tests)
var _tap_until := 0             ## msec the tap's `interact` is let go


## The aim stick's quick tap: E, held TAP_HOLD_MS.
## A short buzz under the thumb (a phone, SETTINGS > HAPTICS on).
func haptic() -> void:
	if not Mobile.is_mobile() or not bool(Settings.get_value("haptics")):
		return
	buzzes += 1
	Input.vibrate_handheld(HAPTIC_MS)


func tap_interact() -> void:
	haptic()
	taps += 1
	_press(&"interact", true)
	_tap_until = Time.get_ticks_msec() + TAP_HOLD_MS


func _button_down(b: Dictionary) -> void:
	match String(b["id"]):
		"pause":
			game.open_menu()
		"links":
			if game.links_ok():
				game.open_links()
		_:
			if String(b["id"]) in ["dash", "reload"]:
				haptic()
			if b.has("action"):
				_press(StringName(b["action"]), true)


func _button_up(b: Dictionary) -> void:
	if b.has("action"):
		_press(StringName(b["action"]), false)


# --- the fingers --------------------------------------------------------------------------------

## What a press at `p` lands on: "tab", "pill", "button", "edge", "move", "aim", "drawer", "room" or "".
func hit(p: Vector2) -> String:
	var s := safe()
	if tab_shown() and tab_hit().has_point(p):
		return "tab"
	if layout != null and (layout.open or layout.slide > 0.0):
		var ui := (p - game.frame_rect().position) / game.k
		return "drawer" if layout.drawer_rect().has_point(ui) else "room"
	if not controls_shown():
		return ""
	if pill_rect().grow(9 * u()).has_point(p):   # a thumb-sized target round the small plate
		return "pill"
	for b in buttons():
		if _button_hit(b, p):
			return "button"
	if p.x < s.position.x + EDGE_W * u() and layout.can_open():
		return "edge"
	if turn_held():
		return ""   # the turn's own panel and its target tiles take the tap
	var low := p.y > s.position.y + s.size.y * 0.3
	if low and p.x < s.position.x + s.size.x * 0.42:
		return "move"
	if low and p.x > s.position.x + s.size.x * 0.58:
		return "aim"
	return ""


## A finger went down (`down`) or up at `p`. True when this layer took it.
func touch(i: int, p: Vector2, down: bool) -> bool:
	if down:
		var kind := hit(p)
		var h := {"kind": kind, "start": p, "last": p, "base": p}
		match kind:
			"":
				return false
			"button":
				for b in buttons():
					if _button_hit(b, p):
						h["id"] = b["id"]
						h["b"] = b
						_button_down(b)
						break
			"pill":
				haptic()
				_press(&"weapon_next", true)
			"move", "aim":
				var locked := sticks_locked()
				h["base"] = (move_rest() if kind == "move" else aim_rest()) if locked else _clamp_base(p)
				h["at"] = Time.get_ticks_msec()
				h["peak"] = 0.0
				# Nothing in reach to take: the press itself fires (the facing, until the thumb aims).
				h["fire"] = kind == "aim" and interact_word() == ""
		_held[i] = h
		if kind == "move" and sticks_locked():
			set_move((p - Vector2(h["base"])) / (STICK_R * u()))
		elif kind == "aim":
			var v := (p - Vector2(h["base"])) / (STICK_R * u()) if sticks_locked() else Vector2.ZERO
			h["peak"] = v.length()
			set_aim(v)
		return kind != "drawer" and kind != "room"
	if not _held.has(i):
		return false
	var held: Dictionary = _held[i]
	_held.erase(i)
	match String(held["kind"]):
		"tab":
			layout.toggle()
		"pill":
			_press(&"weapon_next", false)
		"button":
			_button_up(held["b"])
		"move":
			set_move(Vector2.ZERO)
		"aim":
			set_aim(Vector2.ZERO)   # (the thumb is already out of _held: the centre's fire lets go too)
			# A quick tap that never left the dead zone is E (it aimed at nothing and fired nothing).
			if float(held.get("peak", 1.0)) < DEAD and Time.get_ticks_msec() - int(held.get("at", 0)) <= TAP_MS and interact_word() != "":
				tap_interact()
		"room":
			if (Vector2(held["start"]) - p).length() <= TAP * u() and game.held.is_empty() and game.offer_held.is_empty():
				if game.mobile_mascot_tap((p - game.frame_rect().position) / game.k):
					return true   # the mascot beside the drawer: the picked chip's Recompile
				layout.set_open(false)   # a tap on the dimmed room puts the drawer back
			return false
		"drawer":
			return false
	return true


## A finger moved to `p`. True when this layer took it.
func drag(i: int, p: Vector2) -> bool:
	if not _held.has(i):
		return false
	var h: Dictionary = _held[i]
	var last: Vector2 = h["last"]
	h["last"] = p
	match String(h["kind"]):
		"move":
			set_move((p - Vector2(h["base"])) / (STICK_R * u()))
		"aim":
			var v := (p - Vector2(h["base"])) / (STICK_R * u())
			h["peak"] = maxf(float(h.get("peak", 0.0)), v.length())
			set_aim(v)
		"edge":
			if p.x - Vector2(h["start"]).x > SWIPE * u():
				layout.set_open(true)
				h["kind"] = "done"
		"drawer":
			# A drag on the drawer that holds no chip pans it (the tower is taller than the screen).
			if game.held.is_empty() and game.offer_held.is_empty():
				layout.pan_by((p.y - last.y) / game.k)
			return false
		"room":
			return false
	return String(h["kind"]) != ""


## A floating stick's base: where the thumb landed, kept so its ring stays on the screen.
func _clamp_base(p: Vector2) -> Vector2:
	var s := safe()
	var r := (STICK_R + 2) * u()
	return Vector2(clampf(p.x, s.position.x + r, s.end.x - r), clampf(p.y, s.position.y + r, s.end.y - r))


func _input(event: InputEvent) -> void:
	if game == null or not is_instance_valid(game):
		return
	var used := false
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		used = touch(t.index, t.position, t.pressed)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		used = drag(d.index, d.position)
	elif event is InputEventMouse:
		used = _mouse(event as InputEventMouse)
	if used:
		get_viewport().set_input_as_handled()


## A mouse event. A finger's emulated one: eaten while its press was ours (the touch itself plays it).
## The preview's real mouse: one finger (MOUSE).
func _mouse(m: InputEventMouse) -> bool:
	var emulated := m.device == -1   # InputEvent.DEVICE_ID_EMULATION
	var b := m as InputEventMouseButton
	if b != null and b.button_index != MOUSE_BUTTON_LEFT:
		if not emulated and b.pressed and layout != null and layout.slide > 0.0 \
				and (b.button_index == MOUSE_BUTTON_WHEEL_UP or b.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			layout.pan_by(12.0 if b.button_index == MOUSE_BUTTON_WHEEL_UP else -12.0)
			return true
		return false
	if emulated:
		if b != null and b.pressed:
			var kind := hit(m.position)
			_mouse_claim = kind != "" and kind != "drawer" and kind != "room"
		var claimed := _mouse_claim
		if b != null and not b.pressed:
			_mouse_claim = false
		return claimed
	if b != null:
		var used := touch(MOUSE, m.position, b.pressed)
		if b.pressed:
			_mouse_claim = used
		var claimed := used or _mouse_claim
		if not b.pressed:
			_mouse_claim = false
		return claimed
	return drag(MOUSE, m.position) and _mouse_claim


func _process(_delta: float) -> void:
	if game == null or not is_instance_valid(game):
		return
	# Out of a fight the body faces the way the left stick walks it (HumanInput).
	HumanInput.touch_calm = game.stage != null and game.enemies_left() == 0 and not (is_instance_valid(game.boss) and not game.boss_dead)
	if _tap_until > 0 and Time.get_ticks_msec() >= _tap_until:
		_tap_until = 0
		_press(&"interact", false)
	if not controls_shown():
		# A menu or the drawer came up under the thumbs: they let go (the tab's own finger stays).
		for i: int in _held.keys():
			var kind := String(_held[i]["kind"])
			if kind in ["move", "aim", "button", "pill", "edge"]:
				_held.erase(i)
		if move != Vector2.ZERO:
			set_move(Vector2.ZERO)
		if aim != Vector2.ZERO:
			set_aim(Vector2.ZERO)
		for a: StringName in _pressed.keys():
			_press(a, false)
	queue_redraw()


# --- the look -----------------------------------------------------------------------------------

func _draw() -> void:
	if game == null or not is_instance_valid(game) or layout == null:
		return
	var uu := u()
	if tab_shown():
		_blit(_tab_buf(), tab_rect().position, 1.0)
	if not controls_shown():
		return
	_draw_reticle()
	var pr := pill_rect()
	draw_texture_rect(_pill_texture(), Rect2(pr.position.round(), pr.size), false, Color(1, 1, 1, 0.92))
	# The sticks: a faint ring at rest, the live one under the thumb.
	for kind: String in ["move", "aim"]:
		if turn_held():
			continue
		var finger := _finger(kind)
		var base := Vector2(finger["base"]) if not finger.is_empty() else (move_rest() if kind == "move" else aim_rest())
		var v := move if kind == "move" else aim
		# Something in reach: the aim stick at rest goes gold and names what a tap does.
		var word := interact_word() if kind == "aim" and aim.length() < DEAD else ""
		var col := "mint" if kind == "move" else ("gold" if word != "" else ("red" if aim.length() > FIRE_AT else "orange"))
		var ring := _disc_tex(STICK_R, col, false)
		var live := not finger.is_empty() or word != ""
		_blit_c(ring, base, HELD_A if live else REST_A)
		var knob := _disc_tex(KNOB_R, col, true)
		_blit_c(knob, base + v * STICK_R * uu, HELD_A if live else REST_A)
		if word != "":
			_blit_c(_text_tex(word, "gold"), base + v * STICK_R * uu - Vector2(0, (KNOB_R + 7) * uu), 1.0)
	for b in buttons():
		var held := _button_held(String(b["id"]))
		var a := HELD_A if held else BTN_A
		var id := String(b["id"])
		_scale = PRESS_SCALE if held and not SaveGame.reduce_flashing() else 1.0
		if b.has("word"):
			_blit_c(_word_tex(String(b["word"]), "gold"), b["at"], 0.95)
			continue
		var col := "gold" if id == "dash" else ("cyan" if id.begins_with("mod") else "bone")
		if id == "pause":
			# No ring: two inked bars (its tap area is still the round button's).
			_blit_c(_pause_tex(), b["at"], minf(1.0, a + 0.25))
			if unread():   # the TAB button's "!": something new in LINKS / CODEX
				_blit_c(BuffBar.badge_tex(), Vector2(b["at"]) + Vector2(SMALL_R - 2, -SMALL_R + 2) * uu, 1.0)
			continue
		_blit_c(_disc_tex(int(b["r"]), "ink", true), b["at"], 0.55)   # a dark backing under every ring
		_blit_c(_disc_tex(int(b["r"]), col, held), b["at"], a)
		match id:
			"dash":
				_blit_c(_glyph_tex("dash"), b["at"], a + 0.1)
			"reload":
				_blit_c(_glyph_tex("reload"), b["at"], a + 0.1)
			_:
				var mid := String(b["module"])
				var m := game.card.module(mid)
				var cooling := m != null and ((m.get(&"cool_left") != null and float(m.get(&"cool_left")) > 0.0) \
						or (mid == "fusion" and not bool(m.call(&"ready"))))
				_blit_c(_icon_tex(mid), b["at"], 0.4 if cooling else a + 0.15)
	_scale = 1.0


## Pause: two bone bars, 1 px of ink round each (11 x 11 art px).
static func _pause_tex() -> Texture2D:
	return KitArt.tex_of("touch|pause", func() -> KitBuf:
		var g := KitBuf.new(11, 11)
		for x: int in [0, 6]:
			g.rect(x, 0, 5, 11, KitArt.ink()).rect(x + 1, 1, 3, 9, KitArt.c("bone", 4)).rect(x + 1, 9, 3, 1, KitArt.c("bone", 2))
		return g)


## The pause button's "!": the desktop TAB button's nudge (the chart never opened on this save).
func unread() -> bool:
	return game != null and game.buff_bar != null and game.buff_bar.nudge


## DASH's and reload's icons (art px, inked): a double chevron with speed lines; a round arrow.
static func _glyph_tex(id: String) -> Texture2D:
	return KitArt.tex_of("touch|glyph|" + id, func() -> KitBuf:
		var rows: Array[String] = []
		var col := "gold"
		if id == "dash":
			rows = [
				"......X.....X......",
				"......XX....XX.....",
				".XXXX..XX....XX....",
				"........XX....XX...",
				"..XXXXX..XX....XX..",
				"..........XX....XX.",
				".XXXXXX....XX....XX",
				"..........XX....XX.",
				"..XXXXX..XX....XX..",
				"........XX....XX...",
				".XXXX..XX....XX....",
				"......XX....XX.....",
				"......X.....X......"]
		else:
			col = "bone"
			rows = [
				"....XXXXX....",
				"..XXX...XXX.X",
				".XX.......XXX",
				".X.......XXXX",
				"XX...........",
				"XX...........",
				"XX...........",
				"XX.........XX",
				".X.........X.",
				".XX.......XX.",
				"..XXX...XXX..",
				"....XXXXX...."]
		var w := rows[0].length()
		var g := KitBuf.new(w + 2, rows.size() + 2)
		for o: Vector2i in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2)]:
			g.grid(rows, {"X": KitArt.ink()}, o.x, o.y)
		g.grid(rows, {"X": KitArt.c(col, 4)}, 1, 1)
		return g)


func _finger(kind: String) -> Dictionary:
	for i: int in _held:
		if String(_held[i]["kind"]) == kind:
			return _held[i]
	return {}


func _button_held(id: String) -> bool:
	for i: int in _held:
		if String(_held[i]["kind"]) == "button" and String(_held[i].get("id", "")) == id:
			return true
	return false


## Mobile Port Phase 2: CURSOR or PORT FORWARDING is on the card: the reticle is their pointer.
func pointer_held() -> bool:
	if game == null or game.card == null:
		return false
	for id in POINTER_MODULES:
		if game.card.module(id) != null:
			return true
	return false


## The reticle's place (world px; INF: no player): the player's middle plus where the aim stick last
## pointed (the aim's own direction, AIM ASSIST and all). RETICLE_D out; with a pointer module, out to
## REACH_FAR with the stick's throw. What CURSOR and PORT FORWARDING read as their pointer on a phone.
func reticle_world() -> Vector2:
	if game == null or not is_instance_valid(game.player):
		return Vector2.INF
	_track_reticle()
	return game.player.global_position + _reticle_off


func _track_reticle() -> void:
	var input: Variant = game.player.get(&"input")
	var dir := (input as PlayerInput).aim_dir if input is PlayerInput else Vector2.ZERO
	var throw := aim.length()
	if throw > 0.3 and dir != Vector2.ZERO:
		var d := RETICLE_D
		if pointer_held():
			d = lerpf(RETICLE_D, REACH_FAR, clampf((throw - 0.3) / 0.7, 0.0, 1.0))
		_reticle_off = dir.normalized() * d
	elif _reticle_off == Vector2.ZERO or not pointer_held():
		_reticle_off = (dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT) * RETICLE_D


## The aim's reticle in the room (four gold ticks round a dot), where a shot goes now.
func _draw_reticle() -> void:
	var pointer := pointer_held()
	if not is_instance_valid(game.player) or (Time.get_ticks_msec() - _aim_seen > RETICLE_MS and not pointer):
		return
	var input: Variant = game.player.get(&"input")
	if not (input is PlayerInput) or (input as PlayerInput).aim_dir == Vector2.ZERO:
		return
	var at := game.world_to_screen(reticle_world())
	var tex := KitArt.tex_of("touch|reticle", func() -> KitBuf:
		var g := KitBuf.new(9, 9)
		var gold := KitArt.c("gold", 3)
		for q: Array in [[4, 0, 1, 2], [4, 7, 1, 2], [0, 4, 2, 1], [7, 4, 2, 1]]:
			g.rect(q[0], q[1], q[2], q[3], gold)
		g.put(4, 4, Color.WHITE)
		return g.outlined(KitArt.ink()))
	var size := Vector2(tex.get_size()) * game.k
	draw_texture_rect(tex, Rect2((at - size / 2.0).round(), size), false)


func _blit(tex: Texture2D, at: Vector2, a: float) -> void:
	draw_texture_rect(tex, Rect2(at.round(), Vector2(tex.get_size()) * u()), false, Color(1, 1, 1, a))


var _scale := 1.0   ## _blit_c's extra scale (a pressed button)
var buzzes := 0     ## haptic buzzes asked for (tests)


func _blit_c(tex: Texture2D, centre: Vector2, a: float) -> void:
	var size := Vector2(tex.get_size()) * u() * _scale
	draw_texture_rect(tex, Rect2((centre - size / 2.0).round(), size), false, Color(1, 1, 1, a))


## A round plate `r` art px: an ink rim, a ring in `col`; `full` filled (a knob, a pressed button).
static func _disc_tex(r: int, col: String, full: bool) -> Texture2D:
	return KitArt.tex_of("touch|disc|%d|%s|%d" % [r, col, int(full)], func() -> KitBuf:
		var n := r * 2 + 1
		var g := KitBuf.new(n, n)
		var ramp := KitArt.ramp(col)
		for y in n:
			for x in n:
				var d := Vector2(x - r, y - r).length()
				if d > r + 0.5:
					continue
				if d > r - 0.5:
					g.put(x, y, KitArt.ink())
				elif d > r - 2.0:
					g.put(x, y, ramp[3] if y < r else ramp[2])
				elif full:
					g.put(x, y, ramp[1] if d > r * 0.6 else ramp[2])
				else:
					g.put(x, y, KitArt.alpha(KitArt.c("ink", 1), 0.55))
		return g)


static func _text_tex(s: String, col: String, big := true) -> Texture2D:
	return KitArt.tex_of("touch|text|%s|%s|%d" % [s, col, int(big)], func() -> KitBuf:
		return KitArt.text_buf(s, KitArt.c(col, 4), big, Color.WHITE if big else null, KitArt.ink()))


## A module's 16 x 16 icon (its chip's glyph), ink-outlined, for its button.
static func _icon_tex(id: String) -> Texture2D:
	return KitArt.tex_of("touch|icon|%s" % id, func() -> KitBuf:
		return KitCard.icon(id, CardModules.tag_of(id)).outlined(KitArt.ink()))


## A word on a little plate (E TAKE, LINKS).
static func _word_tex(s: String, col: String) -> Texture2D:
	return KitArt.tex_of("touch|word|%s|%s" % [s, col], func() -> KitBuf:
		var w := KitArt.text_width(s, true) + 8
		var g := KitBuf.new(maxi(w, E_SIZE.x), E_SIZE.y)
		KitArt.panel(g, 0, 0, g.w, g.h, "plum")
		var ramp := KitArt.ramp(col)
		g.rect(1, 1, g.w - 2, 1, ramp[3])
		KitArt.text(g, s, (g.w - KitArt.text_width(s, true)) / 2, 4, ramp[4], true, Color.WHITE, KitArt.ink())
		return g)


## What the pull-tab shows: {locked, out, bays: one tag per bay ("" empty), links: one bool per gap}.
func tab_state() -> Dictionary:
	var bays: Array[String] = []
	var links: Array[bool] = []
	var ids: Array = game.card.ids() if game != null and game.card != null else []
	var n := KitTower.units
	for i in n:
		bays.append(CardModules.tag_of(String(ids[i])) if i < ids.size() else "")
	for g in maxi(0, n - 1):
		links.append(is_instance_valid(game.tower) and g < game.tower.gap_count() and game.tower.link_shown(g))
	return {"locked": layout.locked(), "out": layout.open, "bays": bays, "links": links}


## The pull-tab: a mini module card on the left edge. A teal board with gold edge pins down its rim,
## its status LED (mint: the drawer may open; red: a fight, M153's shut door), one LED per bay in its
## module's tag colour (a dark socket when empty), a lit tick between two linked bays, and the pull
## chevron (the way it will slide).
func _tab_buf() -> Texture2D:
	var st := tab_state()
	var key := "touch|pcbtab|%s" % [st]
	return KitArt.tex_of(key, func() -> KitBuf:
		var g := KitBuf.new(TAB_SIZE.x, TAB_SIZE.y)
		var board := KitArt.ramp("mint")   # the tower's teal board
		var gold := KitArt.ramp("gold")
		var w := g.w
		var h := g.h
		g.rect(0, 0, w - 1, h, KitArt.ink()).rect(w - 1, 1, 1, h - 2, KitArt.ink())
		g.rect(0, 1, w - 1, h - 2, board[1]).rect(0, 1, w - 3, 1, board[2]).rect(0, h - 2, w - 3, 1, board[0])
		g.rect(w - 4, 1, 3, h - 2, board[0])   # the connector strip
		for y in range(3, h - 4, 4):
			g.rect(w - 4, y, 3, 2, gold[3]).put(w - 4, y, gold[4])   # the gold edge pins
		var bays: Array = st["bays"]
		var links: Array = st["links"]
		var step := 8 if bays.size() <= 4 else 7
		var y0 := 3
		for i in bays.size():
			var y := y0 + i * step
			g.rect(2, y, 7, 6, KitArt.ink())
			if String(bays[i]) == "":
				g.rect(3, y + 1, 5, 4, KitArt.c("ink", 1))   # an empty socket
			else:
				var r := KitCard.tag_ramp(String(bays[i]))
				g.rect(3, y + 1, 5, 4, r[2]).rect(3, y + 1, 5, 1, r[4]).rect(3, y + 4, 5, 1, r[1])
			if i < links.size() and bool(links[i]):
				g.rect(4, y + 6, 3, step - 6, gold[4])   # linked to the bay under it
		var cy := h - 7
		if bool(st["locked"]):
			# A fight: a red padlock where the chevron was.
			var red := KitArt.ramp("red")
			g.rect(4, cy - 1, 3, 1, red[2]).put(3, cy, red[2]).put(7, cy, red[2]).put(3, cy + 1, red[2]).put(7, cy + 1, red[2])
			g.rect(2, cy + 2, 7, 4, red[2]).rect(2, cy + 2, 7, 1, red[3]).put(5, cy + 3, KitArt.ink()).put(5, cy + 4, KitArt.ink())
		else:
			var ch := KitArt.c("mint", 4)
			for t in 3:   # a chevron, three px thick
				var x := 3 + t
				if bool(st["out"]):
					g.put(x + 2, cy, ch).put(x + 1, cy + 1, ch).put(x, cy + 2, ch).put(x + 1, cy + 3, ch).put(x + 2, cy + 4, ch)
				else:
					g.put(x, cy, ch).put(x + 1, cy + 1, ch).put(x + 2, cy + 2, ch).put(x + 1, cy + 3, ch).put(x, cy + 4, ch)
		return g)


## The combat pill's art: hearts, bits, the gun in hand, its rounds and its +N (one buffer, cached by
## what it shows).
func _pill_buf() -> KitBuf:
	# The gun in hand and its gold +N, nothing else: no plate, no rounds (the ammo bar is over the
	# body's head; the hearts, the bits and the key are on the status bar).
	var w := game.loadout().current() if game != null and game.player != null else null
	var c: Dictionary = game.tower.card(game.loadout().active) if w != null and is_instance_valid(game.tower) else {}
	var look := String(c.get("look", ""))
	var plus := int(c.get("plus", 0))
	var key := "touch|gun|%s|%d" % [look, plus]
	if _pill_cache.has(key):
		return _pill_cache[key]
	_pill_cache.clear()
	var gun := KitForge.gun_small(look) if look != "" else null
	var gun_w := gun.w if gun != null else 8
	var gh := gun.h if gun != null else 7
	var plus_w := (KitArt.text_width("+%d" % plus) + 2) if plus > 0 else 0
	var g := KitBuf.new(1 + gun_w + plus_w + 1, maxi(gh, 7) + 2)
	if gun != null:
		g.blit(gun, 1, 1 + (g.h - 2 - gh) / 2)
	if plus > 0:
		KitArt.text(g, "+%d" % plus, 1 + gun_w + 2, 1 + (g.h - 2 - 5) / 2, KitArt.c("gold", 4))
	_pill_cache[key] = g
	_pill_tex = null
	return g


var _pill_cache := {}
var _pill_tex: Texture2D


func _pill_texture() -> Texture2D:
	var g := _pill_buf()
	if _pill_tex == null:
		_pill_tex = g.texture()
	return _pill_tex
