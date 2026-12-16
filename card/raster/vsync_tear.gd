class_name VsyncTear
extends StageEvent
## M110a V-SYNC TEAR (v21 stages_design.md 3, scene 4): in a stage 4 tear room while its fight
## lasts, a WALL BAR fills on the two side walls of one half of the room for Tuning.raster_vsync_bar
## seconds, then that half slides Tuning.raster_vsync_tiles tiles sideways in raster_vsync_slide_s
## with everything on it: the player, the enemies, every shot and the bits and hearts (bodies move
## with their own collision, so nothing ends in a wall, a block or a prop; pickups stay on free
## floor). No damage. A tear every raster_vsync_every seconds: the top half then the bottom, right,
## left, left, right (each half comes back), a fixed cycle with no draws. It holds still while slow
## motion holds the world. What is drawn: the bars, the seam (cyan over magenta), chevrons the way
## it will go, and while it slides rows of the room's picture torn sideways; under reduce_flashing
## the bars and the seam only.

enum Tear { CALM, BAR, SLIDE }

signal tore(half: int, dir: float)

var state: Tear = Tear.CALM
var step := 0                        ## the next tear of the cycle
var tears := 0                       ## slides started (tests)
var left := 0.0                      ## seconds left in this state
var half := 0                        ## the half that tells or slides (0: top, 1: bottom)
var dir := 1.0                       ## +1: to the east, -1: to the west
var moved := 0.0                     ## world px this slide has covered
var _since_bar := 0.0


func _ready() -> void:
	super()
	add_to_group(&"vsync_tear")
	left = Tuning.raster_vsync_lead


## The half the `n`-th tear slides: top, bottom, top, bottom.
static func half_of(n: int) -> int:
	return posmod(n, 2)


## ...and its way: east, west, west, east (each half comes back where it was).
static func dir_of(n: int) -> float:
	return 1.0 if posmod(n, 4) == 0 or posmod(n, 4) == 3 else -1.0


static func slide_px() -> float:
	return Tuning.raster_vsync_tiles * Tuning.TILE


## 0..1: how far the bars have filled (1 while it slides).
func bar_u() -> float:
	match state:
		Tear.BAR:
			return clampf(1.0 - left / maxf(Tuning.raster_vsync_bar, 0.001), 0.0, 1.0)
		Tear.SLIDE:
			return 1.0
	return 0.0


func sliding() -> bool:
	return state == Tear.SLIDE


func _physics_process(delta: float) -> void:
	if held():
		return
	left -= delta
	_since_bar += delta
	match state:
		Tear.CALM:
			if left <= 0.0:
				state = Tear.BAR
				half = half_of(step)
				dir = dir_of(step)
				step += 1
				left = Tuning.raster_vsync_bar
				_since_bar = 0.0
		Tear.BAR:
			if left <= 0.0:
				state = Tear.SLIDE
				tears += 1
				moved = 0.0
				left = Tuning.raster_vsync_slide_s
				tore.emit(half, dir)
		Tear.SLIDE:
			var want := slide_px()
			var px := minf(want - moved, want / maxf(Tuning.raster_vsync_slide_s, 0.01) * delta)
			if left <= 0.0:
				px = want - moved   # the last tick finishes the two tiles
			if px > 0.0:
				moved += px
				slide(Vector2(dir * px, 0.0))
			if left <= 0.0 or moved >= want:
				state = Tear.CALM
				left = maxf(0.1, Tuning.raster_vsync_every - _since_bar)


## Moves everything on the half by `by` (world px): bodies with their own collision, shots as they
## are, pickups only onto free floor.
func slide(by: Vector2) -> void:
	var area := half_rect(half)
	var tree := get_tree()
	var bodies: Array[Node] = tree.get_nodes_in_group(&"enemy")
	var p := tree.get_first_node_in_group(&"player")
	if p != null:
		bodies.append(p)
	for b in bodies:
		var n := b as Node2D
		if n == null or n.is_queued_for_deletion() or not area.has_point(n.global_position):
			continue
		if n is CharacterBody2D:
			(n as CharacterBody2D).move_and_collide(by)
			if n == p:
				# M145.2: an open door's gap stops enemies only: the player stays on the floor. Along
				# the slide only, so a player walking out through a top or bottom door is not pulled back.
				n.global_position.x = _on_floor(n.global_position, 14.0).x
		else:
			n.global_position = _on_floor(n.global_position + by, 14.0)
	for group: StringName in [&"enemy_projectile", &"player_projectile"]:
		for s in tree.get_nodes_in_group(group):
			var n := s as Node2D
			if n != null and not n.is_queued_for_deletion() and area.has_point(n.global_position):
				n.global_position += by
	var walls: Array[Rect2] = []
	if game != null and game.stage != null:
		walls = game.room().wall_rects()
	for b in tree.get_nodes_in_group(&"pickup"):
		var n := b as Node2D
		if n == null or n.is_queued_for_deletion() or not area.has_point(n.global_position):
			continue
		var q := _on_floor(n.global_position + by, 14.0)
		var free := true
		for w in walls:
			if w.grow(8.0).has_point(q):
				free = false
				break
		if free:
			n.global_position = q


static func _on_floor(q: Vector2, pad: float) -> Vector2:
	var inside := StageRoom.floor_rect().grow(-pad)
	return Vector2(clampf(q.x, inside.position.x, inside.end.x), clampf(q.y, inside.position.y, inside.end.y))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if state == Tear.CALM:
		return
	var calm := SaveGame.reduce_flashing()
	var area := half_rect(half)
	var u := bar_u()
	draw_wall_bar(bar_rect("w", area.position.y, area.end.y), u)
	draw_wall_bar(bar_rect("e", area.position.y, area.end.y), u)
	var fr := StageRoom.floor_rect()
	var y := seam_y()
	draw_rect(Rect2(fr.position.x, y - PX, fr.size.x, PX), KitArt.c("cyan", 3))
	draw_rect(Rect2(fr.position.x, y, fr.size.x, PX), KitArt.c("magenta", 2))
	if calm:
		return
	var k := int(RunState.real_time() * 8.0)
	# Rows of the room's picture torn sideways while it slides.
	var tex: Texture2D = game.room_view.art() if game != null and game.room_view != null else null
	if state == Tear.SLIDE and tex != null:
		var band := 4.0
		var rows := int(area.size.y / PX / band)
		for j in rows:
			if (j + k) % 3 != 0:
				continue
			var off := dir * float(2 + KitArt.hash3(j, k, 57) % 7)
			var src := Rect2(fr.position.x / PX, area.position.y / PX + j * band, fr.size.x / PX - absf(off), 2.0)
			if dir < 0.0:
				src.position.x += absf(off)
			var dst := Rect2(Vector2(fr.position.x + (off * PX if dir > 0.0 else 0.0), src.position.y * PX), src.size * PX)
			draw_texture_rect_region(tex, dst, src)
			var edge_x := fr.position.x if dir > 0.0 else fr.end.x - absf(off) * PX
			draw_rect(Rect2(edge_x, dst.position.y, absf(off) * PX, dst.size.y), KitArt.c("cyan", 2) if j % 2 == 0 else KitArt.c("magenta", 2))
	# Chevrons the way the half goes.
	var cyan := KitArt.alpha(KitArt.c("cyan", 3), 0.55 if state == Tear.BAR else 1.0)
	var cy := area.get_center().y
	for i in 4:
		var cx := fr.position.x + fr.size.x * (0.2 + 0.2 * i) + dir * float(k % 4) * 3.0 * PX
		for n in 3:
			var dx := (4 - absi(n - 1) * 4 if dir > 0.0 else absi(n - 1) * 4) * PX
			draw_rect(Rect2(cx + dx, cy + (n - 1) * 4.0 * PX, 4.0 * PX, 4.0 * PX), cyan)
