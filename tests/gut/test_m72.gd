extends GutTest
## M72 (PLAN 0.16): the Game Card run's sound pass. Nobody can listen in a test, so: every
## SoundKit key is rendered with a sane length, level and shape; the old game's keys are all
## still there; each moment of the run plays its key (Sound keeps a log of what passed the rate
## limit); bursts are rate-limited; the weapons' shots are different sounds; a big sting ducks
## what follows; slow motion pitches everything down and gives it back; a real boot renders on
## a thread and does not stall the first frame. The last test checks that every key was
## reached by a moment of this file.

const MIN_S := 0.02
const MAX_S := 1.35
const PEAK_MIN := 0.12
const PEAK_MAX := 0.99       ## the limiter never reaches full scale
const DC_MAX := 0.06
const RMS_MIN := 0.01
const MAIN_THREAD_MS := 250.0
const RENDER_MS := 4000.0    ## the whole set, off the main thread
const OLD_KEYS: Array[StringName] = [&"shoot", &"enemy_shoot", &"hit", &"kill", &"player_hit", &"player_died", &"jump", &"land",
	&"dash", &"explosion", &"bounce", &"patch_apply", &"patch_revert", &"prompt", &"click", &"compile", &"glitch",
	&"release_candidate", &"win", &"lose", &"edit_warn", &"hook", &"hook_miss", &"teleport", &"teleport_fizzle", &"pack_tear",
	&"card_flip", &"card_slot", &"fuse_chime"]

static var heard := {}       ## every key a test of this file made the run play

var game: CardGame
var _direct := {}


func before_each() -> void:
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""


func after_each() -> void:
	if is_instance_valid(game):
		_hear()
		game.free()
	game = null
	_direct = {}
	Input.action_release(&"shoot")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


## A play the test asks for itself: it does not count as a moment of the run.
func _dp(key: StringName, jitter := 0.04) -> bool:
	var ok := game.sound.play(key, jitter)
	if ok:
		_direct[key] = int(_direct.get(key, 0)) + 1
	return ok


func _hear() -> void:
	for key: StringName in game.sound.play_counts:
		if int(game.sound.play_counts[key]) > int(_direct.get(key, 0)):
			heard[key] = true


func _n(key: StringName) -> int:
	return game.sound.count_of(key)


func _frames(n := 2) -> void:
	await wait_physics_frames(n)
	await wait_process_frames(2)


func _real(seconds: float) -> void:
	# Wall-clock time: under --fixed-fps the tree's timers run ahead of Time.get_ticks_msec().
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await wait_process_frames(1)
	await wait_process_frames(2)


## The tower's own clock (a slow frame counts 50 ms at most, so it can lag the wall clock).
func _tower(seconds: float) -> void:
	var until := game.tower.clock() + int(seconds * 1000.0)
	while game.tower.clock() < until:
		await wait_process_frames(1)
	await wait_process_frames(2)


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	await wait_process_frames(2)


func _shot(faction: StringName) -> Node:
	var n := Fake.new()
	n.faction = faction
	add_child_autofree(n)
	return n


class Fake extends Node2D:
	var faction: StringName = &"player"
	var velocity := Vector2.RIGHT


# --- the sounds themselves -----------------------------------------------------------------

func test_every_card_sound_is_rendered_sane() -> void:
	await _boot()
	assert_gt(SoundKit.CARD.size(), 95)
	for key: StringName in SoundKit.CARD:
		assert_true(game.sound.streams.has(key), "%s is in streams" % key)
		var stream: AudioStreamWAV = game.sound.streams[key]
		var spec: Dictionary = SoundKit.CARD[key]
		var st := SoundKit.stats(stream)
		assert_between(float(st["seconds"]), MIN_S, MAX_S, "%s: length" % key)
		assert_almost_eq(float(st["seconds"]), float(spec["d"]), 0.01, "%s: as long as it says" % key)
		var quiet := key == &"room_whoosh"   # a breath of air on purpose
		assert_between(float(st["peak"]), 0.05 if quiet else PEAK_MIN, PEAK_MAX, "%s: peak" % key)
		assert_lt(absf(float(st["dc"])), DC_MAX, "%s: no DC offset" % key)
		assert_gt(float(st["rms"]), 0.005 if quiet else RMS_MIN, "%s: not silent" % key)
		assert_false(is_nan(float(st["rms"])), "%s: no NaN" % key)
		assert_between(float(spec["db"]), -30.0, -3.0, "%s: level" % key)
		assert_ne(String(spec["when"]), "", "%s: its moment is written down" % key)
		assert_ne(String(spec["desc"]), "", "%s: its design is written down" % key)
		assert_eq(stream.loop_mode != AudioStreamWAV.LOOP_DISABLED, key in SoundKit.LOOPS, "%s: loops or not" % key)
	# The limiter: linear when quiet, never past full scale, odd.
	assert_eq(SoundKit.limit(0.3), 0.3)
	assert_lt(SoundKit.limit(5.0), 1.0)
	assert_gt(SoundKit.limit(0.9), SoundKit.KNEE)
	assert_almost_eq(SoundKit.limit(-0.9), -SoundKit.limit(0.9), 0.0001)


func test_the_old_keys_are_all_still_there_and_the_old_game_is_not_given_the_card_set() -> void:
	var old := Sound.new()
	add_child_autofree(old)
	for key in OLD_KEYS:
		assert_true(old.streams.has(key), "%s still exists" % key)
	assert_false(old.streams.has(&"gun_pistol"), "the old game does not carry the card run's sounds")
	assert_true(old.play(&"shoot"))
	assert_false(old.play(&"shoot"), "its rate limit still holds")
	await _boot()
	for key in OLD_KEYS:
		assert_true(game.sound.streams.has(key), "%s in the card run too" % key)


func test_each_weapon_has_its_own_shot() -> void:
	await _boot()
	var ids := ["pistol", "revolver", "shotgun", "launcher", "laser"]
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: AudioStreamWAV = game.sound.streams[StringName("gun_" + ids[i])]
			var b: AudioStreamWAV = game.sound.streams[StringName("gun_" + ids[j])]
			assert_ne(a.data, b.data, "%s and %s differ" % [ids[i], ids[j]])
	# The shot heard is the weapon in hand.
	var lo := game.loadout()
	for id: String in ids:
		lo.replace_slot(0, StringName(id), 1)
		await _frames(1)
		var key := StringName("gun_" + id)
		var before := _n(key)
		EventBus.projectile_fired.emit(_shot(&"player"))
		assert_eq(_n(key), before + 1, "%s fires %s" % [id, key])
	EventBus.projectile_fired.emit(_shot(&"enemy"))
	assert_eq(_n(&"foe_shot"), 1)


func test_a_real_boot_renders_on_a_thread_and_keeps_the_boot_sting() -> void:
	SoundKit.reset()
	var s := Sound.new()
	s.card = true
	s.card_wait = false
	add_child_autofree(s)
	assert_lt(s.build_ms, MAIN_THREAD_MS, "the first frame is not stalled (%.0f ms)" % s.build_ms)
	assert_false(s.card_ready)
	assert_false(s.play(&"run_start", 0.0), "not rendered yet")
	assert_false(s.play(&"gun_pistol"), "an early shot is dropped, not queued")
	var t0 := Time.get_ticks_msec()
	while not s.card_ready and Time.get_ticks_msec() - t0 < int(RENDER_MS):
		await wait_process_frames(1)
	assert_true(s.card_ready, "ready %d ms in" % (Time.get_ticks_msec() - t0))
	gut.p("card sounds: main thread %.1f ms, thread %.0f ms" % [s.build_ms, SoundKit.thread_ms])
	assert_between(SoundKit.thread_ms, 1.0, RENDER_MS)
	assert_eq(s.count_of(&"run_start"), 1, "the boot sting waited for them")
	assert_true(s.play(&"gun_pistol"))
	# A second Sound (a restart) takes them at once.
	var again := Sound.new()
	again.card = true
	again.card_wait = false
	add_child_autofree(again)
	assert_true(again.card_ready)


# --- the mix --------------------------------------------------------------------------------

func test_bursts_are_rate_limited_and_a_sting_ducks_what_follows() -> void:
	await _boot()
	var s := game.sound
	for key: StringName in [&"gun_pistol", &"hit_foe", &"kill_small", &"bit", &"tell_ping", &"boss_tear", &"wall_tick", &"reel_tick"]:
		var before := s.count_of(key)
		var passed := 0
		for i in 12:
			passed += int(_dp(key))
		assert_eq(passed, 1, "%s: one of a burst of 12" % key)
		assert_eq(s.count_of(key), before + 1)
	for key: StringName in SoundKit.CARD:
		if key in SoundKit.LOOPS:
			continue
		assert_gt(int(SoundKit.CARD[key]["gap"]), 0, "%s has a minimum gap" % key)
		assert_between(int(SoundKit.CARD[key]["poly"]), 1, 3, "%s: voices" % key)
	assert_true(s.played.size() <= Sound.PLAYED_MAX)
	assert_eq(s.played.back(), &"reel_tick", "the log keeps the order")
	# The duck: right after the install's CLUNK a kill starts lower; later it is back.
	await _real(0.5)
	_dp(&"kill_normal")
	assert_eq(s.db_of(&"kill_normal"), float(SoundKit.CARD[&"kill_normal"]["db"]))
	_dp(&"inst_seat")
	_dp(&"kill_trojan")
	assert_eq(s.db_of(&"kill_trojan"), float(SoundKit.CARD[&"kill_trojan"]["db"]) + SoundKit.DUCK_DB)
	_dp(&"term_move")
	assert_eq(s.db_of(&"term_move"), float(SoundKit.CARD[&"term_move"]["db"]), "the UI bus is not ducked")
	await _real(SoundKit.DUCK_MS / 1000.0 + 0.1)
	_dp(&"kill_trojan")
	assert_eq(s.db_of(&"kill_trojan"), float(SoundKit.CARD[&"kill_trojan"]["db"]))
	# Buses.
	assert_eq(SoundKit.bus_of(&"gun_pistol"), AudioBuses.SFX)
	assert_eq(SoundKit.bus_of(&"term_move"), AudioBuses.UI)
	assert_eq(SoundKit.bus_of(&"mascot_happy"), AudioBuses.VOICE)


func test_slow_motion_pitches_sounds_down_and_gives_the_pitch_back() -> void:
	await _boot()
	await _kill_all()
	game.card.slot_in("slow_motion")
	var m := game.card.module("slow_motion")
	_dp(&"heart", 0.0)
	assert_eq(game.sound.last_pitch, 1.0)
	m.set(&"held", true)
	await _frames(3)
	assert_eq(_n(&"slow_in"), 1)
	assert_true(game.sound.looping(&"slow_drone"), "the drone runs while it is held")
	_dp(&"gem_xp", 0.0)
	assert_lt(game.sound.last_pitch, 0.8, "everything is pitched down")
	assert_almost_eq(game.sound.last_pitch, Sound.pitch_for(Tuning.card_slow_factor), 0.02)
	# A kill refills the meter (M78a: BULLET TIME): a tick.
	m.set(&"meter", 0.4)
	await _frames(1)
	m.set(&"meter", 0.4 + Tuning.card_combo_bullet_refund)
	await wait_process_frames(2)
	assert_eq(_n(&"time_tick"), 1)
	m.set(&"held", false)
	await _frames(3)
	assert_eq(_n(&"slow_out"), 1)
	assert_false(game.sound.looping(&"slow_drone"))
	await _real(0.2)
	_dp(&"heart", 0.0)
	assert_eq(game.sound.last_pitch, 1.0, "and back")


# --- each moment plays its key ---------------------------------------------------------------

func test_fights_hits_kills_pickups_and_the_reload_are_heard() -> void:
	await _boot()
	assert_eq(_n(&"run_start"), 1, "the run starts with its sting")
	var lo := game.loadout()
	var w := lo.current()
	# Hits and kills.
	await _kill_all()
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", StageRoom.middle() + Vector2(120, 0))
	var tank := CardFoes.spawn("trojan", StageRoom.middle() + Vector2(-120, 0))
	var spy := CardFoes.spawn("spy", StageRoom.middle() + Vector2(0, 120))
	await _frames(4)
	EventBus.entity_damaged.emit(foe, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(_n(&"hit_foe"), 1)
	foe.set_meta(&"card_gold", true)
	(Component.find(foe, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(_n(&"kill_small"), 1)
	assert_eq(_n(&"kill_gold"), 1, "a gold enemy rings like a coin too")
	(Component.find(tank, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(_n(&"kill_trojan"), 1)
	(Component.find(spy, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(_n(&"kill_normal"), 1)
	var cleared := _n(&"room_clear")
	await _kill_all()
	assert_eq(_n(&"room_clear"), cleared + 1, "the last one down: the room's sting")
	assert_gt(_n(&"door_open"), 0)
	EventBus.projectile_hit_wall.emit(_shot(&"player"), Vector2.ZERO, Vector2.UP)
	assert_eq(_n(&"wall_tick"), 1)
	EventBus.projectile_hit_wall.emit(_shot(&"enemy"), Vector2.ZERO, Vector2.UP)
	assert_eq(_n(&"wall_tick"), 1, "only the player's shots tick on walls")
	EventBus.explosion.emit(StageRoom.middle(), 40.0)
	assert_eq(_n(&"blast"), 1)
	EventBus.player_dashed.emit()
	assert_eq(_n(&"dash_card"), 1)
	EventBus.player_hit.emit(null)
	assert_eq(_n(&"hurt"), 1)
	# Pickups; a quick chain of bits climbs, a pause brings it back.
	await _real(CardSound.BIT_CHAIN_MS / 1000.0 + 0.1)   # the kills' own bits are in
	var bits := _n(&"bit")
	EventBus.pickup_taken.emit(&"gem", CardGame.BIT)
	assert_eq(game.ears.bit_pitch(), 1.0)
	await _real(0.06)
	EventBus.pickup_taken.emit(&"gem", CardGame.BIT)
	await _real(0.06)
	EventBus.pickup_taken.emit(&"gem", CardGame.BIT)
	assert_eq(_n(&"bit"), bits + 3)
	assert_almost_eq(game.ears.bit_pitch(), 1.0 + 2 * CardSound.BIT_STEP, 0.001, "each one a step higher")
	assert_almost_eq(game.sound.last_pitch, 1.0 + 2 * CardSound.BIT_STEP, 0.001)
	await _real(CardSound.BIT_CHAIN_MS / 1000.0 + 0.1)
	EventBus.pickup_taken.emit(&"gem", CardGame.BIT)
	assert_eq(game.ears.bit_pitch(), 1.0, "after a pause it starts again")
	EventBus.pickup_taken.emit(&"heal", &"")
	assert_eq(_n(&"heart"), 1)
	EventBus.pickup_taken.emit(&"gem", &"")
	assert_eq(_n(&"gem_xp"), 1)
	EventBus.pickup_taken.emit(&"gem", CardGame.KEY)
	assert_eq(_n(&"keycard"), 1)
	# The reload: start, done; with Time-reload a perfect one and a jam.
	await _frames(2)
	w.mag_left = 1
	assert_true(game.reload_now())
	await _frames(2)
	assert_eq(_n(&"reload_start"), 1)
	Input.action_press(&"shoot")
	await wait_process_frames(2)
	Input.action_release(&"shoot")
	assert_eq(_n(&"gun_empty"), 1, "the trigger during a reload clicks")
	for i in 400:
		if not w.reloading():
			break
		await wait_physics_frames(1)
	await wait_process_frames(2)
	assert_eq(_n(&"reload_done"), 1)
	w.mag_left = 1
	game.reload_now()
	await _frames(2)
	w.reload_try = &"perfect"
	await wait_process_frames(2)
	assert_eq(_n(&"reload_perfect"), 1)
	for i in 400:
		if not w.reloading():
			break
		await wait_physics_frames(1)
	await wait_process_frames(2)
	assert_eq(_n(&"reload_done"), 1, "a perfect reload has its own sound, not the plain one too")
	w.mag_left = 1
	game.reload_now()
	await _frames(2)
	w.reload_try = &"jam"
	await wait_process_frames(2)
	assert_eq(_n(&"reload_jam"), 1)
	# A hot round rings over the shot.
	w.hot_left = 2
	await _frames(1)
	EventBus.projectile_fired.emit(_shot(&"player"))
	assert_eq(_n(&"gun_hot"), 1)
	# The other weapon.
	lo.give(&"shotgun", 1)
	await _frames(2)
	var switches := _n(&"weapon_switch")
	lo.select_slot(1 - lo.active)
	await _frames(2)
	assert_eq(_n(&"weapon_switch"), switches + 1)


func test_the_install_is_scored_beat_by_beat_and_its_chord_is_the_tags() -> void:
	await _boot()
	await _kill_all()
	game.card.slot_in("booster")
	assert_eq(_n(&"chip_take"), 1)
	await wait_process_frames(2)
	assert_eq(_n(&"inst_fly"), 1)
	assert_eq(_n(&"inst_seat"), 0, "not seated yet")
	await _tower(Tower.IN_TIME + 0.25)
	assert_eq(_n(&"inst_seat"), 1, "the CLUNK")
	assert_eq(_n(&"inst_trace") + _n(&"inst_build"), 0, "M152: no ticks or relay clicks")
	assert_eq(_n(&"inst_sweep"), 1)
	assert_eq(_n(&"inst_done_loot"), 1, "the Booster is LOOT")
	assert_eq(_n(&"link_click"), 0)
	var at := game.sound.played.find(&"inst_fly")
	assert_lt(at, game.sound.played.find(&"inst_seat"), "in order")
	assert_lt(game.sound.played.find(&"inst_seat"), game.sound.played.find(&"inst_sweep"))
	assert_lt(game.sound.played.find(&"inst_sweep"), game.sound.played.find(&"inst_done_loot"))
	assert_lt(game.sound.played.find(&"inst_done_loot"), game.sound.played.find(&"chip_proto"), "M152: the verdict ends it")
	# Every tag has its own chord.
	var seen := {}
	for id in CardModules.ids():
		var key := StringName("inst_done_" + CardModules.tag_of(id).to_lower())
		assert_true(SoundKit.CARD.has(key), "%s: %s" % [id, key])
		seen[key] = true
	for a: StringName in seen:
		for b: StringName in seen:
			if a != b:
				assert_ne((game.sound.streams[a] as AudioStreamWAV).data, (game.sound.streams[b] as AudioStreamWAV).data)
	# M78a: two modules in touching bays link: the relay click (the tag pairs' zip and stamp are
	# gone). M95: Slow motion over Quick-draw, red over red. reduce_flashing: the short install keeps
	# its chord.
	game.card.slot_in("slow_motion")
	await _tower(Tower.IN_TIME + 0.2)
	assert_eq(_n(&"inst_done_time"), 1)
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var ctl := _n(&"inst_done_control")
	game.card.slot_in("quick_draw")
	await _tower(Tower.PLAIN_TIME + 0.2)
	assert_eq(_n(&"inst_done_control"), ctl + 1, "less flashing does not mute the install")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	game.card.eject(game.card.find("quick_draw"))
	assert_eq(_n(&"eject"), 1)
	await _frames(2)
	game.card.slot_in("quick_draw")
	await _tower(Tower.IN_TIME + Tower.OUT_TIME + 0.3)
	assert_eq(_n(&"link_click"), 2, "the POWER LINK seated twice (Quick-draw slotted again)")
	assert_eq(_n(&"link_pop"), 1, "and popped off once (its eject)")
	for i in game.card.slots.size():
		game.card.eject(i)
	await _tower(Tower.OUT_TIME + 0.1)
	for id: String in ["gold", "level_up", "time_reload"]:
		game.card.slot_in(id)
	await _tower(Tower.IN_TIME + 0.3)
	assert_eq(_n(&"inst_done_risk"), 1)
	assert_eq(_n(&"inst_done_forge"), 1)
	assert_eq(_n(&"inst_done_control"), ctl + 3, "Quick-draw twice, then Time-reload")


func test_offers_the_swap_and_the_chip_on_the_floor_are_heard() -> void:
	await _boot()
	await _kill_all()
	for id: String in ["booster", "level_up", "time_reload", "anticipation"]:
		game.card.slot_in(id)
	await _frames(2)
	var hops := _n(&"offer_hop")
	game._show_offer({})
	await _frames(1)
	game._show_offer({"id": "gold", "flavour": "", "line": "TRY THIS."})
	await _frames(1)
	assert_eq(_n(&"offer_hop"), hops + 1, "the mascot hops in")
	game.player.global_position = game.offer_spot
	await _frames(2)
	assert_gt(_n(&"prompt_pop"), 0, "the E cap pops")
	assert_true(game.take_offer())
	await _frames(1)
	assert_eq(_n(&"swap_open"), 1)
	game.panels.sel = 2
	await _frames(1)
	assert_eq(_n(&"swap_move"), 1)
	game.panels.cancelled.emit()
	assert_eq(_n(&"swap_cancel"), 1)
	await _frames(1)
	game.take_offer()
	await _frames(1)
	await _real(0.12)   # M74: past chip_take's rate limit (the four installs above are that recent)
	game._on_swap_chosen(0)
	assert_eq(_n(&"eject"), 1)
	assert_gt(_n(&"chip_take"), 1)
	await _frames(1)
	assert_eq(_n(&"chip_land"), 0, "still in the air")
	game._drop_views[0].time_shift = 1000
	await _frames(1)
	assert_eq(_n(&"chip_land"), 1, "it lands")
	# The mascot's lines: a chirp by mood, on the Voice bus.
	await _real(0.3)
	game.perch.say("OH!", KitArt.BLOB_SURPRISED)
	await _frames(1)
	assert_eq(_n(&"mascot_surprised"), 1)
	await _real(0.3)
	game.perch.say("GOOD.", KitArt.BLOB_HAPPY)
	await _frames(1)
	assert_gt(_n(&"mascot_happy"), 0)
	await _real(0.3)
	game.perch.say("HM.", KitArt.BLOB_WORRIED)
	await _frames(1)
	assert_gt(_n(&"mascot_worried"), 0)


func test_the_pack_the_level_and_the_reel_are_heard() -> void:
	await _boot()
	await _kill_all()
	game.card.slot_in("booster")
	var m := game.card.module("booster")
	await _frames(1)
	m.set(&"packs", 1)
	await _frames(1)
	assert_eq(_n(&"pack_ready"), 1, "a pack waits")
	m.set(&"packs", 2)
	await _frames(1)
	# M74: the pack tears open over the player's head and deals bullet-mod cards on the floor:
	# the lift and the tear, a flick as a card lands, the take, the rattle of one that fizzles.
	assert_true(m.call(&"open"))
	await _frames(1)
	assert_eq(_n(&"pack_rise"), 1)
	assert_eq(_n(&"pack_rip"), 1, "the tear")
	assert_eq(game.panels.mode, &"", "no panel")
	var cards: Array = m.get(&"cards")
	assert_eq(cards.size(), 1)
	(cards[0] as ModCard).time_shift = 1000
	await _frames(1)
	assert_eq(_n(&"pack_flip"), 1, "the card lands")
	assert_true(m.call(&"take", cards[0]))
	await _frames(1)
	assert_eq(_n(&"pick_take"), 1)
	assert_true(m.call(&"open"))
	await _frames(1)
	m.call(&"_fizzle_all")
	await _frames(1)
	assert_eq(_n(&"pack_shake"), 1, "a card left on the floor fizzles")
	# A new weapon into a full hand asks for its slot (the question), Esc keeps the hand.
	if game.loadout().slots.size() < 2:
		game.loadout().give(&"shotgun", 1)
	var asks := _n(&"swap_open")
	game.ask_replace(&"laser", func(_c: Dictionary) -> void: pass)
	await wait_process_frames(2)
	assert_eq(_n(&"swap_open"), asks + 1)
	game.tower.hot_opt = 1
	await wait_process_frames(2)
	assert_eq(_n(&"pick_hover"), 1)
	game.panels.key(_key(KEY_ESCAPE))
	assert_eq(_n(&"pick_skip"), 1)
	await _real(0.4)
	# The level: its sting as it is given, the snap as the new rank cell lights.
	game.card.slot_in("level_up")
	var lv := game.card.module("level_up")
	lv.set(&"waiting", 1)
	await _frames(3)
	assert_eq(game.panels.mode, &"")
	assert_eq(_n(&"level_sting"), 1)
	game.tower.time_shift += int(LevelPop.FLY * 1000.0) + 30
	await _frames(2)
	assert_eq(_n(&"level_ok"), 1)
	game.tower.time_shift += 1000
	await _frames(1)
	await _real(0.3)
	game.loadout().set_weapon(game.loadout().slots[0].def.id, Tuning.card_rank_cap)
	await _frames(3)
	assert_eq(_n(&"rank_gild"), 1, "the card turns gold")
	# The reel: ticks, the stop, what it showed.
	game.card.eject(game.card.find("booster"))
	game.card.slot_in("gold")
	var gold := game.card.module("gold")
	await _frames(2)
	for sym: int in [0, 1, 2, 3, 4]:
		gold.set(&"last", sym)
		gold.set(&"spins", int(gold.get(&"spins")) + 1)
		await _real(ReelPop.SPIN + ReelPop.HOLD + 0.2)
	assert_gt(_n(&"reel_tick"), 5)
	assert_eq(_n(&"reel_stop"), 5)
	for key: StringName in [&"reel_coin", &"reel_seven", &"reel_gem", &"reel_heart", &"reel_skull"]:
		assert_eq(_n(key), 1, String(key))


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func test_doors_the_fountain_and_anticipation_are_heard() -> void:
	await _boot(7, "fountain")
	await _frames(2)
	assert_gt(_n(&"room_whoosh"), 0, "a room change breathes")
	game.player.global_position = game.station.position + Vector2(20, 0)
	assert_false(game.use_station())
	await _frames(1)
	assert_eq(_n(&"fountain_no"), 1, "nothing to heal: a soft no")
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = 0.5
	assert_true(game.use_station())
	await _frames(1)
	assert_eq(_n(&"fountain_use"), 1)
	game.locked_bumps += 1
	await _frames(1)
	assert_eq(_n(&"door_bump"), 1)
	game.stage.boss_open = true
	await _frames(1)
	assert_eq(_n(&"boss_door"), 1, "the key card opens the boss door")
	# Anticipation: an enemy winding up pings (once for a crowd in the same breath).
	game.card.slot_in("anticipation")
	for i in 3:
		CardFoes.spawn("spy", StageRoom.middle() + Vector2(-150 + i * 150, 120))
	var t0 := Time.get_ticks_msec()
	while _n(&"tell_ping") == 0 and Time.get_ticks_msec() - t0 < 8000:
		await wait_physics_frames(2)
	assert_gt(_n(&"tell_ping"), 0)


func test_the_elite_and_the_boss_are_heard() -> void:
	await _boot(7, StageRoom.ELITE)
	RunState.invincible = true
	var t0 := Time.get_ticks_msec()
	while _n(&"elite_fire") == 0 and Time.get_ticks_msec() - t0 < 12000:
		await wait_physics_frames(2)
	assert_gt(_n(&"elite_tell"), 0, "its ring is announced")
	assert_gt(_n(&"elite_fire"), 0)
	_hear()
	_direct = {}
	game.free()
	await _boot(7, "boss")
	RunState.invincible = true
	await _frames(3)
	assert_eq(_n(&"boss_intro"), 1, "the room seals with a hit")
	assert_true(game.sound.looping(&"boss_pulse"))
	var boss := game.boss
	assert_not_null(boss)
	EventBus.entity_damaged.emit(boss, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(_n(&"boss_hit"), 1)
	assert_eq(_n(&"hit_foe"), 0, "the boss has its own hit")
	# Every attack is announced by its own sound and released by its own.
	t0 = Time.get_ticks_msec()
	var told := {}
	while told.size() < 3 and Time.get_ticks_msec() - t0 < 25000:
		await wait_physics_frames(2)
		for a: StringName in CardBoss.ATTACKS:
			if _n(StringName("boss_tell_" + a)) > 0 and _n(StringName("boss_fire_" + a)) > 0:
				told[a] = true
	assert_gte(told.size(), 3, "phase 1's three attacks: %s" % [told.keys()])
	assert_gt(_n(&"boss_tear"), 0, "the room tears at an attack")
	var tells: Array = []
	for a: StringName in CardBoss.ATTACKS:
		tells.append((game.sound.streams[StringName("boss_tell_" + a)] as AudioStreamWAV).data)
	for i in tells.size():
		for j in range(i + 1, tells.size()):
			assert_ne(tells[i], tells[j], "each tell can be learned by ear")
	# Phase 2, then the death and the reward.
	(Component.find(boss, Health) as Health).hp_ratio = Tuning.card_boss_phase2 - 0.05
	t0 = Time.get_ticks_msec()
	while _n(&"boss_phase") == 0 and Time.get_ticks_msec() - t0 < 10000:
		await wait_physics_frames(2)
	assert_eq(_n(&"boss_phase"), 1)
	t0 = Time.get_ticks_msec()
	while _n(&"boss_fire_corrupt") == 0 and Time.get_ticks_msec() - t0 < 15000:
		await wait_physics_frames(2)
	assert_gt(_n(&"boss_tell_corrupt"), 0, "phase 2's own attack")
	(Component.find(boss, Health) as Health).kill(DamageInfo.make(9999.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(_n(&"boss_death"), 1)
	await _frames(3)
	assert_false(game.sound.looping(&"boss_pulse"), "the pulse stops with it")
	t0 = Time.get_ticks_msec()
	while _n(&"reward_chip") == 0 and Time.get_ticks_msec() - t0 < 8000:
		await wait_physics_frames(2)
	assert_eq(_n(&"reward_chip"), 1)


func test_the_terminal_and_the_ends_are_heard() -> void:
	await _boot(7, "terminal")
	await _frames(3)
	var t := game.terminal
	assert_true(t.is_open)
	assert_eq(_n(&"term_on"), 1)
	assert_true(game.sound.looping(&"term_hum"))
	# M74b: walking up to a thing on the wall (was: the down key on the list).
	game.player.global_position = Vector2(KitTerm.weapon_rect(0).get_center().x, KitTerm.WALL_H + 10) * CardGame.WORLD_PX
	await _frames(2)
	assert_eq(_n(&"term_move"), 1)
	game.bits = 0
	for i in t.count():
		if i != t.deploy_index() and i != t.module_index():
			t.buy(i)
			break
	await _frames(1)
	assert_eq(_n(&"term_no"), 1, "too dear: a short buzz")
	game.bits = 500
	for i in t.count():
		if i != t.deploy_index() and i != t.module_index() and t.buy(i):
			break
	await _frames(1)
	assert_eq(_n(&"term_buy"), 1)
	game.stage_no = Tuning.card_stages   # M73: the last stage's terminal ends the run
	game.floor_guns.clear()   # M77c: a bought gun lies on the floor (DEPLOY would ask first)
	t.buy(t.deploy_index())
	assert_eq(_n(&"term_deploy"), 1)
	await _frames(2)
	assert_eq(game.ended, &"clean")
	assert_eq(_n(&"run_end"), 1)
	assert_false(game.sound.looping(&"term_hum"))
	_hear()
	_direct = {}
	game.free()
	RunState.clear_pauses()
	await _boot()
	EventBus.player_died.emit()
	assert_eq(_n(&"death"), 1)
	await _frames(2)
	assert_eq(_n(&"run_crash"), 1)
	assert_eq(_n(&"run_end"), 0)


## M73: the second batch of modules: each new moment plays its key.
func test_the_second_batch_of_modules_is_heard() -> void:
	await _boot()
	RunState.invincible = true
	for id: String in ["teleport", "crates", "champion", "locked_room"]:
		game.card.slot_in(id)
	for i in 4:
		game.card.upgrade(i)   # M74: the blast, a crate's buff are 1.0's
	await _tower(Tower.IN_TIME + 0.3)
	assert_eq(_n(&"inst_done_move"), 1, "MOVE has its chord")
	var side: String = game.room().doors.keys()[0]
	game.player.global_position = StageRoom.door_gap(side).get_center() + Vector2(Stage.DIRS[side]) * 20.0
	await _frames(4)
	assert_eq(_n(&"room_seal"), 1, "the doors shut")
	assert_eq(_n(&"champ_spawn"), 1)
	var tele := game.card.module("teleport")
	game.player.global_position = StageRoom.middle()
	assert_true(tele.call(&"blink", Vector2.RIGHT))
	await _frames(2)
	assert_eq(_n(&"tele_out"), 1)
	await _real(0.2)
	assert_eq(_n(&"tele_in"), 1)
	assert_gte(_n(&"blast"), 1, "the blast where the player left")
	var crates := game.card.module("crates")
	var list: Array = crates.call(&"crates_of", game.room())
	assert_gt(list.size(), 0)
	list[0][2] = "feet"
	crates.call(&"break_crate", (crates.call(&"standing") as Array)[0])
	await _frames(2)
	assert_eq(_n(&"crate_break"), 1)
	assert_eq(_n(&"crate_buff"), 1)
	await _kill_all()
	await _frames(2)
	assert_eq(_n(&"champ_kill"), 1, "the bounty")
	var locked := game.card.module("locked_room")
	assert_true(locked.call(&"cache_waits"))
	(locked.get(&"_cache") as CardCache).time_shift = 1000
	assert_true(locked.call(&"open_cache"))
	await _frames(2)
	assert_eq(_n(&"cache_open"), 1)
	# The timer: one room beaten, one passed.
	for i in game.card.size():
		game.card.eject(i)
	game.card.slot_in("timer")
	var timer := game.card.module("timer")
	for round_n in 2:
		var next := -1
		for r in game.stage.rooms:
			if r.kind == StageRoom.NORMAL and not r.cleared:
				next = r.index
				break
		game.enter_room(next, "")
		await _frames(4)
		assert_true(bool(timer.get(&"running")))
		if round_n == 1:
			timer.set(&"left", 0.01)
			await _frames(3)
			assert_eq(_n(&"timer_over"), 1)
		await _kill_all()
		await _frames(2)
	assert_eq(_n(&"timer_beat"), 1)


## M75: the third batch's moments (each new key from the run, not played by the test).
func test_the_third_batch_of_modules_is_heard() -> void:
	await _boot()
	RunState.invincible = true
	for id: String in ["mutation", "shop", "grapple", "flask"]:
		game.card.slot_in(id)
	await _tower(Tower.IN_TIME + 0.3)
	assert_eq(_n(&"inst_done_chaos"), 1, "CHAOS has its chord")
	assert_eq(_n(&"inst_done_map"), 1, "MAP has its chord")
	var shop_room := int(game.card.module("shop").call(&"room_index"))
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and r.index != shop_room:
			game.enter_room(r.index, "")
			break
	game.player.global_position = StageRoom.middle()
	await _frames(4)
	assert_eq(_n(&"rule_on"), 1, "the room's rule")
	var foe: Node2D = null
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion() and e.get(&"card_elite") != true:
			foe = e
			break
	foe.global_position = game.player.global_position + Vector2(200, 0)
	assert_true(game.card.module("grapple").call(&"throw", Vector2.RIGHT))
	await _frames(2)
	assert_eq(_n(&"hook_throw"), 1)
	await _frames(20)
	assert_eq(_n(&"hook_pull"), 1)
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = 0.5
	game.card.module("flask").call(&"drink")
	await _frames(2)
	assert_eq(_n(&"flask_drink"), 1)
	game.card.eject(game.card.find("flask"))   # four slots: the Bank takes the Flask's
	assert_true(game.card.slot_in("bank", -1, CardModule.OVERCLOCKED))
	await _frames(2)
	var pig := game.card.module("bank").get(&"piggy") as Node
	for i in 60:
		await _frames(2)
		if int(pig.get(&"shots")) > 0:
			break
	await _frames(2)
	assert_gte(_n(&"piggy_shot"), 1, "the piggy's pop")


func test_the_volume_keys_turn_the_master_bus_and_m_mutes() -> void:
	await _boot()
	var before := AudioBuses.volume(&"Master")
	AudioBuses.set_volume(&"Master", 0.5)
	var minus := _key(KEY_MINUS)
	minus.unicode = 45
	game._unhandled_input(minus)
	assert_almost_eq(AudioBuses.volume(&"Master"), 0.4, 0.01)
	var plus := _key(KEY_EQUAL)
	plus.unicode = 61
	game._unhandled_input(plus)
	game._unhandled_input(plus)
	assert_almost_eq(AudioBuses.volume(&"Master"), 0.6, 0.01)
	game._unhandled_input(_key(KEY_M))
	assert_eq(AudioBuses.volume(&"Master"), 0.0, "M mutes")
	game._unhandled_input(_key(KEY_M))
	assert_almost_eq(AudioBuses.volume(&"Master"), 0.6, 0.01, "and gives it back")
	AudioBuses.set_volume(&"Master", before)


## M78a: the drag-swap. A unit lifted (a soft pick-up), dropped on another bay (the units seat).
func test_the_drag_swap_is_heard() -> void:
	await _boot()
	await _kill_all()
	game.card.slot_in("slow_motion", 0)
	game.card.slot_in("booster", 1)
	game.tower.time_shift += 5000
	await _frames(3)
	assert_true(game.grab(0, game.tower.bay_chip_at(0)))
	await _frames(2)
	assert_eq(_n(&"unit_lift"), 1)
	game.drag_to(game.tower.bay_chip_at(1))
	game.drop(game.tower.bay_chip_at(1))
	await _frames(2)
	assert_eq(_n(&"unit_drop"), 1)
	assert_eq(game.card.ids(), ["booster", "slow_motion", "", ""] as Array[String])


func test_the_katana_and_the_parry_are_heard() -> void:
	# M108: a cut, the wave it throws (overclocked), the stance, a parry, ONE CUT's strike.
	await _boot()
	RunState.invincible = true
	await _kill_all()
	game.card.slot_in("katana", 0, CardModule.OVERCLOCKED)
	game.card.slot_in("parry", 1)
	game.card.module("katana").call(&"swing", Vector2.RIGHT)
	await _frames(3)
	assert_eq(_n(&"blade_swing"), 1)
	assert_eq(_n(&"blade_wave"), 1)
	var foe := CardFoes.spawn("trojan", game.player.global_position + Vector2(140, 0)) as Node2D
	await _frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	RunState.spawn(Shooter.PROJECTILE, game.player.global_position + Vector2(30, 0), {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": Vector2(-30, 0), &"damage": 1.0, &"origin": foe.global_position})
	await _frames(2)
	game.card.module("parry").set(&"pressed", true)
	await _frames(3)
	assert_eq(_n(&"parry_stance"), 1)
	assert_eq(_n(&"parry_hit"), 1)
	assert_eq(_n(&"blade_strike"), 1)


func test_the_beast_and_the_team_are_heard() -> void:
	# M109: the form starts, the claws, the leap's landing, the roar; a capture, a level, a fall.
	await _boot()
	RunState.invincible = true
	await _kill_all()
	game.card.slot_in("transform", 0, CardModule.OVERCLOCKED)
	game.card.slot_in("trainer", 1)
	var t := game.card.module("transform")
	var tr := game.card.module("trainer")
	for i in Tuning.card_beast_kills:
		t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))
	t.set(&"pressed", true)
	t.tick(1.0 / 60.0)
	assert_eq(_n(&"beast_on"), 1)
	t.call(&"swipe", Vector2.RIGHT)
	assert_eq(_n(&"beast_swipe"), 1)
	assert_true(bool(t.call(&"leap", Vector2.LEFT)))
	for i in 30:
		t.tick(1.0 / 60.0)
	assert_eq(_n(&"beast_slam"), 1)
	t.tick(30.0)
	assert_eq(_n(&"beast_roar"), 1)
	var foe := CardFoes.spawn("trojan", game.player.global_position + Vector2(50, 0)) as Node2D
	await _frames(2)
	var h := Component.find(foe, Health) as Health
	h.take(DamageInfo.make(h.hp() - 1.0, &"projectile", &"player", foe.global_position, &"test"))
	assert_true(bool(tr.call(&"capture", foe)))
	assert_eq(_n(&"monster_capture"), 1)
	tr.call(&"credit", 0)
	tr.call(&"credit", 0)
	assert_eq(_n(&"monster_level"), 1)
	tr.call(&"hurt", 0, 99.0)
	assert_eq(_n(&"monster_down"), 1)


## M145: the drop into danger beeps once; BACKUP SAVE's revive plays its restore.
func test_danger_and_the_backup_are_heard() -> void:
	CardProfile.upgrades = {CardUpgrades.BACKUP: 0}
	await _boot()
	CardProfile.clear_upgrades()
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = 1.0 / h.max_hp()
	await _frames(2)
	assert_eq(_n(&"bios_beep"), 1)
	var hit := DamageInfo.new()
	hit.amount = 99.0
	hit.faction = &"player"
	h.take(hit)
	assert_eq(_n(&"backup_restore"), 1)


## M152 (mockup v55b C1): the pickup is one pluck for all; the install's end gives the verdict.
func test_m152_the_install_ends_on_the_chips_verdict() -> void:
	await _boot()
	await _kill_all()
	game.card.slot_in("booster", -1, CardModule.PROTOTYPE)
	assert_eq(_n(&"chip_take"), 1)
	assert_eq(_n(&"chip_proto") + _n(&"chip_v1") + _n(&"chip_oc"), 0, "nothing said at the pickup")
	await _tower(Tower.IN_TIME + 0.25)
	assert_eq(_n(&"chip_proto"), 1, "a prototype: the falling third")
	assert_eq(_n(&"chip_v1") + _n(&"chip_oc"), 0)
	game.card.slot_in("magnet", -1, CardModule.ONE)
	await _tower(Tower.IN_TIME + 0.25)
	assert_eq(_n(&"chip_v1"), 1, "1.0: the ding")
	game.card.slot_in("level_up", -1, CardModule.OVERCLOCKED)
	await _tower(Tower.IN_TIME + 0.25)
	assert_eq(_n(&"chip_oc"), 1, "OVERCLOCKED: the spark-up")
	assert_eq(_n(&"chip_proto"), 1)


## M148: THE BOOT SECTOR's cover breaks with a crunch; a contaminated room's clear plays the cleanse.
func test_m148_a_prop_breaks_and_the_room_is_cleansed() -> void:
	CardGame.next_stage_no = 0
	await _boot()
	var i := -1
	for r: StageRoom in game.stage.rooms:
		if not r.spawns.is_empty() and r.kind == StageRoom.NORMAL and not r.props.is_empty():
			i = r.index
			break
	assert_gt(i, -1)
	game.enter_room(i, "")
	await _frames(3)
	game.break_prop(0)
	assert_eq(_n(&"prop_break"), 1)
	game.room_view.contam.show_room(game.room(), true, 1.0, -1, null)   # THE BOARD has none: turned on by hand
	await _kill_all()
	assert_eq(_n(&"cleanse"), 1)


## M151: the CODEX reveal snaps each link, then chimes once all are on the board.
func test_m151_the_codex_reveal_snaps_each_link() -> void:
	await _boot()
	CardProfile.clear_discovered()
	CardProfile.discover("combos", CardCombos.YEET)
	CardProfile.discover("combos", CardCombos.HOT_LOOP)
	game.reveal_due = true
	game.open_patch_board()
	assert_true(game.patch_board.revealing())
	assert_eq(game.patch_board.reveal.size(), 2)
	game.patch_board.set_process(false)
	var before := _n(&"codex_new")
	for i in 150:
		game.patch_board._process(1.0 / 60.0)
		if i % 30 == 29:
			OS.delay_msec(130)   # the keys' gaps are real milliseconds: the test runs faster than that
	assert_eq(_n(&"codex_snap"), 2, "a SNAP a link")
	assert_eq(_n(&"codex_new") - before, 1, "the chime once all are shown")
	game.close_patch_board()
	CardProfile.clear_discovered()


## M160: FULL STAGE CLEAR plays its rising chime, once.
func test_m160_a_full_stage_clear_chimes() -> void:
	await _boot()
	var rooms := game.fight_rooms()
	for r in rooms:
		r.cleared = true
	assert_true(game.full_clear())
	assert_false(game.full_clear())
	assert_eq(_n(&"full_clear"), 1)


func test_zz_every_key_was_reached_by_a_moment() -> void:
	var missing: Array[String] = []
	for key: StringName in SoundKit.CARD:
		if not heard.has(key) and not (key in SoundKit.LOOPS) and not (key in SoundKit.RETIRED):
			missing.append(String(key))
	missing.sort()
	assert_eq(missing, [] as Array[String], "keys no moment of this file played")

