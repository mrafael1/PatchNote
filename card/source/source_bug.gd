class_name SourceBug
extends SourceFoe
## M112a an INFINITE LOOP's BUG (`bug`): a small orange box, Tuning.source_bug_hp HP. It does not
## walk: it rides its place on its core's ring (SourceLoop.slot_at) and hurts the player it
## touches. It drops nothing and counts in no tally; it dies with its core. REVERT leaves it on
## its ring (`no_revert`). No draws beyond the walker's own spawn draw.

const ARM := 0.3                     ## it does not hurt for this long after it appears

var core: Node2D = null              ## the INFINITE LOOP that holds it (a spawn param)
var slot := 0                        ## its place on the ring (a spawn param)
var age := 0.0
var no_revert := true
var touches := 0                     ## hits it landed (tests)


func _init() -> void:
	super()
	heap_kind = "bug"
	card_look = "loopbug"
	card_no_bits = true
	card_plain = true


func _shows_rim() -> bool:
	return false


func _before_tick(delta: float) -> bool:
	age += delta
	if not is_instance_valid(core) or core.is_queued_for_deletion() or not core.has_method(&"slot_at"):
		return false   # its core is gone (it is dying with it): the walker's walk for the frame left
	global_position = core.call(&"slot_at", slot)
	velocity = Vector2.ZERO
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	if age >= ARM and hit_player(global_position, contact_reach()):
		touches += 1
	return true
