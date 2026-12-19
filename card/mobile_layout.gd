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
const DIM_ALPHA := 0.45          ## a veil, not a curtain: the zoomed room still reads under the drawer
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
var cam := 0.0                 ## screen px the zoomed frame is pushed up (the room follows the body)
var _bar_x := -1                ## the status bar's own x in the HUD (art px), before a cutout moved it
var _cam_px := 0               ## the push the frame was last laid out with
var _cam_room := -1            ## the room the push last followed (a new one: no glide)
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


const ZOOM_CAP := 1.4           ## the play zoom, at most (a 2400 x 1080 phone's room then fills 92% of its width)
const ZOOM_MIN := 1.03          ## under this the zoom is not worth its uneven pixels
const FOLLOW := 10.0            ## how fast the zoomed frame glides after the body (1 / s)


## The whole art scale that fits a window of `size` real px: its safe area's, as the desktop's is the
## window's. The frame is always drawn at this one; the play zoom is the window's content scale.
func fit_k(size: Vector2i) -> int:
	var safe := Mobile.safe_px(size)
	return maxi(1, mini(int(safe.size.x) / game.art.x, int(safe.size.y) / game.art.y))


## Phone zoom (owner 2026-12-18, "option A"): how much a room in play is magnified, so the room
## fills the safe area's width (both side walls on it), ZOOM_CAP at most. A fraction: the first build
## kept whole scales (4x -> 5x) and a real phone's camera cutout took the fifth away, so it never
## zoomed there. The canvas is then shorter than the frame: the frame follows the body up and down
## (cam), never past its own top or bottom edge.
func zoom_for(size: Vector2i) -> float:
	var fit := fit_k(size)
	var safe := Mobile.safe_px(size)
	var room_w := float(StageRoom.art_size().x * fit)
	# A frame shorter than the screen (a height that is no whole multiple) grows to it first: the cap
	# counts from there.
	var free := maxf(1.0, safe.size.y / float(game.art.y * fit))
	# The room goes by the whole screen's width (its walls may sit beside a camera cutout: only the
	# HUD and the thumbs keep to the safe area).
	var z := clampf(float(size.x) / room_w, 1.0, free * ZOOM_CAP)
	return z if z >= ZOOM_MIN else 1.0


## The room is in play with nothing over it: the play zoom. The drawer, a menu, a panel, the LINKS
## chart, the map, the end: no zoom, the whole frame on the screen as each was laid out.
func zoom_wanted() -> bool:
	var t := game.touch
	if t == null or not is_instance_valid(t) or t.layout == null or not t.is_inside_tree() or not game.is_inside_tree():
		return false
	# The drawer slides over the room as it is: no change of zoom under it (owner 2026-12-19).
	return t.play_shown()


## The frame is at its play zoom.
func zoomed() -> bool:
	return Mobile.zoom > 1.0 and not _centred


## The art scale: the window's fit (`_view` is the canvas, smaller under a zoom; the window decides).
func scale_for(_view: Vector2i) -> int:
	return fit_k(Vector2i(game.get_tree().root.size))


## The most the frame may be pushed up at scale `k` (screen px; 0: it fits).
func cam_max(size: Vector2i, k: int) -> float:
	return maxf(0.0, game.art.y * k - Mobile.safe_rect(size).size.y)


## Where the push wants to be: the body at the middle of the screen, the frame's edges kept.
func cam_target(size: Vector2i, k: int) -> float:
	var over := cam_max(size, k)
	if over <= 0.0 or not is_instance_valid(game.player):
		return clampf(cam, 0.0, over)
	var py := (game.room_at.y + game.player.global_position.y / CardGame.WORLD_PX) * k
	return clampf(py - Mobile.safe_rect(size).size.y / 2.0, 0.0, over)


## The frame's top-left (screen px) at scale `k`: the room centred in the safe area in a run (a
## zoomed frame pushed up by cam), the whole frame on the title and the hub.
func origin_for(size: Vector2i, k: int) -> Vector2i:
	var safe := Mobile.safe_rect(size)
	var y := int(safe.position.y + (safe.size.y - game.art.y * k) / 2.0)
	_centred = centred()
	if _centred:
		return Vector2i(int(safe.position.x + (safe.size.x - game.art.x * k) / 2.0), y)
	var over := cam_max(size, k)
	if over > 0.0:
		cam = clampf(cam, 0.0, over)
		_cam_px = roundi(cam)
		y = int(safe.position.y) - _cam_px
	var mid := game.room_at.x + StageRoom.art_size().x / 2.0
	return Vector2i(roundi(size.x / 2.0 - mid * k), y)   # centred on the whole screen: the same margin left and right


## The status bar and the mascot's band stay on the screen's top and bottom edges while the zoomed
## frame slides under them (art px: the frame's own rows, moved against its push).
func pin_hud() -> void:
	var safe := Mobile.safe_rect(Mobile.view(game.get_tree().root))
	var fr := game.frame_rect()
	var up := maxf(0.0, safe.position.y - fr.position.y) if not _centred else 0.0
	var down := maxf(0.0, fr.end.y - safe.end.y) if not _centred else 0.0
	if game.hud != null:
		game.hud.position.y = game.room_at.y - CardGame.BAR_MIN + up / game.k
		# The status bar is plugged into the screen's left edge (owner 2026-12-19: no floating gap).
		if _bar_x < 0:
			_bar_x = game.hud.status_at.x
		var at_x := _bar_x if not zoomed() else floori(-fr.position.x / game.k - game.hud.position.x)
		if game.hud.status_at.x != at_x:
			game.hud.status_at.x = at_x
			game.hud.status.position.x = at_x
			game.hud.queue_redraw()
		# The minimap steps left of the pause button (and of a cutout) when the room reaches under it.
		var shift := 0
		var t := game.touch
		if t != null and is_instance_valid(t) and t.is_inside_tree() and t.layout != null and not _centred:
			var pause_left := safe.end.x - (TouchControls.PAD_R + 2 * TouchControls.SMALL_R + 3) * t.u()
			var map_right := fr.position.x + (game.hud.position.x + game.hud.view_w - ViewHud.MAP_MARGIN.x + ViewHud.MAP_PAD) * game.k
			shift = maxi(0, ceili((map_right - pause_left) / game.k))
		if shift != game.hud.map_shift:
			game.hud.map_shift = shift
			game.hud.queue_redraw()
	if game.perch != null:
		game.perch.position.y = game.art.y - 1 - down / game.k


## Every frame: the zoom's on / off, and the push gliding after the body (at once on a new room, a
## zoom change, or under reduce_flashing).
func follow() -> void:
	var root := game.get_tree().root
	var z := zoom_for(Vector2i(root.size)) if zoom_wanted() else 1.0
	var snap := centred() != _centred or not is_equal_approx(z, Mobile.zoom)
	Mobile.set_zoom(root, z)   # a change lays the scene out (size_changed)
	var size := Mobile.view(root)
	if z > 1.0:
		var to := cam_target(size, game.k)
		if snap or game.current != _cam_room or SaveGame.reduce_flashing():
			cam = to
		else:
			cam = lerpf(cam, to, 1.0 - exp(-FOLLOW * game.get_process_delta_time()))
			if absf(cam - to) < 0.5:
				cam = to
		_cam_room = game.current
	if snap or (z > 1.0 and roundi(cam) != _cam_px):
		game.relayout()


## The title or the hub is up: the frame is the screen, centred.
func centred() -> bool:
	return is_instance_valid(game.title) or is_instance_valid(game.hub)


## Phone fix (owner 2026-12-18: "all 4 bays at once, zero scrolling"): the drawer shows the tower
## from just over its first bay to just under its last (the gun cards stay above the screen: the
## weapon pill has them), as big as fits the safe area's height, snapped to whole screen px a tower
## art px (5 at k 4 on a 305 px frame). A full hand's replace panel is answered on the gun cards:
## the whole tower then, at the frame's own scale.
const TOP_PAD := 6              ## ...over the first bay: none of the gun cards' feet show
const VIEW_PAD := 8            ## tower art px kept over the first bay and under the last


## The tower rows the drawer shows (tower art px): x the top, y the bottom.
func view_span() -> Vector2:
	if game.panels != null and game.panels.mode == &"replace":
		return Vector2(0.0, game.tower.height)
	var top := maxf(0.0, KitTower.WY0 - TOP_PAD)
	var bottom := minf(game.tower.height, KitTower.unit_y(KitTower.units - 1) + KitTower.WH + VIEW_PAD)
	return Vector2(top, maxf(top + 1.0, bottom))


## The drawer's scale: its rows fitted to the safe area's height, never over DRAWER_SCALE.
func drawer_scale() -> float:
	var span := view_span()
	var fit := minf(DRAWER_SCALE, safe_ui().size.y / (span.y - span.x))
	# Whole real px a tower art px (the zoom counts: the drawer is as big over a zoomed room).
	var kz := game.k * Mobile.zoom
	return maxf(1.0, floorf(kz * fit)) / kz


## The safe area on the art frame (art px).
func safe_ui() -> Rect2:
	var safe := Mobile.safe_rect(Mobile.view(game.get_tree().root))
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


var raw := Vector2.INF        ## the last pointer on the frame (art px), before map_ui (the mascot's test)
const MASCOT_SCALE := 1.75     ## the mascot beside the open drawer, before the whole-px snap
var _perch_z := 0


## The mascot stands big beside the open drawer (a drop and a tap target: Recompile); back on its
## band, its own size, when the drawer goes in.
func _place_mascot(on: bool) -> void:
	var p := game.perch
	if p == null:
		return
	if not on:
		if p.stage_scale != 1.0 or p.stage_at != Vector2.ZERO:
			p.stage_at = Vector2.ZERO
			p.stage_scale = 1.0
			p.z_index = _perch_z
			p.queue_redraw()
		return
	if p.stage_scale == 1.0:
		_perch_z = p.z_index
	var kz := game.k * Mobile.zoom
	var s := maxf(1.0, roundf(MASCOT_SCALE * kz)) / kz
	var r := drawer_rect()
	var safe := safe_ui()
	var feet := Vector2(r.end.x + 14.0 + KitSysop.W * s / 2.0, safe.end.y - 20.0)
	var at := (feet - p.position).round()
	if at != p.stage_at or not is_equal_approx(s, p.stage_scale):
		p.stage_at = at
		p.stage_scale = s
		p.queue_redraw()
	p.z_index = TOWER_Z + 3


## A chip is being slotted: the drawer comes out for its install (auto_opens counts them).
var auto_opens := 0


func show_install() -> void:
	if open or not can_open():
		return
	auto_opens += 1
	set_open(true)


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
	# Flush on the screen's left edge (x 0), whatever a cutout takes there: no black gap beside it.
	var shown_x := -game.frame_rect().position.x / game.k
	var hidden_x := shown_x - KitTower.W * s - 2.0
	var span := view_span()
	var y := safe.position.y - span.x * s   # the span's top on the screen's top: nothing over it shows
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
	raw = ui
	if slide > 0.0:
		var r := drawer_rect()
		# A chip in the hand keeps the drawer's px past the drawer's edge (owner 2026-12-19: it jumped
		# there, the point turning from the tower's scaled px into the frame's as it left the rect).
		if r.has_point(ui) or not game.held.is_empty():
			return (ui - r.position) / drawer_scale()
	if ui.x < CardGame.TOWER_W:
		return Vector2(OFF, ui.y)
	return ui


## Every frame (CardGame._process): the frame's place, the fight's collapse, the drawer's transform.
func tick() -> void:
	follow()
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
	_place_mascot(out and not f and game.perch != null and game.perch.visible)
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
	var whole := Rect2(-game.frame_rect().position / game.k, Vector2(Mobile.view(game.get_tree().root)) / game.k)
	dim.draw_rect(whole.merge(safe), KitArt.alpha(KitArt.ink(), DIM_ALPHA))
