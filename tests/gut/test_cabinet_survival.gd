extends GutTest
## M48.6f: the cabinet's Survival dock (PLAN 0.9.2 "On the view", "In the deck"). The dock in the
## deck where the rail's AMMO module was (the gun tile with its splash art, name, rank and tab;
## the revolver's cylinder following the load and the reload; a scavenged gun's ammo; the
## pickups row: crates and the battery's charge; the hint "battery: n of 3"); the rounds over the
## player's head as pixel pips clear of the dash ring, the battery cell beside the player; the
## pickups flying to their tiles (a fade in place under reduce flashing); no rail module built
## in the cabinet on any path; the flat look left alone. Hosts here are tool hosts on an inert
## save (never live, no window change).

const Fixtures := preload("res://tests/gut/fixtures.gd")
const S8 := &"s2_02_day_one"
const S11 := &"s2_05_depth"
const TEST_LOG := "user://m48_6f_test/t.jsonl"

var _was: ArtSkin
var host: GameHost
var game: Main
var runner: PathRunner
var cab: CabinetFrame


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG


func after_each() -> void:
	await _drop()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	Skins.disabled = false
	Skins.use(_was)
	Skins.reset_reveal(false)
	SaveGame.set_setting("reduce_flashing", false)
	Main.next_seed = -1


func _drop() -> void:
	if host != null and is_instance_valid(host):
		host.queue_free()
	host = null
	cab = null
	await wait_physics_frames(3)
	RunState.invincible = false
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.reset(0)
	RunState.world = null


func _engine_note() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


## S8 on `path` in a tool host, seeded, an input that does nothing. `pixel`: the cabinet on.
func _hosted(path := &"path_survival", pixel := true) -> void:
	SaveGame.go_inert()
	Skins.use(null)
	Main.next_seed = 3
	assert_true(CampaignDB.answer_fork(&"fork_path", path))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(S8))
	game = load("res://main.tscn").instantiate()
	host = GameHost.host_for_tools(game)
	add_child(host)
	if game.stage_card != null:
		game.stage_card.skip()
	await wait_physics_frames(2)
	RunState.invincible = true
	host.skip_handoff()
	for b: StringName in [&"cards", &"levelups", &"pickups"]:
		RunState.add_basic(b)
	await wait_physics_frames(2)
	game.player.set_input(Fixtures.ScriptedInput.new())
	runner = game.path_runner
	if pixel:
		Skins.use(Skins.pixel())
		_engine_note()
		assert_true(host.rail is CabinetFrame, "the cabinet is on")
		cab = host.rail as CabinetFrame
		host.relayout(Vector2(1600, 900))
		await wait_process_frames(2)
		cab.refresh()


func _lo() -> Loadout:
	return runner.loadout()


## A scavenged gun in hand with `left` rounds of ammo.
func _found(id: StringName, left: int) -> void:
	var w := Weapon.new(WeaponDB.get_weapon(id), 1)
	w.ammo_left = left
	_lo().slots = [w]
	_lo().active = 0
	cab.refresh()


# --- 1. The dock ----------------------------------------------------------------------------------

func test_the_dock_stands_where_the_ammo_module_was() -> void:
	await _hosted()
	var dock := cab.survival_dock
	assert_not_null(dock)
	assert_true(dock.shown(), "the Survival dock shows")
	assert_false(cab.dock.shown() or cab.auto_dock.shown(), "not the Arcade or the Auto dock")
	assert_null(cab.modules, "no rail AMMO module")
	await wait_process_frames(1)
	assert_true(dock.visible)
	# The held gun: the revolver, the sidearm.
	var g := dock.gun()
	assert_eq([g.id, g.name, g.rank, g.tab], [&"revolver", "Revolver", 1, "SIDEARM"])
	assert_true(ArcadePaint.has_splash(&"revolver"), "its splash art")
	# In the deck, right of the camera, the tiles side by side.
	var deck: Rect2 = cab.layout.deck
	assert_true(deck.grow(1.0).encloses(dock.rect()), "the dock in the deck")
	assert_gt(dock.rect().position.x, (cab.layout.host as Rect2).end.x - 1.0, "right of the camera (M64.10: the caption is on the arena)")
	var rs: Dictionary = dock.tile_rects()
	var keys := rs.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			assert_false((rs[keys[i]] as Rect2).intersects(rs[keys[j]]), "%s / %s" % [keys[i], keys[j]])
	assert_true((rs[&"gun"] as Rect2).encloses(dock.window_rect()), "the art window inside the gun tile")
	assert_true((rs[&"gun"] as Rect2).encloses(dock.name_rect()), "the name inside it")
	assert_false(dock.window_rect().intersects(dock.name_rect()), "under the art")
	assert_gt(dock.hint_rect().size.x, 0.0)
	assert_false(dock.hint_rect().intersects(rs[&"crates"]), "the hint after the tiles")
	dock.queue_redraw()
	await wait_process_frames(2)   # it draws without an engine error


func test_the_cabinet_builds_no_rail_module_on_any_path() -> void:
	for p: Array in [[&"path_arsenal", &"hand"], [&"path_auto", &"items"], [&"path_survival", &"ammo"]]:
		await _hosted(p[0])
		assert_eq(cab.snap.path.kind, p[1])
		assert_null(cab.modules, "%s: no module" % p[0])
		assert_null(cab.get_node_or_null(^"Modules"), "%s: no module node" % p[0])
		assert_false(cab.layout.has("cells"), "%s: no module cell" % p[0])
		var docks := [cab.dock.shown(), cab.auto_dock.shown(), cab.survival_dock.shown()]
		assert_eq(docks.count(true), 1, "%s: one dock" % p[0])
		cab.refresh()   # the frame's refresh and relayout run with no module
		host.relayout(Vector2(1920, 1080))
		await wait_process_frames(2)
		await _drop()
		Skins.use(null)


# --- 2. The rounds --------------------------------------------------------------------------------

func test_the_cylinder_follows_the_load_and_the_reload() -> void:
	await _hosted()
	var dock := cab.survival_dock
	var w := _lo().current()
	assert_true(w.has_magazine(), "the revolver has a load")
	w.mag_left = 4
	w.reload_left = 0.0
	cab.refresh()
	var r := dock.rounds()
	assert_eq([r.kind, r.chambers, r.loaded, r.text], [&"cylinder", 6, 4, "4/6"])
	assert_lt(float(r.reload), 0.0, "not reloading")
	var ch := dock.chambers()
	assert_eq(ch.size(), 6, "six chambers")
	assert_eq(ch.filter(func(c: Dictionary) -> bool: return c.loaded).size(), 4, "four loaded, two spent")
	assert_eq(ch[0].at, Vector2i(0, -CabinetSurvivalDock.CHAMBER_R), "the first at the top")
	var seen := {}
	for c: Dictionary in ch:
		seen[c.at] = true
	assert_eq(seen.size(), 6, "no two chambers on one spot")
	# The last round: low.
	w.mag_left = 1
	cab.refresh()
	assert_true(dock.rounds().low)
	# The reload: no round, the arc's fill is the reload's progress.
	w.mag_left = 0
	w.reload_left = float(w.value(&"reload_s")) * 0.5
	cab.refresh()
	r = dock.rounds()
	assert_eq([r.loaded, r.text], [0, "RELOAD"])
	assert_almost_eq(float(r.reload), 0.5, 0.01, "half reloaded")
	# Over the head: the same load, lighting up in orange as it reloads.
	var hud := cab.player_hud
	var o: Dictionary = hud.rounds()
	assert_eq([o.kind, o.n, o.lit], [&"pips", 6, 3], "three of six lit at half the reload")
	w.reload_left = 0.0
	w.mag_left = 5
	cab.refresh()
	o = hud.rounds()
	assert_eq([o.kind, o.lit], [&"pips", 5])
	assert_lt(float(o.reload), 0.0)
	dock.queue_redraw()
	hud.queue_redraw()
	await wait_process_frames(2)


func test_a_scavenged_gun_shows_its_ammo() -> void:
	await _hosted()
	var dock := cab.survival_dock
	_found(&"shotgun", 18)
	var g := dock.gun()
	assert_eq([g.id, g.tab, g.sidearm], [&"shotgun", "FOUND", false])
	var r := dock.rounds()
	assert_eq([r.kind, r.left, r.total, r.low, r.text], [&"ammo", 18, 24, false, "AMMO"])
	assert_eq(dock.ammo_segments(), 5, "18 of 24 lights 5 of 6")
	assert_eq(dock.hint()[0].t, "gun runs dry:", "the hint names the sidearm")
	assert_true(String(dock.hint()[1].t).begins_with("Revolver"))
	var o: Dictionary = cab.player_hud.rounds()
	assert_eq([o.kind, o.text, o.low], [&"count", "18", false], "its ammo left over the head")
	_found(&"shotgun", 4)
	assert_eq([dock.rounds().low, dock.rounds().text, dock.ammo_segments()], [true, "LOW", 1])
	assert_true(cab.player_hud.rounds().low, "coral when low")
	dock.queue_redraw()
	await wait_process_frames(2)


# --- 3. The pickups row and the hint --------------------------------------------------------------

func test_the_pickups_row_and_the_battery_hint() -> void:
	await _hosted()
	var dock := cab.survival_dock
	var drops: Node = runner.get(&"_drops")
	assert_not_null(drops)
	drops.set(&"crates_taken", 3)
	cab.refresh()
	var row := dock.pickups()
	assert_eq(row.size(), 1, "crates only: no battery before a passive runs on one")
	assert_eq([row[0].slot, row[0].label, row[0].value], [&"crates", "CRATES", "3"])
	assert_eq(dock.hint()[0].t, "open a crate:", "M64.5 (G4): says what to do")
	# A passive on a battery: its charge in seconds and a bar.
	var lo := _lo()
	assert_true(lo.give(&"orbit", 1))
	lo.refill_battery()
	cab.refresh()
	row = dock.pickups()
	assert_eq(row.size(), 2, "the battery joins the row")
	assert_eq([row[1].slot, row[1].label, row[1].value, row[1].low], [&"battery", "ORBIT", "20 S", false])
	assert_almost_eq(float(row[1].frac), 1.0, 0.001)
	assert_eq(dock.hint()[0].t, "batteries:", "no scripted battery in S8")
	lo.set(&"_battery", {&"orbit": 3.0})
	cab.refresh()
	row = dock.pickups()
	assert_eq([row[1].value, row[1].low], ["3 S", true], "low")
	assert_almost_eq(float(row[1].frac), 0.15, 0.001)
	var b: Dictionary = cab.player_hud.battery()
	assert_true(b.on and b.low, "the cell beside the player, low")
	lo.set(&"_battery", {&"orbit": 0.0})
	cab.refresh()
	assert_eq(dock.pickups()[1].value, "OUT")
	# S11 drops three batteries on Survival (none on the other paths): "battery: n of 3".
	var s11 := CampaignDB.get_session(S11)
	assert_not_null(s11)
	assert_eq(RailState.battery_drops(s11, &"survival"), 3, "three scripted batteries on Survival")
	assert_eq(RailState.battery_drops(s11, &"arsenal"), 0)
	assert_eq(RailState.battery_drops(null, &"survival"), 0)
	cab.snap.path.ammo.battery_drops = 3
	assert_eq([dock.hint()[0].t, dock.hint()[1].t], ["batteries:", "0 of 3 found"])
	EventBus.pickup_taken.emit(&"battery", &"")
	assert_eq(cab.pickups.batteries, 1, "a battery taken is counted")
	assert_eq(dock.hint()[1].t, "1 of 3 found")
	dock.queue_redraw()
	await wait_process_frames(2)


# --- 4. On the view -------------------------------------------------------------------------------

func test_the_rounds_over_the_head_clear_the_dash_ring() -> void:
	await _hosted()
	var hud := cab.player_hud
	assert_not_null(hud)
	assert_true(hud.ring().on, "the dash is live")
	var ring: Rect2i = hud.ring_rect()
	var pips: Rect2i = hud.rounds_rect()
	assert_eq(hud.rounds().kind, &"pips")
	assert_gt(pips.size.x, 0)
	assert_false(pips.intersects(ring), "the pips do not touch the ring")
	assert_lte(pips.end.y + 2, ring.position.y, "a gap of at least 2 art px")
	assert_true(pips.position.x < 0 and pips.end.x > 0, "centred over the head")
	assert_lt(pips.end.y, 0, "over the head")
	_found(&"shotgun", 18)
	var count: Rect2i = hud.rounds_rect()
	assert_eq(hud.rounds().kind, &"count")
	assert_false(count.intersects(ring), "a gun's ammo left clears the ring too")
	var lo := _lo()
	lo.give(&"orbit", 1)
	lo.refill_battery()
	cab.refresh()
	assert_true(hud.battery().on)
	assert_false(hud.battery_rect().intersects(ring), "the battery cell beside the ring")
	assert_gt(hud.hearts_at().y, ring.end.y - 1, "the hearts under the feet, under the ring")
	# The flat rounds hide while the cabinet's draw; they come back with the look off.
	await wait_process_frames(2)
	var flat: Node2D = game.player.get_node_or_null(^"AmmoOverhead")
	assert_not_null(flat, "the path's own rounds")
	assert_false(flat.visible, "hidden under the cabinet's pips")
	hud.queue_redraw()
	await wait_process_frames(2)
	Skins.use(null)
	await wait_process_frames(2)
	assert_true(flat.visible, "back in the flat look")
	assert_null(game.player.get_node_or_null(^"CabinetPlayerHud"))


func test_pickups_fly_to_their_tiles() -> void:
	await _hosted()
	var pk := cab.pickups
	var dock := cab.survival_dock
	assert_not_null(pk)
	assert_true(pk.shown())
	EventBus.pickup_taken.emit(&"battery", &"")
	EventBus.pickup_taken.emit(&"ammo", &"")
	EventBus.pickup_taken.emit(&"heal", &"")
	assert_eq(pk.flights.map(func(f: Dictionary) -> StringName: return f.slot), [&"battery", &"rounds"], "a heal does not fly")
	# A crate: the crate count rose before the signal (Drops counts it on `taken`).
	var drops: Node = runner.get(&"_drops")
	drops.set(&"crates_taken", int(drops.get(&"crates_taken")) + 1)
	EventBus.pickup_taken.emit(&"weapon", &"shotgun")
	EventBus.pickup_taken.emit(&"weapon", &"laser")
	var slots: Array = pk.flights.map(func(f: Dictionary) -> StringName: return f.slot)
	assert_eq(slots.slice(2), [&"crates", &"gun"], "a crate to CRATES, a dropped gun to the gun tile")
	assert_eq(pk.flights[3].label, "LASER")
	# Mid-flight: flashed at the player first, then on its way to the tile.
	var f: Dictionary = pk.flights[1]
	assert_eq(pk.flight_at(f)[0], f.from, "it flashes where it was taken")
	f.age = CabinetPickups.FLASH + CabinetPickups.FLY * 0.5
	var mid: Vector2 = pk.flight_at(f)[0]
	var to := dock.slot_rect(&"rounds").get_center()
	assert_lt(mid.distance_to(to), (f.from as Vector2).distance_to(to), "on its way")
	f.age = 0.0
	pk.queue_redraw()
	await wait_process_frames(1)
	pk._process(1.0)
	assert_eq(pk.flights.size(), 0, "all landed")
	assert_true(pk.landing(&"crates") and pk.landing(&"rounds"), "the tiles flash as they land")
	pk.queue_redraw()
	await wait_process_frames(1)   # it draws without an engine error
	pk._process(1.0)
	assert_false(pk.landing(&"crates"), "then the flash is over")


func test_reduce_flashing_fades_in_place() -> void:
	await _hosted()
	SaveGame.set_setting("reduce_flashing", true)
	var pk := cab.pickups
	EventBus.pickup_taken.emit(&"battery", &"")
	assert_eq(pk.flights.size(), 1)
	var f: Dictionary = pk.flights[0]
	assert_true(f.fade, "a fade, not a flight")
	f.age = CabinetPickups.FADE * 0.5
	var at: Array = pk.flight_at(f)
	assert_eq(at[0], f.from, "it never moves")
	assert_almost_eq(float(at[1]), 0.5, 0.01, "it fades")
	pk.queue_redraw()
	await wait_process_frames(1)
	pk._process(1.0)
	assert_true(pk.landing(&"battery"))
	assert_true(pk.lands[0].fade, "the tile's label fades with no dither flash")
	var code := FileAccess.get_file_as_string("res://ui/cabinet/cabinet_pickups.gd")
	assert_true(code.contains("not bool(l.fade)") and code.contains("not bool(f.fade)"), "the flashes are skipped on a fade")
	# The low-HP beat is the only motion on the player and it stays still too (M48.6b); the pips
	# have no motion of their own.
	pk.queue_redraw()
	await wait_process_frames(1)


# --- 5. What stays ----------------------------------------------------------------------------------

func test_the_flat_look_keeps_its_ammo_widget_and_rounds() -> void:
	await _hosted(&"path_survival", false)
	assert_null(host.rail, "no cabinet before S9's reveal")
	var flat: Node2D = game.player.get_node_or_null(^"AmmoOverhead")
	assert_not_null(flat)
	assert_true(flat.visible, "the flat rounds over the head")
	assert_null(game.player.get_node_or_null(^"CabinetPlayerHud"))
	assert_true(game.hud.path_widget != null and game.hud.path_widget.visible, "the corner's ammo widget")
	Skins.disabled = true   # --skins=off
	Skins.use(Skins.pixel())
	await wait_process_frames(2)
	assert_null(host.rail, "--skins=off never builds it")
	assert_true(flat.visible)
