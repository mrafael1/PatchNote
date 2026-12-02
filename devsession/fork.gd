class_name Fork
extends Resource
## One question a dev session asks (PLAN v6 1.1), in devsession/forks/<id>.tres. Its
## options are changes; picking one ships it and shelves the others. "Answered" and
## "shelved" are derived from the save's shipped list, so a fork has no state of its own.

@export var id: StringName
@export var question := ""                        ## the AI's line, e.g. "Who joins the fight?"
@export var options: Array[StringName] = []       ## 2 or 3 change ids
@export var requires_forks: Array[StringName] = [] ## those forks answered first, whatever the answer
@export var due_after_run := 0                    ## > 0: asked first once runs >= this
@export var genre: StringName = &""               ## &"" = shared by every genre
@export var play_runs := 0                        ## the genre's runs in the save first (hidden threshold)
@export var bump: StringName = &"patch"           ## GameVersion.PATCH or GameVersion.MINOR
@export var tags: Array[StringName] = []          ## taste: which fork comes up
@export var weight := 1.0
@export var mockup := false                       ## options are shown as stills
## Asked only by a campaign session's debrief (PLAN v8 1.6); the v6 dev session never
## offers it.
@export var campaign := false
## M61: false: a save that finished its session without answering it is never asked it later
## (CampaignDB.late_forks skips it). X1's road is only asked at its beat.
@export var late := true
## M62a (PLAN v10 0.10.2 A3): options shown only when a flow chapter asks this fork again (FlowAsks
## .again): fork_look's FLAT card comes back with the row after a "no". They count in `options`.
@export var again_options: Array[StringName] = []
## M62a: the question when the fork is asked again in the same chapter ("" = `question`).
@export var again_question := ""
## M63a (PLAN v10 0.10.2 G2): the player puts the options in an order (2 to 4 of them, `order`
## changes): a flow chapter asks it again with the ones left until one is (FlowAsks), and every
## place ships, in order (CampaignDB.start_order reads it back).
@export var order := false
## M64.3 (PLAN v10.1 0.11.1 decisions 4-5): one option, the pass's CONFIRM (P2 to P4, `hud_pass`
## changes). The answer says only "this pass is done"; where the pieces went is presentation.
@export var confirm := false
## M64.3 (0.11.3 "Chat propositions"): the options are buttons in the chat (clicks or number keys),
## not a card row (Main's ChatAsk; the cabinet's HUD setup opens P3's and P4's itself).
@export var in_chat := false
## M64.9 (PLAN v10.5 0.15.4 item 2): several options may ship from one ask: the player toggles any 1
## to all of the cards, then CONFIRM (fork_enemy: every picked enemy joins the game). answer() stays
## the first one shipped (option order); answers() lists them all. A save with one pick reads as before.
@export var many := false
## M64.9 (0.15.4 item 3): the options are placed one ask at a time, across chapters (fork_tryout: the
## genre to explore first, then next, the last one left placed by itself). Each chapter that lists it
## asks it once, with the options not shipped yet; it is answered once every option but one is
## shipped (the last one ships with the second pick). answers_in_order() reads the places back.
@export var series := false
## M64.16 (owner: no "which one first" choice): the fork is never shown. Each time a chapter would ask
## it, FlowAsks answers it itself with the first of these ids still on offer (fork_tryout: ARCADE,
## SURVIVAL, AUTO). Empty: the player is asked, as before.
@export var auto_order: Array[StringName] = []
## M64.16 (owner: the enemies and the genre are picked by drag and drop): on the newcomer's road the
## options are loose pieces dragged into the game cartridge (CartridgePick), not a card row.
@export var cartridge := false


## The options as changes, in order (unknown ids skipped).
func changes() -> Array[Change]:
	var out: Array[Change] = []
	for o in options:
		var c := ChangeDB.get_change(o)
		if c != null:
			out.append(c)
	return out


## The shipped option, or null.
func answer() -> Change:
	for c in changes():
		if SaveGame.has_shipped(c.id):
			return c
	return null


func is_answered() -> bool:
	if series:   # M64.9: answered once at most one option is left unplaced
		return answers().size() >= maxi(1, changes().size() - 1)
	return answer() != null


## M64.9: every shipped option, in option order (one at most on a plain fork).
func answers() -> Array[Change]:
	var out: Array[Change] = []
	for c in changes():
		if SaveGame.has_shipped(c.id):
			out.append(c)
	return out


## M64.9 (series): the shipped options in the order they shipped (the save's shipped list).
func answers_in_order() -> Array[Change]:
	var out: Array[Change] = []
	for id in SaveGame.shipped():
		var c := ChangeDB.get_change(id)
		if c != null and c.id in options and not out.has(c):
			out.append(c)
	return out


## M64.9 (series): the options not shipped yet, in option order.
func unplaced() -> Array[Change]:
	var out: Array[Change] = []
	for c in placing_order():
		if not SaveGame.has_shipped(c.id):
			out.append(c)
	return out


## M64.16: the options in the order they are placed when nobody chooses: `auto_order` first, then the
## rest in option order.
func placing_order() -> Array[Change]:
	var out: Array[Change] = []
	for id in auto_order:
		var c := ChangeDB.get_change(id)
		if c != null and id in options and not out.has(c):
			out.append(c)
	for c in changes():
		if not out.has(c):
			out.append(c)
	return out


## The options not shipped of an answered fork (empty while unanswered).
func shelf() -> Array[Change]:
	var out: Array[Change] = []
	if not is_answered() or series:   # M64.9: the tryouts' places are an order, never a rework
		return out
	for c in changes():
		if not SaveGame.has_shipped(c.id):
			out.append(c)
	return out
