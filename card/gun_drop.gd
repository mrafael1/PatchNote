class_name GunDrop
extends Node2D
## M74f (Locked room overclocked): the weapon the cache gives, lying on the floor beside it (art
## px; its origin is its spot). It pops out of the cache (ARC seconds), lands, bobs over a
## shadow with a glint now and then, and shows the E key cap while the player is close. Taken,
## it rises and fades (GONE seconds). Hidden while the armory is open. Presentation only: the
## module owns the gun, the reach and the take.

const ARC := 0.35
const GONE := 0.25

var game: CardGame
var gun := ""
var look := ""               ## M77c: the drawing ("<id>@evo" an evolved gun; "": the id's)
var armory := false          ## M77c: it lies on the armory's floor (shown only while it is open)
var from := Vector2.ZERO     ## where it pops out from, relative to this node (ZERO: it is just there)
var near := false
var taken := false
var time_shift := 0          ## msec (tests)
var _t0 := 0
var _taken_at := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 5
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


func landed() -> bool:
	return from == Vector2.ZERO or since() >= ARC or SaveGame.reduce_flashing()


func cap_shown() -> bool:
	return near and landed() and not taken


## It was taken: a short rise, then it goes.
func take() -> void:
	if taken:
		return
	taken = true
	_taken_at = Time.get_ticks_msec() + time_shift
	if SaveGame.reduce_flashing():
		queue_free()


func _process(_delta: float) -> void:
	if taken and (Time.get_ticks_msec() + time_shift - _taken_at) / 1000.0 >= GONE:
		queue_free()
		return
	queue_redraw()


## M77e (owner playtest 2026-12-04): the gun's colour of outline: ink for a common one, its
## rarity's colour for a rarer one (a legendary's steps through the prism colours, still under
## reduce_flashing). Replaces M77's rarity plate under the gun.
func edge(k := 0) -> Color:
	var tier := CardGuns.tier(gun)
	if tier <= CardGuns.COMMON:
		return KitArt.ink()
	if tier >= CardGuns.LEGENDARY:
		return KitArt.c("magenta", 3) if SaveGame.reduce_flashing() else [KitArt.c("cyan", 4), Color.WHITE, KitArt.c("magenta", 4)][k % 3]
	return KitArt.c(CardGuns.ramp_of(gun), 3)


## M77e: the drawing on the floor: the gun's small (held) side view, outlined by `edge`.
func floor_tex(k := 0) -> Texture2D:
	var art := look if look != "" else gun
	var col := edge(k)
	return KitArt.tex_of("gunfloor|%s|%s" % [art, col.to_html()], func() -> KitBuf: return KitGuns.floor_gun(art, col))


func _draw() -> void:
	if gun == "" or (game != null and game.terminal != null and game.terminal.is_open != armory):
		return
	var k := int(Time.get_ticks_msec() / 125.0)
	var tex := floor_tex(k)
	var sz := tex.get_size()
	if taken:
		var u := clampf((Time.get_ticks_msec() + time_shift - _taken_at) / 1000.0 / GONE, 0.0, 1.0)
		draw_texture(tex, Vector2(-sz.x / 2.0, -sz.y - 6 - roundf(u * 14.0)).round(), Color(1, 1, 1, 1.0 - u))
		return
	if not landed():
		var v := since() / ARC
		var p := from.lerp(Vector2(0, -sz.y - 6), v) + Vector2(0, -sin(v * PI) * 22.0)
		draw_texture(tex, (p - Vector2(sz.x / 2.0, 0)).round())
		return
	var bob := [0, 1, 2, 2, 2, 1, 0, 0][k % 8] as int
	var shadow := KitArt.shadow_tex(sz.x - 4 - bob * 2, 4)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -2))
	var top := -sz.y - 6 - bob
	draw_texture(tex, Vector2(-sz.x / 2.0, top).round())
	if not SaveGame.reduce_flashing() and k % 12 < 3:
		var gx := Vector2(sz.x / 2.0 - 3.0, top + 1.0).round()
		draw_rect(Rect2(gx + Vector2(-2, 0), Vector2(5, 1)), Color.WHITE)
		draw_rect(Rect2(gx + Vector2(0, -2), Vector2(1, 5)), Color.WHITE)
	if cap_shown():
		var lit := k % 4 < 2
		draw_texture(KitArt.tex_of("keycap|%s|%d" % [KitCard.use_key, int(lit)], func() -> KitBuf: return KitCard.key_buf(KitCard.use_key, lit)), Vector2(-5, top - 15))
