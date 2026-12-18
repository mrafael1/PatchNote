class_name MobileLayout
extends RefCounted
## Mobile Port Phase 1 (owner 2026-12-18, the study's collapsible left HUD): the run's frame and its
## module tower on a phone (Mobile.is_mobile(); never made on a desktop). The art frame keeps its
## size, its whole scale k and its rooms (room_tiles() is untouched); only where it sits and where the
## tower sits change:
## - in a run the frame is placed so the ROOM is centred in the display's safe area (the 20:9 side
##   margins, the "case", hold the thumbs); the title and the hub centre the whole frame as before;
## - the tower lives off the left edge. In a fight (the room locked, no chip may move) the pull-tab's
##   LED is red; outside one (a cleared room, the armory, the start) it is mint, and the tab (or a
##   swipe right from the left edge) slides the tower out as a DRAWER over the dimmed room, scaled
##   ~1.8x (snapped so a tower art px is whole screen px: 4 at k 2, 5 at k 3), panned up and down
##   with a drag, closed by the tab, a tap on the room or a fight starting (it slides back in SLIDE
##   seconds; at once under reduce_flashing). CURSOR at 1.0 or up lets chips move in a fight
##   (CardGame.can_swap_units): its tab stays mint and the drawer opens then too.
## While the drawer is out the body takes no move, fire or dash (HumanInput.drawer_open). The tower's
## own clicks work as on a desktop: a finger is the emulated mouse, and map_ui() turns a point on the
## drawer into the tower's own art px (what every tower handler already reads).
## Looks and input only: no RNG, nothing a hashed or bot run reads (tools and tests that set
## Mobile.force make one; the hash never does).

const SLIDE := 0.18            ## seconds the drawer takes to slide in or out
const DRAWER_SCALE := 1.8      ## the drawer's scale, before the whole-px snap
const DIM_ALPHA := 0.6
const OFF := -100000.0         ## an x no tower or room handler takes (the hidden tower's area)
const TOWER_Z := 44            ## the drawer over the room's beats, the armory top (40), the dim (43)
const DIM_Z := 43

var game: CardGame
var open := false              ## the drawer is wanted out
var slide := 0.0               ## 0 off the left edge .. 1 fully out
var pan := 0.0                 ## art px of the frame the drawer is pushed up (<= 0)
var tween: Tween
var dim: Node2D
var collapses := 0             ## drawers closed by a fight starting (tests)
var opens := 0                 ## drawers opened (tests)
var _centred := false          ## the frame is centred (the title, the hub) rather than its room
var _forced := false           ## Mobile Port Phase 2: a panel that needs the tower holds the drawer out


func _init(g: CardGame) -> void:
	game = g


## The dim over the room under the drawer (made once, on the art layer).
func setup(ui: Node2D) -> void:
	dim = Node2D.new()
	dim.name = "MobileDim"
	dim.z_index = DIM_Z
	dim.visible = false
	dim.draw.connect(_draw_dim)
	ui.add_child(dim)


## The whole art scale on a window of `size` px: the safe area's, as the desktop's is the window's.
func scale_for(size: Vector2i) -> int:
	var safe := Mobile.safe_rect(size)
	return maxi(1, mini(int(safe.size.x) / game.art.x, int(safe.size.y) / game.art.y))


## The frame's top-left (screen px) at scale `k`: the room centred in the safe area in a run, the
## whole frame on the title and the hub.
func origin_for(size: Vector2i, k: int) -> Vector2i:
	var safe := Mobile.safe_rect(size)
	var y := int(safe.position.y + (safe.size.y - game.art.y * k) / 2.0)
	_centred = centred()
	if _centred:
		return Vector2i(int(safe.position.x + (safe.size.x - game.art.x * k) / 2.0), y)
	var mid := game.room_at.x + StageRoom.art_size().x / 2.0
	return Vector2i(roundi(safe.get_center().x - mid * k), y)


## The title or the hub is up: the frame is the screen, centred.
func centred() -> bool:
	return is_instance_valid(game.title) or is_instance_valid(game.hub)


## Phone fix (owner 2026-12-18: "all 4 bays at once, zero scrolling"): the drawer shows the tower
## from just over its first bay to just under its last (the gun cards stay above the screen: the
## weapon pill has them), as big as fits the safe area's height, snapped to whole screen px a tower
## art px (5 at k 4 on a 305 px frame). A full hand's replace panel is answered on the gun cards:
## the whole tower then, at the frame's own scale.
const VIEW_PAD := 8            ## tower art px kept over the first bay and under the last


## The tower rows the drawer shows (tower art px): x the top, y the bottom.
func view_span() -> Vector2:
	if game.panels != null and game.panels.mode == &"replace":
		return Vector2(0.0, game.tower.height)
	var top := maxf(0.0, KitTower.WY0 - VIEW_PAD)
	var bottom := minf(game.tower.height, KitTower.unit_y(KitTower.units - 1) + KitTower.WH + VIEW_PAD)
	return Vector2(top, maxf(top + 1.0, bottom))


## The drawer's scale: its rows fitted to the safe area's height, never over DRAWER_SCALE.
func drawer_scale() -> float:
	var span := view_span()
	var fit := minf(DRAWER_SCALE, safe_ui().size.y / (span.y - span.x))
	return maxf(1.0, floorf(game.k * fit)) / game.k


## The safe area on the art frame (art px).
func safe_ui() -> Rect2:
	var safe := Mobile.safe_rect(Vector2i(game.get_tree().root.size))
	return Rect2((safe.position - game.frame_rect().position) / game.k, safe.size / game.k)


## The drawer may come out: a run (or the tutorial, the training ground) with chips free to move.
func can_open() -> bool:
	return game.card != null and game.ended == &"" and not centred() and game.can_swap_units()


## The tab's LED: mint when the drawer may come out, red in a fight (M153's shut door).
func locked() -> bool:
	return not can_open()


## Mobile Port Phase 2: the full card's swap panel (pick the bay that gives way) and a full hand's
## replace panel (pick the gun's slot) are answered on the tower: while one is up the drawer is out,
## at once, whatever the room says. (Phase 1 left the tower hidden there: no finger could answer.)
func forced() -> bool:
	return game.panels != null and (game.panels.mode == &"swap" or game.panels.mode == &"replace")


func set_open(on: bool) -> void:
	if on and not can_open():
		return
	if on == open:
		return
	open = on
	if on:
		opens += 1
		pan = 0.0
	_slide_to(1.0 if on else 0.0)


func toggle() -> void:
	set_open(not open)


func _slide_to(to: float) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
	tween = null
	if SaveGame.reduce_flashing() or not game.is_inside_tree():
		slide = to
		return
	tween = game.create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(func(v: float) -> void: slide = v, slide, to, SLIDE * absf(to - slide))


## The drawer's top-left on the art frame (art px) at slide `u`.
func drawer_at(u: float) -> Vector2:
	var safe := safe_ui()
	var s := drawer_scale()
	var shown_x := safe.position.x
	var hidden_x := safe.position.x - KitTower.W * s - 2.0
	var span := view_span()
	var y := safe.position.y + maxf(0.0, (safe.size.y - (span.y - span.x) * s) / 2.0) - span.x * s
	return Vector2(lerpf(hidden_x, shown_x, u), roundf(y * game.k) / game.k)


## The drawer's rect on the art frame (art px).
func drawer_rect() -> Rect2:
	var s := drawer_scale()
	return Rect2(drawer_at(slide), Vector2(KitTower.W, game.tower.height) * s)


## The drawer no longer scrolls (every bay is in view): kept for its callers.
func pan_by(_dy: float) -> void:
	pan = 0.0


## A point of the art frame (art px) as the tower's handlers read it: on the drawer, the tower's own
## art px; on the hidden tower's strip, nothing (OFF); anywhere else as it was.
func map_ui(ui: Vector2) -> Vector2:
	if ui == Vector2.INF:
		return ui
	if slide > 0.0:
		var r := drawer_rect()
		if r.has_point(ui):
			return (ui - r.position) / drawer_scale()
	if ui.x < CardGame.TOWER_W:
		return Vector2(OFF, ui.y)
	return ui


## Every frame (CardGame._process): the frame's place, the fight's collapse, the drawer's transform.
func tick() -> void:
	if centred() != _centred:
		game.relayout()
	if open and not can_open():
		if game.enemies_left() > 0 or (is_instance_valid(game.boss) and not game.boss_dead):
			collapses += 1   # the room locked: the tower slides off
		set_open(false)
	var f := forced()
	if f != _forced:
		_forced = f
		if tween != null and tween.is_valid():
			tween.kill()
		tween = null
		if f:
			pan = 0.0
		slide = 1.0 if f or open else 0.0   # at once: the run is paused under the panel
	elif f:
		slide = 1.0
	var tower := game.tower
	var s := drawer_scale()
	tower.base = drawer_at(slide)
	tower.scale = Vector2(s, s)
	var out := slide > 0.0
	tower.visible = out
	tower.z_index = TOWER_Z if out else 0
	if is_instance_valid(game.offline_veil):
		game.offline_veil.position = tower.base
		game.offline_veil.scale = tower.scale
		game.offline_veil.visible = out
		game.offline_veil.z_index = TOWER_Z + 1 if out else 4
	if is_instance_valid(game.hover_fx):
		game.hover_fx.position = tower.base
		game.hover_fx.scale = tower.scale
		game.hover_fx.visible = out
		game.hover_fx.z_index = TOWER_Z + 2
	HumanInput.drawer_open = open or out
	if game.panels != null:
		var dock := Vector2.INF
		if f and game.panels.mode == &"swap":
			var r := drawer_rect()
			var safe := safe_ui()
			dock = Vector2(r.end.x + 8.0, clampf(r.position.y + (KitTower.unit_y(game.panels.sel) - 6.0) * s, safe.position.y + 4.0, safe.end.y - 76.0)).round()
		game.panels.dock = dock
	if f and dim != null:
		dim.visible = false   # the panel has its own veil
		return
	if dim != null:
		dim.visible = out
		dim.modulate = Color(1, 1, 1, slide)
		dim.queue_redraw()


func _draw_dim() -> void:
	var safe := safe_ui()
	var whole := Rect2(-game.frame_rect().position / game.k, Vector2(game.get_tree().root.size) / game.k)
	dim.draw_rect(whole.merge(safe), KitArt.alpha(KitArt.ink(), DIM_ALPHA))
