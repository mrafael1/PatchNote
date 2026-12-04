extends CardModule
## M77 FUSION (FORGE): the two held guns merge into one legendary gun. When both qualify the FUSE
## prompt shows between the two weapon cards (the result's drawing on it: the recipe hint); G
## (CardGame.FUSE, a key nothing else uses) or a click on the prompt fuses them. The fused gun
## takes slot 1, slot 2 is empty (a new gun can be found for it). Recipes (the order does not
## matter, CardGuns.RECIPES): pistol + laser = Bit gun, shotgun + launcher = RAM launcher,
## laser + revolver = Tesla gun; any other pair (the epics too) = Glitch gun. A legendary never
## fuses again. Nothing stops: a short fold on the tower and a "FUSED" beat on the player.
## States (M77c, owner 2026-12-04: no rank condition; any two held guns fuse at any rank, since a
## module never requires another module): PROTOTYPE the fused gun starts at rank 1; 1.0 it keeps
## the higher rank; OVERCLOCKED as 1.0 and it keeps both parents' rank-6 mechanics. Both parents'
## evolutions go (the fused gun can evolve again: at once with Evolve slotted).
## Ejected: nothing more fuses; a fused gun stays (what a module gave stays).
## M77d EVOLVED (Evolve overclocked; my rule for "a third gun's rank-6 mechanic"): a legendary and
## another held gun that is not legendary may fuse once more: G (or the prompt) and the legendary
## KEEPS ITS OWN SELF and takes that third gun's rank-6 mechanic (CardGuns.infuse: its trait or its
## card-side mechanic); the third gun is spent and slot 2 empties. Once per legendary, never a
## mechanic it already keeps. The FUSE prompt shows the legendary's drawing; the "FUSED" beat and
## a small lime sign.

var fused := 0               ## fusions made (tests)
var last := ""               ## the last fused gun's id
var refused := 0             ## G pressed while nothing qualified (tests)
var infused := 0             ## M77d: third guns' mechanics a legendary took (evolved)
var _say_at := -100000


func on_action(action: StringName) -> void:
	if action == CardGame.FUSE:
		try_fuse()


## True when the two held guns may fuse now.
func ready() -> bool:
	return is_instance_valid(game.player) and (CardGuns.can_fuse(game.loadout(), state) or can_infuse())


## M77d evolved: a legendary may take a third gun's rank-6 mechanic now.
func can_infuse() -> bool:
	return evolved() and is_instance_valid(game.player) and CardGuns.infusable(game.loadout()) != null


## The gun the two held guns would fuse into ("" fewer than two).
func result() -> String:
	var lo := game.loadout() if is_instance_valid(game.player) else null
	if lo == null or lo.slots.size() < 2:
		return ""
	if can_infuse():
		return String(CardGuns.infusable(lo).def.id)
	return CardGuns.recipe(String(lo.slots[0].def.id), String(lo.slots[1].def.id))


## G or a click: the two guns fuse when they qualify (true), else a small refusal and the mascot
## says what is missing (once a second at most).
func try_fuse() -> bool:
	if game.ended != &"" or game.panels.mode != &"":
		return false
	var lo := game.loadout()
	if can_infuse():
		return _infuse(lo)
	var was_evo := false
	for g in lo.slots:
		was_evo = was_evo or CardGuns.evolved(g)
	var w := CardGuns.fuse(lo, state)
	if w == null:
		refused += 1
		game.sound.play(&"fountain_no")
		if Time.get_ticks_msec() - _say_at > 1000:
			_say_at = Time.get_ticks_msec()
			game.perch.say(_need_line(), KitArt.BLOB_THINKING)
		return false
	fused += 1
	last = String(w.def.id)
	lo.select_slot(0)
	game.tower.fuse_flash()
	game.sound.play(&"rank_gild")
	game.sound.play(&"pack_rip", 0.0, 0.8)
	var beat := game.level_beat()
	if beat != null:
		beat.word = "FUSED"
		beat.word_ramp = "magenta"
		beat.gun = last
		beat.max_rank = true
	# M77c: a fusion drops both parents' evolutions; the mascot says so when one had evolved.
	game.perch.say("%s! A LEGENDARY.%s" % [w.def.title.to_upper(), " EVOLUTIONS RESET." if was_evo else ""], KitArt.BLOB_SURPRISED)
	return true


## M77d evolved: the legendary takes the other gun's rank-6 mechanic (the fold, the FUSED beat).
func _infuse(lo: Loadout) -> bool:
	var third := ""
	for g in lo.slots:
		if CardGuns.tier(String(g.def.id)) != CardGuns.LEGENDARY:
			third = g.def.title.to_upper()
	var w := CardGuns.infuse(lo)
	if w == null:
		return false
	infused += 1
	last = String(w.def.id)
	lo.select_slot(0)
	game.tower.fuse_flash()
	game.sound.play(&"rank_gild")
	var beat := game.level_beat()
	if beat != null:
		beat.word = "FUSED"
		beat.word_ramp = "magenta"
		beat.gun = CardGuns.look_of(w)
		beat.max_rank = true
	evo_sign()
	game.perch.say("%s KEEPS THE %s'S RANK 6." % [w.def.title.to_upper(), third], KitArt.BLOB_SURPRISED)
	return true


## What the mascot says when G is pressed too early.
func _need_line() -> String:
	var lo := game.loadout()
	if lo.slots.size() < 2:
		return "FUSION NEEDS TWO GUNS."
	for g in lo.slots:
		if CardGuns.tier(String(g.def.id)) == CardGuns.LEGENDARY:
			return "A LEGENDARY WON'T FUSE AGAIN."
	return "NOTHING TO FUSE."


## What the widget shows now: the two guns (their drawings), which qualify, the result, the need.
func widget_state() -> Dictionary:
	if not is_instance_valid(game.player):
		return {}
	var lo := game.loadout()
	var guns: Array = []
	var ok: Array = []
	var legend := false
	for g in lo.slots:
		guns.append(CardGuns.look_of(g))
		ok.append(CardGuns.tier(String(g.def.id)) < CardGuns.LEGENDARY)
		legend = legend or CardGuns.tier(String(g.def.id)) >= CardGuns.LEGENDARY
	var text := "2 GUNS" if lo.slots.size() < 2 else ("LEGEND" if legend and not can_infuse() else "")
	return {"guns": guns, "ok": ok, "ready": ready(), "result": result(), "need": text, "fused": fused,
		"calm": SaveGame.reduce_flashing()}
