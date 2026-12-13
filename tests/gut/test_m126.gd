extends GutTest
## M126 (mockup v42, owner 2026-12-13): the permanent upgrades. BYTES are earned in real runs and
## kept by the save (`card_bytes`, `card_upgrades`, sparse top-level keys through CardProfile);
## the hub's UPGRADES folder opens the workshop (CardWorkshop, test_m126_workshop); a run applies
## them at its start: EXPANSION BAY's 5th bay, BACKUP SAVE's revive, STARTER KIT's chips and GUN
## LOCKER's guns on the first room's floor. The hub's PATCH NOTES folder is CODEX now.
## Every test here fails without M126 (no CardUpgrades, CardProfile.earn, apply_upgrades).
## Disk tests use a scratch save path; the logs are redirected.

const TEST_DIR := "user://m126_check"
const TEST_SAVE := "user://m126_check/save.json"
const TEST_LOG := "user://m126_check/runs.jsonl"
const TEST_CARD_LOG := "user://m126_check/card_runs.jsonl"

var game: CardGame


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardProfile.clear_discovered()
	CardProfile.clear_upgrades()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.clear_discovered()
	CardProfile.clear_upgrades()
	KitTower.layout(KitTower.UNITS, 300)
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


## A real run (no title: a test boots straight in, and apply_upgrades runs as on a restart).
func _boot(seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _starters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in game.dropped:
		if int(d.get("reroll", 0)) == CardGame.STARTER:
			out.append(d)
	return out


func _starter_guns() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in game.floor_guns.guns:
		if bool(d.get("starter", false)):
			out.append(d)
	return out


# --- the save --------------------------------------------------------------------------------

func test_bytes_and_upgrades_are_written_read_back_and_an_old_save_gets_the_tutorials_bytes() -> void:
	var old := SaveGame.new_state()   # an existing save: no tutorial_done key = played
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_eq(CardProfile.bytes, CardUpgrades.BYTES_TUTORIAL, "an older save played its tutorial")
	assert_eq(CardUpgrades.level(CardUpgrades.KIT), -1)
	assert_true(CardProfile.earn(30))
	assert_true(CardUpgrades.buy(CardUpgrades.KIT), "50 >= 20")
	assert_eq(CardProfile.bytes, 30)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	assert_eq(int(raw[CardProfile.BYTES]), 30)
	assert_eq(int(raw[CardProfile.UPGRADES][CardUpgrades.KIT]), 0)
	assert_true(raw.has("settings"), "the rest of the file kept")
	CardProfile.clear_upgrades()
	CardProfile.load_profile()
	assert_eq(CardProfile.bytes, 30, "read back")
	assert_eq(CardUpgrades.level(CardUpgrades.KIT), 0)


func test_buying_follows_the_prices_and_stops_at_the_last_version() -> void:
	CardProfile.bytes = 190
	assert_false(CardUpgrades.buy("nope"))
	for lv in 3:
		assert_true(CardUpgrades.buy(CardUpgrades.GUN), "version %d" % lv)
	assert_eq(CardUpgrades.level(CardUpgrades.GUN), 2)
	assert_eq(CardProfile.bytes, 0)
	CardProfile.bytes = 999
	assert_false(CardUpgrades.buy(CardUpgrades.GUN), "OC is the last")
	assert_true(CardUpgrades.buy(CardUpgrades.BAY))
	assert_false(CardUpgrades.buy(CardUpgrades.BAY), "a single install")
	CardProfile.bytes = 59
	assert_false(CardUpgrades.buy(CardUpgrades.BACKUP), "short")
	assert_eq(CardProfile.bytes, 59)


# --- the hub ---------------------------------------------------------------------------------

func test_the_hub_opens_the_workshop_and_codex_is_the_old_patch_notes() -> void:
	var h := CardHub.new()
	h.bytes = 42
	add_child_autofree(h)
	assert_eq(CardHub.LABELS[CardHub.PATCH_NOTES], "CODEX")
	var i := -1
	for j in CardHub.ICONS.size():
		if CardHub.ICONS[j].id == CardHub.UPGRADES:
			i = j
	var got: Array[String] = []
	h.chosen.connect(func(id: String) -> void: got.append(id))
	h.set_sel(i)
	assert_true(h.line.contains("42 BYTES"))
	h.confirm()
	for k in 600:
		h.step(1.0 / 60.0)
		if not got.is_empty():
			break
	assert_eq(got, [CardHub.UPGRADES] as Array[String])
	assert_eq(h.mode, "board")
	h.board_closed(h.combos, 12)
	assert_eq(h.mode, "desk")
	assert_eq(h.bytes, 12)


# --- the run ---------------------------------------------------------------------------------

func test_without_upgrades_a_run_starts_as_before() -> void:
	await _boot()
	assert_true(game.upgrades_on)
	assert_eq(game.card.size(), 4)
	assert_eq(game.tower.bay_count(), 4)
	assert_eq(_starters().size(), 0)
	assert_eq(_starter_guns().size(), 0)
	assert_false(game.backup_left)
	assert_eq(game.loadout().slots.size(), 1)


func test_expansion_bay_gives_the_card_a_fifth_bay_that_holds_a_module() -> void:
	CardProfile.upgrades = {CardUpgrades.BAY: 0}
	await _boot()
	assert_eq(game.card.size(), 5)
	assert_eq(game.tower.bay_count(), 5)
	for id: String in ["grapple", "gold", "crates", "auto_fire", "slow_motion"]:
		game.card.slot_in(id)
	assert_eq(game.card.at(4).id, "slow_motion", "the 5th bay holds one")
	assert_true(game.card.full())
	assert_lt(Rect2(KitTower.mount_rect(4)).end.y, 300.0, "it fits the smallest frame")


func test_starter_kit_lays_two_chips_and_taking_one_scraps_the_other() -> void:
	CardProfile.upgrades = {CardUpgrades.KIT: 0}
	await _boot()
	var s := _starters()
	assert_eq(s.size(), 2)
	assert_ne(s[0].id, s[1].id)
	assert_eq(int(s[0].state), 0, "V0.1 deals prototypes")
	var i := game.dropped.find(s[0])
	assert_true(game.take_drop(i))
	assert_true(game.card.has(String(s[0].id)))
	assert_eq(_starters().size(), 0, "the other went")


func test_starter_kit_oc_deals_three_at_v1() -> void:
	CardProfile.upgrades = {CardUpgrades.KIT: 2}
	await _boot()
	var s := _starters()
	assert_eq(s.size(), 3)
	for d in s:
		assert_eq(int(d.state), CardModule.ONE)


func test_gun_locker_v01_swaps_the_pistol_for_the_pick() -> void:
	CardProfile.upgrades = {CardUpgrades.GUN: 0}
	await _boot()
	var g := _starter_guns()
	var ids: Array[String] = []
	for d in g:
		ids.append(String(d.gun))
	ids.sort()
	assert_eq(ids, ["revolver", "shotgun"] as Array[String])
	var at := game.floor_guns.guns.find(g[0])
	assert_true(game.floor_guns.take(at))
	assert_eq(game.loadout().slots.size(), 1, "one gun: the pick")
	assert_eq(String(game.loadout().current().def.id), String(g[0].gun))
	assert_eq(_starter_guns().size(), 0, "the other went")
	assert_eq(game.floor_guns.guns.size(), 0, "the pistol is not dropped")


func test_gun_locker_v1_holsters_the_pick_and_oc_adds_a_rare() -> void:
	CardProfile.upgrades = {CardUpgrades.GUN: 2}
	await _boot()
	var g := _starter_guns()
	assert_eq(g.size(), 3)
	assert_true(String(g[2].gun) in CardUpgrades.RARE_GUNS)
	assert_true(game.floor_guns.take(game.floor_guns.guns.find(g[2])))
	assert_eq(game.loadout().slots.size(), 2, "the pistol and the pick")
	assert_eq(String(game.loadout().slots[0].def.id), "pistol")
	assert_eq(game.loadout().slots[1].rank, 1, "no rank from an upgrade")


func test_backup_save_revives_once_with_two_hearts() -> void:
	CardProfile.upgrades = {CardUpgrades.BACKUP: 0}
	await _boot()
	assert_true(game.backup_left)
	var h := Component.find(game.player, Health) as Health
	var hit := DamageInfo.new()
	hit.amount = 99.0
	hit.faction = &"player"   # a hazard: no grace, no module guard; the backup still answers
	assert_false(h.take(hit), "the lethal hit is stopped")
	assert_almost_eq(h.hp(), CardUpgrades.BACKUP_HEARTS, 0.01)
	assert_false(game.backup_left)
	assert_eq(game.ended, &"")
	await wait_seconds(Tuning.card_backup_invuln + 0.2)
	h.take(hit)
	assert_true(h.dead, "only once")


func test_bytes_come_from_real_runs_and_first_combos() -> void:
	await _boot()
	game.earn_bytes(CardUpgrades.BYTES_STAGE)
	assert_eq(CardProfile.bytes, 10)
	assert_eq(game.bytes_run, 10)
	assert_true("BYTES EARNED 10" in game.end_rows())
	var row: Array = CardCombos.TABLE[0]   # a secret combo found for the first time
	game.card.slot_in(String(row[1][0]))
	game.card.slot_in(String(row[1][1]))
	await wait_physics_frames(3)
	assert_true(String(row[0]) in CardProfile.found("combos"), "formed")
	assert_eq(CardProfile.bytes, 10 + CardUpgrades.BYTES_COMBO)
	var before := CardProfile.bytes
	game.tutorial = CardTutorial.new()   # a tutorial run earns no stage BYTES
	game.earn_bytes(CardUpgrades.BYTES_STAGE)
	assert_eq(CardProfile.bytes, before)
	game.tutorial.free()
	game.tutorial = null


# --- M126.2: the playtest's first steps ----------------------------------------------------------

## The hub keeps the RUN drives locked while the tutorial or a first workshop visit is due, and
## puts the cursor on the folder that is due; both runs open after.
func test_m126_2_tutorial_then_upgrades_then_both_runs() -> void:
	var h := CardHub.new()
	h.tutorial_due = true
	h.workshop_due = true
	add_child_autofree(h)
	var run_i := -1
	var quick_i := -1
	for j in CardHub.ICONS.size():
		match String(CardHub.ICONS[j].id):
			CardHub.RUN:
				run_i = j
			CardHub.RUN_QUICK:
				quick_i = j
	assert_eq(String(CardHub.ICONS[h.first_sel()].id), CardHub.TUTORIAL)
	for i in [run_i, quick_i]:
		h.set_sel(i)
		h.confirm()
		assert_eq(h.mode, "desk", "locked")
		assert_true(h.line.contains("TUTORIAL FIRST"))
		assert_eq(h._tag(String(CardHub.ICONS[i].id))[0], "LOCKED")
	h.tutorial_due = false
	assert_eq(String(CardHub.ICONS[h.first_sel()].id), CardHub.UPGRADES)
	assert_eq(h._tag(CardHub.UPGRADES)[0], "NEW")
	h.set_sel(run_i)
	h.confirm()
	assert_true(h.line.contains("UPGRADES FIRST"))
	h.workshop_due = false
	assert_eq(h.first_sel(), CardHub.HOME)
	for i in [run_i, quick_i]:
		h.mode = "desk"
		h.set_sel(i)
		h.confirm()
		assert_eq(h.mode, "enter", "both runs open")


## The workshop's first visit is written; EXPANSION BAY is installed on every profile a boot reads.
func test_m126_2_free_bay_and_the_first_visit_are_saved() -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(SaveGame.new_state()))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_false(CardProfile.free_on, "a test's scratch profile gets nothing free")
	assert_eq(CardUpgrades.level(CardUpgrades.BAY), -1)
	CardProfile.free_on = true   # as a real boot's profile
	assert_eq(CardUpgrades.level(CardUpgrades.BAY), 0, "the 5th bay from the start")
	assert_false(CardProfile.workshop_seen)
	assert_true(CardProfile.mark_workshop_seen())
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	assert_true(raw[CardProfile.WORKSHOP_SEEN])
	assert_false(raw.has(CardProfile.UPGRADES), "the free bay is not written")
	CardProfile.clear_upgrades()
	CardProfile.load_profile()
	assert_true(CardProfile.workshop_seen, "read back")


## The tutorial shows the secret combo in the chart's CODEX section.
func test_m126_2_the_tutorial_has_a_codex_beat() -> void:
	var foci: Array[String] = []
	for b: Array in CardTutorial.PASSIVE_BEATS:
		foci.append(String(b[1]))
	assert_eq(foci, ["chart", "secret", "codex", "bar"] as Array[String])
