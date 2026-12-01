class_name CabinetXp
extends Control
## M48.6e: Auto's XP bar on the view's bottom edge (PLAN 0.9.2 "On the view"; the mockup's
## S.xpBar): a gold "LV n" plate, a segmented pixel bar (20 segments) filling with the gems
## toward the next level, the percent at its right end ("UP!" while a level-up waits or is
## open), and over the bar's left end the hint: "NEXT LEVEL: PICK 1 OF 3", or in pink "EVOLVE
## NEXT: PISTOL + HASTE > MINIGUN" once EVOLVE will be offered. Each gem the player takes flies
## from the player into the bar's fill (presentation only: it hears EventBus.pickup_taken and
## reads the player's position; nothing is written).
##
## It reads RailState's ITEMS (the frame's snap) and shows only on Auto with the cabinet on. A
## child of the host over the view's glass, under the corner plate and the stages. What moves:
## the gems' flight and the bar's gold flash on a level-up; under reduce flashing no gem
## flies and the bar holds still. No RNG, no Tuning, no rules.

const BAR := Rect2(13, 197, 358, 9)   ## in the view's art px (the view is 384x216)
const PLATE_W := 29
const PCT_W := 26
const SEGMENTS := 20
const FLY := 0.45                     ## a gem's flight (real seconds)
const FLY_MAX := 24
const UP_FLASH := 1.2
const C_BACK := "#2a1e38"
const C_TOP := "#6a5290"
const C_TRACK := "#120c18"
const C_FILL := "#2ee87a"
const C_FILL_HI := "#8cffa6"
const C_UP := "#ffd84a"
const C_UP_HI := "#fff0a0"
const C_PLATE_LO := "#c98a2e"
const C_TEXT := "#c8ffe9"
const C_EVO := "#ffc0d0"

var frame: Node   ## the CabinetFrame
var flights: Array = []   ## {from (window px), age}
var _level_seen := -1
var _up_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not EventBus.pickup_taken.is_connected(_on_pickup):
		EventBus.pickup_taken.connect(_on_pickup)


func _exit_tree() -> void:
	if EventBus.pickup_taken.is_connected(_on_pickup):
		EventBus.pickup_taken.disconnect(_on_pickup)


# --- What it shows (tests and captures read these) ------------------------------------------------

func items() -> Dictionary:
	if frame == null or not is_instance_valid(frame) or frame.snap.is_empty():
		return {}
	var p: Dictionary = frame.snap.path
	return p.get("items", {}) if p.get("kind", &"") == &"items" else {}


## The bar shows: the cabinet is on, on a live Auto game.
func shown() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.get(&"on")) and frame.layout.get("cabinet", false) \
			and not items().is_empty()


func level() -> int:
	return int(items().get("level", 1))


## 0..1 toward the next level.
func fill() -> float:
	return clampf(float(items().get("xp", 0.0)), 0.0, 1.0)


## The bar's lit segments of SEGMENTS (a segment lights once the fill passes its left edge).
func lit_segments() -> int:
	return clampi(ceili(fill() * SEGMENTS - 0.0001), 0, SEGMENTS)


## A level-up waits or is open, or one just landed: the bar is gold and says UP!.
func up() -> bool:
	return bool(items().get("picking", false)) or bool(items().get("owed", false)) or _up_left > 0.0


func plate_text() -> String:
	return "LV %d" % level()


func pct_text() -> String:
	return "UP!" if up() else "%d%%" % roundi(fill() * 100.0)


## The hint over the bar: [text, evolve?].
func hint() -> Array:
	var d := items()
	var ev: Dictionary = d.get("evo", {})
	if bool(ev.get("ready", false)):
		return ["EVOLVE NEXT: %s + %s > %s" % [String(ev.from_title).to_upper(), String(ev.cat_title).to_upper(),
				String(ev.into_title).to_upper()], true]
	var n := int(d.get("next_choices", 3))
	return ["NEXT LEVEL: PICK 1 OF %d" % n if n > 1 else "NEXT LEVEL: ONE CARD", false]


func _a() -> float:
	return float(frame.call(&"art"))


func _view() -> Rect2:
	return frame.layout.view


## M62c (PLAN v10 0.10.7): "inside the panel": the bar leaves the view. In the side column it is
## the same bar, as wide as the column's dock (`line`); in the deck, right of the cartridges, there
## is no room for it in one row, so it folds (`fold`): the LV plate and the percent over the track.
const FOLD_H := 21        ## art px: the plate's row, a gap, the track's row
const HINT_ROOM := 10     ## art px over the bar for its hint


## The bar's rects in window px: {bar, plate, track, fill, pct, hint_at}.
func rects() -> Dictionary:
	var a := _a()
	var o := _view().position
	var bar := Rect2(o + BAR.position * a, BAR.size * a)
	var place: Dictionary = frame.call(&"xp_place")
	if place.get("mode", &"") == &"fold":
		var at: Vector2 = place.at
		var w := float(place.w)
		var box := Rect2(at, Vector2(w, FOLD_H) * a)
		var track := Rect2(at + Vector2(2, 12) * a, Vector2(w - 4, 6) * a)
		var fw2 := roundf(track.size.x / a * fill()) * a
		return {"bar": box, "plate": Rect2(at, Vector2(PLATE_W, BAR.size.y) * a), "track": track,
				"fill": Rect2(track.position, Vector2(fw2, track.size.y)),
				"pct": Rect2(at + Vector2(PLATE_W + 1, 0) * a, Vector2(w - PLATE_W - 1, BAR.size.y) * a),
				"hint_at": Vector2(at.x, at.y - 9 * a), "no_hint": bool(place.get("no_hint", false))}
	if place.get("mode", &"") == &"line":
		bar = Rect2(Vector2(place.at), Vector2(float(place.w), BAR.size.y) * a)
		o = bar.position - BAR.position * a
	var well := Rect2(o + Vector2(BAR.position.x + PLATE_W + 3, BAR.position.y + 2) * a, Vector2(bar.size.x / a - PLATE_W - 3 - PCT_W, BAR.size.y - 4) * a)
	var fw := roundf(well.size.x / a * fill()) * a
	return {"bar": bar, "plate": Rect2(bar.position, Vector2(PLATE_W, BAR.size.y) * a), "track": well,
			"fill": Rect2(well.position, Vector2(fw, well.size.y)),
			"pct": Rect2(Vector2(bar.end.x - PCT_W * a, bar.position.y), Vector2(PCT_W, BAR.size.y) * a),
			"hint_at": Vector2(well.position.x, bar.position.y - 9 * a)}


# --- The gems ------------------------------------------------------------------------------------

func _on_pickup(kind: StringName, _id: StringName) -> void:
	if kind != &"gem" or not shown() or SaveGame.reduce_flashing() or flights.size() >= FLY_MAX:
		return
	var p: Variant = frame.game.get(&"player") if frame.game != null and is_instance_valid(frame.game) else null
	if p == null or not is_instance_valid(p) or not (p is Node2D):
		return
	var v := _view()
	var at := (p as Node2D).get_global_transform_with_canvas().origin
	flights.append({"from": v.position + at * float(frame.layout.get("k", v.size.x / 1280.0)), "age": 0.0})


func _process(delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if not on:
		flights.clear()
		_level_seen = -1
		return
	var dt := delta / maxf(Engine.time_scale, 0.001)
	var lv := level()
	if _level_seen >= 0 and lv > _level_seen and not SaveGame.reduce_flashing():
		_up_left = UP_FLASH
	_level_seen = lv
	_up_left = maxf(0.0, _up_left - dt)
	for i in range(flights.size() - 1, -1, -1):
		flights[i].age = float(flights[i].age) + dt
		if float(flights[i].age) >= FLY:
			flights.remove_at(i)
	queue_redraw()


# --- Drawing --------------------------------------------------------------------------------------

func _text_y(top: float, h: float, size: int) -> float:
	var font := UiTheme.pixel_font()
	var cap := size * 7.0 / 11.0
	return roundf(top + (h - cap) * 0.5 - (font.get_ascent(size) - cap))


func _draw() -> void:
	if not shown():
		return
	var a := _a()
	var r := rects()
	var bar: Rect2 = r.bar
	var size := CabinetLayout.text_px(2, float(frame.s()))
	if CabinetArt.minimal():
		_draw_minimal(r, size)
		return
	var ink := CabinetArt.hex(ArcadePaint.INK)
	draw_rect(bar.grow(a), ink)
	draw_rect(bar, CabinetArt.hex(C_BACK))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x, a)), CabinetArt.hex(C_TOP))
	# The LV plate.
	var plate: Rect2 = r.plate
	draw_rect(plate, CabinetArt.hex(C_UP))
	draw_rect(Rect2(plate.position, Vector2(plate.size.x, a)), CabinetArt.hex(C_UP_HI))
	draw_rect(Rect2(Vector2(plate.position.x, plate.end.y - a), Vector2(plate.size.x, a)), CabinetArt.hex(C_PLATE_LO))
	draw_rect(Rect2(Vector2(plate.end.x, plate.position.y), Vector2(a, plate.size.y)), ink)
	var pt := plate_text()
	var ps := RailFrame.fit(pt, size, plate.size.x - 2 * a, true, 11)
	RailFrame.text(self, Vector2(plate.position.x, _text_y(plate.position.y, plate.size.y, ps)), pt, ps, ink, true,
			HORIZONTAL_ALIGNMENT_CENTER, plate.size.x)
	# The track, the fill, the segment ticks.
	var well: Rect2 = r.track
	var lit := up()
	draw_rect(well, CabinetArt.hex(C_TRACK))
	var f: Rect2 = r.fill
	if lit:
		f = well
	if f.size.x > 0.0:
		draw_rect(f, CabinetArt.hex(C_UP if lit else C_FILL))
		draw_rect(Rect2(f.position, Vector2(f.size.x, a)), CabinetArt.hex(C_UP_HI if lit else C_FILL_HI))
	var wa := well.size.x / a
	for i in range(1, SEGMENTS):
		draw_rect(Rect2(Vector2(well.position.x + roundf(wa * i / SEGMENTS) * a, well.position.y), Vector2(a, well.size.y)), ink)
	# The percent (or UP!) at the right end.
	var pc: Rect2 = r.pct
	var pct := pct_text()
	RailFrame.text(self, Vector2(pc.position.x, _text_y(pc.position.y, pc.size.y, size)), pct, size,
			CabinetArt.hex(C_UP if lit else C_TEXT), true, HORIZONTAL_ALIGNMENT_CENTER, pc.size.x)
	# The hint over the bar, outlined.
	var h := hint()
	var ht := "" if bool(r.get("no_hint", false)) else String(h[0])   # M64.15: no room in a column
	var hs := RailFrame.fit(ht, size, bar.size.x - (PLATE_W + 3) * a, false, 11)
	var hat: Vector2 = r.hint_at
	var hy := _text_y(hat.y, 7 * a, hs)
	for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		if CabinetArt.minimal():
			break   # M66: type on paper needs no outline
		RailFrame.text(self, Vector2(hat.x, hy) + d * a, ht, hs, ink)
	RailFrame.text(self, Vector2(hat.x, hy), ht, hs, CabinetArt.hex(C_EVO if bool(h[1]) else C_TEXT))
	# The gems on their way in.
	var gem := AutoPaint.gem_tex()
	var gs := Vector2(gem.get_size()) * a
	var to := Vector2(f.end.x, well.get_center().y)
	for fl: Dictionary in flights:
		var k := clampf(float(fl.age) / FLY, 0.0, 1.0)
		var t := k * k
		var from: Vector2 = fl.from
		var p := from.lerp(to, t) - Vector2(0, sin(k * PI) * 24.0 * a)
		draw_texture_rect(gem, Rect2(((p - gs * 0.5) / a).floor() * a, gs), false)


## M66.1: the bar in Minimal (the mockup's L.bar xp): a paper well with an ink top rule and a
## hairline tick per segment, the teal fill (gold once it is up), "LV n" in ink on the left, the
## percent or UP! on the right, the hint in ink over it; the gems fly in as small green diamonds.
func _draw_minimal(r: Dictionary, size: int) -> void:
	var a := _a()
	var bar: Rect2 = r.bar
	var well: Rect2 = r.track
	var lit := up()
	MinimalArt.panel(self, bar.grow(a), 3.0 * a, MinimalArt.CARD, false, false, MinimalArt.INK, a / 3.0)
	var f: Rect2 = well if lit else r.fill
	draw_rect(well, MinimalArt.a(MinimalArt.INK, 0.06))
	if f.size.x > 0.0:
		draw_rect(f, MinimalArt.GOLD if lit else MinimalArt.PLAYER)
	draw_rect(Rect2(well.position, Vector2(well.size.x, 1)), MinimalArt.INK)
	for i in range(1, SEGMENTS):
		draw_rect(Rect2(Vector2(well.position.x + roundf(well.size.x * i / SEGMENTS), well.position.y), Vector2(1, well.size.y)),
				MinimalArt.a(MinimalArt.INK, 0.25))
	var plate: Rect2 = r.plate
	var pt := plate_text()
	var ps := MinimalCards.fit(pt, size, plate.size.x - 2 * a, true)
	MinimalCards.text(self, plate.position.x, plate.get_center().y + ps * 0.36, pt, ps, MinimalArt.INK, true, HORIZONTAL_ALIGNMENT_CENTER,
			plate.size.x)
	var pc: Rect2 = r.pct
	MinimalCards.text(self, pc.position.x, pc.get_center().y + size * 0.36, pct_text(), size, MinimalArt.GOLD if lit else MinimalArt.INK_SOFT,
			true, HORIZONTAL_ALIGNMENT_CENTER, pc.size.x)
	var h := hint()
	var ht := "" if bool(r.get("no_hint", false)) else String(h[0])
	var hs := MinimalCards.fit(ht, size, bar.size.x - (PLATE_W + 3) * a)
	var hat: Vector2 = r.hint_at
	MinimalCards.text(self, hat.x, hat.y + 3.5 * a + hs * 0.36, ht, hs, MinimalArt.WARM if bool(h[1]) else MinimalArt.INK)
	var to := Vector2((well if lit else f).end.x, well.get_center().y)
	for fl: Dictionary in flights:
		var k := clampf(float(fl.age) / FLY, 0.0, 1.0)
		var from: Vector2 = fl.from
		var p := from.lerp(to, k * k) - Vector2(0, sin(k * PI) * 24.0 * a)
		MinimalArt.shape(self, PackedVector2Array([p + Vector2(0, -2.5) * a, p + Vector2(2, 0) * a, p + Vector2(0, 2.5) * a,
				p + Vector2(-2, 0) * a]), MinimalArt.GEM, MinimalArt.INK, 1.0)
