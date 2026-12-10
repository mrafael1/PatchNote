class_name RevertEvent
extends StageEvent
## M112a REVERT (v21 stages_design.md 5, scene 12): in a stage 6 REVERT room while its fight
## lasts, every Tuning.source_revert_every seconds (the first Tuning.source_revert_first into the
## fight) WALL BARs fill on all four walls for Tuning.source_revert_bar, then every enemy snaps
## back to where it stood Tuning.source_revert_back seconds before the snap. Their HP and the
## player's position do not change; shots fly on. While the bars fill, each enemy's landing spot
## shows as a see-through copy tied to it by a dotted line.
## An enemy never lands inside a wall, a block, a prop or a shut door, nor within
## Tuning.source_revert_clear (plus its half width) of the player: the spots it stood on after
## that one are tried in order, oldest first, and if none is free it stays where it is. A body
## that follows another (`no_revert`: an INFINITE LOOP's bug on its ring) and the player's allies
## are left alone. The event holds while Slow motion holds the world. Fixed timings, no draws,
## nothing in RunState.rules. Under reduce_flashing nothing runs.

enum Rev { CALM, BAR }

signal reverted(moved: int)

const TRAIL := &"revert_trail"       ## an enemy's spots, one a physics frame, newest last (a PackedVector2Array meta)
const AFTER_S := 0.35                ## the lines of a snap stay this long

var state: Rev = Rev.CALM
var left := 0.0                      ## seconds left of the calm or of the bars
var reverts := 0                     ## snaps made (tests)
var moved := 0                       ## bodies the last snap moved (tests)
var plan: Array[Dictionary] = []     ## [{at, to, look, flat}] while the bars fill: where each enemy will land
var _after: Array[Dictionary] = []   ## [{from, to}] the last snap's moves, for AFTER_S
var _after_left := 0.0


func _ready() -> void:
	super()
	add_to_group(&"revert_event")
	left = Tuning.source_revert_first


func _exit_tree() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.has_meta(TRAIL):
			e.remove_meta(TRAIL)


static func keep() -> int:
	return maxi(1, ceili(Tuning.source_revert_back * Engine.physics_ticks_per_second))


## The enemies REVERT moves, in tree order.
func bodies() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion() or n.has_meta(&"card_ally") or n.get(&"no_revert") == true:
			continue
		out.append(n)
	return out


static func trail_of(n: Node2D) -> PackedVector2Array:
	return n.get_meta(TRAIL) if n.has_meta(TRAIL) else PackedVector2Array()


## Where `n` lands if the snap comes `ahead` seconds from now: the spot it stood on
## Tuning.source_revert_back before that, or the first free one after it (its own if none).
func target(n: Node2D, ahead := 0.0) -> Vector2:
	var t := trail_of(n)
	if t.is_empty():
		return n.global_position
	var from := clampi(t.size() - 1 - (keep() - 1 - roundi(ahead * Engine.physics_ticks_per_second)), 0, t.size() - 1)
	var half: Variant = n.get(&"half_width")
	var spot := SourceFoe.safe_spot(n, Array(t.slice(from)), Tuning.source_revert_clear + (float(half) if half != null else 15.0))
	return spot if spot != Vector2.INF else n.global_position


func _physics_process(delta: float) -> void:
	_after_left = maxf(0.0, _after_left - delta)
	if held():
		return
	for n in bodies():
		var t := trail_of(n)
		t.append(n.global_position)
		if t.size() > keep():
			t = t.slice(t.size() - keep())
		n.set_meta(TRAIL, t)
	left -= delta
	match state:
		Rev.CALM:
			if left <= 0.0:
				state = Rev.BAR
				left = Tuning.source_revert_bar
		Rev.BAR:
			plan.clear()
			for n in bodies():
				plan.append({"at": n.global_position, "to": target(n, maxf(0.0, left)), "look": CardFoes.look_of(n), "flat": n.get(&"kit_flat") == true})
			if left <= 0.0:
				plan.clear()
				snap()
				state = Rev.CALM
				left = Tuning.source_revert_every


## Every enemy goes back now. Returns how many moved.
func snap() -> int:
	moved = 0
	_after.clear()
	for n in bodies():
		var to := target(n)
		if to.distance_to(n.global_position) < 1.0:
			continue
		_after.append({"from": n.global_position, "to": to})
		n.global_position = to
		if n is CharacterBody2D:
			(n as CharacterBody2D).velocity = Vector2.ZERO
		var m := Component.find(n, Mover) as Mover
		if m != null:
			m.stop()
		moved += 1
	_after_left = AFTER_S
	reverts += 1
	reverted.emit(moved)
	return moved


## 0..1: how far the bars have filled.
func bar_u() -> float:
	return clampf(1.0 - left / maxf(Tuning.source_revert_bar, 0.001), 0.0, 1.0) if state == Rev.BAR else 0.0


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var fr := StageRoom.floor_rect()
	var hot := state == Rev.BAR
	var label := "REVERT %d S" % roundi(Tuning.source_revert_back) if hot else "REVERT"
	var pt := KitArt.tex_of("raster_plate|%s|%d" % [label, 2 if hot else 0], func() -> KitBuf: return KitRaster.plate(label, 2 if hot else 0))
	draw_texture_rect(pt, Rect2(Vector2(fr.position.x + 6.0 * PX, fr.position.y + 4.0 * PX), pt.get_size() * PX), false)   # the top-left corner: clear of every door's plate
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 8.0)
	if hot:
		var u := bar_u()
		draw_wall_bar(bar_rect("n", fr.position.x, fr.end.x), u)
		draw_wall_bar(bar_rect("s", fr.position.x, fr.end.x), u)
		draw_wall_bar(bar_rect("w", fr.position.y, fr.end.y), u)
		draw_wall_bar(bar_rect("e", fr.position.y, fr.end.y), u)
		# Where each one lands: a see-through copy, a dotted line to it, a small bar under it.
		for m in plan:
			var to: Vector2 = m["to"]
			if to.distance_to(m["at"]) < 24.0:
				continue
			_dots(m["at"], to, KitArt.c("bone", 4), k)
			var look := String(m["look"])
			if KitArt.frames(look) > 0:
				var gt := KitArt.tex_of("raster_holo|%s|0|70" % look, func() -> KitBuf: return KitRaster.holo(KitArt.sprite(look, 0), 0.7))
				var gs := gt.get_size() * PX
				var flat := bool(m["flat"])
				draw_texture_rect(gt, Rect2(Vector2(roundf(to.x - gs.x / 2.0), roundf(to.y - gs.y / 2.0) if flat else roundf(to.y + 15.0 - gs.y + PX)), gs), false)
			draw_rect(Rect2((to + Vector2(-4.0 * PX, 18.0)).round(), Vector2(8.0, 1.0) * PX), KitArt.c("bone", 4))
	elif _after_left > 0.0 and not calm:
		var a := _after_left / AFTER_S
		for m in _after:
			_dots(m["from"], m["to"], KitArt.alpha(KitArt.c("bone", 4), a), k)


## A dotted line: one art px on, three off.
func _dots(from: Vector2, to: Vector2, col: Color, k: int) -> void:
	var d := from.distance_to(to)
	var n := int(d / (4.0 * PX))
	var dir := (to - from) / maxf(d, 0.001)
	for i in n:
		draw_rect(Rect2((from + dir * ((i + (k % 4) * 0.25) * 4.0 * PX)).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), col)
