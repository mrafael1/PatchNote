class_name GrappleHook
extends Node2D
## M75: the Grapple module's hook in the world. It flies from the player along `dir` at
## Tuning.card_hook_speed up to Tuning.card_hook_range. M75b (owner): a hook that hits a wall pulls
## the PLAYER to that point (Tuning.card_hook_zip_speed), stopping Tuning.card_hook_wall_stop short
## of it; the body moves by move_and_collide, so it never ends inside a wall or a body.
## The first enemy its line crosses (the drawn body, like a shot) takes Tuning.card_hook_damage;
## a normal enemy is then pulled to the player (it is inactive while it flies; 1.0: stunned
## after), an elite, a champion or the boss is only hurt. Overclocked: from the enemy it caught
## the hook jumps once to the nearest other enemy within Tuning.card_hook_chain. Enemies never
## pull the player (only a wall does). Drawn as a chain of links and a lime claw; nothing stops the game.
## M80: the module hears what the hook bites first: `caught` (an enemy, before its damage:
## IDENTITY THEFT steals a champion's crown, which makes it a common enemy the hook then pulls) and
## `grab_crate` (a Crates crate in its way: YEET throws it along the pull; the hook winds back, no zip).

const LINK := 4.0            ## art px between two links of the chain
const BACK_S := 0.12         ## an empty hook winds back this fast

var game: CardGame
var module: CardModule
var dir := Vector2.RIGHT
var from := Vector2.ZERO     ## where this leg starts (world px; the player, or the first enemy)
var head := Vector2.ZERO
var phase := "out"           ## "out", "pull", "zip" (M75b: the player to a wall), "back"
var caught: Node2D           ## the enemy on the hook
var chain_left := 0          ## more legs it may jump (overclocked)
var travelled := 0.0
var age := 0.0
var _pull_from := Vector2.ZERO
var _pull_to := Vector2.ZERO
var _froze: Array[Node] = []
var _back_from := Vector2.ZERO
var _second := false         ## this leg starts at the first enemy (overclocked's jump)
var _zip_to := Vector2.ZERO  ## M75b: where the player is pulled (world px)
var zipped := false          ## the player was pulled to a wall
var auto := false            ## thrown by Auto-fire: a wall only stops it (no pull the player did not ask for)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	head = from


func _anchor() -> Vector2:
	return game.player.global_position + Vector2(0, -6) if is_instance_valid(game.player) else from


func _physics_process(delta: float) -> void:
	age += delta
	match phase:
		"out":
			_fly(delta)
		"pull":
			_pull(delta)
		"zip":
			_zip(delta)
		_:
			var u := clampf(age / BACK_S, 0.0, 1.0)
			head = _back_from.lerp(_anchor(), u)
			if u >= 1.0:
				_end()
				return
	queue_redraw()


func _fly(delta: float) -> void:
	var step := Tuning.card_hook_speed * delta
	var a := head
	var b := head + dir * minf(step, Tuning.card_hook_range - travelled)
	travelled += a.distance_to(b)
	var best: Node2D = null
	var best_t := 2.0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		var kit := e.get_node_or_null(^"Kit") as KitActor
		if foe == null or kit == null or foe.is_queued_for_deletion() or foe == caught:
			continue
		var box := kit.body_rect().grow(Tuning.card_shot_grace)
		box.position += foe.global_position
		var t := CardGame._segment_enters(a, b, box)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = foe
	var space := get_world_2d().direct_space_state
	var wall_to := b if best == null else a.lerp(b, best_t)
	var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(a, wall_to, Tuning.LAYER_WORLD))
	if not hit.is_empty():
		head = hit["position"]
		var body: Variant = hit.get("collider")
		if body is CardCrate and module != null and module.has_method(&"grab_crate") and bool(module.call(&"grab_crate", body, dir)):
			_go_back()   # M80 YEET: the crate flies; the hook winds back
			return
		if not _second and not auto and is_instance_valid(game.player):
			_start_zip()
		else:
			_go_back()
		return
	if best != null:
		head = a.lerp(b, best_t)
		_catch(best)
		return
	head = b
	if travelled >= Tuning.card_hook_range - 0.5:
		_go_back()


## M75b: the hook bit a wall: the player is pulled along the chain to just short of it.
func _start_zip() -> void:
	var body := game.player as CharacterBody2D
	var to := head - dir * Tuning.card_hook_wall_stop
	var span := to - body.global_position
	if span.dot(dir) <= 1.0:
		_go_back()   # already that close to the wall
		return
	phase = "zip"
	age = 0.0
	_zip_to = to
	zipped = true
	if module != null:
		module.set(&"zips", int(module.get(&"zips")) + 1)


func _zip(delta: float) -> void:
	var body := game.player as CharacterBody2D
	if body == null or not is_instance_valid(body) or age >= Tuning.card_hook_zip_s:
		_go_back()
		return
	var left := _zip_to - body.global_position
	var step := Tuning.card_hook_zip_speed * delta
	if left.length() <= step or left.dot(dir) <= 0.0:
		body.move_and_collide(left.project(dir) if left.dot(dir) > 0.0 else Vector2.ZERO)
		_go_back()
		return
	if body.move_and_collide(dir * step) != null:
		_go_back()   # a wall corner or a body in the way: it stops against it, never in it


func _go_back() -> void:
	phase = "back"
	age = 0.0
	_back_from = head


## The hook bites `foe`: damage, then a pull (a normal enemy) or back (the others).
func _catch(foe: Node2D) -> void:
	caught = foe
	if module != null and module.has_method(&"caught"):
		module.call(&"caught", foe)   # M80 IDENTITY THEFT: a champion's crown comes off first
	var h := Component.find(foe, Health) as Health
	if h != null:
		h.take(DamageInfo.make(Tuning.card_hook_damage, &"projectile", &"player", head, &"card_grapple"))
	if module != null:
		module.set(&"hits", int(module.get(&"hits")) + 1)
	if not is_instance_valid(foe) or foe.is_queued_for_deletion() or (h != null and h.dead) or not pullable(foe):
		_next_leg(foe)
		return
	var to := _anchor()
	var away := (foe.global_position - to)
	var stop := to + (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * Tuning.card_hook_stop
	var space := get_world_2d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters2D.create(foe.global_position, stop, Tuning.LAYER_WORLD)).is_empty():
		_next_leg(foe)   # a wall between it and the player: it is only hurt
		return
	phase = "pull"
	age = 0.0
	_second = false
	_pull_from = foe.global_position
	_pull_to = stop
	if foe.process_mode != Node.PROCESS_MODE_DISABLED:
		foe.process_mode = Node.PROCESS_MODE_DISABLED
		_froze.append(foe)
	if module != null:
		module.set(&"pulls", int(module.get(&"pulls")) + 1)


## A normal enemy is pulled; an elite, a champion or the boss is not.
static func pullable(foe: Node) -> bool:
	return not (foe.get(&"card_elite") == true or foe.get(&"card_boss") == true or foe.has_meta(&"card_champion"))


func _pull(_delta: float) -> void:
	var u := clampf(age / maxf(Tuning.card_hook_pull_s, 0.01), 0.0, 1.0)
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	if not is_instance_valid(caught) or caught.is_queued_for_deletion():
		_go_back()
		return
	caught.global_position = _pull_from.lerp(_pull_to, e)
	head = caught.global_position + Vector2(0, -6)
	if u >= 1.0:
		var arrived := caught
		_release(arrived)
		if module != null and module.has_method(&"arrived"):
			module.call(&"arrived", arrived)   # M77d: Grapple evolved, it explodes
		_next_leg(arrived)


## Lets `foe` go (1.0 and up: stunned for Tuning.card_hook_stun_s first, by the module).
func _release(foe: Node) -> void:
	if foe in _froze:
		_froze.erase(foe)
		if module != null and module.state >= CardModule.ONE and module.has_method(&"stun"):
			module.call(&"stun", foe)
		elif foe.process_mode == Node.PROCESS_MODE_DISABLED:
			foe.process_mode = Node.PROCESS_MODE_INHERIT


## Overclocked: from `foe` to the nearest other enemy within Tuning.card_hook_chain.
func _next_leg(foe: Node2D) -> void:
	if chain_left <= 0 or not is_instance_valid(foe):
		_go_back()
		return
	chain_left -= 1
	var best: Node2D = null
	var best_d := Tuning.card_hook_chain
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var other := e as Node2D
		if other == null or other == foe or other.is_queued_for_deletion():
			continue
		var d := other.global_position.distance_to(foe.global_position)
		if d < best_d:
			best_d = d
			best = other
	if best == null:
		_go_back()
		return
	if module != null:
		module.set(&"chains", int(module.get(&"chains")) + 1)
	from = foe.global_position + Vector2(0, -6)
	head = from
	dir = (best.global_position - foe.global_position).normalized()
	travelled = 0.0
	phase = "out"
	age = 0.0
	_second = true
	caught = foe


func _end() -> void:
	for f in _froze:
		if is_instance_valid(f) and f.process_mode == Node.PROCESS_MODE_DISABLED:
			f.process_mode = Node.PROCESS_MODE_INHERIT
	_froze = []
	queue_free()


func _exit_tree() -> void:
	for f in _froze:
		if is_instance_valid(f) and f.process_mode == Node.PROCESS_MODE_DISABLED:
			f.process_mode = Node.PROCESS_MODE_INHERIT
	_froze = []


func _draw() -> void:
	var a := from if phase == "out" and _second else _anchor()
	if phase == "zip":
		a = _anchor()
	var b := head
	var px := CardGame.WORLD_PX
	var link := KitArt.tex_of("hook_link", func() -> KitBuf: return KitMods2.hook_link())
	var n := int(a.distance_to(b) / (LINK * px))
	for i in n:
		var p := a.lerp(b, (i + 0.5) / maxf(1.0, float(n)))
		draw_texture_rect(link, Rect2((p / px).round() * px - Vector2(1, 1) * px, Vector2(3, 3) * px), false)
	var d := (b - a).normalized() if b != a else dir
	var q := posmod(roundi(d.angle() / (PI / 2.0)), 4)
	var claw := KitArt.tex_of("hook_claw|%d" % q, func() -> KitBuf: return KitMods2.hook_claw(q))
	var cs := claw.get_size() * px
	draw_texture_rect(claw, Rect2((b / px).round() * px - (cs / 2.0 / px).round() * px, cs), false)
