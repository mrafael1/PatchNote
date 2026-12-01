extends Node2D
## M48.6b: the HUD on the player in the cabinet (PLAN 0.9.2; the mockup's hearts and dashPie):
## a row of hearts over the head and a pixel ring around the body that fills as the dash
## cools down (mint when ready). On the Survival path the hearts sit under the feet: the rounds
## are over the head. It shows what the rail's HP and DASH modules showed, from the same reading
## (RailState, the frame's snap).
##
## M48.6f (the mockup's ammoHud): on the Survival path the rounds over the head are pixel pips,
## one per chamber of the revolver's load (brass when loaded, dark when spent; while it reloads
## they light up in orange, left to right, as the reload runs), in a row 3 art px clear of the
## dash ring's top. A scavenged gun shows its ammo left in the kit's 3x5 digits (coral when low)
## in the same place. A passive on a battery (S11's) shows a small cell beside the player,
## filling with the charge left. The flat look's rounds (AmmoOverhead, added by the path) are
## hidden while this HUD rides the player and shown again when it goes.
##
## M69a (Survival's hot reload): while the sweep runs (HotReload.sweep in the snap), its bar rides
## over the player's head (HudKit.draw_sweep, SWEEP_Y), in every style; the hot rounds of a perfect
## reload are the last lit pips, drawn hot.
##
## The CabinetFrame adds it to the live player while the cabinet shows and frees it when it
## goes (no gameplay script knows it). Drawn on the view's art grid: one cell is CELL sim px
## (the 1280x720 sim is 384x216 art px). Presentation only: it reads the snap, writes nothing,
## draws no RNG; the low-HP beat is real time and still under reduce flashing.

const CELL := 720.0 / 216.0   ## one art px in sim px
const ABOVE := -20            ## the hearts' top, art px from the player's centre
const UNDER := 13             ## on the Survival path
const HEART_STEP := 8         ## a heart is 7 wide, 1 apart
const MAX_HEARTS := 10
const RING_R := 10
## M48.6f: the rounds' row (art px from the player's centre): its top, a pip's size and step.
const ROUNDS_Y := -19
const SWEEP_Y := -28          ## M69a: the sweep bar's top (art px), clear of the rounds and the hearts
const PIP := Vector2i(3, 5)
const PIP_STEP := 4
const MAX_PIPS := 8
## The battery cell beside the player (art px): its top-left, its size (the cap above it).
const CELL_AT := Vector2i(14, -4)
const CELL_SIZE := Vector2i(5, 9)
const LOW := 0.3              ## a battery or a gun's ammo under this share reads low
const C_LOADED := ["#fff0a0", "#ffd84a", "#c98a2e"]
const C_SPENT := "#4e3866"
const C_RELOAD := "#ff9a6b"
const C_CHARGE := "#6cf0c2"
const C_LOW := "#ff6b5a"
const C_WELL := "#33254a"
const C_AMMO := "#ffd84a"

var frame: Node   ## the CabinetFrame
var _hid: Node2D  ## the flat rounds this HUD hides (shown again when it goes)


func _ready() -> void:
	z_index = 50   # over the arena's bodies (and where the flat rounds drew)


func _exit_tree() -> void:
	if _hid != null and is_instance_valid(_hid):
		_hid.visible = true
	_hid = null


func reading() -> Dictionary:
	return frame.snap if frame != null and is_instance_valid(frame) else {}


## The hearts row: [full...] (true full, false empty); empty when HP is not live.
func hearts() -> Array[bool]:
	var out: Array[bool] = []
	var hp: Dictionary = reading().get("hp", {})
	if not hp.get("on", false):
		return out
	for i in mini(int(hp.max), MAX_HEARTS):
		out.append(i < int(hp.hp))
	return out


## The hearts go under the feet on the Survival path (its rounds are over the head).
## M62c: only while the rounds ride the player too; moved elsewhere, the hearts go back up.
func hearts_under() -> bool:
	return reading().get("path", {}).get("kind", &"") == &"ammo" and HudStyle.place(HudStyle.AMMO) == HudStyle.ON_PLAYER


## The row's top-left in art px from the player's centre.
func hearts_at() -> Vector2i:
	var n := hearts().size()
	return Vector2i(-((n * HEART_STEP - 1) / 2), UNDER if hearts_under() else ABOVE)


## The dash ring: {on, ready, frac} (frac 0..1 of the cooldown done).
func ring() -> Dictionary:
	var d: Dictionary = reading().get("dash", {})
	return {"on": bool(d.get("on", false)), "ready": bool(d.get("ready", true)), "frac": float(d.get("frac", 1.0))}


## The dash ring's box in art px from the player's centre (its outer ink ring included).
func ring_rect() -> Rect2i:
	var r := RING_R + 1
	return Rect2i(-r, -r, 2 * r + 1, 2 * r + 1)


# --- M48.6f: the rounds and the battery -----------------------------------------------------------

func _ammo() -> Dictionary:
	var p: Dictionary = reading().get("path", {})
	return p.get("ammo", {}) if p.get("kind", &"") == &"ammo" else {}


## What the rounds show: {kind: &"pips" / &"count" / &"", n: pips (the load), lit: loaded pips,
## reload: 0..1 (-1 not reloading), text: a scavenged gun's ammo left, low}.
func rounds() -> Dictionary:
	return HudKit.rounds_of(reading())   # M62b: shared with the panel and the corner plate


## The rounds' box in art px from the player's centre (empty with nothing to show).
func rounds_rect() -> Rect2i:
	var r := rounds()
	match r.kind:
		&"pips":
			var w := int(r.n) * PIP_STEP - (PIP_STEP - PIP.x)
			return Rect2i(-(w / 2), ROUNDS_Y, w, PIP.y)
		&"count":
			var w2 := String(r.text).length() * 4 - 1 + 2   # 3x5 digits, a 1-cell ink outline
			return Rect2i(-(w2 / 2), ROUNDS_Y, w2, 7)
	return Rect2i()


## The battery beside the player: {on, frac 0..1 of its charge, low}.
func battery() -> Dictionary:
	var d := _ammo()
	if d.is_empty() or String(d.get("battery_title", "")) == "" or float(d.get("battery", -1.0)) < 0.0:
		return {"on": false, "frac": 0.0, "low": false}
	var full := maxf(0.001, float(d.get("battery_full", 0.0)))
	var f := clampf(float(d.battery) / full, 0.0, 1.0)
	return {"on": true, "frac": f, "low": f < LOW}


func battery_rect() -> Rect2i:
	return Rect2i(CELL_AT + Vector2i(0, -1), CELL_SIZE + Vector2i(0, 1))


## The flat rounds (the path's AmmoOverhead on this player) hide while the cabinet draws its own.
func _hide_flat() -> void:
	if _hid != null and is_instance_valid(_hid):
		if _hid.visible:
			_hid.visible = false
		return
	var p := get_parent()
	var o: Node = p.get_node_or_null(^"AmmoOverhead") if p != null else null
	if o is Node2D:
		_hid = o as Node2D
		_hid.visible = false


func _process(_delta: float) -> void:
	if global_rotation != 0.0:
		global_rotation = 0.0
	_hide_flat()
	queue_redraw()


func _px(cell: Vector2) -> Vector2:
	return cell * CELL - Vector2(0.5, 0.5) * CELL


func _box(at: Vector2i, size: Vector2i, col: Color) -> void:
	draw_rect(Rect2(_px(Vector2(at)), Vector2(size) * CELL), col)


func _draw() -> void:
	if frame == null or not is_instance_valid(frame) or not frame.on:
		return
	var half := Vector2(0.5, 0.5) * CELL
	# M62b (PLAN v10 0.10.3): the HUD style decides what rides the player (ON THE PLAYER: the
	# hearts and the ring or the rounds, once A5 landed them); the battery cell stays in every style.
	var mid := HudStyle.place(HudStyle.DASH) == HudStyle.ON_PLAYER
	var r := ring()
	if r.on and mid:
		for rr: int in [RING_R - 1, RING_R, RING_R + 1]:
			CabinetArt.draw_ring(self, -half, rr, CELL, CabinetArt.c(&"ink"))
		var full: bool = r.ready or r.frac >= 1.0
		CabinetArt.draw_ring(self, -half, RING_R, CELL, CabinetArt.c(&"mint") if full else CabinetArt.c(&"orange"),
				1.0 if full else r.frac)
	if HudStyle.place(HudStyle.AMMO) == HudStyle.ON_PLAYER:   # M62c: the rounds are a piece of their own
		_draw_rounds()
	_draw_sweep()
	_draw_battery()
	_draw_count(r.on and mid)
	var row := hearts()
	if row.is_empty() or HudStyle.place(HudStyle.HP) != HudStyle.ON_PLAYER:
		return
	var at := hearts_at()
	var left := row.count(true)
	var beat := left > 0 and left <= 2 and row.size() > 2 and not SaveGame.reduce_flashing() \
			and sin(Time.get_ticks_msec() / 110.0) > 0.0
	for i in row.size():
		var cell := Vector2(at.x + i * HEART_STEP, at.y - (1 if beat and row[i] else 0))
		CabinetArt.hud(self, &"heart" if row[i] else &"heart_empty", cell * CELL - half, CELL)


## M69a: the hot reload's sweep: {} or HotReload.sweep's dictionary (on while it runs).
func sweep() -> Dictionary:
	return HudKit.sweep_of(reading())


## The sweep bar's box in art px from the player's centre.
func sweep_rect() -> Rect2i:
	return Rect2i(-(HudKit.SWEEP.x / 2), SWEEP_Y, HudKit.SWEEP.x, HudKit.SWEEP.y)


func _draw_sweep() -> void:
	var s := sweep()
	if bool(s.get("on", false)):
		HudKit.draw_sweep(self, _px(Vector2(sweep_rect().position)), s, CELL)


func _draw_rounds() -> void:
	var r := rounds()
	var box := rounds_rect()
	var ink := CabinetArt.c(&"ink")
	var hot_from := int(r.lit) - int(r.get("hot", 0))   # M69a: the hot rounds are the last lit pips
	if r.kind == &"pips" and CabinetArt.minimal():   # M66.1: brass capsules, a teal outline while reloading
		var s := PIP.y * CELL / 14.0
		for i in int(r.n):
			var c := _px(Vector2(box.position.x + i * PIP_STEP, box.position.y) + Vector2(PIP) * 0.5)
			if i < int(r.lit) and i >= hot_from:
				MinimalArt.disc(self, c, 3.2 * s, MinimalArt.WARM, MinimalArt.INK, 1.1)
			elif i < int(r.lit) and float(r.reload) >= 0.0:
				MinimalArt.stroke(self, MinimalArt.rrect_pts(Rect2(c - Vector2(3, 7) * s, Vector2(6, 14) * s), 3.0 * s), MinimalArt.PLAYER, 1.2)
			else:
				MinimalArt.round_pip(self, c, s, i < int(r.lit))
	elif r.kind == &"pips":
		for i in int(r.n):
			var at := Vector2i(box.position.x + i * PIP_STEP, box.position.y)
			_box(at, PIP, ink)
			var inner := at + Vector2i(1, 1)
			if i < int(r.lit):
				if float(r.reload) >= 0.0:
					_box(inner, Vector2i(1, 3), CabinetArt.hex(C_RELOAD))
				elif i >= hot_from:
					_box(inner, Vector2i(1, 3), CabinetArt.hex(HudKit.C_HOT))
				else:
					for k in 3:
						_box(inner + Vector2i(0, k), Vector2i.ONE, CabinetArt.hex(C_LOADED[k]))
			else:
				_box(inner, Vector2i(1, 3), CabinetArt.hex(C_SPENT))
	elif r.kind == &"count":
		var at := _px(Vector2(box.position + Vector2i(1, 1)))
		var t := String(r.text)
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, 1),
				Vector2(-1, 1), Vector2(1, -1)]:
			if CabinetArt.minimal():
				break   # M66.1: type on paper needs no outline
			CabinetArt.draw_digits(self, t, at + d * CELL, CELL, ink)
		CabinetArt.draw_digits(self, t, at, CELL, CabinetArt.hex(C_LOW if bool(r.low) else C_AMMO))


## M62c (PLAN v10 0.10.7): the count beside the player when the player put it there: the skull (or
## the clock) and the number in the kit's digits, right of the dash ring when that rides the player.
const COUNT_X := 9
const COUNT_X_RING := 14


## The count rides the player: {on, clock, text, zero, at (art px from the player's centre)}.
func count() -> Dictionary:
	var c: Dictionary = reading().get("count", {})
	var on := bool(c.get("on", false)) and HudStyle.place(HudStyle.COUNT) == HudStyle.ON_PLAYER
	var ring_on := bool(ring().on) and HudStyle.place(HudStyle.DASH) == HudStyle.ON_PLAYER
	return {"on": on, "clock": c.get("kind", &"bugs") == &"clock", "text": RailState.count_text(c) if on else "",
			"zero": int(c.get("n", 0)) <= 0, "at": Vector2i(COUNT_X_RING if ring_on else COUNT_X, -4)}


func _draw_count(_ring_on: bool) -> void:
	var c := count()
	if not c.on:
		return
	var at: Vector2i = c.at
	HudKit.draw_count_icon(self, _px(Vector2(at)), bool(c.clock), CELL)
	var p := _px(Vector2(at + Vector2i(10, 2)))
	var t := String(c.text)
	var ink := CabinetArt.c(&"ink")
	for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		CabinetArt.draw_digits(self, t, p + d * CELL, CELL, ink)
	CabinetArt.draw_digits(self, t, p, CELL, HudKit.count_color(bool(c.zero), bool(c.clock)))


func _draw_battery() -> void:
	var b := battery()
	if not b.on:
		return
	var ink := CabinetArt.c(&"ink")
	_box(CELL_AT + Vector2i(1, -1), Vector2i(3, 1), ink)   # the cap
	_box(CELL_AT, CELL_SIZE, ink)
	var well := Vector2i(CELL_SIZE.x - 2, CELL_SIZE.y - 2)
	_box(CELL_AT + Vector2i.ONE, well, CabinetArt.hex(C_WELL))
	var f := float(b.frac)
	var n := 0 if f <= 0.0 else maxi(1, roundi(f * well.y))
	if n > 0:
		_box(CELL_AT + Vector2i(1, 1 + well.y - n), Vector2i(well.x, n), CabinetArt.hex(C_LOW if bool(b.low) else C_CHARGE))
