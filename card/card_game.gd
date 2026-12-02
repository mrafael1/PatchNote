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
	_build(seed_n)
	root.size_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	var root := get_tree().root
	if _prev_scale.size() == 3:
		root.content_scale_mode = _prev_scale[0]
		root.content_scale_aspect = _prev_scale[1]
		root.content_scale_size = _prev_scale[2]
	RunState.clear_pauses()
	RunState.world = null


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
	_ui.add_child(tower)
	perch = Perch.new()
	perch.name = "Perch"
	perch.position = Vector2(room_at + Vector2i(0, room_px.y) + KitTower.PERCH)
	_ui.add_child(perch)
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
	if r.kind == StageRoom.EXIT and from != "":
		_finish(&"clean")


## Enemies of this room still alive or on their way in.
func enemies_left() -> int:
	return RunState.count(&"enemy") + RunState.pending_count(&"enemy")


func _physics_process(_delta: float) -> void:
	if stage == null or ended != &"" or get_tree().paused:
		return
	var r := room()
	if not r.cleared and Engine.get_physics_frames() > _spawned_frame + 1 and enemies_left() == 0:
		r.cleared = true
		rooms_cleared += 1
		room_view.queue_redraw()
		perch.on_room_cleared()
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed):
			toggle_fullscreen()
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


static func _half_height(entity: Node) -> float:
	for c in entity.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			return ((c as CollisionShape2D).shape as RectangleShape2D).size.y / 2.0
		if c is CollisionShape2D and (c as CollisionShape2D).shape is CircleShape2D:
			return ((c as CollisionShape2D).shape as CircleShape2D).radius
	return 0.0


func _on_enemy_killed(enemy: Node, _info: RefCounted) -> void:
	kills += 1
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
	RunState.spawn(PICKUP_SCENE, at, {&"pickup_kind": what, &"serial": _serial})


func _on_pickup(what: StringName, _id: StringName) -> void:
	if what == &"gem":
		bits += 1
	elif what == &"heal":
		(Component.find(player, Health) as Health).heal(1.0)


func _on_player_hit(_info: RefCounted) -> void:
	perch.on_hit()


func _on_player_died() -> void:
	_finish(&"crashed")


func _on_shot(projectile: Node) -> void:
	if not (projectile is Node2D) or StringName(projectile.get(&"faction")) != &"player":
		return
	var p := projectile as Node2D
	var dir := Vector2.RIGHT.rotated(p.global_rotation)
	var fx := KitFx.play(world, "fx_muzzle", p.global_position, 24.0, false, false)
	fx.rotation = dir.angle()


func _on_shot_hit(_projectile: Node, _target: Node, pos: Vector2) -> void:
	KitFx.play(world, "fx_spark", pos, 20.0)


func _on_shot_hit_wall(_projectile: Node, pos: Vector2, _normal: Vector2) -> void:
	KitFx.play(world, "fx_spark", pos, 20.0)


func _on_explosion(pos: Vector2, radius: float) -> void:
	KitFx.blast(world, pos, radius)
