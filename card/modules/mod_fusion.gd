extends CardModule
## M77 FUSION (FORGE): the two held guns merge into one legendary gun. When both qualify the FUSE
## prompt shows between the two weapon cards (the result's drawing on it: the recipe hint); G
## (CardGame.FUSE, a key nothing else uses) or a click on the prompt fuses them. The fused gun
## takes slot 1, slot 2 is empty (a new gun can be found for it). Recipes (the order does not
## matter, CardGuns.RECIPES): pistol + laser = Bit gun, shotgun + launcher = RAM launcher,
## laser + revolver = Tesla gun; any other pair (the epics too) = Glitch gun. A legendary never
## fuses again. Nothing stops: a short fold on the tower and a "FUSED" beat on the player.
## States: PROTOTYPE both guns at the rank cap (Level-up's state; without Level-up no gun ranks,
## so nothing fuses), the fused gun starts at rank 1; 1.0 both at Tuning.card_fuse_rank (3) or
## more, it keeps the higher rank; OVERCLOCKED as 1.0 and it keeps both parents' rank-6 mechanics.
## Ejected: nothing more fuses; a fused gun stays (what a module gave stays).

var fused := 0               ## fusions made (tests)
var last := ""               ## the last fused gun's id
var refused := 0             ## G pressed while nothing qualified (tests)
var _say_at := -100000


func on_action(action: StringName) -> void:
	if action == CardGame.FUSE:
		try_fuse()


## True when the two held guns may fuse now.
func ready() -> bool:
	return is_instance_valid(game.player) and CardGuns.can_fuse(game.loadout(), state)


## The gun the two held guns would fuse into ("" fewer than two).
func result() -> String:
	var lo := game.loadout() if is_instance_valid(game.player) else null
	if lo == null or lo.slots.size() < 2:
		return ""
	return CardGuns.recipe(String(lo.slots[0].def.id), String(lo.slots[1].def.id))


## G or a click: the two guns fuse when they qualify (true), else a small refusal and the mascot
## says what is missing (once a second at most).
func try_fuse() -> bool:
	if game.ended != &"" or game.panels.mode != &"":
		return false
	var lo := game.loadout()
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
	game.perch.say("%s! A LEGENDARY." % w.def.title.to_upper(), KitArt.BLOB_SURPRISED)
	return true


## What the mascot says when G is pressed too early.
func _need_line() -> String:
	var lo := game.loadout()
	if lo.slots.size() < 2:
		return "FUSION NEEDS TWO GUNS."
	for g in lo.slots:
		if CardGuns.tier(String(g.def.id)) == CardGuns.LEGENDARY:
			return "A LEGENDARY WON'T FUSE AGAIN."
	if state <= PROTOTYPE:
		return "BOTH GUNS AT MAX RANK FIRST." if game.card.module("level_up") != null else "NO RANKS WITHOUT LEVEL-UP."
	return "BOTH GUNS AT RANK %d FIRST." % Tuning.card_fuse_rank


## What the widget shows now: the two guns (their drawings), which qualify, the result, the need.
func widget_state() -> Dictionary:
	if not is_instance_valid(game.player):
		return {}
	var lo := game.loadout()
	var guns: Array = []
	var ok: Array = []
	var need := Tuning.card_fuse_rank if state > PROTOTYPE else lo.rank_cap
	for g in lo.slots:
		guns.append(CardGuns.look_of(g))
		ok.append(CardGuns.tier(String(g.def.id)) < CardGuns.LEGENDARY and g.rank >= need)
	var text := "2 GUNS" if lo.slots.size() < 2 else ("MAX" if state <= PROTOTYPE else "R%d" % need)
	return {"guns": guns, "ok": ok, "ready": ready(), "result": result(), "need": text, "fused": fused,
		"calm": SaveGame.reduce_flashing()}
