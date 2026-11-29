class_name PauseMenu
extends CanvasLayer
## PLAN v9.1 1.16 (M47.3): the pause menu. Opened by the `pause` action (Esc / pad Start)
## when can_open() says so; pause reason &"menu". Menus never step the simulation: while it
## is open the bot's policy, a pick panel's lock, a hit stop, the fingerprint's pick clock,
## the speech queue and the mascot's typing are all held (_freeze), so a replay with the
## menu opened and closed hashes the same as one without it, and RunState.real_time()
## leaves its frames out.
##
## Full (Stage 2 on): Resume / Options / Restart session (confirm: "Counts as a try.") /
## Quit to title, in the Pixel UI panel once the look's `ui` group is on, neutral before.
## Raw (Stage 1 and the v6 loop): one grey monospace line, "PAUSED   [Esc] resume   [Q]
## quit to start" (Q by position: AZERTY prints A; the pad's Y quits too).
## M47.5b (PLAN v9.3 2.7, D11): before the front door the raw line also sets the window,
## the volume and less flashing (saved at once), and Q quits the game (there is no start
## screen before the door): "PAUSED   [Esc] resume   [Q] quit game   [F] fullscreen
## [-/+] volume   [L] less flashing", with the values on a second line.
##
## M50.1b (Arsenal depth design 7, Q9): under the buttons, the fusion recipes the save knows
## ("Recipes: Prism (shotgun + laser)"), hidden while it knows none. Read when the menu opens.

const LAYER := 98
const RAW_LINE := "PAUSED   [{key:pause}] resume   [%s] %s   [%s] fullscreen   [-/+] volume   [%s] less flashing"
const QUIT_GAME := "quit game"
const QUIT_START := "quit to start"
const VOLUME_STEP := 0.1
const CONFIRM_LINE := "Restart this session?\nCounts as a try."
const FADE := 0.12

signal resumed
signal quit_requested
signal restart_requested

var game: Main
var raw := false
var options: OptionsScreen

var _root: Control
var _scrim: ColorRect
var _panel: PanelContainer
var _menu: VBoxContainer
var _confirm: VBoxContainer
var _raw_label: Label
var _raw_status: Label   ## M47.5b: "fullscreen off · volume 100% · less flashing off"
var _recipes: Label
var _buttons: Array[Button] = []
var _confirm_buttons: Array[Button] = []
var _open := false


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "PauseRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)
	UiTheme.apply(_root)   # M47.4 (PLAN 1.16): neutral until a look is picked
	_scrim = ColorRect.new()
	_scrim.color = Color(Palette.SCRIM, 0.72)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_raw_label = Label.new()
	_raw_label.name = "RawLine"
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	_raw_label.add_theme_font_override(&"font", mono)
	_raw_label.add_theme_font_size_override(&"font_size", 20)
	_raw_label.add_theme_color_override(&"font_color", Palette.UI_DIM)
	var raw_box := VBoxContainer.new()
	raw_box.name = "RawBox"
	raw_box.add_theme_constant_override(&"separation", 10)
	center.add_child(raw_box)
	raw_box.add_child(_raw_label)
	_raw_status = Label.new()
	_raw_status.name = "RawStatus"
	_raw_status.add_theme_font_override(&"font", mono)
	_raw_status.add_theme_font_size_override(&"font_size", 16)
	_raw_status.add_theme_color_override(&"font_color", Color(Palette.UI_DIM, 0.7))
	_raw_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	raw_box.add_child(_raw_status)

	_panel = PanelContainer.new()
	_panel.name = "PausePanel"
	_panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(_panel)
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 28)
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	margin.add_child(column)
	var title := Label.new()
	title.name = "Title"
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 30)
	title.add_theme_color_override(&"font_color", Palette.UI_TEXT)
	column.add_child(title)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override(&"separation", 10)
	column.add_child(_menu)
	_buttons.append(_button(_menu, "Resume", close))
	_buttons.append(_button(_menu, "Options", open_options))
	_buttons.append(_button(_menu, "Restart session", ask_restart))
	_buttons.append(_button(_menu, "Quit to title", quit))
	_wrap_focus(_buttons)
	_recipes = Label.new()
	_recipes.name = "Recipes"
	_recipes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_recipes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_recipes.add_theme_font_size_override(&"font_size", 16)
	_recipes.add_theme_color_override(&"font_color", Palette.UI_SOFT)
	_recipes.visible = false
	_menu.add_child(_recipes)

	_confirm = VBoxContainer.new()
	_confirm.add_theme_constant_override(&"separation", 10)
	_confirm.visible = false
	column.add_child(_confirm)
	var ask := Label.new()
	ask.text = CONFIRM_LINE
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask.add_theme_font_size_override(&"font_size", 20)
	ask.add_theme_color_override(&"font_color", Palette.UI_SOFT)
	_confirm.add_child(ask)
	_confirm_buttons.append(_button(_confirm, "Yes, restart", restart))
	_confirm_buttons.append(_button(_confirm, "No", cancel_restart))
	_wrap_focus(_confirm_buttons)

	options = OptionsScreen.new()
	options.name = "Options"
	options.visible = false
	options.closed.connect(_on_options_closed)
	options.hud_placing.connect(_on_hud_placing)   # M62c: Options > HUD > move the pieces
	_root.add_child(options)
	_dress()
	Skins.hub.skin_changed.connect(_on_skin_changed)


func _exit_tree() -> void:
	if Skins.hub.skin_changed.is_connected(_on_skin_changed):
		Skins.hub.skin_changed.disconnect(_on_skin_changed)
	if _open:
		_freeze(false)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override(&"font_size", 20)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func _wrap_focus(list: Array[Button]) -> void:
	for i in list.size():
		var up := list[(i - 1 + list.size()) % list.size()]
		var down := list[(i + 1) % list.size()]
		list[i].focus_neighbor_top = list[i].get_path_to(up)
		list[i].focus_neighbor_bottom = list[i].get_path_to(down)
		list[i].focus_previous = list[i].focus_neighbor_top
		list[i].focus_next = list[i].focus_neighbor_bottom


## The panel and buttons in the look's UI panel when its `ui` group is on (S9, later
## sessions, F10), neutral Godot controls with Palette colours otherwise.
func _dress() -> void:
	_panel.remove_theme_stylebox_override(&"panel")
	if Skins.is_on(&"ui_panel"):
		Skins.dress_panel(_panel)
	else:
		var box := StyleBoxFlat.new()
		box.bg_color = Palette.UI_PANEL
		box.border_color = Color(1, 1, 1, 0.18)
		box.set_border_width_all(1)
		box.set_corner_radius_all(6)
		_panel.add_theme_stylebox_override(&"panel", box)
	for b in _buttons + _confirm_buttons:
		Skins.redress_button(b)


func _on_skin_changed(_skin: ArtSkin) -> void:
	_dress()


func dressed() -> bool:
	return _panel.get_theme_stylebox(&"panel") != null and Skins.is_on(&"ui_panel") \
			and _panel.get_theme_stylebox(&"panel") == Skins.current.ui_panel(false)


# --- The one rule --------------------------------------------------------------

## True when the menu may open now (PLAN 1.16): a session (or the v6 loop) whose genre is
## not over, with no debrief, stage card, report, dev session, prompt or build log up, no
## transition running, no scripted event holding the clock and B2 not resolving a turn.
## Over a pick panel and during B2's turn wait it may open.
static func allowed(g: Main) -> bool:
	if g == null or not g.is_inside_tree() or g.genre == null or g.genre.is_over():
		return false
	if g.debrief != null and g.debrief.is_open():
		return false
	if g.stage_card != null and g.stage_card.is_open():
		return false
	if g.transition != null and g.transition.busy:
		return false
	if g.event_player != null and g.event_player.clock_held():
		return false
	if RunState.is_paused_for(&"event") or RunState.is_paused_for(&"history") \
			or RunState.is_paused_for(&"dev_session") or RunState.is_paused_for(&"report"):
		return false
	# M47.5a: not during the hot-reload. M47.6a (PLAN v9.4 2.5): Esc at the play gate opens it.
	if RunState.is_paused_for(&"handoff") and not (g.host != null and (g.host.gate or g.host.auto_wait) and g.host.game == g):
		return false
	var clock := TurnClock.current()
	if clock != null and clock.in_turn():
		return false
	if g.prompt_panel != null and g.prompt_panel.is_open():
		return false
	if g.report != null and g.report.is_open():
		return false
	if g.dev_flow != null and g.dev_flow.is_open():
		return false
	return true


func can_open() -> bool:
	return not _open and allowed(game)


## The raw variant: Stage 1 and the v6 loop.
static func raw_for(session: SessionDef) -> bool:
	return session == null or session.stage <= 1


func is_open() -> bool:
	return _open


# --- Open / close --------------------------------------------------------------

func open() -> bool:
	if not can_open():
		return false
	_open = true
	raw = raw_for(RunState.session)
	RunState.set_pause(RunState.MENU, true)
	_freeze(true)
	_raw_label.visible = raw
	_raw_status.visible = raw
	_panel.visible = not raw
	_scrim.color = Color(Palette.SCRIM, 0.55 if raw else 0.72)
	_raw_label.text = raw_line(Callable(), quit_label(RunState.session))
	_raw_status.text = raw_status()
	_menu.visible = true
	_confirm.visible = false
	options.visible = false
	_recipes.text = recipes_text()
	_recipes.visible = _recipes.text != ""
	_dress()
	_root.visible = true
	_root.modulate.a = 0.0
	var tw := _root.create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_root, ^"modulate:a", 1.0, FADE)
	if not raw:
		_buttons[0].grab_focus()
	return true


## M50.1b: "Recipes: Prism (shotgun + laser)" for the recipes the save knows ("" none).
## M50.4c1: evolutions learned (same save key) go on their own "Evolutions:" line.
static func recipes_text() -> String:
	var parts: Array[String] = []
	var evos: Array[String] = []
	for id in SaveGame.recipes():
		var f := WeaponDB.get_weapon(id)
		if f == null:
			continue
		if f.is_evolution():
			evos.append("%s (%s + %s)" % [f.title, f.base, f.catalyst])
			continue
		if not f.is_fusion():
			continue
		var names: Array[String] = []
		for p in f.parents:
			names.append(String(p))
		parts.append("%s (%s)" % [f.title, " + ".join(names)])
	var lines: Array[String] = []
	if not parts.is_empty():
		lines.append("Recipes: " + ", ".join(parts))
	if not evos.is_empty():
		lines.append("Evolutions: " + ", ".join(evos))
	return "\n".join(lines)


## Resume.
func close() -> void:
	if not _open:
		return
	if options.visible:
		options.close()
	_open = false
	_root.visible = false
	_confirm.visible = false
	RunState.set_pause(RunState.MENU, false)
	_freeze(false)
	var human: HumanInput = null
	if game != null and game.player != null:
		human = game.player.get(&"input") as HumanInput
	if human != null:
		human.require_fresh_press()   # a click on Resume never fires a shot
	if game != null and game.pick_panel != null and game.pick_panel.is_open():
		var first := game.pick_panel.find_children("*", "Button", true, false)
		if not first.is_empty():
			(first[0] as Button).grab_focus()
	else:
		var focus := _root.get_viewport().gui_get_focus_owner() if _root.is_inside_tree() else null
		if focus != null:
			focus.release_focus()
	resumed.emit()


static func raw_line(to_label := Callable(), quit := QUIT_GAME) -> String:
	return InputSetup.expand_keys(RAW_LINE % [_key_name(KEY_Q, to_label), quit, _key_name(KEY_F, to_label),
			_key_name(KEY_L, to_label)], to_label)


## A key by its position (AZERTY's Q spot prints A).
static func _key_name(physical: Key, to_label: Callable) -> String:
	var k: Key = InputSetup.layout_label(physical) if not to_label.is_valid() else to_label.call(physical)
	if k == KEY_NONE:
		k = physical
	return OS.get_keycode_string(k)


## M47.5b: what Q says: "quit game" in a campaign session before the front door (it quits
## the app), "quit to start" in the v6 loop and from the door on.
static func quit_label(session: SessionDef) -> String:
	return QUIT_GAME if Main.quit_target(session) == Main.QUIT_GAME else QUIT_START


## "fullscreen off · volume 100% · less flashing off".
static func raw_status() -> String:
	return "fullscreen %s · volume %d%% · less flashing %s" % ["on" if int(Settings.get_value("window_mode")) == 1 else "off",
			roundi(float(Settings.get_value("vol_master")) * 100.0), "on" if SaveGame.reduce_flashing() else "off"]


## M47.5b (D11): the raw line's own keys, by position. F: fullscreen on / off; - / +: the
## master volume by VOLUME_STEP; L: less flashing. Each is written to the save at once.
## True when the event was one of them.
func raw_option(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	match k.physical_keycode:
		KEY_F:
			Settings.set_value("window_mode", 0 if int(Settings.get_value("window_mode")) == 1 else 1)
		KEY_L:
			Settings.set_value("reduce_flashing", not SaveGame.reduce_flashing())
		_:
			var step := volume_step(k)
			if step == 0:
				return false
			Settings.set_value("vol_master", clampf(float(Settings.get_value("vol_master")) + step * VOLUME_STEP, 0.0, 1.0))
	Settings.commit()
	_raw_status.text = raw_status()
	return true


## -1 / +1 / 0: the volume keys. M47.5b review: by the character typed ("-", "+", "=", so
## AZERTY's "-" on the 6 key works) or the keypad, and by the US position as before.
static func volume_step(k: InputEventKey) -> int:
	if k.unicode == 45 or k.keycode == KEY_MINUS or k.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		return -1
	if k.unicode in [43, 61] or k.keycode in [KEY_PLUS, KEY_EQUAL] or k.physical_keycode in [KEY_EQUAL, KEY_KP_ADD]:
		return 1
	return 0


## Everything the menu holds while it is open (and lets go on close).
func _freeze(on: bool) -> void:
	if game == null:
		return
	if game.feedback != null:
		game.feedback.hold(on)
	if game.path_runner != null and game.path_runner.fp != null:
		game.path_runner.fp.hold(on)
	if game.session_runner != null:
		game.session_runner.hold_speech(on)
	if game.mascot != null:
		game.mascot.hold(on)


func open_options() -> void:
	if raw or not _open:
		return
	_panel.visible = false
	options.open()


## M62c (PLAN v10 0.10.7): the menu closes and the placing screen opens over the game.
func _on_hud_placing() -> void:
	var setup := options.hud_setup()
	close()
	if setup != null:
		setup.call(&"edit")


func _on_options_closed() -> void:
	if not _open:
		return
	_panel.visible = true
	_buttons[1].grab_focus()


func ask_restart() -> void:
	if raw or not _open:
		return
	_menu.visible = false
	_confirm.visible = true
	_confirm_buttons[1].grab_focus()


func cancel_restart() -> void:
	_confirm.visible = false
	_menu.visible = true
	_buttons[2].grab_focus()


## "Yes, restart": the debrief's Retry from here (one attempt, one telemetry line, a reload).
func restart() -> void:
	if not _open or raw:
		return
	_leave()
	restart_requested.emit()
	if game != null:
		game.menu_restart()


## Quit to title (raw: quit to start). The save is untouched: Continue replays the session.
func quit() -> void:
	if not _open:
		return
	_leave()
	quit_requested.emit()
	if game != null:
		game.menu_quit()


func _leave() -> void:
	if options.visible:
		options.close()
	_open = false
	_root.visible = false
	_freeze(false)
	RunState.set_pause(RunState.MENU, false)


# --- Input ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _open:
		get_viewport().set_input_as_handled()   # nothing under the menu hears a key
		return
	if event.is_action_pressed(&"pause") and can_open():
		open()
		get_viewport().set_input_as_handled()
	# Refused: not consumed, so the build log still closes on Esc.


func _input(event: InputEvent) -> void:
	if not _open or event is InputEventMouseMotion:
		return
	var back := event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")
	if raw:
		if back:
			close()
		elif _raw_quit(event):
			quit()
		else:
			raw_option(event)
		get_viewport().set_input_as_handled()
		return
	if options.visible:
		return   # OptionsScreen takes its own keys (it is under this node: it hears them first)
	if back:
		if _confirm.visible:
			cancel_restart()
		else:
			close()
		get_viewport().set_input_as_handled()
		return
	if _gui_event(event):
		return   # the buttons' navigation and clicks
	get_viewport().set_input_as_handled()


static func _raw_quit(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_Q:
		return true
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index == JOY_BUTTON_Y


const GUI_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept",
		&"ui_select", &"ui_focus_next", &"ui_focus_prev"]


static func _gui_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return true
	for a in GUI_ACTIONS:
		if event.is_action(a):
			return true
	return false
