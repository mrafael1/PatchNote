class_name PortFx
extends Node2D
## M135: what the PORT FORWARDING module (mod_port_forwarding.gd) shows in the room. Each port standing:
## a ring about a tile across (A orange, B cyan; KitMods6.port_tex) with a swirl turning in its mouth,
## and while both stand a faint dotted link between them. PROTOTYPE's last LOW_S seconds the pair
## fades out (no blinking). A forward: a short burst of rays round both mouths (white first; gold
## when an enemy shot went through: a red core) for FLASH_S; none under reduce_flashing. M137.1:
## OVERCLOCKED's carry: a cyan dotted streak from the port walked into to the other, fading over
## CARRY_S; evolved's overcharged shots (x1.5, +1 pierce) are tinted lime while they fly (1.0's
## orange x1.25 tint is gone with the boost).
## Looks only: it reads the module and draws pixels (it tints the boosted shots' modulate); it changes
## no play, draws no RNG.

const FLASH_S := 0.18     ## real seconds a forward's burst shows
const CARRY_S := 0.35     ## ...a carry's streak
const LOW_S := 1.5        ## PROTOTYPE: the pair fades over its last seconds

var port: CardModule


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS   # drawn on a STRATEGY MODE turn too (the tree held)
	z_index = 4
	add_to_group(&"card_port_fx")


func _process(_delta: float) -> void:
	queue_redraw()
	_tint()


## Evolved's overcharged shots: tinted lime (the evolution's colour) while they fly.
func _tint() -> void:
	var c := KitArt.c("lime", 4).lerp(Color.WHITE, 0.25)
	for n in get_tree().get_nodes_in_group(&"player_projectile"):
		var shot := n as Node2D
		if shot != null and shot.has_meta(&"card_port_hot") and shot.modulate != c:
			shot.modulate = c


## One art px (WORLD_PX world px) at art cell `p`.
func _pix(p: Vector2i, c: Color) -> void:
	var px := CardGame.WORLD_PX
	draw_rect(Rect2(Vector2(p) * px, Vector2(px, px)), c)


func _cell(w: Vector2) -> Vector2i:
	return Vector2i((w / CardGame.WORLD_PX).round())


func _draw() -> void:
	if port == null or port.game == null:
		return
	var calm := SaveGame.reduce_flashing()
	var now := RunState.real_time()
	var ports: Array = port.get(&"ports")
	var linked := bool(port.call(&"linked"))
	var alpha := 1.0
	if linked and port.state < CardModule.ONE:
		alpha = clampf(float(port.get(&"life")) / LOW_S, 0.25, 1.0)
	# The link: a faint dotted line between the mouths (every third art px).
	if linked:
		var a := _cell(ports[0] as Vector2)
		var b := _cell(ports[1] as Vector2)
		var r := roundi(Tuning.card_port_radius / CardGame.WORLD_PX) + 2
		var pts := KitBuf.points(a.x, a.y, b.x, b.y)
		var lc: Color = KitArt.c("bone", 3)
		for i in pts.size():
			var q := pts[i]
			if i % 3 != 0 or Vector2(q - a).length() < r or Vector2(q - b).length() < r:
				continue
			lc.a = 0.35 * alpha
			_pix(q, lc)
	# The ports.
	var f := 0 if calm else int(now * 8.0) % 8
	var px := CardGame.WORLD_PX
	for i in 2:
		var at: Vector2 = ports[i]
		if at == Vector2.INF:
			continue
		var slot := i
		var ff := f
		var tex := KitArt.tex_of("m135port|%d|%d" % [slot, ff], func() -> KitBuf: return KitMods6.port_tex(slot, ff))
		var size := tex.get_size() * px
		draw_texture_rect(tex, Rect2(Vector2(_cell(at) - Vector2i(8, 8)) * px, size), false, Color(1, 1, 1, alpha if linked else 0.7))
	# A forward: a burst of rays round both mouths.
	if not calm:
		for fl: Array in port.get(&"flashes"):
			var age := now - float(fl[2])
			if age < 0.0 or age > FLASH_S:
				continue
			var foe := bool(fl[3])
			var hot: Color = Color.WHITE if age < FLASH_S * 0.5 else KitArt.c("gold", 4)
			var reach := roundi(Tuning.card_port_radius / CardGame.WORLD_PX) + 2 + int(age / FLASH_S * 3.0)
			for p: Vector2 in [fl[0] as Vector2, fl[1] as Vector2]:
				var m := _cell(p)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var n := reach - (2 if d.x != 0 and d.y != 0 else 0)
					_pix(m + d * n, hot)
					_pix(m + d * (n + 1), KitArt.c("red", 4) if foe else KitArt.c("gold", 3))
	# OVERCLOCKED: a carry's streak (cyan: the module's own colour; lime is the evolution's).
	var lc2: Array = port.get(&"last_carry")
	if lc2.size() == 3:
		var age2 := now - float(lc2[2])
		if age2 >= 0.0 and age2 < CARRY_S:
			var lm := KitArt.ramp("cyan")
			var col: Color = lm[4]
			col.a = 1.0 - age2 / CARRY_S
			var a2 := _cell(lc2[0] as Vector2)
			var b2 := _cell(lc2[1] as Vector2)
			var pts2 := KitBuf.points(a2.x, a2.y, b2.x, b2.y)
			for i in pts2.size():
				if i % 2 == 0:
					_pix(pts2[i], col)
