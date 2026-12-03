class_name GunFx
extends Node2D
## M77: what the new guns leave in the room (world px, under the shots): the Firewall's burning
## floor tiles and the Overflow railgun's beam. A tile burns Tuning.card_fire_tile_s of game time
## and hurts each enemy standing on it every Tuning.card_fire_tick_s; with the Firewall's rank-6
## mechanic its first Tuning.card_fire_wall_s it is a wall of fire that stops enemy shots. The
## beam is a line from the muzzle to the wall that fades in BEAM seconds. Game time: it stops
## with the world (it lives in it). Cleared with the room. No stream; the flames flicker on the
## kit's 8 fps clock (still under reduce_flashing).

const BEAM := 0.16
const GROUP := &"card_gun_fx"

var game: CardGame
var tiles: Array[Dictionary] = []    ## {cell (Vector2i), left (s), wall (s left), tick (s to the next burn)}
var beams: Array[Dictionary] = []    ## {a, b (world px), left (s), full}
var burns := 0                       ## damage ticks dealt (tests)
var blocked := 0                     ## enemy shots a wall stopped (tests)
var _last_fire := -100.0
var _clock := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func clear() -> void:
	tiles.clear()
	beams.clear()
	queue_redraw()


## A flame ended at `at` (world px): its tile catches (or burns on longer), at most one new tile
## every Tuning.card_fire_every_s. With the gun's rank-6 mechanic the tile is a wall a while.
func add_fire(at: Vector2) -> bool:
	if game == null or not is_instance_valid(game.player):
		return false
	var inside := StageRoom.floor_rect().grow(-8.0)
	if not inside.has_point(at):
		at = CardGame._clamp(at, inside)
	var cell := Vector2i(floori(at.x / Tuning.TILE), floori(at.y / Tuning.TILE))
	var w := game.loadout().current()
	var wall := Tuning.card_fire_wall_s if w != null and CardRankSix.mech(w, "firewall") else 0.0
	for t in tiles:
		if t["cell"] == cell:
			t["left"] = Tuning.card_fire_tile_s
			t["wall"] = maxf(float(t["wall"]), wall)
			return true
	if _clock - _last_fire < Tuning.card_fire_every_s:
		return false
	_last_fire = _clock
	tiles.append({"cell": cell, "left": Tuning.card_fire_tile_s, "wall": wall, "tick": 0.0})
	queue_redraw()
	return true


## The railgun fired from `from` toward `dir`: its beam to the first wall.
func beam(from: Vector2, dir: Vector2, full: bool) -> void:
	if dir == Vector2.ZERO or not is_inside_tree():
		return
	var to := from + dir * 2400.0
	var q := PhysicsRayQueryParameters2D.create(from, to, Tuning.LAYER_WORLD)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to = hit.position
	beams.append({"a": from, "b": to, "left": BEAM, "full": full})
	queue_redraw()


## A tile's rect (world px).
static func tile_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * Tuning.TILE, Vector2(Tuning.TILE, Tuning.TILE))


func _physics_process(delta: float) -> void:
	_clock += delta
	if tiles.is_empty() and beams.is_empty():
		return
	for b in beams:
		b["left"] = float(b["left"]) - delta
	beams = beams.filter(func(b: Dictionary) -> bool: return float(b["left"]) > 0.0)
	var walls: Array[Rect2] = []
	for t in tiles:
		t["left"] = float(t["left"]) - delta
		t["wall"] = maxf(0.0, float(t["wall"]) - delta)
		t["tick"] = float(t["tick"]) - delta
		var r := tile_rect(t["cell"])
		if float(t["wall"]) > 0.0:
			walls.append(r.grow(4.0))
		if float(t["tick"]) <= 0.0:
			t["tick"] = Tuning.card_fire_tick_s
			for e in get_tree().get_nodes_in_group(&"enemy"):
				var n := e as Node2D
				if n == null or n.is_queued_for_deletion() or not r.grow(6.0).has_point(n.global_position):
					continue
				var h := Component.find(n, Health) as Health
				if h != null and not h.dead:
					h.take(DamageInfo.make(Tuning.card_fire_damage, &"projectile", &"player", n.global_position, &"weapon:firewall"))
					burns += 1
	tiles = tiles.filter(func(t: Dictionary) -> bool: return float(t["left"]) > 0.0)
	if not walls.is_empty():
		for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
			var n := s as Node2D
			if n == null or n.is_queued_for_deletion() or bool(n.get(&"_dead")):
				continue
			for r in walls:
				if r.has_point(n.global_position):
					n.call(&"despawn")
					blocked += 1
					break
	queue_redraw()


func _draw() -> void:
	var k := KitActor.tick()
	for t in tiles:
		var r := tile_rect(t["cell"])
		var wall := float(t["wall"]) > 0.0
		var fade := clampf(float(t["left"]) / 0.5, 0.0, 1.0)
		var f := (k + int(t["cell"].x) * 3 + int(t["cell"].y)) % 3
		var key := "firetile|%d|%d" % [f, int(wall)]
		var tex := KitArt.tex_of(key, func() -> KitBuf: return KitGuns.fire_tile(f, wall))
		var sz := tex.get_size() * CardGame.WORLD_PX
		draw_texture_rect(tex, Rect2(Vector2(r.position.x + (r.size.x - sz.x) / 2.0, r.end.y - sz.y), sz), false, Color(1, 1, 1, fade))
	for b in beams:
		var a: Vector2 = b["a"]
		var e: Vector2 = b["b"]
		var u := clampf(float(b["left"]) / BEAM, 0.0, 1.0)
		var core := KitArt.alpha(Color.WHITE, u)
		var glow := KitArt.alpha(KitArt.c("cyan", 3), u * 0.8)
		var hot := KitArt.alpha(KitArt.c("magenta", 3), u * 0.7)
		var wide := 6.0 * CardGame.WORLD_PX * (1.4 if bool(b["full"]) else 1.0)
		draw_line(a, e, hot if bool(b["full"]) else glow, wide)
		draw_line(a, e, glow, wide * 0.6)
		draw_line(a, e, core, 2.0 * CardGame.WORLD_PX)
