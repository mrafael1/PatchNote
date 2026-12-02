class_name CartridgePick
extends CanvasLayer
## M64.16 (owner: "enemy choice by drag and drop", "the final pick by drop"): an ask's options as
## loose pieces over the game view and one game cartridge to drop them into. No cards, no buttons to
## pick with: the enemies are their own animated art in the look that is on, the genres their icons
## (PickArt); the player drags a piece into the cartridge (a click on a piece does the same, and a
## click on one inside takes it out again), dragging one back out removes it. `many` (the enemies):
## any number of pieces, at least one; else exactly one, and dropping another swaps it. Hovering a
## piece shows its name and one line. Once something is in, CONFIRM shows under the cartridge (a
## click, or Enter). Keys: 1 / 2 / 3 put a piece in or take it out, Enter confirms.
## `confirmed(indices)` fires once, with the options in the cartridge in option order; Main hands it
## to FlowAsks (answer / answer_many), so the fork, the save and the tools' --answer= are unchanged.
##
## The player roams the whole time: nothing here holds the game. Presentation only: real time, no
## RNG, nothing written to the sim; the bob and the drop's ease are off under reduce flashing.

signal confirmed(indices: Array[int])

const LAYER := 74          ## ChoiceRow's
const INPUT_DELAY := 0.3   ## real seconds after opening before a key or click counts
const R := 38.0            ## a loose piece's radius (its drawn size and its hit box), viewport px
const GRAB := 10.0         ## the grab margin around a piece
const CART := Vector2(250, 190)
const FLY_S := 0.18
const CLICK_PX := 6.0
## One line per piece, under its name on hover (lowercase drafts).
const LINES := {
	&"tank": "slow. takes a lot of hits.", &"bomber": "pops when it dies. keep away.", &"lancer": "lines up, then charges.",
	&"arsenal": "guns are cards. cards come in packs.", &"survival": "a revolver, and what you find.",
	&"auto": "it shoots for you. you collect.",
}
const TIP_MANY := "drag them into the cartridge  ·  1-3 too  ·  enter confirms"
const TIP_ONE := "drop one into the cartridge  ·  1-3 too  ·  enter confirms"

var question := ""
var options: Array[Change] = []
var titles := {}
var many := false
var inside: Array[bool] = []       ## option i is in the cartridge
var at: Array[Vector2] = []        ## each piece's centre now (viewport px)
var hover := -1
var held := -1
var input_delay := INPUT_DELAY     ## tests set 0
var cover := 0.0                   ## the share of the view's width under the open chat (CabinetFrame)

var _open := false
var _done := false
var _opened_msec := 0
var _root: Control
var _grab := Vector2.ZERO
var _press_at := Vector2.ZERO
var _moved := false
var _from: Array[Vector2] = []     ## where each piece's ease started
var _ease: Array[float] = []       ## seconds into each piece's ease to its place (-1: none)
var _order: Array[int] = []        ## the pieces in the cartridge, in the order they went in (a swap)
var _t := 0.0


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "Cartridge"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.visible = false
	_root.draw.connect(_draw_all)
	add_child(_root)


func _exit_tree() -> void:
	_release()


func open(p_question: String, p_options: Array[Change], p_titles := {}, p_many := false) -> void:
	question = p_question
	options = p_options.duplicate()
	titles = p_titles.duplicate()
	many = p_many
	inside.clear()
	at.clear()
	_from.clear()
	_ease.clear()
	_order.clear()
	for i in options.size():
		inside.append(false)
		at.append(home(i))
		_from.append(home(i))
		_ease.append(-1.0)
	hover = -1
	held = -1
	_open = true
	_done = false
	_opened_msec = Time.get_ticks_msec()
	_root.visible = true
	_root.queue_redraw()


func close() -> void:
	_release()
	_open = false
	held = -1
	hover = -1
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func ready_for_input() -> bool:
	return _open and not _done and Time.get_ticks_msec() - _opened_msec >= int(input_delay * 1000.0)


# --- Geometry (the game view's own px) -----------------------------------------------------------------

func set_cover(share: float) -> void:
	share = clampf(share, 0.0, 0.9)
	if is_equal_approx(share, cover):
		return
	cover = share
	for i in at.size():
		if i != held:
			at[i] = rest(i)


## The room the pieces and the cartridge use: the view, less what the open chat covers.
func room() -> Rect2:
	var sz := _root.size if _root != null and _root.size.x > 1.0 else Vector2(1280, 720)
	return Rect2(0, 0, sz.x - roundf(sz.x * cover), sz.y)


## The cartridge: on the view's right, clear of the player in the middle.
func cartridge_rect() -> Rect2:
	var r := room()
	return Rect2(Vector2(r.size.x * 0.76 - CART.x * 0.5, r.size.y * 0.42 - CART.y * 0.5).round(), CART)


## Where option i lies loose: down the view's left side.
func home(i: int) -> Vector2:
	var r := room()
	var n := maxi(1, options.size())
	var y := r.size.y * (0.5 + 0.22 * (i - (n - 1) * 0.5))
	return Vector2(r.size.x * (0.2 if i % 2 == 0 else 0.29), y).round()


## Option i's place inside the cartridge (on its label): one slot each, or the one middle slot.
func slot(i: int) -> Vector2:
	var label: Rect2 = PickArt.cartridge_parts(cartridge_rect()).label
	if not many:
		return label.get_center().round()
	var n := maxi(1, options.size())
	return Vector2(label.position.x + label.size.x * (i + 0.5) / n, label.get_center().y).round()


## Where option i belongs now.
func rest(i: int) -> Vector2:
	return slot(i) if inside[i] else home(i)


## Option i's hit box: what is drawn, plus a small grab margin.
func piece_rect(i: int) -> Rect2:
	var r := R * (0.8 if inside[i] and many else 1.0)
	return Rect2(at[i] - Vector2(r, r), Vector2(r, r) * 2.0).grow(GRAB)


## The piece under `p` (the nearest one when two boxes overlap), -1 none.
func piece_at(p: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in options.size():
		if piece_rect(i).has_point(p) and at[i].distance_to(p) < best_d:
			best_d = at[i].distance_to(p)
			best = i
	return best


func confirm_rect() -> Rect2:
	var c := cartridge_rect()
	return Rect2(Vector2(c.get_center().x - 120.0, c.end.y + 18.0), Vector2(240, 44))


# --- The picks -----------------------------------------------------------------------------------------

func picked_indices() -> Array[int]:
	var out: Array[int] = []
	for i in inside.size():
		if inside[i]:
			out.append(i)
	return out


func can_confirm() -> bool:
	return _open and not _done and not picked_indices().is_empty()


## Option i goes into the cartridge (true) or out of it. A single pick swaps the one that was in.
func put(i: int, into: bool) -> bool:
	if not _open or _done or i < 0 or i >= options.size() or options[i].unbuilt:
		return false
	if into and not many:
		for j in inside.size():
			if j != i and inside[j]:
				inside[j] = false
				_order.erase(j)
				_send(j)
	inside[i] = into
	_order.erase(i)
	if into:
		_order.append(i)
	_send(i)
	_root.queue_redraw()
	return true


## A key or a click: in if it was out, out if it was in.
func toggle(i: int) -> bool:
	if i < 0 or i >= inside.size():
		return false
	return put(i, not inside[i])


## A piece let go at `p`: in the cartridge if over it, else loose where it belongs.
func drop(i: int, p: Vector2) -> bool:
	if i < 0 or i >= options.size():
		return false
	at[i] = p
	return put(i, cartridge_rect().grow(GRAB * 2.0).has_point(p))


func confirm() -> bool:
	if not can_confirm():
		return false
	_done = true
	_release()
	confirmed.emit(picked_indices())
	return true


## Piece i eases from where it is to where it belongs (at once under reduce flashing).
func _send(i: int) -> void:
	_from[i] = at[i]
	if SaveGame.reduce_flashing():
		at[i] = rest(i)
		_ease[i] = -1.0
	else:
		_ease[i] = 0.0


func _release() -> void:
	if held >= 0:
		HumanInput.hud_drag = false
	held = -1


# --- Input ---------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _open or _done:
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		var p := _local(mm.position)
		if held >= 0:
			at[held] = p + _grab
			if p.distance_to(_press_at) > CLICK_PX:
				_moved = true
		else:
			hover = piece_at(p)
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		var p := _local(mb.position)
		if mb.pressed:
			if not ready_for_input():
				return
			if can_confirm() and confirm_rect().has_point(p):
				get_viewport().set_input_as_handled()
				confirm()
				return
			var i := piece_at(p)
			if i >= 0:
				held = i
				_grab = at[i] - p
				_press_at = p
				_moved = false
				_ease[i] = -1.0
				HumanInput.hud_drag = true   # the press is ours: no shot while it is down
				get_viewport().set_input_as_handled()
			return
		if held >= 0:
			var i := held
			_release()
			get_viewport().set_input_as_handled()
			if _moved:
				drop(i, p + _grab)
			else:
				toggle(i)   # a click: in, or out again
		return
	if event.is_echo() or not event.is_pressed() or not (event is InputEventKey):
		return
	if event.is_action_pressed(&"ui_accept"):
		if can_confirm():
			get_viewport().set_input_as_handled()
			if ready_for_input():
				confirm()
		return
	for i in options.size():
		if event.is_action_pressed(StringName("choose_%d" % (i + 1))):
			get_viewport().set_input_as_handled()
			if ready_for_input():
				toggle(i)
			return


## A window event's position in the root control's own px.
func _local(p: Vector2) -> Vector2:
	return _root.get_global_transform_with_canvas().affine_inverse() * p if _root != null else p


func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	for i in at.size():
		if i == held:
			continue
		if _ease[i] >= 0.0:
			_ease[i] += delta
			var k := clampf(_ease[i] / FLY_S, 0.0, 1.0)
			at[i] = _from[i].lerp(rest(i), 1.0 - pow(1.0 - k, 3.0))
			if k >= 1.0:
				_ease[i] = -1.0
		else:
			at[i] = rest(i)
	_root.queue_redraw()


# --- Drawing -------------------------------------------------------------------------------------------

## What option i is drawn as: an enemy's archetype or a genre's id.
static func art_id(c: Change) -> StringName:
	if c == null:
		return &""
	if c.kind == &"enemy" and not c.unlocks.is_empty():
		return c.unlocks[0]
	return StringName(String(c.id).trim_prefix("path_").trim_prefix("try_"))


func title_of(i: int) -> String:
	var c := options[i]
	return String(titles.get(c.id, ChoiceCard.title_of(c))).to_upper()


func line_of(i: int) -> String:
	return String(LINES.get(art_id(options[i]), options[i].pitch))


func _time() -> float:
	return 0.0 if SaveGame.reduce_flashing() else _t


func _draw_all() -> void:
	if not _open:
		return
	var lk := PickArt.look()
	var cart := cartridge_rect()
	var over := held >= 0 and cart.grow(GRAB * 2.0).has_point(at[held])
	PickArt.draw_cartridge(_root, lk, cart, over)
	var label: Rect2 = PickArt.cartridge_parts(cart).label
	if picked_indices().is_empty():
		var word := "DROP HERE" if held >= 0 else "GAME"
		RailFrame.text(_root, Vector2(label.position.x, label.get_center().y - 11.0), word, 22, PickArt.col(lk, "gold") if over else PickArt.col(lk, "frame"),
				true, HORIZONTAL_ALIGNMENT_CENTER, label.size.x)
	for pass_in: bool in [true, false]:   # the ones inside first, the loose ones over them
		for i in options.size():
			if i != held and inside[i] == pass_in:
				_draw_piece(lk, i)
	if can_confirm():
		var b := confirm_rect()
		PickArt.box(_root, lk, b, PickArt.col(lk, "gold"), PickArt.col(lk, "ink"))
		var word := "CONFIRM (%d)" % picked_indices().size() if many else "CONFIRM"
		RailFrame.text(_root, Vector2(b.position.x, b.get_center().y - 11.0), word, 22, PickArt.col(lk, "ink"), true,
				HORIZONTAL_ALIGNMENT_CENTER, b.size.x)
	var tip := TIP_MANY if many else TIP_ONE
	var tw := RailFrame.text_w(tip, 22) + 24.0
	var tb := Rect2(Vector2(cart.get_center().x - tw * 0.5, cart.position.y - 46.0), Vector2(tw, 30))
	var rm := room()
	tb.position.x = clampf(tb.position.x, 8.0, maxf(8.0, rm.size.x - tw - 8.0))
	_root.draw_rect(tb, Color(PickArt.col(lk, "ink"), 0.8))
	RailFrame.text(_root, Vector2(tb.position.x, tb.position.y + 4.0), tip, 22, PickArt.col(lk, "mint"), false,
			HORIZONTAL_ALIGNMENT_CENTER, tb.size.x)
	if held >= 0:
		_draw_piece(lk, held)
	var tipped := held if held >= 0 else hover
	if tipped >= 0:
		_draw_tip(lk, tipped)


func _draw_piece(lk: StringName, i: int) -> void:
	var c := options[i]
	var p := at[i]
	var small := inside[i] and many and i != held
	var r := R * (0.8 if small else 1.0)
	if not inside[i] and i != held and _ease[i] < 0.0:
		p.y += roundf(sin(_time() * 2.2 + i * 1.7) * 4.0)   # loose: a slow bob
	var lit := i == hover or i == held
	if not inside[i] or i == held:   # the ground it lies on: a soft shadow, a ring when hovered
		_root.draw_circle(p + Vector2(0, r * 0.9), r * 0.55, Color(PickArt.col(lk, "ink"), 0.25))
	if lit:
		_root.draw_arc(p, r + 6.0, 0.0, TAU, 32, PickArt.col(lk, "gold"), 3.0)
	if c.kind == &"enemy":
		_draw_enemy(art_id(c), c, p, r)
	else:
		PickArt.draw_genre(_root, lk, art_id(c), p, r, _time() + i)
	_root.draw_set_transform(Vector2.ZERO)
	# Its key, on a small cap under it.
	var key := ChoiceCard.key_text(i)
	var kw := maxf(26.0, RailFrame.text_w(key, 22, true) + 10.0)
	var cap := Rect2(Vector2(p.x - kw * 0.5, p.y + r + 4.0).round(), Vector2(kw, 24))
	if not small:
		_root.draw_rect(cap, PickArt.col(lk, "gold") if lit else PickArt.col(lk, "mint"))
		RailFrame.text(_root, Vector2(cap.position.x, cap.position.y + 1.0), key, 22, PickArt.col(lk, "ink"), true,
				HORIZONTAL_ALIGNMENT_CENTER, cap.size.x)


## Enemy `id` as the look draws it (its idle frames), else today's flat body from its tape.
func _draw_enemy(id: StringName, c: Change, p: Vector2, r: float) -> void:
	var size := Vector2(28, 28)
	var colour := Palette.ENEMY
	var tape := Tape.named(c.id)
	if tape != null:
		var k := tape.kinds.find(String(id))
		if k >= 0 and k < tape.sizes.size():
			size = tape.sizes[k]
		if k >= 0 and k < tape.colors.size():
			colour = tape.colors[k]
	var zoom := maxf(1.0, floorf(r * 1.5 / maxf(size.x, size.y)))
	var skin: ArtSkin = Skins.current if not Skins.disabled else null
	if skin == null or not skin.has(id):
		_root.draw_set_transform(p, 0.0, Vector2(zoom, zoom))
		_root.draw_rect(Rect2(-size * 0.5, size), colour)
		return
	_root.draw_set_transform(p, 0.0, Vector2(zoom, zoom))
	if skin is MinimalSkin:
		(skin as MinimalSkin).heading = 0.0
	if skin is SplatSkin:
		(skin as SplatSkin).age = 5.0 + _time()
	var s := skin.scale_for(id, size.x)
	skin.draw(_root, id, Vector2(-skin.tail_of(id) * s * 0.5, 0.0), s, skin.idle_frame(id, _time()))
	if skin is MinimalSkin:
		(skin as MinimalSkin).heading = NAN
	if skin is SplatSkin:
		(skin as SplatSkin).age = NAN


## The hovered piece's name and its one line, on a plate beside it (inside the room).
func _draw_tip(lk: StringName, i: int) -> void:
	var name := title_of(i)
	var line := line_of(i)
	var w := maxf(RailFrame.text_w(name, 22, true), RailFrame.text_w(line, 22)) + 24.0
	var box := Rect2(at[i] + Vector2(R + 16.0, -30.0), Vector2(w, 60))
	var rm := room()
	if box.end.x > rm.size.x - 8.0:
		box.position.x = at[i].x - R - 16.0 - w
	box.position.y = clampf(box.position.y, 8.0, rm.size.y - 68.0)
	PickArt.box(_root, lk, box, PickArt.col(lk, "panel"), PickArt.col(lk, "ink"))
	RailFrame.text(_root, box.position + Vector2(12, 5), name, 22, PickArt.col(lk, "gold"), true)
	RailFrame.text(_root, box.position + Vector2(12, 31), line, 22, PickArt.col(lk, "text"))
