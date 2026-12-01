extends Control
## M62b (PLAN v10 0.10.3, the CORNER PLATE HUD style), M62c (PLAN v10 0.10.7): the view's corner
## plates. Each HUD piece the player (or the preset) puts on a corner shows on that corner's plate;
## pieces sent to the same corner share one plate, in HudStyle.PLACED order (the hearts, the count,
## the dash ring, Survival's rounds), a thin rule between them (the ring and the rounds are a pair:
## no rule). Each plate is the kit's kill plate, 20 art px tall, 6 art px inside the view; the
## bottom ones rise over the genre's strip (Auto's XP bar, a dock on the view). A piece shows once
## it is built (A5) and live in the session. The count's text and its bump are CabinetPlate's (the
## frame's `plate`); a plate holding only the count is M48.6b's corner plate, pixel for pixel.
## A child of the host over the view's glass; presentation only (it reads the frame's snap).

const INSET := 10         ## art px from the view's edges (CabinetLayout.PLATE: 30 design px; M64.5: was 6, too close)
const PAD := 4            ## art px inside the plate, left and right
const MID_R := 5          ## the small dash ring's radius (art px)
const GAP := 7            ## between two pieces of one plate (a rule in the middle)
const PAIR_GAP := 3       ## between the ring and the rounds

var frame: Node   ## the CabinetFrame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func reading() -> Dictionary:
	return frame.snap if frame != null and is_instance_valid(frame) else {}


func _on() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.on) and frame.layout.has("view")


## Piece `piece` has something to show in this session (HP is live, a count runs, a dash or
## rounds exist).
func live(piece: StringName) -> bool:
	match piece:
		HudStyle.HP:
			return bool(reading().get("hp", {}).get("on", false))
		HudStyle.COUNT:
			return bool(reading().get("count", {}).get("on", false))
		HudStyle.DASH:
			return bool(reading().get("dash", {}).get("on", false))
		HudStyle.AMMO:
			return HudKit.rounds_of(reading()).kind != &""
	return false


## The corner `piece` is on now (&"" when it is not on a plate, not built or not live).
func corner_of(piece: StringName) -> StringName:
	if not _on() or not live(piece):
		return &""
	var at := HudStyle.place(piece)
	return at if at in HudStyle.CORNERS else &""


## The pieces on `corner`'s plate now, in order (empty: no plate there).
func items(corner: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for p in HudStyle.PLACED:
		if corner_of(p) == corner:
			out.append(p)
	return out


func _count_plate() -> Node:
	var p: Variant = frame.get(&"plate") if frame != null else null
	return p as Node if p != null and is_instance_valid(p) else null


## A piece's width on a plate, in art px.
func item_w(piece: StringName) -> int:
	match piece:
		HudStyle.HP:
			return HudKit.hearts_w(int(reading().get("hp", {}).get("max", 0)))
		HudStyle.COUNT:
			var cp := _count_plate()
			return 8 + 3 + (int(cp.call(&"number_w_art")) if cp != null else 16)
		HudStyle.DASH:
			return 2 * (MID_R + 1) + 1
		HudStyle.AMMO:
			return HudKit.rounds_size(HudKit.rounds_of(reading())).x
	return 0


## The gap before item i of `list` (0 for the first).
static func gap_before(list: Array[StringName], i: int) -> int:
	if i <= 0:
		return 0
	return PAIR_GAP if list[i] == HudStyle.AMMO and list[i - 1] == HudStyle.DASH else GAP


## The plate's inner pads: the count keeps its own (M48.6b's plate: 1 left, 2 right).
static func pad_left(list: Array[StringName]) -> int:
	return 1 if not list.is_empty() and list[0] == HudStyle.COUNT else PAD


static func pad_right(list: Array[StringName]) -> int:
	return 2 if not list.is_empty() and list[list.size() - 1] == HudStyle.COUNT else PAD


## A plate's width in art px for its pieces.
func plate_w(list: Array[StringName]) -> int:
	var w := pad_left(list) + pad_right(list)
	for i in list.size():
		w += gap_before(list, i) + item_w(list[i])
	return w


## The bottom plates' bottom edge in this control's px: 6 art px inside the view, or 3 over the
## genre's strip when one shows.
func bottom_edge() -> float:
	var a: float = frame.art()
	var top := float(frame.call(&"strip_top"))
	return top - 3.0 * a if top >= 0.0 else size.y - INSET * a


## `corner`'s plate rect in this control's px (zero size: no plate there).
func plate_rect(corner: StringName) -> Rect2:
	var list := items(corner)
	if list.is_empty():
		return Rect2()
	var a: float = frame.art()
	var w := plate_w(list)
	if corner == HudStyle.PLATE_TL and frame.layout.has("plate"):
		return Rect2(Vector2(frame.layout.plate) - position, Vector2(w, HudKit.PLATE_H) * a)   # M48.6b's exact place
	var left := corner == HudStyle.PLATE_TL or corner == HudStyle.PLATE_BL
	var top := corner == HudStyle.PLATE_TL or corner == HudStyle.PLATE_TR
	var x := INSET * a if left else size.x - (INSET + w) * a
	var y := INSET * a if top else bottom_edge() - HudKit.PLATE_H * a
	return Rect2(Vector2(x, y), Vector2(w, HudKit.PLATE_H) * a)


## Where `piece` is drawn: its box on its plate in this control's px (zero size: not on a plate).
func piece_rect(piece: StringName) -> Rect2:
	var corner := corner_of(piece)
	if corner == &"":
		return Rect2()
	var list := items(corner)
	var a: float = frame.art()
	var r := plate_rect(corner)
	var x := pad_left(list)
	for i in list.size():
		x += gap_before(list, i)
		if list[i] == piece:
			return Rect2(r.position + Vector2(x, 2) * a, Vector2(item_w(piece), HudKit.PLATE_H - 5) * a)
		x += item_w(list[i])
	return Rect2()


## Any plate shows.
func any() -> bool:
	for c in HudStyle.CORNERS:
		if not items(c).is_empty():
			return true
	return false


func _process(_delta: float) -> void:
	var show := _on() and any()
	if visible != show:
		visible = show
	if show:
		queue_redraw()


func _draw() -> void:
	if not _on():
		return
	var a: float = frame.art()
	for corner in HudStyle.CORNERS:
		var list := items(corner)
		if list.is_empty():
			continue
		var r := plate_rect(corner)
		HudKit.draw_plate(self, r.position, roundi(r.size.x / a), a)
		var x := pad_left(list)
		for i in list.size():
			var g := gap_before(list, i)
			if g == GAP:   # the rule between two pieces
				draw_rect(Rect2(r.position + Vector2(x + 3, 5) * a, Vector2(1, 9) * a), CabinetArt.c(&"base"))
			x += g
			_draw_item(list[i], r.position + Vector2(x, 0) * a, a)
			x += item_w(list[i])


## One piece on a plate whose top-left (at the piece's x) is `at`.
func _draw_item(piece: StringName, at: Vector2, a: float) -> void:
	match piece:
		HudStyle.HP:
			var hp: Dictionary = reading().get("hp", {})
			var left := int(hp.get("hp", 0))
			var beat := left > 0 and left <= 2 and int(hp.get("max", 0)) > 2 and not SaveGame.reduce_flashing() \
					and sin(Time.get_ticks_msec() / 110.0) > 0.0
			HudKit.draw_hearts(self, at + Vector2(0, 6) * a, left, int(hp.get("max", 0)), a, HudKit.MAX_HEARTS, beat)
		HudStyle.COUNT:
			var cp := _count_plate()
			if cp != null:
				var c: Dictionary = reading().get("count", {})   # M65a: the plate rattles before THE COUNT leaves it
				if bool(c.get("shake", false)) and not SaveGame.reduce_flashing():
					var ms := Time.get_ticks_msec()
					at += Vector2(roundf(sin(ms / 23.0) * 1.5), roundf(cos(ms / 17.0))) * a
				cp.call(&"draw_count", self, at, a)
		HudStyle.DASH:
			var d: Dictionary = reading().get("dash", {})
			HudKit.draw_ring(self, at + Vector2(MID_R + 1, 9) * a, MID_R, float(d.get("frac", 1.0)), bool(d.get("ready", true)), a)
		HudStyle.AMMO:
			var rr := HudKit.rounds_of(reading())
			var h := HudKit.rounds_size(rr).y
			HudKit.draw_rounds(self, at + Vector2(0, floorf((HudKit.PLATE_H - 1 - h) * 0.5)) * a, rr, a)
