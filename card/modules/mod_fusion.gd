extends CardModule
## M77 FUSION (FORGE): the two held guns merge into one legendary gun. When both qualify the FUSE
## prompt shows between the two weapon cards (the result's drawing on it: the recipe hint); G
## (CardGame.FUSE, a key nothing else uses) or a click on the prompt fuses them. The fused gun
## takes slot 1, slot 2 is empty (a new gun can be found for it). Recipes (the order does not
## matter, CardGuns.RECIPES): pistol + laser = Bit gun, shotgun + launcher = RAM launcher,
## laser + revolver = Tesla gun; any other pair (the epics too) = Glitch gun. A legendary never
## fuses again. Nothing stops: a short fold on the tower and a "FUSED" beat on the player.
## States (M77c, owner 2026-12-04: no rank condition; any two held guns fuse at any rank, since a
## module never requires another module). M99 (owner 2026-12-08, FEEDBACK 12): the fused gun keeps
## the higher rank and both parents' rank-6 mechanics at every state; a state is one MERGE CHARGE
## (CardGuns.merge_charges): PROTOTYPE two guns fuse into one; 1.0 a third gun may merge into that
## legendary; OVERCLOCKED a fourth. A merge (CardGuns.infuse): G (or the prompt) with the
## legendary and a gun that is not legendary in hand; the legendary KEEPS ITS OWN SELF, takes that
## gun's rank-6 mechanic (never twice), the higher rank and its shots; that gun is spent and slot 2
## empties. The FUSE prompt shows the legendary's drawing; the "MERGED" beat and a small lime sign.
## Both parents' evolutions go on a fusion (the fused gun can evolve again: at once with Evolve
## slotted); a merge keeps the legendary's.
## Ejected: nothing more fuses; a fused gun stays (what a module gave stays).
## EVOLVED (Evolve overclocked right above it; M99, replacing M77d's evolved-only third-gun
## infusion, which every state now has): one more merge charge.
## M138.2 GUN DOG (with Trainer, card-wide): the key with an awake monster within
## Tuning.card_gundog_reach and a spare gun held feeds that gun to the monster instead (mod_trainer.gd
## feed); away from the team it fuses as ever.

var fused := 0               ## fusions made (tests)
var last := ""               ## the last fused gun's id
var refused := 0             ## G pressed while nothing qualified (tests)
var infused := 0             ## M77d: third guns' mechanics a legendary took (evolved)
var _say_at := -100000


func on_action(action: StringName) -> void:
	if action == CardGame.FUSE:
		var team := game.card.module("trainer")
		if team != null and bool(team.call(&"feed")):
			return   # M138.2 GUN DOG: a monster beside you takes the spare gun instead of a fusion
		try_fuse()


## True when the two held guns may fuse now.
func ready() -> bool:
	return is_instance_valid(game.player) and (CardGuns.can_fuse(game.loadout(), state) or can_infuse())


## M99: the guns a legendary may hold at this state (2 at prototype, 3 at 1.0, 4 overclocked; one
## more evolved), as merge charges.
func charges() -> int:
	return CardGuns.merge_charges(state, evolved())


## M99: a gun may merge into the held legendary now (a charge left).
func can_infuse() -> bool:
	return is_instance_valid(game.player) and CardGuns.infusable(game.loadout(), charges()) != null


## The gun the two held guns would fuse into ("" fewer than two).
func result() -> String:
	var lo := game.loadout() if is_instance_valid(game.player) else null
	if lo == null or lo.slots.size() < 2:
		return ""
	if can_infuse():
		return String(CardGuns.infusable(lo, charges()).def.id)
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
		beat.fly = CardGuns.inside(w)   # M117.6: both parents fly into it, then sit under the word
		beat.inside = CardGuns.inside(w)
	# M77c: a fusion drops both parents' evolutions; the mascot says so when one had evolved.
	# M117.6 (owner: "I wasn't sure all weapons were inside"): the line names every gun inside.
	game.perch.say("%s A LEGENDARY.%s" % [CardGuns.inside_line(w), " EVOLUTIONS RESET." if was_evo else ""], KitArt.BLOB_SURPRISED)
	return true


## M99: the other gun merges into the legendary (the fold, the MERGED beat).
func _infuse(lo: Loadout) -> bool:
	var third := ""
	for g in lo.slots:
		if CardGuns.tier(String(g.def.id)) != CardGuns.LEGENDARY:
			third = String(g.def.id)
	var w := CardGuns.infuse(lo, charges())
	if w == null:
		return false
	infused += 1
	last = String(w.def.id)
	lo.select_slot(0)
	game.tower.fuse_flash()
	game.sound.play(&"rank_gild")
	var beat := game.level_beat()
	if beat != null:
		beat.word = "MERGED"
		beat.word_ramp = "magenta"
		beat.gun = CardGuns.look_of(w)
		beat.max_rank = true
		beat.fly = [third] as Array[String]   # M117.6: the absorbed gun flies in; the row lists all
		beat.inside = CardGuns.inside(w)
	evo_sign()
	game.perch.say(CardGuns.inside_line(w), KitArt.BLOB_SURPRISED)
	return true


## What the mascot says when G is pressed too early.
func _need_line() -> String:
	var lo := game.loadout()
	if lo.slots.size() < 2:
		return "FUSION NEEDS TWO GUNS."
	for g in lo.slots:
		if CardGuns.tier(String(g.def.id)) == CardGuns.LEGENDARY:
			return "NO MERGE LEFT. UPGRADE FUSION." if state < OVERCLOCKED else "IT HOLDS ALL IT CAN."
	return "NOTHING TO FUSE."


## What the widget shows now: the two guns (their drawings), which qualify, the result, the need.
func widget_state() -> Dictionary:
	if not is_instance_valid(game.player):
		return {}
	var lo := game.loadout()
	var guns: Array = []
	var ok: Array = []
	var legend := false
	var final := ""   # M99.1: the held legendary with no merge left (the result slot keeps it)
	for g in lo.slots:
		guns.append(CardGuns.look_of(g))
		var is_legend := CardGuns.tier(String(g.def.id)) >= CardGuns.LEGENDARY
		# M99.1 (owner 2026-12-09): a legendary with a merge charge left stays lit (it fuses again).
		var left := is_legend and CardGuns.merges(g) < charges()
		ok.append(not is_legend or left)
		legend = legend or is_legend
		if is_legend and not left:
			final = CardGuns.look_of(g)
	var text := ("MAX" if final != "" else "+1 GUN") if legend and lo.slots.size() < 2 else 			("2 GUNS" if lo.slots.size() < 2 else ("MAX" if legend and not can_infuse() else ""))
	return {"guns": guns, "ok": ok, "ready": ready(), "result": result(), "need": text, "fused": fused,
		"final": final,
		"calm": SaveGame.reduce_flashing(), "charges": charges(), "merges": _held_merges()}


## M99: the merges of the legendary in hand (0: none held).
func _held_merges() -> int:
	for g in game.loadout().slots:
		if CardGuns.tier(String(g.def.id)) == CardGuns.LEGENDARY:
			return CardGuns.merges(g)
	return 0
