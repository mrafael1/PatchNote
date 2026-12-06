class_name TargetDummy
extends StaticBody2D
## M84 (PLAN 0.18, the friends playtest): the armory's target dummy. The armory is a test range now
## (shooting and the weapon swap are allowed there, no round is spent): this stands on its floor and
## takes the player's shots. A hit answers (a white flash, a wobble, the damage rising over it, the
## enemy hit sound); it has no Health, so it never dies, never drops anything, pays nothing and is
## no enemy (not in the `enemy` group: no module, aim assist, piggy or kill counter sees it). It draws
## no RNG. It is a body on the enemy body layer in the `entities` group, so a player's shot stops on
## it (or pierces it) through the shot's own hit code. A blast close to it answers too.
## reduce_flashing: no white flash and half the wobble.

const SIZE := Vector2(42, 66)        ## the body (world px), its feet at the node's origin
const FLASH_MS := 90
const WOBBLE_MS := 420
const POP_MS := 650
const POPS := 6

var game: CardGame
var hits := 0                        ## shots and blasts that answered (tests)
var damage := 0.0                    ## the damage they carried (tests; a blast's is not known: 0)
var _hit_at := -100000
var _pops: Array = []                ## [[text, msec, x]] the numbers rising, newest last


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = Tuning.LAYER_ENEMY_BODY
	collision_mask = 0
	add_to_group(&"entities")   # a shot treats it as a body, not a wall (no RunState.register_entity: no kind)
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -SIZE.y / 2.0)
	add_child(cs)
	EventBus.projectile_hit.connect(_on_hit)
	EventBus.explosion.connect(_on_blast)


func _exit_tree() -> void:
	if EventBus.projectile_hit.is_connected(_on_hit):
		EventBus.projectile_hit.disconnect(_on_hit)
	if EventBus.explosion.is_connected(_on_blast):
		EventBus.explosion.disconnect(_on_blast)


func _on_hit(projectile: Node, target: Node, _pos: Vector2) -> void:
	if target != self or not is_inside_tree():
		return
	var d := float(projectile.get(&"damage")) if projectile != null and projectile.get(&"damage") != null else 0.0
	struck(d)


func _on_blast(pos: Vector2, radius: float) -> void:
	if is_inside_tree() and global_position.distance_to(pos) <= radius + SIZE.x:
		struck(0.0)


## One hit of `d` damage (0: unknown): the answer, nothing else.
func struck(d: float) -> void:
	hits += 1
	damage += d
	_hit_at = Time.get_ticks_msec()
	if d > 0.0:
		var txt := str(roundi(d)) if absf(d - roundf(d)) < 0.05 else "%.1f" % d
		_pops.append([txt, _hit_at, [-10.0, 8.0, -2.0, 12.0, -14.0, 4.0][hits % 6]])
		if _pops.size() > POPS:
			_pops.pop_front()
	if game != null and game.ears != null:
		game.ears.play(&"hit_foe")
	queue_redraw()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _hit_at < maxi(WOBBLE_MS, POP_MS) or not _pops.is_empty():
		while not _pops.is_empty() and now - int(_pops[0][1]) > POP_MS:
			_pops.pop_front()
		queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec()
	var since := now - _hit_at
	var calm := SaveGame.reduce_flashing()
	var lit := since < FLASH_MS and not calm
	var tex := KitArt.tex_of("dummy|%d" % int(lit), func() -> KitBuf: return art(lit))
	var px := CardGame.WORLD_PX
	var size := tex.get_size() * px
	var shadow := KitArt.shadow_tex(14, 4)
	draw_texture_rect(shadow, Rect2(Vector2(-7, -3) * px, Vector2(14, 4) * px), false)
	var tilt := 0.0
	if since < WOBBLE_MS:
		var u := 1.0 - float(since) / WOBBLE_MS
		tilt = sin(since * 0.045) * 0.22 * u * (0.5 if calm else 1.0)
	draw_set_transform(Vector2.ZERO, tilt, Vector2.ONE)
	draw_texture_rect(tex, Rect2(Vector2(-roundf(size.x / 2.0), -size.y), size), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for p: Array in _pops:
		var u := clampf(float(now - int(p[1])) / POP_MS, 0.0, 1.0)
		var t := KitArt.tex_of("dummy_pop|%s" % p[0], func() -> KitBuf: return KitArt.text_buf(String(p[0]), Color.WHITE, false, null, KitArt.ink()))
		var at := Vector2(float(p[2]) * px / 3.0 - t.get_width() * px / 2.0, -size.y - 6.0 - u * 30.0)
		draw_texture_rect(t, Rect2(at.round(), t.get_size() * px), false, Color(1, 1, 1, 1.0 - u * u))


## The dummy in art px (18 x 26): a crash-test target on a post, a round board with red and bone
## rings and a gold bullseye, a striped base plate; `lit` its white hit frame.
static func art(lit: bool) -> KitBuf:
	var b := KitBuf.new(18, 26)
	var rd := KitArt.ramp("red")
	var bn := KitArt.ramp("bone")
	var gy := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	# The base plate with hazard stripes.
	b.rect(2, 22, 14, 3, gy[1]).rect(2, 22, 14, 1, gy[3])
	for i in 4:
		b.rect(3 + i * 4, 23, 2, 2, gd[2])
	# The post.
	b.rect(8, 15, 2, 7, bn[1]).rect(8, 15, 1, 7, bn[2])
	# The board.
	b.disc(9, 8, 7.5, rd[1]).disc(9, 8, 6.5, rd[2]).disc(9, 8, 5.0, bn[4]).disc(9, 8, 3.5, rd[2]).disc(9, 8, 1.8, gd[3])
	b.put(6, 4, Color.WHITE).put(7, 3, bn[4])
	var out := b.outlined(KitArt.ink())
	return out.flashed() if lit else out
