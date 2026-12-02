class_name CabinetFrame
extends RailFrame
## M48.6a: the cabinet, the Pixel look's UI (PLAN 0.9.2; the owner-approved pixel mockup). It
## takes the version rail's place whenever the look's `ui` group is on and no stage card is up
## (RailFrame.wanted: S9's `skin ui` reveal, or --look=pixel / F10): one arcade cabinet holds
## the game, with a marquee over the screen (stage, session and title on the left, the path's
## name in the centre, the version plate on the right), the screen's bezel and CRT glass, and
## a deck under it; the dev-chat stands beside it. No bulbs, no game name.
##
## M48.6a is the frame only, and the game stays fully playable in it: the rail's own pieces
## live on inside (RailFrame's modules and body, which this class inherits and lays out
## through CabinetLayout): the path's modules dock in the deck, the AI's body sits in the
## deck's camera box. They are restyled one by one in M48.6d-f. The rail's version track is
## gone: the marquee's plate shows the version. M48.6b: KILLS / HP / DASH are on the player
## and on the view's corner plate, and the host's caption stands beside its camera (see below).
## M48.6c: the chat column is one pixel dev-chat (CabinetChatView, drawn from the terminal's
## rows; CabinetChat dresses the terminal); the rail's paper log and its reply box are not
## built here.
## M48.6d: Arcade's hand and package are the Arcade dock in the deck (CabinetDock), and a pack
## opens on the pack stage over the view (CabinetPacks): every stacked pack on one press.
## M48.6e: Auto's dock, XP bar and level-ups. M48.6f: Survival's dock (CabinetSurvivalDock) and
## its pickups flying in (CabinetPickups); the rounds over the head are the player HUD's. Every
## path has its dock now, so the cabinet builds no rail module at all (`modules` is null).
##
## Drawn from CabinetArt (the mockup's frames kit, grid for grid) on one pixel grid: 3 screen
## px per art px at 1600x900; the cabinet fills the window, so the art px is whole only where
## a snap is cheap (CabinetLayout.scale_for).
## Presentation only: it reads the game through RailState and never writes it, draws no RNG,
## reads no Tuning and no rules. What moves by itself: the REC dot's blink, the caption's
## typing and caret, the plate's bump and the low-HP heart beat, each still or steady under
## reduce flashing.

## The CRT glass over the game view: scanlines, the glare streak, the dithered corners. A
## child of the host right over the view (the frame itself sits under the game).
var glass: Control

## M48.6b: the view's HUD and the host. The corner plate (the bugs or the time left) is a child
## of the host over the glass; the caption (every line the AI says, with the mood plate) is
## drawn in the deck beside the camera; the hearts and the dash ring are a Node2D this frame
## adds to the live player. KILLS / HP / DASH have no module in the deck any more.
const Caption := preload("res://ui/cabinet/cabinet_caption.gd")
const Plate := preload("res://ui/cabinet/cabinet_plate.gd")
const PlayerHud := preload("res://ui/cabinet/cabinet_player_hud.gd")
var cap_box: Control
var plate: Control
var player_hud: Node2D
## M62b (PLAN v10 0.10.3, "HUD styles"): the CORNER PLATE style's hearts and dash plates (a child
## of the host over the view, beside the count's plate) and the PANEL style's vitals panel (a child
## of the frame, in the deck). HudStyle says which pieces show where; a change of style relayouts
## the deck (the panel takes width from the caption).
const Corners := preload("res://ui/cabinet/cabinet_corners.gd")
const Vitals := preload("res://ui/cabinet/cabinet_vitals.gd")
var corners: Control
var vitals: Control
## M64.16 (owner: the chat does not slide out for each choice): an ask's chat propositions as buttons
## in the game view while the chat is on its tab (a child of the host over the view).
const ViewAsks := preload("res://ui/cabinet/view_asks.gd")
var view_asks: Control
var _hud_panel := false   ## the layout was made with the vitals panel
## M62c (PLAN v10 0.10.7): what the layout was made for (the AI's layout, the panel, the dock in
## the side column, the genre's strip); a change relayouts. And the placing screen (HudSetup), a
## child of the host over everything.
const Setup := preload("res://ui/cabinet/hud_setup.gd")
const STRIP_INSET := 6    ## art px between a strip and the view's edges
var setup: Control
var _layout_key := ""
## M64.15: the genre the slot previews (&"": none; a RailState path kind) and the game's real one.
var preview_kind: StringName = &""
var live_kind: StringName = &""

## M64.3 (PLAN v10.1 0.11.1 decision 4, P2): the game HUD's transform. On a layout pick every part
## of the HUD moves into its new shape and place, one after the other, from where it was (the flat
## dev desktop's windows the first time, the old layout on a rework): MORPH_PARTS in order, each
## MORPH_PART_S long, MORPH_STEP_S after the one before. Coming from the desktop, a part not started
## yet is not drawn and the desktop stays under the cabinet until the chat (the last part) has come
## over; the terminal keeps its flat dress until then. Reduce flashing: no transform (the frame's
## short fade, as before). Presentation only, real time.
const MORPH_PARTS: Array[StringName] = [&"marquee", &"view", &"band", &"camera", &"chat"]
const MORPH_STEP_S := 0.45
const MORPH_PART_S := 0.6
var _morph_from := {}
var _morph_t := -1.0
var _morph_flat := false
var _morph_dressed := false
var _morph_docked := false
## M64.13 (owner: the AI's seat pops its border): a drop on a seat is a short pop (every part at once,
## POP_S, a little overshoot) instead of the part-by-part transform. `unseated`: P2 has not seated the
## AI yet: the layout is CabinetLayout.NONE (the view under the marquee, no band, no column).
const POP_S := 0.4
var _morph_pop := false
var unseated := false

## M48.6c: the dev-chat in the chat column (the header, the build log, the messages, the reply
## pills, the input line) and the terminal's dresser that hands it the rows.
const ChatDress := preload("res://ui/cabinet/cabinet_chat.gd")
const ChatView := preload("res://ui/cabinet/cabinet_chat_view.gd")
var chat_view: Control

## M48.6d: the Arcade dock in the deck (a child of the frame) and the pack stage (a child of the
## host over the glass and the plate: it also draws the flights down to the dock).
var dock: CabinetDock
var packs: CabinetPacks

## M48.6e: Auto's dock in the deck (a child of the frame, in the Arcade dock's place), its XP bar
## on the view's bottom edge and its level-up stage (children of the host over the glass).
var auto_dock: CabinetAutoDock
var xp: CabinetXp
var levels: CabinetLevels

## M48.6f: Survival's dock in the deck (a child of the frame, in the other docks' place) and the
## pickups' flights into it (a child of the host over the glass). With all three docks in place
## the cabinet builds no rail module (_build_modules: `modules` stays null).
var survival_dock: CabinetSurvivalDock
var pickups: CabinetPickups

## M64.10 (PLAN v10.5 0.15.4 item 5, the chat tab mockup): the chat is a slide-out tab. While the
## game plays it is closed to the slim tab on the window's right edge (the cabinet takes the width);
## it slides open (CabinetLayout.CHAT, 30% of the screen) while the AI asks (an ask's cards or its
## buttons, a debrief's options, the play gate), while the player talks (Enter), or after a click on
## the tab (`pinned`: a click on the view, Enter or an ask's end closes it), and slides closed when
## play resumes. It keeps the whole log. SLIDE_S long, eased; instant under reduce flashing. The tab
## counts the AI's lines said while it was closed (`unread`). Presentation only, real time.
const SLIDE_S := 0.22
var chat_k := 0.0       ## the slide now: 0 closed (the tab), 1 open
const HANDLE_H := 60.0   ## M64.11: the close arrow's tab, design px tall
const HANDLE_Y := 120.0  ## and its top under the chat's top
var pinned := false     ## the tab was clicked open
## M64.11 (owner): the open chat's close arrow (or the tab clicked again) shut it during an ask; it
## stays shut until that ask ends or the tab opens it again.
var dismissed := false
var unread := 0         ## lines the AI said while the chat was closed
var tab: Control
var _asked := false     ## an ask held the chat open last frame (its end clears the pin)


## The tab on the right edge: a click opens the chat (and its input, where talking is allowed).
class ChatTab:
	extends Control
	var frame: Node

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			frame.call(&"tab_pressed")
			accept_event()

	func _draw() -> void:
		frame.call(&"draw_tab", self)


## M48.6f: no rail module in the cabinet (the HUD is on the view, the paths have their docks).
func _build_modules() -> void:
	modules = null


## The cabinet's chat in place of the rail's (no drawing layer behind the rows, no reply box).
func _build_chat() -> void:
	chat = ChatDress.new(self)
	chat_view = ChatView.new()
	chat_view.name = "Chat"
	chat_view.set(&"frame", self)
	chat_view.top_level = true   # M64.11 (owner): the open chat lies over the view and what is on it
	add_child(chat_view)


func _place_chat(l: Dictionary) -> void:
	chat_view.call(&"place", l.chat)
	_place_tab(l)
	_place_asks(l)


## M64.11 (owner: the open chat overlays the view): an ask's cards, its CONFIRM and its hint lay out
## in the part of the view the chat leaves uncovered (the game's ChoiceRow is told the covered share
## of the view's width; the pack stage reads `open_view` itself).
func _place_asks(l: Dictionary) -> void:
	if game == null or not is_instance_valid(game):
		return
	var row: Variant = game.get(&"choice_row")
	if row == null or not is_instance_valid(row):
		return
	var v: Rect2 = l.get("view", Rect2())
	var open: Rect2 = l.get("open_view", v)
	var cover := 0.0 if v.size.x <= 0.0 else clampf((v.end.x - open.end.x) / v.size.x, 0.0, 1.0)
	(row as ChoiceRow).set_cover(cover if on else 0.0)
	var cart: Variant = game.get(&"cartridge_pick")   # M64.16: the loose pieces and the cartridge too
	if cart != null and is_instance_valid(cart):
		(cart as CartridgePick).set_cover(cover if on else 0.0)


## M64.11: the open chat, an ask's cards or a pack stage is up: the AI's bubble on the arena hides
## (the owner saw it over the enemies' cards and CONFIRM; the chat shows the same line).
func bubble_blocked() -> bool:
	if chat_open():
		return true
	if packs != null and is_instance_valid(packs) and (packs.active or packs.showing()):
		return true
	if game == null or not is_instance_valid(game):
		return false
	var row: Variant = game.get(&"choice_row")
	return row != null and is_instance_valid(row) and (row as ChoiceRow).is_open()


func _exit_tree() -> void:
	super()
	for n: Node in [glass, plate, corners, player_hud, packs, xp, levels, pickups, setup, cap_box, view_asks]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	for d: Node in [dock, survival_dock]:   # M62c: a strip's dock is the host's child
		if d != null and is_instance_valid(d) and d.get_parent() != self:
			d.queue_free()


var _binding: Node = null   # the game a bind() is moving to (see unbind)


func set_on(want: bool) -> void:
	if want:
		_ensure_parts()
	elif Skins.ui_waiting():
		# M64.2 (PLAN v10.1 0.11.1 decision 4): the look landed without the game HUD. The cabinet
		# stays off, but its HUD setup is there to ask the layout on the flat desktop; the answer
		# lands the frame (HudSetup.pick_layout -> Skins.land_ui).
		_ensure_setup()
		setup.call(&"bind", host.get(&"game"))
	elif setup != null and is_instance_valid(setup):
		setup.call(&"close")   # M62c: the cabinet goes: nothing of it keeps asking
	super(want)
	if on:
		_ensure_glass()
	if glass != null and is_instance_valid(glass):
		glass.visible = on
		glass.queue_redraw()
	if plate != null and is_instance_valid(plate):
		_place_plate()
		plate.call(&"note")
	if corners != null and is_instance_valid(corners):
		_place_plate()
	if packs != null and is_instance_valid(packs):
		packs.visible = on
	if levels != null and is_instance_valid(levels):
		levels.visible = on
	if cap_box != null and is_instance_valid(cap_box):   # M64.10: the host's child now (over the view)
		cap_box.visible = on
	if not on:
		chat_k = 0.0
		pinned = false
	_bind_packs()


## The caption (M64.10: the AI's bubble on the arena, a child of the host over the view) and the
## corner plate (a child of the host, over the view), built on first need; the caption hears every
## line the terminal says (and the tab counts them while the chat is closed).
func _ensure_parts() -> void:
	if cap_box == null or not is_instance_valid(cap_box):
		cap_box = Caption.new()
		cap_box.name = "Caption"
		cap_box.set(&"frame", self)
		host.add_child(cap_box)
		var t: Node = host.get(&"terminal")
		if t != null and t.has_signal(&"said"):
			t.connect(&"said", cap_box.say)
			if not t.is_connected(&"said", _on_said):
				t.connect(&"said", _on_said)
		_order_over_view()
	if tab == null:
		tab = ChatTab.new()
		tab.name = "ChatTab"
		tab.set(&"frame", self)
		tab.top_level = true   # M64.11: over the view too (the cabinet reaches it)
		add_child(tab)
	if dock == null:
		dock = CabinetDock.new()
		dock.name = "Dock"
		dock.frame = self
		dock.visible = false
		add_child(dock)
	if auto_dock == null:
		auto_dock = CabinetAutoDock.new()
		auto_dock.name = "AutoDock"
		auto_dock.frame = self
		auto_dock.visible = false
		add_child(auto_dock)
	if survival_dock == null:
		survival_dock = CabinetSurvivalDock.new()
		survival_dock.name = "SurvivalDock"
		survival_dock.frame = self
		survival_dock.visible = false
		add_child(survival_dock)
	if vitals == null or not is_instance_valid(vitals):
		vitals = Vitals.new()
		vitals.name = "Vitals"
		vitals.set(&"frame", self)
		vitals.visible = false
		add_child(vitals)
	var fresh := false
	if corners == null or not is_instance_valid(corners):
		corners = Corners.new()
		corners.name = "CabinetCorners"
		corners.set(&"frame", self)
		corners.visible = false
		host.add_child(corners)
		fresh = true
	if plate == null or not is_instance_valid(plate):
		plate = Plate.new()
		plate.name = "CabinetPlate"
		plate.set(&"frame", self)
		plate.visible = false
		host.add_child(plate)
		fresh = true
	if packs == null or not is_instance_valid(packs):
		packs = CabinetPacks.new()
		packs.name = "CabinetPacks"
		packs.frame = self
		host.add_child(packs)
		fresh = true
	if xp == null or not is_instance_valid(xp):
		xp = CabinetXp.new()
		xp.name = "CabinetXp"
		xp.frame = self
		xp.visible = false
		xp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.add_child(xp)
		fresh = true
	if levels == null or not is_instance_valid(levels):
		levels = CabinetLevels.new()
		levels.name = "CabinetLevels"
		levels.frame = self
		host.add_child(levels)
		fresh = true
	if pickups == null or not is_instance_valid(pickups):
		pickups = CabinetPickups.new()
		pickups.name = "CabinetPickups"
		pickups.frame = self
		pickups.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.add_child(pickups)
		fresh = true
	if view_asks == null or not is_instance_valid(view_asks):
		view_asks = ViewAsks.new()
		view_asks.name = "ViewAsks"
		view_asks.set(&"frame", self)
		view_asks.visible = false
		host.add_child(view_asks)
		fresh = true
	_ensure_setup()
	if fresh:
		_order_over_view()


func _ensure_setup() -> void:
	if setup == null or not is_instance_valid(setup):
		setup = Setup.new()
		setup.name = "HudSetup"
		setup.set(&"frame", self)
		host.add_child(setup)   # over everything of the host (it holds the screen while it asks)


## The glass right over the game view, the corner plate over the glass (both under the glitch
## and the fade).
func _order_over_view() -> void:
	var v: Node = host.get(&"view")
	if v == null:
		return
	var at := v.get_index() + 1
	# M48.6e: the XP bar under the plate, the level stage last. M62c: a dock shown as a strip is
	# the host's child (over the view), right over the XP bar.
	for n: Node in [glass, xp, dock, survival_dock, plate, corners, cap_box, pickups, packs, levels, view_asks]:
		if n != null and is_instance_valid(n) and n.get_parent() == host:
			host.move_child(n, at)
			at = n.get_index() + 1


func _place_plate() -> void:
	if plate == null or not is_instance_valid(plate) or not layout.has("view"):
		return
	var v: Rect2 = layout.view
	plate.position = v.position
	plate.size = v.size
	plate.queue_redraw()
	if corners != null and is_instance_valid(corners):   # M62b: the other corners, over the same view
		corners.position = v.position
		corners.size = v.size
		corners.queue_redraw()


## M62c: the placing screen follows the live game (its asks and its HUD landing).
func bind(g: Node) -> void:
	_binding = g
	super(g)
	_binding = null
	if setup != null and is_instance_valid(setup):
		setup.call(&"bind", game)


func unbind() -> void:
	super()
	# M64.2: the setup may already follow this game (bound early, the cabinet off, to ask the
	# layout on the flat desktop): the frame landing mid-question must not reset it.
	if setup != null and is_instance_valid(setup) and (_binding == null or setup.get(&"game") != _binding):
		setup.call(&"bind", null)


## Docked (the cabinet shows on a live game): the rail's docking, and the floating bubble goes
## (the caption shows the lines) and the player gets its hearts and dash ring. Undocked: back.
func _dock_now(docked: bool) -> void:
	super._dock(docked)
	if game == null or not is_instance_valid(game):
		return
	var mascot: Node = game.get(&"mascot")
	if mascot != null and mascot.has_method(&"set_captioned"):
		mascot.call(&"set_captioned", docked)
	if docked:
		_ensure_player_hud()
	elif player_hud != null and is_instance_valid(player_hud):
		player_hud.queue_free()
		player_hud = null


## The hearts and the ring ride the live player (a new player gets a new one).
func _ensure_player_hud() -> void:
	var p: Variant = game.get(&"player") if game != null and is_instance_valid(game) else null
	if p == null or not is_instance_valid(p) or not (p is Node2D):
		return
	if player_hud != null and is_instance_valid(player_hud) and player_hud.get_parent() == p:
		return
	if player_hud != null and is_instance_valid(player_hud):
		player_hud.queue_free()
	player_hud = PlayerHud.new()
	player_hud.name = "CabinetPlayerHud"
	player_hud.set(&"frame", self)
	(p as Node).add_child(player_hud)


## Every frame while on (RailFrame._process) and on demand: the reading, then the plate and
## the player's HUD follow it.
func refresh() -> void:
	super()
	# M64.15 (owner: the genre's slot is placed before the genres are tried): with no genre live, the
	# slot previews one genre's pieces from a sample reading (HudSetup sets preview_kind).
	live_kind = snap.get("path", {}).get("kind", &"")
	if preview_kind != &"" and live_kind == &"" and on:
		snap["path"] = GenrePreview.path(preview_kind)
	if on:
		_ensure_player_hud()
		if layout_key() != _layout_key:   # M62b / M62c: the panel, the layout, the genre's place
			host.call(&"relayout")
		_place_docks()
	if plate != null and is_instance_valid(plate):
		plate.call(&"note")
	_bind_packs()


## The pack stage (M48.6e: and the level stage) follows the live game's pick panel (made on the
## path's first use; none between sessions or while the cabinet is off).
func _bind_packs() -> void:
	var p: Variant = game.get(&"pick_panel") if on and game != null and is_instance_valid(game) else null
	var panel: PickPanel = p as PickPanel if p != null and is_instance_valid(p) else null
	if packs != null and is_instance_valid(packs):
		packs.bind(panel)
	if levels != null and is_instance_valid(levels):
		levels.bind(panel)


func _ensure_glass() -> void:
	if glass != null and is_instance_valid(glass):
		return
	glass = Control.new()
	glass.name = "CabinetGlass"
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.process_mode = Node.PROCESS_MODE_ALWAYS
	glass.draw.connect(_draw_glass)
	host.add_child(glass)
	_order_over_view()   # over the game, under the plate, the pack stage, the glitch and the fade
	_place_glass()


func _place_glass() -> void:
	if glass == null or not is_instance_valid(glass) or not layout.has("view"):
		return
	var v: Rect2 = layout.view
	glass.position = v.position
	glass.size = v.size
	glass.queue_redraw()


func layout_for(window: Vector2) -> Dictionary:
	_hud_panel = panel_used()
	_layout_key = layout_key()
	var l := CabinetLayout.layout_for(window, _hud_panel, CabinetLayout.NONE if unseated else HudStyle.layout(), column_dock(), slide_k(),
			hp_room(), panel_pieces())
	# M64.10: on BOTTOM the bubble sits over the genre's strip (the hand, the gun, the XP bar).
	var lift := strip_room() * float(l.art) if l.layout == HudStyle.BOTTOM else 0.0
	if lift > 0.0:
		l.cap = Rect2((l.cap as Rect2).position - Vector2(0, lift), (l.cap as Rect2).size)
		l.mood = Vector2(l.mood) - Vector2(0, lift)
	return morph_layout(l) if morphing() else l


## M64.10: how far the genre's strip on the view's bottom edge rises, in art px (0: no strip).
func strip_room() -> float:
	if path_kind() == &"" or not genre_strip():
		return 0.0
	match path_kind():
		&"hand":
			return CabinetDock.SLOT_H + STRIP_INSET + 4.0
		&"ammo":
			return CabinetSurvivalDock.H + STRIP_INSET + 4.0
		&"items":
			# M64.16 (owner): on the bottom band the XP bar starts right of the bubble: it never lifts it.
			return 0.0 if HudStyle.layout() == HudStyle.BOTTOM else 216.0 - CabinetXp.BAR.position.y + CabinetXp.HINT_ROOM
	return 0.0


# --- M64.3 (PLAN v10.1 0.11.1 decision 4): the game HUD's transform -------------------------------

## Starts the transform from the layout the host shows now (call it before the layout changes or the
## frame lands). False (nothing starts) under reduce flashing or with nothing laid out yet.
func begin_morph() -> bool:
	_morph_t = -1.0
	_morph_pop = false
	var from: Variant = host.get(&"layout") if host != null else null
	if SaveGame.reduce_flashing() or not (from is Dictionary) or not (from as Dictionary).has("game"):
		return false
	_morph_from = (from as Dictionary).duplicate()
	_morph_flat = not on or not _morph_from.get("cabinet", false)
	_morph_dressed = not _morph_flat
	_morph_docked = not _morph_flat
	_morph_t = 0.0
	return true


## M64.13: the border pops in where the AI was dropped (`cam`: the camera's box at the drop, window px:
## the camera flies from there into its seat). False under reduce flashing (the layout just changes).
func begin_pop(cam := Rect2()) -> bool:
	if not begin_morph():
		return false
	_morph_pop = true
	if cam.size.x > 0.0:
		_morph_from.host = cam
	return true


## The running transform's length (the pop's or the part-by-part one's).
func morph_len() -> float:
	return POP_S if _morph_pop else morph_s()


func morphing() -> bool:
	return _morph_t >= 0.0


## The transform's length in seconds.
static func morph_s() -> float:
	return MORPH_STEP_S * (MORPH_PARTS.size() - 1) + MORPH_PART_S


## Part `part`'s progress, 0 (not started) to 1 (in place), eased; 1 with no transform.
func morph_k(part: StringName) -> float:
	if not morphing():
		return 1.0
	if _morph_pop:   # every part at once, easing out past the mark and back (a pop)
		var p := clampf(_morph_t / POP_S, 0.0, 1.0) - 1.0
		return 1.0 + 2.70158 * p * p * p + 1.70158 * p * p
	var i := MORPH_PARTS.find(part)
	var k := clampf((_morph_t - MORPH_STEP_S * i) / MORPH_PART_S, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)


## Part `part` has started moving (from the desktop, a part not started is not drawn).
func morph_started(part: StringName) -> bool:
	return not morphing() or not _morph_flat or _morph_t >= MORPH_STEP_S * MORPH_PARTS.find(part)


static func _round_rect(r: Rect2) -> Rect2:
	return Rect2(r.position.round(), r.size.round())


static func _lerp_rect(a: Rect2, b: Rect2, k: float) -> Rect2:
	return Rect2(a.position.lerp(b.position, k), a.size.lerp(b.size, k)).abs()


## The target layout `to` with every part at its point of the transform.
func morph_layout(to: Dictionary) -> Dictionary:
	var l := to.duplicate()
	var f := _morph_from
	var fg: Rect2 = f.get("game", to.view)
	var gw: Rect2 = f.get("game_window", fg) if _morph_flat else f.get("frame", fg)
	# The marquee and the cabinet's body: from the desktop's game window (its title bar).
	var k := morph_k(&"marquee")
	var mq_from: Rect2 = Rect2(gw.position, Vector2(gw.size.x, (to.marquee as Rect2).size.y)) if _morph_flat else f.get("marquee", to.marquee)
	l.marquee = _lerp_rect(mq_from, to.marquee, k)
	l.frame = _lerp_rect(gw if _morph_flat else f.get("frame", to.frame), to.frame, k)
	# The view's border and the game view in it.
	k = morph_k(&"view")
	var v_from: Rect2 = fg if _morph_flat else f.get("view", fg)
	l.view = _round_rect(_lerp_rect(v_from, to.view, k))
	l.game = l.view
	l.k = (l.game as Rect2).size.y / 720.0
	l.plate = ((l.view as Rect2).position + (Vector2(to.plate) - (to.view as Rect2).position)).round()
	# The band (or the column's host card and panel card), with what sits in it.
	k = morph_k(&"band")
	var d_to: Rect2 = to.deck
	var d_from: Rect2 = f.get("deck", d_to)
	if _morph_flat:
		var cw: Rect2 = f.get("chat_window", fg)
		match to.get("layout", &"bottom"):
			&"top":
				d_from = Rect2(Vector2(fg.position.x, gw.position.y), Vector2(fg.size.x, d_to.size.y))
			&"side":
				d_from = Rect2(cw.position, Vector2(cw.size.x, d_to.size.y))
			_:
				d_from = Rect2(Vector2(fg.position.x, fg.end.y - d_to.size.y), Vector2(fg.size.x, d_to.size.y))
	elif f.get("layout", &"") == CabinetLayout.NONE:
		d_from = Rect2(d_to.position + pop_offset(to), d_to.size)   # M64.13: the border grows in from its edge
	l.deck = _lerp_rect(d_from, d_to, k)
	var off: Vector2 = (l.deck as Rect2).position - d_to.position
	for key: String in ["vitals", "pdeck", "column"]:
		if l.has(key):
			var r: Rect2 = l[key]
			l[key] = Rect2(r.position + off, r.size)
	# M64.10: the bubble rides the view (it is on the arena now).
	var voff: Vector2 = (l.view as Rect2).position - (to.view as Rect2).position
	l.cap = Rect2((to.cap as Rect2).position + voff, (to.cap as Rect2).size)
	l.mood = Vector2(to.mood) + voff
	for key: String in ["dock_at"]:
		if l.has(key):
			l[key] = Vector2(l[key]) + off
	if l.has("dock_end"):
		l.dock_end = float(l.dock_end) + off.x
	# The AI's camera (the box and the body in it): from the desktop's corner mascot, or the old box.
	k = morph_k(&"camera")
	var h_to: Rect2 = to.host
	var h_from: Rect2 = f.get("host", h_to)
	if bool(to.get("cam_on_view", false)):
		h_from = Rect2(h_from.position + voff, h_from.size) if not _morph_flat else h_from
	if _morph_flat:
		# the desktop's corner mascot sits at the game window's top right
		h_from = Rect2(Vector2(fg.end.x - h_to.size.x - 8.0, fg.position.y + 8.0), h_to.size)
	l.host = _lerp_rect(h_from, h_to, k)
	var hoff: Vector2 = (l.host as Rect2).position - h_to.position
	l.blob = Rect2((to.blob as Rect2).position + hoff, (to.blob as Rect2).size)
	# The chat: from the desktop's chat window, or the old column.
	k = morph_k(&"chat")
	var c_from: Rect2 = f.get("chat_window", f.get("terminal", to.chat)) if _morph_flat else f.get("chat", to.chat)
	l.chat = _round_rect(_lerp_rect(c_from, to.chat, k))
	if _morph_flat and not morph_started(&"chat"):
		for key: String in ["terminal", "log", "font"]:
			if f.has(key):
				l[key] = f[key]
	else:
		var parts := CabinetLayout.chat_parts(l.chat, float(l.art), 0)
		l.terminal = parts.messages
		l.log = l.terminal
	if _morph_flat:   # the desktop's windows stay drawn under the cabinet until the chat came over
		for key: String in ["game_window", "chat_window", "taskbar"]:
			if f.has(key):
				l[key] = f[key]
	l.morph = true
	return l


## The transform's clock and what shows of each part while it runs.
func _morph_step(delta: float) -> void:
	if not morphing():
		return
	_morph_t += delta
	var done := _morph_t >= morph_len()
	if done:
		_morph_t = -1.0
	if _morph_flat and not _morph_docked and morph_started(&"camera") and game != null and is_instance_valid(game):
		_morph_docked = true
		_dock(true)
	if _morph_flat and not _morph_dressed and morph_started(&"chat"):
		_morph_dressed = true
		var t: TerminalPanel = host.get(&"terminal")
		if t != null and on:
			t.set_dresser(chat)
	_morph_show()
	host.call(&"relayout")


## M64.3: from the desktop, a part not started is not drawn; the backdrop fades in with the chat.
func _morph_show() -> void:
	var groups := {&"view": [glass, plate, corners], &"band": [vitals, dock, auto_dock, survival_dock],
			&"camera": [blob, cap_box], &"chat": [chat_view, tab]}
	for part: StringName in groups:
		var shown := morph_started(part)
		for n: Variant in groups[part]:
			if n != null and is_instance_valid(n):
				(n as CanvasItem).modulate.a = 1.0 if shown else 0.0
	chrome.queue_redraw()
	track.queue_redraw()


func defer_dress() -> bool:
	return morphing() and _morph_flat and not _morph_dressed


func covers_desktop() -> bool:
	return not (morphing() and _morph_flat)


func _process(delta: float) -> void:
	super(delta)
	_morph_step(delta)
	_chat_step(delta)
	_count_show()
	if on and blob != null and is_instance_valid(blob):
		blob.visible = true   # M64.15: P2 shows the real body in the dragged camera (HudSetup moves it)


var _count_touched := false


## M65a (PLAN 0.13): while THE COUNT is on screen, tell its drawing where the kill count and the
## genre's piece sit (CountShow, game viewport px), and put away what it took: the piece it ate, then
## in the fake death the vitals, then the rest of the genre's HUD.
func _count_show() -> void:
	if not CountShow.live and not _count_touched:
		return
	_count_touched = CountShow.live
	var live := CountShow.live and on and layout.has("game")
	var k: float = float(layout.get("k", 1.0)) if live else 1.0
	var o: Vector2 = (layout.game as Rect2).position if live else Vector2.ZERO
	if live:
		var w := CountShow.NOWHERE
		match HudStyle.place(HudStyle.COUNT):
			HudStyle.ON_PLAYER:
				pass
			HudStyle.IN_PANEL:
				if vitals != null and is_instance_valid(vitals):
					w = (vitals.call(&"piece_rect", HudStyle.COUNT) as Rect2).get_center()
			_:
				if corners != null and is_instance_valid(corners):
					var r: Rect2 = corners.call(&"piece_rect", HudStyle.COUNT)
					if r.size.x > 0.0:
						w = corners.global_position + r.get_center()
		CountShow.plate_vp = (w - o) / k if w != CountShow.NOWHERE else CountShow.NOWHERE
		var d := Rect2()
		match path_kind():
			&"hand":
				d = dock.rect() if dock != null else d
			&"items":
				d = (xp.rects() as Dictionary).get("bar", d) if xp != null else d
			&"ammo":
				d = survival_dock.rect() if survival_dock != null else d
		CountShow.dock_vp = (d.get_center() - o) / k if d.size.x > 0.0 else CountShow.NOWHERE
	var ate := live and (CountShow.eaten or CountShow.eat_k >= 0.0)
	var all := live and CountShow.cut >= 3
	var kind := path_kind()
	for pair: Array in [[dock, &"hand"], [packs, &"hand"], [xp, &"items"], [auto_dock, &"items"], [levels, &"items"],
			[survival_dock, &"ammo"], [pickups, &"ammo"]]:
		var n: Variant = pair[0]
		if n != null and is_instance_valid(n):
			(n as CanvasItem).modulate.a = 0.0 if all or (ate and kind == pair[1] and n in [dock, xp, survival_dock]) else 1.0
	for n: Variant in [corners, vitals, player_hud]:
		if n != null and is_instance_valid(n):
			(n as CanvasItem).modulate.a = 0.0 if live and CountShow.cut >= 1 else 1.0


## M64.13: P2 is seating the AI: its camera is the piece in the player's hand (HudSetup draws it), so
## the frame draws neither its box nor the body (no second camera under the one dragged).
func cam_hidden() -> bool:
	return setup != null and is_instance_valid(setup) and bool(setup.call(&"cam_in_hand"))   # M64.16: a re-seat too


## M64.13: where a band or column starts its pop from NONE: just past its own edge of the screen.
static func pop_offset(to: Dictionary) -> Vector2:
	var d: Rect2 = to.get("column", to.deck)
	match to.get("layout", &"bottom"):
		&"top":
			return Vector2(0, -d.size.y)
		&"side":
			return Vector2(d.size.x, 0)
		&"left":
			return Vector2(-d.size.x, 0)
	return Vector2(0, d.size.y)


func _dock(docked: bool) -> void:
	if docked and morphing() and _morph_flat and not _morph_docked:
		return   # M64.3: the desktop's mascot and HUD stay until the camera's part of the transform
	_dock_now(docked)


# --- M64.10 (PLAN v10.5 0.15.4 item 5): the chat tab ------------------------------------------------

## The slide as the layout reads it (eased: it starts and lands softly).
func slide_k() -> float:
	return smoothstep(0.0, 1.0, chat_k)


## The chat is open (or opening).
func chat_open() -> bool:
	return chat_k > 0.0


## The chat should be open now: the AI asks (a flow ask's cards or buttons, the chat's own options, a
## debrief, the play gate, the installer), the player talks, or the tab was clicked. A HUD pass that
## lets the player roam (P3, P4) keeps it closed until its CONFIRM is in the chat.
func chat_wanted() -> bool:
	if not on or host == null or not is_instance_valid(host):
		return false
	# M64.16 (owner: "the chat panel does not slide out for each choice"): an ask no longer opens it.
	# The question is in the bubble and the choice lives in the game view (the cards, the cartridge,
	# ViewAsks' buttons). What still needs the chat itself opens it: the play gate (it is typed), the
	# installer's question and a debrief.
	return (chat_needed() and not dismissed) or bool(host.call(&"talking")) or pinned


## M64.16: something only the chat can show is up: the play gate, the installer's question, a debrief.
func chat_needed() -> bool:
	if host == null or not is_instance_valid(host):
		return false
	if bool(host.get(&"gate")) or bool(host.get(&"asking_first_run")):
		return true
	if game == null or not is_instance_valid(game):
		return false
	var d: Variant = game.get(&"debrief")
	return d != null and is_instance_valid(d) and bool((d as Node).call(&"is_open"))


## The AI asks something the chat shows (or the game holds for).
func asks_open() -> bool:
	if bool(host.get(&"gate")) or bool(host.get(&"asking_first_run")):
		return true
	if chat_view != null and is_instance_valid(chat_view) and not (chat_view.call(&"state").get("choices", []) as Array).is_empty():
		return true
	if game == null or not is_instance_valid(game):
		return false
	var d: Variant = game.get(&"debrief")
	if d != null and is_instance_valid(d) and bool((d as Node).call(&"is_open")):
		return true
	if not bool(game.call(&"asking")):
		return false
	# M64.12: P2's seat drag too (the side column is a seat: the chat stays on its tab).
	return not (setup != null and is_instance_valid(setup) and setup.get(&"step") in [Setup.ARRANGE, Setup.LAYOUT, Setup.MORPH])


## One frame of the slide: toward open while wanted, else closed; the host relayouts as it moves.
func _chat_step(delta: float) -> void:
	if not on:
		return
	var asking := chat_needed()
	if _asked and not asking:
		pinned = false   # the gate's or a debrief's end: play resumes, the chat goes back to its tab
		dismissed = false
	_asked = asking
	var want := 1.0 if chat_wanted() else 0.0
	if want > 0.0:
		unread = 0
	if chat_k == want:
		return
	if SaveGame.reduce_flashing() or delta <= 0.0:
		chat_k = want
	else:
		chat_k = move_toward(chat_k, want, delta / SLIDE_S)
	if tab != null:
		tab.queue_redraw()
	host.call(&"relayout")


## Tests and captures: the chat to `open` at once (no slide).
func snap_chat(open: bool) -> void:
	pinned = open and not chat_wanted()
	chat_k = 1.0 if open else 0.0
	if open:
		unread = 0
	if host != null and is_instance_valid(host):
		host.call(&"relayout")


## A click on the tab: the chat opens with its input where talking is allowed (as Enter does),
## else it stays open until a click on the view or Enter.
func tab_pressed() -> void:
	if not on:
		return
	if chat_open():   # M64.11 (owner): the open chat's arrow (the tab, clicked again) shuts it
		close_chat()
		return
	dismissed = false
	if chat_needed():
		return   # the gate or a debrief opens it again
	if bool(host.call(&"talk_allowed")):
		host.call(&"open_talk")
	else:
		pinned = true


## M64.11: the chat slides shut now (the close arrow): the talk closes, the pin goes, an ask's hold
## is dismissed until the ask ends.
func close_chat() -> void:
	pinned = false
	dismissed = chat_needed()
	if bool(host.call(&"talking")):
		host.call(&"close_talk")


## A click on the game view, or the talk closing: a pinned chat goes back to its tab.
func unpin() -> void:
	pinned = false


func _on_said(_text: String, _expression: StringName = &"", _priority := 2) -> void:
	if chat_k < 1.0 and on:
		unread += 1
		if tab != null:
			tab.queue_redraw()


func _place_tab(l: Dictionary) -> void:
	_fade_column(l)
	if tab == null:
		return
	var r: Rect2 = l.get("tab", Rect2())
	if float(l.get("chat_k", 0.0)) > 0.0:
		r = handle_rect(l)   # M64.11: open, the tab is the close arrow on the chat's left edge
	tab.position = r.position
	tab.size = r.size
	tab.visible = on and l.get("cabinet", false)
	tab.modulate.a = 1.0
	tab.queue_redraw()


## M64.11 (owner): the open chat's close arrow: a short tab on its left edge, under its header.
func handle_rect(l: Dictionary) -> Rect2:
	var c: Rect2 = l.get("chat", Rect2())
	var sc := float(l.get("s", 1.0))
	var size := (Vector2(CabinetLayout.TAB.size.x, HANDLE_H) * sc).round()
	return Rect2(Vector2(c.position.x - size.x + roundf(2.0 * sc), c.position.y + roundf(HANDLE_Y * sc)), size)


## M64.10: on SIDE the open chat lies over the column, whose docks are the host's children over the
## view (so over the chat's frame): they fade out as it slides in and back as it goes.
func _fade_column(l: Dictionary) -> void:
	var a := 1.0
	if l.get("layout", &"bottom") == &"side":
		a = 1.0 - float(l.get("chat_k", 0.0))
	for n: Variant in [dock, auto_dock, survival_dock, vitals]:
		if n != null and is_instance_valid(n):
			(n as CanvasItem).self_modulate.a = a


## The tab: the chat's frame, an arrow, CHAT down its length, and the lines not read yet.
func draw_tab(ci: Control) -> void:
	if not on or not layout.get("cabinet", false):
		return
	var a := art()
	var r := Rect2(Vector2.ZERO, ci.size)
	CabinetArt.draw9_rect(ci, &"chat", r, a)
	var cx := roundf(r.size.x * 0.5)
	if chat_open():   # M64.11: the close arrow, the tab's own mirrored (the chat goes back right)
		var t2 := Vector2(cx + 3.0 * a, roundf(r.size.y * 0.5))
		ci.draw_colored_polygon(PackedVector2Array([t2, t2 + Vector2(-5, -4) * a, t2 + Vector2(-5, 4) * a]), CabinetArt.c(&"gold"))
		return
	# The arrow (the chat comes from the right).
	var tip := Vector2(cx - 3.0 * a, 10.0 * a)
	var arrow := PackedVector2Array([tip, tip + Vector2(5, -4) * a, tip + Vector2(5, 4) * a])
	ci.draw_colored_polygon(arrow, CabinetArt.c(&"gold"))
	# CHAT, one letter a row.
	var size := CabinetLayout.text_px(2, s())
	var y := 20.0 * a
	for ch in "CHAT":
		RailFrame.text(ci, Vector2(0, y), ch, size, CabinetArt.c(&"slip"), true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		y += 9.0 * a
	# The lines said since it was last open.
	if unread > 0:
		var label := str(mini(unread, 99))
		var w := ceili((RailFrame.text_w(label, size, true) + 4.0 * a) / a)
		var chip := Rect2(Vector2(roundf((r.size.x - w * a) * 0.5), y + 3.0 * a), Vector2(w, 10) * a)
		ci.draw_rect(chip, CabinetArt.c(&"coral"))
		RailFrame.text(ci, Vector2(chip.position.x, chip.position.y + roundf((chip.size.y - UiTheme.pixel_font().get_height(size)) * 0.5)),
				label, size, CabinetArt.c(&"ink"), true, HORIZONTAL_ALIGNMENT_CENTER, chip.size.x)


# --- M62c (PLAN v10 0.10.7): the layout, the panel, the genre's UI ---------------------------------

## The path's UI kind in this session (RailState: &"hand" Arcade, &"items" Auto, &"ammo" Survival).
func path_kind() -> StringName:
	return snap.get("path", {}).get("kind", &"")


## Something is in the vitals panel: a piece given to it, or the rounds where there are rounds.
func panel_used() -> bool:
	if HudStyle.panel():
		return true
	if setup != null and is_instance_valid(setup) and bool(setup.call(&"reserves_panel")):
		return true   # M64.3: a pass is arranging a piece that may go in the panel: its room shows
	return HudStyle.assigned(HudStyle.AMMO) == HudStyle.IN_PANEL and HudKit.rounds_of(snap).kind != &""


## The genre's main UI is a strip on the view (HudStyle.genre_strip for this session's path).
func genre_strip() -> bool:
	return HudStyle.genre_strip(path_kind())


## The room the path's dock needs in the side column's panel card, in design px (zero: no dock
## there: another layout, no path, or the dock is a strip). Auto's cartridges are always in the
## panel; its XP bar joins them there when the genre's UI is in the panel.
func column_dock() -> Vector2:
	if not HudStyle.column() or unseated:
		return Vector2.ZERO
	return column_dock_for(path_kind(), genre_strip())


## M64.15 (owner: a genre piece in a column is stacked): the room path UI `kind` needs in a column, in
## design px (zero: none there). COL_DOCK_ART wide; as tall as its stack (the docks' own col_h).
func column_dock_for(kind: StringName, strip: bool) -> Vector2:
	var w := float(CabinetLayout.COL_DOCK_ART)
	match kind:
		&"items":
			var h := auto_dock.col_h() if auto_dock != null else 3 * (AutoPaint.H + 1)
			return Vector2(w, h + (0 if strip else XP_COL_ROOM)) * CabinetLayout.ART
		&"hand":
			return Vector2.ZERO if strip else Vector2(w, CabinetDock.COL_H) * CabinetLayout.ART
		&"ammo":
			var h2 := survival_dock.col_h() if survival_dock != null else 3 * (CabinetSurvivalDock.H + 2)
			return Vector2.ZERO if strip else Vector2(w, h2) * CabinetLayout.ART
	return Vector2.ZERO


func layout_key() -> String:
	return "%s|%s|%s|%s|%s|%s|%d|%s" % [HudStyle.layout(), panel_used(), column_dock(), genre_strip(), path_kind(),
			HudStyle.panel_look(), hp_room(), panel_pieces()]


## M64.16 (owner: the panel fits its contents): the pieces given to the panel, in HudStyle.PLACED
## order (the rounds only where there are rounds). Empty: nothing is in it yet (a pass holds its room
## open for a drop: the whole box).
func panel_pieces() -> Array:
	var out := []
	for p: StringName in [HudStyle.HP, HudStyle.COUNT, HudStyle.DASH]:
		if HudStyle.assigned(p) == HudStyle.IN_PANEL:
			out.append(p)
	if HudStyle.assigned(HudStyle.AMMO) == HudStyle.IN_PANEL and HudKit.rounds_of(snap).kind != &"":
		out.append(HudStyle.AMMO)
	return out


## M64.14: the max health the vitals box makes room for (the reading's, 1 to 20; 5 before health shows).
func hp_room() -> int:
	var hp: Dictionary = snap.get("hp", {})
	var m := int(hp.get("max", 0))
	return clampi(m, 1, CabinetLayout.PANEL_MAX_HP) if m > 0 else 5


## A dock's top-left in window px. `movable`: it follows the genre's place (a strip on the view's
## bottom edge, `h_art` art px tall); else it is always in the panel.
func dock_origin(h_art: int, movable: bool) -> Vector2:
	if movable and genre_strip() and layout.has("view"):
		var v: Rect2 = layout.view
		var a := art()
		return (v.position + Vector2(STRIP_INSET * a, v.size.y - (h_art + STRIP_INSET) * a)).round()
	return Vector2(layout.get("dock_at", at(CabinetLayout.DECK.position + CabinetLayout.DOCK_AT)))


## The x a dock's hint may reach.
func dock_end(movable: bool) -> float:
	if movable and genre_strip() and layout.has("view"):
		return (layout.view as Rect2).end.x - STRIP_INSET * art()
	return float(layout.get("dock_end", (layout.get("deck", Rect2()) as Rect2).end.x))


## The width a dock must wrap to, in art px (0: one row).
func dock_wrap(movable: bool) -> int:
	if movable and genre_strip():
		return 0
	return int(layout.get("dock_wrap", 0))


## A soft dark band behind a dock shown as a strip, so it reads over the arena.
func draw_strip_back(ci: CanvasItem, r: Rect2, movable: bool) -> void:
	if not movable or not genre_strip() or r.size.x <= 0.0:
		return
	var a := art()
	ci.draw_rect(r.grow(3.0 * a), Color(CabinetArt.c(&"night"), 0.6))
	ci.draw_rect(Rect2(r.position - Vector2(3, 3) * a, Vector2(r.size.x + 6.0 * a, a)), Color(CabinetArt.c(&"hi"), 0.6))


## The top of the genre's strip in the view's own px (-1: no strip): the bottom plates rise over it.
func strip_top() -> float:
	if not layout.has("view"):
		return -1.0
	var a := art()
	var kind := path_kind()
	if kind == &"items":
		if xp != null and is_instance_valid(xp) and xp.visible and bool(xp.call(&"shown")) 				and (xp_place().is_empty() or bool(xp_place().get("on_view", false))):
			return (float(xp_place().at.y) - (layout.view as Rect2).position.y - CabinetXp.HINT_ROOM * a) if not xp_place().is_empty() 					else CabinetXp.BAR.position.y * a
		return -1.0
	if not genre_strip():
		return -1.0
	var d: Node = dock if kind == &"hand" else (survival_dock if kind == &"ammo" else null)
	if d == null or not is_instance_valid(d) or not bool(d.call(&"shown")):
		return -1.0
	return float((d.call(&"origin") as Vector2).y) - (layout.view as Rect2).position.y - 3.0 * a


## Auto's XP bar is in the panel (the genre's UI is not a strip).
func xp_in_panel() -> bool:
	return path_kind() == &"items" and not genre_strip()


## The art px Auto's cartridges move down in the side column to leave the XP bar its row.
func xp_room() -> int:
	return XP_COL_ROOM if xp_in_panel() and HudStyle.column(layout.get("layout", &"bottom")) else 0


const XP_COL_ROOM := 24   ## the folded XP bar over the cartridges in a column (CabinetXp.FOLD_H + 3)


## Where Auto's XP bar goes when it is in the panel ({}: on the view): {mode, at (window px), w
## (art px)}. `line`: the bar as on the view, across the side column's dock. `fold`: in the deck,
## right of the cartridges (the plate and the percent over the track).
func xp_place() -> Dictionary:
	if path_kind() == &"items" and layout.get("layout", &"") == HudStyle.BOTTOM and layout.has("cap") and layout.has("view"):
		var folds := false
		if xp_in_panel() and auto_dock != null and layout.has("dock_at"):
			folds = (auto_dock.side_room() as Rect2).size.x >= 44.0 * art()
		if not folds:
			return xp_beside_bubble()
	if not xp_in_panel() or auto_dock == null or not layout.has("dock_at"):
		return {}
	var a := art()
	if HudStyle.column(layout.get("layout", &"bottom")):
		# M64.15: a column is narrow: the bar folds (the plate and the percent over the track), no hint.
		return {"mode": &"fold", "at": Vector2(layout.dock_at), "w": float(CabinetLayout.COL_DOCK_ART), "no_hint": true}
	var room: Rect2 = auto_dock.side_room()
	if room.size.x < 44.0 * a:
		return {}   # no room beside the cartridges: the bar stays on the view
	return {"mode": &"fold", "at": room.position + Vector2(0, CabinetXp.HINT_ROOM) * a, "w": floorf(room.size.x / a)}


## M64.16 (owner: "auto on the bottom panel: the XP bar goes to the right of the bubble so it never
## raises the bubble"): the bar on the view's bottom edge of a BOTTOM layout: the same bar, from the
## bubble's right edge (its largest box) to the view's, so nothing is added over the band.
func xp_beside_bubble() -> Dictionary:
	var a := art()
	var v: Rect2 = layout.view
	var cap: Rect2 = layout.cap
	var x := maxf(v.position.x + CabinetXp.BAR.position.x * a, cap.end.x + 6.0 * a)
	var right := v.end.x - CabinetXp.BAR.position.x * a
	var y := v.end.y - (216.0 - CabinetXp.BAR.position.y) * a
	return {"mode": &"line", "at": Vector2(x, y).round(), "w": floorf(maxf(60.0, (right - x) / a)), "on_view": true}


## A movable dock (Arcade's, Survival's) is the frame's child in the panel (under the game view)
## and the host's child, over the view, as a strip.
func _place_docks() -> void:
	var over := genre_strip()
	var moved := false
	for d: Control in [dock, survival_dock]:
		if d == null or not is_instance_valid(d):
			continue
		var want: Node = host if over else self
		if d.get_parent() != want:
			d.get_parent().remove_child(d)
			want.add_child(d)
			moved = true
	if moved:
		_order_over_view()


func apply_layout(l: Dictionary) -> void:
	super(l)
	_place_glass()
	_place_plate()
	if cap_box != null:
		cap_box.queue_redraw()
	if dock != null:
		dock.queue_redraw()
	if packs != null and is_instance_valid(packs):
		packs.queue_redraw()
	for n: CanvasItem in [auto_dock, xp, levels, survival_dock, pickups, vitals, corners]:
		if n != null and is_instance_valid(n):
			n.queue_redraw()


## One art pixel in screen px.
func art() -> float:
	return float(layout.get("art", 3.0))


# --- The marquee's texts ------------------------------------------------------------------------

## The marquee's left text: ["STAGE 2 · ", "S9 · FRESH PAINT"] (the dim part, then the lit one;
## a level in parts adds " · PART 2/3" and " · DOOR OPEN"). Empty outside a campaign session.
func marquee_session() -> Array[String]:
	var out: Array[String] = ["", ""]
	if int(snap.get("stage", 0)) <= 0:
		return out
	out[0] = "STAGE %d · " % int(snap.stage)
	var s := RunState.session
	var lit := String(snap.get("title", "")).to_upper()
	# M62a: the number the player reads (CampaignDB.number_of); a road chapter (the look) has none.
	# M64.5 (the flow review's C7): nor a flow chapter: "STAGE 1 · YOUR GENRE", one scheme.
	if s != null and s.road == &"" and not s.flow and CampaignDB.number_of(s) >= 0:
		lit = "S%d · %s" % [CampaignDB.number_of(s), lit]
	var level: Dictionary = snap.get("parts", {})
	if int(level.get("of", 0)) > 1:
		lit += " · PART %d/%d" % [int(level.part), int(level.of)]
		if level.get("door", false):
			lit += " · DOOR OPEN"
	out[1] = lit
	return out


## The marquee's centre: the path's title as the player reads it (ARCADE), "" with no path.
func marquee_path() -> String:
	var path: Dictionary = snap.get("path", {})
	if path.get("id", &"") == &"":
		return ""
	return String(path.get("title", path.id)).to_upper()


## M64.5: the chat header's plate: the version alone (the road's end note is the marquee's).
func chat_version() -> String:
	return String(snap.get("version", SaveGame.version().label()))


## The version plate's text.
func marquee_version() -> String:
	return String(snap.get("version", SaveGame.version().label())) + String(snap.get("version_note", ""))


# --- Drawing ------------------------------------------------------------------------------------

## The static cabinet: the backdrop, the body with its grain, the side trims, the rivets, the
## screen's bezel, the deck and its camera box (the chat column draws itself: chat_view).
func _draw_chrome(ci: Control) -> void:
	if not layout.get("cabinet", false):
		return
	var a := art()
	# M64.3: during the transform from the desktop the backdrop fades in with the chat (the last
	# part) and a part not started yet is not drawn.
	if morph_started(&"chat"):
		ci.draw_texture_rect(CabinetArt.backdrop(a), Rect2(Vector2.ZERO, ci.size), true, Color(1, 1, 1, morph_k(&"chat") if _morph_flat else 1.0))
	if not morph_started(&"marquee"):
		return
	var cab: Rect2 = layout.frame
	CabinetArt.draw9_rect(ci, &"cab", cab, a)
	# The grain over the body's fill, inside its bevel.
	var grain := Rect2(cab.position + Vector2(2, 5) * a, cab.size - Vector2(4, 8) * a)
	ci.draw_texture_rect(CabinetArt.orn_tile(&"cab_grain", a), grain, true)
	# The gold side trims, 3 art px outside each edge (the mockup's), top and bottom inset.
	var trim_h := roundi(cab.size.y / a) - 28
	for tx: float in [cab.position.x - 3 * a, cab.end.x - 3 * a]:
		CabinetArt.draw9(ci, &"trim", Vector2(tx, cab.position.y + 18 * a), 6, trim_h, a)
	var rv := Vector2(CabinetArt.orn_size(&"rivet")) * a
	for corner: Vector2 in [cab.position + Vector2(4, 3) * a, Vector2(cab.end.x - 4 * a - rv.x, cab.position.y + 3 * a),
			Vector2(cab.position.x + 4 * a, cab.end.y - 3 * a - rv.y), cab.end - Vector2(4, 3) * a - rv]:
		CabinetArt.orn(ci, &"rivet", corner, a)
	# The screen's bezel: 5 art px around the view, the glass itself behind the game.
	var view: Rect2 = layout.view
	if morph_started(&"view"):
		ci.draw_rect(view, CabinetArt.c(&"base"))
		CabinetArt.draw9_rect(ci, &"scr", view.grow(5 * a), a)
	if not morph_started(&"band"):
		return
	# The deck and the camera box. M62c: on the side layout the panel card (when something is in
	# the panel) is a deck of its own. M64.10: there the camera is on the view (the caption draws it).
	# M64.13: a column (SIDE, LEFT) is the AI's border: always drawn, the panel card on it when used.
	if layout.has("column"):
		CabinetArt.draw9_rect(ci, &"deck", layout.column, a)
	if (layout.deck as Rect2).size.y >= 1.0:
		CabinetArt.draw9_rect(ci, &"deck", layout.deck, a)
	if layout.has("pdeck") and layout.pdeck != layout.deck:
		CabinetArt.draw9_rect(ci, &"deck", layout.pdeck, a)
	if morph_started(&"camera") and not bool(layout.get("cam_on_view", false)) and not cam_hidden():
		_draw_camera(ci)


## M64.1: the camera's floor row (art px from the box's top): 8 rows over its bottom edge, so it
## follows the box's height (it was the fixed row 28 of a 36 px box).
func _camera_floor() -> int:
	return roundi((layout.host as Rect2).size.y / art()) - 8


## The host camera box in the deck (M64.10: on SIDE in the view's corner): its frame, its floor, its
## brackets.
func _draw_camera(ci: CanvasItem) -> void:
	var a := art()
	var hb: Rect2 = layout.host
	CabinetArt.draw9_rect(ci, &"host", hb, a)
	var floor_w := CabinetArt.orn_size(&"host_floor").x
	CabinetArt.orn(ci, &"host_floor", hb.position + Vector2(floorf((hb.size.x / a - floor_w) * 0.5), _camera_floor()) * a, a)
	CabinetArt.orn(ci, &"bracket_tl", hb.position + Vector2(3, 3) * a, a)
	CabinetArt.orn(ci, &"bracket_tr", Vector2(hb.end.x - 9 * a, hb.position.y + 3 * a), a)


## The live layer (the rail's track layer, redrawn every frame): the marquee and its texts,
## the camera's REC dot.
func _draw_track(ci: Control) -> void:
	if not layout.get("cabinet", false):
		return
	var a := art()
	if not morph_started(&"marquee"):
		return
	var m: Rect2 = layout.marquee
	CabinetArt.draw9_rect(ci, &"marq", m, a)
	CabinetArt.orn(ci, &"marq_cap_l", m.position - Vector2(2 * a, 0), a)
	CabinetArt.orn(ci, &"marq_cap_r", Vector2(m.end.x - 3 * a, m.position.y), a)
	var sc := s()
	var small := CabinetLayout.text_px(2, sc)
	var font := UiTheme.pixel_font()
	var small_y := roundf(m.position.y + (m.size.y - font.get_height(small)) * 0.5)
	# Right: the version plate (gold, ink text).
	var ver := marquee_version()
	var plate_w := maxi(36, ceili((text_w(ver, small) + 6 * a) / a))
	var plate := Rect2(Vector2(m.end.x - (4 + plate_w) * a, m.position.y + a), Vector2(plate_w, 12) * a)
	CabinetArt.draw9_rect(ci, &"plate_gold", plate, a)
	text(ci, Vector2(plate.position.x, small_y), ver, small, CabinetArt.c(&"ink"), false, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x)
	# Left: stage (dim), then the session's number and title (mint).
	var ses := marquee_session()
	var x := m.position.x + 9 * a
	var left_end := x
	if ses[1] != "":
		text(ci, Vector2(x, small_y), ses[0], small, RailArt.c(&"dim"))
		x += text_w(ses[0], small)
		text(ci, Vector2(x, small_y), ses[1], small, CabinetArt.c(&"mint"))
		left_end = x + text_w(ses[1], small)
	# Centre: ">> ARCADE <<", gold on a coral drop, when a path is set and the room is there.
	var cap := marquee_path()
	if cap != "":
		var big := CabinetLayout.text_px(3, sc)
		var chev := Vector2(CabinetArt.orn_size(&"marq_chev_r")) * a
		var cw := text_w(cap, big, true)
		var total := cw + 2 * (chev.x + 3 * a)
		var cx := roundf(m.get_center().x - total * 0.5)
		if cx < left_end + 4 * a:   # a long title: after it, never over it
			cx = left_end + 4 * a
		if cx + total <= plate.position.x - 2 * a:
			var chev_y := roundf(m.position.y + (m.size.y - chev.y) * 0.5)
			CabinetArt.orn(ci, &"marq_chev_r", Vector2(cx, chev_y), a)
			var ty := roundf(m.position.y + (m.size.y - font.get_height(big)) * 0.5)
			var tx := cx + chev.x + 3 * a
			RailFrame.drop_text(ci, Vector2(tx, ty), cap, big, CabinetArt.c(&"gold"), RailArt.c(&"who"), a, true,
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
			CabinetArt.orn(ci, &"marq_chev_l", Vector2(tx + cw + 3 * a, chev_y), a)
	# The camera's REC: the dot blinks (steady under reduce flashing), the letters stay.
	if not morph_started(&"camera") or bool(layout.get("cam_on_view", false)) or cam_hidden():
		return
	draw_camera_live(ci)


## The camera's live parts: the gold ring while the host talks (M48.6b), the REC dot and letters.
## M64.10: the caption calls it too, with the camera on the view (SIDE).
func draw_camera_live(ci: CanvasItem) -> void:
	var a := art()
	var hb: Rect2 = layout.host
	if cap_box != null and is_instance_valid(cap_box) and bool(cap_box.call(&"talking")):
		# M48.6b: the camera lights up while the host talks (a gold ring around the box).
		CabinetArt.draw9_rect(ci, &"host_talk", hb.grow(2 * a), a)
		_draw_camera(ci)
	CabinetArt.orn(ci, &"rec_dot" if blink(1.0) else &"rec_off", hb.position + Vector2(3, _camera_floor()) * a, a)
	CabinetArt.draw_digits(ci, "REC", Vector2(hb.end.x - 14 * a, hb.position.y + _camera_floor() * a), a, CabinetArt.c(&"pink_hi"))


## The CRT glass over the game: scanlines (every third art row), the glare streak top-left,
## the dithered vignette in each corner. Static: nothing here moves.
func _draw_glass() -> void:
	if not on or not layout.get("cabinet", false):
		return
	var a := art()
	var size := glass.size
	glass.draw_texture_rect(CabinetArt.orn_tile(&"crt_scan", a), Rect2(Vector2.ZERO, size), true)
	CabinetArt.orn(glass, &"scr_glare", Vector2(2, 2) * a, a)
	var v: Dictionary = CabinetArt.ORN[&"vignette"]
	var vs := Vector2(CabinetArt.grid_size(v.grid)) * a
	CabinetArt.draw(glass, v.grid, v.ramp, Vector2.ZERO, a)
	CabinetArt.draw(glass, CabinetArt.mirror(v.grid), v.ramp, Vector2(size.x - vs.x, 0), a)
	CabinetArt.draw(glass, CabinetArt.flip_v(v.grid), v.ramp, Vector2(0, size.y - vs.y), a)
	CabinetArt.draw(glass, CabinetArt.flip_v(CabinetArt.mirror(v.grid)), v.ramp, size - vs, a)
