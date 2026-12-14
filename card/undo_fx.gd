class_name UndoFx
extends Node2D
## M133: what the UNDO module (mod_undo.gd) shows in the room. A REWIND: the player is already back
## where they stood; a cyan GHOST of them runs back along the undone path from where they left to
## where they landed in RUN_S (fast), leaving the path behind it as a dotted cyan tape with two
## fainter ghosts trailing (each gone once it lands); the tape then fades over FADE_S. A small cyan ring at the landing and the
## "REWIND" sign; OVERCLOCKED's hearts coming back add a "HEART BACK" sign. Evolved: the ECHO, a lime
## ghost of the player walking the undone path again (the module moves it and fires its shots).
## Under reduce_flashing: no white (the ghost's core and the tape are cyan / bone), no ring; the ghost
## still runs (a movement, not a flash). Looks only: it reads the module and draws pixels; it changes
## nothing, draws no RNG.
## M137.1 (owner 2026-12-15: "a ghost shows where you will go"): while the key is ready a translucent
## cyan GHOST of the player stands where a rewind would put them (the module's ghost_at: the logged
## point the window back, so it walks the player's own path behind them; in a STRATEGY MODE turn
## fight, REWIND's turn-start mark on your turn), with a small dotted ring at its feet. While the key
## cools the ghost is hidden; when it is ready again the ghost fades in over SHOW_S (an alpha ramp,
## the same under reduce_flashing: nothing on it ever blinks). Hidden while it stands on the player.

const RUN_S := 0.25       ## real seconds the ghost takes to run back
const FADE_S := 0.45      ## ...then the tape fades over this
const TRAIL: Array[float] = [0.0, 0.035, 0.07]   ## the ghost and the two behind it (real seconds later)
const SHOW_S := 0.3       ## M137.1: real seconds the standing ghost takes to fade in once the key is ready
const GHOST_A := 0.6      ## ...its body's alpha (a pale hologram, not a body)
const NEAR := 10.0        ## ...hidden while it stands this close to the player (world px)

var undo: CardModule
var path: Array[Vector2] = []   ## newest first: from where the player left to where they landed
var _lens: Array[float] = []    ## cumulative length along `path`
var _t := -100.0                ## real seconds the last rewind started
var _tex: Texture2D             ## the player's sprite at the last rewind (the ghost, the echo)
var _px := 3.0
var _ground := 15.0
var ghost := Vector2.INF        ## M137.1: where the standing ghost is drawn now (INF: hidden)
var ghost_a := 0.0              ## ...its strength (0..1: the fade-in)
var _shown_t := -100.0          ## real seconds the key last became ready (the fade-in's start)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS   # M137.1: drawn on a STRATEGY MODE turn too (the tree held)
	z_index = 5
	add_to_group(&"card_undo_fx")


## A rewind along `p` (newest first); `kit` the player's KitActor (null: no ghost); `healed` the
## hearts it gave back (OVERCLOCKED).
func rewind(p: Array[Vector2], kit: Node, healed := 0.0) -> void:
	path = p
	_lens = [0.0]
	for i in range(1, path.size()):
		_lens.append(_lens[i - 1] + path[i - 1].distance_to(path[i]))
	_t = RunState.real_time()
	var actor := kit as KitActor
	if actor != null:
		var tex := actor.sprite_tex()
		if tex != null:
			_tex = tex
			_px = actor.px
			_ground = actor.ground
	if path.is_empty() or not is_instance_valid(get_parent()):
		return
	var to := path[path.size() - 1]
	_sign("REWIND", "cyan", to + Vector2(0, -44))
	if healed > 0.0:
		_sign("HEART BACK", "red", to + Vector2(0, -84))   # a sign higher (each is 33 world px tall)
	if not SaveGame.reduce_flashing():
		KitFx.ring(get_parent(), to + Vector2(0, 10), 10, "cyan")


func _sign(text: String, ramp: String, at: Vector2) -> void:
	KitFx.rise(get_parent(), KitArt.tex_of("m109sign|%s|%s" % [text, ramp], func() -> KitBuf: return KitMods4.sign(text, ramp)), at, 0.8)


## 0..1 of the way back the ghost is now (1: landed).
func run_u() -> float:
	return clampf((RunState.real_time() - _t) / RUN_S, 0.0, 1.0)


## 0..1: how strong the tape is now (1 while the ghost runs, then fading).
func strength() -> float:
	return clampf(1.0 - (RunState.real_time() - _t - RUN_S) / FADE_S, 0.0, 1.0)


## The point `u` (0..1) of the way along the path.
func point_at(u: float) -> Vector2:
	if path.is_empty():
		return Vector2.ZERO
	var total: float = _lens[_lens.size() - 1]
	var d := clampf(u, 0.0, 1.0) * total
	for i in range(1, path.size()):
		if _lens[i] >= d:
			var seg := maxf(0.0001, _lens[i] - _lens[i - 1])
			return path[i - 1].lerp(path[i], (d - _lens[i - 1]) / seg)
	return path[path.size() - 1]


func _process(_delta: float) -> void:
	_track()
	queue_redraw()


## M137.1: where the standing ghost is now and how strong (hidden while the key cools, fading in when
## it is ready again, hidden on the player).
func _track() -> void:
	var at := Vector2.INF
	if undo != null and undo.game != null and is_instance_valid(undo.game.player):
		at = undo.call(&"ghost_at")
		if at != Vector2.INF and at.distance_to(undo.game.player.global_position) < NEAR:
			at = Vector2.INF
	var now := RunState.real_time()
	if at == Vector2.INF:
		ghost = Vector2.INF
		ghost_a = 0.0
		_shown_t = -100.0
		return
	if ghost == Vector2.INF and _shown_t < 0.0:
		_shown_t = now
	ghost = at
	ghost_a = clampf((now - _shown_t) / SHOW_S, 0.0, 1.0)


func _pix(p: Vector2i, size: int, c: Color) -> void:
	var px := CardGame.WORLD_PX
	var o := float(size / 2)
	draw_rect(Rect2((Vector2(p) - Vector2(o, o)) * px, Vector2(size, size) * px), c)


## The player's sprite at `at` (world), tinted `tint` over a rim of `rim`.
func _ghost(at: Vector2, rim: Color, tint: Color) -> void:
	if _tex == null:
		return
	var size := _tex.get_size() * _px
	var o := at + Vector2(-roundf(size.x / 2.0), _ground - size.y + _px)
	for d: Vector2 in [Vector2(_px, 0), Vector2(-_px, 0), Vector2(0, _px), Vector2(0, -_px)]:
		draw_texture_rect(_tex, Rect2(o + d, size), false, rim)
	draw_texture_rect(_tex, Rect2(o, size), false, tint)


## M137.1: the standing ghost where the key would put the player: a dotted cyan ring at its feet and
## the player's own sprite (as it is now) in a translucent cyan, steady (no flicker at any setting).
func _draw_standing(cy: Array) -> void:
	if ghost == Vector2.INF or ghost_a <= 0.0:
		return
	var actor := undo.game.player.get_node_or_null(^"Kit") as KitActor
	var tex := actor.sprite_tex() if actor != null else null
	# The ring at its feet (every other art px of a 5 px circle, flattened: the floor).
	var feet := Vector2i((ghost / CardGame.WORLD_PX).round()) + Vector2i(0, 4)
	var rc: Color = cy[4]
	rc.a = 0.85 * ghost_a
	for i in 20:
		if i % 2 == 0:
			var a := TAU * float(i) / 20.0
			_pix(feet + Vector2i(roundi(cos(a) * 7.0), roundi(sin(a) * 3.0)), 1, rc)
	if tex == null:
		return
	var px := actor.px
	var size := tex.get_size() * px
	var o := ghost + Vector2(-roundf(size.x / 2.0), actor.ground - size.y + px)
	var rim: Color = cy[4]
	rim.a = 0.5 * ghost_a
	for d: Vector2 in [Vector2(px, 0), Vector2(-px, 0), Vector2(0, px), Vector2(0, -px)]:
		draw_texture_rect(tex, Rect2(o + d, size), false, rim)
	var tint: Color = cy[4].lerp(Color.WHITE, 0.5)   # a pale hologram (the sprite's own colours read dark under cyan)
	tint.a = GHOST_A * ghost_a
	draw_texture_rect(tex, Rect2(o, size), false, tint)


func _draw() -> void:
	if undo == null or undo.game == null:
		return
	var calm := SaveGame.reduce_flashing()
	var cy := KitArt.ramp("cyan")
	_draw_standing(cy)
	var s := strength()
	if s > 0.0 and path.size() >= 1:
		var u := run_u()
		# The tape: the path from where the player left to the ghost, dotted (every other art px).
		var core: Color = cy[4] if calm else (Color.WHITE if u < 1.0 else cy[4])
		core.a = s
		var glow: Color = cy[2]
		glow.a = 0.7 * s
		var reach := u * float(_lens[_lens.size() - 1])
		var n := 0
		for i in range(1, path.size()):
			if _lens[i - 1] > reach:
				break
			var b := path[i] if _lens[i] <= reach else point_at(u)
			for q: Vector2i in TraceFx.line_px(path[i - 1], b):
				n += 1
				if n % 2 == 0:
					_pix(q, 3, glow)
					_pix(q, 1, core)
		# The ghost and the two behind it, fainter, each a moment later; each goes once it has landed
		# (the player stands there).
		for k in TRAIL.size():
			var gu := clampf((RunState.real_time() - _t - TRAIL[k]) / RUN_S, 0.0, 1.0)
			if gu <= 0.0 or gu >= 1.0:
				continue
			var a := 0.85 if k == 0 else 0.45 / k
			var rim: Color = cy[2]
			rim.a = 0.6 * a
			var tint: Color = cy[4] if calm or k > 0 else cy[4].lerp(Color.WHITE, 0.4)
			tint.a = a
			_ghost(point_at(gu), rim, tint)
	# Evolved: the echo walking the undone path again.
	var at: Vector2 = undo.call(&"echo_at")
	if at != Vector2.INF:
		var lm := KitArt.ramp("lime")
		var rim2: Color = lm[2]
		rim2.a = 0.55
		var tint2: Color = lm[4].lerp(Color.WHITE, 0.3)
		tint2.a = 0.55   # a hologram (Teleport's decoy's family), not a body
		_ghost(at, rim2, tint2)
