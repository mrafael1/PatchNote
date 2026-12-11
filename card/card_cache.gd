class_name CardCache
extends StaticBody2D
## M73 (the Locked room module): the data cache a sealed room leaves when it is beaten. It
## drops in with a small bounce (DROP seconds; not under reduce_flashing), waits closed with a
## glint now and then, and stands open once it was opened. Presentation and its flags: the
## module owns the reward.
## M74: it is solid, like a wall (the player and shots stop on it: Tuning.card_cache_size), and
## opens with the interact key from beside it: the E key cap pops over it while the player is
## close (`near`, set by the module), as over a module chip.

const DROP := 0.3
const PX := 3.0

var fresh := false            ## it just appeared (false: it was waiting in this room)
var open := false
var near := false             ## the player is close enough to open it (the key cap shows)
var time_shift := 0           ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t0 = Time.get_ticks_msec()
	collision_layer = Tuning.LAYER_WORLD
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Tuning.card_cache_size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, 27.0 - Tuning.card_cache_size.y / 2.0)   # its foot on the floor line
	add_child(cs)


## Its body in the room (world px).
func rect() -> Rect2:
	return Rect2(position + Vector2(-Tuning.card_cache_size.x / 2.0, 27.0 - Tuning.card_cache_size.y), Tuning.card_cache_size)


## True while the E key cap is drawn over it.
func cap_shown() -> bool:
	return near and not open and ready()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## True once it stands on the floor (it cannot be opened in the air).
func ready() -> bool:
	return not fresh or since() >= DROP or SaveGame.reduce_flashing()


func open_now() -> void:
	open = true
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var tex := KitArt.tex("cache", 1 if open else 0)
	var size := tex.get_size() * PX
	var lift := 0.0
	if not ready():
		var u := since() / DROP
		lift = roundf((1.0 - u) * (1.0 - u) * 14.0) * PX
	elif fresh and since() < DROP + 0.12 and not SaveGame.reduce_flashing():
		lift = -PX   # it lands 1 px low, then settles
	var shadow := KitArt.shadow_tex(20, 5)
	var ss := shadow.get_size() * PX
	draw_texture_rect(shadow, Rect2(Vector2(-roundf(ss.x / 2.0), 24.0 - roundf(ss.y / 2.0)), ss), false)
	var at := Vector2(-roundf(size.x / 2.0), 27.0 - size.y - lift)
	draw_texture_rect(tex, Rect2(at, size), false)
	var k := int(Time.get_ticks_msec() / 125.0) % 14
	if not open and ready() and k < 3 and not SaveGame.reduce_flashing():
		draw_texture_rect(KitArt.tex("fx_glint", k), Rect2(at + Vector2(size.x - 4.0 * PX, -2.0 * PX), Vector2(5, 5) * PX), false)
	if cap_shown():
		var lit := int(Time.get_ticks_msec() / 125.0) % 4 < 2
		var cap := KitArt.tex_of("keycap|%s|%d" % [KitCard.use_key, int(lit)], func() -> KitBuf: return KitCard.key_buf(KitCard.use_key, lit))
		var cs := cap.get_size() * PX
		draw_texture_rect(cap, Rect2(Vector2(-roundf(cs.x / 2.0), at.y - cs.y - 2.0 * PX), cs), false)
