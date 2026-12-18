class_name CloudDrift
extends Node2D
## M159b DRIFT (mockup v60, owner 2026-12-18): THE CLOUD's hazard. In every room of a CLOUD stage
## but the boss's, Tuning.cloud_banks cloud banks drift slowly across the floor (west to east or
## back, each on its own row and at its own pace, wrapping round at the walls) and break sight both
## ways: an enemy's sight (KernelFoe.in_sight: the snipers' charge, the PORT SCANNER's cone, which
## stops at a bank as at a wall: Sniper.ray_end) does not cross one, and a bank hides what is under
## it (drawn over the enemies and their shots; the player and the player's shots are drawn over the
## banks, so you always read yourself). Moving cover that also hides the enemies.
## Where a bank is follows from the room's salt and the game time since the room was entered: no
## draws, nothing in RunState.rules. The game makes one for a CLOUD stage (CardGame._swap_in) and
## shows it each room (enter).

const PX := 3.0
const ART := Vector2i(110, 50)        ## a bank's sprite, art px
const HALF := Vector2(40.0, 17.0)     ## the part that hides and breaks sight: an ellipse, art px half axes

var game: CardGame
var room_index := -1
var banks: Array[Dictionary] = []     ## {"seed", "y" (world px), "x0", "v" (px/s)}
var _from := 0.0                      ## RunState.game_time the room was shown
## M162 (mockup v61): THUNDERHEAD's bank. While `storm_until` is ahead (the elite renews it each tick)
## bank `storm` is drawn storm grey and hurts the player standing in it, once every Tuning.cloud_storm_tick.
var storm := -1
var storm_until := 0.0
var storm_hits := 0                   ## times the dark bank hurt the player (tests)
var _storm_in := 0.0


func _ready() -> void:
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"cloud_drift")


## Room `r` is shown: its banks (none in the boss's arena).
func enter(r: StageRoom) -> void:
	room_index = r.index
	banks.clear()
	_from = RunState.game_time
	if r.kind == StageRoom.BOSS:
		queue_redraw()
		return
	var fr := StageRoom.floor_rect()
	var n := Tuning.cloud_banks
	for i in n:
		var h := KitArt.hash3(r.salt, i, 977)
		var lane := (float(i) + 0.5) / float(n)
		var y := fr.position.y + fr.size.y * (0.18 + 0.64 * lane) + float(h % 60) - 30.0
		var x0 := fr.position.x + fr.size.x * float((h >> 8) % 100) / 100.0
		var v := Tuning.cloud_drift_speed * (0.75 + float((h >> 16) % 50) / 100.0) * (1.0 if i % 2 == 0 else -1.0)
		banks.append({"seed": r.salt * 7 + i, "y": y, "x0": x0, "v": v})
	queue_redraw()


## M164: NIMBUS brings `n` banks into its arena (the room has none of its own).
func add_banks(salt: int, n: int) -> void:
	var fr := StageRoom.floor_rect()
	for i in n:
		var h := KitArt.hash3(salt, i, 977)
		var y := fr.position.y + fr.size.y * (0.35 + 0.5 * (float(i) + 0.5) / float(maxi(n, 1)))
		var v := Tuning.cloud_drift_speed * (0.75 + float((h >> 16) % 50) / 100.0) * (1.0 if i % 2 == 0 else -1.0)
		banks.append({"seed": salt * 7 + i, "y": y, "x0": fr.position.x + fr.size.x * float((h >> 8) % 100) / 100.0, "v": v})
	queue_redraw()


## Bank `i`'s middle now (world px): it runs off one side wall and comes back in at the other.
func centre(i: int) -> Vector2:
	var b := banks[i]
	var fr := StageRoom.floor_rect()
	var span := fr.size.x + 2.0 * HALF.x * PX
	var x := float(b["x0"]) + float(b["v"]) * (RunState.game_time - _from)
	x = fr.position.x - HALF.x * PX + fposmod(x - (fr.position.x - HALF.x * PX), span)
	return Vector2(x, float(b["y"]))


## True if `at` is inside a bank.
func inside(at: Vector2) -> bool:
	for i in banks.size():
		var d := (at - centre(i)) / (HALF * PX)
		if d.length_squared() <= 1.0:
			return true
	return false


## True if a bank lies across the line from `a` to `b` (or holds either end).
func cuts(a: Vector2, b: Vector2) -> bool:
	return clip(a, b) != b


## Where the line from `a` to `b` first meets a bank (`b` if it meets none; `a` if `a` is inside one).
func clip(a: Vector2, b: Vector2) -> Vector2:
	var best := 1.0
	var rad := HALF * PX
	for i in banks.size():
		var c := centre(i)
		var p := (a - c) / rad
		var d := (b - a) / rad
		var qa := d.dot(d)
		var qb := 2.0 * p.dot(d)
		var qc := p.dot(p) - 1.0
		if qc <= 0.0:
			return a
		var disc := qb * qb - 4.0 * qa * qc
		if qa <= 0.0 or disc < 0.0:
			continue
		var t := (-qb - sqrt(disc)) / (2.0 * qa)
		if t >= 0.0 and t < best:
			best = t
	return b if best >= 1.0 else a + (b - a) * best


## The CLOUD stage's drift, if one is up (null elsewhere).
static func of(tree: SceneTree) -> CloudDrift:
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"cloud_drift") as CloudDrift


## True if a bank breaks sight between `a` and `b` (false outside THE CLOUD).
static func hides(node: Node, a: Vector2, b: Vector2) -> bool:
	var d := of(node.get_tree()) if node != null and node.is_inside_tree() else null
	return d != null and d.cuts(a, b)


## M162: the bank nearest `at` (-1: none).
func nearest(at: Vector2) -> int:
	var best := -1
	for i in banks.size():
		if best < 0 or centre(i).distance_squared_to(at) < centre(best).distance_squared_to(at):
			best = i
	return best


## M162: true while bank `i` is THUNDERHEAD's.
func is_storm(i: int) -> bool:
	return i == storm and RunState.game_time < storm_until


func _physics_process(delta: float) -> void:
	if game == null or storm < 0 or storm >= banks.size() or not is_storm(storm) or not is_instance_valid(game.player):
		_storm_in = 0.0
		return
	var d := (game.player.global_position - centre(storm)) / (HALF * PX)
	if d.length_squared() > 1.0:
		_storm_in = 0.0
		return
	_storm_in += delta
	if _storm_in >= Tuning.cloud_storm_tick:
		_storm_in = 0.0
		var hp := Component.find(game.player, Health) as Health
		if hp != null and hp.take(DamageInfo.make(Tuning.cloud_storm_damage, &"slam", &"enemy", game.player.global_position)):
			storm_hits += 1


func _process(_delta: float) -> void:
	if not banks.is_empty():
		queue_redraw()


func _draw() -> void:
	for i in banks.size():
		var seed_n := int(banks[i]["seed"])
		var tex := KitArt.tex_of("cloud_bank|%d" % seed_n, func() -> KitBuf: return KitCloud.bank(seed_n, ART.x, ART.y))
		var c := centre(i)
		var at := (c / PX).floor() * PX - Vector2(ART) * PX / 2.0
		# Its shadow on the floor under it: a flat oval, three rows, the middle one the widest.
		var sy := (c.y / PX + HALF.y * 1.5)
		for k in 3:
			var hw := HALF.x * (0.55 if k != 1 else 0.7)
			draw_rect(Rect2(Vector2(floorf(c.x / PX - hw), floorf(sy + k)) * PX, Vector2(floorf(hw * 2.0), 1.0) * PX), KitArt.SHADE)
		draw_texture_rect(tex, Rect2(at, Vector2(ART) * PX), false, KitArt.alpha(KitArt.c("storm", 3), 0.95) if is_storm(i) else Color(1, 1, 1, 0.9))
