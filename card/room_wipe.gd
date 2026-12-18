class_name RoomWipe
extends Node2D
## M116 (owner 2026-12-10): what covers the room view while a room or a stage is swapped in, in
## place of the plain black fade: the view is dark, then a raster front runs down it and the dark
## retracts bar by bar (BAR art px each, alternate bars to the left and to the right), a bright
## scanline on the front and a lit tip on every bar, in the stage's colour (`ramp`). Art px, its
## origin the room's top-left. Real time (the game feeds `left`). Presentation only.
## reduce_flashing: the old fade (one flat dark rect whose alpha goes down).

const BAR := 6               ## art px a raster bar is high
const SPREAD := 54.0         ## art px between a bar that starts to go and one that is gone
const TIP := 3               ## art px of a bar's lit tip
const RAMPS := {"boot": "mint", "heap": "cyan", "kernel": "violet", "raster": "orange", "network": "lime", "source": "gold", "sandbox": "gold", "cloud": "cyan", "psu": "gold", "bin": "lime"}

var size := Vector2.ZERO
var ramp := "cyan"
var plain := true             ## a room door: the smooth fade (owner 2026-12-10); false: the raster wipe (a teleport's arrival)
var _left := 0.0
var _span := 1.0


## The view goes dark now and clears over `seconds`.
func cover(seconds: float, biome := "", raster := false) -> void:
	plain = not raster
	ramp = String(RAMPS.get(biome, "cyan"))
	_span = maxf(seconds, 0.001)
	_left = _span
	queue_redraw()


func tick(delta: float) -> void:
	if _left <= 0.0:
		return
	_left = maxf(0.0, _left - delta)
	queue_redraw()


## 1 just covered .. 0 gone.
func left() -> float:
	return _left / _span


func _draw() -> void:
	if _left <= 0.0:
		return
	var p := left()
	var k := KitArt.ink()
	if plain or SaveGame.reduce_flashing():
		draw_rect(Rect2(Vector2.ZERO, size), KitArt.alpha(k, p))
		return
	var hue := KitArt.ramp(ramp)
	var front := (1.0 - p) * (size.y + SPREAD)
	var n := ceili(size.y / BAR)
	for i in n:
		var y := i * BAR
		var q := clampf((front - y) / SPREAD, 0.0, 1.0)
		if q >= 1.0:
			continue
		# Whole steps of 8 art px: the bar retracts in jumps, as a raster would.
		var w := ceilf(size.x * (1.0 - q * q) / 8.0) * 8.0
		w = minf(w, size.x)
		var x := 0.0 if i % 2 == 0 else size.x - w
		draw_rect(Rect2(x, y, w, BAR), k)
		if q > 0.0 and w > TIP:
			var tx := x + w - TIP if i % 2 == 0 else x
			draw_rect(Rect2(tx, y, TIP, BAR), hue[2])
			draw_rect(Rect2(tx + (TIP - 1 if i % 2 == 0 else 0), y, 1, BAR), hue[4])
			draw_rect(Rect2(x, y + BAR - 1, w, 1), KitArt.c("ink", 2))
	# The front's scanline, over the dark it is about to open.
	var fy := floorf(front / 2.0) * 2.0
	if fy < size.y:
		draw_rect(Rect2(0, fy, size.x, 1), hue[3])
		draw_rect(Rect2(0, fy + 2, size.x, 1), KitArt.alpha(hue[2], 0.5))
