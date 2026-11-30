class_name HudSetup
extends Control
## M62c (PLAN v10 0.10.7, the owner's HUD layout rework; the approved mockup's "choosing flow"):
## the questions around M62b's two asks, and the placing screen.
##
##   A4a  when fork_hud first opens in a chapter, the layout comes first: "where do i sit while
##        you play?" BOTTOM / TOP / A, a ChoiceRow of its own over the game (the player roams, an
##        expanded card previews that layout drawn small). The pick sets HudStyle's layout; then
##        the preset row (fork_hud's own) shows.
##   A4c  when a preset starts landing: "want to move anything?" yes / no, the fight held.
##   A5   after a yes each piece that lands stops in the middle of the view, the fight held, the
##        places lit: drag it onto one, click one, press its number (1 around you, 2 the panel,
##        3-6 the corners), or Enter to keep it. After a no the pieces land by themselves.
##   the genre  the first time a genre's dock shows in the cabinet: on Survival where the ammo
##        goes, then "a strip at the bottom, or in the panel?" for the genre's own UI.
##   Options > HUD opens the same placing for every piece on screen (edit()).
##
## Presentation only. It never answers an ask and never touches the sim: while it asks it holds
## the tree with its own pause reason (as an expanded preview does), which takes no sim tick. It
## opens by itself only in a live flow chapter (GameHost.flows_live): tools, bots, hashes and
## tests never see it unless a test drives it (`force`). What it sets is the player's settings
## (HudStyle -> Settings), written once when it closes. A child of the host, over everything.

const PAUSE := &"hud_setup"
const IDLE := &"idle"
const LAYOUT := &"layout"    ## the layout cards are up (a ChoiceRow in the game; no hold)
const MOVE := &"move"        ## "want to move anything?"
const PLACE := &"place"      ## a piece waits for its place
const GENRE := &"genre"      ## the genre's UI waits for its place (as a piece: `piece` is GENRE_PIECE)
const GENRE_PIECE := &"genre"
const FORK := &"fork_hud"

const Q_LAYOUT := "first: where do i sit while you play? pick one."
const Q_PRESET := "now your hud. pick a start; you can move any piece after."
const Q_MOVE := "want to move anything?"
const A_MOVE_YES := "ok. each piece stops by you as it lands. put it where you like."
const A_MOVE_NO := "fine. watch them land."
const Q_PIECE := {
	&"hp": "where do you want your hearts?",
	&"dash": "the dash ring. where?",
	&"count": "and the count?",
	&"ammo": "here's your ammo. where does it go?",
}
const Q_GENRE := {
	&"hand": "here's your hand of cards. a strip at the bottom, or in the panel?",
	&"items": "here's your xp bar. a strip at the bottom, or in the panel?",
	&"ammo": "and the gun: a strip at the bottom, or in the panel?",
}
const A_PLACED := "got it."
const A_MERGED := "same corner: they share one plate now."
const A_DONE := "that's your hud. options > hud has all of this if you change your mind."
const LAYOUT_NAME := {&"bottom": "BOTTOM", &"top": "TOP", &"side": "SIDE COLUMN"}
const LAYOUT_PITCH := {
	&"bottom": "As today: I sit in the band under the game, my bubble beside me.",
	&"top": "The same, on top: the band, me and the bubble over the game.",
	&"side": "A column down the right: me, my bubble, the chat and the panel, like a stream.",
}
const LAYOUT_LINE := {&"bottom": "down here it is.", &"top": "up top. nice view.", &"side": "a column of my own. cozy."}
const PLACE_LABEL := {&"on_player": "around you", &"in_panel": "the panel", &"plate_tl": "top left",
		&"plate_tr": "top right", &"plate_bl": "bottom left", &"plate_br": "bottom right",
		&"strip": "a strip at the bottom"}
const GENRE_LABEL := {&"hand": "HAND + PACKS", &"items": "XP BAR", &"ammo": "GUN + ROUNDS"}
const ZONE := Vector2(250, 110)   ## a corner's drop zone, design px
const NEAR := 150.0               ## a drop this close to a zone's centre still lands in it (design px)
const PLAYER_R := 78.0            ## the zone around the player (design px)
const FLY_S := 0.3
const GENRE_WAIT_S := 1.5         ## the genre's dock shows this long before its question

var frame: Node                   ## the CabinetFrame
var game: Node                    ## the bound Main
var step: StringName = IDLE
var piece: StringName = &""
var queue: Array[StringName] = []
var moving := false               ## the player said yes: the landing's pieces stop for placing
var force := false                ## tests: ask as a live flow chapter would
var said: Array[String] = []      ## every line it said, in order (tests)
var ghost := Vector2.ZERO         ## the waiting piece's centre, window px
var hover: StringName = &""
var move_hover := -1              ## M64.1: the yes / no key under the mouse (0 yes, 1 no, -1 none)
var layout_row: ChoiceRow
var _layout_asked := false
var _dragging := false
var _grab := Vector2.ZERO
var _fly := -1.0                  ## seconds into the piece's flight to its place (-1: none)
var _fly_from := Vector2.ZERO
var _fly_to := Vector2.ZERO
var _fly_piece: StringName = &""
var _genre_wait := 0.0
var _edit := false                ## opened from the options (no question about the genre is owed)
var _start_usec := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"hud_setup")
	_start_usec = Time.get_ticks_usec()


func _exit_tree() -> void:
	_drop_layout_row()
	if RunState.is_paused_for(PAUSE):
		RunState.set_pause(PAUSE, false)   # never leak the hold to the next scene


# --- The game's signals -----------------------------------------------------------------------------

## The frame's bind: the live game (null between sessions).
func bind(g: Node) -> void:
	if g == game:
		return
	close()
	game = g
	moving = false
	_layout_asked = false
	_genre_wait = 0.0
	if game == null or not is_instance_valid(game):
		game = null
		return
	var asks: Variant = game.get(&"flow_asks")
	if asks != null and is_instance_valid(asks):
		(asks as FlowAsks).ask_opened.connect(_on_ask_opened)
		(asks as FlowAsks).ask_closed.connect(_on_ask_closed)
	var beats: Variant = game.get(&"look_beats")
	if beats != null and is_instance_valid(beats):
		(beats as LookBeats).hud_landing_started.connect(_on_hud_landing)
	var runner: Variant = game.get(&"session_runner")
	if runner != null and is_instance_valid(runner) and (runner as Node).has_signal(&"hud_cued"):
		(runner as Node).connect(&"hud_cued", _on_hud_cued)


## It may open by itself: a live flow chapter in the cabinet (or a test's `force`).
func auto_on() -> bool:
	if frame == null or not is_instance_valid(frame) or not bool(frame.on) or game == null or not is_instance_valid(game):
		return false
	if force:
		return true
	var h: Node = frame.host
	return h != null and h.has_method(&"flows_live") and bool(h.call(&"flows_live"))


## M64.2 (PLAN v10.1 0.11.1 decision 4, P2's stand-in): the layout cards may open by themselves: as
## auto_on(), or with the cabinet still off while the look's UI waits for this very answer (the
## look landed inside the flat dev desktop; the pick lands the frame).
func layout_on() -> bool:
	if auto_on():
		return true
	if frame == null or not is_instance_valid(frame) or game == null or not is_instance_valid(game) or not Skins.ui_waiting():
		return false
	if force:
		return true
	var h: Node = frame.host
	return h != null and h.has_method(&"flows_live") and bool(h.call(&"flows_live"))


func is_open() -> bool:
	return step != IDLE


## It holds the screen (every step but the layout cards, where the player roams).
func holding() -> bool:
	return step == MOVE or step == PLACE or step == GENRE


func _on_ask_opened(f: Fork) -> void:
	if f == null or f.id != FORK or _layout_asked or not layout_on():
		return
	var asks := game.get(&"flow_asks") as FlowAsks
	if asks == null or asks.times_asked(FORK) > 1:
		return
	_layout_asked = true
	open_layouts()


func _on_ask_closed(_f: Fork, _c: Change) -> void:
	if step == LAYOUT:
		_drop_layout_row()   # a tool answered the ask under the cards
		step = IDLE


func _on_hud_landing(_style: StringName, _again: bool) -> void:
	moving = false
	if auto_on():
		ask_move()


func _on_hud_cued(p: StringName) -> void:
	if not moving or not auto_on():
		return
	var list: Array[StringName] = [p]
	if p == HudStyle.DASH:
		list.append(HudStyle.AMMO)
	place_pieces(list)


# --- A4a: the layout cards ----------------------------------------------------------------------------

## The three layout cards as changes (never shipped: the pick is a setting).
static func layout_changes() -> Array[Change]:
	var out: Array[Change] = []
	for id in HudStyle.LAYOUTS:
		var take := MockupTake.new()
		take.id = id
		take.title = LAYOUT_NAME[id]
		take.line = LAYOUT_LINE[id]
		take.tape = &"hud"
		take.tape_look = &"pixel"
		var c := Change.new()
		c.id = StringName("hud_layout_%s" % id)
		c.title = "Layout: %s" % String(LAYOUT_NAME[id]).to_lower()
		c.pitch = LAYOUT_PITCH[id]
		c.kind = &"hud_layout"
		c.take = take
		out.append(c)
	return out


## The layout row over the game, in place of the preset row for now.
func open_layouts() -> void:
	if game == null or not is_instance_valid(game):
		return
	_drop_layout_row()
	var own: Variant = game.get(&"choice_row")
	if own != null and is_instance_valid(own):
		(own as ChoiceRow).close()
	var asks := game.get(&"flow_asks") as FlowAsks
	var runner: Variant = game.get(&"session_runner")
	if asks != null and runner != null and is_instance_valid(runner):
		(runner as SessionRunner).unqueue(asks.get(&"_question"))   # the preset's question waits its turn
	step = LAYOUT
	layout_row = ChoiceRow.new()
	layout_row.name = "LayoutRow"
	game.add_child(layout_row)
	layout_row.player = game.get(&"player") as Node2D
	var marks := {StringName("hud_layout_%s" % HudStyle.layout()): &"current"}
	layout_row.open(Q_LAYOUT, layout_changes(), marks)
	layout_row.confirmed.connect(pick_layout)
	_say(Q_LAYOUT)


## Layout card `i` is the answer: the cabinet relayouts, then the preset row shows.
func pick_layout(i: int) -> void:
	if step != LAYOUT or i < 0 or i >= HudStyle.LAYOUTS.size():
		return
	var id := HudStyle.LAYOUTS[i]
	HudStyle.set_layout(id)
	Settings.commit()
	_drop_layout_row()
	step = IDLE
	# M64.2 (PLAN v10.1 0.11.1 decision 4): the game HUD lands on this answer: the frame, the chat
	# and the mascot take the look now, in the layout just picked (nothing when they already had).
	Skins.land_ui()
	var t: Variant = frame.host.get(&"terminal") if frame != null and frame.host != null else null
	if t != null and is_instance_valid(t):
		(t as Node).call(&"you_said", String(LAYOUT_NAME[id]).to_lower())
	_say(LAYOUT_LINE[id], &"happy")
	if game == null or not is_instance_valid(game):
		return
	var asks := game.get(&"flow_asks") as FlowAsks
	var own: Variant = game.get(&"choice_row")
	if asks != null and asks.is_open() and asks.fork != null and own != null and is_instance_valid(own):
		(own as ChoiceRow).open(Q_PRESET, asks.options, asks.marks(), asks.titles())
		_say(Q_PRESET)


func _drop_layout_row() -> void:
	if layout_row != null and is_instance_valid(layout_row):
		layout_row.close()
		layout_row.queue_free()
	layout_row = null


# --- A4c: "want to move anything?" --------------------------------------------------------------------

func ask_move() -> void:
	step = MOVE
	move_hover = -1
	_hold(true)
	_say(Q_MOVE)
	queue_redraw()


func answer_move(yes: bool) -> void:
	if step != MOVE:
		return
	moving = yes
	step = IDLE
	_hold(false)
	_say(A_MOVE_YES if yes else A_MOVE_NO, &"happy")
	queue_redraw()


# --- A5: placing --------------------------------------------------------------------------------------

## Piece `p` has something to show in this session.
func live(p: StringName) -> bool:
	var c: Variant = frame.get(&"corners") if frame != null else null
	return c != null and is_instance_valid(c) and bool((c as Node).call(&"live", p))


## Each live piece of `list` waits for its place, one after the other.
func place_pieces(list: Array[StringName]) -> void:
	for p in list:
		if (p == GENRE_PIECE or live(p)) and not queue.has(p) and p != piece:
			queue.append(p)
	if step == IDLE:
		_next()


## Options > HUD: every piece on screen, then the genre's UI when a genre plays.
func edit() -> void:
	if frame == null or not bool(frame.on) or step != IDLE:
		return
	_edit = true
	var list: Array[StringName] = []
	for p in HudStyle.PLACED:
		if HudStyle.shown(p):
			list.append(p)
	if frame.path_kind() != &"":
		list.append(GENRE_PIECE)
	place_pieces(list)


func _next() -> void:
	if queue.is_empty():
		_finish()
		return
	piece = queue.pop_front()
	step = GENRE if piece == GENRE_PIECE else PLACE
	hover = &""
	_dragging = false
	ghost = centre()
	if piece != GENRE_PIECE:
		HudStyle.hide(piece)   # the real one waits while its ghost is in the middle
	_hold(true)
	_say(String(Q_GENRE.get(frame.path_kind(), Q_GENRE[&"hand"])) if piece == GENRE_PIECE else String(Q_PIECE.get(piece, "")))
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _finish() -> void:
	var was := step
	step = IDLE
	piece = &""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold(false)
	if was != IDLE:
		Settings.commit()
		if _edit or HudStyle.genre_ui() != &"":
			_say(A_DONE, &"happy")
	_edit = false
	queue_redraw()


## Closes whatever is up, the waiting piece back where it was (a new session, the cabinet off).
func close() -> void:
	_drop_layout_row()
	if piece != &"" and piece != GENRE_PIECE:
		HudStyle.reveal(piece)
	queue.clear()
	piece = &""
	_fly = -1.0
	step = IDLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold(false)
	queue_redraw()


## The places the waiting piece can go, in key order.
func places() -> Array[StringName]:
	if step == GENRE:
		return HudStyle.GENRE_PLACES
	return HudStyle.PLACES if step == PLACE else [] as Array[StringName]


## Where the waiting piece is now (Enter keeps it).
func current() -> StringName:
	if step == GENRE:
		return HudStyle.STRIP if frame.genre_strip() else HudStyle.IN_PANEL
	return HudStyle.assigned(piece) if step == PLACE else &""


## The waiting piece goes to `where`. False when nothing waits or `where` is not one of its places.
func place_at(where: StringName) -> bool:
	if not where in places() or _fly >= 0.0:
		return false
	var p := piece
	var merged := false
	if step == GENRE:
		HudStyle.set_genre_ui(where)
	else:
		if where in HudStyle.CORNERS:
			for o in HudStyle.PLACED:
				if o != p and HudStyle.place(o) == where and live(o):
					merged = true
		if where != HudStyle.assigned(p):
			HudStyle.set_place(p, where)
	_say(A_MERGED if merged else A_PLACED, &"happy")
	_fly_piece = p
	_fly_from = ghost
	_fly_to = zone_of(where).get_center() if where != HudStyle.ON_PLAYER else player_at()
	hover = &""
	_dragging = false
	if SaveGame.reduce_flashing():
		_land()
	else:
		_fly = 0.0
	return true


## Enter: the waiting piece stays where it is.
func keep() -> bool:
	return place_at(current())


func _land() -> void:
	_fly = -1.0
	if _fly_piece != GENRE_PIECE:
		HudStyle.reveal(_fly_piece)
	_fly_piece = &""
	piece = &""
	_next()


func _hold(on: bool) -> void:
	if RunState.is_paused_for(PAUSE) != on:
		RunState.set_pause(PAUSE, on)
	if on:
		var h: Node = frame.host if frame != null else null
		if h != null and h.has_method(&"close_talk"):
			h.call(&"close_talk")


func _say(text: String, mood: StringName = &"thinking") -> void:
	if text == "":
		return
	said.append(text)
	var t: Variant = frame.host.get(&"terminal") if frame != null and frame.host != null else null
	if t != null and is_instance_valid(t) and (t as Node).has_method(&"type_line"):
		(t as Node).call(&"type_line", Line.make(text, mood))


# --- Geometry (window px) -----------------------------------------------------------------------------

func _s() -> float:
	return float(frame.call(&"s"))


func _a() -> float:
	return float(frame.call(&"art"))


func view_rect() -> Rect2:
	return frame.layout.get("view", Rect2(Vector2.ZERO, size))


func centre() -> Vector2:
	return view_rect().get_center().round()


## The live player's place on the screen (the view's centre without one).
func player_at() -> Vector2:
	var p: Variant = game.get(&"player") if game != null and is_instance_valid(game) else null
	if p == null or not is_instance_valid(p) or not (p is Node2D) or not (p as Node2D).is_inside_tree():
		return centre()
	var v := view_rect()
	return v.position + (p as Node2D).get_global_transform_with_canvas().origin * float(frame.layout.get("k", 1.0))


## The layout as it would be with the panel used and the genre's dock in the panel (the zones of
## places nothing is in yet).
func _full_layout() -> Dictionary:
	var dock := Vector2.ZERO
	if HudStyle.layout() == HudStyle.SIDE and frame.path_kind() != &"":
		dock = Vector2(414, 252)
	return CabinetLayout.layout_for(size, true, HudStyle.layout(), dock)


## The drop zone of place `where` (the player's: the box around its circle).
func zone_of(where: StringName) -> Rect2:
	var s := _s()
	var v := view_rect()
	match where:
		HudStyle.ON_PLAYER:
			var c := player_at()
			return Rect2(c - Vector2.ONE * PLAYER_R * s, Vector2.ONE * PLAYER_R * 2.0 * s)
		HudStyle.IN_PANEL:
			if step == GENRE:
				var l := _full_layout()
				var at := Vector2(l.dock_at)
				if l.has("pdeck"):
					return Rect2(at, Vector2(float(l.dock_end) - at.x, (l.pdeck as Rect2).end.y - at.y - 10.0 * s))
				return Rect2(at, Vector2(float(l.dock_end) - at.x - 12.0 * s, 41.0 * _a()))
			return frame.layout.vitals if frame.layout.has("vitals") else _full_layout().vitals
		HudStyle.STRIP:
			var h := 54.0 * _a()
			return Rect2(v.position.x + 6.0 * s, v.end.y - h - 6.0 * s, v.size.x - 12.0 * s, h)
	if where in HudStyle.CORNERS:
		var z := ZONE * s
		var pad := 8.0 * s
		var top := float(frame.call(&"strip_top"))
		var bottom := v.position.y + top - 6.0 * s if top >= 0.0 else v.end.y - pad
		var left := where == HudStyle.PLATE_TL or where == HudStyle.PLATE_BL
		var up := where == HudStyle.PLATE_TL or where == HudStyle.PLATE_TR
		return Rect2(Vector2(v.position.x + pad if left else v.end.x - pad - z.x, v.position.y + pad if up else bottom - z.y), z)
	return Rect2()


## The place under window point `at` (a drop near a zone still lands in it), &"" none.
func hit(at: Vector2) -> StringName:
	var best: StringName = &""
	var best_d := NEAR * _s()
	for w in places():
		var z := zone_of(w)
		if w == HudStyle.ON_PLAYER:
			if at.distance_to(z.get_center()) <= PLAYER_R * _s():
				return w
		elif z.has_point(at):
			return w
		var d := at.distance_to(z.get_center())
		if d < best_d:
			best_d = d
			best = w
	return best


## The waiting piece's box around `ghost` (what a press grabs).
func ghost_rect() -> Rect2:
	var half := Vector2(170, 90) * _s()
	return Rect2(ghost - half, half * 2.0)


## The two answers of "want to move anything?": their boxes, yes first.
func move_buttons() -> Array[Rect2]:
	var s := _s()
	var v := view_rect()
	var w := 330.0 * s
	var x := v.get_center().x - w - 10.0 * s
	var y := v.end.y - 120.0 * s
	return [Rect2(x, y, w, 64.0 * s), Rect2(x + w + 20.0 * s, y, w, 64.0 * s)]


# --- Input ------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not holding() or event.is_echo():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		if event is InputEventKey or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()   # the held game gets no key
		return
	get_viewport().set_input_as_handled()
	if step == MOVE:
		if key.physical_keycode == KEY_Y or event.is_action_pressed(&"choose_1"):
			answer_move(true)
		elif key.physical_keycode == KEY_N or event.is_action_pressed(&"choose_2"):
			answer_move(false)
		return
	if key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_KP_ENTER or key.physical_keycode == KEY_ESCAPE:
		keep()
		return
	var n := -1
	if key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9:
		n = key.physical_keycode - KEY_1
	elif key.physical_keycode >= KEY_KP_1 and key.physical_keycode <= KEY_KP_9:
		n = key.physical_keycode - KEY_KP_1
	var list := places()
	if n >= 0 and n < list.size():
		place_at(list[n])


func _gui_input(event: InputEvent) -> void:
	if not holding():
		return
	accept_event()
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if step == MOVE:
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var bs := move_buttons()
			if bs[0].has_point(mb.position):
				answer_move(true)
			elif bs[1].has_point(mb.position):
				answer_move(false)
		elif mm != null:
			hover_move(mm.position)
		return
	if _fly >= 0.0:
		return
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			press(mb.position)
		else:
			release(mb.position)
	elif mm != null:
		drag(mm.position)


## A press at `at`: on the waiting piece it grabs it; on a place it puts the piece there.
func press(at: Vector2) -> void:
	if ghost_rect().has_point(at):
		_dragging = true
		_grab = ghost - at
		return
	for w in places():
		var z := zone_of(w)
		if z.has_point(at):
			place_at(w)
			return


## M64.1: the mouse at `at` over "want to move anything?": the key under it lights.
func hover_move(at: Vector2) -> void:
	var bs := move_buttons()
	var h := 0 if bs[0].has_point(at) else (1 if bs[1].has_point(at) else -1)
	if h != move_hover:
		move_hover = h
		queue_redraw()


func drag(at: Vector2) -> void:
	if not _dragging:
		var h := &""
		for w in places():
			if zone_of(w).has_point(at):
				h = w
		if h != hover:
			hover = h
			queue_redraw()
		return
	ghost = at + _grab
	hover = hit(at)
	queue_redraw()


## The drop: onto the place under (or near) it, else the piece goes back to the middle.
func release(at: Vector2) -> void:
	if not _dragging:
		return
	_dragging = false
	var w := hit(at)
	if w == &"" or not place_at(w):
		ghost = centre()
		hover = &""
	queue_redraw()


# --- The genre's question, the flight, the redraw -----------------------------------------------------

func _process(delta: float) -> void:
	if _fly >= 0.0:
		_fly += delta
		if _fly >= FLY_S:
			_land()
		queue_redraw()
	elif holding():
		queue_redraw()   # the pulse
	elif step == IDLE:
		_genre_step(delta)


## The genre's dock has shown for a moment in a live flow chapter and nobody said where its UI
## goes: ask (on Survival the ammo first).
func _genre_step(delta: float) -> void:
	if not genre_due():
		_genre_wait = 0.0
		return
	_genre_wait += delta
	if _genre_wait < GENRE_WAIT_S:
		return
	_genre_wait = 0.0
	var list: Array[StringName] = []
	if frame.path_kind() == &"ammo":
		list.append(HudStyle.AMMO)
	list.append(GENRE_PIECE)
	place_pieces(list)


## The genre's question is owed now: its UI shows in the cabinet, the HUD is built, nothing else
## asks or holds.
func genre_due() -> bool:
	if not auto_on() or HudStyle.genre_ui() != &"" or frame.path_kind() == &"" or not HudStyle.built():
		return false
	if get_tree().paused or bool(game.call(&"asking")) or bool(game.call(&"session_over")):
		return false
	var panel: Variant = game.get(&"pick_panel")
	if panel != null and is_instance_valid(panel) and (panel as Node).has_method(&"can_choose") and bool((panel as Node).call(&"can_choose")):
		return false
	return true


func _pulse() -> float:
	if SaveGame.reduce_flashing():
		return 0.5
	return 0.5 + 0.5 * sin((Time.get_ticks_usec() - _start_usec) / 1000000.0 * 6.0)


func _text(at: Vector2, t: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var a := _a()
	RailFrame.text(self, at + Vector2(a, a), t, size, CabinetArt.c(&"ink"), true, align, width)
	RailFrame.text(self, at, t, size, color, true, align, width)


func _badge(at: Vector2, label: String, lit: bool) -> void:
	# M64.1: the kit's key cap (mint, gold when lit), as on the choice cards.
	var s := _s()
	var box := Rect2(at, Vector2(36, 36) * s)
	CabinetArt.draw9_rect(self, &"cap_gold" if lit else &"chip_mint", box, _a())
	var size := CabinetLayout.text_px(2, s)
	RailFrame.text(self, Vector2(box.position.x, box.position.y + (box.size.y - size) * 0.5 - s), label, size, CabinetArt.c(&"ink"),
			true, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


func _draw() -> void:
	if not holding() or frame == null:
		return
	var s := _s()
	var a := _a()
	var size := CabinetLayout.text_px(2, s)
	draw_rect(Rect2(Vector2.ZERO, self.size), Color(CabinetArt.c(&"night"), 0.3))
	if step == MOVE:
		var bs := move_buttons()
		var labels := ["yes, let me move things", "no, it's fine"]
		for i in 2:
			# M64.1: the cards' own plates: a ring, the gold one under the mouse.
			var r: Rect2 = bs[i]
			var lit := move_hover == i
			CabinetArt.draw9_rect(self, &"session" if lit else &"corner_plate", r, a)
			_badge(r.position + Vector2(15, 14) * s, ChoiceCard.key_text(i), lit)
			RailFrame.text(self, Vector2(r.position.x + 63.0 * s, r.position.y + (r.size.y - size) * 0.5 - s), labels[i], size,
					CabinetArt.c(&"gold_hi") if lit else CabinetArt.c(&"slip"), true)
		return
	var pulse := _pulse()
	var now := current()
	var list := places()
	for i in list.size():
		var w := list[i]
		var z := zone_of(w)
		var lit := hover == w
		var col := CabinetArt.c(&"gold") if lit else CabinetArt.c(&"mint")
		var fill := Color(col, 0.08 + 0.12 * pulse + (0.15 if lit else 0.0))
		if w == HudStyle.ON_PLAYER:
			draw_circle(z.get_center(), z.size.x * 0.5, fill)
			draw_arc(z.get_center(), z.size.x * 0.5, 0.0, TAU, 48, col, maxf(2.0, 4.0 * s))
		else:
			draw_rect(z, fill)
			draw_rect(z, col, false, maxf(2.0, 4.0 * s))
		# The key's badge never covers what is there: under the top zones' plates, over the panel.
		var at := z.position + Vector2(8, 8) * s
		if w == HudStyle.PLATE_TL or w == HudStyle.PLATE_TR:
			at.y = z.end.y - 44.0 * s
		elif w == HudStyle.ON_PLAYER:
			at = Vector2(z.get_center().x - 18.0 * s, z.position.y - 42.0 * s)
		elif w == HudStyle.IN_PANEL and step == PLACE:
			at = Vector2(z.position.x, z.position.y - 42.0 * s if z.position.y > self.size.y * 0.4 else z.end.y + 6.0 * s)
		_badge(at, str(i + 1), lit)
		var label := String(PLACE_LABEL.get(w, "")) + ("  (now)" if w == now else "")
		_text(at + Vector2(44, 9) * s, label, size, CabinetArt.c(&"gold_hi") if lit else CabinetArt.c(&"mint_hi"))
	var at_ghost := ghost
	if _fly >= 0.0:
		var k := clampf(_fly / FLY_S, 0.0, 1.0)
		at_ghost = _fly_from.lerp(_fly_to, 1.0 - pow(1.0 - k, 3.0))
	_draw_ghost(at_ghost, _fly_piece if _fly >= 0.0 else piece, 2.0 - clampf(_fly / FLY_S, 0.0, 1.0) if _fly >= 0.0 else 2.0)
	if _fly < 0.0:
		var tip := "drag it, click a place, or press 1-2" if step == GENRE else "drag it, click a place, press 1-6, or enter to keep"
		var c := centre()
		var tw := 560.0 * s
		var box := Rect2(c.x - tw * 0.5, c.y + 84.0 * s, tw, 34.0 * s)
		draw_rect(box, Color(CabinetArt.c(&"ink"), 0.85))
		RailFrame.text(self, Vector2(box.position.x, box.position.y + (box.size.y - size) * 0.5 - s), tip, size,
				CabinetArt.c(&"mint_hi"), false, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


## A piece on its own (being placed): a plate holding just it, centred on `at`, `k` times the art px.
func _draw_ghost(at: Vector2, p: StringName, k: float) -> void:
	if p == &"":
		return
	var a := _a() * k
	var snap: Dictionary = frame.snap
	var w := 24
	match p:
		HudStyle.HP:
			w = HudKit.hearts_w(int(snap.get("hp", {}).get("max", 3))) + 8
		HudStyle.COUNT:
			w = 8 + 3 + maxi(1, RailState.count_text(snap.get("count", {})).length()) * 4 + 8
		HudStyle.DASH:
			w = 13 + 8
		HudStyle.AMMO:
			w = HudKit.rounds_size(HudKit.rounds_of(snap)).x + 8
		GENRE_PIECE:
			w = 8 + ceili(RailFrame.text_w(String(GENRE_LABEL.get(frame.path_kind(), "")), CabinetLayout.text_px(2, _s() * k), true) / a)
	var o := (at - Vector2(w, HudKit.PLATE_H) * a * 0.5).round()
	HudKit.draw_plate(self, o, w, a)
	match p:
		HudStyle.HP:
			var hp: Dictionary = snap.get("hp", {})
			HudKit.draw_hearts(self, o + Vector2(4, 6) * a, int(hp.get("hp", 3)), int(hp.get("max", 3)), a)
		HudStyle.COUNT:
			var c: Dictionary = snap.get("count", {})
			var clock: bool = c.get("kind", &"bugs") == &"clock"
			HudKit.draw_count_icon(self, o + Vector2(4, 5) * a, clock, a)
			CabinetArt.draw_digits(self, RailState.count_text(c), o + Vector2(15, 8) * a, a, HudKit.count_color(int(c.get("n", 0)) <= 0, clock))
		HudStyle.DASH:
			var d: Dictionary = snap.get("dash", {})
			HudKit.draw_ring(self, o + Vector2(10, 9) * a, 5, float(d.get("frac", 1.0)), bool(d.get("ready", true)), a)
		HudStyle.AMMO:
			var rr := HudKit.rounds_of(snap)
			HudKit.draw_rounds(self, o + Vector2(4, floorf((HudKit.PLATE_H - 1 - HudKit.rounds_size(rr).y) * 0.5)) * a, rr, a)
		GENRE_PIECE:
			var size := CabinetLayout.text_px(2, _s() * k)
			RailFrame.text(self, Vector2(o.x, o.y + (HudKit.PLATE_H * a - size) * 0.5 - a), String(GENRE_LABEL.get(frame.path_kind(), "")),
					size, CabinetArt.c(&"gold"), true, HORIZONTAL_ALIGNMENT_CENTER, w * a)
