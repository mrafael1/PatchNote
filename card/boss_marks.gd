class_name BossMarks
extends Node2D
## M71c (PLAN 0.16.9): what the boss's attacks show on the floor to everybody, with or without
## the Anticipation module: the lane of a rush about to start, the spots its bugs will land on,
## the corrupt zones (a rim and a rising crackle of bad pixels while they are telegraphed, a
## full flicker while they burn). Whole art pixels. These are the attacks' tells, so they stay
## under reduce_flashing; only their blinking stops. Reads the boss; never writes it.

const PX := 3.0
const CELL := 4          ## a zone's pixel block, art px

var boss: CardBoss


func _ready() -> void:
	z_index = -5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	queue_redraw()


## What is drawn now: {lane, spots, zones} counts (tests).
func shown() -> Dictionary:
	if not is_instance_valid(boss):
		return {"lane": 0, "spots": 0, "zones": 0}
	return {"lane": int(boss.lane.size() == 2), "spots": boss.spots.size(), "zones": boss.zones.size()}


func _draw() -> void:
	if not is_instance_valid(boss):
		return
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 12.0)
	var cols := KitStage.zone_colors()
	if boss.lane.size() == 2:
		var from: Vector2 = boss.lane[0]
		var to: Vector2 = boss.lane[1]
		var dir := (to - from).normalized()
		var side := dir.orthogonal() * (CardBoss.HALF.y * 0.9)
		draw_colored_polygon(PackedVector2Array([from + side, to + side, to - side, from - side]), KitStage.lane_color(boss.tell_progress()))
		var n := int(from.distance_to(to) / (8.0 * PX))
		for i in n:
			if (i + k) % 2 == 0:
				for s: float in [-1.0, 1.0]:
					draw_rect(Rect2((from + dir * (i * 8.0 * PX) + side * s).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), KitCard.tell_color())
	for p in boss.spots:
		var r := 30.0 - (k % 2) * PX
		draw_circle(p, r, KitArt.alpha(cols[3], 0.3))
		for i in 16:
			var a := TAU * i / 16.0
			draw_rect(Rect2((p + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), cols[0])
		draw_rect(Rect2(p.round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), cols[2])
	for z in boss.zones:
		_zone(z, k, cols)


func _zone(z: Dictionary, k: int, cols: Array) -> void:
	var at: Vector2 = (z["at"] as Vector2).round()
	var r := Tuning.card_boss_zone_radius
	var burning := CardBoss.zone_burning(z)
	var u := clampf(float(z["age"]) / maxf(float(z["tell"]), 0.001), 0.0, 1.0)
	var cells := int(r / (CELL * PX))
	var seed_n := int(at.x) * 31 + int(at.y)
	if burning:
		draw_circle(at, r, cols[3])
	else:
		draw_circle(at, r, KitArt.alpha(cols[3], 0.12 + 0.3 * u))   # it fills as the tell runs out
	for j in range(-cells, cells + 1):
		for i in range(-cells, cells + 1):
			var c := Vector2(i, j) * CELL * PX
			if c.length() > r - CELL * PX * 0.5:
				continue
			var h := KitArt.hash3(i + seed_n, j, k / (1 if burning else 2))
			if burning:
				if h % 100 < 55:
					draw_rect(Rect2(at + c - Vector2(CELL, CELL) * PX / 2.0, Vector2(CELL, CELL) * PX), KitStage.glitch_color(h >> 8))
			elif h % 100 < int(6.0 + 34.0 * u * u):
				draw_rect(Rect2(at + c - Vector2(CELL, CELL) * PX / 2.0, Vector2(CELL, CELL) * PX), cols[1])
	# The rim: dashes that close up as the tell runs out.
	var steps := 48
	for i in steps:
		if burning or (i + k) % 3 != 0 or u > 0.75:
			var a := TAU * i / steps
			draw_rect(Rect2((at + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), cols[2] if burning else cols[0])
