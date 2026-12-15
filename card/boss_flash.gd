class_name BossFlash
extends Node2D
## M143 (owner 2026-12-15: "boss deaths feel small ... a brief flash, slow-motion and screen
## shake"): the boss's death flash over the room view only (art px; its origin is the art frame's):
## a bone-white wash that drops in three flat steps over TIME (pixel-art steps, no smooth fade).
## `flash(strength)` starts it (1.0 the boss's death, less for the after-kick). Real time.
## reduce_flashing: no flash at all (the slow-motion and the capped shake stay the game's).
## Presentation only: no RNG stream, nothing reads it back.

const TIME := 0.16                       ## seconds the flash lasts
const STEPS: Array[float] = [0.62, 0.34, 0.14]   ## its alpha in each third

var view := Rect2()          ## the room on the art frame
var flashes := 0             ## flashes shown (tests)
var _at := -100000           ## msec the last one began
var _strength := 1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2   # over the room, under the HUD
	visible = false


func flash(strength := 1.0) -> void:
	if SaveGame.reduce_flashing():
		return
	flashes += 1
	_strength = strength
	_at = Time.get_ticks_msec()
	visible = true
	queue_redraw()


## The wash's alpha at `now` (0: none).
func level(now: int) -> float:
	var a := (now - _at) / 1000.0
	if a < 0.0 or a >= TIME or SaveGame.reduce_flashing():
		return 0.0
	return STEPS[mini(STEPS.size() - 1, int(a / TIME * STEPS.size()))] * _strength


func _process(_delta: float) -> void:
	if not visible:
		return
	if level(Time.get_ticks_msec()) <= 0.0:
		visible = false
		return
	queue_redraw()


func _draw() -> void:
	var lv := level(Time.get_ticks_msec())
	if lv > 0.0:
		draw_rect(view, KitArt.alpha(KitArt.c("bone", 4), lv))
