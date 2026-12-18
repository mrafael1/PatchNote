extends VariantBoss
## M164 OVERVOLT (mockup v61): POWER SUPPLY's boss. It plants four pylons, the corners of a
## rectangle round the middle of its arena. SQUARE: the sides charge (a dashed line, the tell),
## then arc for Tuning.psu_overvolt_snap: a body on a live side takes a heart. One side rests each
## time, the next one round the next time: that is the way through. RING: a ring of shots with two
## gaps. FAN: a fan of heavy shots at the player. Phase 2: no side rests but a diagonal joins in
## (the other one the next time), a second ring follows the first, everything comes faster.

const SQUARE := &"square"
const RING := &"ring"
const FAN := &"fan"

var pylons: Array[Vector2] = []        ## the four corners, clockwise from the top left
var lines: Array = []                  ## the segments charging or arcing now: [[a, b]]
var rest := 0                          ## the side that rests in the square told or arcing now
var snap := 0.0                        ## seconds the arcs still last
var squares := 0                       ## squares arced (tests)
var arc_hits := 0                      ## times an arc hurt the player (tests)
var _hit := false
var _ring2 := 0.0
var _rings := 0


func _init() -> void:
	card_look = "overvolt"
	kit_ground = 108.0
	kit_hit = Rect2(-90, -84, 180, 174)
	touch = Vector2(84, 72)
	drift = 55.0


func sound_of(what: StringName) -> String:
	return "corrupt" if what == SQUARE else "charge" if what == FAN else "ring"


func _hp() -> float:
	return Tuning.psu_overvolt_hp


func _ready() -> void:
	super()
	var fr := StageRoom.floor_rect()
	var q := fr.grow_individual(-fr.size.x * 0.2, -fr.size.y * 0.2, -fr.size.x * 0.2, -fr.size.y * 0.2)
	pylons = [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]


func _cycle() -> Array[StringName]:
	var one: Array[StringName] = [SQUARE, RING, SQUARE, FAN]
	var two: Array[StringName] = [SQUARE, RING, FAN, SQUARE, RING]
	return one if phase == 1 else two


func _phase2() -> void:
	look("overvolt2")


## The segments of a square whose side `r` rests (phase 2: none rests, a diagonal joins in).
func square_lines(r: int) -> Array:
	var out := []
	for i in 4:
		if phase == 2 or i != r:
			out.append([pylons[i], pylons[(i + 1) % 4]])
	if phase == 2:
		out.append([pylons[r % 2], pylons[r % 2 + 2]])
	return out


func _begin(what: StringName, _to_player: Vector2) -> void:
	if what == SQUARE:
		rest = squares % 4
		lines = square_lines(rest)


func _fire(what: StringName) -> void:
	match what:
		SQUARE:
			squares += 1
			snap = Tuning.psu_overvolt_snap
			_hit = false
			var g := KernelFoe.game_of()
			if g != null and g.sound != null:
				g.sound.play(&"gun_laser", 0.04, 0.55)
		RING:
			_rings += 1
			ring_shots(Tuning.psu_overvolt_ring, 2, 3, 0.5 * (_rings % 2), Tuning.card_boss_bullet_speed)
			if phase == 2:
				_ring2 = 0.45
		FAN:
			var p := player_body()
			if p != null:
				var aim := (p.global_position - global_position).normalized()
				for i in 5:
					CardFoes.shoot(global_position, aim.rotated(deg_to_rad(-28.0 + 14.0 * i)), Tuning.card_boss_bullet_speed * 1.1, 60.0, true)


func _tick(delta: float, _player: Node2D, _to_player: Vector2) -> void:
	if _ring2 > 0.0:
		_ring2 -= delta
		if _ring2 <= 0.0:
			ring_shots(Tuning.psu_overvolt_ring, 2, 3, 1.5, Tuning.card_boss_bullet_speed)
	if snap > 0.0:
		snap -= delta
		var p := player_body()
		if p != null and not _hit:
			var feet := p.global_position + Vector2(0, 12)
			for l: Array in lines:
				if Geometry2D.get_closest_point_to_segment(feet, l[0], l[1]).distance_to(feet) <= Tuning.psu_arc_width:
					_hit = true
					if hurt_player(feet):
						arc_hits += 1
					break
		if snap <= 0.0:
			lines = []


func _draw_marks(on: CanvasItem) -> void:
	var calm := SaveGame.reduce_flashing()
	var now := Time.get_ticks_msec()
	var top := Vector2(0, -12.0 * PX)
	var charging := tell_on and doing == SQUARE
	for l: Array in lines:
		var a: Vector2 = l[0] + top
		var b: Vector2 = l[1] + top
		if snap > 0.0:
			var pts := KitPsu.arc_points(a, b, 0 if calm else int(now / 50.0), 3.0 * PX)
			on.draw_polyline(pts, KitArt.alpha(KitArt.c("cyan", 2), 0.6), 3.0 * PX)
			on.draw_polyline(pts, KitArt.WHITE, PX)
		elif charging:
			var n := int(a.distance_to(b) / (2.0 * PX))
			var walk := 0 if calm else int(now / 120.0) % 3
			for k in n:
				if (k + walk) % 3 != 2:
					var at := (a.lerp(b, float(k) / float(n)) / PX).floor() * PX
					on.draw_rect(Rect2(at - Vector2(0, PX), Vector2(PX, 3.0 * PX)), KitArt.alpha(KitArt.c("cyan", 1), 0.5))
					on.draw_rect(Rect2(at, Vector2(PX, PX)), KitArt.c("cyan", 3))
	var lit := charging or snap > 0.0
	var tex := KitArt.tex_of("psu_cap|%d|0" % int(lit), func() -> KitBuf: return KitPsu.capacitor(lit, false))
	for c in pylons:
		on.draw_texture_rect(tex, Rect2(c - Vector2(6.0, 15.0) * PX, tex.get_size() * PX), false)


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if tell_on and doing == SQUARE:
		for l: Array in lines:
			out.append({"kind": "lane", "attack": SQUARE, "from": l[0], "to": l[1]})
	return out
