extends RefCounted
## Test-only components, entities and a scripted input (M100: the old game's fixture mutations
## and genre went with it).


class FxComp extends Component:
	pass


class FxEntity extends Node2D:
	var kind: StringName = &"enemy"

	func _ready() -> void:
		RunState.register_entity(self, kind)


## A PlayerInput the test drives by hand. tap_*() presses for exactly one physics tick.
class ScriptedInput extends PlayerInput:
	var _jump_seen := false
	var _dash_seen := false
	var _wait_seen := false

	func tap_jump() -> void:
		jump_pressed = true
		jump_held = true

	func tap_dash() -> void:
		dash_pressed = true

	func tap_wait() -> void:
		wait_pressed = true

	func _physics_process(_delta: float) -> void:
		# Runs before the player reads the flags; clear each once it has been seen.
		if _jump_seen:
			jump_pressed = false
		_jump_seen = jump_pressed
		if _dash_seen:
			dash_pressed = false
		_dash_seen = dash_pressed
		if _wait_seen:
			wait_pressed = false
		_wait_seen = wait_pressed
