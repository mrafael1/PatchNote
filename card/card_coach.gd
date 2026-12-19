class_name CardCoach
extends RefCounted
## M146.1 (PLAN 0.21.4, owner 2026-12-16): SYSOP's first-time coach lines. Each line is said once a
## save, on SYSOP's console (Perch.say), when the thing first comes up in a run:
##   chip        a chip on the floor (the card has room): E takes it (a mark over the chip)
##   link_ready  two held modules could link (moving one bay would snap them)
##   link        the first link formed
##   swap        a full card and a new chip on the floor (a mark over the chip)
##   armory      the first armory
##   core        the first core on the floor (a mark over it)
##   combo       the first secret combo
##   death       the first death: the end card's SYSOP line, aimed at what the run did not do
##   hub         the hub after it: UPGRADES (said by the hub; never with M146's own unlock line)
## Rules: never mid-fight (a line waits for the room's clear: CardGame.can_rearrange), one line a
## room (a room entered or the armory opened; the rest queue, in the order they came up), never over
## another line (SYSOP's console idle); skipped and remembered when the player already did the thing
## (a chip taken, a link snapped, a swap, a core taken); SETTINGS > COMFORT > SYSOP TIPS off silences
## them. The corridor (M146 teaches with its own lines) and the training ground say none.
##
## Presentation only: no RNG, nothing the run plays reads; the coach only looks at the run's state.
## Off with the profile (CardProfile.on(): tests and tools, -- --inert-save, -- --autostart, the card
## hash): nothing said, nothing stored, no node made.
##
## The save (CardProfile, Settings.SPEC): one sparse bool settings key a line, "coach_<id>" (true:
## said or done). Absent reads as said (an existing save: its player knows the game); a brand-new
## save, and one whose first run is still to come, mirrors them false (CardProfile.load_profile) and
## writes them false with the first run's end (mark_first_run_done), so they stay due across a
## relaunch until said.

## Polish (owner 2026-12-16): "tab" is no line: the LINKS button's first-run badge, done when the
## chart first opens (BuffBar.nudge).
const IDS: Array[String] = ["chip", "link_ready", "link", "swap", "armory", "core", "combo", "death", "hub", "tab"]
const LINES := {
	"chip": "A CHIP ON THE FLOOR. WALK TO IT, {key:interact} TAKES IT.",
	"link_ready": "TWO OF YOUR CHIPS HAVE MATCHING TEETH. DRAG ONE NEXT TO THE OTHER: THEY LINK.",
	"link": "LINKED! MATCHING TEETH BOOST BOTH. {key:patch_history} LISTS EVERY LINK.",
	"swap": "CARD FULL. {key:interact} ON THE NEW CHIP, PICK A BAY: THE OLD CHIP DROPS HERE.",
	"armory": "THE ARMORY: {key:interact} BUYS FROM THE WALL. THE SERPENT UPGRADES CHIPS.",
	"core": "A CORE! WALK ONTO IT: IT LIFTS A PROTOTYPE CHIP TO 1.0, OR PAYS BITS.",
	"combo": "A SECRET COMBO: TWO CHIPS THAT KNOW EACH OTHER. MY CODEX KEEPS EVERY ONE YOU FIND.",
}
## Mobile: the lines that name a key or the mouse, for thumbs (line_of).
const TOUCH := {
	"chip": "A CHIP ON THE FLOOR. WALK TO IT, TAP THE RIGHT STICK TO TAKE IT.",
	"link_ready": "TWO OF YOUR CHIPS HAVE MATCHING TEETH. OPEN THE LEFT TAB, TAP TWO CHIPS TO SWAP THEM: SIDE BY SIDE, THEY LINK.",
	"link": "LINKED! MATCHING TEETH BOOST BOTH. PAUSE MENU, THEN LINKS: EVERY LINK.",
	"swap": "CARD FULL. TAP ON THE NEW CHIP, PICK A BAY: THE OLD CHIP DROPS HERE.",
	"armory": "THE ARMORY: TAP BUYS FROM THE WALL. THE SERPENT UPGRADES CHIPS.",
}
## The hub's line (CardHub says it; %d: the BYTES to spend).
const HUB_LINE := "UPGRADES: OPEN! BYTES FROM RUNS BUY PARTS THAT STAY. %d TO SPEND."
## The first death's two rows on the end card, by what the run did not do (first that applies).
const DEATH_ROWS := {
	"link": ["NEXT TIME: LINK TWO CHIPS.", "SAME-COLOUR TEETH SNAP."],
	"armory": ["THE ARMORY WAITS PAST THE", "BOSS. BITS BUY GUNS THERE."],
	"recompile": ["WHEN I GLOW GOLD, DROP A", "CHIP ON ME: I REROLL IT."],
	"dash": ["DASH THROUGH THE SHOTS:", "MID-DASH, NOTHING HITS."],
}
const MARKED: Array[String] = ["chip", "swap", "core"]   ## lines with a mark over their thing

var game: CardGame
var queue: Array[String] = []       ## lines waiting, in the order they came up
var said: Array[String] = []        ## lines said by this coach (tests, the run log's "coach")
var visit := 0                      ## rooms entered and armories opened
var armory_seen := false            ## this run opened an armory (the death line's pick)
var shown := ""                     ## the line on the console now (expanded; "" none)
var shown_id := ""
var guide: Node2D                   ## the mark over a chip or a core (made only when live)
var _said_visit := -1
## Polish (owner 2026-12-16: "hint text on the bottom, you don't really see them"): a coach line, and
## the run's other teaching lines (hint()), also show on the room as the tutorial's banner while
## SYSOP's console says them. SYSOP stays on its bezel (no face beside the plate).
var banner := ""                    ## the line the banner shows while the console says it ("" none)
var _banner_at := 0.0               ## RunState.real_time() it came up (its fade)


func _init(g: CardGame = null) -> void:
	game = g


## The coach can talk: the profile is on and SYSOP TIPS is on.
static func live() -> bool:
	return CardProfile.on() and bool(Settings.get_value("sysop_tips"))


## Line `id` as said: a phone's own wording when it has one, its keys as caps.
static func line_of(id: String) -> String:
	var tpl := String(LINES[id])
	if Mobile.is_mobile():
		tpl = String(TOUCH.get(id, tpl))
	return InputSetup.expand_caps(tpl)


static func key_of(id: String) -> String:
	return "coach_" + id


## Line `id` is still to be said on this save (and the coach can talk).
static func due(id: String) -> bool:
	return live() and not bool(Settings.get_value(key_of(id)))


## Line `id` came up: it waits for a calm moment (nothing when it is not due).
func want(id: String) -> void:
	if due(id) and not id in queue:
		queue.append(id)


## The player did the thing of line `id`: it is never said (remembered on the save).
func done(id: String) -> void:
	queue.erase(id)
	if CardProfile.on() and not bool(Settings.get_value(key_of(id))):
		CardProfile.store(key_of(id), true)


## A room was entered (CardGame.enter_room): one line a room.
func on_room() -> void:
	visit += 1


## The armory opened.
func on_armory() -> void:
	visit += 1
	armory_seen = true
	want("armory")


## A link snapped on the card (CardGame._on_snapped).
func on_link() -> void:
	done("link_ready")
	want("link")


## A secret combo formed (CardGame.call_out_secrets named one).
func on_combo() -> void:
	want("combo")


## Every frame (CardGame._process): what came up, what the player did, and a waiting line said when
## the moment is calm.
func tick() -> void:
	if guide != null:
		guide.queue_redraw()   # Polish: the banner goes with its line, even past the early outs below
	if game == null or game.stage == null or game.card == null or game.tutorial != null or game.training != null or game.ended != &"":
		return
	if not CardProfile.on():
		return
	_watch()
	_mark_tick()
	if queue.is_empty() or not live() or not calm() or visit == _said_visit:
		return
	for id in queue:
		if relevant(id):
			say(id)
			return


## Nothing fights, nothing is open, SYSOP's console is idle.
func calm() -> bool:
	if not game.can_rearrange() or game.perch == null:
		return false
	if game.perch.spoken() != "" or game.perch.waiting:
		return false
	return not is_instance_valid(game.title) and not is_instance_valid(game.hub) and not is_instance_valid(game.menu)


## The polled triggers and the things done.
func _watch() -> void:
	var floor_chip := chip_here()
	if not floor_chip.is_empty():
		want("swap" if game.card.full() else "chip")
	if game.snaps > 0:
		done("link_ready")
	elif game.card.count() >= 2 and could_link(game.card.ids()):
		want("link_ready")
	if game.cores_taken > 0:
		done("core")
	elif core_here():
		want("core")


## Line `id` still fits what is on screen now (a latched event always does).
func relevant(id: String) -> bool:
	match id:
		"chip":
			return not chip_here().is_empty() and not game.card.full()
		"swap":
			return not chip_here().is_empty() and game.card.full()
		"link_ready":
			return game.snaps == 0 and could_link(game.card.ids())
		"core":
			return core_here()
		"armory":
			return game.terminal.is_open
	return true


## Says line `id` now and remembers it on the save.
func say(id: String) -> void:
	queue.erase(id)
	shown = line_of(id)
	shown_id = id
	said.append(id)
	_said_visit = visit
	CardProfile.store(key_of(id), true)
	game.perch.say(shown, KitArt.BLOB_HAPPY)
	hint(shown)


## Polish (owner 2026-12-16): line `line`, just said on SYSOP's console (expanded), also shows on the
## room while the console says it. Nothing when the coach cannot talk (SYSOP TIPS off, no profile).
func hint(line: String) -> void:
	if not live():
		return
	banner = line
	_banner_at = RunState.real_time()
	_mark_tick()


## The banner's line now ("" none): only while the console still says it, and never in a fight.
func banner_now() -> String:
	if banner == "" or game == null or game.perch == null or game.perch.spoken() != banner or game.ended != &"":
		return ""
	return banner


## The nearest chip on this room's floor the card does not hold ({} none).
func chip_here() -> Dictionary:
	var best := {}
	var bd := INF
	var p := game.player.global_position if is_instance_valid(game.player) else StageRoom.middle()
	for d: Dictionary in game.drops_in(game.here()):
		if game.card.has(String(d["id"])):
			continue
		var dist := p.distance_to(Vector2(d["spot"]))
		if dist < bd:
			bd = dist
			best = d
	return best


func core_here() -> bool:
	return not game.core.is_empty() and int(game.core["room"]) == game.here()


## Moving one module to another bay would snap a link that is not there now.
static func could_link(ids: Array) -> bool:
	for from in ids.size():
		if String(ids[from]) == "":
			continue
		for to in ids.size():
			if to != from and not (CardCombos.preview(ids, from, to)["link"] as Array).is_empty():
				return true
	return false


# --- the first death: the end card's line -----------------------------------------------------------

## The run ended (CardGame._finish, before the run log): on the save's first death, SYSOP's two rows
## for the end card ([] none). Remembered on the save.
func on_finish(how: StringName) -> Array:
	if game == null or how != &"crashed" or game.tutorial != null or game.training != null or not due("death"):
		return []
	var rows: Array = DEATH_ROWS[death_pick()]
	said.append("death")
	CardProfile.store(key_of("death"), true)
	return rows.duplicate()


## What the run did not do, first first: a link, the armory, a recompile, else the dash.
func death_pick() -> String:
	if game.snaps == 0:
		return "link"
	if not armory_seen:
		return "armory"
	if game.recompiles == 0:
		return "recompile"
	return "dash"


# --- the hub ----------------------------------------------------------------------------------------

## The hub opens (CardGame.open_hub): the first one after the save's first run with UPGRADES never
## opened says what BYTES buy. When M146's unlock plays on it, its own line says that: the coach's
## is only remembered (no double). Returns the line for the hub ("" none).
static func hub_line(bytes: int, unlock_playing: bool) -> String:
	if not due("hub") or CardProfile.hub_locked() or CardProfile.workshop_seen:
		return ""
	CardProfile.store(key_of("hub"), true)
	return "" if unlock_playing else HUB_LINE % bytes


# --- the mark (the tutorial's arrow) ----------------------------------------------------------------

## Where the mark points now (art px from the room's top-left; INF: none): over the chip or the core
## its line is about, while that line is on the console.
func mark_at() -> Vector2:
	if shown_id == "" or game.perch == null or game.perch.spoken() != shown or not shown_id in MARKED:
		return Vector2.INF
	if shown_id == "core":
		return (Vector2(game.core["spot"]) / CardGame.WORLD_PX).round() + Vector2(0, -24) if core_here() else Vector2.INF
	var d := chip_here()
	return Vector2.INF if d.is_empty() else (Vector2(d["spot"]) / CardGame.WORLD_PX).round() + Vector2(0, -38)


func _mark_tick() -> void:
	if guide == null and live():
		guide = Node2D.new()
		guide.name = "CoachGuide"
		guide.z_index = 46
		guide.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		guide.position = Vector2(game.room_at)
		guide.draw.connect(_draw_mark)
		game._ui.add_child(guide)
	if guide != null:
		guide.queue_redraw()


## The tutorial's gold arrow (CardTutorial._arrow), bobbing; still under reduce_flashing.
func _draw_mark() -> void:
	_draw_banner()
	var at := mark_at()
	if at == Vector2.INF:
		return
	var calm_fx := SaveGame.reduce_flashing()
	var dip := 0.0 if calm_fx else roundf(sin(RunState.real_time() * TAU * 1.6) * 2.0)
	var tex := KitArt.tex_of("sysop_arrow|1", func() -> KitBuf: return KitSysop.arrow(true))
	var size := tex.get_size() * 2.0
	guide.draw_texture_rect(tex, Rect2((at - Vector2(size.x / 2.0, size.y) + Vector2(0, dip)).round(), size), false)


## Polish (owner 2026-12-16): the tutorial's banner (CardTutorial.banner_art) centred under the
## room's north wall, low while a combo's plate holds the top; fades in over BANNER_FADE (at once
## under reduce_flashing).
func _draw_banner() -> void:
	var line := banner_now()
	if line == "":
		return
	var tex := KitArt.tex_of("tut_banner|" + line, func() -> KitBuf: return CardTutorial.banner_art(line))
	var size := tex.get_size() * CardTutorial.BANNER_SCALE
	var art := Vector2(StageRoom.art_size())
	var y := float(CardTutorial.BANNER_TOP)
	if game.combo_banner != null and game.combo_banner.visible:
		y = art.y - CardTutorial.BANNER_LOW - size.y
	var a := 1.0 if SaveGame.reduce_flashing() else clampf((RunState.real_time() - _banner_at) / CardTutorial.BANNER_FADE, 0.0, 1.0)
	var x := roundf((art.x - size.x) / 2.0 / CardTutorial.BANNER_SCALE) * CardTutorial.BANNER_SCALE
	guide.draw_texture_rect(tex, Rect2(Vector2(x, y), size), false, Color(1, 1, 1, a))
