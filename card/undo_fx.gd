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

const RUN_S := 0.25       ## real seconds the ghost takes to run back
const FADE_S := 0.45      ## ...then the tape fades over this
const TRAIL: Array[float] = [0.0, 0.035, 0.07]   ## the ghost and the two behind it (real seconds later)

var undo: CardModule
var path: Array[Vector2] = []   ## newest first: from where the player left to where they landed
var _lens: Array[float] = []    ## cumulative length along `path`
var _t := -100.0                ## real seconds the last rewind started
var _tex: Texture2D             ## the player's sprite at the last rewind (the ghost, the echo)
var _px := 3.0
var _ground := 15.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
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
	queue_redraw()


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


func _draw() -> void:
	if undo == null or undo.game == null:
		return
	var calm := SaveGame.reduce_flashing()
	var cy := KitArt.ramp("cyan")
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
