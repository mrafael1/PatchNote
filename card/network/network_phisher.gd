extends NetworkFoe
## M111a PHISHER (`phisher`; v21 stages_design.md 4): a magenta angler on a spy's walk (it keeps
## its distance) with no gun. Every Tuning.network_phisher_every seconds it lifts its rod
## (network_phisher_tell x kernel_tell) and leaves a fake pickup where it stands: a heart, then a
## bit, in turn (NetworkBait: no bob, no glint, a hook stub; it bites 1 heart). At most
## network_phisher_max lie about (the oldest goes); they go with it. Fixed cycles: no draws.

enum Fish { ROAM, TELL }
const KEEP := 6.0 * Tuning.TILE
const LOOKS: Array[String] = ["heart", "bit"]

var fish: Fish = Fish.ROAM
var baits: Array[Node] = []          ## its fakes on the floor, oldest first
var dropped := 0                     ## fakes dropped (tests)
var _left := 0.0


func _init() -> void:
	super()
	heap_kind = "phisher"
	card_look = "phisher"


func _ready() -> void:
	super()
	_left = Tuning.network_phisher_every * 0.35
	tree_exiting.connect(_clear_baits)


func live_baits() -> Array[Node]:
	baits.assign(baits.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not (b as Node).is_queued_for_deletion()))   # M153.1: freed ones are not Nodes
	return baits


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	_left -= delta
	match fish:
		Fish.ROAM:
			keep_off(to_player, distance, KEEP, Tuning.network_phisher_speed)
			if _left <= 0.0:
				fish = Fish.TELL
				_left = ktell(Tuning.network_phisher_tell)
		Fish.TELL:
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.network_phisher_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				drop()
				fish = Fish.ROAM
				_left = Tuning.network_phisher_every * RunState.rules.enemy_cooldown_mult
	visual.rim = 0.0
	return true


## A fake where it stands (a heart, then a bit, in turn).
func drop() -> Node:
	while live_baits().size() >= maxi(1, Tuning.network_phisher_max):
		(baits.pop_front() as Node).queue_free()
	var b := NetworkBait.new()
	b.name = "Bait"
	b.look = LOOKS[dropped % LOOKS.size()]
	b.owner_foe = self
	get_parent().add_child(b)
	b.global_position = inside(global_position + Vector2(0, half_width * 0.6), 30.0).round()
	baits.append(b)
	dropped += 1
	return b


func _clear_baits() -> void:
	for b in baits:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			b.queue_free()
	baits.clear()


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in live_baits():
		out.append({"kind": "spot", "at": (b as Node2D).global_position})
	return out
