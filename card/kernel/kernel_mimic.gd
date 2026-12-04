extends KernelFoe
## M81a the hacked MIMIC, awake (`kmimic`; v15 4.3.5): the stage 2 mimic grown up. The dormant chip
## copied one of your slotted modules' tags (in bay order, CardGame._loose_chip); woken, it runs a
## twisted version of that tag once, then hops and bites (a lunge after a tell). Its casing stays
## neutral grey whatever it copies; the tag shows as its icon over its head (`kit_badge`).
##   LOOT     red-rimmed fake bits around you that pop after Tuning.kernel_mimic_fake_s
##   FORGE    +50% HP once
##   CONTROL  a Tuning.kernel_mimic_stream_s stream of shards along a LANE
##   TIME     a slow ZONE bubble where you stand: your shots in it slow down
##   MOVE     a red X SPOT behind you, then it blinks there and bites
##   RISK     crowned: twice the HP, twice the bits
##   MAP      the nearest door is sealed Tuning.kernel_mimic_seal_s seconds
##   CHAOS    one leak puddle where you stand
##   ""       (an empty card) a plain fast biter
## Killed: Tuning.kernel_mimic_bits bits. Fixed cycles: no draws.

enum Bite { TRICK, WALK, TELL, LUNGE, REST }

var copy_tag := ""
var bite: Bite = Bite.TRICK
var tricks := 0                      ## tricks run (tests)
var lunges := 0
var fakes: Array[Vector2] = []       ## LOOT's fake bits (world px)
var zone := Vector2.INF              ## TIME's bubble (INF: none)
var puddles: Array[Vector2] = []     ## CHAOS: a leak puddle (HeapMarks draws it and slows the player)
var sealed := ""                     ## MAP: the door it sealed ("" none)
var popped := 0                      ## LOOT: fakes that hit the player (tests)
var _left := 0.0
var _zone_left := 0.0
var _seal_left := 0.0
var _dir := Vector2.RIGHT
var _beat := 0.0
var _trick_left := 0.0
var _x := Vector2.INF


func _init() -> void:
	heap_kind = "mimic"
	card_look = "mimic"


func _ready() -> void:
	super()
	heap_bits = Tuning.kernel_mimic_bits
	kit_badge = "tag:%s" % (copy_tag if copy_tag != "" else "NONE")
	match copy_tag:
		"FORGE":
			_grow(1.5)
		"RISK":
			_grow(2.0)
			heap_bits *= 2
	_start_trick()


func _exit_tree() -> void:
	_unseal()


func _grow(mult: float) -> void:
	health.base_max_hp *= mult
	health.hp_ratio = 1.0


## The tag's trick, once, as it wakes.
func _start_trick() -> void:
	tricks += 1
	var p := body()
	var at := p.global_position if p != null else global_position
	bite = Bite.TRICK
	_trick_left = ktell(Tuning.kernel_mimic_tell)
	match copy_tag:
		"LOOT":
			for i in Tuning.kernel_mimic_fakes:
				var a := TAU * i / float(Tuning.kernel_mimic_fakes)
				fakes.append(inside(at + Vector2(cos(a), sin(a)) * 70.0))
			_trick_left = Tuning.kernel_mimic_fake_s
		"CONTROL":
			_dir = (at - global_position).normalized() if at != global_position else Vector2.RIGHT
			_beat = 0.0
		"TIME":
			zone = at
			_zone_left = Tuning.kernel_mimic_zone_s
			_trick_left = 0.0
		"MOVE":
			var away := (at - global_position).normalized() if at != global_position else Vector2.RIGHT
			_x = inside(at + away * 80.0)
		"MAP":
			_seal(at)
			_trick_left = 0.0
		"CHAOS":
			puddles.append(at)
			_trick_left = 0.0
		_:
			_trick_left = 0.0


## MAP: the open door nearest `at` shuts for a while.
func _seal(at: Vector2) -> void:
	var g := game_of()
	if g == null or g.room_view == null or g.stage == null:
		return
	var best := ""
	for side: String in g.room().sides():
		if g.room_view.door_kind(side) != "open":
			continue
		if best == "" or StageRoom.door_gap(side).get_center().distance_to(at) < StageRoom.door_gap(best).get_center().distance_to(at):
			best = side
	if best != "":
		g.room_view.set_door(best, "locked")
		sealed = best
		_seal_left = Tuning.kernel_mimic_seal_s


func _unseal() -> void:
	if sealed == "":
		return
	var g := game_of()
	if g != null and g.room_view != null and g.room_view.door_kind(sealed) == "locked":
		g.room_view.set_door(sealed, "open", true)
	sealed = ""


func in_puddle(p: Vector2) -> bool:
	for q in puddles:
		var d := p - q
		var rx := Tuning.heap_leak_puddle_r
		if (d.x * d.x) / (rx * rx) + (d.y * d.y) / (rx * rx * 0.45) <= 1.0:
			return true
	return false


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	_tick_effects(delta)
	match bite:
		Bite.TRICK:
			_trick_left -= delta
			visual.telegraph = 0.6 if _trick_left > 0.0 else 0.0
			mover.wish = Vector2.ZERO
			if copy_tag == "CONTROL" and _trick_left <= 0.0:
				_beat -= delta
				if _beat <= 0.0:
					_beat = Tuning.kernel_mimic_stream_dt
					shard(_dir)
				if _trick_left <= -Tuning.kernel_mimic_stream_s:
					bite = Bite.WALK
			elif _trick_left <= 0.0:
				if copy_tag == "LOOT":
					_pop_fakes()
				elif copy_tag == "MOVE" and _x != Vector2.INF:
					global_position = _x
					_x = Vector2.INF
					_dir = to_player.normalized() if to_player != Vector2.ZERO else Vector2.RIGHT
					bite = Bite.TELL
					_left = ktell(Tuning.kernel_mimic_tell) * 0.5
					return true
				bite = Bite.WALK
		Bite.WALK:
			if distance > 3.0 * Tuning.TILE:
				mover.speed = Tuning.kernel_mimic_speed * (1.3 if copy_tag == "" else 1.0)
				return false
			bite = Bite.TELL
			_left = ktell(Tuning.kernel_mimic_tell)
			_dir = to_player.normalized() if to_player != Vector2.ZERO else Vector2.RIGHT
		Bite.TELL:
			_left -= delta
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.kernel_mimic_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				bite = Bite.LUNGE
				lunges += 1
				mover.dash(_dir * Tuning.heap_mimic_lunge, 3.6 * Tuning.TILE / Tuning.heap_mimic_lunge)
		Bite.LUNGE:
			hit_player(global_position, contact_reach() + 6.0)
			if not mover.is_dashing() or is_on_wall():
				mover.stop()
				bite = Bite.REST
				_left = 0.6
		Bite.REST:
			_left -= delta
			mover.wish = Vector2.ZERO
			if _left <= 0.0:
				bite = Bite.WALK
	visual.rim = 0.0
	return true


## LOOT: every fake bit pops; one that the player stands on hurts.
func _pop_fakes() -> void:
	var p := body()
	for f in fakes:
		if p != null and p.global_position.distance_to(f) <= 30.0 and hit_player(f, 30.0):
			popped += 1
	HeapMarks.freed(self, fakes)
	fakes.clear()


func _tick_effects(delta: float) -> void:
	if _zone_left > 0.0:
		_zone_left -= delta
		for s in get_tree().get_nodes_in_group(&"player_projectile"):
			var n := s as Node2D
			if n == null or n.has_meta(&"card_zone_slowed") or n.global_position.distance_to(zone) > Tuning.kernel_mimic_zone_r:
				continue
			n.set_meta(&"card_zone_slowed", true)
			n.set(&"velocity", (n.get(&"velocity") as Vector2) * Tuning.kernel_mimic_zone_slow)
		if _zone_left <= 0.0:
			zone = Vector2.INF
	if _seal_left > 0.0:
		_seal_left -= delta
		if _seal_left <= 0.0:
			_unseal()


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in fakes:
		out.append({"kind": "fake", "at": f, "u": 1.0 - _trick_left / maxf(Tuning.kernel_mimic_fake_s, 0.001)})
	if zone != Vector2.INF:
		out.append({"kind": "zone", "at": zone, "r": Tuning.kernel_mimic_zone_r})
	if _x != Vector2.INF:
		out.append({"kind": "x", "at": _x})
	if bite == Bite.TRICK and copy_tag == "CONTROL":
		out.append({"kind": "lane", "from": global_position, "to": global_position + _dir * 9.0 * Tuning.TILE, "u": 1.0 if _trick_left <= 0.0 else 0.6})
	if bite == Bite.TELL:
		out.append({"kind": "lane", "from": global_position, "to": global_position + _dir * 3.6 * Tuning.TILE, "u": visual.telegraph})
	if sealed != "":
		var gap := StageRoom.door_gap(sealed)
		var a := gap.position if sealed == "n" or sealed == "s" else gap.position
		var b := Vector2(gap.end.x, gap.position.y) if sealed == "n" or sealed == "s" else Vector2(gap.position.x, gap.end.y)
		if sealed == "n":
			a.y = gap.end.y
			b.y = gap.end.y
		elif sealed == "w":
			a.x = gap.end.x
			b.x = gap.end.x
		out.append({"kind": "lane", "from": a, "to": b, "u": 1.0})
	return out
