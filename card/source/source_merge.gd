class_name SourceMerge
extends SourceFoe
## M112a MERGE CONFLICT (`merge`; v21 stages_design.md 5): two violet halves of one ball (`side`
## -1 the left, 1 the right; SourceFoes spawns both, each knowing the other). The left half keeps
## a shooter's distance, the right one stays at its side; each fires a glyph key-cap at the player
## every Tuning.source_merge_every seconds (a tell first; the right half a half-cycle after the
## left: "{" then "}"). Kill one and the other starts a Tuning.source_merge_window countdown: if
## it still lives when it ends, the dead half returns where it fell, whole (never inside a wall
## or on the player: then beside the survivor). A half that returned drops nothing. Kill both
## within the window. Fixed cycles: no draws.

var side := -1
var partner: Node2D
var returned := false                ## it came back: no bits, no tally
var lost := {}                       ## {at, left}: its dead half on its way back
var shots := 0                       ## glyphs fired (tests)
var returns := 0                     ## halves it brought back (tests)
var kit_flip := false                ## KitActor: the right half is the art flipped
var _next := 0.0
var _left := -1.0                    ## < 0: not telling
var _aim := Vector2.RIGHT


func _init() -> void:
	super()
	heap_kind = "merge"
	card_look = "mergehalf"


func _ready() -> void:
	super()
	kit_flip = side > 0
	if returned:
		card_no_bits = true
	_next = Tuning.source_merge_first + (Tuning.source_merge_every * 0.5 if side > 0 else 0.0)
	_watch(partner)


func _watch(mate: Node2D) -> void:
	partner = mate
	if is_instance_valid(mate) and not mate.tree_exiting.is_connected(_on_partner_gone):
		mate.tree_exiting.connect(_on_partner_gone.bind(mate))


## True while its other half is alive.
func paired() -> bool:
	return is_instance_valid(partner) and not partner.is_queued_for_deletion()


func _on_partner_gone(mate: Node2D) -> void:
	if mate != partner or is_queued_for_deletion() or not is_inside_tree() or health.dead:
		return
	var h := Component.find(mate, Health) as Health
	partner = null
	if h == null or not h.dead:
		return   # the room was left (both go), not a kill
	lost = {"at": mate.global_position, "left": Tuning.source_merge_window}


## The dead half comes back: where it fell, or beside the survivor when a wall or the player is
## in the way there. Returns it (null at the enemy cap).
func bring_back() -> Node:
	var at: Vector2 = lost.get("at", global_position)
	lost = {}
	var beside := inside(global_position + Vector2(-side * 2.0 * Tuning.source_merge_gap, 0), 30.0)
	var reach := Tuning.source_revert_clear + half_width
	# Where it fell, else at the survivor's side, else further and further from it (a fixed order).
	var spots: Array = [at, beside]
	for k in [2.0, 4.0, 6.0]:
		for dir: Vector2 in [Vector2(side, 0), Vector2(-side, 0), Vector2(0, -1), Vector2(0, 1)]:
			spots.append(inside(global_position + dir * k * Tuning.source_merge_gap, 30.0))
	var spot := safe_spot(self, spots, reach)
	if spot == Vector2.INF:
		spot = global_position
	var mate := RunState.spawn(SourceFoes.scene("half"), spot, {&"from_spawner": true, &"side": -side, &"partner": self,
		&"returned": true, &"hp_mult": hp_mult})
	if mate != null:
		returns += 1
		_watch(mate as Node2D)
	return mate


func _before_tick(delta: float) -> bool:
	if not lost.is_empty():
		lost["left"] = float(lost["left"]) - delta
		if float(lost["left"]) <= 0.0:
			bring_back()
	return false


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	if side > 0 and paired():
		# The right half stays at the left one's side.
		var to := partner.global_position + Vector2(2.0 * Tuning.source_merge_gap, 0) - global_position
		mover.speed = Tuning.source_merge_speed * 1.25
		mover.wish = to.normalized() if to.length() > 8.0 else Vector2.ZERO
	else:
		keep_off(to_player, distance, Tuning.shooter_near, Tuning.source_merge_speed)
	if _left >= 0.0:
		_left -= delta
		var tell := ktell(Tuning.source_merge_tell)
		visual.telegraph = clampf(1.0 - _left / maxf(tell, 0.001), 0.05, 1.0)
		if _left < 0.0:
			visual.telegraph = 0.0
			shots += 1
			glyph(_aim, "{" if side < 0 else "}", -1.0, half_width)
	else:
		_next -= delta
		if _next <= 0.0 and distance > 1.0:
			_next = Tuning.source_merge_every * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()   # M120
			_left = ktell(Tuning.source_merge_tell)
			_aim = to_player / distance
	visual.rim = 0.0
	return true


func source_marks() -> Array[Dictionary]:
	if lost.is_empty():
		return []
	return [{"kind": "half", "at": lost["at"], "flip": side < 0,
		"u": clampf(float(lost["left"]) / maxf(Tuning.source_merge_window, 0.001), 0.0, 1.0)}]


func card_tells() -> Array[Dictionary]:
	var out := super()
	if not lost.is_empty():
		out.append({"kind": "spot", "at": lost["at"]})
	return out
