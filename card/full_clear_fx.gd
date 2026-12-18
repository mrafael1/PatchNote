class_name FullClearFx
extends Node2D
## M160 (owner 2026-12-18): FULL STAGE CLEAR's beat, about 1.5 s, never stopping anything ("light is
## current": the stage lights itself up gold). The minimap's pips light gold by depth and a gold frame
## with a "100%" tag closes round it (ViewHud.full_clear_at, 0-0.45 s); a gold and mint pulse runs
## out over the floor from the player (Pulse, 0.15-0.55 s); this banner drops in at the top of the
## room view, "STAGE 100% CLEAR" over "+XX BITS" (and "+1 HP"), holds and fades (LIFE). The bits fly
## to the counter as ParPop's coins (CardGame.par_fx). Real time. Under reduce_flashing: no drop, no
## pulse, no glint; the banner shows and goes, the map's gold shows at once.
## Presentation only: the pay was made (CardGame.full_clear).

const LIFE := 2.6            ## seconds the banner shows
const DROP := 0.14           ## its drop-in
const FADE := 0.3            ## its fade
const SWEEP := 0.45          ## the glint crossing it, after the drop
const PULSE_AT := 0.15       ## the floor pulse starts...
const PULSE_S := 0.4         ## ...and runs this long
const PULSE_R := 520.0       ## world px it reaches

var bits := 0
var healed := false
var time_shift := 0          ## msec (tests, captures)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 32   # over the combo banner
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## The floor pulse, a world node under the actors (null under reduce_flashing).
static func pulse(world: Node, at: Vector2) -> Node2D:
	if SaveGame.reduce_flashing() or world == null:
		return null
	var p := Pulse.new()
	p.name = "FullClearPulse"
	p.position = at
	world.add_child(p)
	return p


func _process(_delta: float) -> void:
	if since() >= LIFE:
		queue_free()
		return
	queue_redraw()


## The banner: a dark plate, a gold "100%" chip, "STAGE CLEAR" in gold; under it the pay.
static func plate(n: int, heal: bool) -> KitBuf:
	var title := "STAGE CLEAR"
	var pay := "+%d BITS" % n
	var tw := KitArt.text_width("100%") + 4
	var w := maxi(tw + KitArt.text_width(title) + 14, KitArt.text_width(pay) + (KitArt.text_width("+1 HP") + 8 if heal else 0) + 12)
	var h := 26
	var g := KitBuf.new(w, h)
	var gd := KitArt.ramp("gold")
	g.rect(1, 0, w - 2, h, KitArt.ink()).rect(0, 1, w, h - 2, KitArt.ink())
	g.rect(1, 1, w - 2, h - 2, KitArt.c("ink", 1)).rect(1, 1, w - 2, 1, gd[2]).rect(1, h - 2, w - 2, 1, gd[1])
	g.rect(3, 3, tw, 9, gd[2]).rect(3, 3, tw, 1, gd[4])
	KitArt.text(g, "100%", 5, 4, KitArt.ink())
	KitArt.text(g, title, 3 + tw + 5, 4, gd[4])
	var x := (w - KitArt.text_width(pay) - (KitArt.text_width("+1 HP") + 8 if heal else 0)) / 2
	x += KitArt.text(g, pay, x, 14, KitArt.c("mint", 3)) + 8
	if heal:
		KitArt.text(g, "+1 HP", x, 14, KitArt.c("red", 3))
	return g


func _draw() -> void:
	var t := since()
	var calm := SaveGame.reduce_flashing()
	var tex := KitArt.tex_of("full_clear|%d|%d" % [bits, int(healed)], func() -> KitBuf: return plate(bits, healed))
	var a := 1.0 if calm else clampf((LIFE - t) / FADE, 0.0, 1.0)
	var dy := 0.0 if calm else -roundf((1.0 - clampf(t / DROP, 0.0, 1.0)) * 12.0)
	var px := -roundf(tex.get_width() / 2.0)
	draw_texture(tex, Vector2(px, dy), Color(1, 1, 1, a))
	if calm:
		return
	var k := (t - DROP) / SWEEP
	if k >= 0.0 and k < 1.0:
		var gx := px + roundf(k * (tex.get_width() + 8.0)) - 8.0
		for j in range(2, tex.get_height() - 2):
			var x := gx + float((tex.get_height() - j) / 3)
			if x >= px + 2.0 and x <= px + tex.get_width() - 5.0:
				draw_rect(Rect2(x, dy + j, 3, 1), Color(1, 1, 1, 0.3 * a))


## The floor pulse: a dithered ring, gold at its front and mint behind, running out from the player.
class Pulse extends Node2D:
	const PX := 3.0
	var _t0 := 0

	func _ready() -> void:
		z_index = -2
		_t0 = Time.get_ticks_msec()

	func _process(_delta: float) -> void:
		if (Time.get_ticks_msec() - _t0) / 1000.0 >= PULSE_AT + PULSE_S:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k := ((Time.get_ticks_msec() - _t0) / 1000.0 - PULSE_AT) / PULSE_S
		if k < 0.0 or k >= 1.0:
			return
		var r := PULSE_R * (1.0 - pow(1.0 - k, 2.0))
		var a := 1.0 - k
		var fr := StageRoom.floor_rect()
		for band in 3:
			var rr := r - band * 2.0 * PX
			if rr <= 0.0:
				continue
			var n := int(TAU * rr / PX)
			var col := KitArt.alpha(KitArt.c("gold", 4) if band == 0 else (KitArt.c("gold", 2) if band == 1 else KitArt.c("mint", 2)), a * [1.0, 0.8, 0.5][band])
			for i in n:
				if band == 2 and i % 2 == 1:
					continue   # the mint wake behind it, dithered
				var p := ((global_position + Vector2.from_angle(TAU * i / n) * rr) / PX).floor() * PX
				if fr.has_point(p):
					draw_rect(Rect2(p - global_position, Vector2(PX, PX)), col)
