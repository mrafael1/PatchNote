class_name PadCursor
extends Node
## M141 (owner 2026-12-15: "add controller support"; then "instead of controlling a cursor with
## controller, it should be a clean button selector (ex: title menu)"): the gamepad, as a selector.
## Every menu of the card run already moves a lit button with the arrows and takes it with Enter (the
## title, the pause menu, the hub's folders, SETTINGS, CONTROLS, the boards, the panels), so over a
## menu the pad is those keys: the d-pad or the left stick steps (held: it repeats), confirm is Enter,
## back is Esc, and the pointer hides. No screen knows about the pad.
## MENU: a menu, a panel or a screen is up (GamePointer.menu_up). NATIVE: the Shop's and the training
## ground's dialogues and the end screen read the pad themselves (M144: the end's report window is a MENU). RACK (R3 in a room where modules can
## move): the module rack's selector: up / down picks a bay (its plate shows), confirm lifts the chip,
## up / down carries it (the link previews follow), confirm drops it there, back puts it down or leaves,
## R3 leaves; the body stands still meanwhile. TURN (a STRATEGY turn waits for your pick): the target
## steps tile by tile (the pointer marks it, so the turn's previews show), confirm acts on it, the
## bumpers cycle the actions, X reloads, Y ends the turn. PLAY: the left stick moves, the right stick
## aims and the pointer (the AIM / ON TARGET reticle) sits on a circle round the player the way it aims.
## Confirm and back are A and B after the BUTTON LAYOUT setting (InputSetup.logical). The pad's state,
## its names and its settings live in InputSetup. A real mouse move hands everything back to the mouse.
## Input only: no RNG, nothing of the run's play changes (a pad's input is a human's; the bots and the
## hashed runs never have one).
## M141.1 (owner 2026-12-15): on SYSOP's desktop (CardGame.hub_desk) the right stick moves a pointer
## smoothly (OS_SPEED, the stick's curve) and A clicks where it is (a folder, a file, FREE_BITS.EXE's
## double-click); the d-pad / left stick still step the lit icon and the pointer snaps onto it. A pad
## plugged in or pulled out shows a small toast (PadToast). In a room the right stick's aim leans onto
## an enemy within a few degrees (HumanInput.assisted; the reticle shows it).

const MENU := &"menu"
const PLAY := &"play"
const NATIVE := &"native"
const RACK := &"rack"
const TURN := &"turn"
const REWIRE := &"rewire"     ## M145.2: the armory serpent's Rewire overlay (CardTerminal.pad_step / pad_take / pad_back)
const AIM_R := 34.0           ## art px from the player the aim reticle sits at
const OURS_PX := 2.0          ## a mouse move this close to where we warped it is ours, not the mouse's
const RECENT := 8             ## warps remembered for their late echoes
const STICK_STEP := 0.5       ## a stick past this steps the selector (the way it leans most)
const REPEAT_FIRST := 0.38    ## s a held direction waits before it repeats
const REPEAT_EVERY := 0.11    ## s between repeats
const ARROWS := {Vector2i.UP: KEY_UP, Vector2i.DOWN: KEY_DOWN, Vector2i.LEFT: KEY_LEFT, Vector2i.RIGHT: KEY_RIGHT}
const DPAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const OS_SPEED := 240.0       ## M141.1: art px / s the desktop's pointer crosses at the stick's full tilt

var game: CardGame
var aim := Vector2.ZERO       ## the right stick's last aim (zero: never aimed)
var aiming := false           ## the right stick aims the player (the pointer circles them in play)
var clicks := 0               ## clicks sent (tests)
var keys_sent: Array[Key] = []    ## keys sent (tests)
var rack_on := false          ## the module rack's selector is up
var rack_sel := -1            ## its bay
var turn_tile := Vector2i(-1, -1)  ## a turn fight's target tile (-1: not placed yet)
var os_cursor := false        ## M141.1: the right stick moved the desktop's pointer (shown; A clicks)
var os_at := Vector2.INF      ## ...where it is, screen px (a float: slow tilts add up)
var toast: PadToast           ## M141.1: the connect / disconnect toast
## Tests and capture tools: the sticks' tilt and the d-pad's direction in place of a pad's
## (Vector2.INF / Vector2i(-9, -9): read the pad).
var test_left := Vector2.INF
var test_right := Vector2.INF
var test_dir := Vector2i(-9, -9)
var test_unfocused := false   ## capture tools: warp even when the window is not the focused one
var _warp := Vector2.INF      ## the screen point we last warped the mouse to
var _recent: Array[Vector2] = []   ## the last warps: the OS echoes a warp late, maybe after the next one
var _dir := Vector2i.ZERO     ## the direction held now (d-pad or left stick)
var _dir_t := 0.0             ## s until it repeats
var _action := -1             ## a turn fight's action picked with the bumpers
var _last_mode := &""
var _last_us := 0
var device := -1              ## M145.2: the pad last pressed or tilted (-1: none yet): the one _pad() reads


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_us = Time.get_ticks_usec()
	Input.joy_connection_changed.connect(_on_joy)
	var layer := CanvasLayer.new()   # M141.1: over the run, its menus and the pointer's layers
	layer.layer = 120
	add_child(layer)
	toast = PadToast.new()
	toast.game = game
	layer.add_child(toast)


## A pad came or went: the last one gone, the mouse aims again. M141.1: a toast says so.
func _on_joy(device: int, connected: bool) -> void:
	if not connected and Input.get_connected_joypads().is_empty():
		_to_mouse()
	if toast != null:
		toast.pop(toast_line(Input.get_joy_name(device) if connected else "", connected), connected)


## M141.1: the toast's line for a pad named `joy_name` connected, or one gone.
static func toast_line(joy_name: String, connected: bool) -> String:
	if not connected:
		return "CONTROLLER DISCONNECTED"
	return "%s CONTROLLER CONNECTED" % ("SWITCH" if InputSetup.kind_of(joy_name) == InputSetup.PAD_SWITCH else "XBOX")


func _exit_tree() -> void:
	rack_exit()
	HumanInput.pad_warps = false
	HumanInput.pad_pointer = false
	HumanInput.pad_hold = false


## What the pad does now.
func mode() -> StringName:
	var g := game
	if g == null or not is_instance_valid(g) or g.card == null:
		return MENU
	if g.pad_native():
		return NATIVE
	if rack_on:
		return RACK
	if g.turn_fight() and g.strategy != null and g.strategy.holding():
		return TURN
	if is_instance_valid(g.pointer) and g.pointer.menu_up():
		return MENU
	if is_instance_valid(g.terminal) and g.terminal.is_open and g.terminal.rewire:
		return REWIRE
	return PLAY


## The pointer hides: the pad is played and nothing it does is shown by the pointer (a menu's lit
## button, the rack's lit bay, a room before the stick aims). The reticle shows the stick's aim and a
## turn fight's target.
func hides_pointer() -> bool:
	if not InputSetup.pad_used:
		return false
	var m := mode()
	if m == MENU and os_cursor and game != null and is_instance_valid(game) and game.hub_desk():
		return false   # M141.1: the desktop's pointer
	return not (m == TURN or (m == PLAY and aiming))


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _is_ours(motion) or _echo(motion.position):
			return   # our own move, or the OS's echo of a warp
		if motion.relative.length() > 0.5:
			_to_mouse()
		return
	if event is InputEventMouseButton or event is InputEventKey:
		if not _is_ours(event):
			InputSetup.pad_used = false
		return
	var motion_pad := event as InputEventJoypadMotion
	if motion_pad != null:
		if absf(motion_pad.axis_value) > InputSetup.pad_dead():
			InputSetup.pad_touched(motion_pad.device)
			device = motion_pad.device
		return
	var b := event as InputEventJoypadButton
	if b == null:
		return
	if b.pressed:
		InputSetup.pad_touched(b.device)
		device = b.device
	var role := InputSetup.logical(b.button_index)   # confirm / back, wherever the layout put them
	match mode():
		MENU:
			if b.button_index in DPAD:
				_swallow(b)   # the directions are the arrow keys (_process): nothing reads the d-pad twice
			elif role == JOY_BUTTON_A:
				if b.pressed:
					if os_cursor and game != null and game.hub_desk():
						_click(true)   # M141.1: the desktop's pointer clicks where it is
						_click(false)
					else:
						_key(KEY_ENTER)
				_swallow(b)
			elif role == JOY_BUTTON_B:
				if b.pressed:
					_key(KEY_ESCAPE)
				_swallow(b)
		RACK:
			if b.pressed:
				if role == JOY_BUTTON_A:
					rack_confirm()
				elif role == JOY_BUTTON_B:
					rack_back()
				elif b.button_index == JOY_BUTTON_RIGHT_STICK:
					rack_exit()
			if b.button_index != JOY_BUTTON_START:
				_swallow(b)   # the pause still opens
		TURN:
			_turn_button(b, role)
		REWIRE:
			if b.button_index in DPAD:
				_swallow(b)   # the directions step the overlay (_process)
			elif role == JOY_BUTTON_A:
				if b.pressed:
					game.terminal.pad_take()
				_swallow(b)   # else A is `interact`, which shuts the overlay
			elif role == JOY_BUTTON_B:
				if b.pressed:
					game.terminal.pad_back()
				_swallow(b)
		PLAY:
			if b.pressed and b.button_index == JOY_BUTTON_RIGHT_STICK:
				rack_enter()
				_swallow(b)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf(float(now - _last_us) / 1e6, 0.1)   # real seconds: the run's slow-downs do not slow the selector
	_last_us = now
	var m := mode()
	if m == RACK and (game == null or not game.can_swap_units()):
		rack_exit()   # a fight woke up, a panel opened: the rack closes
		m = mode()
	if m != _last_mode:
		_enter(m)
		_last_mode = m
	HumanInput.pad_pointer = m == TURN
	HumanInput.pad_hold = m == RACK
	var testing := test_left != Vector2.INF or test_right != Vector2.INF or test_dir != Vector2i(-9, -9)
	if Input.get_connected_joypads().is_empty() and not testing:
		HumanInput.pad_warps = false
		return
	var right := _tilt(test_right, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if m == PLAY and right != Vector2.ZERO:
		aim = right.normalized()
		aiming = true
	HumanInput.pad_warps = aiming and m == PLAY
	if m == PLAY and aiming:
		_orbit()
	_desk_pointer(m, right, dt)
	var d := _held_dir()
	if d == Vector2i.ZERO or (m != MENU and m != RACK and m != TURN and m != REWIRE):
		_dir = Vector2i.ZERO
		return
	if d != _dir:
		_dir = d
		_dir_t = REPEAT_FIRST
		_step(m, d)
		return
	_dir_t -= dt
	if _dir_t <= 0.0:
		_dir_t = REPEAT_EVERY
		_step(m, d)


## The direction the d-pad or the left stick holds (one of four; zero: none).
func _held_dir() -> Vector2i:
	if test_dir != Vector2i(-9, -9):
		return test_dir
	var pad := _pad()
	var dpad := Vector2i(int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT)),
			int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP)))
	if dpad != Vector2i.ZERO:
		return Vector2i(dpad.x, 0) if dpad.x != 0 else dpad
	var v := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	if test_left != Vector2.INF:
		v = test_left
	return lean(v)


## A stick's tilt as one of four steps: the way it leans most, past STICK_STEP (zero: none).
static func lean(v: Vector2) -> Vector2i:
	if v.length() < STICK_STEP:
		return Vector2i.ZERO
	if absf(v.x) > absf(v.y):
		return Vector2i(int(signf(v.x)), 0)
	return Vector2i(0, int(signf(v.y)))


func _step(m: StringName, d: Vector2i) -> void:
	match m:
		MENU:
			if os_cursor and game != null and is_instance_valid(game) and game.hub_desk():
				game.hub.move_dir(Vector2(d))   # M141.1: the desktop steps now and its pointer snaps onto the lit icon
				os_at = game.hub_to_screen(game.hub.icon_rect(game.hub.sel).get_center())
				_warp_to(os_at)
			else:
				_key(ARROWS[d])
		RACK:
			if d.y != 0:
				rack_move(d.y)
		TURN:
			turn_move(d)
		REWIRE:
			game.terminal.pad_step(d)


## A mode begins: a turn fight's target starts on the player.
func _enter(m: StringName) -> void:
	if m == TURN:
		turn_tile = Vector2i(-1, -1)
		_action = -1
		if InputSetup.pad_used:
			turn_move(Vector2i.ZERO)
	elif m == REWIRE and InputSetup.pad_used and game.terminal.pad_hot == "":
		game.terminal.pad_step(Vector2i.RIGHT)   # M145.2: ROLL lit, so A does something


# --- M141.1: SYSOP's desktop pointer ---------------------------------------------------------------

## The right stick moves the desktop's pointer (its first move puts it on the lit icon); a step of the
## d-pad or the left stick snaps it onto the icon the step lit.
func _desk_pointer(m: StringName, right: Vector2, dt: float) -> void:
	var g := game
	if g == null or not is_instance_valid(g.hub):
		os_cursor = false
		return
	if m != MENU or not g.hub_desk():
		return
	if right == Vector2.ZERO:
		return
	if not os_cursor or os_at == Vector2.INF:
		os_cursor = true
		os_at = g.hub_to_screen(g.hub.icon_rect(g.hub.sel).get_center())
	os_at += right * OS_SPEED * g.k * dt
	var fr := g.frame_rect()
	os_at = os_at.clamp(fr.position, fr.end - Vector2.ONE)
	_warp_to(os_at)


# --- the module rack's selector ---------------------------------------------------------------------

## R3 in a room: the rack's selector opens on the first bay holding a module (if modules can move now).
func rack_enter() -> bool:
	var g := game
	if g == null or rack_on or not g.can_swap_units() or g.card.ids().is_empty():
		return false
	rack_on = true
	rack_sel = 0
	for i in _bays():
		if g.card.at(i) != null:
			rack_sel = i
			break
	_rack_show()
	Sound.ui(&"ui_open")
	return true


func rack_exit() -> void:
	if not rack_on:
		return
	rack_on = false
	if game != null and is_instance_valid(game):
		if not game.held.is_empty():
			game.cancel_held()
		if is_instance_valid(game.tower):
			game.tower.pad_sel = -1
		game.set(&"_mouse_ui", Vector2.INF)   # the plate goes with it
	HumanInput.pad_hold = false
	rack_sel = -1


func _bays() -> int:
	return mini(game.card.size(), KitTower.units)


## Up / down: the next bay (wraps); a held chip is carried there (its link preview follows).
func rack_move(step: int) -> void:
	if not rack_on:
		return
	rack_sel = posmod(rack_sel + step, _bays())
	_rack_show()
	Sound.ui(&"ui_hover")


## Confirm: lift the chip in the lit bay, or drop the one held there (the two trade places).
func rack_confirm() -> void:
	var g := game
	if not rack_on:
		return
	var at := Tower.chip_rect(rack_sel).get_center()
	if g.held.is_empty():
		if g.card.at(rack_sel) != null and g.grab(rack_sel, at):
			g.drag_to(at)
			Sound.ui(&"ui_click")
	else:
		g.drag_to(at)
		g.drop(at)
		Sound.ui(&"ui_click")
	_rack_show()


## Back: a held chip goes back; else the selector closes.
func rack_back() -> void:
	if game != null and not game.held.is_empty():
		game.cancel_held()
		_rack_show()
	else:
		rack_exit()
		Sound.ui(&"ui_back")


func _rack_show() -> void:
	var g := game
	g.tower.pad_sel = rack_sel
	var at := Tower.chip_rect(rack_sel).get_center()
	if g.held.is_empty():
		g.set(&"_mouse_ui", at)   # the bay's plate shows beside it (CardGame.update_hover)
	else:
		g.drag_to(at)


# --- a STRATEGY turn ----------------------------------------------------------------------------------

## The target steps one tile (`d` zero: onto the player), kept on the floor; the pointer marks it.
func turn_move(d: Vector2i) -> void:
	var g := game
	if g == null or not is_instance_valid(g.player):
		return
	var t := Tuning.TILE
	if turn_tile == Vector2i(-1, -1):
		turn_tile = Vector2i((g.player.global_position / t).floor())
	var area := StageRoom.floor_rect()
	var lo := Vector2i((area.position / t).floor())
	var hi := Vector2i((area.end / t).floor()) - Vector2i.ONE
	turn_tile = (turn_tile + d).clamp(lo, hi)
	var centre := (Vector2(turn_tile) + Vector2(0.5, 0.5)) * t
	_warp_to(g.world_to_screen(centre))


func _turn_button(b: InputEventJoypadButton, role: JoyButton) -> void:
	if b.button_index == JOY_BUTTON_START:
		return   # the pause
	if b.pressed:
		if role == JOY_BUTTON_A:
			if turn_tile == Vector2i(-1, -1):
				turn_move(Vector2i.ZERO)
			_click(true)
			_click(false)
		elif b.button_index == JOY_BUTTON_Y:
			_key(KEY_SPACE)   # END TURN
		elif b.button_index == JOY_BUTTON_X:
			_key(KEY_R)   # RELOAD
		elif b.button_index == JOY_BUTTON_LEFT_SHOULDER or b.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			var n := turn_actions()
			if n > 0:
				_action = posmod(_action + (1 if b.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), n)
				_key(KEY_1 + _action)
	_swallow(b)


## How many actions a turn's panel picks by number (its buttons but END TURN, RELOAD and NEXT).
func turn_actions() -> int:
	var n := 0
	for btn: Dictionary in game.strategy.buttons():
		if not String(btn["id"]) in [String(CardStrategy.END), String(CardStrategy.RELOAD), String(CardStrategy.NEXT)]:
			n += 1
	return mini(n, 9)


# --- the aim's reticle, the warps -----------------------------------------------------------------

## A stick's tilt past the dead zone, rescaled from it (0 at rest, up to 1), squared for a fine
## touch near the middle.
static func stick(x: float, y: float) -> Vector2:
	var v := Vector2(x, y)
	var l := v.length()
	var dead := InputSetup.pad_dead()
	if l <= dead:
		return Vector2.ZERO
	var t := clampf((l - dead) / (1.0 - dead), 0.0, 1.0)
	return v / l * t * t


func _tilt(fake: Vector2, ax: JoyAxis, ay: JoyAxis) -> Vector2:
	if fake != Vector2.INF:
		return stick(fake.x, fake.y)
	return stick(Input.get_joy_axis(_pad(), ax), Input.get_joy_axis(_pad(), ay))


## The pointer on the aim's circle round the player (the AIM reticle shows where the stick aims).
func _orbit() -> void:
	var g := game
	if g == null or not is_instance_valid(g.player) or g.k <= 0:
		return
	var at := g.world_to_screen(g.player.global_position) + HumanInput.assisted(aim, g.player) * AIM_R * g.k   # M141.1: the assisted aim
	var size := get_viewport().get_visible_rect().size
	_warp_to(at.clamp(Vector2.ZERO, size - Vector2.ONE))


func _warp_to(p: Vector2) -> void:
	p = p.round()
	if p == _warp and get_viewport().get_mouse_position().distance_to(p) <= OURS_PX:
		return
	if not get_window().has_focus() and not test_unfocused:
		return   # the pad never moves the mouse of another program
	_warp = p
	_recent.append(p)
	if _recent.size() > RECENT:
		_recent.pop_front()
	get_viewport().warp_mouse(p)
	# The game hears the move from us too: the OS sends no move to a window under another one.
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.set_meta(&"pad", true)
	Input.parse_input_event(m)


## A mouse move at `at` is the OS's echo of one of our last warps.
func _echo(at: Vector2) -> bool:
	for w in _recent:
		if at.distance_to(w) <= OURS_PX:
			return true
	return false


## The mouse moved itself: the pointer is the mouse's again.
func _to_mouse() -> void:
	InputSetup.pad_used = false
	aiming = false
	aim = Vector2.ZERO
	os_cursor = false   # M141.1
	os_at = Vector2.INF
	_warp = Vector2.INF
	_recent.clear()
	rack_exit()
	HumanInput.pad_warps = false
	HumanInput.pad_pointer = false


func _click(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = get_viewport().get_mouse_position()
	e.global_position = e.position
	e.set_meta(&"pad", true)
	Input.parse_input_event(e)
	clicks += 1


func _key(code: Key) -> void:
	keys_sent.append(code)
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		e.set_meta(&"pad", true)
		Input.parse_input_event(e)


func _is_ours(event: InputEvent) -> bool:
	return event.has_meta(&"pad")


## A pad button taken as a key or a click: nothing else sees it, and the actions it is bound to
## (A: interact, jump; B: reload; the d-pad: the module keys) are let go, so no poll reads them.
func _swallow(b: InputEventJoypadButton) -> void:
	get_viewport().set_input_as_handled()
	for action in InputMap.get_actions():
		if b.is_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)


## The pad that drives the selector: M145.2: the one last pressed or tilted while it is still
## connected (a second or virtual pad next to it), else the first one connected.
func _pad() -> int:
	var pads := Input.get_connected_joypads()
	if device in pads:
		return device
	return pads[0] if not pads.is_empty() else 0
