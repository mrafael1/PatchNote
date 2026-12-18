extends VariantBoss
## M164 DEFAULT CUBE (mockup v61): SANDBOX's boss, the cube every new scene starts with, selected
## (the orange outline). COPY: it duplicates: the free spot nearest the player is marked (the
## stage's dotted outline), then a copy of it drops there as a box (it crushes; at most
## Tuning.sandbox_cube_copies stand: the oldest moves instead). SHOVE: the copy nearest the player
## slides along one axis towards the player until something stops it (its lane is shown first; a
## body in its way takes a heart). ROWS: a row of heavy shots at the player with one gap. Phase 2:
## it deselects (a yellow outline): every sandbox_cube_auto seconds a copy slides by itself.

const COPY := &"copy"
const SHOVE := &"shove"
const ROWS := &"rows"

var target := Rect2i()                 ## COPY's marked spot (SandboxDrops draws it: group sandbox_gizmo)
var drag_left := 0.0
var slides: Array[Dictionary] = []     ## {q, dest, tell, pos (world px, its corner), moving, hit}
var copies := 0                        ## copies dropped (tests)
var slid := 0                          ## slides that ended (tests)
var slide_hits := 0
var _rows := 0
var _auto := 0.0


func _init() -> void:
	card_look = "cube"
	kit_ground = 114.0
	kit_hit = Rect2(-84, -90, 168, 186)
	touch = Vector2(78, 78)
	drift = 45.0


func sound_of(what: StringName) -> String:
	return "bugs" if what == COPY else "charge" if what == SHOVE else "ring"


func _hp() -> float:
	return Tuning.sandbox_cube_hp


func _ready() -> void:
	super()
	add_to_group(&"sandbox_gizmo")
	_auto = Tuning.sandbox_cube_auto


func drops() -> SandboxDrops:
	var g := KernelFoe.game_of()
	return g.greybox if g != null and is_instance_valid(g.greybox) else null


func _cycle() -> Array[StringName]:
	var one: Array[StringName] = [COPY, ROWS, COPY, SHOVE]
	var two: Array[StringName] = [COPY, ROWS, SHOVE, ROWS]
	return one if phase == 1 else two


func _phase2() -> void:
	look("cube2")


func _can(what: StringName) -> bool:
	var d := drops()
	match what:
		COPY:
			return d != null and d.room_index >= 0 and d.spot_near(global_position).size != Vector2i.ZERO
		SHOVE:
			return d != null and not _pick_slide().is_empty()
	return true


func _tell_s(what: StringName) -> float:
	return 0.25 if what == SHOVE else super(what)   # the slide has its own tell (its lane)


## The slide of the copy nearest the player ({} when none can move): along the axis where the
## player is furthest, tile by tile until a wall, a box or the floor's edge stops it.
func _pick_slide() -> Dictionary:
	var d := drops()
	var p := player_body()
	if d == null or p == null:
		return {}
	var boxes: Array = d.room_boxes().duplicate()
	boxes.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return SandboxDrops.world_rect(a).get_center().distance_squared_to(p.global_position) < SandboxDrops.world_rect(b).get_center().distance_squared_to(p.global_position))
	for q: Rect2i in boxes:
		var busy := false
		for s in slides:
			if s["q"] == q:
				busy = true
		if busy:
			continue
		var to := p.global_position - SandboxDrops.world_rect(q).get_center()
		var axes: Array[Vector2i] = [Vector2i(int(signf(to.x)), 0), Vector2i(0, int(signf(to.y)))]
		if absf(to.y) > absf(to.x):
			axes.reverse()
		for ax in axes:
			if ax == Vector2i.ZERO:
				continue
			var dest := q
			while d.can_stand(Rect2i(dest.position + ax, dest.size), q):
				dest = Rect2i(dest.position + ax, dest.size)
			if dest != q:
				return {"q": q, "dest": dest, "tell": KernelFoe.ktell(Tuning.sandbox_cube_slide_tell), "pos": Vector2(q.position) * Tuning.TILE, "moving": false, "hit": false}
	return {}


func _begin(what: StringName, _to_player: Vector2) -> void:
	if what == COPY:
		var p := player_body()
		target = drops().spot_near(p.global_position if p != null else global_position)
		drag_left = _tell_time


func _fire(what: StringName) -> void:
	match what:
		COPY:
			var d := drops()
			if d != null and target.size != Vector2i.ZERO:
				var from := Rect2i()
				if d.room_boxes().size() >= Tuning.sandbox_cube_copies:
					from = d.room_boxes()[0]
					for s in slides:
						if s["q"] == from:
							from = Rect2i()
				if from.size != Vector2i.ZERO or d.room_boxes().size() < Tuning.sandbox_cube_copies:
					d.relocate(from, target)
					copies += 1
			target = Rect2i()
		SHOVE:
			var s := _pick_slide()
			if not s.is_empty():
				slides.append(s)
		ROWS:
			_rows += 1
			var p := player_body()
			if p != null:
				var aim := (p.global_position - global_position).normalized()
				var n := Tuning.sandbox_cube_row
				var gap := 1 + _rows % (n - 2)
				for i in n:
					if i != gap:
						CardFoes.shoot(global_position + aim.orthogonal() * (i - (n - 1) * 0.5) * Tuning.sandbox_cube_row_gap, aim, Tuning.sandbox_cube_row_speed, 50.0, true)


func _tick(delta: float, _player: Node2D, _to_player: Vector2) -> void:
	if tell_on and doing == COPY:
		drag_left = _left
	var d := drops()
	if d == null:
		return
	if phase == 2 and not shifting:
		_auto -= delta
		if _auto <= 0.0:
			_auto = Tuning.sandbox_cube_auto
			var s := _pick_slide()
			if not s.is_empty():
				slides.append(s)
	var body := player_body()
	for s in slides.duplicate():
		if not bool(s["moving"]):
			s["tell"] = float(s["tell"]) - delta
			if float(s["tell"]) <= 0.0:
				if not (s["q"] in d.room_boxes()):
					slides.erase(s)   # it was moved meanwhile
					continue
				d.take(s["q"])
				s["moving"] = true
			continue
		var goal := Vector2((s["dest"] as Rect2i).position) * Tuning.TILE
		s["pos"] = (s["pos"] as Vector2).move_toward(goal, Tuning.sandbox_cube_slide * delta)
		var area := Rect2(s["pos"], Vector2((s["q"] as Rect2i).size) * Tuning.TILE)
		if body != null and not bool(s["hit"]) and area.grow(8.0).has_point(body.global_position):
			s["hit"] = true
			if hurt_player(area.get_center()):
				slide_hits += 1
		if (s["pos"] as Vector2).is_equal_approx(goal):
			slides.erase(s)
			slid += 1
			d.relocate(Rect2i(), s["dest"])


func _draw_marks(on: CanvasItem) -> void:
	for s in slides:
		if bool(s["moving"]):
			var q: Rect2i = s["q"]
			var tex := KitArt.tex_of("sandbox_box|%d|%d" % [q.size.x, q.size.y], func() -> KitBuf: return KitSandbox.drop_box(q.size.x, q.size.y))
			on.draw_texture_rect(tex, Rect2(((s["pos"] as Vector2) / PX).floor() * PX, tex.get_size() * PX), false)


## For HeapMarks (the floor, everybody): the lane of each copy about to slide.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in slides:
		if not bool(s["moving"]):
			var half := Vector2((s["q"] as Rect2i).size) * Tuning.TILE * 0.5
			out.append({"kind": "lane", "from": Vector2((s["q"] as Rect2i).position) * Tuning.TILE + half, "to": Vector2((s["dest"] as Rect2i).position) * Tuning.TILE + half,
				"w": half.x * 1.6, "u": clampf(1.0 - float(s["tell"]) / maxf(KernelFoe.ktell(Tuning.sandbox_cube_slide_tell), 0.001), 0.0, 1.0)})
	return out


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in heap_marks():
		out.append({"kind": "lane", "attack": SHOVE, "from": m["from"], "to": m["to"]})
	return out
