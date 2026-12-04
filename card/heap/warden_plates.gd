class_name WardenPlates
extends Node2D
## M79b: the Warden's ring of cyan memory plates, drawn round its core (its own child, so it
## moves with it). Each plate is a row of 2 x 2 art-px cells on the 3 px grid (no rotated
## sprite), ink first then the cyan ramp, its outer edge lit; a stopped shot shows a cyan spark
## for 0.1 s on the plate it hit (white under the normal setting, cyan only under
## reduce_flashing). A cracked ring has one plate less. Presentation only.

const PX := 3.0
const SPARK_MS := 100

var warden: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 1


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(warden):
		return
	var cy := KitArt.ramp("cyan")
	var plates := int(warden.get(&"plates"))
	var angle := float(warden.get(&"angle"))
	var half_gap := float(warden.call(&"half_gap"))
	var r := Tuning.heap_warden_radius
	for i in plates:
		var mid := angle + TAU * i / plates
		var half := PI / plates - half_gap
		var steps := maxi(3, int(half * 2.0 * r / (2.0 * PX)))
		for layer in 3:
			for s in steps + 1:
				var a := mid - half + half * 2.0 * s / steps
				var rr := r + layer * 2.0 * PX
				var p := (Vector2.from_angle(a) * rr / PX).round() * PX
				draw_rect(Rect2(p - Vector2(PX * 1.5, PX * 1.5), Vector2(PX * 3.0, PX * 3.0)), KitArt.ink())
		for layer in 3:
			for s in steps + 1:
				var a2 := mid - half + half * 2.0 * s / steps
				var rr2 := r + layer * 2.0 * PX
				var q := (Vector2.from_angle(a2) * rr2 / PX).round() * PX
				var col: Color = cy[4] if layer == 2 else (cy[3] if layer == 1 else cy[2])
				if s == 0 or s == steps:
					col = cy[1]
				draw_rect(Rect2(q - Vector2(PX, PX), Vector2(PX * 2.0, PX * 2.0)), col)
		# A cell LED in each plate's middle.
		var led := (Vector2.from_angle(mid) * (r + PX) / PX).round() * PX
		draw_rect(Rect2(led - Vector2(PX * 0.5, PX * 0.5), Vector2(PX, PX)), cy[4])
	var since := Time.get_ticks_msec() - int(warden.get(&"spark_ms"))
	if float(warden.get(&"spark_at")) > -10.0 and since < SPARK_MS and int(warden.get(&"spark_ms")) > 0:
		var sp := (Vector2.from_angle(float(warden.get(&"spark_at"))) * (r + PX) / PX).round() * PX
		var c: Color = cy[4] if SaveGame.reduce_flashing() else KitArt.WHITE
		draw_rect(Rect2(sp + Vector2(-PX * 2.0, -PX * 0.5), Vector2(PX * 4.0, PX)), c)
		draw_rect(Rect2(sp + Vector2(-PX * 0.5, -PX * 2.0), Vector2(PX, PX * 4.0)), c)
