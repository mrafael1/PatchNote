class_name CardGame
extends Node2D
## M71a (PLAN 0.16): the Game Card run, the scene the game boots into. One stage of connected
## rooms, one room a screen; the raw shooter (two weapon slots, the dash, hearts) on the
## existing player, weapons and enemies; the machine around the view (the left tower, the
## hearts, bits and minimap in the view, the mascot on its ledge).
##
## The art frame is between 534 x 300 (the mockup: 3 screen px per art px in a 1602 x 900
## window) and 640 x 360 (3 px on a 1920 x 1080 screen): frame_for(the screen) picks it once at
## boot, and the room takes what the frame gives beyond the tower (27 x 18 tiles to 33 x 21).
## The window shows the frame at a whole number of screen px per art px (k), centred, the
## case's dark tone around it; the root's content scaling is switched off while this scene
## lives and put back when it leaves. The world keeps Tuning.TILE = 48 = 16 art px x 3.
## A real boot is borderless fullscreen (`-- --windowed` for a window; F11 or Alt+Enter swaps).
##
## M71b: the Game Card (four slots, six modules: card/modules/), the AI's offer after a cleared
## room (E takes it, walking out declines), the swap on a full card, the pick panel of a pack
## or a level. `-- --modules=booster,gold` boots with modules slotted; F1 offers the next one.
##
## The save is never opened here (SaveGame stays inert): every run is a fresh start.

const ART_MIN := Vector2i(534, 300)
const ART_MAX := Vector2i(640, 360)
const TOWER_W := 102
const BAR_MIN := 6                     ## the case bar above and under the room, at least
const WORLD_PX := 3.0                  ## world px per art px
const PLAYER_SCENE := preload("res://entities/player.tscn")
const PICKUP_SCENE := preload("res://entities/pickup.tscn")
const DOOR := &"door"
const END := &"end"
const HITSTOP := &"card_install"      ## the install's hit-stop (a RunState time factor, 3 frames)
const BIT := &"bit"                    ## a bit pickup's id (a Level-up gem has none)
const MUZZLE := 27.0                   ## world px from the player's middle to the gun's tip

static var next_seed := 0              ## a test or a tool sets the run's seed (0: from the clock)
static var force_art := Vector2i.ZERO  ## a test or a tool sets the art frame (ZERO: from the screen)
static var _window_set := false        ## the window mode is chosen once, at the first boot

var stage: Stage
var current := 0
var bits := 0
var kills := 0
var rooms_cleared := 0
var ended := &""                       ## &"", &"clean" (the exit was reached), &"crashed"
var player: CharacterBody2D
var world: Node2D
var room_view: RoomView
var tower: Tower
var hud: ViewHud
var perch: Perch
var camera: Camera2D
var k := 1                             ## screen px per art px
var art := ART_MIN                     ## the art frame this run was built for
var room_at := Vector2i(102, 6)        ## the room's top-left on the art frame
var _ui: Node2D
var _veil: ColorRect
var _end: Node2D
var _bars: Node2D
var _spawned_frame := -1
var _swap_left := 0.0
var _prev_scale := []
var _serial := 0
## M71b: the Game Card, the AI's offers, and the panels that stop the game.
var card: GameCard
var offers: CardOffers
var offer := {}                        ## the offer standing in the room ({}: none)
var offer_spot := Vector2.ZERO         ## where it stands (world px)
var offer_view: OfferView
var panels: CardPanels
var room_hits := 0                     ## hits the player took in this room
var _pick_cards: Array[Dictionary] = []
var _pick_take := Callable()
var _stolen_keys: Array[InputEvent] = []
var _made_interact := false
var _hitstop_until := 0                ## msec: the install's hit-stop ends
var _kick_until := 0                   ## msec: the install's screen kick ends
var installs := 0                      ## modules that seated (tests)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var root := get_tree().root
	_prev_scale = [root.content_scale_mode, root.content_scale_aspect, root.content_scale_size]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var target := Vector2i(root.size)
	var args := OS.get_cmdline_user_args()
	if Settings.window_applies() and not _window_set:
		_window_set = true
		# A real boot: borderless fullscreen, unless a window was asked for. Nothing is saved.
		if "--windowed" in args:
			art = ART_MIN
			target = _fit_window()
		else:
			target = DisplayServer.screen_get_size()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	art = frame_for(target) if force_art == Vector2i.ZERO else force_art.clamp(ART_MIN, ART_MAX)
	var tiles := room_tiles(art)
	StageRoom.set_size(tiles.x, tiles.y)
	var room_px := StageRoom.art_size()
	room_at = Vector2i(TOWER_W + (art.x - TOWER_W - room_px.x) / 2, (art.y - room_px.y) / 2)
	RenderingServer.set_default_clear_color(KitArt.c("ink", 0))
	var seed_n := next_seed
	next_seed = 0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_n = int(a.trim_prefix("--seed="))
	if seed_n == 0:
		seed_n = int(Time.get_unix_time_from_system()) % 1000000 + 1
	_bind_interact()
	_build(seed_n)
	for a: String in args:
		if a.begins_with("--modules="):
			for id in a.trim_prefix("--modules=").split(",", false):
				card.slot_in(id.strip_edges())
	root.size_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	var root := get_tree().root
	if _prev_scale.size() == 3:
		root.content_scale_mode = _prev_scale[0]
		root.content_scale_aspect = _prev_scale[1]
		root.content_scale_size = _prev_scale[2]
	if card != null:
		for i in card.size():
			card.eject(i)   # modules let go of what they hold
	RunState.clear_pauses()
	RunState.clear_time_factor(&"card_slow")
	RunState.clear_time_factor(HITSTOP)
	RunState.world = null
	if _made_interact and InputMap.has_action(&"interact"):
		InputMap.erase_action(&"interact")
	for e in _stolen_keys:
		InputMap.action_add_event(&"weapon_next", e)
	_stolen_keys.clear()


## E takes an offer: the `interact` action is made here if the project has none, and E leaves
## `weapon_next` (the wheel and Q still switch) while this scene lives.
func _bind_interact() -> void:
	if not InputMap.has_action(&"interact"):
		InputMap.add_action(&"interact")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		InputMap.action_add_event(&"interact", e)
		_made_interact = true
	if InputMap.has_action(&"weapon_next"):
		for ev in InputMap.action_get_events(&"weapon_next"):
			var kev := ev as InputEventKey
			if kev != null and (kev.physical_keycode == KEY_E or kev.keycode == KEY_E):
				InputMap.action_erase_event(&"weapon_next", ev)
				_stolen_keys.append(ev)


## The art frame a screen (or window) of `size` px gets: its size over the largest whole scale
## that still shows the mockup's 534 x 300, kept between ART_MIN and ART_MAX.
## 1920 x 1080 -> 640 x 360 at 3; 1602 x 900 -> 534 x 300 at 3; 2560 x 1440 -> 640 x 360 at 4.
static func frame_for(size: Vector2i) -> Vector2i:
	var scale_n := maxi(1, mini(size.x / ART_MIN.x, size.y / ART_MIN.y))
	return (size / scale_n).clamp(ART_MIN, ART_MAX)


## The room, in tiles, an art frame holds right of the tower and between the case bars.
static func room_tiles(frame: Vector2i) -> Vector2i:
	return Vector2i((frame.x - TOWER_W) / KitArt.T, (frame.y - 2 * BAR_MIN) / KitArt.T)


## The biggest whole-pixel window of the run's art frame the screen holds (3 px at most).
func _fit_window() -> Vector2i:
	var screen := DisplayServer.screen_get_usable_rect()
	var fit := mini((screen.size.x - 16) / art.x, (screen.size.y - 48) / art.y)
	var size := art * clampi(fit, 1, 3)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)
	return size


func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		_fit_window()


## The world point under a screen point (what the mouse aims at).
func screen_to_world(p: Vector2) -> Vector2:
	return (p - _ui.position - Vector2(room_at * k)) * WORLD_PX / k


func _build(seed_n: int) -> void:
	RunState.reset(seed_n)
	world = Node2D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.y_sort_enabled = false
	add_child(world)
	RunState.world = world
	room_view = RoomView.new()
	room_view.name = "Room"
	world.add_child(room_view)
	camera = Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(camera)
	camera.make_current()
	var sound := Sound.new()
	sound.name = "Sound"
	add_child(sound)
	EventBus.entity_spawned.connect(_dress)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_hit.connect(_on_player_hit)
	EventBus.player_died.connect(_on_player_died)
	EventBus.pickup_taken.connect(_on_pickup)
	EventBus.projectile_fired.connect(_on_shot)
	EventBus.projectile_hit.connect(_on_shot_hit)
	EventBus.projectile_hit_wall.connect(_on_shot_hit_wall)
	EventBus.explosion.connect(_on_explosion)

	stage = StageGen.generate(RunState.director_rng)
	current = stage.start

	player = PLAYER_SCENE.instantiate()
	player.position = StageRoom.floor_rect().get_center()
	world.add_child(player)
	var health := Component.find(player, Health) as Health
	health.base_max_hp = Tuning.card_hearts
	health.heal(Tuning.card_hearts)
	var loadout := Component.find(player, Loadout) as Loadout
	loadout.max_slots = 2
	loadout.give(&"shotgun")
	loadout.select_slot(0)

	var layer := CanvasLayer.new()
	layer.name = "Machine"
	layer.layer = 5
	add_child(layer)
	_bars = Node2D.new()
	_bars.draw.connect(_draw_bars)
	layer.add_child(_bars)
	_ui = Node2D.new()
	_ui.name = "Art"
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_ui)
	var room_px := StageRoom.art_size()
	var view_w := art.x - TOWER_W
	# The case around the room: its side strips, then the bars above and under it.
	for x: int in [TOWER_W, room_at.x + room_px.x]:
		var strip := ColorRect.new()
		strip.color = KitArt.c("brick", 0)
		strip.position = Vector2(x, 0)
		strip.size = Vector2(maxi(0, room_at.x - TOWER_W if x == TOWER_W else art.x - x), art.y)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(strip)
	for top: bool in [true, false]:
		var bar_h := room_at.y if top else art.y - room_at.y - room_px.y
		var bar := Sprite2D.new()
		bar.centered = false
		bar.texture = KitArt.tex_of("bar|%d|%d|%d" % [int(top), view_w, bar_h], func() -> KitBuf: return KitTower.frame_bar(view_w, top, bar_h))
		bar.position = Vector2(TOWER_W, 0 if top else art.y - bar_h)
		_ui.add_child(bar)
	hud = ViewHud.new()
	hud.name = "Hud"
	hud.view_w = room_px.x
	hud.position = Vector2(room_at.x, room_at.y - BAR_MIN)
	hud.health = health
	hud.stage = stage
	_ui.add_child(hud)
	_veil = ColorRect.new()
	_veil.color = KitArt.alpha(KitArt.c("ink", 0), 0.0)
	_veil.position = Vector2(room_at)
	_veil.size = Vector2(room_px)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_veil)
	tower = Tower.new()
	tower.name = "Tower"
	tower.loadout = loadout
	tower.height = art.y
	card = GameCard.new(self)
	offers = CardOffers.new()
	tower.game_card = card
	tower.seated.connect(_on_seated)
	_ui.add_child(tower)
	perch = Perch.new()
	perch.name = "Perch"
	perch.position = Vector2(room_at + Vector2i(0, room_px.y) + KitTower.PERCH)
	_ui.add_child(perch)
	offer_view = OfferView.new()
	offer_view.name = "Offer"
	offer_view.visible = false
	_ui.add_child(offer_view)
	panels = CardPanels.new()
	panels.name = "Panels"
	panels.view = Rect2(Vector2(room_at), Vector2(room_px))
	panels.picked.connect(_on_picked)
	panels.swap_chosen.connect(_on_swap_chosen)
	panels.cancelled.connect(close_swap)
	_ui.add_child(panels)
	_end = Node2D.new()
	_end.name = "End"
	_end.visible = false
	_end.draw.connect(_draw_end)
	_ui.add_child(_end)
	enter_room(current, "")


func _layout() -> void:
	var size := Vector2i(get_tree().root.size)
	k = maxi(1, mini(size.x / art.x, size.y / art.y))
	var origin := Vector2i((size.x - art.x * k) / 2, (size.y - art.y * k) / 2)
	if _ui == null:
		return
	_ui.position = Vector2(origin)
	_ui.scale = Vector2(k, k)
	var zoom := k / WORLD_PX
	camera.zoom = Vector2(zoom, zoom)
	camera.position = -Vector2(origin + room_at * k) / zoom
	_bars.queue_redraw()


## Whatever the window shows beyond the art grid is the case's darkest tone.
func _draw_bars() -> void:
	var size := Vector2(get_tree().root.size)
	var a := _ui.position
	var b := a + Vector2(art * k)
	var col := KitArt.c("ink", 0)
	_bars.draw_rect(Rect2(0, 0, size.x, a.y), col)
	_bars.draw_rect(Rect2(0, b.y, size.x, size.y - b.y), col)
	_bars.draw_rect(Rect2(0, 0, a.x, size.y), col)
	_bars.draw_rect(Rect2(b.x, 0, size.x - b.x, size.y), col)


# --- rooms -----------------------------------------------------------------------------------

func room() -> StageRoom:
	return stage.rooms[current]


## Shows a room and puts the player in it: just inside the door they came through (`from` is
## the side of the NEW room they enter by), or in the middle at the run's start. What was left
## of the last room goes. A room not cleared yet gets its whole spawn list again.
func enter_room(index: int, from: String) -> void:
	for group: StringName in [&"enemy", &"player_projectile", &"enemy_projectile", &"pickup"]:
		for e in get_tree().get_nodes_in_group(group):
			if e.get_parent() != null:
				e.get_parent().remove_child(e)
			e.queue_free()
	for c in world.get_children():
		if c is KitFx or c is Explosion or c is LanceLine:
			c.queue_free()
	_show_offer({})   # walking out declines
	room_hits = 0
	current = index
	var r := room()
	r.visited = true
	room_view.show_room(r)
	hud.current = current
	hud.queue_redraw()
	if from != "":
		player.global_position = StageRoom.entry_point(from)
		player.velocity = Vector2.ZERO
	if r.kind != StageRoom.NORMAL or r.spawns.is_empty():
		r.cleared = true
	if not r.cleared:
		RunState.start_grace(Tuning.card_room_grace)
		for s: Array in r.spawns:
			CardFoes.spawn(s[0], StageRoom.tile_center(s[1], s[2]))
	_spawned_frame = Engine.get_physics_frames()
	perch.on_room_entered(not r.cleared)
	card.each(&"on_room_entered", [r])
	if r.kind == StageRoom.EXIT and from != "":
		_finish(&"clean")


## Enemies of this room still alive or on their way in.
func enemies_left() -> int:
	return RunState.count(&"enemy") + RunState.pending_count(&"enemy")


func _physics_process(delta: float) -> void:
	if stage == null or ended != &"" or get_tree().paused:
		return
	var r := room()
	if not r.cleared and Engine.get_physics_frames() > _spawned_frame + 1 and enemies_left() == 0:
		r.cleared = true
		rooms_cleared += 1
		room_view.queue_redraw()
		perch.on_room_cleared()
		card.each(&"on_room_cleared", [r])
		var secs := (Engine.get_physics_frames() - _spawned_frame) / 60.0
		_show_offer(offers.room_cleared(card, room_hits, secs, RunState.pick_rng))
	for action: StringName in [&"open_pack", &"reload", &"interact"]:
		if Input.is_action_just_pressed(action):
			press(action)
	lend_magazines()
	assist_shots(delta)
	card.each(&"tick", [delta])
	var side := r.leaving_side(player.global_position)
	if side != "":
		_veil.color.a = 1.0
		_swap_left = Tuning.card_door_swap
		enter_room(r.doors[side], Stage.OPPOSITE[side])


func _process(delta: float) -> void:
	if _swap_left > 0.0:
		_swap_left = maxf(0.0, _swap_left - delta)
		_veil.color.a = _swap_left / maxf(Tuning.card_door_swap, 0.001)
	hud.bits = bits
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null:
		var slow := card.module("slow_motion")
		kit.ring = &"cells" if slow != null else &"dash"
		if slow != null:
			kit.ring_v = float(slow.get(&"meter"))
			kit.ring_active = bool(slow.get(&"active"))
	if not offer.is_empty():
		offer_view.near = offer_near()
		offer_view.full = panels.mode == &"swap"
	tower.preview = String(offer["id"]) if offer_near() else ""
	if kit != null:
		var w := loadout().current()
		kit.ammo_max = w.magazine() if w != null else 0
		if w != null:
			kit.ammo = w.mag_left
			kit.ammo_hot = w.hot_left
			kit.ammo_frac = w.reload_frac()
			kit.ammo_kind = String(w.def.id)
			kit.ammo_jam = w.reload_try == &"jam"
			var timed := loadout().hot_reload and w.reloading()
			var total := float(maxi(1, HotReload.ticks(maxf(w.reload_total, 0.01))))
			kit.ammo_from = clampf(HotReload.gold_from() / total, 0.0, 1.0) if timed else 0.0
			kit.ammo_to = clampf(HotReload.gold_to() / total, 0.0, 1.0) if timed else 0.0
			kit.ammo_pos = clampf(w.reload_ticks / total, 0.0, 1.0)
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		RunState.clear_time_factor(HITSTOP)
	camera.offset = Vector2(0, WORLD_PX) if Time.get_ticks_msec() < _kick_until else Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed):
			toggle_fullscreen()
			return
	if panels.mode != &"":
		_panel_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F1 \
			and ended == &"" and not get_tree().paused:
		_show_offer(offers.debug_next(card))   # the dev aid: the next module, now
		return
	if ended != &"":
		if event.is_action_pressed(&"jump") or event.is_action_pressed(&"reload") \
				or (event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ENTER):
			restart()
		return
	if event.is_action_pressed(&"pause"):
		RunState.set_pause(&"menu", not RunState.is_paused_for(&"menu"))
		_end.visible = RunState.is_paused_for(&"menu")
		_end.queue_redraw()


# --- the Game Card ---------------------------------------------------------------------------

func loadout() -> Loadout:
	return Component.find(player, Loadout) as Loadout


## An action reached the run: the slotted modules hear it; `interact` takes the offer.
func press(action: StringName) -> void:
	card.each(&"on_action", [action])
	if action == &"reload":
		# After this tick: the player's own reload press (Time-reload's timing) must not see it.
		reload_now.call_deferred()
	if action == &"interact" and offer_near():
		take_offer()


## M71b.1: every weapon of the card run has a magazine and reloads (a weapon with its own keeps
## it). Called every tick: a pack can deal a new weapon at any time.
func lend_magazines() -> void:
	for w in loadout().slots:
		if w.def.magazine <= 0 and w.card_mag <= 0:
			w.card_mag = mag_of(w.def.id)
			w.card_reload_s = Tuning.card_reload_s
			w.mag_left = w.magazine()


## The rounds the card run gives a weapon with no magazine of its own.
static func mag_of(id: StringName) -> int:
	match id:
		&"shotgun":
			return Tuning.card_mag_shotgun
		&"launcher":
			return Tuning.card_mag_launcher
		&"laser":
			return Tuning.card_mag_laser
	return Tuning.card_mag_default


## R on a magazine that is not full: a plain reload starts. False if nothing started.
func reload_now() -> bool:
	if not is_instance_valid(player) or ended != &"":
		return false
	var w := loadout().current()
	return w != null and w.start_reload()


## M71b.1: a player's shot hits what is DRAWN. An enemy's body (30 px square, for walls and
## contact) is about half its sprite, so a shot through the head or the flank used to pass. Each
## tick, before the shots move, a shot whose path crosses an enemy's drawn body (a little
## fatter: Tuning.card_shot_grace) lands there, through the shot's own hit code. Walls still stop
## it first. Returns the hits made.
func assist_shots(delta: float) -> int:
	var hits := 0
	var space := world.get_world_2d().direct_space_state
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or bool(shot.get(&"_dead")) or bool(shot.get(&"_held")):
			continue
		var vel: Vector2 = shot.get(&"velocity")
		var a := shot.global_position
		var b := a + vel * delta
		var best: Node2D = null
		var best_t := 2.0
		var pierced: Array = shot.get(&"_pierced")
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var foe := e as CollisionObject2D
			var kit := e.get_node_or_null(^"Kit") as KitActor
			if foe == null or kit == null or foe.is_queued_for_deletion() or foe.get_rid() in pierced:
				continue
			var mover := Component.find(foe, Mover) as Mover
			if mover != null and mover.is_airborne():
				continue
			var box := kit.body_rect().grow(Tuning.card_shot_grace)
			box.position += foe.global_position
			var t := _segment_enters(a, b, box)
			if t >= 0.0 and t < best_t:
				best_t = t
				best = foe
		if best == null:
			continue
		var at := a.lerp(b, best_t)
		if best_t > 0.0:
			var query := PhysicsRayQueryParameters2D.create(a, at, Tuning.LAYER_WORLD)
			if not space.intersect_ray(query).is_empty():
				continue   # a wall first: the shot's own sweep handles it
		shot.global_position = at
		shot.call(&"_hit_entity", best, at, vel.normalized(), (best as CollisionObject2D).get_rid())
		hits += 1
	return hits


## Where along a -> b (0..1) the segment enters `box` (0 if a is inside); -1 if it misses.
static func _segment_enters(a: Vector2, b: Vector2, box: Rect2) -> float:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		var lo := box.position[axis]
		var hi := box.end[axis]
		if absf(d[axis]) < 0.0001:
			if a[axis] < lo or a[axis] > hi:
				return -1.0
			continue
		var u := (lo - a[axis]) / d[axis]
		var v := (hi - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
		if t0 > t1:
			return -1.0
	return t0


func offer_near() -> bool:
	return not offer.is_empty() and is_instance_valid(player) \
			and player.global_position.distance_to(offer_spot) <= Tuning.card_offer_reach


## A floor spot for the offer: near the room's lower left (the ledge's side), off the blocks.
func _offer_tile() -> Vector2i:
	var r := room()
	var want := Vector2i(StageRoom.cols / 3, StageRoom.rows * 2 / 3)
	var best := want
	var best_d := 1 << 20
	for row in range(3, StageRoom.rows - 3):
		for col in range(4, StageRoom.cols - 9):
			var free := true
			for q: Array in r.blocks:
				# Room for the floating chip, the mascot on its right and the line above.
				if col >= int(q[0]) - 3 and col <= int(q[0]) + int(q[2]) + 1 and row >= int(q[1]) - 1 and row <= int(q[1]) + int(q[3]) + 4:
					free = false
					break
			var d := absi(col - want.x) + absi(row - want.y)
			if free and d < best_d:
				best_d = d
				best = Vector2i(col, row)
	return best


## The mascot hops in with an offer ({}: it goes back to its ledge).
func _show_offer(o: Dictionary) -> void:
	offer = o
	if panels != null and panels.mode == &"swap":
		close_swap()
	perch.away = not o.is_empty()
	perch.queue_redraw()
	if o.is_empty():
		offer_view.show_offer({})
		return
	var t := _offer_tile()
	offer_spot = StageRoom.tile_center(t.x, t.y)
	offer_view.position = Vector2(room_at) + (offer_spot / WORLD_PX).round()
	offer_view.from = perch.position - offer_view.position
	offer_view.show_offer(o)


## Where the offered chip floats, on the art frame (its top-left): the flight to the bay starts there.
func chip_at() -> Vector2:
	return offer_view.position + Vector2(-KitCard.CHIP.x / 2.0, offer_view.chip_top)


## M71b.2: a chip snapped into its bay (Tower.seated): the hit that sells it. Three frames of
## hit-stop, a 1 px screen kick, the mascot's hop, a ring in the tag's colour under the player
## (Time-reload: the rounds blink instead). Nothing of it under reduce_flashing.
func _on_seated(_index: int, id: String) -> void:
	installs += 1
	perch.on_installed()
	if SaveGame.reduce_flashing():
		return
	var now := Time.get_ticks_msec()
	_kick_until = now + 60
	_hitstop_until = now + 50
	RunState.set_time_factor(HITSTOP, 0.05)
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null:
		kit.flash_ring(CardModules.tag_of(id))
		if id == "time_reload":
			kit.flash_row()


## The offer is taken: into a free bay, or the swap on a full card. False without an offer.
func take_offer() -> bool:
	if offer.is_empty() or panels.mode != &"":
		return false
	var id := String(offer["id"])
	if card.has(id):
		_show_offer({})
		return false
	if card.full():
		open_swap()
		return true
	tower.fly_from = chip_at()
	card.slot_in(id)
	tower.fly_from = Vector2.ZERO
	_show_offer({})
	return true


func open_swap() -> void:
	RunState.set_pause(&"card_swap", true)
	tower.swap_on = true
	panels.open_swap(0)
	_on_swap_chosen(-1)


## The swap: `index` < 0 the choice only moved; else bay `index` gives up its module.
func _on_swap_chosen(index: int) -> void:
	if offer.is_empty():
		close_swap()
		return
	var id := String(offer["id"])
	if index >= 0:
		tower.fly_from = chip_at()
		card.swap(index, id)
		tower.fly_from = Vector2.ZERO
		close_swap()
		_show_offer({})
		return
	tower.swap_sel = panels.sel
	var out := card.at(panels.sel)
	panels.lose = {"id": out.id, "tag": out.tag, "dash": out.replaces_dash()} if out != null else {}
	panels.gain = {"id": id, "tag": CardModules.tag_of(id), "dash": id == "slow_motion"}
	panels.pair = card.would_pair(id, panels.sel)
	panels.queue_redraw()
	tower.queue_redraw()


## The swap closes with the card as it is (the offer stays in the room).
func close_swap() -> void:
	RunState.set_pause(&"card_swap", false)
	tower.swap_on = false
	tower.swap_sel = -1
	if panels.mode == &"swap":
		panels.close()


## True when a pick may open now (nothing else has stopped the game).
func can_pick() -> bool:
	return ended == &"" and panels.mode == &"" and not get_tree().paused


## A pick of `cards` (a pack's, a level's: BoosterPack / PickOffer dictionaries); `take` gets
## the chosen one.
func open_pick(title: String, cards: Array[Dictionary], take: Callable) -> void:
	_pick_cards = cards
	_pick_take = take
	var shown: Array[Dictionary] = []
	for c in cards:
		var kind := String(c.get("kind", "upgrade"))
		var id := String(c.get("id", ""))
		var is_gun := kind == "upgrade" or kind == "new"
		shown.append({"title": id.capitalize() if is_gun else ("Heart" if kind == "hp" else "Power"), "kind": kind,
			"gun": id if is_gun else "", "rank": int(c.get("rank", 1)), "from": int(c.get("from", int(c.get("rank", 1)) - 1))})
	RunState.set_pause(&"card_pick", true)
	panels.open_pick(title, shown)


func _on_picked(index: int) -> void:
	var cards := _pick_cards
	var take := _pick_take
	_pick_cards = []
	_pick_take = Callable()
	panels.close()
	RunState.set_pause(&"card_pick", false)
	if index >= 0 and index < cards.size() and take.is_valid():
		take.call(cards[index])


func _panel_input(event: InputEvent) -> void:
	var at := Vector2.ZERO
	if event is InputEventMouse:
		at = ((event as InputEventMouse).position - _ui.position) / k
	if event is InputEventMouseMotion:
		panels.hover(at)
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if panels.mode == &"swap":
			var bay := tower.bay_at(at)
			if bay >= 0 and bay == panels.sel:
				_on_swap_chosen(bay)
			elif bay >= 0:
				panels.sel = bay
				_on_swap_chosen(-1)
		else:
			panels.click(at)
	elif event is InputEventKey and event.pressed and not event.echo:
		panels.key(event as InputEventKey)
	get_viewport().set_input_as_handled()


## +1 heart container, filled (a pick's heart).
func gain_heart() -> void:
	var h := Component.find(player, Health) as Health
	var hp := h.hp()
	h.base_max_hp += 1.0
	h.hp_ratio = minf(1.0, (hp + 1.0) / h.max_hp())


func heal_heart() -> void:
	(Component.find(player, Health) as Health).heal(1.0)


## A fresh run: the scene again, a new seed.
func restart() -> void:
	RunState.clear_pauses()
	get_tree().reload_current_scene()


func _finish(how: StringName) -> void:
	if ended != &"":
		return
	ended = how
	RunState.set_pause(END, true)
	_end.visible = true
	_end.queue_redraw()


func _draw_end() -> void:
	var paused := ended == &""
	var title := "PAUSED" if paused else ("STAGE CLEAN" if ended == &"clean" else "CRASHED")
	var rows: Array = ["ESC TO GO ON"] if paused else ["ROOMS CLEANED %d" % rooms_cleared, "BUGS REMOVED %d" % kills, "BITS %d" % bits, "", "PRESS SPACE TO RUN AGAIN"]
	var w := 170
	var h := 34 + rows.size() * 10
	var buf := KitArt.tex_of("end|%s|%s" % [title, str(rows)], func() -> KitBuf:
		var b := KitBuf.new(w + 3, h + 3)
		b.tint(3, 3, w, h, KitArt.SHADE)
		KitArt.panel(b, 0, 0, w, h, "plum")
		KitArt.text(b, title, (w - KitArt.text_width(title, true)) / 2, 8, KitArt.c("gold", 4), true, null, KitArt.ink())
		for i in rows.size():
			KitArt.text(b, String(rows[i]), (w - KitArt.text_width(String(rows[i]))) / 2, 28 + i * 10, KitArt.c("bone", 4))
		return b)
	_end.draw_rect(Rect2(Vector2(room_at), Vector2(StageRoom.art_size())), KitArt.alpha(KitArt.c("ink", 0), 0.55))
	_end.draw_texture(buf, Vector2(TOWER_W + (art.x - TOWER_W - w) / 2, (art.y - h) / 2))


# --- what the run reacts to ------------------------------------------------------------------

## Every body gets the kit's look as it enters the world; enemies also stop at the doors.
func _dress(entity: Node) -> void:
	if not (entity is Node2D) or entity.has_node(^"Kit"):
		return
	var kind := StringName(entity.get(&"kind")) if entity.get(&"kind") != null else &""
	var actor := KitActor.new()
	actor.name = "Kit"
	match kind:
		&"player":
			actor.mode = &"player"
			actor.look = "player"
		&"enemy":
			actor.look = CardFoes.look_of(entity)
			(entity as CollisionObject2D).collision_mask |= CardFoes.PLUG_LAYER
			if int(entity.get(&"generation")) > 0:
				actor.px = 2.0
		&"player_projectile":
			actor.mode = &"shot"
			actor.look = "bullet"
		&"enemy_projectile":
			actor.mode = &"shot"
			actor.look = "bullet_enemy"
		&"pickup":
			actor.mode = &"pickup"
			actor.look = "heart" if StringName(entity.get(&"pickup_kind")) == &"heal" else "bit"
			if actor.look == "bit" and StringName(entity.get(&"weapon_id")) != BIT:
				actor.look = "xp"   # a Level-up gem
			actor.ground = 6.0
		_:
			actor.free()
			return
	var shape := _half_height(entity)
	if shape > 0.0 and kind != &"pickup":
		actor.ground = shape
	(entity as CanvasItem).self_modulate.a = 0.0
	var visual := entity.get_node_or_null(^"Visual") as CanvasItem
	if visual != null:
		visual.self_modulate.a = 0.0
	if kind == &"player":
		var aim := entity.get_node_or_null(^"Aim") as CanvasItem
		if aim != null:
			aim.modulate.a = 0.0   # the player script rewrites `visible` every frame
	entity.add_child(actor)
	if kind == &"enemy" and card != null:
		card.each(&"on_enemy_spawned", [entity])


static func _half_height(entity: Node) -> float:
	for c in entity.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			return ((c as CollisionShape2D).shape as RectangleShape2D).size.y / 2.0
		if c is CollisionShape2D and (c as CollisionShape2D).shape is CircleShape2D:
			return ((c as CollisionShape2D).shape as CircleShape2D).radius
	return 0.0


func _on_enemy_killed(enemy: Node, info: RefCounted) -> void:
	kills += 1
	if info is DamageInfo and (info as DamageInfo).faction == &"player":
		card.each(&"on_kill", [enemy, info])
	var at := (enemy as Node2D).global_position if enemy is Node2D else Vector2.ZERO
	KitFx.play(world, "fx_poof", at, 10.0)
	var inside := StageRoom.floor_rect().grow(-12.0)
	for i in Tuning.card_bits_per_kill:
		var off := Vector2(RunState.loot_rng.randf_range(-22.0, 22.0), RunState.loot_rng.randf_range(-16.0, 16.0))
		_drop(&"gem", _clamp(at + off, inside))
	if RunState.loot_rng.randf() < Tuning.card_heart_chance:
		_drop(&"heal", _clamp(at, inside))


static func _clamp(p: Vector2, r: Rect2) -> Vector2:
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


func _drop(what: StringName, at: Vector2) -> void:
	_serial += 1
	RunState.spawn(PICKUP_SCENE, at, {&"pickup_kind": what, &"serial": _serial, &"weapon_id": BIT if what == &"gem" else &""})


func _on_pickup(what: StringName, id: StringName) -> void:
	if what == &"gem" and id == BIT:
		bits += 1
	elif what == &"heal":
		(Component.find(player, Health) as Health).heal(1.0)


func _on_player_hit(_info: RefCounted) -> void:
	room_hits += 1
	perch.on_hit()


func _on_player_died() -> void:
	_finish(&"crashed")


func _on_shot(projectile: Node) -> void:
	if not (projectile is Node2D) or StringName(projectile.get(&"faction")) != &"player":
		return
	var p := projectile as Node2D
	var dir := Vector2.RIGHT.rotated(p.global_rotation)
	# At the gun's tip, not where the shot was born.
	var tip := player.global_position + dir * MUZZLE if is_instance_valid(player) else p.global_position
	var fx := KitFx.play(world, "fx_muzzle", tip, 24.0, false, false)
	fx.rotation = dir.angle()


func _on_shot_hit(_projectile: Node, _target: Node, pos: Vector2) -> void:
	KitFx.play(world, "fx_spark", pos, 20.0)


func _on_shot_hit_wall(_projectile: Node, pos: Vector2, _normal: Vector2) -> void:
	KitFx.play(world, "fx_spark", pos, 20.0)


func _on_explosion(pos: Vector2, radius: float) -> void:
	KitFx.blast(world, pos, radius)
