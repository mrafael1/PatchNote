class_name TeamMonster
extends Node2D
## M109 (the Trainer module): one monster of the team in the room: a captured enemy in the team's
## mint, a dashed ring at its feet, its HP pips and its level over its head. Asleep (fallen): grey,
## lying still, a "z" over it. Not an entity: it is in no group, so it never counts as an enemy
## (a room clears without it), no gun aims at it and no enemy hunts it. mod_trainer.gd moves it
## and makes it fight; this node only draws what the module wrote. Presentation only.

const PX := 3.0
const BIG := 1.5            ## a level-5 monster of an overclocked Trainer is drawn this much bigger
const GROUND := 15.0
const FLASH := 0.09

var look := "beetle"
var lv := 1
var hp := 3
var max_hp := 3
var asleep := false
var big := false
var pack := 1               ## M129 HIVE MIND: the bodies in it (2 and up: drawn big)
var frenzy := false         ## ALPHA: two orange chevrons over it
var flip := false
var strike := 0.0           ## seconds left of its attack frame (the kit's tell frame)
var charge_dir := Vector2.ZERO   ## M132.1 STAMPEDE: the way it charges now (ZERO: not charging): speed lines behind it
var _flash := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 1


## It took a hit: a white frame (none under reduce_flashing).
func hurt() -> void:
	if not SaveGame.reduce_flashing():
		_flash = FLASH


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	strike = maxf(0.0, strike - delta)
	queue_redraw()


func _frame() -> int:
	if asleep:
		return 0
	if strike > 0.0 and KitArt.frames(look) > 2:
		return 2
	return KitActor.tick() % 2


## M132.1: three speed lines streaming behind a charging monster (mint, pixel thick, fading), the
## middle one longest. Lines, not a flash: drawn under reduce_flashing too.
func _speed_lines(s: float, size: Vector2) -> void:
	var back := -charge_dir.normalized()
	var perp := charge_dir.normalized().orthogonal()
	var mid := Vector2(0, GROUND - size.y / 2.0)
	var r := KitArt.ramp("mint")
	for j in 3:
		var off := mid + perp * (j - 1) * 4.0 * s + back * size.x * 0.35
		var n := 7 if j == 1 else 4
		for p in n:
			var c: Color = r[4] if p < 2 else (r[3] if p < 4 else r[2])
			c.a = 1.0 - float(p) / n * 0.7
			var at := (off + back * p * 2.0 * s).round()
			draw_rect(Rect2(at - Vector2(s, s) / 2.0, Vector2(s * 2.0, s)), c)


func _draw() -> void:
	var large := big or pack > 1   # M129: a pack monster is drawn big too
	var s := PX * (BIG if large else 1.0)
	var f := _frame()
	var lk := look
	var fl := flip
	var grey := asleep
	var white := _flash > 0.0
	var tex := KitArt.tex_of("team|%s|%d|%d|%d|%d" % [lk, f, int(fl), int(grey), int(white)], func() -> KitBuf:
		var b := KitMods4.recolour(KitArt.sprite(lk, f, false, fl), "grey" if grey else "mint")
		return b.flashed() if white else b)
	var size := tex.get_size() * s
	var at := Vector2(-roundf(size.x / 2.0), GROUND - size.y + s)
	# The ring at its feet (a sleeper has none).
	var rx := roundi(tex.get_width() * (BIG if large else 1.0) * 0.55)
	if not asleep:
		var rf := (KitActor.tick() >> 1) % 2
		var rt := KitArt.tex_of("teamring|%d|%d" % [rx, rf], func() -> KitBuf: return KitMods4.dash_ring(rx, maxi(2, rx / 3), rf))
		var rs := rt.get_size() * PX
		draw_texture_rect(rt, Rect2(Vector2(-roundf(rs.x / 2.0), GROUND - roundf(rs.y / 2.0)), rs), false)
	if charge_dir != Vector2.ZERO and not asleep:
		_speed_lines(s, size)
	draw_texture_rect(tex, Rect2(at, size), false, Color(1, 1, 1, 0.8) if asleep else Color.WHITE)
	var top := at.y
	if asleep:
		var zf := (KitActor.tick() >> 2) % 2
		var zt := KitArt.tex_of("teamz|%d" % zf, func() -> KitBuf: return KitMods4.sleep_z(zf))
		draw_texture_rect(zt, Rect2(Vector2(size.x / 2.0 - PX, top - zt.get_height() * PX), zt.get_size() * PX), false)
		return
	var h := hp
	var mh := max_hp
	var l := lv
	var bt := KitArt.tex_of("teambar|%d|%d|%d" % [h, mh, l], func() -> KitBuf: return KitMods4.monster_bar(h, mh, l))
	var bs := bt.get_size() * 2.0   # smaller than the body's pixels, as a carrier's chip is
	top -= bs.y + PX
	draw_texture_rect(bt, Rect2(Vector2(-roundf(bs.x / 2.0), top), bs), false)
	if frenzy:
		var ff := KitActor.tick() % 2
		var ft := KitArt.tex_of("teamfrenzy|%d" % ff, func() -> KitBuf: return KitMods4.frenzy_mark(ff))
		var fs := ft.get_size() * PX
		draw_texture_rect(ft, Rect2(Vector2(-roundf(fs.x / 2.0), top - fs.y - PX), fs), false)
