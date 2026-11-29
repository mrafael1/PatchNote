extends Control
## M62b (PLAN v10 0.10.3, the CORNER PLATE HUD style): the view's other corner plates, beside the
## count's (CabinetPlate, top left): the hearts on a plate at the top right, the dash ring (and
## Survival's rounds) on a plate at the bottom right, above Auto's XP bar when it shows. Each is
## the kit's kill plate, 20 art px tall, 6 art px inside the view, as the count's. Drawn only while
## HudStyle puts that piece there (a piece not landed yet is not drawn). A child of the host over
## the view's glass, as the count's plate; presentation only (it reads the frame's snap).

const INSET := 6          ## art px from the view's edges (CabinetLayout.PLATE: 18 design px)
const PAD := 4            ## art px inside the plate, left and right
const MID_R := 5          ## the small dash ring's radius (art px)

var frame: Node   ## the CabinetFrame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func reading() -> Dictionary:
	return frame.snap if frame != null and is_instance_valid(frame) else {}


func _on() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.on) and frame.layout.has("view")


## The hearts plate shows: the style puts the hearts there and HP is live.
func hearts_shown() -> bool:
	return _on() and HudStyle.place(HudStyle.HP) == HudStyle.PLATE_TR \
			and bool(reading().get("hp", {}).get("on", false))


## The dash plate shows: the style puts the dash there and a dash or rounds are live.
func dash_shown() -> bool:
	if not _on() or HudStyle.place(HudStyle.DASH) != HudStyle.PLATE_BR:
		return false
	return bool(reading().get("dash", {}).get("on", false)) or HudKit.rounds_of(reading()).kind != &""


func _hp() -> Dictionary:
	return reading().get("hp", {})


## The hearts plate's rect in this control's px.
func hearts_rect() -> Rect2:
	var a: float = frame.art()
	var w := HudKit.hearts_w(int(_hp().get("max", 0))) + 2 * PAD
	return Rect2(Vector2(size.x - (INSET + w) * a, INSET * a), Vector2(w, HudKit.PLATE_H) * a)


## The dash plate's width in art px: the ring, then the rounds when there are some.
func dash_w() -> int:
	var w := 2 * PAD
	var d: Dictionary = reading().get("dash", {})
	var r := HudKit.rounds_of(reading())
	if bool(d.get("on", false)):
		w += 2 * (MID_R + 1) + 1
	if r.kind != &"":
		w += HudKit.rounds_size(r).x + (3 if bool(d.get("on", false)) else 0)
	return w


## The dash plate's rect: the bottom right, over Auto's XP bar when it shows.
func dash_rect() -> Rect2:
	var a: float = frame.art()
	var w := dash_w()
	var bottom := size.y - INSET * a
	var xp: Variant = frame.get(&"xp")
	if xp != null and is_instance_valid(xp) and (xp as CanvasItem).visible and bool(xp.call(&"shown")):
		bottom = CabinetXp.BAR.position.y * a - 3.0 * a
	return Rect2(Vector2(size.x - (INSET + w) * a, bottom - HudKit.PLATE_H * a), Vector2(w, HudKit.PLATE_H) * a)


func _process(_delta: float) -> void:
	var show := hearts_shown() or dash_shown()
	if visible != show:
		visible = show
	if show:
		queue_redraw()


func _draw() -> void:
	if not _on():
		return
	var a: float = frame.art()
	if hearts_shown():
		var r := hearts_rect()
		HudKit.draw_plate(self, r.position, roundi(r.size.x / a), a)
		var hp := _hp()
		var left := int(hp.get("hp", 0))
		var beat := left > 0 and left <= 2 and int(hp.get("max", 0)) > 2 and not SaveGame.reduce_flashing() \
				and sin(Time.get_ticks_msec() / 110.0) > 0.0
		HudKit.draw_hearts(self, r.position + Vector2(PAD, 6) * a, left, int(hp.get("max", 0)), a, HudKit.MAX_HEARTS, beat)
	if dash_shown():
		var r2 := dash_rect()
		HudKit.draw_plate(self, r2.position, roundi(r2.size.x / a), a)
		var x := float(PAD)
		var d: Dictionary = reading().get("dash", {})
		if bool(d.get("on", false)):
			HudKit.draw_ring(self, r2.position + Vector2(x + MID_R + 1, 9) * a, MID_R, float(d.get("frac", 1.0)),
					bool(d.get("ready", true)), a)
			x += 2 * (MID_R + 1) + 1 + 3
		var rr := HudKit.rounds_of(reading())
		if rr.kind != &"":
			var h := HudKit.rounds_size(rr).y
			HudKit.draw_rounds(self, r2.position + Vector2(x, floorf((HudKit.PLATE_H - 1 - h) * 0.5)) * a, rr, a)
