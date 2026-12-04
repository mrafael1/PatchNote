extends HeapFoe
## M79a RACE CONDITION (`racers`; v15 3.2.2): two lime arrowhead runners that always come as a
## pair (CardFoes spawns both; `number` 1 leads). They run to posts on opposite sides of the
## player; once both stand near their posts (or after Tuning.heap_racer_wait) both lock the
## player's spot and show two LANEs converging on it for the tell, then lunge, timed so both
## arrive at the spot together, and run on a little. Kill one and the other DEADLOCKS: it stops
## for Tuning.heap_racer_lock_s under an hourglass and takes Tuning.heap_racer_lock_mult damage;
## then it races alone (its own lane at the player). Fixed cycles: no draws.

enum Race { POST, TELL, DASH, RECOVER, LOCK }

var number := 1
var partner: Node2D
var race: Race = Race.POST
var lunges := 0                      ## lunges made (tests)
var solo := false                    ## its partner is gone
var spot := Vector2.ZERO             ## the locked spot (world px)
var _left := 0.0
var _wait := 0.0
var _hit := false
var _dash_dir := Vector2.ZERO


func _init() -> void:
	heap_kind = "racer"
	card_look = "racer1"


func _ready() -> void:
	super()
	card_look = "racer%d" % number
	if is_instance_valid(partner):
		partner.tree_exiting.connect(_on_partner_gone)


## The lead's clock runs the pair (the other follows its state).
func lead() -> bool:
	return number == 1 or solo


## Its post: on its own side of the player (away from its partner), Tuning.heap_racer_side out.
func _post(player: Node2D) -> Vector2:
	var other: Vector2 = partner.global_position if is_instance_valid(partner) else global_position
	var axis := (global_position - other)
	if axis.length() < 8.0:
		axis = Vector2.RIGHT
	return inside(player.global_position + axis.normalized() * Tuning.heap_racer_side, 60.0)


func _attack_step(delta: float, to_player: Vector2, _distance: float) -> bool:
	var player := EnemyCommon.find_target(self)
	match race:
		Race.LOCK:
			_left -= delta
			mover.wish = Vector2.ZERO
			if _left <= 0.0:
				damage_mult = 1.0
				kit_badge = ""
				race = Race.RECOVER
				_left = 0.2
		Race.POST:
			_wait += delta
			if solo:
				if to_player.length() <= Tuning.heap_racer_side * 1.2 or _wait >= Tuning.heap_racer_wait:
					_begin_tell(player.global_position)
					return true
				return false   # it walks at the player (the walker's own steering)
			var post := _post(player)
			var to_post := post - global_position
			mover.wish = to_post.normalized() if to_post.length() > 6.0 else Vector2.ZERO
			mover.speed = Tuning.heap_racer_speed
			if lead() and is_instance_valid(partner):
				var mate := partner as HeapFoe
				var near := to_post.length() <= Tuning.heap_racer_trigger
				var mate_post: Vector2 = mate.call(&"_post", player)
				var mate_near := (mate_post - mate.global_position).length() <= Tuning.heap_racer_trigger
				if (near and mate_near) or _wait >= Tuning.heap_racer_wait:
					_begin_tell(player.global_position)
					mate.call(&"_begin_tell", player.global_position)
		Race.TELL:
			_left -= delta
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(tell_s(Tuning.heap_racer_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				_lunge()
		Race.DASH:
			if not _hit and hit_player(global_position, contact_reach() + 8.0, &"charge"):
				_hit = true
			if not mover.is_dashing() or is_on_wall():
				mover.stop()
				race = Race.RECOVER
				_left = Tuning.heap_racer_recover
		Race.RECOVER:
			_left -= delta
			mover.wish = Vector2.ZERO
			if _left <= 0.0:
				race = Race.POST
				_wait = 0.0
	visual.rim = 0.0
	return true


func _begin_tell(at: Vector2) -> void:
	if race == Race.LOCK:
		return
	race = Race.TELL
	spot = at
	_left = tell_s(Tuning.heap_racer_tell)
	_dash_dir = (spot - global_position).normalized() if spot != global_position else Vector2.RIGHT


## Both lunge so they reach the spot after Tuning.heap_racer_dash_s, then run on a little.
func _lunge() -> void:
	visual.telegraph = 0.0
	race = Race.DASH
	lunges += 1
	_hit = false
	var dist := maxf(global_position.distance_to(spot), 1.0)
	var speed := dist / maxf(Tuning.heap_racer_dash_s, 0.05)
	mover.dash(_dash_dir * speed, (dist + Tuning.heap_racer_over) / speed)


## Where its lane runs (the tell): from it, through the spot, a little past it.
func lane() -> Array:
	return [global_position, spot + _dash_dir * Tuning.heap_racer_over]


func _on_partner_gone() -> void:
	if solo or is_queued_for_deletion() or not is_inside_tree():
		return
	var h := Component.find(partner, Health) as Health if is_instance_valid(partner) else null
	solo = true
	if h != null and not h.dead:
		return   # the room was left (both go), not a kill
	race = Race.LOCK
	_left = Tuning.heap_racer_lock_s
	damage_mult = Tuning.heap_racer_lock_mult
	kit_badge = "lock"
	visual.telegraph = 0.0
	mover.stop()


func deadlocked() -> bool:
	return race == Race.LOCK


func heap_marks() -> Array[Dictionary]:
	if race == Race.TELL:
		return [{"kind": "lane", "from": global_position, "to": lane()[1],
			"u": clampf(1.0 - _left / maxf(tell_s(Tuning.heap_racer_tell), 0.001), 0.0, 1.0)}]
	return []
