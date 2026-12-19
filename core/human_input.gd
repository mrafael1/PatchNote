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
## Mobile Port Phase 1 (TouchControls): `touch`: the thumbs play (the aim is the touch aim stick's
## alone; a finger's emulated mouse never aims). `drawer_open`: the module tower's drawer is out over
## the room: the body stands still and nothing fires, as under pad_hold. Both false on a desktop.
static var touch := false
static var drawer_open := false


## Mobile (owner 2026-12-19): the aim stick's middle is held with nothing in reach to take
## (TouchControls sets it): the aim goes to the nearest enemy by itself.
static var touch_auto := false
## Mobile: no enemy lives in the room (TouchControls sets it): the body faces the way it walks.
static var touch_calm := false


## The unit direction from `body` to the enemy a held aim-stick middle shoots at: the nearest live,
## targetable one with a clear line; all behind cover: the nearest of them. ZERO: no enemy (the body
## keeps its facing). A Swarm ally is no target. A human's thumb only: no RNG, never in a hashed run.
static func auto_target(body: Node2D) -> Vector2:
	if body == null or not body.is_inside_tree():
		return Vector2.ZERO
	var from := body.global_position
	var clear := Vector2.ZERO
	var clear_d := INF
	var any := Vector2.ZERO
	var any_d := INF
	for e in body.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or not EnemyCommon.targetable(n) or not n.visible or n.has_meta(&"card_ally"):
			continue
		var to := n.global_position - from
		var d := to.length_squared()
		if d < 1.0:
			continue
		if d < any_d:
			any_d = d
			any = to
		if d < clear_d and not EnemyCommon.ray_hits_world(body, from, n.global_position):
			clear_d = d
			clear = to
	var best := clear if clear != Vector2.ZERO else any
	return best.normalized() if best != Vector2.ZERO else Vector2.ZERO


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
	drawer_open = false
	touch_auto = false
	touch_calm = false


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
	var hold := pad_hold or drawer_open
	move = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") if not hold else Vector2.ZERO
	if touch:
		# A phone: `shoot` is the aim stick's alone (the mouse buttons left it, InputSetup.touch_mode), so
		# the mouse's HUD latches do not apply: the emulated pointer is wherever a finger last tapped,
		# and a stale spot on the rack would swallow every shot.
		fire = not hold and Input.is_action_pressed(&"shoot")
	else:
		fire = not hold and shot_allowed(Input.is_action_pressed(&"shoot"), Input.is_action_just_pressed(&"shoot"))
	dash_pressed = Input.is_action_just_pressed(&"dash") and not drawer_open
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
		aim_dir = assisted(stick.normalized(), get_parent() as Node2D)
	elif touch and touch_auto:
		# Mobile: a thumb rests on the aim stick's middle: the nearest enemy is the aim (none: the facing).
		var to := auto_target(get_parent() as Node2D)
		if to != Vector2.ZERO:
			_stick_aim_active = true
			aim_dir = to
	elif touch and touch_calm and move.length() > 0.25:
		# Mobile, out of a fight: the body looks where the left stick walks it (owner 2026-12-19).
		_stick_aim_active = true
		aim_dir = move.normalized()
	elif not _stick_aim_active and not touch:
		var parent := get_parent() as Node2D
		if parent:
			var to_mouse := pointer_world(parent) - parent.global_position
			if to_mouse.length() > 1.0:
				aim_dir = to_mouse.normalized()


## M149 review: the pointer in the world as if the camera stood still: its offset (only the shakes
## and kicks: a shot's recoil, a hurt, a kill...) moves the view, never the aim.
static func pointer_world(on: CanvasItem) -> Vector2:
	var cam := on.get_viewport().get_camera_2d()
	return on.get_global_mouse_position() - (cam.offset if cam != null else Vector2.ZERO)


## M141.1 (owner 2026-12-15: "a subtle magnetism cone (3-5 degrees) for ranged weapons on twin-stick
## controllers, disabled automatically for mouse"): the right stick's aim leans onto the enemy it
## nearly points at. Only the stick's aim reaches here (a mouse move clears _stick_aim_active), only
## with a gun in hand (the Katana's blade swings where the stick says), only with the CONTROLLER
## page's AIM ASSIST on. A human's input only: no RNG, no bot or hashed run ever has a pad.
const ASSIST_DEG := 4.0                     ## the cone's half angle
const ASSIST_RANGE := 16.0 * Tuning.TILE    ## an enemy farther than this is never pulled to
## AIM ASSIST (the setting, through InputSetup.apply_pad); tests set it.
static var assist_on := true


## `dir` (unit) leaned onto the spot in `spots` (world px) nearest to its line within ASSIST_DEG of it
## and ASSIST_RANGE of `from`, all the way: past the cone's edge the aim is the stick's again.
## A tie goes to the nearer spot. `dir` itself when none is in the cone.
static func magnet(dir: Vector2, from: Vector2, spots: Array[Vector2]) -> Vector2:
	var best := dir
	var best_a := deg_to_rad(ASSIST_DEG)
	var best_d := INF
	for p in spots:
		var to := p - from
		var d := to.length()
		if d < 1.0 or d > ASSIST_RANGE:
			continue
		var a := absf(dir.angle_to(to))
		if a < best_a - 0.0001 or (absf(a - best_a) <= 0.0001 and d < best_d):
			best_a = a
			best_d = d
			best = to / d
	return best


## The stick's aim `dir` for `body` (the player) after AIM ASSIST: magnet() over the live enemies
## when the setting is on and the weapon in hand shoots (not the Katana's blade, which swings).
## PadCursor's reticle shows the same aim (QUANTIZE's held beats aim where the reticle is).
static func assisted(dir: Vector2, body: Node2D) -> Vector2:
	if not assist_on or body == null or not body.is_inside_tree():
		return dir
	var lo := body.get(&"loadout") as Loadout
	var w := lo.current() if lo != null else null
	if w != null and w.def != null and String(w.def.id) == "katana":
		return dir
	var spots: Array[Vector2] = []
	for e in body.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n != null and is_instance_valid(n) and not n.is_queued_for_deletion() and n.visible:
			spots.append(n.global_position)
	return magnet(dir, body.global_position, spots)


func require_fresh_press() -> void:
	_wait_release = true


func _slot_held() -> bool:
	for a in SLOT_ACTIONS:
		if Input.is_action_pressed(a):
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not pad_warps and not touch:
			_stick_aim_active = false
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		# The wheel presses and releases in one frame: a physics-tick read can miss it.
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_DOWN:
				_pending_step = 1
			MOUSE_BUTTON_WHEEL_UP:
				_pending_step = -1
