class_name GravityBug
extends Node2D
## M81a GRAVITY BUG (v15 stages_design.md 4.2; owner: gravity is a map event or the boss, never a
## module): in a stage 3 gravity room while its fight lasts (and ROOT's phase 3, M81b), a WALL BAR
## fills along one wall for Tuning.kernel_grav_bar seconds while dead pixels stream toward it, then
## gravity points at that wall for Tuning.kernel_grav_pull_s: the player drifts (Mover.drift,
## Tuning.kernel_grav_player of its own speed, so walking against it keeps 60%), walkers drift
## fast, bits slide and enemy bullets curve; floaters (the well, the jammer, the pointer) and the
## boss's own parts are not pulled. A calm follows; the next bar starts Tuning.kernel_grav_every
## after the last. The wall goes N, E, S, W in a fixed order, at most `max_flips` flips (-1: no
## cap). Each flip starts the engine's grace (Tuning.kernel_grav_grace). Fixed timings: no draws.
## M120 (owner balance pass 2026-12-13: "gravity effects apply to the player only"): walkers and
## enemy bullets are no longer pulled (Tuning.kernel_grav_walker and kernel_grav_bullet are 0: off).
## It never writes RunState.rules (the old campaign's platformer gravity stays off): the push is
## Mover.drift, so the player's own time (RunState.player_rate) scales it like any of its moves.
## It holds still while slow motion holds the world (its frozen list).

enum Grav { CALM, BAR, PULL, DONE }
const DIRS: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const NAMES: Array[String] = ["n", "e", "s", "w"]
const PX := 3.0

signal flipped(dir: Vector2)

var game: CardGame
var max_flips := 3
var state: Grav = Grav.CALM
var flips := 0                       ## pulls started (tests)
var step := 0                        ## the next wall in N, E, S, W order
var left := 0.0                      ## seconds left in this state
var dir := Vector2.ZERO              ## the wall it points at (ZERO while calm)
var pulled := 0                      ## physics ticks the player was pushed (tests)
var _since_bar := 0.0


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"gravity_bug")
	if max_flips == 3:
		max_flips = Tuning.kernel_grav_flips
	left = Tuning.kernel_grav_lead


## The wall the bar fills or gravity points at ("" while calm).
func wall() -> String:
	return NAMES[DIRS.find(dir)] if dir != Vector2.ZERO else ""


## 0..1: how far the bar has filled (1 while gravity pulls).
func bar_u() -> float:
	match state:
		Grav.BAR:
			return clampf(1.0 - left / maxf(Tuning.kernel_grav_bar, 0.001), 0.0, 1.0)
		Grav.PULL:
			return 1.0
	return 0.0


func pulling() -> bool:
	return state == Grav.PULL


func _held() -> bool:
	if game == null or game.card == null:
		return false
	var slow := game.card.module("slow_motion")
	return slow != null and not (slow.call(&"frozen") as Array).is_empty()


func _physics_process(delta: float) -> void:
	if state == Grav.DONE or _held():
		return
	left -= delta
	_since_bar += delta
	match state:
		Grav.CALM:
			if left <= 0.0:
				if max_flips >= 0 and flips >= max_flips:
					state = Grav.DONE
					dir = Vector2.ZERO
				else:
					state = Grav.BAR
					dir = DIRS[step % DIRS.size()]
					step += 1
					left = Tuning.kernel_grav_bar
					_since_bar = 0.0
		Grav.BAR:
			if left <= 0.0:
				state = Grav.PULL
				flips += 1
				left = Tuning.kernel_grav_pull_s
				RunState.start_grace(Tuning.kernel_grav_grace)
				flipped.emit(dir)
		Grav.PULL:
			_push(delta)
			if left <= 0.0:
				state = Grav.CALM
				left = maxf(0.1, Tuning.kernel_grav_every - _since_bar)
				dir = Vector2.ZERO


## Not pulled: floaters (KernelFoe.floats), the pointer (it hovers), bodies with no Mover.
static func floats(e: Node) -> bool:
	return e.get(&"floats") == true or e.get(&"heap_kind") == "pointer" or e.get(&"card_boss") == true or e.get(&"no_gravity") == true


func _push(delta: float) -> void:
	var tree := get_tree()
	var p := tree.get_first_node_in_group(&"player") as Node2D
	if p != null:
		var pm := Component.find(p, Mover) as Mover
		if pm != null:
			pm.drift += dir * pm.speed * Tuning.kernel_grav_player
			pulled += 1
	for e in tree.get_nodes_in_group(&"enemy"):
		if Tuning.kernel_grav_walker == 0.0:
			break   # M120: off
		if e.is_queued_for_deletion() or floats(e):
			continue
		var em := Component.find(e, Mover) as Mover
		if em != null:
			em.drift += dir * Tuning.kernel_grav_walker
	for s in tree.get_nodes_in_group(&"enemy_projectile"):
		if Tuning.kernel_grav_bullet == 0.0:
			break   # M120: off
		if not s.is_queued_for_deletion() and s.get(&"velocity") is Vector2:
			s.set(&"velocity", (s.get(&"velocity") as Vector2) + dir * Tuning.kernel_grav_bullet * delta)
	var inside := StageRoom.floor_rect().grow(-14.0)
	for b in tree.get_nodes_in_group(&"pickup"):
		var n := b as Node2D
		if n == null or n.is_queued_for_deletion():
			continue
		var q := n.global_position + dir * Tuning.kernel_grav_bits * delta
		n.global_position = Vector2(clampf(q.x, inside.position.x, inside.end.x), clampf(q.y, inside.position.y, inside.end.y))


func _process(_delta: float) -> void:
	queue_redraw()


## The WALL BAR along the wall (red, filling from one end while the bar tells; full while it
## pulls), the dead pixels streaming toward it (bone and floor tones near that wall only).
func _draw() -> void:
	if dir == Vector2.ZERO:
		return
	var fr := StageRoom.floor_rect()
	var u := bar_u()
	var red := KitArt.c("red", 3)
	var dark := KitArt.c("red", 0)
	var th := 4.0 * PX
	var bar: Rect2
	match wall():
		"n":
			bar = Rect2(fr.position.x, fr.position.y, fr.size.x, th)
		"s":
			bar = Rect2(fr.position.x, fr.end.y - th, fr.size.x, th)
		"w":
			bar = Rect2(fr.position.x, fr.position.y, th, fr.size.y)
		_:
			bar = Rect2(fr.end.x - th, fr.position.y, th, fr.size.y)
	draw_rect(bar.grow(PX), KitArt.ink())
	draw_rect(bar, dark)
	var along := bar.size.x > bar.size.y
	var lit := Rect2(bar.position, Vector2(bar.size.x * u, bar.size.y) if along else Vector2(bar.size.x, bar.size.y * u))
	draw_rect(lit, red)
	# Segments: a 1 px ink notch every 8 art px, as the kit's WALL BAR.
	var span := bar.size.x if along else bar.size.y
	for i in range(0, int(span / (8.0 * PX))):
		var o := i * 8.0 * PX
		var notch := Rect2(bar.position + (Vector2(o, 0) if along else Vector2(0, o)), Vector2(PX, bar.size.y) if along else Vector2(bar.size.x, PX))
		draw_rect(notch, KitArt.ink())
	if state != Grav.BAR and state != Grav.PULL:
		return
	# Dead pixels streaming toward the wall (only near it: a band 4 tiles deep).
	var t := RunState.real_time() if not SaveGame.reduce_flashing() else 0.0
	var k := KitArt.ramp("kernel")
	var cols: Array[Color] = [KitArt.c("bone", 3), k[4], KitArt.c("bone", 2)]
	var deep := 4.0 * Tuning.TILE
	for i in 26:
		var a := float(KitArt.hash3(i, 7, 91) % 1000) / 1000.0
		var off := fposmod(float(KitArt.hash3(i, 3, 92) % 1000) / 1000.0 + t * 0.9, 1.0)
		var depth := deep * (1.0 - off)
		var p: Vector2
		match wall():
			"n":
				p = Vector2(fr.position.x + a * fr.size.x, fr.position.y + th + depth)
			"s":
				p = Vector2(fr.position.x + a * fr.size.x, fr.end.y - th - depth)
			"w":
				p = Vector2(fr.position.x + th + depth, fr.position.y + a * fr.size.y)
			_:
				p = Vector2(fr.end.x - th - depth, fr.position.y + a * fr.size.y)
		var sz := Vector2(PX, 3.0 * PX) if absf(dir.y) > 0.5 else Vector2(3.0 * PX, PX)
		draw_rect(Rect2(p.round(), sz), KitArt.alpha(cols[i % cols.size()], 0.55))
