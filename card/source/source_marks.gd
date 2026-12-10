class_name SourceMarks
extends Node2D
## M112a (v21 stages_design.md 5): what stage 6 shows on the floor, under the bodies, to
## everybody: the INFINITE LOOP's ring (a dotted cyan circle its bugs ride), the TODO's compile
## bar, the MERGE CONFLICT's lost half (a dim striped copy where it fell and the red bar of its
## way back), the puff of a shot a NULL erased; and the editor's caret, blinking at the end of a
## code line in every room of THE SOURCE (steady under reduce_flashing). (Their SPOTs and LANEs
## are HeapMarks'.) It finds nothing before stage 6. Under reduce_flashing nothing runs or
## blinks. Presentation only.

const PX := 3.0


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"source_marks")


func _process(_delta: float) -> void:
	queue_redraw()


## Where the caret stands now (world px, its top-left); Vector2.INF: no caret (not THE SOURCE,
## the armory).
func caret_at() -> Vector2:
	var g := KernelFoe.game_of()
	if g == null or g.stage == null or g.stage.biome != "source" or g.terminal == null or g.terminal.is_open:
		return Vector2.INF
	var spot := KitSource.caret_spot(StageRoom.cols, StageRoom.rows, g.room().salt)
	return Vector2(spot) * PX if spot.x >= 0 else Vector2.INF


## True while the caret is lit (it blinks twice a second; always under reduce_flashing).
static func caret_lit() -> bool:
	return SaveGame.reduce_flashing() or int(RunState.real_time() * 4.0) % 2 == 0


func _draw() -> void:
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 8.0)
	var ca := caret_at()
	if ca != Vector2.INF and caret_lit():
		var ct := KitArt.tex_of("source_caret", func() -> KitBuf: return KitSource.caret())
		draw_texture_rect(ct, Rect2(ca, ct.get_size() * PX), false)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion() or not n.has_method(&"source_marks"):
			continue
		for m: Dictionary in n.call(&"source_marks"):
			match String(m["kind"]):
				"ring":
					var r := float(m["r"])
					var dots := 48
					for i in dots:
						if (i + k) % 3 == 0:
							continue
						var a := TAU * i / dots
						draw_rect(Rect2(((m["at"] as Vector2) + Vector2(cos(a), sin(a)) * r).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), KitArt.c("cyan", 2))
				"bar":
					_bar(m["at"], float(m["u"]), KitArt.c("bone", 3), 16.0)
				"half":
					var flip := bool(m["flip"])
					var ht := KitArt.tex_of("source_lost_half|%d" % int(flip), func() -> KitBuf: return KitSource.lost_half(flip))
					var hs := ht.get_size() * PX
					var at: Vector2 = m["at"]
					draw_texture_rect(ht, Rect2(Vector2(roundf(at.x - hs.x / 2.0), roundf(at.y + 28.0 - hs.y + PX)), hs), false, Color(1, 1, 1, 0.8))
					_bar(at + Vector2(0, 40), float(m["u"]), KitArt.c("red", 3), 10.0)
				"pop":
					var u := float(m["u"])
					var s := (2.0 + 3.0 * u) * PX
					var p: Vector2 = m["at"]
					for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
						draw_rect(Rect2((p + q * s).round() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), KitArt.alpha(KitArt.WHITE, 1.0 - u))


## A small bar centred on `at`: `w` art px wide, `u` (0..1) of it in `col` on ink.
func _bar(at: Vector2, u: float, col: Color, w: float) -> void:
	var size := Vector2(w, 2.0) * PX
	var tl := (at - size / 2.0).round()
	draw_rect(Rect2(tl - Vector2(PX, PX), size + Vector2(PX, PX) * 2.0), KitArt.ink())
	draw_rect(Rect2(tl, size), KitArt.c("ink", 2))
	draw_rect(Rect2(tl, Vector2(roundf(size.x * clampf(u, 0.0, 1.0) / PX) * PX, size.y)), col)
