class_name SandboxDrops
extends Node2D
## M159a GREYBOX (mockup v60, owner 2026-12-18): SANDBOX's hazard. In a SANDBOX fight room (a
## normal room, its fight on) a new box drops in every Tuning.sandbox_drop_every seconds, up to
## sandbox_drop_max a room: its spot is marked sandbox_drop_tell seconds ahead (a dotted gold
## outline), the box falls the last sandbox_drop_fall of it and lands there as new cover, crushing
## what stands in it (the player: sandbox_crush_damage and pushed out; an enemy: crushed). The boxes
## stay solid for the stage (walls for bodies, shots and sight: a sniper's line breaks on them), so
## a room met again has them. The spot: a 2 x 2 tile square of free floor off the lanes between the
## doors, a tile clear of every wall, block, prop and box, sandbox_drop_near..sandbox_drop_far from
## the player, drawn on RunState.gameplay_rng (one draw a box; only in a SANDBOX stage).
## The game makes one for a SANDBOX stage (CardGame._swap_in), shows it each room (enter) and stops
## it with the fight (stop). Not in the elite's or the boss's room.

const PX := 3.0
const SIZE := Vector2i(2, 2)   ## a box, in tiles

var game: CardGame
## Room index -> its landed boxes (Rect2i in tiles).
var boxes := {}
var active := false
var room_index := -1
var drops := 0                 ## boxes landed (tests)
var crushed := 0               ## bodies crushed (tests)
var left := 0.0                ## seconds to the next mark (no mark) or to the landing (a mark)
var spot := Rect2i()           ## the marked spot (tiles); size zero: none
var _bodies: Array[StaticBody2D] = []
var _dust := {}                ## Rect2i -> msec it landed (the landing's dust ring)
var _fall: Node2D


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"sandbox_drops")
	_fall = Node2D.new()
	_fall.name = "Fall"
	_fall.z_index = 9
	_fall.z_as_relative = false
	_fall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fall.draw.connect(_draw_fall)
	add_child(_fall)


## Room `r` is shown: its boxes stand; its fight (a normal room not cleared) runs the drops.
func enter(r: StageRoom) -> void:
	for b in _bodies:
		b.queue_free()
	_bodies.clear()
	_dust.clear()
	room_index = r.index
	for q: Rect2i in boxes.get(r.index, []):
		_add_body(q)
	spot = Rect2i()
	active = not r.cleared and r.kind == StageRoom.NORMAL
	left = Tuning.sandbox_drop_lead
	queue_redraw()


## The fight is over (or the room is left): no more marks; a marked spot is dropped.
func stop() -> void:
	active = false
	spot = Rect2i()
	queue_redraw()


## M163: a GIZMO's drag ends: the box `from` (size zero: none, it brings a new one) lands on `to`.
func relocate(from: Rect2i, to: Rect2i) -> void:
	var list: Array = boxes.get(room_index, [])
	var i := list.find(from)
	if i >= 0:
		list.remove_at(i)
		boxes[room_index] = list
		if i < _bodies.size():
			_bodies[i].queue_free()
			_bodies.remove_at(i)
		_dust.erase(from)
	land(to)


## M164: DEFAULT CUBE shoves a copy: the box `q` leaves the floor (it slides; `relocate` lands it).
func take(q: Rect2i) -> void:
	var list: Array = boxes.get(room_index, [])
	var i := list.find(q)
	if i < 0:
		return
	list.remove_at(i)
	boxes[room_index] = list
	if i < _bodies.size():
		_bodies[i].queue_free()
		_bodies.remove_at(i)
	_dust.erase(q)
	queue_redraw()


## M164: true when a box could stand on `q` (on the floor, clear of walls, props and the other
## boxes; `skip`: the box that is moving). Lanes do not count: a slide crosses them.
func can_stand(q: Rect2i, skip := Rect2i()) -> bool:
	if q.position.x < 1 or q.position.y < 2 or q.end.x > StageRoom.cols - 1 or q.end.y > StageRoom.rows - 1:
		return false
	var r := game.room()
	for w in r.wall_rects():
		if _tiles_of(w).intersects(q):
			return false
	for i in r.props.size():
		if not i in r.broken and _tiles_of(r.prop_rect(i)).intersects(q):
			return false
	for b: Rect2i in room_boxes():
		if b != skip and b.intersects(q):
			return false
	return true


## M163: the free spot nearest `at` (size zero: none); a GIZMO's target. No draw.
func spot_near(at: Vector2) -> Rect2i:
	var best := Rect2i()
	var bd := 1e9
	for q in spots():
		var d := world_rect(q).get_center().distance_to(at)
		if d < bd:
			bd = d
			best = q
	return best


func room_boxes() -> Array:
	return boxes.get(room_index, [])


## A box's rect in world px.
static func world_rect(q: Rect2i) -> Rect2:
	return Rect2(Vector2(q.position) * Tuning.TILE, Vector2(q.size) * Tuning.TILE)


func _physics_process(delta: float) -> void:
	if not active or game == null or game.stage == null or _held():
		return
	left -= delta
	if spot.size == Vector2i.ZERO:
		if left <= 0.0:
			if room_boxes().size() >= Tuning.sandbox_drop_max:
				active = false
				return
			spot = pick()
			left = Tuning.sandbox_drop_tell if spot.size != Vector2i.ZERO else Tuning.sandbox_drop_every
	elif left <= 0.0:
		land(spot)
		spot = Rect2i()
		left = maxf(0.1, Tuning.sandbox_drop_every - Tuning.sandbox_drop_tell)


func _held() -> bool:
	if game.card == null:
		return false
	var slow := game.card.module("slow_motion")
	return slow != null and not (slow.call(&"frozen") as Array).is_empty()


## The free 2 x 2 squares of the shown room, in tiles, row by row.
func spots() -> Array[Rect2i]:
	var r := game.room()
	var out: Array[Rect2i] = []
	var walls: Array[Rect2i] = []
	for w in r.wall_rects():
		walls.append(_tiles_of(w))
	for i in r.props.size():
		if not i in r.broken:
			walls.append(_tiles_of(r.prop_rect(i)))
	for q: Rect2i in room_boxes():
		walls.append(q)
	walls.append(map_keep())   # behind the minimap a box would land unseen
	var lc := StageGen.lane_cols()
	var lr := StageGen.lane_rows()
	for y in range(2, StageRoom.rows - 1 - SIZE.y):
		for x in range(1, StageRoom.cols - SIZE.x):
			var q := Rect2i(Vector2i(x, y), SIZE)
			if x + SIZE.x > lc.x and x < lc.y:
				continue
			if y + SIZE.y > lr.x and y < lr.y:
				continue
			var free := true
			for w in walls:
				if w.grow(1).intersects(q):
					free = false
					break
			if free:
				out.append(q)
	return out


## The floor under the minimap and its name tag (tiles): no box lands there (one more tile is
## kept round it, as round a wall).
static func map_keep() -> Rect2i:
	return Rect2i(StageRoom.cols - 8, 0, 8, 5)


## The tiles a world rect touches.
static func _tiles_of(w: Rect2) -> Rect2i:
	var a := Vector2i((w.position / Tuning.TILE).floor())
	var b := Vector2i((w.end / Tuning.TILE).ceil())
	return Rect2i(a, b - a)


## The next box's spot: a free square sandbox_drop_near..far from the player (the nearest ones
## further out if none), one draw on gameplay_rng. Size zero: no room for one.
func pick() -> Rect2i:
	var all := spots()
	if all.is_empty():
		return Rect2i()
	var at := game.player.global_position if is_instance_valid(game.player) else StageRoom.floor_rect().get_center()
	var near: Array[Rect2i] = []
	for q in all:
		var d := world_rect(q).get_center().distance_to(at)
		if d >= Tuning.sandbox_drop_near and d <= Tuning.sandbox_drop_far:
			near.append(q)
	if near.is_empty():
		var best := 1e9
		for q in all:
			var d := absf(world_rect(q).get_center().distance_to(at) - Tuning.sandbox_drop_far)
			if d < best:
				best = d
				near = [q]
	return near[RunState.gameplay_rng.randi_range(0, near.size() - 1)]


## A box lands on `q`: it stands from now on (for the stage); what is in it is crushed.
func land(q: Rect2i) -> void:
	var list: Array = boxes.get(room_index, [])
	list.append(q)
	boxes[room_index] = list
	drops += 1
	var area := world_rect(q)
	var hit := area.grow(6.0)
	var p := game.player
	if is_instance_valid(p) and hit.has_point(p.global_position):
		var hp := Component.find(p, Health) as Health
		if hp != null and hp.take(DamageInfo.make(Tuning.sandbox_crush_damage, &"slam", &"enemy", area.get_center())):
			crushed += 1
		p.global_position = _out_of(area, p.global_position, 22.0)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion() or not hit.has_point(n.global_position):
			continue
		var eh := Component.find(n, Health) as Health
		if eh != null and eh.take(DamageInfo.make(Tuning.sandbox_crush_foe, &"slam", &"player", area.get_center())):
			crushed += 1
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			n.global_position = _out_of(area, n.global_position, 22.0)
	for b in get_tree().get_nodes_in_group(&"pickup"):
		var n := b as Node2D
		if n != null and not n.is_queued_for_deletion() and hit.has_point(n.global_position):
			n.global_position = _out_of(area, n.global_position, 18.0)
	_add_body(q)
	_dust[q] = Time.get_ticks_msec()
	if game.sound != null:
		game.sound.play(&"prop_break")
	queue_redraw()


## The nearest point `pad` outside `area` from `at` (on the floor).
static func _out_of(area: Rect2, at: Vector2, pad: float) -> Vector2:
	var opts: Array[Vector2] = [Vector2(area.position.x - pad, at.y), Vector2(area.end.x + pad, at.y),
		Vector2(at.x, area.position.y - pad), Vector2(at.x, area.end.y + pad)]
	var inside := StageRoom.floor_rect().grow(-14.0)
	var best := at
	var bd := 1e9
	for o in opts:
		if not inside.has_point(o):
			continue
		var d := o.distance_to(at)
		if d < bd:
			bd = d
			best = o
	return best


func _add_body(q: Rect2i) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = Tuning.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var area := world_rect(q)
	rect.size = area.size
	shape.shape = rect
	body.position = area.get_center()
	body.add_child(shape)
	add_child(body)
	_bodies.append(body)


func _process(_delta: float) -> void:
	queue_redraw()
	_fall.queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	for q: Rect2i in room_boxes():
		var tex := KitArt.tex_of("sandbox_box|%d|%d" % [q.size.x, q.size.y], func() -> KitBuf: return KitSandbox.drop_box(q.size.x, q.size.y))
		var at := Vector2(q.position) * Tuning.TILE
		for i in 5:
			draw_rect(Rect2(at + Vector2(q.size.x * Tuning.TILE + i * PX, (i + 1) * PX), Vector2(PX, q.size.y * Tuning.TILE - (i + 1) * PX)), KitArt.SHADE)
			draw_rect(Rect2(at + Vector2((i + 1) * PX, q.size.y * Tuning.TILE + i * PX), Vector2(q.size.x * Tuning.TILE + (3 - i) * PX, PX)), KitArt.SHADE)
		draw_texture_rect(tex, Rect2(at, tex.get_size() * PX), false)
		if _dust.has(q):
			var u := float(now - int(_dust[q])) / 320.0
			if u < 1.0 and not calm:
				var c := world_rect(q).grow(u * 18.0)
				draw_rect(c, KitArt.alpha(KitArt.c("grey", 4), 0.6 * (1.0 - u)), false, PX)
	for g in get_tree().get_nodes_in_group(&"sandbox_gizmo"):   # M163: where a GIZMO's box will land
		var t: Rect2i = g.get(&"target")
		if t.size != Vector2i.ZERO and not g.is_queued_for_deletion():
			var gb := not calm and float(g.get(&"drag_left")) < 0.35 and int(now / 80.0) % 2 == 0
			var gt := KitArt.tex_of("sandbox_mark|%d|%d|%d" % [t.size.x, t.size.y, int(gb)], func() -> KitBuf: return KitSandbox.mark(t.size.x * 16, t.size.y * 16, gb))
			draw_texture_rect(gt, Rect2(Vector2(t.position) * Tuning.TILE, gt.get_size() * PX), false)
	if spot.size != Vector2i.ZERO:
		var blink := not calm and left < 0.35 and int(now / 80.0) % 2 == 0
		var key := "sandbox_mark|%d|%d|%d" % [spot.size.x, spot.size.y, int(blink)]
		var mt := KitArt.tex_of(key, func() -> KitBuf: return KitSandbox.mark(spot.size.x * 16, spot.size.y * 16, blink))
		draw_texture_rect(mt, Rect2(Vector2(spot.position) * Tuning.TILE, mt.get_size() * PX), false)


## The box on its way down, over everything (the last sandbox_drop_fall of the tell).
func _draw_fall() -> void:
	if spot.size == Vector2i.ZERO or left > Tuning.sandbox_drop_fall:
		return
	var u := clampf(1.0 - left / maxf(Tuning.sandbox_drop_fall, 0.01), 0.0, 1.0)
	var tex := KitArt.tex_of("sandbox_box|%d|%d" % [spot.size.x, spot.size.y], func() -> KitBuf: return KitSandbox.drop_box(spot.size.x, spot.size.y))
	var at := Vector2(spot.position) * Tuning.TILE - Vector2(0, (1.0 - u * u) * 4.0 * Tuning.TILE)
	_fall.draw_texture_rect(tex, Rect2(at, tex.get_size() * PX), false)
