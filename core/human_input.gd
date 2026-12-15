class_name HumanInput
extends PlayerInput
## Keyboard/mouse and gamepad.

var _stick_aim_active := false
var _wait_release := false
var _pending_step := 0   ## a mouse wheel notch (pressed and released in one event pair)

const SLOT_ACTIONS: Array[StringName] = [&"weapon_1", &"weapon_2", &"weapon_3"]

## M60b (PLAN v10 0.10.3, "Input"): the chat's input is open (GameHost's talk mode): the square
## gets no input from the keyboard, the mouse or the pad (the aim stays where it was).
## Only a human's input reads it; a bot's never does.
static var chat_open := false
## M64.3 (PLAN v10.1 0.11.1 decision 4, P3-P4): a press on a HUD piece being placed (HudSetup) is
## down: it is not a shot. Only a human's input reads it; a bot's never does.
static var hud_drag := false
## M93 (owner 2026-12-07): the card run's left HUD (the module rack). `over_hud`: the pointer is on
## it; `dragging_module`: a chip is held (the pointer may have left the rack). The run writes both
## every frame. A shoot press that begins while either is on is the HUD's, not a shot: `ui_press`
## latches it until the button is released. A press that began in the room keeps firing when the
## aim sweeps over the rack. Only a human's input reads them; a bot's never does.
static var over_hud := false
static var dragging_module := false
static var ui_press := false
## M128 (STRATEGY MODE, CardStrategy): a turn fight runs. The body takes no move, fire, dash, jump,
## switch, slot, pack or reload from the keys and the mouse (your turn's actions are the strategy's;
## the enemy's turn is theirs); the aim still follows the pointer. Only a human's input reads it.
static var turn_hold := false
## M141 (PadCursor, the card run's gamepad): `pad_pointer`: a stick moves the pointer (a menu, a turn
## fight's target), so the right stick does not aim; the aim follows the pointer.
## `pad_warps`: the right stick aims and the pointer is warped round the player to show it, so a mouse
## move (ours) does not hand the aim back to the mouse. `pad_hold`: the module rack's selector is up
## (its up / down picks a bay): the body stands still and nothing fires. All false: as before.
static var pad_pointer := false
static var pad_warps := false
static var pad_hold := false


## M93: the latch, from the shoot button's state this tick. Returns whether the press is a shot.
static func shot_allowed(down: bool, just: bool) -> bool:
	if not down:
		ui_press = false
	elif dragging_module or (just and over_hud):
		ui_press = true
	return down and not hud_drag and not ui_press


## M93: the run is gone: nothing of its HUD holds the trigger.
static func release_hud() -> void:
	over_hud = false
	dragging_module = false
	ui_press = false


func _physics_process(_delta: float) -> void:
	if chat_open:
		move = Vector2.ZERO
		fire = false
		dash_pressed = false
		jump_pressed = false
		jump_held = false
		wait_pressed = false
		switch_step = 0
		_pending_step = 0
		select_slot = -1
		open_pack_pressed = false
		reload_pressed = false
		return
	if turn_hold:
		move = Vector2.ZERO
		fire = false
		dash_pressed = false
		jump_pressed = false
		jump_held = false
		wait_pressed = false
		switch_step = 0
		_pending_step = 0
		select_slot = -1
		open_pack_pressed = false
		reload_pressed = false
		_aim_at_pointer()
		return
	move = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") if not pad_hold else Vector2.ZERO
	fire = not pad_hold and shot_allowed(Input.is_action_pressed(&"shoot"), Input.is_action_just_pressed(&"shoot"))
	dash_pressed = Input.is_action_just_pressed(&"dash")
	jump_pressed = Input.is_action_just_pressed(&"jump")
	jump_held = Input.is_action_pressed(&"jump")
	wait_pressed = Input.is_action_just_pressed(&"wait")
	var step := int(Input.is_action_just_pressed(&"weapon_next")) - int(Input.is_action_just_pressed(&"weapon_prev"))
	switch_step = _pending_step if _pending_step != 0 else step
	_pending_step = 0
	# M46: keys 1-3 pick a card of the hand, never while a panel (or anything) pauses play.
	select_slot = -1
	if not RunState.is_paused_except(&""):
		for i in SLOT_ACTIONS.size():
			if Input.is_action_just_pressed(SLOT_ACTIONS[i]):
				select_slot = i
				break
	# M50.6: the top stacked pack, never while a panel (or anything) pauses play.
	open_pack_pressed = Input.is_action_just_pressed(&"open_pack") and not RunState.is_paused_except(&"")
	# M69a: the reload (Survival's hot reload), never while a panel (or anything) pauses play.
	reload_pressed = Input.is_action_just_pressed(&"reload") and not RunState.is_paused_except(&"")
	if _wait_release:
		if fire or jump_held or Input.is_action_pressed(&"dash") or _slot_held():
			fire = false
			jump_held = false
			jump_pressed = false
			dash_pressed = false
			wait_pressed = false
			switch_step = 0
			select_slot = -1
			reload_pressed = false
		else:
			_wait_release = false
			# A digit tapped and released before this tick still reads just-pressed now.
			select_slot = -1

	_aim_at_pointer()


func _aim_at_pointer() -> void:
	var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	if stick.length() > 0.3 and not pad_pointer:
		_stick_aim_active = true
		aim_dir = stick.normalized()
	elif not _stick_aim_active:
		var parent := get_parent() as Node2D
		if parent:
			var to_mouse := parent.get_global_mouse_position() - parent.global_position
			if to_mouse.length() > 1.0:
				aim_dir = to_mouse.normalized()


func require_fresh_press() -> void:
	_wait_release = true


func _slot_held() -> bool:
	for a in SLOT_ACTIONS:
		if Input.is_action_pressed(a):
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not pad_warps:
			_stick_aim_active = false
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		# The wheel presses and releases in one frame: a physics-tick read can miss it.
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_DOWN:
				_pending_step = 1
			MOUSE_BUTTON_WHEEL_UP:
				_pending_step = -1
