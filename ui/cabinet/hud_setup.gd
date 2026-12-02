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
##        goes, then "a strip over the arena's bottom, or in the panel?" for the genre's own UI.
##   Options > HUD opens the same placing for every piece on screen (edit()).
##   M64.14 the panel's look: the first time a piece lands in the panel (placed there, or a preset
##        that puts it there) and the look was never picked, "your panel: hearts, or my camera's
##        screen?" with two cards over the held fight, each drawing its look in the player's own
##        panel shape (a band or a column, CabinetVitals.draw_look). 1 / 2 or a click picks
##        (HudStyle.set_panel_look); the placing goes on where it was. Options > HUD has it too.
##
## M64.3 (PLAN v10.1 0.11.1 decisions 4-5, 0.11.3): the HUD passes. These are asks of the sim now
## (HudBeats), and this node shows them in a live host (presents()):
##   P2  fork_hud_base: M64.12 (owner): no cards. The AI's camera is the first piece placed: it waits
##       in the view's middle and the player drags it (or clicks it, then a seat) onto a seat: the
##       bottom band (BOTTOM), the top band (TOP) or the side column (SIDE); while it is held the
##       seat under it previews its layout (the cabinet's outline, the camera in its box). The drop
##       is the pick (pick_layout, unchanged): it starts the
##       cabinet's transform (CabinetFrame.begin_morph: every part moves into its new place, one
##       after the other) and the ask's one answer is given when it ends (at once with reduce
##       flashing).
##   P3  fork_hud_player: life, kills and dash appear side by side in a tray over the view; the
##       player drags each one to a place of 0.10.7 (or clicks it, then a place), and can pick up a
##       placed piece again as often as wanted. The player roams the whole time (nothing is held).
##       Once every piece has a place, a big CONFIRM shows in the chat (Main.open_chat); it is the
##       ask's answer.
##   P4  fork_hud_genre: the genre's own pieces appear one by one, each with one line from the AI
##       saying what it is for, and are placed the same way (the genre's UI: the strip or the
##       panel; Survival's ammo: P3's places); the same CONFIRM.
## On a rework (the last ask's answer, HudBeats) the pass opens again with every piece where it is.
## Where a piece sits stays presentation (the settings); only the answers reach the sim.
##
## Presentation only. It never answers an ask and never touches the sim: while it asks it holds
## the tree with its own pause reason (as an expanded preview does), which takes no sim tick. It
## opens by itself only in a live flow chapter (GameHost.flows_live): tools, bots, hashes and
## tests never see it unless a test drives it (`force`). What it sets is the player's settings
## (HudStyle -> Settings), written once when it closes. A child of the host, over everything.

const PAUSE := &"hud_setup"
const IDLE := &"idle"
const LAYOUT := &"layout"    ## P2: the camera waits for its seat (M64.12: dragged; no hold, the player roams)
const MOVE := &"move"        ## "want to move anything?"
const LOOK := &"look"        ## M64.14: "hearts, or my camera's screen?" (the panel's look)
const PLACE := &"place"      ## a piece waits for its place
const GENRE := &"genre"      ## the genre's UI waits for its place (as a piece: `piece` is GENRE_PIECE)
const GENRE_PIECE := &"genre"
const FORK := &"fork_hud"
## M64.3: P2's transform plays (the layout picked; the answer waits for its end).
const MORPH := &"morph"
## M64.3: P3 / P4: the pieces wait in the tray or sit at their places; the player roams.
const ARRANGE := &"arrange"
const BASE_FORK := &"fork_hud_base"
const PLAYER_FORK := &"fork_hud_player"
const GENRE_FORK := &"fork_hud_genre"
## P3's pieces, in the tray's order, and the line each one appears with.
const P3_PIECES: Array[StringName] = [&"hp", &"count", &"dash"]
const P3_LINE := {&"hp": "your life.", &"count": "your kills.", &"dash": "your dash."}
## P4: per genre (RailState's path kind), the pieces placed and the lines the AI says as they
## appear (my drafts). Pieces that ride with another are named in its lines: Arcade's gauge is in
## the hand's dock, Auto's cartridges always stay in the panel.
const P4_PIECES := {&"hand": [&"genre"], &"items": [&"genre"], &"ammo": [&"genre", &"ammo"]}
const P4_LINES := {
	&"hand": {&"genre": ["your hand: two cards. the one you shoot, and the one waiting. 1 and 2 swap them. q too.",
			"and the pack gauge beside it: six kills fill it, a full one is a pack. it rides with the hand."]},
	&"items": {&"genre": ["the xp bar: gems fill it, and a full bar is a level. a level is a pick.",
			"the cartridges are what you carry. they live in the panel."]},
	&"ammo": {&"genre": ["the gun and its cylinder: six heavy shots, then it reloads by itself."],
			&"ammo": ["and your ammo: what's left in a gun you find. it can go anywhere, like your life."]},
}
const P_READY := "all placed? confirm when it is right. you can still move them."
const P_REWORK := "move whatever you want. confirm when it's right."
const APPEAR_S := 0.45            ## P3: between two pieces appearing in the tray
const LINE_S := 1.6               ## P4: between two pieces (their lines are read)
const MORPH_TAIL_S := 0.25        ## P2: the transform's end -> the answer
const CLICK_PX := 6.0             ## a press and release closer than this (design px) is a click

const Q_LAYOUT := "first: where do i sit while you play? pick one."
## M64.12 (owner): P2 is a drag: the AI's line and the tip over the view.
const Q_SEAT := "first: where do i sit while you play? drag me there."
const TIP_SEAT := "drag the camera to an edge: its border pops in there"
const SEAT_LABEL := {&"bottom": "BOTTOM BAND", &"top": "TOP BAND", &"side": "RIGHT COLUMN", &"left": "LEFT COLUMN"}
const Q_PRESET := "now your hud. pick a start; you can move any piece after."
const Q_MOVE := "want to move anything?"
const A_MOVE_YES := "ok. each piece stops by you as it lands. put it where you like."
const A_MOVE_NO := "fine. watch them land."
## M64.14 (owner: "we could propose the 2 options to user"): the panel's look, asked once.
const Q_LOOK := "your panel: hearts, or my camera's screen? 1 or 2."
const A_LOOK := {&"hearts": "hearts it is. one per hit.", &"camcorder": "my camera, then. the tape keeps rolling."}
const LOOK_NAME := {&"hearts": "HEARTS", &"camcorder": "CAMERA"}
const LOOK_PITCH := {&"hearts": "a heart per hit", &"camcorder": "a battery pack every five health"}
## The look cards' sample reading: 4 of 5 health, the dash charging, 12 kills.
const LOOK_SAMPLE := {"hp": {"on": true, "hp": 4, "max": 5}, "dash": {"on": true, "frac": 0.6, "ready": false},
		"count": {"on": true, "n": 12, "kind": &"bugs"}}
const Vitals := preload("res://ui/cabinet/cabinet_vitals.gd")
const Q_PIECE := {
	&"hp": "where do you want your hearts?",
	&"dash": "the dash ring. where?",
	&"count": "and the count?",
	&"ammo": "here's your ammo. where does it go?",
}
const Q_GENRE := {
	&"hand": "here's your hand of cards. a strip over the arena's bottom, or in the panel?",
	&"items": "here's your xp bar. a strip over the arena's bottom, or in the panel?",
	&"ammo": "and the gun: a strip over the arena's bottom, or in the panel?",
}
const A_PLACED := "got it."
const A_MERGED := "same corner: they share one plate now."
const A_DONE := "that's your hud. options > hud has all of this if you change your mind."
const LAYOUT_NAME := {&"bottom": "BOTTOM", &"top": "TOP", &"side": "SIDE COLUMN", &"left": "LEFT COLUMN"}
const LAYOUT_PITCH := {
	&"bottom": "As today: I sit in the band under the game, my bubble beside me.",
	&"top": "The same, on top: the band, me and the bubble over the game.",
	&"side": "A column down the right: me, my bubble, the chat and the panel, like a stream.",
	&"left": "The same column, down the left.",
}
const LAYOUT_LINE := {&"bottom": "down here it is.", &"top": "up top. nice view.", &"side": "a column of my own. cozy.", &"left": "left side. my good side."}
const PLACE_LABEL := {&"on_player": "around you", &"in_panel": "the panel", &"plate_tl": "top left",
		&"plate_tr": "top right", &"plate_bl": "bottom left", &"plate_br": "bottom right",
		&"strip": "a strip over the arena's bottom"}   # M64.5 (G2): it overlays the play area
const GENRE_LABEL := {&"hand": "HAND + PACKS", &"items": "XP BAR", &"ammo": "GUN + ROUNDS"}
const ZONE := Vector2(250, 110)   ## a corner's drop zone, design px
const NEAR := 150.0               ## a drop this close to a zone's centre still lands in it (design px)
const SEAT_DEPTH := 90.0          ## M64.13: an edge seat's depth into the view (design px)
const SEAT_REACH := 260.0         ## M64.13: the camera this close to an edge previews its border (design px)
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
var look_hover := -1              ## M64.14: the look card under the mouse (HudStyle.PANEL_LOOKS index)
var _look_back: StringName = &"idle"   ## M64.14: the step the look question interrupted
var _look_filter := Control.MOUSE_FILTER_IGNORE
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
## M64.3: the pass being arranged (P3, P4), its pieces, the ones still in the tray, the one picked up
## (dragged, or clicked and waiting for a place) and where it came from.
var pass_fork: StringName = &""
var arranging: Array[StringName] = []
var tray: Array[StringName] = []
var held: StringName = &""
var held_from: StringName = &""   ## &"tray", or the place it was picked up from
var confirm_up := false            ## the CONFIRM shows in the chat
var _to_show: Array[StringName] = []   ## pieces still to appear (with their lines)
var _show_wait := 0.0
var _morph_wait := -1.0            ## P2: seconds until the answer (-1: none owed)
var _opened_placed := false        ## M64.4: the pass opened with every piece placed already
## M64.12 (P2): the camera piece: where it is (window px), held (dragged or clicked), the seat under it.
var cam_at := Vector2.ZERO
var cam_held := false
var seat_hover: StringName = &""
var _cam_drag := false
var _pressed := false              ## a press of ours is down (the shot is held: HumanInput.hud_drag)
var _press_at := Vector2.ZERO
## M64.15 (owner: the true mascot in the dragged camera, and it reacts): the face it wears while it is
## carried (&"": its own), its sway (radians; none under reduce flashing), and the clocks behind them:
## the pick-up wobble, dizzy after a fast move or a shake, the happy settle after the drop, how long
## it has hung in the hand. No RNG: every reaction follows the mouse and real time.
const CAM_FAST := 2200.0           ## design px a second: faster than this is "too quick"
const CAM_SHAKES := 4              ## this many quick turns in a row is a shake
const CAM_SHAKE_S := 0.45          ## a turn later than this starts the count again
const CAM_HANG_S := 7.0            ## held this long with no seat: "you can put me down"
const CAM_WOBBLE_S := 0.45
const CAM_SETTLE_S := 1.4
const A_CAM_SHAKE := "hey. HEY. not so fast. i get dizzy."
const A_CAM_HANG := "...you can put me down. any edge will do."
const A_CAM_BACK := "not there. an edge. bottom, top, or a side."
var cam_face: StringName = &""
var body_carried := false          ## the frame's body rides the camera in the hand (else a stand-in is drawn)
var cam_tilt := 0.0
var _cam_prev := Vector2.ZERO
var _cam_vel := Vector2.ZERO
var _cam_wobble := 0.0
var _cam_dizzy := 0.0
var _cam_settle := 0.0
var _cam_hang := 0.0
var _cam_turns := 0
var _cam_turn_t := 0.0
var _cam_dir := 0.0
var _cam_t := 0.0
var _cam_told_shake := false
var _cam_told_hang := false
## M64.15 (owner: no pile of pieces): a piece of P3 shows where the game shows it, then comes loose and
## falls a little (DETACH_S, FALL_S, FALL_PX design px); the player picks it up from where it lies.
## `loose`: piece -> {from, to (window px), t (seconds into the fall)}.
const DETACH_S := 1.0
const FALL_S := 0.6
const FALL_PX := 104.0
var loose := {}
## M64.15 (owner: the HUD is finalized before the genres): P4 with no genre live places the slot of
## "the new gameplay"; once placed it previews one genre's pieces (Survival first) and a switch swaps
## the preview (GenrePreview.KINDS).
const SLOT_LABEL := "NEW GAMEPLAY"
const SLOT_LINES := ["this is its slot. a strip over the arena's bottom, or in my panel. your call."]
const SLOT_PLACED := "there. that's survival's piece in it, to see the size. the switch shows the other two."
const SLOT_SHOW := {&"ammo": "survival: your gun, its cylinder, the crates.",
		&"hand": "arcade: a hand of two cards, and the packs.", &"items": "auto: an xp bar, and what you carry."}
var slot_mode := false
## M64.16 (owner: the mascot's seat can be changed again during HUD setup): the frame's camera was
## picked up outside P2 (a pass is open, or the last ask and its rework ask): it is carried as in P2
## and a drop on another edge pops the border there (no answer: only the setting changes).
var reseat := false
## M64.16 (owner: the pieces "drop from the screen, like out of the game"): a loose piece falls out of
## the game picture and comes to rest on the cabinet's bottom edge. GRAB: a hit box's margin (design px).
const GRAB := 8.0
const FALL_MAX_S := 1.5
const TIP_LOOSE := "they fell out of the game: pick each one up and put it where you want it"
var preview_kind: StringName = &"ammo"
var _slot_told := false
## M64.15 (owner: the panel's style is part of the customization, and stays changeable): a small switch
## on the panel while a pass is open (and during the last ask): HEARTS / CAMERA.
const Q_SWITCH := "that's my panel. hearts, or my camera's screen: the switch on it changes the style. any time."
var _switch_told := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"hud_setup")
	_start_usec = Time.get_ticks_usec()


func _exit_tree() -> void:
	_drop_layout_row()
	if _pressed:
		_release_press()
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
	slot_mode = false
	_sync_preview()
	_layout_asked = false
	_genre_wait = 0.0
	_morph_wait = -1.0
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
	var lesson: Variant = game.get(&"dash_lesson")
	if lesson != null and is_instance_valid(lesson):
		(lesson as DashLesson).offered.connect(_on_dash_offered)
		# M64.8 (PLAN v10.4 0.15.3 item 7): in a live host the lesson waits for the pieces placed here.
		(lesson as DashLesson).pieces_ready = player_pieces_placed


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
	return step == MOVE or step == PLACE or step == GENRE or step == LOOK


## M64.3: this node shows ask `f` itself (Main then shows nothing for it): a HUD pass in a live host.
func presents(f: Fork) -> bool:
	if f == null:
		return false
	match f.id:
		BASE_FORK:
			return layout_on()
		PLAYER_FORK:
			return auto_on()
		GENRE_FORK:
			return auto_on()   # M64.15: with no genre live it places the slot
	return false


func _on_ask_opened(f: Fork) -> void:
	if f == null or not presents(f):
		return
	match f.id:
		BASE_FORK:
			open_layouts()
		PLAYER_FORK:
			begin_arrange(PLAYER_FORK, player_pieces())
			var lesson: Variant = game.get(&"dash_lesson")
			if lesson != null and is_instance_valid(lesson):
				(lesson as DashLesson).pieces_ready = player_pieces_placed   # M64.8 (item 7)
		GENRE_FORK:
			var list: Array[StringName] = []
			slot_mode = live_kind() == &""
			list.assign([GENRE_PIECE] if slot_mode else P4_PIECES.get(frame.path_kind(), [GENRE_PIECE]))
			begin_arrange(GENRE_FORK, list)


func _on_ask_closed(_f: Fork, _c: Change) -> void:
	if step == LOOK:   # M64.14: a tool answered the pass while the look was asked: it stays unpicked
		_close_look()
	if step == LAYOUT:
		_drop_layout_row()   # a tool answered the ask before a seat was picked
		cam_held = false
		_unseat_done()
		step = IDLE
		queue_redraw()
	elif step == MORPH:
		step = IDLE
		_morph_wait = -1.0
	elif step == ARRANGE:
		end_arrange()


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
		# M64.3 (P2): the cards preview the HUD only (LayoutPreview), with no gameplay tape.
		var c := Change.new()
		c.id = StringName("hud_layout_%s" % id)
		c.title = "Layout: %s" % String(LAYOUT_NAME[id]).to_lower()
		c.pitch = LAYOUT_PITCH[id]
		c.kind = &"hud_layout"
		c.take = take
		out.append(c)
	return out


## M64.12 (owner): P2 opens: the AI's camera waits in the view's middle for its seat (no cards).
func open_layouts() -> void:
	if game == null or not is_instance_valid(game):
		return
	_drop_layout_row()
	var own: Variant = game.get(&"choice_row")
	if own != null and is_instance_valid(own):
		(own as ChoiceRow).close()
	var asks := game.get(&"flow_asks") as FlowAsks
	step = LAYOUT
	cam_held = false
	_cam_drag = false
	seat_hover = &""
	cam_at = cam_home()
	_cam_reset()
	var rework := asks != null and asks.fork != null and asks.is_rework(BASE_FORK)
	# M64.13 (owner): before the AI is seated, the game takes the whole screen under the marquee (the
	# frame lands now, in NONE: no band, no column); the drop pops the border where it lands.
	if not rework and frame != null and is_instance_valid(frame) and not bool(frame.get(&"unseated")):
		if Skins.ui_waiting():
			frame.call(&"begin_morph")
		else:
			frame.call(&"begin_pop")
		frame.set(&"unseated", true)
		Skins.land_ui()
		if frame.host != null and frame.host.has_method(&"relayout"):
			frame.host.call(&"relayout")
	cam_at = cam_home()
	_say(asks.question_of(asks.fork) if rework else Q_SEAT)
	queue_redraw()


## M64.13 (owner: the AI's seat pops its border): the seats are the view's four edges, in
## HudStyle.LAYOUTS order, window px: a strip along the bottom and the top, and along the right and
## the left between them (they never overlap).
func seats() -> Dictionary:
	var v := seat_view()
	var d := roundf(SEAT_DEPTH * CabinetLayout.scale_for(size))
	var mid_h := maxf(0.0, v.size.y - 2.0 * d)
	return {
		HudStyle.BOTTOM: Rect2(v.position.x, v.end.y - d, v.size.x, d),
		HudStyle.TOP: Rect2(v.position, Vector2(v.size.x, d)),
		HudStyle.SIDE: Rect2(v.end.x - d, v.position.y + d, d, mid_h),
		HudStyle.LEFT: Rect2(v.position.x, v.position.y + d, d, mid_h),
	}


## M64.13: the view the seats are on: the layout's own (not mid-transform), NONE before the seat.
func seat_view() -> Rect2:
	var id: StringName = CabinetLayout.NONE if frame != null and bool(frame.get(&"unseated")) else HudStyle.layout()
	return CabinetLayout.layout_for(size, false, id).view


## The camera's box in layout `id` (where it lands), window px.
func seat_cam(id: StringName) -> Rect2:
	return CabinetLayout.layout_for(size, false, id).host


## The view's edge nearest window point `at`, if within SEAT_REACH (&"" none), and how near (0 at the
## reach, 1 on the edge).
func _edge(at: Vector2) -> Array:
	var v := seat_view()
	var reach := SEAT_REACH * CabinetLayout.scale_for(size)
	var dist := {HudStyle.BOTTOM: v.end.y - at.y, HudStyle.TOP: at.y - v.position.y,
			HudStyle.SIDE: v.end.x - at.x, HudStyle.LEFT: at.x - v.position.x}
	var best: StringName = &""
	var best_d := reach
	for id: StringName in HudStyle.LAYOUTS:
		var dd := float(dist[id])
		if dd < best_d:
			best_d = dd
			best = id
	return [best, clampf(1.0 - maxf(0.0, best_d) / reach, 0.0, 1.0)]


## The seat under window point `at`: the edge it is held toward (&"" none).
func seat_at(at: Vector2) -> StringName:
	return _edge(at)[0]


## Where the camera waits: the game view's middle, a little up.
func cam_home() -> Vector2:
	var v := seat_view()
	return (v.get_center() - Vector2(0, v.size.y * 0.15)).round()


## The camera piece's box around `cam_at` (what a press grabs).
func cam_rect() -> Rect2:
	var sz := CabinetLayout.HOST.size * CabinetLayout.scale_for(size)
	return Rect2((cam_at - sz * 0.5).round(), sz.round())


## M64.16: the camera is the piece in the player's hand: P2 (it waits or is dragged), or a re-seat.
func cam_in_hand() -> bool:
	return step == LAYOUT or reseat


## M64.16: the seat may be changed now: a pass is open with nothing in the hand, or the last ask (or
## its rework ask) is up, in a seated cabinet that is not mid-pop.
func reseat_on() -> bool:
	if frame == null or not is_instance_valid(frame) or not bool(frame.on) or bool(frame.get(&"unseated")):
		return false
	if bool(frame.call(&"morphing")) or not frame.layout.has("host"):
		return false
	if step == ARRANGE:
		return held == &"" and _fly < 0.0
	if step != IDLE or not auto_on():
		return false
	var asks := game.get(&"flow_asks") as FlowAsks if game != null and is_instance_valid(game) else null
	return asks != null and asks.is_open() and asks.fork != null and asks.fork.id in [HudBeats.CHECK, HudBeats.REWORK]


## M64.16: the frame's camera is picked up at window point `at` (false: not allowed now).
func begin_reseat(at: Vector2) -> bool:
	if reseat or not reseat_on():
		return false
	reseat = true
	cam_held = true
	_cam_drag = true
	cam_at = at
	seat_hover = seat_at(at)
	_cam_reset()
	_cam_picked()
	queue_redraw()
	return true


## M64.16: the carried camera is let go toward seat `id` (&"": nowhere): another edge pops the border
## there and every placed piece adapts (HudStyle keeps the AI's corner free); the same edge or none
## puts it back. True when the layout changed.
func end_reseat(id: StringName) -> bool:
	if not reseat:
		return false
	var box := cam_rect()
	reseat = false
	cam_held = false
	_cam_drag = false
	seat_hover = &""
	cam_tilt = 0.0
	var changed := id in HudStyle.LAYOUTS and id != HudStyle.layout()
	if changed:
		frame.call(&"begin_pop", box)
		HudStyle.set_layout(id)
		Settings.commit()
		if frame.host != null and frame.host.has_method(&"relayout"):
			frame.host.call(&"relayout")
		_cam_settle = CAM_SETTLE_S
		cam_face = &"happy"
		_say(LAYOUT_LINE[id], &"happy")
		_relay_loose()
	else:
		cam_face = &""
	queue_redraw()
	return changed


func _reseat_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if mm != null:
		cam_at = mm.position
		seat_hover = seat_at(mm.position)
		queue_redraw()
		return
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	get_viewport().set_input_as_handled()
	if mb.pressed:   # picked up by a click: this click seats it
		_press(mb.position)
		end_reseat(seat_at(mb.position))
		return
	_release_press()
	if mb.position.distance_to(_press_at) < CLICK_PX * CabinetLayout.scale_for(size):
		_cam_drag = false   # a click: the camera follows the mouse to an edge
		return
	end_reseat(seat_at(mb.position))


## M64.12: the camera dropped on seat `id`: its layout is the pick.
func drop_cam(id: StringName) -> bool:
	var i := HudStyle.LAYOUTS.find(id)
	if step != LAYOUT or i < 0:
		return false
	cam_held = false
	_cam_drag = false
	seat_hover = &""
	_cam_settle = CAM_SETTLE_S   # M64.15: seated: a happy face while it settles
	cam_face = &"happy"
	cam_tilt = 0.0
	pick_layout(i)
	queue_redraw()   # M64.13: the seats and the held camera go at once (the frame's camera takes over)
	return true


func _seat_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if mm != null:
		if cam_held:
			cam_at = mm.position
			seat_hover = seat_at(mm.position)
			queue_redraw()
		return
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		if cam_held and not _cam_drag:   # picked up by a click: this click seats it
			var w := seat_at(mb.position)
			_press(mb.position)
			if w == &"" or not drop_cam(w):
				cam_held = false
				cam_at = cam_home()
			return
		if cam_rect().has_point(mb.position):
			cam_held = true
			_cam_drag = true
			_cam_picked()
			cam_at = mb.position
			seat_hover = &""
			_press(mb.position)
		return
	if not _pressed:
		return
	_release_press()
	get_viewport().set_input_as_handled()
	if not cam_held:
		return
	if mb.position.distance_to(_press_at) < CLICK_PX * CabinetLayout.scale_for(size):
		_cam_drag = false   # a click: the camera follows the mouse to a seat
		return
	var w := seat_at(mb.position)
	if w != &"" and drop_cam(w):
		return
	cam_held = false
	_cam_drag = false
	seat_hover = &""
	cam_at = cam_home()
	_cam_back()
	queue_redraw()


## M64.15: the camera was just picked up: a little wobble, a surprised face.
func _cam_picked() -> void:
	_cam_wobble = CAM_WOBBLE_S
	_cam_hang = 0.0
	_cam_turns = 0
	_cam_prev = cam_at
	_cam_vel = Vector2.ZERO


## M64.15: let go over no seat: back to the middle, with a word.
func _cam_back() -> void:
	_cam_dizzy = 0.0
	_cam_wobble = 0.0
	cam_tilt = 0.0
	cam_face = &""
	_say(A_CAM_BACK, &"thinking")


func _cam_reset() -> void:
	cam_face = &""
	cam_tilt = 0.0
	_cam_wobble = 0.0
	_cam_dizzy = 0.0
	_cam_settle = 0.0
	_cam_hang = 0.0
	_cam_turns = 0
	_cam_told_shake = false
	_cam_told_hang = false
	_cam_prev = cam_at
	_cam_vel = Vector2.ZERO


## M64.15: one step of the carried AI's reactions (real seconds; tests call it): dizzy when moved too
## quickly or shaken (with a line, once a hold), surprised and wobbling when picked up, worried (with a
## line) when left hanging. Under reduce flashing the faces and lines stay, the sway does not.
func seat_step(dt: float) -> void:
	if dt <= 0.0:
		return
	_cam_t += dt
	if not cam_held:
		_cam_prev = cam_at
		cam_tilt = 0.0
		if _cam_settle > 0.0:
			_cam_settle -= dt
			cam_face = &"happy" if _cam_settle > 0.0 else &""
		elif step == LAYOUT:
			cam_face = &""
		return
	var sc := CabinetLayout.scale_for(size)
	var v := (cam_at - _cam_prev) / dt / maxf(sc, 0.01)
	_cam_prev = cam_at
	_cam_vel = _cam_vel.lerp(v, clampf(dt * 14.0, 0.0, 1.0))
	_cam_hang += dt
	_cam_turn_t += dt
	_cam_wobble = maxf(0.0, _cam_wobble - dt)
	_cam_dizzy = maxf(0.0, _cam_dizzy - dt)
	if v.length() > CAM_FAST:
		_cam_dizzy = maxf(_cam_dizzy, 0.9)
		_cam_hang = 0.0
	var dir := signf(v.x) if absf(v.x) > CAM_FAST * 0.3 else 0.0
	if dir != 0.0:
		if _cam_dir != 0.0 and dir != _cam_dir:
			_cam_turns = _cam_turns + 1 if _cam_turn_t <= CAM_SHAKE_S else 1
			_cam_turn_t = 0.0
		_cam_dir = dir
	if _cam_turns >= CAM_SHAKES:
		_cam_turns = 0
		_cam_dizzy = 2.0
		if not _cam_told_shake:
			_cam_told_shake = true
			_say(A_CAM_SHAKE, &"panic")
	if _cam_hang >= CAM_HANG_S and not _cam_told_hang:
		_cam_told_hang = true
		_say(A_CAM_HANG, &"worried")
	if _cam_dizzy > 0.0:
		cam_face = &"panic"
	elif _cam_wobble > 0.0:
		cam_face = &"surprised"
	elif _cam_told_hang and _cam_hang >= CAM_HANG_S:
		cam_face = &"worried"
	else:
		cam_face = &"surprised" if _cam_vel.length() > CAM_FAST * 0.35 else &"idle"
	if SaveGame.reduce_flashing():
		cam_tilt = 0.0
		return
	# The body lags behind the hand, wobbles when grabbed, and reels while dizzy.
	var sway := clampf(-_cam_vel.x / 3200.0, -0.5, 0.5)
	sway += sin(_cam_t * 34.0) * 0.22 * (_cam_wobble / CAM_WOBBLE_S)
	if _cam_dizzy > 0.0:
		sway += sin(_cam_t * 11.0) * 0.16
	cam_tilt = lerpf(cam_tilt, sway, clampf(dt * 16.0, 0.0, 1.0))


## M64.15: the frame's own body (the real mascot, in the look) rides the camera in the hand: over this
## node's plate, at the camera's box, tilted by its sway, wearing its reaction. Back to the frame's
## after the seat. False: there is no body to move (the plain stand-in is drawn).
func _carry_body() -> bool:
	var b: Variant = frame.get(&"blob") if frame != null and is_instance_valid(frame) else null
	if b == null or not is_instance_valid(b):
		return false
	var blob := b as Control
	var carried := cam_in_hand()
	blob.set(&"mood_override", cam_face if (carried or _cam_settle > 0.0) else &"")
	if not carried:
		if blob.z_index != 0:
			blob.z_index = 0
			blob.rotation = 0.0
			if frame.layout.has("blob"):
				blob.call(&"place", frame.layout.blob)
		return false
	var sc := CabinetLayout.scale_for(size)
	var r := cam_rect()
	var at := (r.position + (CabinetLayout.BLOB.position - CabinetLayout.HOST.position) * sc).round()
	var want := (CabinetLayout.BLOB.size * sc).round()
	if blob.size != want:
		blob.call(&"place", Rect2(at, want))
	blob.position = at
	blob.pivot_offset = Vector2(want.x * 0.5, want.y * 0.85)
	blob.rotation = cam_tilt
	blob.z_index = 2
	return blob.visible


## M64.12/M64.13: P2 on screen: the four edge seats (mint, the one the camera is held toward gold),
## that seat's border growing in from its edge as the camera nears it (the band or the column the
## drop pops), the tip at the view's top (off the player), and the camera itself.
func _draw_seats() -> void:
	var sc := CabinetLayout.scale_for(size)
	var a := CabinetLayout.art_px(sc)
	var size_t := CabinetLayout.text_px(2, sc)
	var pulse := _pulse()
	var all := seats()
	if cam_held and seat_hover != &"":
		var g := float(_edge(cam_at)[1])
		var l := CabinetLayout.layout_for(size, false, seat_hover)
		var r: Rect2 = l.get("column", l.deck)
		var at := r.position + CabinetFrame.pop_offset(l) * (1.0 - g)
		CabinetArt.draw9_rect(self, &"deck", Rect2(at.round(), r.size), a)
		if g > 0.6:
			var box := seat_cam(seat_hover)
			box.position += CabinetFrame.pop_offset(l) * (1.0 - g) if not bool(l.get("cam_on_view", false)) else Vector2.ZERO
			draw_rect(box, Color(CabinetArt.c(&"mint"), 0.25))
			draw_rect(box, CabinetArt.c(&"mint_hi"), false, maxf(2.0, 2.0 * sc))
	for id: StringName in all:
		var r: Rect2 = all[id]
		var lit := cam_held and seat_hover == id
		var col := CabinetArt.c(&"gold") if lit else CabinetArt.c(&"mint")
		draw_rect(r, Color(col, 0.05 + 0.06 * pulse + (0.12 if lit else 0.0)))
		var edge := r
		match id:
			HudStyle.BOTTOM:
				edge = Rect2(r.position.x, r.end.y - 3.0 * a, r.size.x, 3.0 * a)
			HudStyle.TOP:
				edge = Rect2(r.position, Vector2(r.size.x, 3.0 * a))
			HudStyle.SIDE:
				edge = Rect2(r.end.x - 3.0 * a, r.position.y, 3.0 * a, r.size.y)
			_:
				edge = Rect2(r.position, Vector2(3.0 * a, r.size.y))
		draw_rect(edge, Color(col, 0.55 + 0.3 * pulse))
		var label := String(SEAT_LABEL[id]) + ("  (now)" if id == HudStyle.layout() and (_rework() or reseat) else "")
		var tw := RailFrame.text_w(label, size_t, true)
		_text(Vector2(r.get_center().x - tw * 0.5, r.get_center().y - size_t * 0.5), label, size_t,
				CabinetArt.c(&"gold_hi") if lit else CabinetArt.c(&"mint_hi"), HORIZONTAL_ALIGNMENT_LEFT)
	# The tip: at the view's top, under the top seat (the player is in the middle).
	var tip := TIP_SEAT
	var top: Rect2 = all[HudStyle.TOP]
	var bw := 560.0 * sc
	var bx := Rect2(Vector2(roundf(top.get_center().x - 150.0 * sc - bw * 0.5), top.end.y + roundf(10.0 * sc)), Vector2(bw, roundf(30.0 * sc)))
	var ts := RailFrame.fit(tip, size_t, bx.size.x - 24.0 * sc, false, 9)
	draw_rect(bx, Color(CabinetArt.c(&"ink"), 0.8))
	RailFrame.text(self, Vector2(bx.position.x, bx.position.y + (bx.size.y - ts) * 0.5 - sc), tip, ts,
			CabinetArt.c(&"mint_hi"), false, HORIZONTAL_ALIGNMENT_CENTER, bx.size.x)
	_draw_cam(cam_rect(), a)


## The AI's camera as a piece: the cabinet's camera plate with its corner brackets and the body.
func _draw_cam(r: Rect2, a: float) -> void:
	CabinetArt.draw9_rect(self, &"corner_plate", r, a)
	var ink := CabinetArt.c(&"ink")
	var gold := CabinetArt.c(&"gold")
	var l := 4.0 * a
	for c: Vector2 in [r.position + Vector2(3, 3) * a, Vector2(r.end.x - 3.0 * a, r.position.y + 3.0 * a)]:
		var sx := 1.0 if c.x < r.get_center().x else -1.0
		draw_rect(Rect2(c - Vector2(0 if sx > 0 else a, 0), Vector2(a, l)), gold)
		draw_rect(Rect2(Vector2(c.x if sx > 0 else c.x - l, c.y), Vector2(l, a)), gold)
	if not body_carried:   # M64.15: no frame body to carry (a bare test): the plain stand-in
		var body := r.get_center() + Vector2(0, 4.0 * a)
		var rad := minf(r.size.x, r.size.y) * 0.28
		draw_circle(body, rad, CabinetArt.c(&"mint"))
		draw_rect(Rect2(body + Vector2(-rad * 0.4, -rad * 0.25), Vector2(a, 2.0 * a)), ink)
		draw_rect(Rect2(body + Vector2(rad * 0.4 - a, -rad * 0.25), Vector2(a, 2.0 * a)), ink)
	draw_rect(Rect2(Vector2(r.position.x + 3.0 * a, r.end.y - 6.0 * a), Vector2(2, 2) * a), CabinetArt.c(&"coral"))


func _rework() -> bool:
	var asks := game.get(&"flow_asks") as FlowAsks if game != null and is_instance_valid(game) else null
	return asks != null and asks.fork != null and asks.is_rework(BASE_FORK)


## Layout card `i` is picked: the cabinet transforms into it (M64.3), then P2's ask is answered.
func pick_layout(i: int) -> void:
	if step != LAYOUT or i < 0 or i >= HudStyle.LAYOUTS.size():
		return
	var id := HudStyle.LAYOUTS[i]
	_drop_layout_row()
	# M64.3 (P2): every part of the HUD moves from where it is now, one after the other. M64.13: a drop
	# pops the border in at once (short), the camera flying from where it was let go.
	var morph := frame != null and bool(frame.call(&"begin_pop", cam_rect()) if not Skins.ui_waiting() else frame.call(&"begin_morph"))
	HudStyle.set_layout(id)
	_unseat_done()
	Settings.commit()
	# M64.2 (PLAN v10.1 0.11.1 decision 4): the game HUD lands on this answer: the frame, the chat
	# and the mascot take the look now, in the layout just picked (nothing when they already had).
	Skins.land_ui()
	var t: Variant = frame.host.get(&"terminal") if frame != null and frame.host != null else null
	if t != null and is_instance_valid(t):
		(t as Node).call(&"you_said", String(LAYOUT_NAME[id]).to_lower())
	_say(LAYOUT_LINE[id], &"happy")
	step = MORPH
	_morph_wait = (float(frame.call(&"morph_len")) + MORPH_TAIL_S) if morph else 0.0
	if not morph:
		_answer_pass()


## M64.13: the AI is seated (or the ask was answered without it): the frame leaves NONE.
func _unseat_done() -> void:
	if frame != null and is_instance_valid(frame) and bool(frame.get(&"unseated")):
		frame.set(&"unseated", false)
		if frame.host != null and frame.host.has_method(&"relayout"):
			frame.host.call(&"relayout")


## M64.3: the open HUD pass is done: its one answer (FlowAsks applies it on its next tick).
func _answer_pass() -> void:
	_morph_wait = -1.0
	var asks := game.get(&"flow_asks") as FlowAsks if game != null and is_instance_valid(game) else null
	if asks != null and asks.is_open() and asks.fork != null and asks.fork.confirm:
		asks.answer(0)


# --- M64.3: P3 and P4, the pieces placed while the player roams ---------------------------------------

## M64.4 (the flow review's C3): P3's pieces that exist now: life and kills, the dash only once it
## has shipped. M64.6: on a save with no dash, P3 teaches it (DashLesson) and its piece joins the
## tray then (_on_dash_offered). A dash that never went through a P3 (an older save) lands where the
## player's life went (end_arrange; the plan's default, PLAN section 9).
static func player_pieces() -> Array[StringName]:
	var out: Array[StringName] = []
	for p in P3_PIECES:
		if p != HudStyle.DASH or Unlocks.has_basic(&"dash"):
			out.append(p)
	return out


## M64.4: the open pass is a rework (the last ask sent the player back to it): its pieces open
## where they are, outlined as draggable, and the AI says one line (the pass's again question).
func reworking() -> bool:
	var asks := game.get(&"flow_asks") as FlowAsks if game != null and is_instance_valid(game) else null
	return step == ARRANGE and asks != null and asks.is_rework(pass_fork)


## The pass `fork_id` opens with `pieces`: the ones not built yet appear in the tray one after the
## other (P4: each with its lines); the ones already built stay where they are (a rework) and the
## CONFIRM shows once nothing is left in the tray.
func begin_arrange(fork_id: StringName, pieces: Array[StringName]) -> void:
	close()
	pass_fork = fork_id
	step = ARRANGE
	arranging = pieces.duplicate()
	tray.clear()
	_to_show.clear()
	held = &""
	confirm_up = false
	loose.clear()
	for p in arranging:
		if _fresh(p):
			if p != GENRE_PIECE:
				HudStyle.reveal(p)   # M64.15: it shows where the game shows it, then comes loose
			_to_show.append(p)
	_show_wait = DETACH_S
	_opened_placed = _to_show.is_empty()
	if _opened_placed and not reworking():
		_say(P_REWORK)   # M64.4: a rework's own question already says it (one line, not three)
	queue_redraw()


## M64.3 fix: while a pass arranges a piece that may go in the panel (life, kills, dash, the
## ammo), the frame keeps the panel's room open (CabinetFrame.panel_used): the caption gives it up
## and the empty panel shows where the piece would land, so its drop zone never covers the bubble.
func reserves_panel() -> bool:
	if step != ARRANGE:
		return false
	for p in arranging:
		if p != GENRE_PIECE:
			return true
	return false


## Piece `p` has no place yet in this pass (P3: not built; P4: the genre's UI never placed, or the
## ammo not built). On a rework everything is placed already.
func _fresh(p: StringName) -> bool:
	var asks := game.get(&"flow_asks") as FlowAsks if game != null and is_instance_valid(game) else null
	if asks != null and asks.is_rework(pass_fork):
		return false   # M64.4: also a rework of a pass answered in an earlier chapter (P3 in the show)
	if p == GENRE_PIECE:
		return HudStyle.genre_ui() == &""
	return not HudStyle.shown(p) or pass_fork == GENRE_FORK


## The pass closed (its CONFIRM, or a tool's answer): every piece is where it was put; one still in
## the tray goes to its place (the default one).
func end_arrange() -> void:
	for p in tray + _to_show:
		if p != GENRE_PIECE:
			HudStyle.reveal(p)
	if held != &"" and held != GENRE_PIECE:
		HudStyle.reveal(held)
	if pass_fork == PLAYER_FORK:
		if not HudStyle.DASH in arranging and HudStyle.moved(HudStyle.DASH) == &"":
			HudStyle.set_place(HudStyle.DASH, HudStyle.assigned(HudStyle.HP))   # M64.4: by your life
		HudStyle.build_all()
	Settings.commit()
	tray.clear()
	loose.clear()
	_to_show.clear()
	arranging.clear()
	held = &""
	piece = &""
	pass_fork = &""
	confirm_up = false
	_fly = -1.0
	_release_press()
	step = IDLE
	queue_redraw()


func _arrange_step(delta: float) -> void:
	for lp: StringName in loose:   # M64.15: the loose pieces fall
		loose[lp].t = float(loose[lp].t) + delta
	if not _to_show.is_empty():
		_show_wait -= delta
		if _show_wait <= 0.0:
			var p: StringName = _to_show.pop_front()
			_detach(p)
			if pass_fork == GENRE_FORK and slot_mode:
				for l: String in SLOT_LINES:
					_say(l, &"happy")
				_show_wait = LINE_S
			elif pass_fork == GENRE_FORK:
				for l: String in (P4_LINES.get(frame.path_kind(), {}) as Dictionary).get(p, []):
					_say(l, &"happy")
				_show_wait = LINE_S
			else:
				_say(String(P3_LINE.get(p, "")), &"happy")
				_show_wait = APPEAR_S
	_check_ready()


## M64.6 (PLAN v10.3 0.15.1 item 4): the dash was just taught in P3 ("where do you want it?"): its
## piece joins the tray now (the AI's question is its line), to be placed like the others.
func _on_dash_offered() -> void:
	if step != ARRANGE or pass_fork != PLAYER_FORK or HudStyle.DASH in arranging:
		return
	arranging.append(HudStyle.DASH)
	HudStyle.reveal(HudStyle.DASH)   # M64.15: it shows around the player, then comes loose like the others
	_to_show.append(HudStyle.DASH)
	_show_wait = DETACH_S
	queue_redraw()


## M64.8 (PLAN v10.4 0.15.3 item 7): P3's first pieces (the life, the kills) are all placed: none
## still to appear, in the tray, held or flying. True outside P3's arranging (nothing to wait for),
## and where this node does not present P3 (a tool host: the hashed runs keep their timing).
func player_pieces_placed() -> bool:
	if step != ARRANGE or pass_fork != PLAYER_FORK or not auto_on():
		return true
	return _to_show.is_empty() and tray.is_empty() and held == &"" and _fly < 0.0


## M64.6: the dash lesson still runs in P3 (its piece is not offered yet): no CONFIRM.
func _lesson_holds() -> bool:
	var lesson: Variant = game.get(&"dash_lesson") if game != null and is_instance_valid(game) else null
	return lesson != null and is_instance_valid(lesson) and (lesson as DashLesson).holds_confirm()


## Every piece of the pass has a place: the CONFIRM shows in the chat (once).
func _check_ready() -> void:
	if confirm_up or not _to_show.is_empty() or not tray.is_empty() or held != &"" or _fly >= 0.0:
		return
	if pass_fork == PLAYER_FORK and _lesson_holds():
		return
	var asks := game.get(&"flow_asks") as FlowAsks if game != null and is_instance_valid(game) else null
	if asks == null or not asks.is_open() or asks.fork == null or asks.fork.id != pass_fork:
		return
	confirm_up = true
	if not asks.is_rework(pass_fork) and not _opened_placed:
		_say(P_READY)
	if game.has_method(&"open_chat"):
		game.call(&"open_chat", asks.fork)


## M64.15 (owner: no pile): piece `p` comes loose from where the game shows it. M64.16 (owner: "drop
## from the screen, like out of the game"): it falls out of the game picture, past the arena, and
## comes to rest on the cabinet's bottom edge (floor_spot); it lies there (in `tray`, the pieces with
## no place yet) until the player picks it up.
func _detach(p: StringName) -> void:
	var v := view_rect()
	var s := _s()
	var from := Vector2(v.get_center().x, v.end.y - 260.0 * s)   # the genre's: over the arena's bottom
	if p != GENRE_PIECE:
		var b := piece_box(p)
		if b.size.x > 0.0:
			from = b.get_center()
		HudStyle.hide(p)
	tray.append(p)
	_drop_loose(p, from)


## M64.16: loose piece `p` falls from `from` to its spot on the floor (at once under reduce flashing).
func _drop_loose(p: StringName, from: Vector2) -> void:
	var to := floor_spot(p, from.x)
	var dur := clampf(FALL_S * sqrt(maxf(1.0, absf(to.y - from.y)) / (FALL_PX * _s())), FALL_S, FALL_MAX_S)
	loose[p] = {"from": from, "to": to, "t": dur if SaveGame.reduce_flashing() else 0.0, "dur": dur}


## M64.16: the floor the loose pieces lie on: the cabinet's bottom edge, outside the game picture
## (window px: its y, and the x span clear of the AI's camera and panel on a bottom band).
func floor_line() -> Rect2:
	var s := _s()
	var f: Rect2 = frame.layout.get("frame", Rect2(Vector2.ZERO, size))
	var v := view_rect()
	var left := f.position.x + 30.0 * s
	if HudStyle.layout() == HudStyle.BOTTOM:
		var l := _full_layout()
		left = maxf(left, ((l.vitals as Rect2).end.x if l.has("vitals") else (l.host as Rect2).end.x) + 30.0 * s)
	var y := maxf(v.end.y, f.end.y - 4.0 * s)
	return Rect2(left, y, maxf(1.0, f.end.x - 30.0 * s - left), 0.0)


## M64.16: where loose piece `p` comes to rest when it falls at window x `x`: standing on the floor,
## inside its span, never on another loose piece.
func floor_spot(p: StringName, x: float) -> Vector2:
	var s := _s()
	var line := floor_line()
	var sz := ghost_size(p, 2.0)
	var lo := line.position.x + sz.x * 0.5
	var hi := maxf(lo, line.end.x - sz.x * 0.5)
	var at := Vector2(clampf(x, lo, hi), line.position.y - sz.y * 0.5)
	for n in 6:   # step aside from the ones already lying there
		var hit := false
		for q: StringName in loose:
			if q == p or not tray.has(q):
				continue
			var gap := (sz.x + ghost_size(q, 2.0).x) * 0.5 + (2.0 * GRAB + 12.0) * s
			var qx: float = (loose[q].to as Vector2).x
			if absf(qx - at.x) < gap:
				at.x = qx + gap if qx + gap <= hi else qx - gap
				hit = true
		if not hit:
			break
	at.x = clampf(at.x, lo, hi)
	return at.round()


## M64.16: the layout changed under the loose pieces (a re-seat): each one lies on the new floor.
func _relay_loose() -> void:
	for q: StringName in loose.keys():
		if tray.has(q):
			var to := floor_spot(q, (loose[q].to as Vector2).x)
			loose[q] = {"from": to, "to": to, "t": FALL_S, "dur": FALL_S}


## M64.15: a fall's progress 0..1 with one small bounce at the end (M64.16: it speeds up as it falls).
static func fall_k(t: float, dur := FALL_S) -> float:
	var k := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	if k < 0.7:
		return pow(k / 0.7, 2.0)
	return 1.0 - 0.1 * sin((k - 0.7) / 0.3 * PI)


## The loose pieces: piece -> its centre now (window px), where it fell (mid-fall: on its way).
func tray_slots() -> Dictionary:
	var out := {}
	for p in tray:
		var l: Dictionary = loose.get(p, {})
		if l.is_empty():
			out[p] = centre()
			continue
		out[p] = (l.from as Vector2).lerp(l.to, fall_k(float(l.t), float(l.get("dur", FALL_S)))).round()
	return out


## M64.15: a loose piece lies a little crooked (none under reduce flashing; by its place in PLACED, no RNG).
func loose_tilt(p: StringName) -> float:
	if SaveGame.reduce_flashing():
		return 0.0
	var l: Dictionary = loose.get(p, {})
	var k := fall_k(float(l.get("t", FALL_S)), float(l.get("dur", FALL_S)))
	return (0.16 if HudStyle.PLACED.find(p) % 2 == 0 else -0.13) * k


## The box a piece sits in now, to pick it up again (window px; zero size: not on screen).
## M64.16 (owner: the hit boxes match what is drawn): a loose piece's box is its drawn plate; a piece
## on the view is its drawn box on its corner plate or around the player (the hearts' row, the dash's
## ring, the count); a piece in the panel is its own slot, flat or upright; each with GRAB around it.
func piece_box(p: StringName) -> Rect2:
	var g := GRAB * _s()
	if tray.has(p):
		var c: Vector2 = tray_slots()[p]
		var sz := ghost_size(p, 2.0)
		return Rect2(c - sz * 0.5, sz).grow(g)
	if p == GENRE_PIECE:
		return zone_of(current_of(p), p)
	var at := HudStyle.place(p)
	if at in HudStyle.CORNERS:
		var cn: Control = frame.get(&"corners")
		if cn != null and is_instance_valid(cn):
			var r: Rect2 = cn.call(&"piece_rect", p)
			return Rect2(r.position + cn.position, r.size).grow(g) if r.size.x > 0.0 else Rect2()
	elif at == HudStyle.IN_PANEL:
		var vit: Node = frame.get(&"vitals")
		if vit != null and is_instance_valid(vit):   # M64.14: the piece's own slot in the panel's look
			var r: Rect2 = vit.call(&"piece_rect", p)
			return r.grow(g) if r.size.x > 0.0 else r
	elif at == HudStyle.ON_PLAYER:
		return player_piece_box(p).grow(g)
	return Rect2()


## M64.16: piece `p` as it is drawn around the player (CabinetPlayerHud's own geometry), window px;
## the whole zone around the player when there is no player HUD to read.
func player_piece_box(p: StringName) -> Rect2:
	var ph: Variant = frame.get(&"player_hud") if frame != null else null
	if ph == null or not is_instance_valid(ph) or not (ph as Node).is_inside_tree():
		return zone_of(HudStyle.ON_PLAYER, p)
	var hud := ph as Node
	var cell: float = float(hud.get(&"CELL")) * float(frame.layout.get("k", 1.0))   # one art px on screen
	var c := player_at()
	var r := Rect2i()
	match p:
		HudStyle.HP:
			var n: int = maxi(1, (hud.call(&"hearts") as Array).size())
			r = Rect2i(hud.call(&"hearts_at"), Vector2i(n * HudKit.HEART_STEP - 1, HudKit.HEART_H))
		HudStyle.DASH:
			r = hud.call(&"ring_rect")
		HudStyle.COUNT:
			var cd: Dictionary = hud.call(&"count")
			r = Rect2i(cd.at, Vector2i(10 + maxi(1, String(cd.text).length()) * 4, 8))
		HudStyle.AMMO:
			r = hud.call(&"rounds_rect")
	if r.size.x <= 0:
		return zone_of(HudStyle.ON_PLAYER, p)
	return Rect2(c + Vector2(r.position) * cell, Vector2(r.size) * cell)


## Where piece p is placed now (the genre's UI: its setting, the default one before).
func current_of(p: StringName) -> StringName:
	if p == GENRE_PIECE:
		return HudStyle.STRIP if frame.genre_strip() else HudStyle.IN_PANEL
	return HudStyle.assigned(p)


## The piece under window point `at`, &"" none. M64.16: where two boxes overlap, the piece whose box's
## centre is nearest wins (a loose piece, a placed one, the genre's zone alike).
func piece_at(at: Vector2) -> StringName:
	var best: StringName = &""
	var best_d := INF
	for p in arranging:
		if _to_show.has(p):
			continue
		var b := piece_box(p)
		if b.size.x > 0.0 and b.has_point(at):
			var d := at.distance_to(b.get_center())
			if d < best_d:
				best_d = d
				best = p
	return best


## Picks piece p up (a press on it): it follows the mouse until dropped.
func pick_up(p: StringName, at: Vector2) -> void:
	held = p
	piece = p
	held_from = &"tray" if tray.has(p) else current_of(p)
	tray.erase(p)
	if p != GENRE_PIECE:
		HudStyle.hide(p)
	ghost = at
	_grab = Vector2.ZERO
	_dragging = true
	hover = &""
	queue_redraw()


## The held piece goes to `where` (a drop, or a click on a place). False: not one of its places.
func drop_at(where: StringName) -> bool:
	if held == &"" or not where in places():
		return false
	var p := held
	if p == GENRE_PIECE:
		HudStyle.set_genre_ui(where)
	else:
		HudStyle.set_place(p, where)
	var merged := false
	if where in HudStyle.CORNERS and p != GENRE_PIECE:
		for o in HudStyle.PLACED:
			if o != p and HudStyle.place(o) == where:
				merged = true
	if merged:
		_say(A_MERGED, &"happy")
	_fly_piece = p
	_fly_from = ghost
	_fly_to = zone_of(where, p).get_center() if where != HudStyle.ON_PLAYER else player_at()
	held = &""
	hover = &""
	_dragging = false
	if SaveGame.reduce_flashing():
		_land()
	else:
		_fly = 0.0
	queue_redraw()
	return true


## The held piece goes back where it came from (a drop on nothing).
func put_back() -> void:
	if held == &"":
		return
	var p := held
	held = &""
	piece = &""
	_dragging = false
	hover = &""
	if held_from == &"tray":
		tray.append(p)
		_drop_loose(p, ghost)   # M64.16: let go over nothing, it falls back to the floor
	elif p != GENRE_PIECE:
		HudStyle.reveal(p)
	queue_redraw()


func _release_press() -> void:
	_pressed = false
	HumanInput.hud_drag = false


func _arrange_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if mm != null:
		if held != &"":
			ghost = mm.position
			hover = hit(mm.position)
			queue_redraw()
		return
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or _fly >= 0.0:
		return
	if mb.pressed:
		if held != &"" and not _dragging:   # picked up by a click: this click puts it down
			var w := hit(mb.position)
			if w == &"" or not drop_at(w):
				put_back()
			_press(mb.position)
			return
		var p := piece_at(mb.position)
		if p != &"":
			pick_up(p, mb.position)
			_press(mb.position)
		return
	if not _pressed:
		return
	_release_press()
	get_viewport().set_input_as_handled()
	if held == &"":
		return
	if mb.position.distance_to(_press_at) < CLICK_PX * _s():
		_dragging = false   # a click: the piece stays picked up and follows the mouse to a place
		return
	var w := hit(mb.position)
	if w != &"" and drop_at(w):
		return
	put_back()


func _press(at: Vector2) -> void:
	_pressed = true
	_press_at = at
	HumanInput.hud_drag = true   # the press is ours: no shot while it is down
	get_viewport().set_input_as_handled()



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
	if not yes:
		_tell_switch()   # M64.15: the preset may fill the panel: its style is the switch on it
	queue_redraw()


# --- M64.14: the panel's look ---------------------------------------------------------------------------

## The panel's look is still to ask: never picked, something is given to the panel, and this node may
## ask (a live flow chapter, a test's `force`, or the options' placing).
func wants_look() -> bool:
	return HudStyle.panel_look_picked() == &"" and HudStyle.panel() and (auto_on() or _edit)


func ask_look() -> void:
	if step == LOOK:
		return
	_look_back = step
	_look_filter = mouse_filter
	step = LOOK
	look_hover = -1
	_hold(true)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_say(Q_LOOK)
	queue_redraw()


## Look `i` (HudStyle.PANEL_LOOKS index) is picked; the placing goes on where it was.
func answer_look(i: int) -> void:
	if step != LOOK or i < 0 or i >= HudStyle.PANEL_LOOKS.size():
		return
	var look := HudStyle.PANEL_LOOKS[i]
	HudStyle.set_panel_look(look)
	Settings.commit()
	_say(String(A_LOOK[look]), &"happy")
	_close_look()


## The look question closes: back to the step it interrupted (the placing's next piece, or P3's tray).
func _close_look() -> void:
	step = _look_back
	_look_back = IDLE
	look_hover = -1
	mouse_filter = _look_filter
	if not holding():
		_hold(false)
	if step == ARRANGE:
		_check_ready()
	elif step == PLACE or step == GENRE or step == IDLE:
		if piece == &"" and not queue.is_empty():
			_next()
		elif piece == &"" and step != IDLE:
			_finish()
	queue_redraw()


# --- M64.15: the panel's style switch, the slot's preview switch ---------------------------------------

## The frame's real path kind (never the slot's preview).
func live_kind() -> StringName:
	if frame == null or not is_instance_valid(frame):
		return &""
	if frame.get(&"preview_kind") != &"" and frame.get(&"live_kind") == &"":
		return &""
	return frame.path_kind()


## The slot previews a genre now: placed, at rest, no genre live.
func preview_on() -> bool:
	if not slot_mode or HudStyle.genre_ui() == &"" or game == null or not is_instance_valid(game):
		return false
	return held != GENRE_PIECE and not tray.has(GENRE_PIECE) and not _to_show.has(GENRE_PIECE) \
			and not (_fly >= 0.0 and _fly_piece == GENRE_PIECE)


func _sync_preview() -> void:
	if frame != null and is_instance_valid(frame):
		frame.set(&"preview_kind", preview_kind if preview_on() else &"")


## The slot's switch shows: the genre pass is open on a placed slot.
func slot_switch_on() -> bool:
	return preview_on() and step == ARRANGE and pass_fork == GENRE_FORK


## The slot previews genre `kind` (a GenrePreview.KINDS id); the AI names it.
func set_preview(kind: StringName) -> void:
	if not kind in GenrePreview.KINDS or kind == preview_kind:
		return
	preview_kind = kind
	_sync_preview()
	_say(String(SLOT_SHOW.get(kind, "")), &"happy")
	queue_redraw()


## The first time something is in the panel and its style was never picked: one line about the switch.
func _tell_switch() -> void:
	if _switch_told or HudStyle.panel_look_picked() != &"" or not HudStyle.panel():
		return
	_switch_told = true
	_say(Q_SWITCH)


## The panel's style switch shows: something is in the panel and HUD customization is open (a pass, the
## options' placing, or the last ask and its rework ask), and the chat is not over it.
func style_switch_on() -> bool:
	if frame == null or not is_instance_valid(frame) or not bool(frame.on) or not frame.layout.has("vitals"):
		return false
	if not HudStyle.panel() or step == LAYOUT or step == MORPH or step == LOOK or step == MOVE:
		return false
	if step == ARRANGE or step == PLACE or step == GENRE:
		return true
	var asks := game.get(&"flow_asks") as FlowAsks if game != null and is_instance_valid(game) else null
	if asks == null or not asks.is_open() or asks.fork == null or not auto_on():
		return false
	return asks.fork.id in [HudBeats.CHECK, HudBeats.REWORK] and not (HudStyle.layout() == HudStyle.SIDE and bool(frame.call(&"chat_open")))


## A row of `n` chips `w` design px wide beside zone `z`: over a low band, under a high one, into the
## view from a column. `dx`: design px along the zone.
func _chips(z: Rect2, n: int, w: float, dx := 0.0) -> Array[Rect2]:
	var s := _s()
	var h := 32.0 * s
	var total := n * w * s + (n - 1) * 4.0 * s
	var at := Vector2(z.position.x + dx * s, z.position.y - h - 26.0 * s)   # clear of the band's border
	match HudStyle.layout():
		HudStyle.TOP:
			at.y = z.end.y + 26.0 * s
		HudStyle.SIDE:
			at = Vector2(z.position.x - total - 30.0 * s, z.position.y + dx * s)
		HudStyle.LEFT:
			at = Vector2(z.end.x + 30.0 * s, z.position.y + dx * s)
	# Never under the AI's bubble: past its end.
	var cap: Rect2 = frame.layout.get("cap", Rect2())
	if cap.size.x > 0.0 and cap.grow(6.0 * s).intersects(Rect2(at, Vector2(total, h))):
		at.x = cap.end.x + 14.0 * s
	var out: Array[Rect2] = []
	for i in n:
		out.append(Rect2(Vector2(at.x + i * (w + 4.0) * s, at.y).round(), Vector2(w * s, h).round()))
	return out


## The style switch's two chips (HudStyle.PANEL_LOOKS order), window px.
func style_chips() -> Array[Rect2]:
	return _chips(frame.layout.vitals, 2, 124.0)


## The slot switch's chips (GenrePreview.KINDS order), window px: by the slot's place.
func slot_chips() -> Array[Rect2]:
	var z := zone_of(current_of(GENRE_PIECE), GENRE_PIECE)
	if current_of(GENRE_PIECE) == HudStyle.STRIP:
		var s := _s()
		var out: Array[Rect2] = []
		for i in 3:
			out.append(Rect2(Vector2(z.end.x - (3 - i) * 154.0 * s, z.position.y - 40.0 * s).round(), Vector2(150, 32) * s))
		return out
	return _chips(z, 3, 150.0, 40.0 if HudStyle.column() else 200.0)


## Panel look `i` is picked on the switch.
func pick_style(i: int) -> void:
	if i < 0 or i >= HudStyle.PANEL_LOOKS.size() or HudStyle.PANEL_LOOKS[i] == HudStyle.panel_look_picked():
		return
	_switch_told = true
	HudStyle.set_panel_look(HudStyle.PANEL_LOOKS[i])
	Settings.commit()
	_say(String(A_LOOK[HudStyle.PANEL_LOOKS[i]]), &"happy")
	queue_redraw()


## A left press at `at` on one of the switches: handled here (true). Nothing while a piece is in the hand.
func switch_press(at: Vector2) -> bool:
	if held != &"" or _fly >= 0.0:
		return false
	if style_switch_on():
		var cs := style_chips()
		for i in cs.size():
			if cs[i].has_point(at):
				pick_style(i)
				return true
	if slot_switch_on():
		var ks := slot_chips()
		for i in ks.size():
			if ks[i].has_point(at):
				set_preview(GenrePreview.KINDS[i])
				return true
	return false


func _draw_chip(r: Rect2, label: String, lit: bool) -> void:
	var s := _s()
	draw_rect(r.grow(2.0 * s), CabinetArt.c(&"ink"))
	draw_rect(r, CabinetArt.c(&"gold") if lit else CabinetArt.c(&"metal_lo"))
	# The pixel font's own sizes only (a size in between draws broken letters).
	var size := CabinetLayout.text_px(2, s)
	if RailFrame.text_w(label, size, true) > r.size.x - 6.0:
		size = CabinetLayout.text_px(1, s)
	RailFrame.text(self, Vector2(r.position.x, r.position.y + (r.size.y - size) * 0.5 - 6.0 * s), label, size,
			CabinetArt.c(&"ink") if lit else CabinetArt.c(&"mint_hi"), true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_switches() -> void:
	if style_switch_on():
		var cs := style_chips()
		for i in cs.size():
			_draw_chip(cs[i], String(LOOK_NAME[HudStyle.PANEL_LOOKS[i]]), HudStyle.panel_look() == HudStyle.PANEL_LOOKS[i])
	if slot_switch_on():
		var ks := slot_chips()
		for i in ks.size():
			_draw_chip(ks[i], String(GenrePreview.NAMES[GenrePreview.KINDS[i]]), preview_kind == GenrePreview.KINDS[i])


## The two look cards over the view, window px (HudStyle.PANEL_LOOKS order).
func look_cards() -> Array[Rect2]:
	var s := _s()
	var v := view_rect()
	var w := 460.0 * s
	var h := 420.0 * s
	var x := v.get_center().x - w - 15.0 * s
	var y := v.get_center().y - h * 0.5
	return [Rect2(x, y, w, h), Rect2(x + w + 30.0 * s, y, w, h)]


func hover_look(at: Vector2) -> void:
	var cs := look_cards()
	var h := 0 if cs[0].has_point(at) else (1 if cs[1].has_point(at) else -1)
	if h != look_hover:
		look_hover = h
		queue_redraw()


func _draw_look_cards(size: int) -> void:
	var s := _s()
	var a := _a()
	var up := HudStyle.column()
	var cs := look_cards()
	var on := {HudStyle.HP: true, HudStyle.COUNT: true, HudStyle.DASH: true, HudStyle.AMMO: false}
	for i in cs.size():
		var r := cs[i]
		var look := HudStyle.PANEL_LOOKS[i]
		var lit := look_hover == i
		CabinetArt.draw9_rect(self, &"session" if lit else &"corner_plate", r, a)
		_badge(r.position + Vector2(15, 14) * s, ChoiceCard.key_text(i), lit)
		_text(r.position + Vector2(63, 14) * s, String(LOOK_NAME[look]), size, CabinetArt.c(&"gold_hi") if lit else CabinetArt.c(&"slip"))
		RailFrame.text(self, r.position + Vector2(20, r.size.y / s - 44.0) * s, String(LOOK_PITCH[look]), size,
				CabinetArt.c(&"mint_hi"), false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 40.0 * s)
		# The look itself, in this layout's shape (a band: flat; a column: upright), from a sample reading.
		var box := Vector2(CabinetLayout.panel_slots(look, up, 5).size) * a
		var room := Rect2(r.position + Vector2(20, 64) * s, r.size - Vector2(40, 118) * s)
		var at := (room.get_center() - box * 0.5).round()
		Vitals.draw_look(self, Rect2(at, box), a, look, up, {"snap": LOOK_SAMPLE, "on": on, "s": s, "room": 5,
				"slow": true, "fast": true})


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
	if reseat:
		reseat = false
		cam_held = false
	if step == ARRANGE:
		end_arrange()
	_morph_wait = -1.0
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
	if _genre_active():
		return HudStyle.GENRE_PLACES
	if step == PLACE or (step == ARRANGE and held != &""):
		return HudStyle.open_places()   # M64.10: never the AI's corner
	return [] as Array[StringName]


## The piece being placed is the genre's UI (M62c's question, or P4's held piece).
func _genre_active() -> bool:
	return step == GENRE or (step == ARRANGE and held == GENRE_PIECE)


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
	var landed := _fly_piece
	if _fly_piece != GENRE_PIECE:
		HudStyle.reveal(_fly_piece)
	_fly_piece = &""
	piece = &""
	if landed != GENRE_PIECE and HudStyle.assigned(landed) == HudStyle.IN_PANEL:
		_tell_switch()   # M64.15: no question: the panel's style is the switch on it
	if landed == GENRE_PIECE and slot_mode and not _slot_told:
		_slot_told = true
		_say(SLOT_PLACED, &"happy")
	if step == ARRANGE:   # M64.3: the pass goes on (the player roams; the CONFIRM once all are placed)
		_check_ready()
		queue_redraw()
		return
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
	var kind: StringName = frame.path_kind() if frame.path_kind() != &"" else (preview_kind if slot_mode else &"")
	if HudStyle.column() and kind != &"":
		dock = frame.call(&"column_dock_for", kind, false)   # M64.15: the stacked dock's own room
	return CabinetLayout.layout_for(size, true, HudStyle.layout(), dock)


## The drop zone of place `where` (the player's: the box around its circle).
func zone_of(where: StringName, p: StringName = &"") -> Rect2:
	var s := _s()
	var v := view_rect()
	var genre := _genre_active() or p == GENRE_PIECE
	match where:
		HudStyle.ON_PLAYER:
			var c := player_at()
			return Rect2(c - Vector2.ONE * PLAYER_R * s, Vector2.ONE * PLAYER_R * 2.0 * s)
		HudStyle.IN_PANEL:
			if genre:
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
	var smb := event as InputEventMouseButton   # M64.15: the switches (the panel's style, the slot's preview)
	if smb != null and smb.button_index == MOUSE_BUTTON_LEFT:
		if smb.pressed and switch_press(smb.position):
			_press(smb.position)
			return
		if not smb.pressed and _pressed and step != ARRANGE and step != LAYOUT and not reseat:
			_release_press()
	if reseat:   # M64.16: the camera is in the hand again: only its drop is ours
		_reseat_input(event)
		return
	# M64.16: a press on the AI's camera while the HUD is being set up picks it up again.
	if smb != null and smb.button_index == MOUSE_BUTTON_LEFT and smb.pressed and reseat_on():
		if (frame.layout.host as Rect2).has_point(smb.position) and (step != ARRANGE or piece_at(smb.position) == &""):
			if begin_reseat(smb.position):
				_press(smb.position)
				return
	if step == ARRANGE:   # M64.3: the player roams; only the presses on the pieces are ours
		_arrange_input(event)
		return
	if step == LAYOUT:   # M64.12: P2, the camera to a seat (the player roams)
		_seat_input(event)
		return
	if not holding() or event.is_echo():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		if event is InputEventKey or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()   # the held game gets no key
		return
	get_viewport().set_input_as_handled()
	if step == LOOK:
		if key.physical_keycode == KEY_1 or key.physical_keycode == KEY_KP_1 or event.is_action_pressed(&"choose_1"):
			answer_look(0)
		elif key.physical_keycode == KEY_2 or key.physical_keycode == KEY_KP_2 or event.is_action_pressed(&"choose_2"):
			answer_look(1)
		return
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
	if step == LOOK:
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cs := look_cards()
			for i in cs.size():
				if cs[i].has_point(mb.position):
					answer_look(i)
		elif mm != null:
			hover_look(mm.position)
		return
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
	if step == MORPH and _morph_wait >= 0.0:   # M64.3 (P2): the transform plays, then the answer
		_morph_wait -= delta
		if _morph_wait <= 0.0:
			_answer_pass()
	seat_step(delta)   # M64.15: the carried AI reacts (and settles after the drop)
	body_carried = _carry_body()
	_sync_preview()
	if reseat and not cam_held:
		reseat = false
	if step == ARRANGE:   # M64.3 (P3, P4)
		_arrange_step(delta)
		queue_redraw()
	elif step == LAYOUT or reseat:
		queue_redraw()   # M64.12: the seats' pulse
	elif step == IDLE and style_switch_on():
		queue_redraw()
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
	# M64.3: a chapter that asks the genre HUD (P4) places it there, not by this question.
	var s: Variant = game.get(&"flow_asks").get(&"session") if game.get(&"flow_asks") != null else null
	if s is SessionDef and GENRE_FORK in (s as SessionDef).asked_forks():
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
	if frame == null:
		return
	_draw_step()
	_draw_switches()
	if reseat:   # M64.16: the camera carried again: the four edges, the one it is held toward
		_draw_seats()


func _draw_step() -> void:
	if step == ARRANGE:
		_draw_arrange()
		return
	if step == LAYOUT:
		_draw_seats()
		return
	if not holding():
		return
	var s := _s()
	var a := _a()
	var size := CabinetLayout.text_px(2, s)
	draw_rect(Rect2(Vector2.ZERO, self.size), Color(CabinetArt.c(&"night"), 0.3))
	if step == LOOK:
		_draw_look_cards(size)
		return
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
	if step == PLACE:
		_draw_no_zone()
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
		var tip := "drag it, click a place, or press 1-2" if step == GENRE else "drag it, click a place, press 1-%d, or enter to keep" % list.size()
		var c := centre()
		var tw := 560.0 * s
		var box := Rect2(c.x - tw * 0.5, c.y + 84.0 * s, tw, 34.0 * s)
		draw_rect(box, Color(CabinetArt.c(&"ink"), 0.85))
		RailFrame.text(self, Vector2(box.position.x, box.position.y + (box.size.y - size) * 0.5 - s), tip, size,
				CabinetArt.c(&"mint_hi"), false, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


## M64.3: P3 / P4 over the live game: the tray's pieces side by side, the places lit while a piece
## is held (the one under it in gold), the held piece under the mouse, its flight to its place.
func _draw_arrange() -> void:
	var s := _s()
	var size := CabinetLayout.text_px(2, s)
	if held != &"":
		var pulse := _pulse()
		var list := places()
		if not _genre_active():
			_draw_no_zone()
		for i in list.size():
			var w := list[i]
			var z := zone_of(w, held)
			var lit := hover == w
			var col := CabinetArt.c(&"gold") if lit else CabinetArt.c(&"mint")
			var fill := Color(col, 0.06 + 0.1 * pulse + (0.15 if lit else 0.0))
			if w == HudStyle.ON_PLAYER:
				draw_circle(z.get_center(), z.size.x * 0.5, fill)
				draw_arc(z.get_center(), z.size.x * 0.5, 0.0, TAU, 48, col, maxf(2.0, 3.0 * s))
			else:
				draw_rect(z, fill)
				draw_rect(z, col, false, maxf(2.0, 3.0 * s))
			var at := z.position + Vector2(8, 8) * s
			if w == HudStyle.ON_PLAYER:
				at = Vector2(z.get_center().x - 60.0 * s, z.position.y - 30.0 * s)
			elif w == HudStyle.PLATE_TL or w == HudStyle.PLATE_TR:
				at.y = z.end.y - 30.0 * s
			elif w == HudStyle.IN_PANEL and z.position.y > self.size.y * 0.4:
				at.y = z.position.y - 30.0 * s
			_text(at, String(PLACE_LABEL.get(w, "")) + ("  (now)" if w == held_from else ""), size,
					CabinetArt.c(&"gold_hi") if lit else CabinetArt.c(&"mint_hi"))
	var slots := tray_slots()
	for p: StringName in slots:   # M64.15: loose where it fell, a little crooked, asking to be picked up
		draw_set_transform(slots[p], loose_tilt(p))
		_draw_ghost(Vector2.ZERO, p, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0)
	var moving_again := reworking() and held == &"" and _fly < 0.0 and tray.is_empty()
	if moving_again:   # M64.4: a rework shows what can move: each placed piece in a dashed outline
		var col := Color(CabinetArt.c(&"mint_hi"), 0.55 + 0.45 * _pulse())
		for p in arranging:
			var b := piece_box(p)
			if b.size.x > 0.0:
				_dashed_rect(b.grow(5.0 * s), col, maxf(2.0, 2.0 * s), 8.0 * s)
	if (not tray.is_empty() or moving_again) and held == &"":
		var v := view_rect()
		var tip := TIP_LOOSE
		if slot_mode:
			tip = "drag the slot where the new gameplay goes (or click it, then a place)"
		if moving_again:
			tip = "drag an outlined piece. confirm in the chat."
		var box := tip_box(tip, size)
		var ts := RailFrame.fit(tip, size, box.size.x - 24.0 * s, false, 9)
		draw_rect(box, Color(CabinetArt.c(&"ink"), 0.8))
		RailFrame.text(self, Vector2(box.position.x, box.position.y + (box.size.y - ts) * 0.5 - s), tip, ts,
				CabinetArt.c(&"mint_hi"), false, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	if held != &"":
		_draw_ghost(ghost, held, 2.0)
	elif _fly >= 0.0:
		var k := clampf(_fly / FLY_S, 0.0, 1.0)
		_draw_ghost(_fly_from.lerp(_fly_to, 1.0 - pow(1.0 - k, 3.0)), _fly_piece, 2.0 - k)


## M64.5 (the flow review's rework tip and P3 tray tip): the tip's box, wide enough for its line
## (the text shrinks to fit when the view is narrow, never cut by the box), in the view's upper part,
## or its lower part when the player's ring would sit under it.
func tip_box(tip: String, size: int) -> Rect2:
	var s := _s()
	var v := view_rect()
	var tw := minf(v.size.x - 40.0 * s, maxf(640.0 * s, RailFrame.text_w(tip, size, false) + 48.0 * s))
	var box := Rect2(v.get_center().x - tw * 0.5, v.position.y + 140.0 * s, tw, 30.0 * s)
	if box.intersects(zone_of(HudStyle.ON_PLAYER).grow(24.0 * s)):
		box.position.y = v.end.y - 200.0 * s
	return box


## M64.10 (PLAN v10.5 0.15.4 item 6, the chat tab mockup's hatched corner): while a piece is placed,
## the AI's corner shows as no place: coral hatching and "no HUD here: the AI talks".
const NO_ZONE := "no HUD here: the AI talks"


func no_zone() -> Rect2:
	return CabinetLayout.mascot_zone(frame.layout) if frame != null and frame.layout.has("cap") else Rect2()


func _draw_no_zone() -> void:
	var z := no_zone()
	if z.size.x <= 0.0 or z.size.y <= 0.0:
		return
	var s := _s()
	var col := CabinetArt.c(&"coral")
	draw_rect(z, Color(col, 0.12))
	var step_px := 16.0 * s
	var x := -z.size.y
	while x < z.size.x:   # 45-degree hatching, clipped to the zone
		var a0 := Vector2(maxf(x, 0.0), z.size.y + minf(x, 0.0))
		var b0 := Vector2(minf(x + z.size.y, z.size.x), z.size.y - (minf(x + z.size.y, z.size.x) - x))
		draw_line(z.position + a0, z.position + b0, Color(col, 0.35), maxf(1.0, 3.0 * s))
		x += step_px
	_dashed_rect(z, col, maxf(2.0, 2.0 * s), 8.0 * s)
	var size := CabinetLayout.text_px(2, s)
	var ts := RailFrame.fit(NO_ZONE, size, z.size.x - 12.0 * s, false, 9)
	draw_rect(Rect2(Vector2(z.position.x, z.end.y - ts - 10.0 * s), Vector2(z.size.x, ts + 8.0 * s)), Color(CabinetArt.c(&"ink"), 0.7))
	RailFrame.text(self, Vector2(z.position.x, z.end.y - ts - 8.0 * s), NO_ZONE, ts, col, false, HORIZONTAL_ALIGNMENT_CENTER, z.size.x)


## M64.4: a dashed outline (a rework's draggable pieces).
func _dashed_rect(r: Rect2, col: Color, w: float, dash: float) -> void:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		draw_dashed_line(c[i], c[(i + 1) % 4], col, w, dash)


## The genre piece's name on its plate: the slot's while no genre is live.
func _genre_label() -> String:
	return SLOT_LABEL if slot_mode else String(GENRE_LABEL.get(frame.path_kind(), ""))


## M64.16: the width, in art px, of the plate piece `p` is drawn on when it is on its own.
func ghost_w(p: StringName, k: float) -> int:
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
			w = 8 + ceili(RailFrame.text_w(_genre_label(), CabinetLayout.text_px(2, _s() * k), true) / a)
	return w


## M64.16: that plate's size on screen (what _draw_ghost draws, so what a press may grab).
func ghost_size(p: StringName, k: float) -> Vector2:
	return Vector2(ghost_w(p, k), HudKit.PLATE_H) * _a() * k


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
			w = 8 + ceili(RailFrame.text_w(_genre_label(), CabinetLayout.text_px(2, _s() * k), true) / a)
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
			RailFrame.text(self, Vector2(o.x, o.y + (HudKit.PLATE_H * a - size) * 0.5 - a), _genre_label(),
					size, CabinetArt.c(&"gold"), true, HORIZONTAL_ALIGNMENT_CENTER, w * a)
