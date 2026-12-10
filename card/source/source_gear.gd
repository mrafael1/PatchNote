class_name CompilerGear
extends SourceFoe
## M112b the belt gear of THE COMPILER's conveyor (`gear`; v21 stages_design.md 5, phase 2): the
## drive wheel at the belt's first corner. It never moves, never bites, takes no damage and gives
## nothing. A player's hit on it while it is lit stalls the BUILD bar (CompilerBoss.stall); while
## the bar is stalled and while it spins up again it is dark, no hit counts and nothing targets
## it. It goes with phase 2. No draws.

var boss: Node = null                  ## the compiler whose belt it drives (a spawn param)
var hits := 0                          ## hits that stalled the belt (tests)
var kit_ground := 30.0                 ## KitActor: drawn round its middle...
var kit_flat := true                   ## ...with no shadow


func _init() -> void:
	super()
	heap_kind = "gear"
	card_look = "gear"
	card_no_bits = true
	card_plain = true
	floats = true


func _ready() -> void:
	super()
	health.guard = _gear_guard


## True while a hit stalls the belt.
func lit() -> bool:
	return is_instance_valid(boss) and bool(boss.call(&"gear_lit"))


## Health.guard: nothing hurts it; a player's hit on the lit gear stalls the belt.
func _gear_guard(info: DamageInfo) -> bool:
	if info.faction == &"player" and lit() and bool(boss.call(&"stall")):
		hits += 1
	return true


## M79d (EnemyCommon.targetable): a target only while a hit would stall the belt.
func targetable() -> bool:
	return lit()


func _shows_rim() -> bool:
	return false


func _before_tick(_delta: float) -> bool:
	mover.wish = Vector2.ZERO
	velocity = Vector2.ZERO
	visual.rim = 0.0
	visual.telegraph = 0.0
	var look := "gear" if lit() else "gear_off"
	if look != card_look:
		card_look = look
		var kit := get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.look = look
	return true
