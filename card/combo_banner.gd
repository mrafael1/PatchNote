class_name ComboBanner
extends Node2D
## M92 (readability pass, owner 2026-12-07): the one place a combo is called out, at the top of
## the room view (art px; this node is the banner's top centre).
## Two things land here: a SECRET COMBO (a card-wide interaction of CardCombos.TABLE, the first
## time it forms in a run) and a SNAP (a boost of CardCombos.BOOSTS, as its teeth bite).
## They never stack and never show twice:
## - one banner at a time; a second one waits its turn (the queue);
## - a snap that comes with a secret combo (before it or while it shows) is not a banner of its
##   own: it hangs under the SECRET COMBO plate as a smaller tab;
## - a snap alone shows the same strip as the tab, without the plate ("COMBO", tag, readout).
## Real seconds (the install's slow-down does not stretch it). Nothing stops.
## reduce_flashing: no drop, no white frame, no sweep; the banner shows and goes.

const LIFE := 2.6            ## seconds a banner shows
const SNAP_LIFE := 1.8       ## ...a snap alone
const DROP := 0.14           ## the drop-in
const FADE := 0.3            ## the fade at the end
const FLASH := 0.07          ## the plate's white frame as it lands
const SWEEP := 0.45          ## the glint crossing the plate, after the flash
const SUB_IN := 0.16         ## the tab sliding out from under the plate
const SUB_HOLD := 1.4        ## a tab that came late still shows this long
const STACK := 1.2           ## M92.4: a snap this soon after the last one joins the banner, under it
const PITCH := 13            ## M92.4: art px from one stacked strip to the next
## M93 (a mockup: only the preview sets `dock_fn`): instead of fading, the banner holds HOLD, folds
## into its buff chips (FOLD) and they fly to the buff bar (FLY each, STAGGER apart).
const HOLD := 1.3
const FOLD := 0.16
const FLY := 0.3
const STAGGER := 0.07
const MERGE := 0.9           ## a combo arriving this soon after a lone snap takes it as its tab

## What shows now and what waits: {secret, src, snap, readout, snap_src, sub_at} (secret "": a
## snap alone; snap "": no tab; sub_at: the banner's age when the tab came).
var queue: Array = []
var age := 0.0
## M93: where chip `i` of the banner docks (the parent's art px, the chip's top-left). Not set (the
## game): the banner fades as before. `docked`: the entry's chips arrived.
var dock_fn := Callable()
## M98.2: where the chip named so already sits (a link going x2 / x3 flies to its own chip);
## Vector2.INF or not set: dock_fn's next free seat.
var dock_name_fn := Callable()
signal docked(entry: Dictionary)
var _last := -1
## M127: a legendary's showcase (LegendShow) plays or waits: the banner holds still and hidden (its
## queue keeps; a snap that came with the legendary shows as its own strip after the showcase).
var hold := false:
	set(v):
		hold = v
		_last = -1
		queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 31   # over the rule banner
	visible = false


func showing() -> Dictionary:
	return queue[0] if not queue.is_empty() else {}


## The banner shows a SECRET COMBO plate now.
func is_secret() -> bool:
	return not queue.is_empty() and String(queue[0]["secret"]) != ""


## M93: the chips entry `e` folds into: [[kind, src, y of its strip on the banner], ...].
static func chips_of(e: Dictionary) -> Array:
	var out: Array = []
	var y := 0.0
	if String(e["secret"]) != "":
		out.append(["secret", String(e["src"]), 8.0, String(e["secret"])])
		y = float(KitReadout.combo_size(String(e["secret"]), (e.get("mods", []) as Array).size()).y)
	for st: Array in strips(e):
		out.append(["snap", String(st[2]), y, String(st[0])])   # M94.2: + the name (its glyph)
		y += PITCH
	return out


## M93: the banner's age when the hold ends and the fold begins (dock mode).
func hold_end() -> float:
	return maxf(DROP + HOLD, _last_at(queue[0]) + HOLD) if not queue.is_empty() else 0.0


func docking() -> bool:
	return dock_fn.is_valid() and not SaveGame.reduce_flashing()


func life() -> float:
	if queue.is_empty():
		return 0.0
	var e: Dictionary = queue[0]
	if dock_fn.is_valid():
		if not docking():
			return hold_end()
		return hold_end() + FOLD + FLY + STAGGER * maxi(0, chips_of(e).size() - 1)
	if String(e["secret"]) == "":
		return maxf(SNAP_LIFE, _last_at(e) + SUB_HOLD)
	# A tab that came late is held long enough to be read.
	return maxf(LIFE, _last_at(e) + SUB_HOLD) if String(e["snap"]) != "" else LIFE


## The banner's age when entry `e`'s newest strip came.
static func _last_at(e: Dictionary) -> float:
	var more: Array = e["more"]
	return float((more[more.size() - 1] as Array)[3]) if not more.is_empty() else float(e["sub_at"])


## M101.2: the snap tags every queued entry still holds, {tag: true} (their chips have not landed).
func held() -> Dictionary:
	var out := {}
	for e: Dictionary in queue:
		for st: Array in strips(e):
			out[String(st[0])] = true
	return out


## M92.4: every snap of entry `e`, top to bottom: [[tag, readout, src, at], ...].
static func strips(e: Dictionary) -> Array:
	if e.is_empty() or String(e["snap"]) == "":
		return []
	var out: Array = [[String(e["snap"]), String(e["readout"]), String(e["snap_src"]), float(e["sub_at"]), int(e.get("n", 1))]]
	out.append_array(e["more"] as Array)
	return out


## M117.3: `mods` the secret's modules (their icons under its name); none given: its first row's.
static func _entry(secret_name: String, snap_tag: String, mods: Array = []) -> Dictionary:
	var row := CardCombos.boost_row(snap_tag)
	if secret_name != "" and mods.is_empty():
		mods = CardCombos.members(secret_name)
	return {"mods": mods.duplicate(), "secret": secret_name, "src": CardCombos.source(secret_name) if secret_name != "" else "",
		"snap": snap_tag, "readout": String(row[4]) if row.size() > 4 else "",
		"snap_src": CardCombos.source(snap_tag) if snap_tag != "" else "", "sub_at": 0.0, "more": []}


## A secret combo formed. It takes the lone snap on screen as its tab if that one just came;
## otherwise it is the next banner.
func secret(name: String, mods: Array = []) -> void:
	for e: Dictionary in queue:
		if String(e["secret"]) == name:
			return
	if queue.size() == 1 and String(queue[0]["secret"]) == "" and age < MERGE:
		var tag := String(queue[0]["snap"])
		var more: Array = queue[0]["more"]
		queue[0] = _entry(name, tag, mods)
		queue[0]["more"] = more
		age = 0.0
	else:
		queue.append(_entry(name, "", mods))
	_wake()


## M98.2 (owner 2026-12-09): a strip's title: a link holding two or three seams says so, "RAPID
## LINK x2" (its readout is then the total, the caller's).
static func label(tag: String, n: int) -> String:
	return tag + (" x%d" % n if n > 1 else "")


## A snap bit. It hangs under the newest SECRET COMBO plate that has no tab yet; without one it
## is a strip of its own. M92.4 (owner 2026-12-07): snaps made together show together, one under
## another: a snap that comes within STACK of the newest banner's last strip joins that banner.
func snap(tag: String, n := 1, readout := "") -> void:
	for e: Dictionary in queue:
		# Already waiting or showing: a higher count takes its strip over (x2 becomes x3).
		if String(e["snap"]) == tag:
			if n > int(e.get("n", 1)):
				e["n"] = n
				e["readout"] = readout if readout != "" else String(e["readout"])
				queue_redraw()
			return
		for st: Array in e["more"]:
			if String(st[0]) == tag:
				if n > int(st[4]):
					st[4] = n
					st[1] = readout if readout != "" else String(st[1])
					queue_redraw()
				return
	for i in range(queue.size() - 1, -1, -1):
		var e: Dictionary = queue[i]
		if String(e["secret"]) != "" and String(e["snap"]) == "":
			var s := _counted(_entry(String(e["secret"]), tag), n, readout)
			s["sub_at"] = age if i == 0 else 0.0
			queue[i] = s
			_wake()
			return
	if not queue.is_empty():
		var at := queue.size() - 1
		var last: Dictionary = queue[at]
		if String(last["snap"]) != "" and (at > 0 or age - _last_at(last) < STACK):
			var one := _counted(_entry("", tag), n, readout)
			(last["more"] as Array).append([tag, String(one["readout"]), String(one["snap_src"]), age if at == 0 else 0.0, n])
			_wake()
			return
	queue.append(_counted(_entry("", tag), n, readout))
	_wake()


static func _counted(e: Dictionary, n: int, readout: String) -> Dictionary:
	e["n"] = n
	if readout != "":
		e["readout"] = readout
	return e


func clear() -> void:
	queue.clear()
	visible = false


func _wake() -> void:
	if not visible:
		age = 0.0
		_last = -1
	visible = true
	queue_redraw()


## Moves the banner by `real` seconds: the next one in the queue when this one is over.
func advance(real: float) -> void:
	if queue.is_empty():
		return
	age += real
	if age >= life():
		if dock_fn.is_valid():
			docked.emit(queue[0])
		queue.pop_front()
		age = 0.0
		visible = not queue.is_empty()


func _process(_delta: float) -> void:
	if queue.is_empty() or hold:
		return
	var now := Time.get_ticks_msec()
	if _last >= 0:
		advance(mini(now - _last, 50) / 1000.0)
	_last = now
	queue_redraw()


## The tab's slide, 0 (hidden under the plate) .. 1 (out).
func sub_out() -> float:
	if queue.is_empty() or String(queue[0]["snap"]) == "":
		return 0.0
	if SaveGame.reduce_flashing():
		return 1.0
	return clampf((age - float(queue[0]["sub_at"]) - (DROP + FLASH if float(queue[0]["sub_at"]) <= 0.0 else 0.0)) / SUB_IN, 0.0, 1.0)


func _draw() -> void:
	if queue.is_empty() or hold:
		return
	var e: Dictionary = queue[0]
	var calm := SaveGame.reduce_flashing()
	if docking() and age >= hold_end():
		_draw_dock(e)
		return
	var a := 1.0 if calm or dock_fn.is_valid() else clampf((life() - age) / FADE, 0.0, 1.0)
	var dy := 0.0 if calm else -roundf((1.0 - clampf(age / DROP, 0.0, 1.0)) * 12.0)
	var white := not calm and age >= DROP and age < DROP + FLASH
	var name := String(e["secret"])
	var tag := label(String(e["snap"]), int(e.get("n", 1)))
	var src := String(e["src"])
	var rd := String(e["readout"])
	var ssrc := String(e["snap_src"])
	var more: Array = e["more"]
	if name == "":
		var st := KitArt.tex_of("combo_snap|%s|%s|%d" % [tag, rd, int(white)], func() -> KitBuf:
			var b := KitReadout.combo_sub(tag, rd, ssrc, false)
			return b.flashed() if white else b)
		_draw_more(more, dy + PITCH, a)
		draw_texture(st, Vector2(-roundf(st.get_width() / 2.0), dy), Color(1, 1, 1, a))
		return
	var mods: Array = e.get("mods", [])
	var plate := KitArt.tex_of("combo_plate|%s|%s|%d" % [name, ",".join(PackedStringArray(mods)), int(white)], func() -> KitBuf:
		var icons: Array = []
		for id in mods:
			icons.append(KitCard.icon(String(id), CardModules.tag_of(String(id))))
		var b := KitReadout.combo_plate(name, src, icons, BuffBar.chip_buf("secret", name, src))
		return b.flashed() if white else b)
	var px := -roundf(plate.get_width() / 2.0)
	if tag != "":
		# The tab first: the plate covers it while it slides out.
		var sub := KitArt.tex_of("combo_sub|%s|%s" % [tag, rd], func() -> KitBuf: return KitReadout.combo_sub(tag, rd, ssrc))
		var out := sub_out()
		if out > 0.0:
			var sy := dy + plate.get_height() - 1.0 - roundf((1.0 - out) * (sub.get_height() - 1.0))
			if out >= 1.0:
				_draw_more(more, sy + PITCH, a)
			draw_texture(sub, Vector2(-roundf(sub.get_width() / 2.0), sy), Color(1, 1, 1, a))
	draw_texture(plate, Vector2(px, dy), Color(1, 1, 1, a))
	if calm or white:
		return
	# The glint: a slanted light bar crossing the plate once, then two sparks off its top corners.
	var t := (age - DROP - FLASH) / SWEEP
	if t >= 0.0 and t < 1.0:
		var gx := px + roundf(t * (plate.get_width() + 8.0)) - 8.0
		for j in range(2, plate.get_height() - 2):
			var x := gx + float((plate.get_height() - j) / 3)
			if x >= px + 2.0 and x <= px + plate.get_width() - 5.0:
				draw_rect(Rect2(x, dy + j, 3, 1), Color(1, 1, 1, 0.3 * a))
	var k := int((age - DROP) / 0.08)
	if age >= DROP and k < 3:
		var sp := KitArt.tex("fx_glint", k)
		draw_texture(sp, Vector2(px - 2.0, dy - 3.0))
		draw_texture(sp, Vector2(px + plate.get_width() - 3.0, dy - 3.0))


## M92.4: the snaps that came with the first one, stacked under it from `y` (the last first, so each
## slides out from under the one above it).
func _draw_more(more: Array, y: float, a: float) -> void:
	var calm := SaveGame.reduce_flashing()
	for i in range(more.size() - 1, -1, -1):
		var st: Array = more[i]
		var tag := label(String(st[0]), int(st[4]) if st.size() > 4 else 1)
		var rd := String(st[1])
		var ssrc := String(st[2])
		var out := 1.0 if calm else clampf((age - float(st[3])) / SUB_IN, 0.0, 1.0)
		if out <= 0.0:
			continue
		var tex := KitArt.tex_of("combo_snap|%s|%s|0" % [tag, rd], func() -> KitBuf: return KitReadout.combo_sub(tag, rd, ssrc, false))
		draw_texture(tex, Vector2(-roundf(tex.get_width() / 2.0), y + i * PITCH - roundf((1.0 - out) * PITCH)), Color(1, 1, 1, a))


## Polish (owner 2026-12-15: "show the icon during the combo title"): where entry `e`'s buff chip
## sits on its SECRET COMBO plate (this node's px, its top-left; Vector2.INF: no icon row, no chip).
static func plate_chip(e: Dictionary) -> Vector2:
	var name := String(e["secret"])
	var n := (e.get("mods", []) as Array).size()
	if name == "" or n < 2:
		return Vector2.INF
	var sz := KitReadout.combo_size(name, n, KitRoute.CHIP)
	var at := KitReadout.plate_chip_at(name, n, KitRoute.CHIP, KitRoute.CHIP_H)
	return Vector2(-roundf(sz.x / 2.0) + at.x, at.y)


## M93: the fold and the flight. Each strip of the banner shrinks to a 16 x 16 block in two flat
## steps (no scaling: a bar, then the chip), then the chip flies to its seat on the buff bar, whole
## px, easing out.
func _draw_dock(e: Dictionary) -> void:
	var t := age - hold_end()
	var list := chips_of(e)
	for i in list.size():
		var kind := String(list[i][0])
		var src := String(list[i][1])
		var from := Vector2(-8.0, float(list[i][2]))
		var rim: Array = BuffBar.rim_of(kind, src)
		var seat := plate_chip(e) if kind == "secret" else Vector2.INF
		if seat != Vector2.INF:
			# Polish (owner 2026-12-15): the chip was on the plate all along: the plate goes, the chip
			# stays in its seat through the fold, then flies from there.
			from = seat
			if t < FOLD:
				draw_texture(BuffBar.chip_tex(kind, String(list[i][3]), src), from)
				continue
		if t < FOLD:
			var w := 64.0 if t < FOLD / 2.0 else 30.0
			draw_rect(Rect2(-w / 2.0, from.y + 4.0, w, 8.0), KitArt.ink())
			draw_rect(Rect2(-w / 2.0 + 1.0, from.y + 5.0, w - 2.0, 6.0), rim[3])
			continue
		var f := clampf((t - FOLD - i * STAGGER) / FLY, 0.0, 1.0)
		var to: Vector2 = Vector2(dock_fn.call(i)) - position
		if dock_name_fn.is_valid():
			var own := Vector2(dock_name_fn.call(String(list[i][3])))
			if own != Vector2.INF:
				to = own - position
		var eased := 1.0 - (1.0 - f) * (1.0 - f)
		draw_texture(BuffBar.chip_tex(kind, String(list[i][3]), src, -1.0, f < 0.15), (from.lerp(to, eased)).round())
