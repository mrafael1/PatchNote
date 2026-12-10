class_name LinterElite
extends SourceFoe
## M112b THE LINTER (`linter`; v21 stages_design.md 5): stage 6's elite, a clipboard on legs with
## a ruler arm and the boss key card hung under it (it drops it). It enforces one rule at a time
## on a fixed cycle: Tuning.source_linter_free_s free (the next rule's plate is outlined and
## fills), then the rule for source_linter_rule_s: NO STANDING STILL, NO DASH, NO FIRING, again.
## The three plates stand on the north wall; the rule's icon rides over the player's head.
##   NO STANDING STILL: slower than source_linter_still_speed for source_linter_still_s.
##   NO DASH: the dash, or what took its place or moves like it: Teleport's blink, Grapple's
##     throw (not its automatic one), Slow motion's hold, Transform's leap, ONE CUT's dash behind
##     an attacker (EventBus.player_dashed / teleported / hooked and the modules' own counters).
##   NO FIRING: a shot of a held gun (the fire button, Auto-fire, Quick-draw's draw shot), a
##     Katana slash, a Transform swipe. Allies (Swarm, Trainer), a parried shot sent back and
##     Bank's turret do not count.
## A rule does not bite for its first source_linter_grace. Breaking it: a red squiggle under the
## player and a LANE from the ruler through the player for source_linter_squiggle (x kernel_tell;
## the LANE follows the player until source_linter_lock before the end), then the ruler zaps the
## LANE (one hit, not while airborne). After NO FIRING ends it takes x source_linter_weak_mult
## damage for source_linter_weak_s. Between zaps it walks at the player (the walker's own walk
## and contact). Fixed cycles: no draws beyond the walker's own spawn draw.

enum Breach { NONE, TELL, ZAP }

const STILL := 0
const DASH := 1
const FIRE := 2
const RULES: Array[String] = ["NO STANDING STILL", "NO DASH", "NO FIRING"]
const WHY: Array[String] = ["STANDING STILL", "DASHED", "FIRED"]

var card_elite := true                 ## the run reads it: this one drops the key card
var kit_ground := 60.0
var kit_hit := Rect2(-54, -72, 108, 132)
var kit_bar := true
var rule := STILL                      ## the rule in force, or the one that comes next
var on := false                        ## a rule is in force
var cycles := 0                        ## rules that ended (tests)
var breach: Breach = Breach.NONE
var why := STILL                       ## the rule the running breach broke
var breaches := 0
var zaps := 0
var zap_hits := 0
var weak_left := 0.0                   ## seconds of x2 damage left
var lane_from := Vector2.ZERO
var lane_to := Vector2.ZERO
## For CardSound, as the virus elite's: 1 while a breach is told, its zaps as rings.
var burst := 0
var rings := 0
var _left := 0.0
var _b_left := 0.0
var _zap_hit := false
var _moves := 0                        ## dash-like moves heard on the EventBus
var _fires := 0                        ## gun shots heard on the EventBus
var _moves0 := 0
var _fires0 := 0
var _still := 0.0
var _last := Vector2.INF


func _init() -> void:
	super()
	heap_kind = "linter"
	card_look = "linter"
	card_plain = true


func _ready() -> void:
	super()
	_left = Tuning.source_linter_free_s
	EventBus.player_dashed.connect(note_move)
	EventBus.player_teleported.connect(_on_two)
	EventBus.player_hooked.connect(_on_one)
	EventBus.player_hook_missed.connect(_on_two)
	EventBus.projectile_fired.connect(_on_fired)


func _on_one(_a: Variant) -> void:
	note_move()


func _on_two(_a: Variant, _b: Variant) -> void:
	note_move()


## A dash-like move was made (the EventBus, a test).
func note_move() -> void:
	_moves += 1


## A shot was fired by the player's own hand (the EventBus, a test).
func note_fire() -> void:
	_fires += 1


func _on_fired(p: Node) -> void:
	if p == null or StringName(p.get(&"faction")) != &"player":
		return
	var by: Variant = p.get(&"weapon_id")
	if by != null and StringName(by) != &"":
		note_fire()


func _counter(id: String, field: StringName) -> int:
	var g := game_of()
	var m: CardModule = g.card.module(id) if g != null and g.card != null else null
	return int(m.get(field)) if m != null and m.get(field) != null else 0


## Every dash-like move made so far (a breach of NO DASH is this number going up).
func moves_now() -> int:
	return _moves + _counter("slow_motion", &"used") + _counter("transform", &"leaps") + _counter("katana", &"strike_dashes") \
		+ _counter("teleport", &"used") + _counter("grapple", &"throws") - _counter("grapple", &"auto_throws")


## Every shot, slash and swipe of the player's own so far.
func fires_now() -> int:
	return _fires + _counter("katana", &"swings") + _counter("transform", &"swipes")


## The breach's tell.
func tell_len() -> float:
	return ktell(Tuning.source_linter_squiggle)


## The ruler's tip.
func ruler() -> Vector2:
	return global_position + Vector2(-51 if not kit_flip else 51, -36)


## KitActor: the ruler arm is on the art's left; mirrored when the player is on its right.
var kit_flip := false


func _before_tick(delta: float) -> bool:
	var p := body()
	if p != null:
		kit_flip = p.global_position.x > global_position.x
	weak_left = maxf(0.0, weak_left - delta)
	damage_mult = Tuning.source_linter_weak_mult if weak_left > 0.0 else 1.0
	_cycle(delta)
	_watch(delta, p)
	_punish(delta, p)
	burst = 1 if breach == Breach.TELL else 0
	rings = zaps
	return false


func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	# The walker's telegraph is this one's breach: frame 2 while it is told and zapped.
	if breach == Breach.TELL:
		visual.telegraph = clampf(1.0 - _b_left / maxf(tell_len(), 0.001), 0.05, 1.0)
	else:
		visual.telegraph = 1.0 if breach == Breach.ZAP else 0.0
	if breach != Breach.NONE:
		mover.wish = Vector2.ZERO
		visual.rim = 0.0
		return true   # it stands while it points and zaps
	var p := EnemyCommon.find_target(self)
	if p != null and global_position.distance_to(p.global_position) <= Tuning.source_linter_keep:
		mover.wish = Vector2.ZERO
		visual.rim = 0.0
		return true   # near enough: it never stands on the player (the rule's icon must be read)
	return false


## The fixed cycle: free, rule 0, free, rule 1, free, rule 2, again.
func _cycle(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	if on:
		on = false
		cycles += 1
		if rule == FIRE:
			weak_left = Tuning.source_linter_weak_s
		rule = (rule + 1) % RULES.size()
		_left += Tuning.source_linter_free_s
	else:
		on = true
		_left += Tuning.source_linter_rule_s
		_still = 0.0


## True while the rule in force bites (past its grace).
func biting() -> bool:
	return on and Tuning.source_linter_rule_s - _left >= Tuning.source_linter_grace


## Watches the player against the rule in force.
func _watch(delta: float, p: Node2D) -> void:
	var moves := moves_now()
	var fires := fires_now()
	var speed := 9999.0
	if p != null:
		if _last != Vector2.INF:
			speed = p.global_position.distance_to(_last) / maxf(delta, 0.0001)
		_last = p.global_position
	if p == null or not biting() or breach != Breach.NONE:
		_moves0 = moves
		_fires0 = fires
		_still = 0.0
		return
	var broke := false
	match rule:
		STILL:
			_still = _still + delta if speed < Tuning.source_linter_still_speed else 0.0
			broke = _still >= Tuning.source_linter_still_s
		DASH:
			broke = moves > _moves0
		FIRE:
			broke = fires > _fires0
	_moves0 = moves
	_fires0 = fires
	if broke:
		_still = 0.0
		breach = Breach.TELL
		why = rule
		breaches += 1
		_b_left = tell_len()
		_aim(p)


func _aim(p: Node2D) -> void:
	lane_from = ruler()
	var dir := (p.global_position - lane_from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.LEFT
	lane_to = NetworkPing.floor_exit(lane_from, dir)


## The breach: the squiggle and the LANE, then the zap.
func _punish(delta: float, p: Node2D) -> void:
	match breach:
		Breach.TELL:
			_b_left -= delta
			if p != null and _b_left > Tuning.source_linter_lock:
				_aim(p)
			if _b_left <= 0.0:
				breach = Breach.ZAP
				_b_left = Tuning.source_linter_zap_s
				_zap_hit = false
				zaps += 1
		Breach.ZAP:
			_b_left -= delta
			if not _zap_hit and hit_on_line(lane_from, lane_to, Tuning.source_linter_zap_w):
				_zap_hit = true
				zap_hits += 1
			if _b_left <= 0.0:
				breach = Breach.NONE


## For HeapMarks (the floor, everybody): the ruler's LANE while a breach is told and zapped.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if breach != Breach.NONE:
		out.append({"kind": "lane", "from": lane_from, "to": lane_to,
			"u": 1.0 if breach == Breach.ZAP else clampf(1.0 - _b_left / maxf(tell_len(), 0.001), 0.0, 1.0)})
	return out


## For SourceMarks (the floor, everybody): the red squiggle under the player.
func source_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p := body()
	if breach != Breach.NONE and p != null:
		out.append({"kind": "buf", "key": "linter_squiggle", "make": func() -> KitBuf: return KitSource.squiggle(26),
			"at": p.global_position + Vector2(0, 33)})
	return out


## Where rule plate `i` stands (its middle, world px): a row along the top of the floor, clear of the minimap.
static func plate_at(i: int) -> Vector2:
	var f := StageRoom.floor_rect()
	var x := f.position.x + 60.0
	for j in i + 1:
		var w := (KitArt.text_width(RULES[j]) + 12) * 3.0
		if j == i:
			return Vector2(x + w / 2.0, f.position.y + 42.0)
		x += w + 24.0
	return f.position


## For RasterMarks (over the bodies, everybody): the three rule plates, the rule's icon over the
## player, what the player did under the squiggle, its lowered guard.
func raster_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var u := clampf(_left / maxf(Tuning.source_linter_rule_s if on else Tuning.source_linter_free_s, 0.001), 0.0, 1.0)
	var q := roundi((u if on else 1.0 - u) * 24.0)
	for i in RULES.size():
		var style := 1
		if i == rule:
			style = 0 if on else 2
		var text := RULES[i]
		var uq := q if i == rule else 0
		out.append({"kind": "buf", "key": "linter_rule|%d|%d|%d" % [i, style, uq],
			"make": func() -> KitBuf: return KitSource.rule_plate(text, style, uq / 24.0), "at": plate_at(i) + Vector2(0, 6)})
	var p := body()
	if p != null:
		var r := rule
		var lit := on
		out.append({"kind": "buf", "key": "linter_icon|%d|%d" % [r, int(lit)], "make": func() -> KitBuf: return KitSource.rule_icon(r, lit),
			"at": p.global_position + Vector2(0, -78), "a": 1.0 if on else 0.7})
		if breach != Breach.NONE:
			out.append({"kind": "plate", "text": WHY[why], "at": p.global_position + Vector2(0, 60), "dim": false, "red": true})
	if weak_left > 0.0:
		out.append({"kind": "plate", "text": "GUARD DOWN X2", "at": global_position + Vector2(0, -kit_ground - 60.0), "dim": false})
	return out
