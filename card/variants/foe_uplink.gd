extends KernelFoe
## M163 UPLINK (mockup v61): THE CLOUD's artillery, a dish drone. It stays far away. Every
## Tuning.cloud_uplink_every it sends a shot up: a gold ring marks where the player stands, and
## cloud_uplink_tell later it lands there (cloud_uplink_r; SkyStrike). It needs no line of sight:
## a bank does not hide you from it (the one enemy for which hiding fails). No contact damage.

var sent := 0                ## shots sent (tests)
var landed := 0              ## shots that hurt the player (tests)
var _next := 0.0


func _init() -> void:
	tune_root = "cloud"
	heap_kind = "uplink"
	card_look = "uplink"


func _ready() -> void:
	super()
	_next = Tuning.cloud_uplink_every * 0.6


func _shows_rim() -> bool:
	return false


func contact_reach() -> float:
	return -1000.0


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	visual.rim = 0.0
	keep_off(to_player, distance, Tuning.shooter_range * 0.8, _tuned("speed"))
	_next -= delta
	visual.telegraph = clampf(1.0 - _next / 0.5, 0.0, 1.0) if _next < 0.5 else 0.0
	if _next <= 0.0 and get_parent() != null:
		_next = Tuning.cloud_uplink_every * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()
		sent += 1
		SkyStrike.at(get_parent(), global_position + to_player, Tuning.cloud_uplink_r, KernelFoe.ktell(Tuning.cloud_uplink_tell), "gold",
			func() -> void: landed += 1)
		KitFx.play(get_parent(), "fx_spark", global_position + Vector2(0, -30), 20.0)
	return true
