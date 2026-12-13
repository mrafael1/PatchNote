extends GutTest
## M126 (mockup v42): the UPGRADES workshop (CardWorkshop). An install pays its price through
## CardUpgrades.buy() and raises the level; a short purse or a maxed upgrade refuses; LEFT / RIGHT
## move the choice within the four holograms; Esc closes it (Esc during an install skips it first);
## Enter skips an install; the picture keeps the old level until the part is on. Every test fails
## without M126 (no CardWorkshop). The profile is off under -s: nothing here writes a save.

var ws: CardWorkshop


func before_each() -> void:
	SaveGame.go_inert()
	CardProfile.clear_upgrades()
	ws = CardWorkshop.new()
	add_child_autofree(ws)
	ws.set_process(false)


func after_each() -> void:
	CardProfile.clear_upgrades()


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func test_install_pays_and_raises_the_level() -> void:
	assert_false(CardProfile.on(), "a -s run never touches the save")
	CardProfile.bytes = 130
	CardProfile.upgrades = {CardUpgrades.KIT: 0}
	assert_true(ws.install(0), "V1.0 costs 50 of 130")
	assert_eq(CardUpgrades.level(CardUpgrades.KIT), 1)
	assert_eq(CardUpgrades.bytes(), 80)
	assert_true(ws.installing())
	assert_eq(ws.shown_level(CardUpgrades.KIT), 0, "the picture keeps the old level at first")
	assert_eq(ws.shown_bytes(), 130, "the counter keeps the old purse at first")
	ws.step(CardWorkshop.DUR * 0.7)
	assert_eq(ws.shown_level(CardUpgrades.KIT), 1, "the part is on past APPLY")
	assert_eq(ws.shown_bytes(), 80)
	ws.step(CardWorkshop.DUR * 0.4)
	assert_false(ws.installing(), "the install ends by itself")


func test_short_purse_refuses() -> void:
	CardProfile.bytes = 19
	assert_false(ws.install(0), "V0.1 costs 20")
	assert_eq(CardUpgrades.level(CardUpgrades.KIT), -1)
	assert_eq(CardUpgrades.bytes(), 19)
	assert_false(ws.installing())
	CardProfile.bytes = 99
	assert_false(ws.install(2), "the bay costs 100")


func test_maxed_refuses() -> void:
	CardProfile.bytes = 999
	CardProfile.upgrades = {CardUpgrades.GUN: 2, CardUpgrades.BACKUP: 0}
	assert_false(ws.install(1), "the locker is OC")
	assert_false(ws.install(3), "the backup is one install")
	assert_eq(CardUpgrades.bytes(), 999)


func test_arrows_clamp_the_choice() -> void:
	assert_eq(ws.sel, 0)
	ws.handle(_key(KEY_LEFT))
	assert_eq(ws.sel, 0)
	for i in 6:
		ws.handle(_key(KEY_RIGHT))
	assert_eq(ws.sel, 3)
	ws.handle(_key(KEY_A))
	assert_eq(ws.sel, 2)
	ws.handle(_key(KEY_D))
	assert_eq(ws.sel, 3)


func test_mouse_hover_and_click() -> void:
	CardProfile.bytes = 20
	var m := InputEventMouseMotion.new()
	ws.handle(m, ws.hologram_rect(1).get_center())
	assert_eq(ws.sel, 1, "hovering a hologram chooses it")
	var c := InputEventMouseButton.new()
	c.button_index = MOUSE_BUTTON_LEFT
	c.pressed = true
	ws.handle(c, ws.hologram_rect(0).get_center())
	assert_eq(ws.sel, 0)
	assert_true(ws.installing(), "a click installs it")
	assert_eq(CardUpgrades.level(CardUpgrades.KIT), 0)


func test_esc_closes() -> void:
	watch_signals(ws)
	assert_true(ws.handle(_key(KEY_ESCAPE)))
	assert_signal_emitted(ws, "closed")
	assert_true(ws.done)


func test_esc_during_install_skips_first() -> void:
	CardProfile.bytes = 20
	watch_signals(ws)
	ws.handle(_key(KEY_ENTER))
	assert_true(ws.installing(), "Enter installs the chosen one")
	ws.handle(_key(KEY_ESCAPE))
	assert_false(ws.installing(), "Esc skips the install")
	assert_signal_not_emitted(ws, "closed")
	ws.handle(_key(KEY_ESCAPE))
	assert_signal_emitted(ws, "closed")


func test_skip_ends_the_install() -> void:
	CardProfile.bytes = 100
	assert_true(ws.install(2))
	ws.step(0.1)
	ws.handle(_key(KEY_ENTER))
	assert_false(ws.installing(), "Enter during the install skips it")
	assert_eq(ws.shown_level(CardUpgrades.BAY), 0)
	assert_eq(ws.shown_bytes(), 0)
	assert_true(ws.install(0) == false, "nothing left to pay with")
	CardProfile.bytes = 20
	assert_true(ws.install(0))
	ws.skip()
	assert_false(ws.installing())
	assert_eq(CardUpgrades.level(CardUpgrades.KIT), 0)


func test_draws_every_state() -> void:
	CardProfile.bytes = 130
	CardProfile.upgrades = {CardUpgrades.KIT: 2, CardUpgrades.GUN: 0, CardUpgrades.BAY: 0}
	for i in 4:
		ws.sel = i
		var b := CardWorkshop.static_buf(i)
		assert_gt(b.count(), 0)
		for lv in [-1, 0, 1, 2]:
			if lv < CardUpgrades.steps(CardUpgrades.IDS[i]):
				assert_gt(CardWorkshop.card_buf(CardUpgrades.IDS[i], lv, 130, 0).count(), 0)
				assert_gt(CardWorkshop.holo_buf(CardUpgrades.IDS[i], lv, true, false, 1).count(), 0)
	assert_true(ws.install(1))
	for p in [0.1, 0.4, 0.64, 0.8]:
		ws.inst.p = p
		ws.queue_redraw()
		await wait_process_frames(1)
	assert_true(ws.installing())
