class_name VariantElite
extends "res://card/card_elite.gd"
## M162 (mockup v61): what the four M159 elites share: the virus elite, plus a second attack on its
## own clock. Every `special_every` seconds (while it is not winding up a ring) it asks
## `_can_special`; if so it stands still for `special_tell` (the kit shows its tell frame, the marks
## show what is coming: `special_u` is how far the tell is), then `_special_fire`. No dice.

var special_every := 5.0
var special_tell := 1.0
var special := false               ## the special's tell runs
var specials := 0                  ## specials fired (tests)
var _sp_next := 0.0
var _sp_left := 0.0


func _ready() -> void:
	super()
	_sp_next = special_every * RunState.rules.enemy_cooldown_mult


func _tell_s() -> float:
	return special_tell * RunState.rules.enemy_pause_mult


## 0..1 through the special's tell.
func special_u() -> float:
	return clampf(1.0 - _sp_left / maxf(_tell_s(), 0.001), 0.0, 1.0) if special else 0.0


func _can_special() -> bool:
	return true


func _special_begin(_to_player: Vector2) -> void:
	pass


func _special_fire() -> void:
	pass


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	if special:
		_sp_left -= delta
		visual.telegraph = clampf(special_u(), 0.05, 1.0)
		visual.rim = 0.0
		mover.wish = Vector2.ZERO
		if _sp_left <= 0.0:
			special = false
			visual.telegraph = 0.0
			specials += 1
			_special_fire()
			_sp_next = special_every * RunState.rules.enemy_cooldown_mult
		return true
	if burst == Burst.WALK:
		_sp_next -= delta
		if _sp_next <= 0.0:
			if _can_special():
				special = true
				_sp_left = _tell_s()
				_special_begin(to_player)
				mover.wish = Vector2.ZERO
				return true
			_sp_next = 0.5   # nothing to do it on: it asks again soon
	return super(delta, to_player, distance)
