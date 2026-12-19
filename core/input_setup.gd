extends Node
## Autoload "InputSetup" (first autoload). Declares every input action in code so the
## bindings live in one readable place. Each action keeps one meaning in every rule state.

const DEADZONE := 0.25

const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down",
	&"aim_left", &"aim_right", &"aim_up", &"aim_down",
	&"shoot", &"dash", &"jump", &"wait", &"weapon_prev", &"weapon_next",
	&"weapon_1", &"weapon_2", &"weapon_3", &"open_pack", &"reload",
	&"patch_history", &"pause",
	&"choose_1", &"choose_2", &"choose_3", &"choose_4",
	&"debug_overlay", &"debug_console", &"debug_invincible", &"debug_spawn",
	&"debug_restart", &"debug_prompt", &"debug_bot", &"debug_session",
]


func _init() -> void:
	_bind(&"move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_bind(&"move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_bind(&"move_up", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_bind(&"move_down", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_bind(&"aim_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_bind(&"aim_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_bind(&"aim_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_bind(&"aim_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_bind(&"shoot", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_bind(&"dash", [_key(KEY_SHIFT), _mouse(MOUSE_BUTTON_RIGHT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_bind(&"jump", [_key(KEY_SPACE), _pad(JOY_BUTTON_A)])
	_bind(&"wait", [_key(KEY_E), _pad(JOY_BUTTON_Y)])   # pass a turn (B2); no-op otherwise
	# M44 (PLAN v9 9): switch weapons. E is wait too (B2 only). The bumpers are free: the
	# dash is on the left trigger.
	_bind(&"weapon_prev", [_key(KEY_Q), _mouse(MOUSE_BUTTON_WHEEL_UP), _pad(JOY_BUTTON_LEFT_SHOULDER)])
	_bind(&"weapon_next", [_key(KEY_E), _mouse(MOUSE_BUTTON_WHEEL_DOWN), _pad(JOY_BUTTON_RIGHT_SHOULDER)])
	# M46 (PLAN v9 1.5, 9): Arsenal's hand by number, the number-row keys by position (the
	# same physical keys as choose_1..3, which keep them inside a panel; HumanInput reads
	# these only while nothing is paused). No pad bind: the bumpers already cycle.
	_bind(&"weapon_1", [_key(KEY_1)])
	_bind(&"weapon_2", [_key(KEY_2)])
	_bind(&"weapon_3", [_key(KEY_3)])
	# M50.6 (stacked packs): opens the top booster pack of Arsenal's stack. F and the pad's X
	# were free; a no-op with no pack stacked or off a pack path.
	_bind(&"open_pack", [_key(KEY_F), _pad(JOY_BUTTON_X)])
	# M69a (PLAN 0.14.1 item 3): Survival's hot reload. R and the pad's B were free; a no-op unless
	# the hot reload is live and the gun in hand reloads.
	_bind(&"reload", [_key(KEY_R), _pad(JOY_BUTTON_B)])
	_bind(&"patch_history", [_key(KEY_TAB), _pad(JOY_BUTTON_BACK)])
	_bind(&"pause", [_key(KEY_ESCAPE), _pad(JOY_BUTTON_START)])
	_bind(&"choose_1", [_key(KEY_1)])
	_bind(&"choose_2", [_key(KEY_2)])
	_bind(&"choose_3", [_key(KEY_3)])
	_bind(&"choose_4", [_key(KEY_4)])   # the Rework card (PLAN v6 2)
	_bind(&"debug_overlay", [_key(KEY_F1)])
	_bind(&"debug_console", [_key(KEY_F2)])
	_bind(&"debug_invincible", [_key(KEY_F3)])
	_bind(&"debug_spawn", [_key(KEY_F4)])
	_bind(&"debug_restart", [_key(KEY_F5)])
	_bind(&"debug_prompt", [_key(KEY_F6)])
	_bind(&"debug_bot", [_key(KEY_F7)])
	_bind(&"debug_session", [_key(KEY_F9)])   # Shift+F9 ships without the screen
	# M141: Godot 4.7's built-in ui_accept / ui_cancel have no pad button: the pad's A and B (the Shop's
	# and the training ground's dialogues read them; the BUTTON LAYOUT swaps them with the rest).
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var has := false
		for ev in InputMap.action_get_events(pair[0]):
			has = has or ev is InputEventJoypadButton
		if InputMap.has_action(pair[0]) and not has:
			InputMap.action_add_event(pair[0], _pad(pair[1]))


## M47.3 (PLAN 1.16): the settings reach the engine at boot (buses, volumes; the window
## only outside tools and --fixed-fps). Deferred: the later autoloads (GenreDB, which a
## new save reads) are not in the tree yet. StartScreen applies again once the real save
## is read.
func _ready() -> void:
	_apply_settings.call_deferred()


func _apply_settings() -> void:
	Settings.apply()
	apply_pad()   # M141: the pad's layout and dead zone


## M47.3: "Mute when unfocused" mutes Master while the window has no focus.
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_APPLICATION_FOCUS_IN:
		return
	var i := AudioServer.get_bus_index(&"Master")
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and bool(Settings.get_value("mute_unfocused")):
		AudioServer.set_bus_mute(i, true)
	else:
		AudioServer.set_bus_mute(i, float(Settings.get_value("vol_master")) <= 0.0)


## The first keyboard key bound to `action` ("" if none), as printed on the player's
## keyboard. Keys are bound by physical position (_key), so the label is the letter at that
## spot on the player's layout (Z, not W, on AZERTY; A, not Q, for weapon_prev). `to_label`
## maps a physical code to the layout's key (tests pass their own layout); by default the
## DisplayServer's. (M43.2 for the flip arrows; moved here in the M44 review for lines.)
static func key_label(action: StringName, to_label := Callable()) -> String:
	if not InputMap.has_action(action):
		return ""
	if not to_label.is_valid():
		to_label = layout_label
	for ev in InputMap.action_get_events(action):
		var k := ev as InputEventKey
		if k == null:
			continue
		var code := k.keycode
		if k.physical_keycode != KEY_NONE:
			code = to_label.call(k.physical_keycode)
			if code == KEY_NONE:
				code = k.physical_keycode
			code = number_row_label(k.physical_keycode, code)
		if code != KEY_NONE:
			return OS.get_keycode_string(code)
	return ""


## M46 (D2): a number-row key (physical KEY_0..KEY_9) whose layout label is not a letter or
## a digit (AZERTY: "&", "é", '"') is named by its digit, which every Latin layout prints on
## that key too ("[1]", never "[Ampersand]").
static func number_row_label(physical: Key, label: Key) -> Key:
	if physical < KEY_0 or physical > KEY_9:
		return label
	if (label >= KEY_A and label <= KEY_Z) or (label >= KEY_0 and label <= KEY_9):
		return label
	return physical


## The key printed at physical position `physical` on the current layout (headless has no
## layout: the position's own name). M114: `test_layout` (a Callable physical -> label) stands in
## for the player's layout when set (tests play an AZERTY board).
static func layout_label(physical: Key) -> Key:
	if test_layout.is_valid():
		return test_layout.call(physical)
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return physical   # a phone's display server has no keyboard layout (it logs an error a call)
	return DisplayServer.keyboard_get_label_from_physical(physical)


## M114: tests only: a layout in place of the DisplayServer's (an invalid Callable: the real one).
static var test_layout := Callable()


## M114: an action's key as a cap reads it, upper case ("E", "SHIFT"; on AZERTY "A" for
## weapon_prev), `fallback` when it has no key.
static func cap(action: StringName, fallback: String) -> String:
	if pad_used:
		var p := pad_label(action)   # M141: the pad's button while the pad is played
		if p != "":
			return p
	var k := key_label(action)
	return (k if k != "" else fallback).to_upper()


## M114: the key at physical position `physical` as a cap reads it on the player's layout ("SPACE",
## "Q"; "A" on AZERTY), upper case. A number-row key keeps its digit (number_row_label).
static func physical_cap(physical: Key) -> String:
	var code := layout_label(physical)
	if code == KEY_NONE:
		code = physical
	return OS.get_keycode_string(number_row_label(physical, code)).to_upper()


## M114: `text` with its "{key:<action>}" tokens as caps (expand_keys), upper case: Blob's lines.
static func expand_caps(text: String) -> String:
	return expand_keys(text).to_upper()


## `text` with each "{key:<action>}" replaced by that action's key label (key_label). An
## action with no key keeps the token's action name; an unclosed token stays as written.
static func expand_keys(text: String, to_label := Callable()) -> String:
	var out := text
	var at := out.find("{key:")
	while at >= 0:
		var close := out.find("}", at)
		if close < 0:
			break
		var action := out.substr(at + 5, close - at - 5)
		var label := pad_label(StringName(action)) if pad_used and not to_label.is_valid() else ""   # M141
		if Mobile.is_mobile() and not to_label.is_valid():
			label = String(Mobile.TOUCH_KEYS.get(action, ""))   # a phone: the thumb's control, never a key
		if label == "":
			label = key_label(StringName(action), to_label)
		if label == "":
			label = action
		out = out.left(at) + label + out.substr(close + 1)
		at = out.find("{key:", at + label.length())
	return out


## Why the "{key:...}" tokens in `text` are wrong ("" = fine): each names a known action.
static func keys_problem(text: String) -> String:
	var at := text.find("{key:")
	while at >= 0:
		var close := text.find("}", at)
		if close < 0:
			return "unclosed {key:...} in '%s'" % text
		var action := StringName(text.substr(at + 5, close - at - 5))
		if not action in ACTIONS:
			return "unknown action {key:%s} in '%s'" % [action, text]
		at = text.find("{key:", close)
	return ""


# --- M141: the gamepad's state, names and settings ----------------------------------------------

const PAD_XBOX := &"xbox"
const PAD_SWITCH := &"switch"
## The names printed on an Xbox pad and a Switch pad at each place (Godot reads a pad by place: the
## bottom face button is JOY_BUTTON_A on both, labelled A on Xbox, B on Switch).
const XBOX_BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "VIEW",
	JOY_BUTTON_START: "MENU", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "D-UP", JOY_BUTTON_DPAD_DOWN: "D-DOWN", JOY_BUTTON_DPAD_LEFT: "D-LEFT",
	JOY_BUTTON_DPAD_RIGHT: "D-RIGHT", JOY_BUTTON_GUIDE: "HOME",
}
const SWITCH_BUTTONS := {
	JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
	JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R", JOY_BUTTON_BACK: "-",
	JOY_BUTTON_START: "+",
}
const XBOX_AXES := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT", JOY_AXIS_LEFT_X: "LS",
	JOY_AXIS_LEFT_Y: "LS", JOY_AXIS_RIGHT_X: "RS", JOY_AXIS_RIGHT_Y: "RS"}
const SWITCH_AXES := {JOY_AXIS_TRIGGER_LEFT: "ZL", JOY_AXIS_TRIGGER_RIGHT: "ZR"}
## Settings' pad_dead, by its value (0 / 1 / 2).
const PAD_DEADS: Array[float] = [0.12, 0.2, 0.3]
## The actions a stick moves (their dead zone follows pad_dead).
const STICK_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down",
	&"aim_left", &"aim_right", &"aim_up", &"aim_down"]

## The last input was the pad's: the prompts show its buttons (cap, expand_keys).
static var pad_used := false
## The kind of the pad last used (its names; AUTO's A / B).
static var pad_kind := PAD_XBOX
## A and B are swapped in the input map now (pad_layout NINTENDO, or AUTO on a Switch pad).
static var pad_swapped := false


## The kind of pad named `joy_name` (Input.get_joy_name): a Nintendo pad, else Xbox's names.
static func kind_of(joy_name: String) -> StringName:
	var n := joy_name.to_lower()
	for word: String in ["nintendo", "switch", "pro controller", "joy-con", "joycon"]:
		if n.contains(word):
			return PAD_SWITCH
	return PAD_XBOX


## The pad `device` was used: the prompts turn to its names, its A / B follow the layout setting.
static func pad_touched(device: int) -> void:
	pad_used = true
	var kind := kind_of(Input.get_joy_name(device))
	if kind != pad_kind:
		pad_kind = kind
		apply_pad()


## The name printed on the pad last used at button place `b`.
static func button_name(b: JoyButton) -> String:
	if pad_kind == PAD_SWITCH and SWITCH_BUTTONS.has(b):
		return SWITCH_BUTTONS[b]
	return String(XBOX_BUTTONS.get(b, "?"))


## ...and at axis `a` (a trigger, a stick).
static func axis_name(a: JoyAxis) -> String:
	if pad_kind == PAD_SWITCH and SWITCH_AXES.has(a):
		return SWITCH_AXES[a]
	return String(XBOX_AXES.get(a, "?"))


## The pad's name for `action` (its first pad event in the input map), "" when it has none.
static func pad_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			return button_name((ev as InputEventJoypadButton).button_index)
		if ev is InputEventJoypadMotion:
			return axis_name((ev as InputEventJoypadMotion).axis)
	return ""


## The pad's name for the Xbox name `xbox` ("A", "RT", ...) as the pad last used prints it at that
## place (the controls card's rows are written in Xbox names).
static func pad_name(xbox: String) -> String:
	for b: JoyButton in XBOX_BUTTONS:
		if XBOX_BUTTONS[b] == xbox:
			return button_name(b)
	for a: JoyAxis in XBOX_AXES:
		if XBOX_AXES[a] == xbox:
			return axis_name(a)
	return xbox


## A and B should be swapped now (pad_layout, the kind of pad last used).
static func want_swap() -> bool:
	match int(Settings.get_value("pad_layout")):
		1:
			return false
		2:
			return true
	return pad_kind == PAD_SWITCH


## The place that confirms (takes, clicks) and the one that goes back, after the layout.
static func confirm_button() -> JoyButton:
	return JOY_BUTTON_B if pad_swapped else JOY_BUTTON_A


static func back_button() -> JoyButton:
	return JOY_BUTTON_A if pad_swapped else JOY_BUTTON_B


## A pad button event's place after the layout: what A and B do, wherever they are.
static func logical(b: JoyButton) -> JoyButton:
	if pad_swapped and (b == JOY_BUTTON_A or b == JOY_BUTTON_B):
		return JOY_BUTTON_B if b == JOY_BUTTON_A else JOY_BUTTON_A
	return b


## The sticks' dead zone (the setting).
static func pad_dead() -> float:
	return PAD_DEADS[clampi(int(Settings.get_value("pad_dead")), 0, 2)]


## The pad settings reach the input map: A and B swapped or not (every action's A and B events trade
## places, the built-in ui_accept / ui_cancel too), the stick actions' dead zone.
static func apply_pad() -> void:
	var want := want_swap()
	if want != pad_swapped:
		for action in InputMap.get_actions():
			for ev in InputMap.action_get_events(action):
				var b := ev as InputEventJoypadButton
				if b != null and (b.button_index == JOY_BUTTON_A or b.button_index == JOY_BUTTON_B):
					b.button_index = JOY_BUTTON_B if b.button_index == JOY_BUTTON_A else JOY_BUTTON_A
		pad_swapped = want
	for action in STICK_ACTIONS:
		if InputMap.has_action(action):
			InputMap.action_set_deadzone(action, maxf(pad_dead(), 0.05))
	HumanInput.assist_on = int(Settings.get_value("pad_assist")) != 0   # M141.1


## Mobile Port Phase 1: the thumbs play (TouchControls). A finger is also an emulated mouse (Godot's
## emulate_mouse_from_touch, the first finger), so the mouse buttons leave `shoot`, `dash` and the
## wheel's weapon switch while touch plays: a thumb on a stick or a button is never a shot. They come
## back as they were with `on` false (the scene's exit). The keys and the pad keep every binding.
const TOUCH_TAKES: Array[StringName] = [&"shoot", &"dash", &"weapon_prev", &"weapon_next"]
static var _touch_lent := {}   ## action -> the mouse events taken from it


static func touch_mode(on: bool) -> void:
	if on:
		for action in TOUCH_TAKES:
			if not InputMap.has_action(action) or _touch_lent.has(action):
				continue
			var taken: Array[InputEvent] = []
			for ev in InputMap.action_get_events(action):
				if ev is InputEventMouseButton:
					InputMap.action_erase_event(action, ev)
					taken.append(ev)
			_touch_lent[action] = taken
		return
	for action: StringName in _touch_lent.keys():
		if InputMap.has_action(action):
			for ev: InputEvent in _touch_lent[action]:
				InputMap.action_add_event(action, ev)
	_touch_lent.clear()


## A pad button bound at runtime (CardGame's interact) at its place after the layout.
static func pad_event(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = logical(b)
	return e


func _bind(action: StringName, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)
	for e: InputEvent in events:
		InputMap.action_add_event(action, e)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e
