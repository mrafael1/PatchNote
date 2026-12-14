class_name DanceFx
extends Node2D
## M132.5 BLADE DANCE (owner 2026-12-15: "teleport to each parried attacker, a more stylised
## chain"): what the chain shows in the room while the player blinks from attacker to attacker
## (mod_katana.gd _tick_dance). The SWORD PATH: a tapered stroke from each stop to the next, in the
## order the strikes landed (a violet glow, a bright core; each new piece zips out from the last
## stop in ZIP_S), held while the chain runs, then fading. An AFTERIMAGE of the player, violet, where
## it stood before each blink, fading over GHOST_S. A small diamond at each stop. The FLOURISH on
## the last strike: an X of two strokes crossing the last attacker.
## Under reduce_flashing: no white anywhere (the cores are bone), the pieces appear whole (no zip),
## the path and the afterimages only fade (nothing strobes). Looks only: it reads what the module
## hands it and draws pixels; it changes nothing, draws no RNG.

const ZIP_S := 0.07       ## real seconds a new piece takes to run out to its stop
const GHOST_S := 0.75     ## real seconds an afterimage fades over
const HOLD_S := 0.3       ## the path holds this long after the chain ends...
const FADE_S := 0.6       ## ...then fades over this
const X_S := 0.12         ## the flourish's strokes run out over this
const X_LEN := 34.0       ## world px each arm of the flourish's X

var stops: Array = []     ## {at: Vector2 (world), t: real s}: where the chain began, then each landing
var ghosts: Array = []    ## {at, tex, px, ground, t}
var done_at := -1.0       ## real seconds the chain ended (-1: running)
var x_at := Vector2.INF   ## the flourish's centre (INF: none yet)
var x_dir := Vector2.RIGHT
var x_t := -1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 21   # over the bodies and the slash's crescent (20): the path and the X read on top
	add_to_group(&"card_dance_fx")


## The chain begins with the player at `at`.
func begin(at: Vector2) -> void:
	stops = [{"at": at, "t": RunState.real_time()}]


## The player (its KitActor `kit`, null: none) leaves `from` for `to`: an afterimage at `from`, a new
## piece of the path.
func blink(kit: KitActor, from: Vector2, to: Vector2) -> void:
	var now := RunState.real_time()
	if kit != null:
		var tex := kit.sprite_tex()
		if tex != null:
			ghosts.append({"at": from, "tex": tex, "px": kit.px, "ground": kit.ground, "t": now})
	stops.append({"at": to, "t": now})
	queue_redraw()


## The last strike landed on an attacker at `at`, cut along `dir`: the flourish.
func flourish(at: Vector2, dir: Vector2) -> void:
	x_at = at
	x_dir = dir if dir != Vector2.ZERO else Vector2.RIGHT
	x_t = RunState.real_time()


## The chain is over: the path holds, then fades, then this node goes.
func finish() -> void:
	if done_at < 0.0:
		done_at = RunState.real_time()


## 0..1: how strong the path is now (1 while the chain runs).
func strength() -> float:
	if done_at < 0.0:
		return 1.0
	return clampf(1.0 - (RunState.real_time() - done_at - HOLD_S) / FADE_S, 0.0, 1.0)


func _process(_delta: float) -> void:
	if done_at >= 0.0 and RunState.real_time() - done_at > HOLD_S + FADE_S + 0.05:
		var now := RunState.real_time()
		if ghosts.all(func(g: Dictionary) -> bool: return now - float(g["t"]) > GHOST_S):
			queue_free()
			return
	queue_redraw()


func _pix(p: Vector2i, size: int, c: Color) -> void:
	var px := CardGame.WORLD_PX
	var o := float(size / 2)
	draw_rect(Rect2((Vector2(p) - Vector2(o, o)) * px, Vector2(size, size) * px), c)


## A tapered stroke a -> b (1 art px at its ends, `w` at its middle), `u` (0..1) of it drawn from a.
func _stroke(a: Vector2, b: Vector2, w: int, u: float, glow: Color, core: Color) -> void:
	var dots := TraceFx.line_px(a, b)
	var n := dots.size()
	if n == 0:
		return
	var shown := clampi(ceili(u * n), 0, n)
	for j in shown:
		var k := float(j) / maxf(1.0, n - 1)
		var t := 1 + roundi((w - 1) * sin(PI * k))
		_pix(dots[j], t + 2, glow)
	for j in shown:
		var k := float(j) / maxf(1.0, n - 1)
		var t := maxi(1, roundi((w - 1) * sin(PI * k)))
		_pix(dots[j], t, core)


func _draw() -> void:
	var now := RunState.real_time()
	var calm := SaveGame.reduce_flashing()
	var v := KitArt.ramp("violet")
	var bone := KitArt.c("bone", 4)
	var ink := KitArt.ink()
	# The afterimages: the player's sprite where it stood, violet, fading.
	for g: Dictionary in ghosts:
		var u := clampf(1.0 - (now - float(g["t"])) / GHOST_S, 0.0, 1.0)
		if u <= 0.0:
			continue
		var tex: Texture2D = g["tex"]
		var px := float(g["px"])
		var size := tex.get_size() * px
		var at: Vector2 = (g["at"] as Vector2) + Vector2(-roundf(size.x / 2.0), float(g["ground"]) - size.y + px)
		# A violet rim (the sprite offset a pixel each way), then the sprite tinted violet on it.
		var rim: Color = v[2]
		rim.a = 0.6 * u
		for o: Vector2 in [Vector2(px, 0), Vector2(-px, 0), Vector2(0, px), Vector2(0, -px)]:
			draw_texture_rect(tex, Rect2(at + o, size), false, rim)
		var tint: Color = v[4]
		tint.a = 0.8 * u
		draw_texture_rect(tex, Rect2(at, size), false, tint)
	# The sword path, stop to stop in order.
	var s := strength()
	if s > 0.0:
		for i in range(1, stops.size()):
			var a: Vector2 = stops[i - 1]["at"]
			var b: Vector2 = stops[i]["at"]
			var age := now - float(stops[i]["t"])
			var u := 1.0 if calm else clampf(age / ZIP_S, 0.0, 1.0)
			var glow: Color = v[2]
			glow.a = 0.85 * s
			var fresh := not calm and age < ZIP_S * 2.0 and done_at < 0.0
			var core: Color = Color.WHITE if fresh else (bone if calm else v[4])
			core.a = s
			_stroke(a, b, 3, u, glow, core)
		# A diamond at each landing.
		for i in range(1, stops.size()):
			var q := Vector2i(((stops[i]["at"] as Vector2) / CardGame.WORLD_PX).round())
			var d: Color = ink
			d.a = s
			var c: Color = bone if calm else v[4]
			c.a = s
			for o: Vector2i in [Vector2i(0, -2), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0)]:
				_pix(q + o, 1, d)
			for o: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				_pix(q + o, 1, c)
	# The flourish: an X crossing the last attacker.
	if x_at != Vector2.INF and s > 0.0:
		var age := now - x_t
		var u := 1.0 if calm else clampf(age / X_S, 0.0, 1.0)
		var glow: Color = KitArt.c("red", 2)
		glow.a = 0.9 * s
		var core: Color = Color.WHITE if not calm and age < X_S * 2.0 else bone
		core.a = s
		for turn: float in [PI * 0.25, -PI * 0.25]:
			var d := x_dir.rotated(turn) * X_LEN
			_stroke(x_at - d, x_at + d, 3, u, glow, core)
