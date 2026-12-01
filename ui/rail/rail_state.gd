class_name RailState
extends RefCounted
## M48.5a: one read of everything the rail's modules show, from the live game (presentation
## state only: no RNG, no writes, no Tuning edits). The rail reads it every frame and redraws a
## module only when its part changed. Every module exists only once its basic or path is live
## ("nothing exists by default"): a missing one is `on: false`.
##
## The dash fill: Dasher keeps its cooldown private and its total depends on the move (dash,
## grapple, grapple miss, teleport), so the rail tracks the peak of `_cooldown_left` since it
## last read zero (`peak`, kept by the caller) and fills by left / peak.

## The reading: {version, kills, hp, dash, path} (each a Dictionary).
static func read(game: Node, peak: Dictionary) -> Dictionary:
	var out := {"version": SaveGame.version().label(), "stage": 0, "title": ""}
	var s := RunState.session
	if s != null and s.roam:
		out.version_note = GameHost.ROAM_PILL   # M64.5: the road's end roams while the finale is built (the marquee's pill only)
	if s != null:
		out.stage = s.stage
		out.title = s.title
	var player: Node = game.get(&"player") if game != null else null
	if not is_instance_valid(player):
		player = null
	out.kills = {"on": Unlocks.has_basic(&"enemies"), "n": RunState.kills}
	out.hp = _hp(game, player)
	out.dash = _dash(player, peak)
	out.path = _path(game)
	out.parts = _parts(game)
	out.count = _count(game, out.path)
	return out


## M48.6b (PLAN 0.9.2, the view's corner plate): what is left to the session's goal, counting
## down: {on, kind, n}. `bugs`: a `clear` session's fixed set left (its budget plus its spawn
## cues, less the kills; never under the enemies still alive), or a kills goal less the kills.
## `clock`: the seconds left of a survive goal, or, on the Survival path, of the session's time
## limit. `on` false: the session has no count (a script, stop, overrun, stages or boss goal;
## no session).
static func _count(game: Node, path: Dictionary) -> Dictionary:
	var d := {"on": false, "kind": &"bugs", "n": 0}
	var s := RunState.session
	var genre: Variant = game.get(&"genre") if game != null else null
	var loop: Variant = genre.get(&"run_loop") if genre is Node and is_instance_valid(genre) else null
	if s == null or loop == null or loop.goal == &"":
		return d
	# M65a (PLAN 0.13.1 decision 1): the boss is the kill plate. Until it leaves its corner the plate
	# shows the player's kills; rattling, its number flickers to "?" (reduce flashing: a still "!").
	var fight: Variant = genre.get(&"count_fight") if genre is Node and is_instance_valid(genre) else null
	if fight != null and is_instance_valid(fight):
		d.on = bool(fight.call(&"plate_shown"))
		d.n = int(fight.get(&"kills_from"))
		if bool(fight.call(&"plate_rattles")):
			d["shake"] = true
			if SaveGame.reduce_flashing():
				d["text"] = "%d!" % d.n
			elif (Time.get_ticks_msec() / 166) % 3 == 0:
				d["text"] = "?"
		return d
	if s.roam:   # M64.5: the road's end has no goal: the plate counts the kills up
		d.on = true
		d.n = RunState.kills
		return d
	var clear: bool = loop.has_end(SessionDef.CLEAR) and int(loop.enemy_total) >= 0
	var survive: bool = loop.goal == SessionDef.SURVIVE
	var capped: bool = path.get("kind", &"") == &"ammo" and float(loop.time_limit) > 0.0 \
			and (clear or loop.goal == SessionDef.KILLS)
	if survive or capped:
		var total := float(loop.goal_value) if survive else float(loop.time_limit)
		d.on = true
		d.kind = &"clock"
		d.n = ceili(maxf(0.0, total - float(loop.goal_clock)) - 0.0001)
	elif clear:
		d.on = true
		d.n = maxi(maxi(0, int(loop.enemy_total) + s.cue_spawn_total() - RunState.kills), RunLoop.enemies_left())
	elif loop.goal == SessionDef.KILLS:
		d.on = true
		d.n = maxi(0, int(loop.goal_value) - RunState.kills)
	return d


## M48.6b: the corner plate's text: the bugs left ("13"), or the time left ("1:12").
static func count_text(d: Dictionary) -> String:
	var n := int(d.get("n", 0))
	if d.has("text"):
		return String(d.text)   # M65a: the rattling plate's "?" / "!"
	return "%d:%02d" % [n / 60, n % 60] if d.get("kind", &"bugs") == &"clock" else str(n)


## M50.3c: a level in parts: {part, of, door} (of 0 = one arena, nothing shown).
static func _parts(game: Node) -> Dictionary:
	var d := {"part": 0, "of": 0, "door": false}
	var genre: Variant = game.get(&"genre") if game != null else null
	var loop: Variant = genre.get(&"run_loop") if genre is Node and is_instance_valid(genre) else null
	if RunState.session == null or loop == null or loop.stages == null or loop.stages.size() <= 1:
		return d
	d.part = int(loop.stage_index) + 1
	d.of = int(loop.stages.size())
	d.door = bool(loop.exit_open) and not bool(loop.exit_reached)
	return d


static func _hp(game: Node, player: Node) -> Dictionary:
	var d := {"on": Unlocks.has_basic(&"health"), "hp": 0, "max": 0, "hits": 0}
	var health := Component.find(player, Health) as Health if player != null else null
	if health == null:
		d.on = false
		return d
	d.hp = maxi(0, ceili(health.hp() - 0.001))
	d.max = maxi(1, ceili(health.max_hp() - 0.001))
	var runner: Node = game.get(&"session_runner") if game != null else null
	if is_instance_valid(runner):
		d.hits = int(runner.get(&"hits"))
	return d


static func _dash(player: Node, peak: Dictionary) -> Dictionary:
	var d := {"on": false, "label": "dash", "style": "classic", "ready": true, "frac": 1.0,
			"left": 0.0, "total": 0.0, "key": InputSetup.expand_keys("{key:dash}")}
	if player == null or not Unlocks.has_basic(&"dash") or bool(player.get(&"dash_locked")):
		return d
	var dasher := Component.find(player, Dasher) as Dasher
	if dasher == null:
		return d
	d.on = true
	d.label = dasher.label()
	d.style = String(dasher.style)
	var left := maxf(0.0, float(dasher.get(&"_cooldown_left")))
	var top := float(peak.get("top", 0.0))
	if left <= 0.0:
		top = 0.0
	elif left > top:
		top = left
	peak["top"] = top
	if top > 0.0:
		peak["last"] = top
	d.ready = dasher.is_ready()
	d.left = left
	d.total = float(peak.get("last", 0.0))
	d.frac = 1.0 if top <= 0.0 else clampf(1.0 - left / top, 0.0, 1.0)
	return d


static func _path(game: Node) -> Dictionary:
	var runner: Node = game.get(&"path_runner") if game != null else null
	var d := {"kind": &"", "id": &""}
	if not is_instance_valid(runner) or runner.get(&"def") == null:
		return d
	var def: PathDef = runner.get(&"def")
	d.id = runner.get(&"path_id")
	d["title"] = def.title if def.title != "" else String(d.id)   # M50.7: the caption's word
	var lo: Loadout = runner.call(&"loadout")
	if lo == null:
		return d
	match def.growth:
		&"cards":
			d.kind = &"hand"
			d.hand = _hand(runner, lo)
			d.pack = _pack(runner, def)
		&"levelups":
			d.kind = &"items"
			d.items = _items(runner, lo, def)
		&"pickups":
			d.kind = &"ammo"
			d.ammo = _ammo(runner, lo)
	return d


static func _hand(runner: Node, lo: Loadout) -> Dictionary:
	var cards: Array[Dictionary] = []
	for i in lo.slots.size():
		var w := lo.slots[i]
		var dr := DrawShot.ring(lo, i)   # M69b: the draw shot's ring (every look draws it from here)
		var parents: Array[String] = []
		for p in w.def.parents:
			var pd := WeaponDB.get_weapon(p)
			parents.append(pd.title if pd != null else String(p))
		# M48.6d: the cabinet's dock draws the weapon's own art and its tier's slot (id, tier, parent_ids).
		cards.append({"title": w.def.title, "rank": w.rank, "active": i == lo.active, "deep": w.deep(),
				"levels": WeaponCurve.levels_of(w.def, w.rank) if w.deep() else ([] as Array[int]),
				"fused": w.def.is_fusion(), "parents": parents, "icon": w.def.icon,
				"key": InputSetup.expand_keys("{key:weapon_%d}" % (i + 1)),
				"id": w.def.id, "tier": w.def.rarity, "parent_ids": Array(w.def.parents),
				"ring": float(dr.ring), "full": bool(dr.full), "armed": bool(dr.armed), "draw": String(dr.shape)})
	# M50.7 review: while the pack's fuse shows its two parents, the rail's hand shows them too
	# (the fused card would give the result away before it flips in).
	var panel: Node = runner.get(&"panel")
	if is_instance_valid(panel) and panel.has_method(&"fuse_hand"):
		var parents: Array = panel.call(&"fuse_hand")
		if not parents.is_empty():
			cards.clear()
			for h: Dictionary in parents:
				var pw := WeaponDB.get_weapon(h.id)
				cards.append({"title": String(h.title), "rank": int(h.rank), "active": false, "deep": false,
						"levels": [] as Array[int], "fused": false, "parents": [] as Array[String],
						"icon": pw.icon if pw != null else &"", "key": "",
						"id": StringName(h.id), "tier": pw.rarity if pw != null else &"common", "parent_ids": [],
						"ring": -1.0, "full": false, "armed": false, "draw": ""})
	var link := int(runner.call(&"link_state")) if runner.has_method(&"link_state") else 0
	var widget: Node = runner.call(&"widget")
	var misfuse := is_instance_valid(widget) and widget.has_method(&"misfusing") and bool(widget.call(&"misfusing"))
	var d := {"cards": cards, "max": maxi(lo.max_slots, 1), "link": link, "misfuse": misfuse, "draw_live": lo.draw_shot,
			"misfuse_title": String(widget.call(&"misfuse_title")) if misfuse else "", "recipe": "", "pair": "",
			"pack_open": runner.has_method(&"pack_on_screen") and int(runner.call(&"pack_on_screen")) > 0}
	if link > 0:
		var pair := BoosterPack.recipe_pair(lo)
		if pair.size() == 3:
			var f := WeaponDB.get_weapon(pair[2])
			d.recipe = f.title if f != null else String(pair[2])
			d.pair = "%s + %s" % [lo.slots[0].def.title.to_lower(), lo.slots[1].def.title.to_lower()]
	return d


static func _pack(runner: Node, def: PathDef) -> Dictionary:
	var meter: RefCounted = runner.call(&"meter")
	var every := maxi(1, def.pack_every)
	var d := {"on": def.pack_every > 0 and meter != null and meter.has_method(&"kills_left"),
			"x": 0, "every": every, "left": -1, "next": 1, "stack": 0, "key": "", "waiting": 0, "cards_next": 3}
	if not d.on:
		return d
	# M50.6: the packs waiting on the stack and the key that opens the top one.
	d.stack = int(runner.call(&"pack_stack")) if runner.has_method(&"pack_stack") else 0
	d.key = PathRunner.open_key() if Settings.key_hints() else ""
	var kills := int(meter.get(&"kills"))
	var cards := int(meter.get(&"cards"))
	d.x = clampi(kills - cards * every, 0, every)
	d.left = int(meter.call(&"kills_left"))
	# M50.7: "pack N" is the next one earned after those opened and those waiting (carried from
	# the last session included), and the next pack's real card count (S8's pool shows 2).
	# The pack on screen is in packs_opened and still on the stack until its pick: counted once.
	var showing := int(runner.call(&"pack_on_screen")) if runner.has_method(&"pack_on_screen") else 0
	d.waiting = maxi(0, d.stack - showing)
	# M64.7 (item 8): the waiting packs by tier and the merges so far (the dock's chips and slide).
	d.tiers = runner.call(&"tiers_waiting") if runner.has_method(&"tiers_waiting") else PackedInt32Array([d.waiting, 0, 0])
	d.golds = int(runner.get(&"golds_made")) if runner.get(&"golds_made") != null else 0
	d.plats = int(runner.get(&"plats_made")) if runner.get(&"plats_made") != null else 0
	d.pointing = runner.has_method(&"pointing_at") and bool(runner.call(&"pointing_at", &"packs"))
	var opened: int = int(runner.get(&"packs_opened")) if runner.get(&"packs_opened") != null else cards - d.stack
	d.next = maxi(cards, opened + d.stack - showing) + 1
	var lo: Loadout = runner.call(&"loadout") if runner.has_method(&"loadout") else null
	d["cards_max"] = d.cards_next
	if lo != null and runner.has_method(&"offer_pool"):
		var pool: Array[StringName] = runner.call(&"offer_pool")
		var n := BoosterPack.candidates(lo, pool).size()
		d.cards_next = mini(3, n)
		# M50.7 review: an epic card (a built fusion, its own roll) can add one more; the rail cannot
		# know the roll, so it says both.
		var epics: bool = def.epic_chance > 0.0 and runner.has_method(&"fusion_live") and bool(runner.call(&"fusion_live")) 				and not BoosterPack.epic_ids(lo, pool).is_empty()
		d.cards_max = mini(3, n + (1 if epics else 0))
	return d


## M50.7: the PACK module's line for a pack of n cards: "pick 1 of 2" (a 1-card pack applies by
## itself: "1 card: no choice"). Review: `most` > n when an epic card may join ("pick 1 of 2 or 3").
static func pick_line(n: int, most := -1) -> String:
	if most > n:
		return "pick 1 of %d or %d" % [n, most] if n >= 2 else "1 card, or pick 1 of %d" % most
	return "pick 1 of %d" % n if n >= 2 else "1 card: no choice"


static func _items(runner: Node, lo: Loadout, def: PathDef) -> Dictionary:
	var cap := lo.rank_cap if lo.rank_cap > 0 else Loadout.MAX_RANK
	var weapons: Array[Dictionary] = []
	var passives: Array[Dictionary] = []
	var passive_slots := def.max_passives
	if def.shared_slots:
		# M50.4a (Auto depth T7): every weapon (passive-mode ones too) in the shared weapon
		# slots; the passive slots are the items' (M50.4b).
		for w in lo.weapons():
			# M48.6e: the cabinet's cartridges also read the id, the tier, the live launch numbers
			# and the shots a second (an aimed gun's; 0 for a passive-mode one).
			weapons.append({"title": w.def.title, "rank": w.rank, "icon": w.def.icon, "evo": w.def.is_evolution(),
					"id": w.def.id, "tier": w.def.rarity, "launch": not w.launch.is_empty(),
					"rate": 0.0 if w.def.is_passive() else PathRunner.fire_rate(float(w.value(&"cooldown")))})
		for it in lo.items:   # M50.4b: the passive items, rank = their level
			passives.append({"title": it.def.title, "rank": it.level, "icon": it.def.icon, "id": it.def.id})
		passive_slots = def.max_items
	else:
		for w in lo.slots:
			weapons.append({"title": w.def.title, "rank": w.rank, "icon": w.def.icon})
		for w in lo.passives:
			passives.append({"title": w.def.title, "rank": w.rank, "icon": w.def.icon})
	var meter: RefCounted = runner.call(&"meter")
	# M50.4c1: the bottom line's evolve hint ("" none: the rail's own "next level" line).
	var hint := String(runner.call(&"evolve_hint")) if runner.has_method(&"evolve_hint") else ""
	var d := {"weapons": weapons, "passives": passives, "slots": maxi(1, def.max_slots),
			"passive_slots": passive_slots, "cap": cap, "hint": hint,
			"level": int(meter.get(&"level")) if meter != null else 1,
			"xp": float(meter.call(&"progress")) if meter != null and meter.has_method(&"progress") else 0.0}
	if def.shared_slots:
		_preview(d, runner, lo)   # M50.4f: the open level-up's focused choice
		_auto_more(d, runner, lo, def)
	return d


## M48.6e (the cabinet's XP bar and Auto dock): the gems toward the next level (`gems`, `need`),
## a level-up owed (`owed`), how many choices the next level-up shows (`next_choices`), the evolve pair (`evo`: {ready,
## from, catalyst, into, from_title, cat_title, into_title}, {} none) and the evolved weapons
## the AI's live nerf already patched (`nerfed`). Reads only: PickOffer.candidate and the
## PathRunner's evolve_option / steer draw nothing.
static func _auto_more(d: Dictionary, runner: Node, lo: Loadout, def: PathDef) -> void:
	var meter: RefCounted = runner.call(&"meter")
	d.gems = int(meter.get(&"gems")) if meter != null else 0
	d.need = int(meter.call(&"next_need")) if meter != null and meter.has_method(&"next_need") else -1
	d.owed = runner.has_method(&"pending_picks") and int(runner.call(&"pending_picks")) > 0
	var n := 0
	if runner.has_method(&"offer_pool"):
		var pool: Array[StringName] = runner.call(&"offer_pool")
		for id in pool:
			if not PickOffer.candidate(lo, def, id).is_empty():
				n += 1
	var ev: Dictionary = runner.call(&"evolve_option") if runner.has_method(&"evolve_option") else {}
	d.next_choices = (mini(3, n) if n > 0 else 2) + (0 if ev.is_empty() else 1)
	d.evo = {}
	var from: StringName = &""
	if not ev.is_empty():
		from = ev.from
	elif runner.has_method(&"evolve_live") and bool(runner.call(&"evolve_live")):
		var made: Variant = runner.get(&"evolutions")
		if made is Array and (made as Array).size() < PathRunner.MAX_EVOLUTIONS:
			from = runner.call(&"steer", lo)
	if from != &"":
		var into := WeaponDB.get_weapon(WeaponDB.evolution_for(from))
		var base := WeaponDB.get_weapon(from)
		if into != null and base != null:
			var it := WeaponDB.item(into.catalyst)
			d.evo = {"ready": not ev.is_empty(), "from": from, "catalyst": into.catalyst, "into": into.id,
					"from_title": base.title, "cat_title": it.title if it != null else String(into.catalyst),
					"into_title": into.title}
	var nerfed: Array[StringName] = []
	var nerf: Variant = runner.get(&"nerf")
	if nerf is Dictionary and not (nerf as Dictionary).is_empty() and float((nerf as Dictionary).get("t_landed", -1.0)) >= 0.0:
		nerfed.append(StringName((nerf as Dictionary).id))
	d.nerfed = nerfed



## M50.4f: Auto's ITEMS for `runner` ({} off a levelups path): the flat look's slot bar reads it.
static func items_for(runner: Node) -> Dictionary:
	if runner == null or not is_instance_valid(runner) or runner.get(&"def") == null:
		return {}
	var def: PathDef = runner.get(&"def")
	var lo: Loadout = runner.call(&"loadout")
	if lo == null or def.growth != &"levelups":
		return {}
	return _items(runner, lo, def)


## M50.4f (the sheet's slot bar, "the slot that changes lifts"): while the dressed level-up is
## open, `picking` (the bar full, "UP!"), the per-key `legend`, and on the slot the focused
## choice changes `lift` and `next` (its next pip), or the free well (`new_slot`, `new_passive`);
## a focused EVOLVE rings its base weapon (`evo_ring`) and ticks its catalyst (`cat_tick`).
static func _preview(d: Dictionary, runner: Node, lo: Loadout) -> void:
	var panel: Variant = runner.get(&"panel")
	if panel == null or not is_instance_valid(panel) or not (panel as Object).has_method(&"preview"):
		return
	var pv: Dictionary = (panel as Object).call(&"preview")
	if pv.is_empty():
		return
	d.picking = true
	var parts: Array[String] = []
	var choices: Array = pv.choices
	var keys: Array = pv.keys
	for i in choices.size():
		var c: Dictionary = choices[i]
		var key := String(keys[i]) if i < keys.size() else str(i + 1)
		var what := ""
		match String(c.kind):
			"evolve":
				var into := WeaponDB.get_weapon(c.into)
				what = "%s -> %s" % [String(c.id), (into.title if into != null else String(c.into)).to_lower()]
			"new_weapon", "new_item":
				what = "%s new" % String(c.id)
			"filler":
				what = String(c.id)
			_:
				what = "%s %d > %d" % [String(c.id), int(c.from), int(c.to)]
		parts.append("[%s] %s" % [key, what])
	d.legend = " . ".join(parts)
	var focus := int(pv.focus)
	if focus < 0 or focus >= choices.size():
		return
	var f: Dictionary = choices[focus]
	var ws := lo.weapons()
	var wd: Array = d.weapons
	var pd: Array = d.passives
	match String(f.kind):
		"weapon":
			for i in mini(ws.size(), wd.size()):
				if ws[i].def.id == f.id:
					wd[i].lift = true
					wd[i].next = true
		"item":
			for i in mini(lo.items.size(), pd.size()):
				if lo.items[i].def.id == f.id:
					pd[i].lift = true
					pd[i].next = true
		"new_weapon":
			d.new_slot = wd.size()
		"new_item":
			d.new_passive = pd.size()
		"evolve":
			for i in mini(ws.size(), wd.size()):
				if ws[i].def.id == f.id:
					wd[i].evo_ring = true
			for i in mini(lo.items.size(), pd.size()):
				if lo.items[i].def.id == f.catalyst:
					pd[i].cat_tick = true

static func _ammo(runner: Node, lo: Loadout) -> Dictionary:
	var w := lo.current()
	var side := lo.sidearm.def.title if lo.sidearm != null else "Pistol"
	var d := {"title": "", "rank": 1, "cap": Loadout.MAX_RANK, "left": -1, "total": -1, "icon": &"",
			"sidearm": side, "on_sidearm": lo.on_sidearm(), "crates": 0, "magazine": 0, "mag": 0, "reload": -1.0}
	# M48.6f (the cabinet's Survival dock): the held gun's id and plain name, the sidearm's id.
	d.id = &""
	d.name = ""
	d.sidearm_id = lo.sidearm.def.id if lo.sidearm != null else &""
	if runner.has_method(&"crates_taken"):
		d.crates = int(runner.call(&"crates_taken"))
	# M51 review: a passive on a battery (S11's orbit): its title and seconds left (0: out).
	# M48.6f: and its full charge (`battery_full`, seconds) and the session's scripted battery
	# drops on this path (`battery_drops`).
	d.battery_title = ""
	d.battery = -1.0
	d.battery_full = 0.0
	for pw in lo.passives:
		if lo.battery(pw.def.id) >= 0.0:
			d.battery_title = pw.def.title
			d.battery = lo.battery(pw.def.id)
			d.battery_full = float(pw.def.ammo)
			break
	d.battery_drops = battery_drops(RunState.session, runner.get(&"path_id"))
	# M69a: the hot reload's sweep and counts (HotReload.sweep: on, at, from, to, try, hot, perfect,
	# missed, live); every look draws it from here.
	d.sweep = HotReload.sweep(lo)
	if w == null:
		return d
	d.title = w.label()
	d.rank = w.rank
	d.icon = w.def.icon
	d.id = w.def.id
	d.name = w.def.title
	# M48.5b (M47.6d1): the revolver's load ("4/6") and its reload's fill (-1: not reloading).
	d.magazine = w.magazine() if w.has_magazine() else 0
	d.mag = w.mag_left if w.has_magazine() else 0
	d.reload = w.reload_frac()   # M69a: over the reload's full length (a jam included)
	if w.def.ammo > 0 and not lo.on_sidearm():
		d.left = w.ammo_left
		d.total = w.def.ammo
	return d


## M48.6f: how many batteries session `s` drops by script on path `path_id` (its `drop battery`
## cues that can run there; 0 for none or no session). Reads the session's data only.
static func battery_drops(s: SessionDef, path_id: Variant) -> int:
	if s == null:
		return 0
	var p: StringName = StringName(String(path_id).trim_prefix("path_")) if path_id != null else &""
	var n := 0
	for c in s.cue_list():
		if c.problem == "" and c.action == &"drop" and c.target == &"battery" and SessionDef._cue_can_run_on(c, p):
			n += c.count
	return n
