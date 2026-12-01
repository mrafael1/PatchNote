class_name CabinetPickups
extends Control
## M48.6f: Survival's pickups going to the dock (PLAN 0.9.2 "On the view"; the mockup's grab
## pops). When the player takes a pickup, its kit icon flashes where the player stands, then
## flies in an arc into its tile in the Survival dock (an ammo crate to CRATES, a battery to the
## battery, ammo to the rounds, a gun to the gun tile), and the tile flashes with a short label
## rising ("+1", "FULL", "+AMMO", the gun's name). Under reduce flashing: no flash and no flight,
## the icon fades out where it was taken and the label fades in place over the tile.
##
## It also counts the batteries taken this session (the dock's "battery: n of 3"), from the
## pickups it hears, and starts again with each new game.
##
## A child of the host over the view's glass (the flights cross from the view to the deck).
## Presentation only: it hears EventBus.pickup_taken, reads the player's position and the
## PathRunner's crate count; nothing is written. No RNG, no Tuning, no rules.

const FLASH := 0.12       ## the icon's flash where it was taken (real seconds)
const FLY := 0.45         ## then its flight to the dock
const FADE := 0.35        ## reduce flashing: the icon's fade in place
const LAND := 0.6         ## the tile's flash and its label
const MAX := 12
const FLASH_LV := 6.0     ## the tile's landing dither at most (of the fx kit's 16 levels)
const C_FLASH := "#fff8ec"
const C_LABEL := "#ffd84a"

var frame: Node           ## the CabinetFrame
var flights: Array = []   ## {icon, from (window px), slot, label, age, fade}
var lands: Array = []     ## {slot, label, age}
var batteries := 0        ## batteries taken in this game
var _game: Object
var _crates_seen := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not EventBus.pickup_taken.is_connected(_on_pickup):
		EventBus.pickup_taken.connect(_on_pickup)


func _exit_tree() -> void:
	if EventBus.pickup_taken.is_connected(_on_pickup):
		EventBus.pickup_taken.disconnect(_on_pickup)


func _dock() -> CabinetSurvivalDock:
	var d: Variant = frame.get(&"survival_dock") if frame != null and is_instance_valid(frame) else null
	return d as CabinetSurvivalDock if d != null and is_instance_valid(d) else null


## The flights show: the Survival dock is on screen.
func shown() -> bool:
	var d := _dock()
	return d != null and d.shown()


func _runner() -> Node:
	var g: Variant = frame.game if frame != null and is_instance_valid(frame) else null
	if g == null or not is_instance_valid(g):
		return null
	var r: Variant = (g as Node).get(&"path_runner")
	return r if r != null and is_instance_valid(r) else null


func _crates_now() -> int:
	var r := _runner()
	return int(r.call(&"crates_taken")) if r != null and r.has_method(&"crates_taken") else 0


## A new game: the count starts again.
func _follow_game() -> void:
	var g: Variant = frame.game if frame != null and is_instance_valid(frame) else null
	if g != null and is_instance_valid(g) and g != _game:
		_game = g
		batteries = 0
		_crates_seen = _crates_now()
		flights.clear()
		lands.clear()


func _on_pickup(kind: StringName, id: StringName) -> void:
	if frame == null or not is_instance_valid(frame):
		return
	_follow_game()
	var crates := _crates_now()
	var crate := kind == &"weapon" and crates > _crates_seen
	_crates_seen = crates
	if kind == &"battery":
		batteries += 1
	if not shown() or flights.size() >= MAX:
		return
	var icon: StringName = &""
	var slot: StringName = &""
	var label := ""
	match kind:
		&"battery":
			icon = &"battery"
			slot = &"battery"
			label = "FULL"
		&"ammo":
			icon = &"ammo"
			slot = &"rounds"
			label = "+AMMO"
		&"weapon":
			if crate:
				icon = &"ammo"
				slot = &"crates"
				label = "+1"
			else:
				icon = id
				slot = &"gun"
				var def := WeaponDB.get_weapon(id)
				label = (def.title if def != null else String(id)).to_upper()
	if slot == &"":
		return   # a heal: the hearts on the player show it
	var p: Variant = frame.game.get(&"player") if frame.game != null and is_instance_valid(frame.game) else null
	if p == null or not is_instance_valid(p) or not (p is Node2D):
		return
	var v: Rect2 = frame.layout.view
	var at := (p as Node2D).get_global_transform_with_canvas().origin
	flights.append({"icon": icon, "from": v.position + at * float(frame.layout.get("k", v.size.x / 1280.0)), "slot": slot, "label": label, "age": 0.0,
			"fade": SaveGame.reduce_flashing()})


## The tile `slot` shows a landed pickup now.
func landing(slot: StringName) -> bool:
	for l: Dictionary in lands:
		if l.slot == slot:
			return true
	return false


func _process(delta: float) -> void:
	_follow_game()
	if not shown():
		if not flights.is_empty() or not lands.is_empty():
			flights.clear()
			lands.clear()
			queue_redraw()
		return
	_crates_seen = maxi(_crates_seen, _crates_now()) if _crates_seen >= 0 else _crates_now()
	var dt := delta / maxf(Engine.time_scale, 0.001)
	# The lands age first: a pickup that lands this frame flashes from now on.
	for i in range(lands.size() - 1, -1, -1):
		lands[i].age = float(lands[i].age) + dt
		if float(lands[i].age) >= LAND:
			lands.remove_at(i)
	for i in range(flights.size() - 1, -1, -1):
		var f: Dictionary = flights[i]
		f.age = float(f.age) + dt
		var end := FADE if bool(f.fade) else FLASH + FLY
		if float(f.age) >= end:
			flights.remove_at(i)
			lands.append({"slot": f.slot, "label": f.label, "age": 0.0, "fade": f.fade})
	queue_redraw()


# --- Drawing --------------------------------------------------------------------------------------

func _a() -> float:
	return float(frame.call(&"art"))


## Where a flight is now (window px), and its alpha.
func flight_at(f: Dictionary) -> Array:
	var d := _dock()
	var from: Vector2 = f.from
	if d == null:
		return [from, 0.0]
	var age := float(f.age)
	if bool(f.fade):
		return [from, clampf(1.0 - age / FADE, 0.0, 1.0)]
	if age < FLASH:
		return [from, 1.0]
	var k := clampf((age - FLASH) / FLY, 0.0, 1.0)
	var to := d.slot_rect(f.slot).get_center()
	var t := k * k
	return [from.lerp(to, t) - Vector2(0, sin(k * PI) * 30.0 * _a()), 1.0]


func _draw() -> void:
	if not shown():
		return
	var a := _a()
	var d := _dock()
	var frames: Array = ArcadeArt.FX[&"flash_dither"].frames
	for l: Dictionary in lands:
		var r := d.slot_rect(l.slot)
		var k := clampf(float(l.age) / LAND, 0.0, 1.0)
		# A light dither over the tile (level 6 of the kit's 16 at most), gone by 40 %.
		if not bool(l.fade) and k < 0.4 and CabinetArt.minimal():   # M66.1: a soft teal wash, no dither
			MinimalArt.fill(self, MinimalArt.rrect_pts(r, 3.0 * a), MinimalArt.a(MinimalArt.PLAYER, 0.18 * (1.0 - k / 0.4)))
		elif not bool(l.fade) and k < 0.4:
			var lv := clampi(roundi(FLASH_LV * (1.0 - k / 0.4)), 0, frames.size() - 1)
			if lv > 0:
				draw_texture_rect(CabinetArt.tile(StringName("flash_%d_%s" % [lv, C_FLASH]), frames[lv], {"W": C_FLASH}, a), r, true)
		var size := CabinetLayout.text_px(2, float(frame.s()))
		var label := String(l.label)
		var w := RailFrame.text_w(label, size, true)
		var rise := 0.0 if bool(l.fade) else floorf(k * 6.0) * 2.0 * a
		var at := Vector2(roundf(r.get_center().x - w * 0.5), roundf(r.position.y + 11 * a - rise))   # over the icon
		var alpha := clampf((1.0 - k) * 2.5, 0.0, 1.0) if not bool(l.fade) else clampf(minf(k * 4.0, (1.0 - k) * 2.5), 0.0, 1.0)
		var ink := Color(CabinetArt.c(&"ink"), alpha)
		for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
			if CabinetArt.minimal():
				break   # M66.1: type on paper needs no outline
			RailFrame.text(self, at + o * a, label, size, ink, true)
		RailFrame.text(self, at, label, size, Color(MinimalArt.GOLD if CabinetArt.minimal() else CabinetArt.hex(C_LABEL), alpha), true)
	for f: Dictionary in flights:
		var tex := CabinetSurvivalDock.icon_tex(f.icon)
		var sz := Vector2(tex.get_size()) * a
		var pa := flight_at(f)
		var p: Vector2 = pa[0]
		var alpha := float(pa[1])
		var r := Rect2(((p - sz * 0.5) / a).floor() * a, sz)
		if CabinetArt.minimal():   # M66.1: the crate, the cell or the glyph, no flash
			MinimalCards.icon(self, f.icon, p, a * 0.55, alpha)
			continue
		draw_texture_rect(tex, r, false, Color(1, 1, 1, alpha))
		if not bool(f.fade) and float(f.age) < FLASH:
			var lv := clampi(roundi(14.0 * (1.0 - float(f.age) / FLASH)), 1, frames.size() - 1)
			draw_texture_rect(CabinetArt.tile(StringName("flash_%d_%s" % [lv, C_FLASH]), frames[lv], {"W": C_FLASH}, a), r.grow(a), true)
