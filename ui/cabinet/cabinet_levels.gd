class_name CabinetLevels
extends CabinetPacks
## M48.6e: the cabinet's level-up stage (PLAN 0.9.2 "Packs and cards", "Known gaps"; the
## mockup's S.levelUpFlow and S.evolveMoment). An Auto level-up's choices are drawn over the
## view as A's cards, one shape per kind: a weapon is A's cartridge card (its rarity's frame: plum,
## gold for a rare gun), a passive the peach round-top token, EVOLVE the ember forge card with
## its crown; the text sits inside each card's paper box (the short form; the focused card's
## full line runs under the row). Tags on the art: NEW, MAX (the rank this pick reaches is the
## cap), GIFT (the card the session gave first), READY (the passive that completes an evolve),
## FORGE. A card never says "lv 6 > 6": an upgrade that would start at the cap (the game does
## not draw one today) reads as a MAX pick.
##
## The PickPanel keeps the offer, the pause, the input delay, the keys (1-4), the focus and the
## mouse: its buttons are frameless hit areas under these cards (hit_rects). Which choices are
## drawn, from which stream and when is the PathRunner's, untouched. With the panel's `beats`
## (a real window) a pick takes OUTRO of real time inside the pause: the others drop, the
## chosen card pops and flies into its dock slot, then the pick lands as before. EVOLVE plays
## the evolve moment instead (EVO_TIME): the two parents' cartridges rise from the dock over a
## forge, spiral into its fire, a flash and a shake, the evolved cartridge slams in under the
## EVOLVED! stamp, then drops into its slot. No rays, no halo, no banner over a card. Under
## reduce flashing: fades only (EVO_REDUCE). Headless (bots, hashes) nothing takes time.
##
## Inherits the pack stage's fx (bursts, rings, the dither flash, the shake, the flights, the
## slot flash) and draws them into the Auto dock. Reads the panel, the dock and the runner;
## writes nothing. No RNG, no Tuning, no rules.

const ROW_TOP := 46          ## the cards' top in the view (art px)
const RISE := 0.42           ## a card rises in (inside the panel's input delay)
const RISE_STEP := 0.11
const EVO_TIME := 4.0        ## the evolve moment
const EVO_REDUCE := 2.0
const E_UP := 0.3            ## the cards drop away, then the parents rise
const E_ORBIT := 0.85        ## they reach their places over the forge
const E_HIT := 2.05          ## they meet in the fire: the hammer blow
const E_SLAM := 2.15         ## the evolved cartridge slams in
const E_FLY := 3.4           ## it drops into its dock slot
const FORGE := Vector2(120, 60)

var _evo := {}               ## the moment: {from, catalyst, into, rank, slot, from_tile, cat_tile, into_tile, t}
var _evo_len := 0.0
var _hit_done := false
var _slam_done := false
var _rise_t := 0.0


# --- The panel's side -----------------------------------------------------------------------------

func bind(p: PickPanel) -> void:
	if p == panel:
		return
	if panel != null and is_instance_valid(panel):
		if panel.levels == self:
			panel.levels = null
		if panel.picked.is_connected(_on_picked):
			panel.picked.disconnect(_on_picked)
	panel = p
	_reset()
	if panel != null:
		panel.levels = self
		if not panel.picked.is_connected(_on_picked):
			panel.picked.connect(_on_picked)


func _reset() -> void:
	super()
	_evo = {}
	_hit_done = false
	_slam_done = false


## The panel built a dressed level-up's hit areas: the cards' faces.
func dealt(p: PickPanel, _fresh := true) -> void:
	specs = []
	var o := p.offer
	if o == null:
		return
	var hints := Settings.key_hints()
	var ctx := p.card_ctx()
	for i in o.cards.size():
		specs.append(spec_of(o.cards[i], o.cap, key_label(i) if hints else "", o.evolve, ctx))
	if p.has_evolve():
		var nerf_s := 0.0
		if p.runner != null and is_instance_valid(p.runner) and p.runner.has_method(&"nerf_window"):
			nerf_s = float(p.runner.call(&"nerf_window"))
		specs.append(evolve_spec(o.evolve, key_label(o.cards.size()) if hints else "", nerf_s))
	active = true
	_t = 0.0
	_intro = 0.0
	_out_slot = -1
	queue_redraw()


## The flight (or the evolve moment) choice i takes after the press, in real seconds.
func outro_for(i: int) -> float:
	if _is_evolve(i):
		return EVO_REDUCE if _reduce() else EVO_TIME
	return OUTRO_REDUCE if _reduce() else OUTRO


func _is_evolve(i: int) -> bool:
	return i >= 0 and i < specs.size() and specs[i].get("tier") == &"evo"


## The pick's flight (or the moment) begins: where it lands.
func picking(p: PickPanel, i: int) -> void:
	_out_slot = -1
	var d := _dock()
	if _is_evolve(i):
		_start_evolve(p.offer.evolve)
		return
	if d != null and i >= 0 and i < p.offer.cards.size():
		var c: Dictionary = p.offer.cards[i]
		var item := bool(c.get("item", false))
		var s := int(d.call(&"slot_of", StringName(c.get("id", &""))))
		if s < 0 and c.get("kind") == &"new":
			s = int(d.call(&"free_slot", item))
		_out_slot = s
	if _reduce() or i < 0 or i >= specs.size():
		return
	var r := card_rect(i, specs.size())
	var ramp := ArcadePaint.tier_ramp(specs[i].get("tier", &"common"))
	ring(r.get_center(), 60, 0.36, ramp, 14)
	puff(r.position + Vector2(5, 5) * _a(), &"spark", ramp, 16)
	puff(r.end - Vector2(5, 15) * _a(), &"spark", &"white", 16)


## The two parents' slots hide while they are up in the view (the dock asks).
func hidden_ids() -> Array:
	if _evo.is_empty() or not _beats():
		return []
	return [_evo.from, _evo.catalyst]


func in_evolve() -> bool:
	return not _evo.is_empty()


func closed() -> void:
	_reset()


func _on_picked(o: PickOffer, index: int) -> void:
	if not active:
		return
	# The slots were found at the press (the dock still shows the hand before the pick applies).
	if o != null and _dock() != null and _beats():
		if index >= 0 and index < o.cards.size() and _out_slot >= 0:
			var c: Dictionary = o.cards[index]
			slot_flash(_out_slot, land_label(c), ArcadePaint.tier_ramp(&"passive" if bool(c.get("item", false)) else &"rare"))
		elif not _evo.is_empty() and int(_evo.get("from_slot", -1)) >= 0:
			var s2 := int(_evo.from_slot)
			slot_flash(s2, "EVOLVED!", &"evolve")
			if not _reduce():
				burst(_slot_point(s2), [&"gold", &"fuse", &"white"], 12, 110.0, CONFETTI)
	_evo = {}
	_out_slot = -1
	active = false
	specs = []
	queue_redraw()


## What a landed level card says over its slot: "LV 3 > 4", "NEW · LV 1", or the filler's.
static func land_label(c: Dictionary) -> String:
	var k: StringName = c.get("kind", &"")
	if k == PickOffer.HP:
		return "+1 MAX HP"
	if k == PickOffer.BOOST:
		return "+DAMAGE"
	if k == &"new":
		return "NEW · LV 1"
	return "LV %d > %d" % [int(c.get("rank", 1)) - 1, int(c.get("rank", 1))]


# --- Card faces -----------------------------------------------------------------------------------

## Level-up card `card` (PickOffer's) on a path capped at `cap` as a cabinet card spec: the
## weapon's rarity frame, the passive token, a filler on the plum frame. `evolve`: the offer's
## EVOLVE ({} none; its catalyst reads READY). `ctx`: PickPanel.card_ctx().
static func spec_of(card: Dictionary, cap: int, key := "", evolve := {}, ctx := {}) -> Dictionary:
	var d := LevelCard.data_for(card, cap, key, evolve, ctx)
	var id: StringName = card.get("id", &"")
	var to := int(d.to)
	var from := int(d.from)
	var at_cap := cap > 0 and from >= cap   # the Known gap: never "lv 6 > 6"
	var tags: Array = []
	var text: Array = []
	var spec := {"id": id, "fuse": false, "key": key, "recipe": "", "parents": [], "detail": String(card.get("text", "")),
			"kind": d.kind, "max": bool(d.max) or at_cap}
	match d.kind:
		LevelCard.KIND_FILLER:
			spec.tier = &"common"
			spec.art = &"filler"
			spec.id = d.icon
			spec.name = String(d.title)
			spec.rank = 0
			spec.pips = []
			text.append({"opts": [String(d.effect), String(d.effect).get_slice(",", 0) + "."], "c": &"ink"})
			text.append({"opts": ["bonus · this session", "bonus"], "c": &"pitch"})
		LevelCard.KIND_ITEM:
			spec.tier = &"passive"
			spec.art = &"passive"
			spec.name = String(d.title).to_upper()
			spec.rank = to
			spec.pips = [mini(from, 6), mini(to, 6)]
			if bool(d.ready):
				tags.append(["READY", ArcadePaint.PINK, ArcadePaint.INK])
			if bool(d.new):
				tags.append(["NEW", ArcadePaint.MINT, ArcadePaint.INK])
			var it := WeaponDB.item(id)
			var eff := String(d.effect)
			text.append({"opts": [eff, eff.get_slice(" (", 0), it.effect(to) if it != null else eff], "c": &"ink"})
			var pair := String(d.pair).replace("pairs with ", "pairs: ")
			text.append({"opts": [pair if pair != "" else "passive", "passive"], "c": &"pitch"})
		_:
			var wd := WeaponDB.get_weapon(id)
			var rarity: StringName = wd.rarity if wd != null else &"common"
			spec.tier = rarity if rarity in [&"common", &"rare"] else &"common"
			spec.name = String(d.title).to_upper()
			spec.rank = to
			spec.pips = [mini(from, 6), mini(maxi(to, from), 6)]
			if bool(d.given):
				tags.append(["GIFT", ArcadePaint.PINK, ArcadePaint.INK])
			if bool(spec.max):
				tags.append(["MAX", ArcadePaint.GOLD, ArcadePaint.INK])
			if bool(d.new):
				tags.append(["NEW", ArcadePaint.MINT, ArcadePaint.INK])
			var eff2 := String(d.effect)
			var bare := eff2.trim_prefix(String(d.title) + ": ")   # the name is on the card's plate
			bare = bare.left(1).to_upper() + bare.substr(1)
			var opts: Array = [bare, bare.get_slice(", next", 0), bare.get_slice(". ", 0).trim_suffix(".") + "."]
			if String(d.mech_name) != "":
				opts.append("%s: new trick" % d.mech_name)
				opts.append(String(d.mech_name) + ".")
			opts.append("New gun." if bool(d.new) else "Rank up.")
			text.append({"opts": opts, "c": &"ink"})
			var pitch := "weapon · new"
			if at_cap:
				pitch = "weapon · MAX"
			elif not bool(d.new):
				pitch = "weapon · lv %d > %d" % [from, to]
			text.append({"opts": [pitch, pitch.replace("weapon · ", "")], "c": &"pitch"})
	spec.tags = tags
	spec.text = text
	spec.sparks = spec.tier == &"rare"
	return spec


## The EVOLVE choice (PickOffer.evolve) as the forge card: the evolved gun on the flames, the
## crown, FORGE, both parents named in the box, the rank pips full.
static func evolve_spec(ev: Dictionary, key := "", nerf_s := 0.0) -> Dictionary:
	var d := LevelCard.data_for_evolve(ev, key, nerf_s)
	var eff := String(d.effect)
	var short := eff.replace(", a sweeping stream", "").replace("fire rate ", "")
	return {"tier": &"evo", "art": &"evo", "id": StringName(ev.get("into", &"")), "fuse": false, "kind": LevelCard.KIND_EVOLVE,
			"name": String(d.title).to_upper(), "rank": 0, "key": key, "pips": [6, 6], "recipe": "", "parents": [],
			"parent_ids": [ev.get("from", &""), ev.get("catalyst", &"")],
			"tags": [["FORGE", ArcadePaint.GOLD, ArcadePaint.INK]], "sparks": true, "max": true,
			"text": [{"opts": ["%s %d + %s" % [d.from_title, int(d.rank), d.item_title], "%s + %s" % [d.from_title, d.item_title]], "c": &"evo"},
					{"opts": [short + ".", eff.get_slice(",", 0) + ".", "evolves"], "c": &"ink"}],
			"detail": String(ev.get("text", ""))}


# --- Layout ---------------------------------------------------------------------------------------

func _dock() -> Node:
	var d: Variant = frame.get(&"auto_dock")
	return d if d != null and is_instance_valid(d) else null


func _slot_point(i: int) -> Vector2:
	var d := _dock()
	if d != null and i >= 0:
		return (d.call(&"slot_rect", i) as Rect2).get_center()
	return _view().position + Vector2(_view().size.x * 0.5, _view().size.y)


func card_rect(i: int, n: int) -> Rect2:
	var w := n * CabinetCard.W + (n - 1) * GAP
	return Rect2(_vp((384 - w) * 0.5 + i * (CabinetCard.W + GAP), ROW_TOP), Vector2(CabinetCard.W, CabinetCard.H) * _a())


func front() -> bool:
	return active and panel != null and panel.is_open() and panel.level_staged() and not specs.is_empty()


func showing() -> bool:
	return active and panel != null and (panel.is_open() or in_evolve())


## What the stage shows now (tests, captures): [{front, live, cards, rects}] or [].
func rows() -> Array:
	if not front():
		return []
	var rects: Array[Rect2] = []
	for i in specs.size():
		rects.append(card_rect(i, specs.size()))
	return [{"front": true, "live": panel.can_choose(), "cards": specs, "rects": rects}]


## The header's two lines.
func header() -> Array[String]:
	var lv := panel.offer.level if panel != null and panel.offer != null else 0
	var n := specs.size()
	return ["LEVEL %d" % lv, "pick 1 of %d · game paused" % n if n > 1 else "game paused"]


func footer() -> String:
	if not Settings.key_hints() or specs.is_empty():
		return "click a card"
	var keys := PackedStringArray()
	for i in specs.size():
		keys.append("[%s]" % key_label(i))
	var out := "%s choose" % " ".join(keys)
	for i in specs.size():
		if specs[i].get("tier") == &"evo":
			out += " · [%s] evolves" % key_label(i)
	return out


# --- The clock ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if panel != null and not is_instance_valid(panel):
		panel = null
		_reset()
	if panel == null:
		return
	if RunState.is_paused_for(RunState.MENU):
		return
	var dt := delta / maxf(Engine.time_scale, 0.001)
	if not live():
		if active:
			_reset()
		return
	_step_fx(dt)
	if active:
		_t += dt
		if not _evo.is_empty():
			_step_evolve(dt)
		if not panel.is_open() and _evo.is_empty():
			_end()
		queue_redraw()
	elif fx_live():
		queue_redraw()
	elif _fx_was:
		_fx_was = false
		queue_redraw()
	if fx_live():
		_fx_was = true


# --- The evolve moment ----------------------------------------------------------------------------

func _start_evolve(ev: Dictionary) -> void:
	var d := _dock()
	var from: StringName = ev.get("from", &"")
	var cat: StringName = ev.get("catalyst", &"")
	_evo = {"from": from, "catalyst": cat, "into": StringName(ev.get("into", &"")), "rank": int(ev.get("rank", 6)), "t": 0.0,
			"from_slot": int(d.call(&"slot_of", from)) if d != null else -1,
			"cat_slot": int(d.call(&"slot_of", cat)) if d != null else -1}
	_evo_len = EVO_REDUCE if _reduce() else EVO_TIME
	_hit_done = false
	_slam_done = false
	for t: Dictionary in (d.call(&"tiles") if d != null else []):
		if t.id == from:
			_evo["from_tile"] = t.duplicate()
		elif t.id == cat:
			_evo["cat_tile"] = t.duplicate()
	var into := WeaponDB.get_weapon(_evo.into)
	_evo["into_tile"] = {"kind": &"evo", "id": _evo.into, "name": (String(into.title) if into != null else "").to_upper(),
			"rank": 6, "rare": false, "rate": "", "nerfed": false, "label": "", "ready": false}
	if into != null and into.cooldown > 0.0 and not into.is_passive():
		# Its steady rate, or its launch rate when the session will arm the live nerf on it (the
		# dock then shows the same number).
		var cd := into.cooldown
		var r: Node = panel.runner if panel != null and is_instance_valid(panel.runner) else null
		if r != null and r.has_method(&"nerf_window") and float(r.call(&"nerf_window")) > 0.0:
			cd = float(into.launch_values.get("cooldown", into.launch_values.get(&"cooldown", cd)))
		_evo.into_tile.rate = "%d/S" % roundi(PathRunner.fire_rate(cd))


## The moment's progress in real seconds (-1: none).
func evolve_t() -> float:
	return float(_evo.get("t", -1.0)) if not _evo.is_empty() else -1.0


## The moment's beat now: &"drop" (the cards go), &"up" (the parents rise), &"spiral", &"hit",
## &"slam" (the evolved cartridge and the stamp), &"home" (it drops into the dock), &"" none.
func evolve_phase() -> StringName:
	var t := evolve_t()
	if t < 0.0:
		return &""
	if _reduce():
		return &"up" if t < 0.9 else (&"slam" if t < 1.7 else &"home")
	if t < E_UP:
		return &"drop"
	if t < E_ORBIT:
		return &"up"
	if t < E_HIT:
		return &"spiral"
	if t < E_SLAM:
		return &"hit"
	if t < E_FLY:
		return &"slam"
	return &"home"


func _step_evolve(dt: float) -> void:
	_evo.t = float(_evo.t) + dt
	var t := float(_evo.t)
	if _reduce():
		return
	var c := _centre()
	if t >= E_UP and t < E_HIT and int((t - dt) / 0.25) != int(t / 0.25):   # sparks up off the fire
		var k := int(t / 0.25)
		puff(c + Vector2((_sr(k, 3.0) - 0.5) * 80.0, 40.0 - _sr(k, 4.0) * 30.0) * _a(), &"spark", &"gold" if k % 2 else &"warm", 14)
	if t >= E_HIT and not _hit_done:
		_hit_done = true
		flash(ArcadePaint.SLIP, [12, 10, 8, 6, 4, 2, 1], 0.055)   # a dither flash, never a solid white frame
		shake(2.0)
		burst(c, [&"gold", &"fuse", &"epic", &"white"], 40, 300.0, SHARDS)
		burst(c, [&"gold", &"fuse", &"white"], 20, 200.0, CONFETTI)
		ring(c, 40, 0.55, &"gold", 6)
		ring(c, 32, 0.5, &"evolve", 6, 0.09)
		ring(c, 24, 0.45, &"white", 4, 0.18)
		puff(c + Vector2(-30, 20) * _a(), &"smoke_puff", &"smoke", 12)
		puff(c + Vector2(30, -20) * _a(), &"smoke_puff", &"smoke", 12)
	if t >= E_SLAM + 0.2 and not _slam_done:
		_slam_done = true
		shake(1.0)
		ring(c, 30, 0.4, &"evolve", 8)
		burst(c + Vector2(0, 36) * _a(), [&"gold", &"fuse", &"white"], 16, 200.0, CONFETTI)


## The moment's centre (window px): over the forge, a little above the view's middle.
func _centre() -> Vector2:
	return _vp(192, 96)


## The forge's flame height now (0..1.3).
func forge_height() -> float:
	var t := evolve_t()
	if t < 0.0:
		return 0.0
	if _reduce():
		return 0.5
	if t < E_UP:
		return 0.0
	if t < E_ORBIT:
		return 0.25
	if t < E_HIT:
		return 0.25 + 0.85 * clampf((t - E_ORBIT) / (E_HIT - E_ORBIT), 0.0, 1.0)
	if t < E_HIT + 0.5:
		return 1.3
	return 0.7


## Where the parents are now (window px, their top-left) and their size (art px per art px):
## [[pos, k], [pos, k]] ([] once they met).
func parents_now() -> Array:
	var t := evolve_t()
	if t < 0.0:
		return []
	var a := _a()
	var c := _centre()
	var tile_h := AutoPaint.H * 2.0 * a
	var out := []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var tw := AutoPaint.tile_w(&"weapon") * 2.0 * a
		var up_at := c + Vector2(side * 70.0 * a - tw * 0.5, -tile_h * 0.5 - 6 * a)
		if _reduce():
			if t >= 0.9:
				return []
			out.append([up_at, 2.0])
			continue
		if t < E_UP:
			return []
		if t < E_ORBIT:   # out of the dock, up to the forge in an arc
			var slot := int(_evo.get("from_slot" if i == 0 else "cat_slot", -1))
			var from := _slot_point(slot) - Vector2(AutoPaint.W, AutoPaint.H) * a * 0.5
			var k := _steps((t - E_UP) / (E_ORBIT - E_UP), 8)
			var mid := (from + up_at) * 0.5 + Vector2(0, -20) * a
			out.append([from.lerp(mid, k).lerp(mid.lerp(up_at, k), k), lerpf(1.0, 2.0, k)])
			continue
		if t >= E_HIT:
			return []
		# Two turns spiralling into the fire, the size dropping to 1 past 60 %.
		var u := _steps((t - E_ORBIT) / (E_HIT - E_ORBIT), 30)
		var ang := PI + pow(u, 1.4) * PI * 4.0 + (0.0 if i == 0 else PI)
		var r := 70.0 * (1.0 - u * u) + 2.0
		var sc := 2.0 if u < 0.6 else 1.0
		var p := c + Vector2(cos(ang) * r, sin(ang) * r * 0.42) * a
		out.append([p - Vector2(AutoPaint.W, AutoPaint.H) * sc * a * 0.5, sc])
	return out


## The evolved cartridge now: [pos (top-left, window px), k (size), alpha] ([] not yet / gone).
func evolved_now() -> Array:
	var t := evolve_t()
	if t < 0.0:
		return []
	var a := _a()
	var c := _centre()
	var size := Vector2(AutoPaint.W_EVO, AutoPaint.H) * 2.0 * a
	var rest := c - size * 0.5
	if _reduce():
		if t < 0.9:
			return []
		return [rest, 2.0, clampf((t - 0.9) / 0.3, 0.0, 1.0) * clampf((_evo_len - t) / 0.2, 0.0, 1.0)]
	if t < E_SLAM:
		return []
	if t < E_FLY:
		var e := (t - E_SLAM) / 0.33
		var dy := 0.0
		if e < 1.0:
			dy = [-15.0, -8.0, 2.0, -1.0, 0.0][mini(4, int(e * 5.0))]
		return [rest + Vector2(0, dy) * a, 2.0, 1.0]
	var slot := int(_evo.get("from_slot", -1))
	var to := _slot_point(slot) - Vector2(AutoPaint.W_EVO, AutoPaint.H) * a * 0.5
	var k := _steps((t - E_FLY) / maxf(0.01, _evo_len - E_FLY), 10)
	var mid := (rest + to) * 0.5 + Vector2(0, -30) * a
	return [rest.lerp(mid, k).lerp(mid.lerp(to, k), k), lerpf(2.0, 1.0, k), 1.0]


## The EVOLVED! stamp and the recipe line under the evolved cartridge: [stamp rect, line rect,
## alpha] ([] not shown).
func stamp_now() -> Array:
	var t := evolve_t()
	var ev := evolved_now()
	if ev.is_empty() or (not _reduce() and t >= E_FLY):
		return []
	var a := _a()
	var tile := Rect2(ev[0], Vector2(AutoPaint.W_EVO, AutoPaint.H) * float(ev[1]) * a)
	var ss := Vector2(72, 16) * 2.0 * a
	var stamp := Rect2(Vector2(tile.get_center().x - ss.x * 0.5, tile.position.y - ss.y + 8 * a), ss)
	var dy := 0.0
	if not _reduce():
		var e := (t - E_SLAM - 0.2) / 0.3
		if e < 0.0:
			return []
		if e < 1.0:
			dy = [-7.0, 3.0, 0.0][mini(2, int(e * 3.0))] * a
	stamp.position.y += dy
	var line := recipe_line()
	var size := CabinetLayout.text_px(2, float(frame.s()))
	var lw := ceilf(RailFrame.text_w(line, size, true) / a) + 8
	var lr := Rect2(Vector2(roundf(tile.get_center().x / a - lw * 0.5) * a, tile.end.y + 3 * a), Vector2(lw, 11) * a)
	return [stamp, lr, float(ev[2])]


## "PISTOL 6 + HASTE > MINIGUN".
func recipe_line() -> String:
	if _evo.is_empty():
		return ""
	var base := WeaponDB.get_weapon(_evo.from)
	var it := WeaponDB.item(_evo.catalyst)
	var into := WeaponDB.get_weapon(_evo.into)
	return "%s %d + %s > %s" % [(base.title if base != null else String(_evo.from)).to_upper(), int(_evo.rank),
			(it.title if it != null else String(_evo.catalyst)).to_upper(), (into.title if into != null else String(_evo.into)).to_upper()]


# --- Drawing --------------------------------------------------------------------------------------

func _draw() -> void:
	if not live():
		return
	if showing():
		if not _evo.is_empty():
			_draw_evolve()
		else:
			_draw_row()
	_draw_fx()


func _draw_header() -> void:
	var a := _a()
	var s: float = frame.s()
	var v := _view()
	var head := header()
	var big := CabinetLayout.text_px(3, s)
	var small := CabinetLayout.text_px(2, s)
	var tw := ceilf(RailFrame.text_w(head[0], big, true) / a) + 12
	var plate := Rect2(Vector2(roundf((v.get_center().x / a) - tw * 0.5) * a, v.position.y + 7 * a), Vector2(tw, 14) * a)
	CabinetArt.draw9_rect(self, &"plate_gold", plate, a)
	var font := UiTheme.pixel_font(true)
	var cap := big * 7.0 / 11.0
	var ty := roundf(plate.position.y + (plate.size.y - a - cap) * 0.5 - (font.get_ascent(big) - cap))
	RailFrame.text(self, Vector2(plate.position.x, ty), head[0], big, CabinetArt.c(&"ink"), true, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x)
	RailFrame.text(self, Vector2(v.position.x, plate.end.y + 4 * a), head[1], small, CabinetArt.c(&"metal"), false,
			HORIZONTAL_ALIGNMENT_CENTER, v.size.x)


func _draw_row() -> void:
	var a := _a()
	var s: float = frame.s()
	var v := _view()
	draw_rect(v, Color(CabinetArt.c(&"night"), SCRIM))
	var reduce := _reduce()
	var beats := _beats()
	var n := specs.size()
	var out: Array = panel.outro_progress()
	var out_i := int(out[0])
	var out_t := float(out[1]) * outro_for(out_i)
	if out_i < 0:
		_draw_header()
	var focus := panel.focused_choice()
	for i in n:
		var r := card_rect(i, n)
		var at := r.position
		var o := {"still": reduce}
		if beats and out_i < 0:
			var p := (_t - i * RISE_STEP) / RISE
			if reduce:
				o["alpha"] = clampf(_t / 0.2, 0.0, 1.0)
			elif p < 1.0:
				if p <= 0.0:
					continue
				var e := _steps(p, 7)
				at.y += (1.0 - e) * 40.0 * a - (12.0 * a if e >= 0.8 and e < 1.0 else 0.0)
				o["alpha"] = minf(1.0, e * 1.5)
		if out_i >= 0:
			if reduce:
				o["alpha"] = 1.0 - float(out[1])
			elif i == out_i:
				if out_t >= POP:
					continue
				at.y += [-12.0, -8.0, -9.0][mini(2, int(out_t / (POP / 3.0)))] * a
			else:
				var e2 := _steps(out_t / 0.35, 5)
				at.y += 67.0 * e2 * a
				o["alpha"] = 1.0 - e2
		elif i == focus and panel.can_choose():
			at.y -= 5.0 * a
		CabinetCard.draw(self, specs[i], _snap(at), a, s, o)
	if out_i >= 0 and not reduce and out_t >= POP and out_i < n and _out_slot >= 0:
		var from2 := card_rect(out_i, n).get_center() - Vector2(0, 9) * a
		var to := _slot_point(_out_slot)
		var k := _steps((out_t - POP) / (OUTRO - POP), 10)
		var mid := (from2 + to) * 0.5 - Vector2(0, 20.0 * a)
		var pos := from2.lerp(mid, k).lerp(mid.lerp(to, k), k)
		var mr := Rect2(_snap(pos - Vector2(ArcadePaint.MINI_W, ArcadePaint.MINI_H) * a * 0.5), Vector2(ArcadePaint.MINI_W, ArcadePaint.MINI_H) * a)
		if CabinetArt.minimal():
			MinimalCards.mini(self, specs[out_i].get("id", &""), specs[out_i].get("tier", &"common"), mr)
		else:
			draw_texture_rect(AutoPaint.mini_tex(specs[out_i].get("id", &""), specs[out_i].get("tier", &"common")), mr, false)
	if out_i < 0 and (_t >= RISE or not beats):
		var small := CabinetLayout.text_px(2, s)
		var width := v.size.x - 16 * a
		var x := v.position.x + 8 * a
		var fy := v.position.y + (ROW_TOP + CabinetCard.H + 4) * a
		var detail := focus_detail()
		if detail != "":
			var ds := RailFrame.fit(detail, small, width, false, 11)
			RailFrame.drop_text(self, Vector2(x, fy), detail, ds, CabinetArt.c(&"slip"), CabinetArt.c(&"ink"), a, false,
					HORIZONTAL_ALIGNMENT_CENTER, width)
		var keys := footer()
		RailFrame.text(self, Vector2(x, fy + 10 * a), keys, RailFrame.fit(keys, small, width, false, 11),
				CabinetArt.c(&"metal"), false, HORIZONTAL_ALIGNMENT_CENTER, width)


## A cartridge `t` (CabinetAutoDock.tiles' shape) with its top-left at `at`, `k` art px per art
## px (2: up in the view), `alpha`.
func _draw_tile(t: Dictionary, at: Vector2, k: float, alpha := 1.0) -> void:
	var a := _a() * k
	var d := _dock()
	var spec := {"kind": t.get("kind", &"weapon"), "id": t.get("id", &""), "rank": int(t.get("rank", 0)),
			"rare": bool(t.get("rare", false)), "rate": String(t.get("rate", "")), "nerfed": false,
			"phase": 0 if _reduce() else int(_t * 7.0) % 5}
	var r := Rect2(_snap(at), Vector2(AutoPaint.tile_w(spec.kind), AutoPaint.H) * a)
	if CabinetArt.minimal():   # M66.1: the paper cartridge
		MinimalCards.tile(self, spec, r, a, alpha)
	else:
		draw_texture_rect(AutoPaint.tile_tex(spec), r, false, Color(1, 1, 1, alpha))
	if d == null:
		return
	var nr: Rect2 = d.call(&"name_rect", t, Rect2(Vector2.ZERO, r.size / k))
	nr = Rect2(r.position + nr.position * k, nr.size * k)
	var size := RailFrame.fit(String(t.get("name", "")), CabinetLayout.text_px(roundi(2 * k), float(frame.s())), nr.size.x, false, 11)
	var col := CabinetArt.c(&"gold") if t.get("kind") == &"evo" else (CabinetArt.c(&"ink") if t.get("kind") == &"pas" or bool(t.get("rare", false)) \
			else CabinetArt.hex(AutoPaint.NAME_PAPER))
	var font := UiTheme.pixel_font()
	var cap := size * 7.0 / 11.0
	var y := roundf(nr.position.y + (nr.size.y - cap) * 0.5 - (font.get_ascent(size) - cap))
	RailFrame.text(self, Vector2(nr.position.x, y), String(t.get("name", "")), size, Color(col, alpha), false,
			HORIZONTAL_ALIGNMENT_CENTER, nr.size.x)


func _draw_evolve() -> void:
	var a := _a()
	var v := _view()
	var t := evolve_t()
	var reduce := _reduce()
	var phase := evolve_phase()
	draw_rect(v, Color(CabinetArt.c(&"night"), minf(0.8, SCRIM + 0.15)))
	var off := _shake_offset()
	# The forge: its fire on the iron bed, under the moment's centre.
	var c := _centre()
	var fo := _snap(Vector2(c.x - FORGE.x * 0.5 * a, c.y + 20 * a)) + off
	var fh := forge_height()
	var falpha := 1.0
	if reduce:
		falpha = clampf(t / 0.3, 0.0, 1.0) * clampf((_evo_len - t) / 0.3, 0.0, 1.0)
	elif phase == &"up":
		falpha = clampf((t - E_UP) / 0.2, 0.0, 1.0)
	elif phase == &"home":   # the fire dies down as the cartridge drops home
		falpha = clampf(1.0 - (t - E_FLY) / 0.3, 0.0, 1.0)
	if phase != &"drop" and fh > 0.0 and CabinetArt.minimal():   # M66.1: the forge as two rings
		var fc := Vector2(c.x, c.y + 20 * a + FORGE.y * 0.5 * a) + off
		var grow := 0.0 if reduce else 0.06 * sin(t * 9.0)
		MinimalArt.disc(self, fc, fh * a * (0.45 + grow), MinimalArt.a(MinimalArt.GOLD, 0.18 * falpha), Color(MinimalArt.GOLD, falpha), 2.0)
		MinimalArt.ring(self, fc, fh * a * 0.28, Color(MinimalArt.WARM, 0.8 * falpha), 1.5)
	elif phase != &"drop" and fh > 0.0:
		for rr: Array in AutoPaint.forge_rects(fh, 0 if reduce else int(t * 7.0)):
			draw_rect(Rect2(fo + Vector2(rr[0], rr[1]) * a, Vector2(rr[2], rr[3]) * a), Color(CabinetArt.hex(rr[4]), falpha))
	# The level cards dropping away (the first beat).
	if phase == &"drop":
		var e := _steps(t / E_UP, 5)
		for i in specs.size():
			var r := card_rect(i, specs.size())
			CabinetCard.draw(self, specs[i], _snap(r.position + Vector2(0, 67.0 * e * a)), a, float(frame.s()),
					{"alpha": 1.0 - e, "still": true})
	# The parents, up from the dock and into the fire.
	var ps := parents_now()
	for i in ps.size():
		var tile: Dictionary = _evo.get("from_tile" if i == 0 else "cat_tile", {})
		if tile.is_empty():
			continue
		var alpha := 1.0
		if reduce:
			alpha = clampf(t / 0.3, 0.0, 1.0) * clampf((0.9 - t) / 0.2, 0.0, 1.0)
		_draw_tile(tile, (ps[i][0] as Vector2) + off, float(ps[i][1]), alpha)
	# The evolved cartridge, the stamp, the recipe line.
	var ev := evolved_now()
	if not ev.is_empty():
		_draw_tile(_evo.into_tile, (ev[0] as Vector2) + off, float(ev[1]), float(ev[2]))
	var st := stamp_now()
	if not st.is_empty():
		var alpha2 := float(st[2])
		if CabinetArt.minimal():
			MinimalCards.word(self, st[0], "EVOLVED!", MinimalArt.GOLD, alpha2)
		else:
			draw_texture_rect(AutoPaint.evolved_tex(), st[0], false, Color(1, 1, 1, alpha2))
		var lr: Rect2 = st[1]
		if alpha2 >= 0.99:
			CabinetArt.draw9_rect(self, &"cap_ink", lr, a)
		else:
			draw_rect(lr, Color(CabinetArt.c(&"ink"), alpha2))
		var size := CabinetLayout.text_px(2, float(frame.s()))
		var font := UiTheme.pixel_font(true)
		var cap := size * 7.0 / 11.0
		var ty := roundf(lr.position.y + (lr.size.y - a - cap) * 0.5 - (font.get_ascent(size) - cap))
		RailFrame.text(self, Vector2(lr.position.x, ty), recipe_line(), size, Color(CabinetArt.c(&"gold"), alpha2), true,
				HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
