class_name CardSound
extends Node
## M72: the Game Card run's ears. It watches the run (EventBus, the card's and the panels'
## signals, and each frame what changed: phases, counters, doors, the boss) and plays the
## matching SoundKit key through Sound. Presentation only: it reads, never writes; no RunState
## stream (Sound jitters pitches with its own generator). reduce_flashing changes nothing here
## but the install's shorter timeline.

const AMBIENCE := true           ## the terminal's room tone and the boss's tension pulse
const SLOW_DRONE := true         ## the low drone while slow motion is held
const BIT_CHAIN_MS := 450        ## bits picked up closer than this climb in pitch
const BIT_STEP := 0.06
const BIT_STEPS := 12
const FLIP_PITCH: Array[float] = [1.0, 1.19, 1.41]
const DONE_PITCH: Array[float] = [0.94, 1.0, 1.06]   ## M152: the done chord by the chip's state
const VERDICT: Array[StringName] = [&"chip_proto", &"chip_v1", &"chip_oc"]   ## M152: ...and its verdict
const GOLD_META := &"card_gold"     ## the Gold module's mark on an enemy
const ELITE_WINDUP := 1            ## CardElite.Burst.WINDUP (the script has no class name)
const SMALL: Array[String] = ["beetle", "worm", "glitch"]

var game: CardGame
var sound: Sound

var _bit_chain := 0
var _bit_at := -100000
var _beats: Array = []           ## the install's score: [bay, seconds, key, pitch]
var _reels: Array = []           ## [msec, key] still to play
var _prev := {}                  ## what the last frame saw
var _flips := 0
var _station: CardStation       ## the station watched last frame (a new room has a new one)
var track: QuantizeTrack        ## M138.1: QUANTIZE's track (made the first time QUANTIZE is on the card)
var _track_room := -1           ## ...the room its fight snapped in
var boss_theme := false         ## M161: the stage's own boss loop plays (no boss pulse under it)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.projectile_fired.connect(_on_shot)
	EventBus.projectile_hit_wall.connect(_on_wall)
	EventBus.entity_damaged.connect(_on_damaged)
	EventBus.enemy_killed.connect(_on_killed)
	EventBus.player_hit.connect(func(_i: RefCounted) -> void: play(&"hurt"))
	EventBus.player_died.connect(func() -> void: play(&"death"))
	EventBus.player_dashed.connect(func() -> void: play(&"dash_card"))
	EventBus.explosion.connect(func(_p: Vector2, _r: float) -> void: play(&"blast"))
	EventBus.pickup_taken.connect(_on_pickup)
	game.card.slotted.connect(_on_slotted)
	game.card.ejected.connect(func(_i: int, _id: String) -> void: play(&"eject"))
	game.tower.seated.connect(func(_i: int, _id: String) -> void: play(&"inst_seat", 0.0))
	game.panels.picked.connect(_on_picked)
	game.panels.replaced.connect(func(slot: int) -> void: play(&"pick_take" if slot >= 0 else &"pick_skip"))
	game.panels.cancelled.connect(func() -> void: play(&"swap_cancel"))
	game.terminal.deployed.connect(func() -> void: play(&"term_deploy", 0.0))
	# M78a: the couplers and the drag-swap. M83: the click on the snap's slam (the teeth bite).
	game.tower.snapped.connect(func(g: int) -> void: play(&"link_click", 0.0, [1.0, 1.12, 1.25][game.tower.snap_level(g) - 1]))   # M101: x2 / x3 click higher
	game.tower.unlinked.connect(func(_g: int) -> void: play(&"link_pop"))
	game.card.moved.connect(func(_a: int, _b: int) -> void: play(&"unit_drop"))
	game.tower.reinstalled.connect(_score)   # M78a.1: a swap's landing plays the install's score
	play(&"run_start", 0.0)
	_watch(true)


func play(key: StringName, jitter := 0.04, pitch := 1.0) -> void:
	if sound != null:
		sound.play(key, jitter, pitch)


# --- what the bus says ---------------------------------------------------------------------

func _on_shot(p: Node) -> void:
	if p.get(&"faction") != &"player":
		play(&"foe_shot")
		return
	var w := game.loadout().current() if is_instance_valid(game.player) else null
	var id := String(w.src_id()) if w != null else "pistol"
	var own := CardGuns.sound_of(id)   # M77: the new guns borrow a base gun's sound at their own pitch
	if not own.is_empty():
		play(own[0], 0.05, float(own[1]))
	else:
		var key := StringName("gun_" + id)
		play(key if SoundKit.CARD.has(key) else &"gun_pistol", 0.05)
	if int(_prev.get("hot", 0)) > 0:
		play(&"gun_hot")


func _on_wall(p: Node, _pos: Vector2, _normal: Vector2) -> void:
	if is_instance_valid(p) and p.get(&"faction") == &"player":
		play(&"wall_tick")


func _on_damaged(target: Node, _info: RefCounted) -> void:
	if is_instance_valid(target) and target.is_in_group(&"enemy"):
		play(&"boss_hit" if target.get(&"card_boss") == true else &"hit_foe")


func _on_killed(enemy: Node, _info: RefCounted) -> void:
	if enemy.get(&"card_boss") == true:
		play(&"boss_death", 0.0)
		return
	var look := CardFoes.look_of(enemy)
	if enemy.get(&"card_elite") == true or look == "trojan":
		play(&"kill_trojan")
	elif look in SMALL:
		play(&"kill_small", 0.08)
	else:
		play(&"kill_normal", 0.06)
	if enemy.has_meta(GOLD_META):
		play(&"kill_gold")


func _on_pickup(what: StringName, id: StringName) -> void:
	if what == &"heal":
		play(&"heart")
	elif what == &"gem" and (id == CardGame.KEY or id == CardGame.STAGE_KEY):   # M85: a stage key too
		play(&"keycard", 0.0)
	elif what == &"gem" and id == CardGame.BIT:
		var now := Time.get_ticks_msec()
		_bit_chain = mini(_bit_chain + 1, BIT_STEPS) if now - _bit_at < BIT_CHAIN_MS else 0
		_bit_at = now
		play(&"bit", 0.0, 1.0 + BIT_STEP * _bit_chain)
	elif what == &"gem":
		play(&"gem_xp")


## The pitch the next bit of a chain plays at (tests).
func bit_pitch() -> float:
	return 1.0 + BIT_STEP * _bit_chain


func _on_slotted(index: int, id: String) -> void:
	play(&"chip_take", 0.0)   # M152: the same pluck for every chip; the state is the install's verdict
	_score(index, id)


## The install's score for bay `index` (a slot's, or M78a.1 a swap's landing), beat by beat on
## the tower's clock (its _since stops at IN_TIME: no beat after it). M152 (owner 2026-12-17, mockup v55b C1): "the end of the sound gives the
## verdict": the whirr, the CLUNK (tower.seated), the sweep, then the family chord pitched by the
## chip's state and the state's own verdict over it. The trace ticks and relay clicks are gone.
func _score(index: int, id: String) -> void:
	var m := game.card.at(index)
	var st := clampi(m.base_state if m != null else CardModule.PROTOTYPE, 0, VERDICT.size() - 1)
	var done := StringName("inst_done_" + CardModules.tag_of(id).to_lower())
	var end := Tower.PLAIN_TIME if SaveGame.reduce_flashing() else Tower.IN_TIME
	if not SaveGame.reduce_flashing():
		_beats.append([index, 0.0, &"inst_fly", 1.0])
		_beats.append([index, Tower.SWEEP_AT, &"inst_sweep", 1.0])
	_beats.append([index, end, done, DONE_PITCH[st]])
	_beats.append([index, end, VERDICT[st], 1.0])   # each verdict opens on 40 ms of silence: just after the chord


func _on_picked(index: int) -> void:
	if index < 0:
		play(&"pick_skip")
	elif game.panels.mode == &"replace":
		play(&"swap_open")   # both slots are full: which one goes?
	else:
		play(&"pick_take")


# --- what changed since the last frame ------------------------------------------------------

func _process(_delta: float) -> void:
	_watch(false)
	_music()


## M140 (mockup v48): which loops play. The hub: its theme and hum (silent through the intro until
## the robot wakes); the start screen: the night desk's (PLAY's dive fades it out over the push); a
## run: its stage's loop, the fight layer in while the room's enemies live (not under a boss, not
## while QUANTIZE's own track plays), out once it is clear or the run ended.
func _music() -> void:
	var m := game.music
	if m == null:
		return
	if is_instance_valid(game.hub):
		var intro := game.hub.intro
		if intro != null and intro.ct() < CardIntro.WAKE:
			m.stop(0.3)
		else:
			m.screen("hub")
		return
	if is_instance_valid(game.title):
		if game.title.zoom >= 0.0 or game.title.zoomed:
			m.stop(CardTitle.ZOOM_TIME)
		else:
			m.screen("title")
		return
	m.stage(game.stage.biome if game.stage != null else "", game.stage.variant if game.stage != null else "")
	var boss := is_instance_valid(game.boss) and not game.boss_dead
	var snapped := game.quantize != null and game.quantize.snapped
	m.fight(game.ended == &"" and not boss and not snapped and game.enemies_left() > 0)
	# M161 (mockup v61): an M159 stage's elite layer while its elite lives, its boss loop under its boss.
	var elite := false
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.get(&"card_elite") == true and not e.is_queued_for_deletion():
			elite = true
			break
	m.elite(game.ended == &"" and not snapped and elite)
	boss_theme = m.boss(game.ended == &"" and boss and not snapped)


## True when `name` changed since the last frame; the new value is remembered.
func _moved(name: String, value: Variant) -> bool:
	var changed: bool = not _prev.has(name) or _prev[name] != value
	_prev[name] = value
	return changed


## True when the counter `name` grew.
func _grew(name: String, value: float) -> bool:
	var before := float(_prev.get(name, value))
	_prev[name] = value
	return value > before


## True when the flag `name` just turned on.
func _rose(name: String, value: bool) -> bool:
	var before := bool(_prev.get(name, value))
	_prev[name] = value
	return value and not before


func _watch(first: bool) -> void:
	if game == null or game.stage == null:
		return
	var now := Time.get_ticks_msec()
	_weapons()
	_time()
	_rooms()
	_modules()
	_batch_two()
	_batch_three()
	_panels()
	_fights()
	_places()
	_quantize()
	# The install's score, beat by beat on the tower's clock.
	var i := 0
	while i < _beats.size():
		var b: Array = _beats[i]
		if game.tower._since(int(b[0])) >= float(b[1]) or game.card.at(int(b[0])) == null:
			if game.card.at(int(b[0])) != null:
				play(b[2], 0.0, float(b[3]))
			_beats.remove_at(i)
		else:
			i += 1
	i = 0
	while i < _reels.size():
		if now >= int(_reels[i][0]):
			play(_reels[i][1])
			_reels.remove_at(i)
		else:
			i += 1
	if first:
		return


func _weapons() -> void:
	if not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	var w := lo.current()
	if w == null:
		return
	var known := _prev.has("weapon")
	var switched: bool = known and (_prev["weapon"] != w.def.id or int(_prev["slot"]) != lo.active)
	_prev["weapon"] = w.def.id
	_prev["slot"] = lo.active
	var reloading := w.reloading()
	if switched:
		play(&"weapon_switch")
	elif known:
		var was := bool(_prev.get("reloading", false))
		var tried: StringName = _prev.get("try", &"")
		if reloading and not was:
			play(&"reload_start")
		elif was and not reloading and tried != &"perfect":
			play(&"reload_done")
		if w.reload_try != tried and w.reload_try != &"":
			play(&"reload_perfect" if w.reload_try == &"perfect" else &"reload_jam", 0.0)
	_prev["reloading"] = reloading
	_prev["try"] = w.reload_try
	_prev["hot"] = w.hot_left
	if game.ended == &"" and not get_tree().paused and Input.is_action_just_pressed(&"shoot") and (reloading or w.mag_left <= 0):
		play(&"gun_empty")


func _time() -> void:
	var slow := game.card.module("slow_motion")
	var on := slow != null and bool(slow.get(&"active"))
	var before := bool(_prev.get("slow", false))
	_prev["slow"] = on
	if on and not before:
		play(&"slow_in", 0.0)
	elif before and not on:
		play(&"slow_out", 0.0)
	if SLOW_DRONE:
		sound.loop(&"slow_drone", on and game.ended == &"")
	var meter := float(slow.get(&"meter")) if slow != null else 1.0
	var had := float(_prev.get("meter", meter))
	_prev["meter"] = meter
	if on and meter - had >= Tuning.card_combo_bullet_refund * 0.5:
		play(&"time_tick")


func _rooms() -> void:
	if _moved("room", game.current) and _prev.has("cleared"):
		play(&"room_whoosh")
	if _grew("cleared", game.rooms_cleared):
		play(&"room_clear", 0.0)
		if game.room().kind != StageRoom.BOSS:
			play(&"door_open")
	if _grew("behind", game.behind_locks):
		play(&"room_seal", 0.0, 1.12)   # M153: the door shuts behind the player
	if _grew("bumps", game.locked_bumps):
		play(&"door_bump")
	if _rose("boss_open", game.stage.boss_open):
		play(&"boss_door", 0.0)
	if _moved("ended", game.ended) and game.ended != &"":
		play(&"run_end" if game.ended == &"clean" else &"run_crash", 0.0)


func _modules() -> void:
	var offered := not game.offer.is_empty() and String(game.offer.get("flavour", "")) not in ["terminal", "drop"]
	if _rose("offer", offered):
		play(&"offer_hop")
	if _rose("lift", not game.held.is_empty()):
		play(&"unit_lift")   # M78a
	var cap := game.offer_view.cap_shown() or (is_instance_valid(game.station) and game.station.cap_shown())
	var landed := 0
	for v in game._drop_views:
		if is_instance_valid(v):
			cap = cap or v.cap_shown()
			landed += int(v.from != Vector2.ZERO and v.landed())
	if _rose("cap", cap):
		play(&"prompt_pop")
	if _grew("landed", landed):
		play(&"chip_land")
	var booster := game.card.module("booster")
	if _grew("packs", float(booster.get(&"packs")) if booster != null else 0.0):
		play(&"pack_ready")
	# M74: a pack tears open over the player's head, a bullet-mod card is taken, a level is given.
	if _grew("packs_opened", float(booster.get(&"opened")) if booster != null else 0.0):
		play(&"pack_rise")
		play(&"pack_rip")
	if _grew("mods_taken", float(booster.get(&"taken")) if booster != null else 0.0):
		play(&"pick_take")
	if _grew("mods_fizzled", float(booster.get(&"fizzled")) if booster != null else 0.0):
		play(&"pack_shake")
	var on_floor := 0
	if booster != null:
		for c: ModCard in booster.get(&"cards"):
			on_floor += int(is_instance_valid(c) and c.landed())
	if _grew("mods_landed", float(on_floor)):
		play(&"pack_flip", 0.0)
	var levels := game.card.module("level_up")
	if _grew("levels", float(levels.get(&"picks")) if levels != null else 0.0):
		play(&"level_sting", 0.0)
	if _rose("rank_cell", game.tower.rank_flashing(0) or game.tower.rank_flashing(1)):
		play(&"level_ok")   # the pop landed: the new rank cell snaps in
	var gold := game.card.module("gold")
	if gold != null and _grew("spins", float(gold.get(&"spins"))):
		# The reel over the kill: ticks while it spins, the stop, then what it showed.
		var t0 := Time.get_ticks_msec()
		var sym := int(gold.get(&"last"))
		for j in 4:
			_reels.append([t0 + j * 90, &"reel_tick"])
		_reels.append([t0 + int(ReelPop.SPIN * 1000.0), &"reel_stop"])
		var result: StringName = [&"reel_coin", &"reel_seven", &"reel_gem", &"reel_heart", &"reel_skull"][clampi(sym, 0, 4)]
		_reels.append([t0 + int((ReelPop.SPIN + ReelPop.HOLD) * 1000.0), result])
	elif gold == null:
		_prev.erase("spins")
	# A weapon reaches the rank cap: its card turns gold.
	var lo := game.loadout() if is_instance_valid(game.player) else null
	if lo != null:
		for j in lo.slots.size():
			var w := lo.slots[j]
			var same := not _moved("gild_id%d" % j, w.def.id)
			if _rose("gild%d" % j, w.rank >= lo.rank_cap) and same:
				play(&"rank_gild", 0.0)
	var anticipation := game.card.module("anticipation")
	var tells := 0
	if anticipation != null and anticipation.has_method(&"marks") and anticipation.call(&"marks") != null:
		tells = (anticipation.call(&"marks") as TellMarks).marks().size()
	if _grew("tells", tells):
		play(&"tell_ping")
	var line := game.perch.spoken()   # M116.1: a line waiting for the clear is not heard yet
	var bubble := game.perch._bubble_left
	if line != "" and (line != String(_prev.get("line", "")) or bubble > float(_prev.get("bubble", 0.0)) + 0.5):
		match game.perch.mood:
			KitArt.BLOB_SURPRISED:
				play(&"mascot_surprised")
			KitArt.BLOB_HAPPY:
				play(&"mascot_happy")
			_:
				play(&"mascot_worried")
	_prev["line"] = line
	_prev["bubble"] = bubble


## M73: the second batch of modules, each read from its own counters.
func _batch_two() -> void:
	var now := Time.get_ticks_msec()
	var tele := game.card.module("teleport")
	if tele != null and _grew("tele", float(tele.get(&"used"))):
		play(&"tele_out", 0.0)
		_reels.append([now + 90, &"tele_in"])
	var crates := game.card.module("crates")
	if crates != null:
		if _grew("crates", float(crates.get(&"broken"))):
			play(&"crate_break", 0.06)
		if _grew("crate_buffs", float(crates.get(&"buffs"))):
			play(&"crate_buff", 0.0)
	var champ := game.card.module("champion")
	if champ != null:
		if _grew("champs", float(champ.get(&"spawned"))):
			play(&"champ_spawn", 0.0)
		if _grew("champ_paid", float(champ.get(&"paid"))):
			play(&"champ_kill", 0.0)
	var locked := game.card.module("locked_room")
	if locked != null:
		if _grew("seals", float(locked.get(&"seals"))):
			play(&"room_seal", 0.0)
		if _grew("caches", float(locked.get(&"opened"))):
			play(&"cache_open", 0.0)
	var timer := game.card.module("timer")
	if timer != null:
		if _grew("par_beaten", float(timer.get(&"beaten"))):
			play(&"timer_beat", 0.0)
		if _grew("par_passed", float(timer.get(&"passed"))):
			play(&"timer_over", 0.0)


## M75: the third batch's beats, each from a counter of its module.
func _batch_three() -> void:
	var qd := game.card.module("quick_draw")
	if qd != null and _grew("qd_draws", float(qd.get(&"draws"))):
		play(&"reload_perfect", 0.0)
	var clock := game.card.module("clock")
	if clock != null:
		# M136: the CPU clock's tick in a fight (a soft reel tick, high), the burst a hot shot.
		var snapped := game.quantize != null and game.quantize.snapped
		if _grew("clock_ticks", float(clock.get(&"ticks"))) and not snapped:
			play(&"reel_tick", 0.0, 1.5)   # M138.1: in a snapped room the track's kick is the tick
		if _grew("clock_bursts", float(clock.get(&"bursts"))):
			play(&"gun_hot", 0.0)
	var gr := game.card.module("grapple")
	if gr != null:
		if _grew("hook_throws", float(gr.get(&"throws"))):
			play(&"hook_throw", 0.03)
		if _grew("hook_pulls", float(gr.get(&"pulls"))):
			play(&"hook_pull", 0.03)
	var fl := game.card.module("flask")
	if fl != null:
		if _grew("flask_drinks", float(fl.get(&"drinks"))):
			play(&"flask_drink", 0.0)
		if _grew("flask_refused", float(fl.get(&"refused"))):
			play(&"fountain_no", 0.0)
		if _grew("flask_blocked", float(fl.get(&"blocked"))):
			play(&"wall_tick", 0.0)
	var mu := game.card.module("mutation")
	if mu != null and _grew("rules_on", float(mu.get(&"rooms_ruled"))):
		play(&"rule_on", 0.0)
	var bank := game.card.module("bank")
	if bank != null:
		var pig: Variant = bank.get(&"piggy")
		if pig != null and is_instance_valid(pig) and _grew("piggy_shots", float((pig as Node).get(&"shots"))):
			play(&"piggy_shot", 0.06)
		if _grew("bank_tier", float(bank.call(&"tier"))):
			play(&"level_ok", 0.0)
	var path := game.card.module("path")
	if path != null:
		# M76: the route screen opens like the swap panel, its choice ticks like the terminal's,
		# a card taken sounds like a pack card taken, the reroll shakes like a pack.
		if _grew("path_opened", float(path.get(&"opened"))):
			play(&"swap_open")
		if _grew("path_moves", float(path.get(&"moves"))):
			play(&"term_move", 0.0)
		if _grew("path_dealt", float(path.get(&"dealt"))):
			play(&"pick_take")
		if _grew("path_rerolls", float(path.get(&"rerolls"))):
			play(&"pack_shake")
		if _grew("path_caches", float(path.get(&"caches_opened"))):
			play(&"reel_coin", 0.0)
	var shop := game.card.module("shop")
	if shop != null:
		if _grew("shop_bought", float((shop.get(&"bought") as Array).size())):
			play(&"term_buy", 0.0)
		if _grew("shop_denied", float(shop.get(&"denied"))):
			play(&"term_no", 0.0)
		if _grew("shop_sold", float((shop.get(&"sales") as Array).size())):
			play(&"reel_coin", 0.0)


func _panels() -> void:
	var p := game.panels
	var mode := p.mode
	var before: StringName = _prev.get("mode", &"")
	if mode != before:
		if mode == &"swap" or mode == &"replace":
			play(&"swap_open")
		_flips = 0
		_prev.erase("phase")
	if mode == &"pick":
		var phase := p.phase()
		if _moved("phase", phase):
			match phase:
				"rise":
					play(&"pack_rise")
				"shake":
					play(&"pack_shake")
				"tear":
					play(&"pack_rip")
		# The cards turn one by one, each a little higher.
		var due := 0
		if phase == "fan" or phase == "":
			due = clampi(int((p.since_open() - CardPanels.TEAR_END) / CardPanels.FLIP_STEP) + 1, 0, mini(3, p.cards.size())) if phase == "fan" else mini(3, p.cards.size())
		if SaveGame.reduce_flashing():
			due = mini(due, 1)
		while _flips < due:
			play(&"pack_flip", 0.0, FLIP_PITCH[_flips])
			_flips += 1
		if _moved("hot", p.hot) and p.hot >= 0 and phase == "":
			play(&"pick_hover")
	elif mode == &"swap":
		if _moved("sel", p.sel) and before == &"swap":
			play(&"swap_move")
	elif mode == &"replace":
		var over := game.tower.hot_opt
		if _moved("opt", over) and over >= 0:
			play(&"pick_hover")
	_prev["mode"] = mode


func _fights() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.get(&"card_elite") == true and not e.is_queued_for_deletion():
			if _rose("elite_wind", int(e.get(&"burst")) == ELITE_WINDUP):
				play(&"elite_tell")
			if _grew("elite_rings", float(e.get(&"rings"))):
				play(&"elite_fire")
	var boss := game.boss
	var alive := is_instance_valid(boss) and not boss.is_queued_for_deletion() and not game.boss_dead
	if _rose("boss", alive):
		play(&"boss_intro", 0.0)
		_prev["boss_done"] = 0.0
		_prev["boss_phase"] = 1
		_prev["boss_tell"] = false
	if AMBIENCE:
		sound.loop(&"boss_pulse", alive and game.ended == &"" and not boss_theme)   # M161: a boss loop replaces the pulse
	if alive:
		var attack := String(boss.get(&"attack"))
		# M79b: DEFRAG says when it tells and which VIRUS sound each of its attacks borrows.
		var telling := bool(boss.call(&"telling")) if boss.has_method(&"telling") else int(boss.get(&"act")) == CardBoss.Act.TELL
		if _rose("boss_tell", telling) and attack != "":
			play(StringName("boss_tell_" + attack), 0.0)
		var done: Array = boss.get(&"attacks_done")
		if _grew("boss_done", done.size()) and not done.is_empty():
			var fired := String(boss.call(&"sound_of", done.back())) if boss.has_method(&"sound_of") else String(done.back())
			play(StringName("boss_fire_" + fired))
		if _moved("boss_phase", int(boss.get(&"phase"))) and int(boss.get(&"phase")) > 1:
			play(&"boss_phase", 0.0)
	if _rose("tear", game.room_view.glitching()):
		play(&"boss_tear", 0.1)
	# M106.1: the boss's module pops onto the floor (taken from the offer: reward_taken set as it drops).
	if _rose("reward", game.reward != "" and game.reward_taken and game.boss_dead):
		play(&"reward_chip", 0.0)


## M138.1: QUANTIZE's track runs while a room is snapped (QuantizeTrack: on the beat's game time); the
## room cleared, its last hit; left, it stops.
func _quantize() -> void:
	var q := game.quantize
	if q == null:
		return
	if track == null:
		if not q.on():
			return
		track = QuantizeTrack.new()
		track.name = "QuantizeTrack"
		track.sound = sound
		add_child(track)
	if q.snapped:
		_track_room = game.current
	var cleared := not q.snapped and game.ended == &"" and game.current == _track_room and game.enemies_left() == 0
	track.update(RunState.game_time, q.snapped, cleared)


func _places() -> void:
	var st := game.station
	if is_instance_valid(st):
		var same := st == _station
		_station = st
		if _rose("fountain", st.used) and same:
			play(&"fountain_use", 0.0)
		if _moved("refused", st._refused_at) and same:
			play(&"fountain_no")
	var t := game.terminal
	var open := t.is_open
	var was := bool(_prev.get("term", false))
	_prev["term"] = open
	if open and not was:
		play(&"term_on", 0.0)
		_prev["term_sel"] = t.sel
		_prev["term_bought"] = float(t.bought.size())
		_prev["term_deny"] = t._deny_at
	if AMBIENCE:
		sound.loop(&"term_hum", open and game.ended == &"")
	if open and was:
		if _moved("term_sel", t.sel):
			play(&"term_move")
		if _grew("term_bought", t.bought.size()):
			play(&"term_buy", 0.0)
		if _moved("term_deny", t._deny_at):
			play(&"term_no", 0.0)
