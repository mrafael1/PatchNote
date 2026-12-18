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
		draw_texture_rect(tex, Rect2(at, Vector2(ART) * PX), false, Color(1, 1, 1, 0.9))
