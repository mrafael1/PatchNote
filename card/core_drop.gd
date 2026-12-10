class_name CoreDrop
extends Node2D
## M74e (owner playtest 2026-12-03): the boss's upgrade core on the floor (art px; its origin is
## its spot). It pops out of the dead boss (`from`, ARC seconds), lands with a small bounce and
## floats, shining: its heart pulses, a light pool under it, a glint runs across it and two
## sparkles take turns on its corners. Taken, it flies to the bay of the module it upgrades
## (fly_to, FLY seconds, a cyan trail), bursts there and calls back; with nothing to upgrade it
## just bursts (burst). Under reduce_flashing: no pop, no glint, no sparkles, no flight (the game
## upgrades at once). Presentation only: the game owns the spot, the reach, the draw and the take.
## M113.6: on the floor it wears a small "V1.0" plate (a core raises a prototype to 1.0, no
## further); `grey` (the game sets it: no prototype slotted) it lies grey and dark, no glint, and
## its plate reads what it pays instead ("+75").

const ARC := 0.45
const BOUNCE := 0.16
const FLY := 0.45
const BURST := 0.25

var from := Vector2.ZERO     ## where it pops out from, relative to this node (ZERO: just there)
var time_shift := 0          ## msec (tests)
var _t0 := 0
var _fly_t0 := -1            ## msec the flight began (-1: on the floor)
var _fly_to := Vector2.ZERO  ## the bay, relative to this node
var _fly_start := Vector2.ZERO
var _arrive := Callable()
var _burst_t0 := -1          ## msec the burst began (-1: none)
var grey := false            ## M113.6: nothing it can raise: spent look, its plate the bits


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 6
	_t0 = _now()


func _now() -> int:
	return Time.get_ticks_msec() + time_shift


func since() -> float:
	return (_now() - _t0) / 1000.0


func landed() -> bool:
	return from == Vector2.ZERO or since() >= ARC or SaveGame.reduce_flashing()


## True while it flies to the tower.
func flying() -> bool:
	return _fly_t0 >= 0 and _burst_t0 < 0


## Taken: it flies to `target` (art px of the frame) and calls `arrive` there.
func fly_to(target: Vector2, arrive: Callable) -> void:
	_fly_start = Vector2(0, -12)
	_fly_to = target - position
	_arrive = arrive
	_fly_t0 = _now()
	z_index = 45   # over the tower's art and the room


## Nothing to upgrade: a short burst where it lies, then it goes.
func burst() -> void:
	_burst_t0 = _now()
	if SaveGame.reduce_flashing():
		queue_free()


## Where it is in flight (relative to this node): an arc up and over to the bay.
func fly_pos(u: float) -> Vector2:
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	return _fly_start.lerp(_fly_to, e) - Vector2(0, sin(u * PI) * 40.0)


func _process(_delta: float) -> void:
	if _fly_t0 >= 0 and _burst_t0 < 0 and (_now() - _fly_t0) / 1000.0 >= FLY:
		position += _fly_to
		_fly_start = Vector2.ZERO
		_burst_t0 = _now()
		if _arrive.is_valid():
			_arrive.call()
	if _burst_t0 >= 0 and (_now() - _burst_t0) / 1000.0 >= BURST:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := int(_now() / 125.0)
	var plain := SaveGame.reduce_flashing()
	var f := 0 if plain or grey else (k >> 1) % 4
	var spent := grey
	var tex := KitArt.tex_of("core|%d|%d" % [f, int(spent)], func() -> KitBuf: return KitMods.core_item(f, spent).outlined(KitArt.ink()))
	var size := tex.get_size()
	var cy := KitArt.ramp("cyan")
	if _burst_t0 >= 0:
		# A ring of cyan and white sparks opening where it ends.
		var u := clampf((_now() - _burst_t0) / 1000.0 / BURST, 0.0, 1.0)
		var at := Vector2(0, -12) if _fly_t0 < 0 else Vector2.ZERO
		for i in 8:
			var d := Vector2.from_angle(i * TAU / 8.0) * (4.0 + u * 12.0)
			draw_rect(Rect2((at + d).round(), Vector2(2, 2) if u < 0.5 else Vector2(1, 1)), Color.WHITE if i % 2 == 0 else cy[3])
		return
	if flying():
		var u := clampf((_now() - _fly_t0) / 1000.0 / FLY, 0.0, 1.0)
		for s in range(1, 6):
			var back := fly_pos(maxf(0.0, u - s * 0.05))
			draw_rect(Rect2(back.round(), Vector2(2, 2) if s < 3 else Vector2(1, 1)), Color.WHITE if s == 1 else cy[3])
		draw_texture(tex, (fly_pos(u) - size / 2.0).round())
		return
	if not landed():
		var v := since() / ARC
		var p := from.lerp(Vector2(0, -size.y - 4), v) + Vector2(0, -sin(v * PI) * 24.0)
		draw_texture(tex, (p - Vector2(size.x / 2.0, 0)).round())
		return
	var after := since() - ARC
	var hop := 0.0
	if from != Vector2.ZERO and after < BOUNCE and not plain:
		hop = roundf(sin(after / BOUNCE * PI) * 4.0)
	var bob := 0 if plain or grey else ([0, 1, 2, 2, 2, 1, 0, 0][k % 8] as int)
	# A light pool on the floor under it (its own colour, pulsing with the heart).
	var shadow := KitArt.shadow_tex(16 - bob * 2, 4)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -2))
	# M113.6: its plate under it: the cap ("V1.0"), or the bits a spent core pays.
	var label := "+%d" % Tuning.card_core_bits if grey else "V1.0"
	var tag := KitArt.tex_of("core_tag|%s|%d" % [label, int(spent)], func() -> KitBuf: return KitMods.core_tag(label, spent))
	draw_texture(tag, Vector2(-roundf(tag.get_width() / 2.0), 3))
	if not plain and not grey:
		var glow := KitArt.alpha(cy[3], 0.25 + 0.1 * float(f % 2))
		draw_rect(Rect2(-7 + bob, -1, 14 - bob * 2, 2), glow)
		draw_rect(Rect2(-4 + bob, 1, 8 - bob * 2, 1), glow)
	var top := -size.y - 4 - bob - hop
	var at := Vector2(-size.x / 2.0, top).round()
	draw_texture(tex, at)
	if plain or grey:
		return
	# A glint runs across it every 1.5 s.
	var g := posmod(_now(), 1500) / 1500.0
	if g < 0.25:
		var gx := roundf(lerpf(-2.0, size.x + 2.0, g / 0.25))
		for j in int(size.y):
			var px := gx + (size.y - j) / 3.0
			if px >= 1.0 and px < size.x - 1.0:
				draw_rect(Rect2(at + Vector2(roundf(px), j), Vector2(1, 1)), Color(1, 1, 1, 0.75))
	# Two sparkles take turns on its corners.
	if k % 6 < 4:
		for q: Array in [[0.0, 1.0, 0], [size.x - 1.0, size.y - 4.0, 1]]:
			if (k / 2 + int(q[2])) % 2 == 0:
				var sp := at + Vector2(q[0], q[1])
				draw_rect(Rect2(sp + Vector2(-2, 0), Vector2(5, 1)), Color.WHITE)
				draw_rect(Rect2(sp + Vector2(0, -2), Vector2(1, 5)), Color.WHITE)
