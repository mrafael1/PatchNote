class_name CardHub
extends Node2D
## M123 (mockup v34b, owner 2026-12-11: "there will be a hub before entering a run now"): SYSOP's
## desktop, what PLAY's zoom into the title's screen lands on. Full frame, over the paused run.
## - Folders are places: TUTORIAL, UPGRADES, DEBUG ROOM down the left; the infected drives in the
##   middle, each its own window with rot leaking out (M120.1, owner 2026-12-13: RUN 1-4, the quick
##   run that ends at ROOT, with 4 sector pips; RUN 1-7, the whole run, with 7); bugs circle them.
## - SETTINGS and SHUT DOWN are tray buttons in the taskbar; SYSOP sits on the taskbar's edge and
##   types what the chosen folder is on the console field beside it.
## - The robot (the player's unit) walks to the chosen folder; Enter or a click sends it in.
##   A RUN drive and TUTORIAL deploy it: bars close over the desktop, "DEPLOYING UNIT...", then `chosen`
##   carries the folder and the host starts the run (M146: a save's first run opens with the
##   tutorial corridor), the tutorial. DEBUG ROOM deploys it too (M120.2): a real room of the run, the training ground
##   (CardTraining). M126: UPGRADES opens the workshop (CardWorkshop) the way CODEX opens its board.
## - M118: PATCH NOTES (M126, owner 2026-12-13: renamed CODEX), the folder under the drives: the robot walks in, the folder stays open and
##   `chosen` carries it (the host opens the PatchBoard); board_closed() lets the robot back out. Its
##   tag counts the combos found, "NEW" in gold while the board has some to show. SETTINGS opens the board; SHUT DOWN goes back out to
##   the title (`chosen` "quit").
## Arrows (or W A S D) move between folders by direction; Enter / Space / E take; the mouse hovers
## and clicks. reduce_flashing: the rot and the first sector pip stop blinking.
## Laid out for 534 x 300 (KitHub), centred in a bigger frame; the bars run to the edges.
## Presentation and menus only: no RNG (KitArt.hash3), nothing of the run is touched.
## M139 (mockup v47c): on a fresh save the intro plays here first (CardIntro: SYSOP infects its own
## desktop, the robot wakes as the antivirus; Esc, Enter, Space or a click skips), then `intro_over`
## (the host remembers it). Four small files sit out of the folders' way (FILES): WEBSPIDER,
## NOTES.TXT, TRASH and FREE_BITS.EXE; the mouse finds them (the arrows only walk the folders), a
## click makes SYSOP say a line, a double-click on FREE_BITS.EXE plays the intro again.
## M151 (mockup v53 section 3): `auto_codex` (the host sets it when HUB was picked on the report of a
## run that found new combos): once the hub is quiet (no purge, unlock or coach line still going) the
## cursor goes to CODEX on its own (AUTO_PICK s), the robot walks there and goes in (`chosen` CODEX;
## the host opens the board with its reveal). Keys and clicks wait meanwhile.

signal chosen(id: String)
signal intro_over                         ## M139: the intro ended or was skipped

const RUN := "run"
const RUN_QUICK := "run_quick"   ## M120.1: stages 1-4 (Tuning.card_quick_stages)
const TUTORIAL := "tutorial"
const UPGRADES := "upgrades"
const PATCH_NOTES := "patch_notes"        ## M118: the Patch Notes board
const DEBUG := "debug"
const SETTINGS := "settings"
const QUIT := "quit"
## Folders and tray buttons in the 534 x 300 layout (tray ones are anchored to the taskbar's right).
const ICONS := [
	{"id": TUTORIAL, "x": 34, "y": 42, "ramp": "gold"},
	{"id": UPGRADES, "x": 34, "y": 112, "ramp": "violet"},
	{"id": DEBUG, "x": 34, "y": 182, "ramp": "cyan"},
	{"id": RUN_QUICK, "x": 191, "y": 88, "ramp": "orange"},
	{"id": RUN, "x": 367, "y": 88, "ramp": "red"},
	{"id": PATCH_NOTES, "x": 279, "y": 198, "ramp": "floor"},
	{"id": SETTINGS, "x": 448, "y": 280, "tray": true},
	{"id": QUIT, "x": 469, "y": 280, "tray": true},
]
const LABELS := {TUTORIAL: "TUTORIAL", RUN_QUICK: "RUN 1-4", RUN: "RUN 1-7", UPGRADES: "UPGRADES", PATCH_NOTES: "CODEX", DEBUG: "DEBUG ROOM", SETTINGS: "SETTINGS", QUIT: "SHUT DOWN"}
const TALK_TIME := 1.2                    ## SYSOP's mouth moves this long after a line
const TYPE_PX := 600.0                    ## the console line types this many px a second
const WALK := 200.0                       ## the robot's walk, px a second (240 going in)
const DEPLOY_TIME := 1.6                  ## the bars close, then `chosen`
const HOME := 4                           ## RUN (1-7), chosen at the start
## Polish (owner 2026-12-15): the tutorial done, its virus is gone and TUTORIAL wears a CLEAN badge.
## The first hub this process shows done after one that showed it due plays the purge: the robot
## zaps the virus (PURGE_TIME s: the beam, the virus blinks, a poof at PURGE_POP, mint sparks, the
## badge pops). Remembered in the process only (no save key): a later boot just shows it clean.
## reduce_flashing: no purge, the end state at once.
const PURGE_TIME := 1.0
const PURGE_POP := 0.55
## M139: the new files, 20 x 20 icons in the 534 x 300 layout (grey labels), and what SYSOP says.
const FILES := [
	{"id": "web", "x": 494, "y": 40, "label": "WEBSPIDER"},
	{"id": "notes", "x": 494, "y": 112, "label": "NOTES.TXT"},
	{"id": "trash", "x": 494, "y": 196, "label": "TRASH"},
	{"id": "exe", "x": 146, "y": 198, "label": "FREE_BITS.EXE"},
]
const FILE_LINES := {"web": "WEBSPIDER: OFFLINE. FOR EVERYONE'S SAFETY.", "notes": "NOTES.TXT: SYSOP'S TO-DO.",
	"trash": "TRASH: 1 ITEM.", "exe": "FREE_BITS.EXE: EMPTY NOW. OPEN IT TO REPLAY THE INTRO."}
const DOUBLE_MS := 400                    ## two clicks this close are a double-click
## Polish (owner 2026-12-15: "notes & trash should open instead of mascot talking"): NOTES.TXT and
## TRASH open a window (KitIntro.file_window) left of their icon; Esc, Enter, Space, E or a click
## closes it. It opens in OPEN_TIME s (stepped outlines from the icon; at once under reduce_flashing).
const OPEN_TIME := 0.15
static var _saw_due := false              ## a hub showed the tutorial due in this process
static var _purge_done := false           ## the purge played (or was skipped) in this process
## M146 (PLAN 0.21.3): the first hub this process shows unlocked after one that showed `run_due`
## plays the unlock: UPGRADES, CODEX and RUN 1-7 each get their effect (UNLOCK_STAGGER apart, after
## the purge if one plays), the robot walks to UPGRADES and SYSOP says what BYTES are. Process only
## (no save key), as the purge; reduce_flashing: the end state at once, the line still said.
static var _saw_run_due := false
static var _unlock_done := false
const UNLOCKS: Array[String] = [UPGRADES, PATCH_NOTES, RUN]
const UNLOCK_STAGGER := 0.35
const UNLOCK_EACH := 0.6                  ## s one folder's effect lasts
const UNLOCK_TIME := 1.3                  ## the last one's end (2 x UNLOCK_STAGGER + UNLOCK_EACH)
const AUTO_PICK := 0.4                    ## M151: s of a quiet hub before the cursor goes to CODEX
const AUTO_GO := 0.5                      ## ...and at least this long on it before the robot goes in
const AUTO_COACH := 1.6                   ## ...longer after a coach line (it is read first)

var frame := Vector2i(KitHub.FW, KitHub.FH)
var tutorial_due := false
var version := ""
var calm := false
var sel := HOME
var mode := "desk"                        ## desk | enter | deploy | board (M118: the robot is in PATCH NOTES)
var combos := Vector3i.ZERO               ## M118: combos found, in all, NEW (CODEX's tag)
var bytes := 0                            ## M126: BYTES to spend (UPGRADES' tag and line)
## M146: UPGRADES was never opened: its NEW tag (once the first run is over). It locks nothing now.
var workshop_due := false
## M146 (PLAN 0.21.3): the save's first run has not ended (CardProfile.hub_locked): UPGRADES, CODEX,
## RUN 1-7 and DEBUG ROOM are locked, the robot starts on RUN 1-4; TUTORIAL stays open, not highlighted.
var run_due := false
var unlocking := false                    ## M146: this hub plays the unlock
## M146.1 (PLAN 0.21.4): SYSOP's coach line for UPGRADES (CardCoach.hub_line; "" none): said once the
## hub is live, the robot on UPGRADES. Never set when M146's unlock plays (its line says it).
var coach_line := ""
var unlock_t := -1.0                      ## ...its clock, s (negative: waiting for the purge; UNLOCK_TIME: over)
var mode_t := 0.0
var t := 0.0
var target := -1                          ## the folder going in
var line := ""                            ## the console line
var talk := 0.0
var bot := {"x": 425.0, "y": 124.0, "flip": false, "moving": false, "hidden": false}
var bugs: Array[Dictionary] = []
var rot: Array[Vector3i] = []             ## corruption specks round a drive: x, y from its window's centre, kind
var _sent := false
var _foot := -1                           ## M140: the walk frame that last ticked a step
var _type_tick := -1                      ## M140: the console line's last typing tick (every 3 letters)
## M123: on the title's screen (PLAY's push in, SHUT DOWN's pull out): the camera's node to follow,
## input swallowed; `live` once it fills the frame.
var follow: TitleDesk = null
var live := true
var leaving := false
var glass := Rect2()                      ## the title's glass in hub px while on it
var hint := true                          ## M117.5: the keys hint over the taskbar (not on the title's desktop)
var purge_t := -1.0                       ## Polish (owner 2026-12-15): the purge's clock (-1: none)
var purge_from := 0.0                     ## `t` when it started (the virus stops on its orbit there)
var intro_due := false                    ## M139: the host sets it on a fresh save (before _ready)
var intro: CardIntro = null               ## M139: the intro while it plays (on the glass: waiting at 0)
var fsel := ""                            ## M139: the file under the mouse ("" none)
var win := ""                             ## Polish: the file window open ("" none)
var win_t := 0.0                          ## how long it has been open
var _click_ms := -10000                   ## M139: the last click on FREE_BITS.EXE (a double-click replays)
var auto_codex := false                   ## M151: the cursor goes to CODEX on its own and the robot goes in
var auto_t := 0.0                         ## ...the quiet hub's clock
var _coached := false                     ## M146.1's coach line was said on this hub


func _init() -> void:
	for i in ICONS.size():
		var n := 0
		match String(ICONS[i].id):
			RUN:
				n = 5
			RUN_QUICK:
				n = 3
			TUTORIAL:
				n = 1
		for j in n:
			var h := KitArt.hash3(i, j, 61)
			bugs.append({"icon": i, "name": ["beetle", "worm", "beetle", "spy", "worm"][j % 5], "ph": (h % 628) / 100.0,
					"r": 26.0 + j * 7.0, "sp": (0.25 + (h / 1000 % 25) / 100.0) * (-1.0 if j % 2 == 1 else 1.0)})
	for i in 70:
		var h := KitArt.hash3(i, 5, 67)
		var a := (h % 628) / 100.0
		var d := 20.0 + (h / 1000 % 56)
		rot.append(Vector3i(roundi((cos(a) * d * 1.3) / 4.0) * 4, roundi((sin(a) * d * 0.85) / 4.0) * 4, i % 3))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	if tutorial_due:
		_saw_due = true   # Polish (owner 2026-12-15): the next hub that shows it done purges the virus
	if run_due:
		_saw_run_due = true   # M146: the next hub that shows it unlocked plays the unlock
	if intro_due:
		play_intro()   # M139: it runs once the hub is live (on the glass it waits at its first frame)
	if live:
		_start_purge()
		say(_line_of(String(ICONS[sel].id)))
		_start_unlock()
		_coach()
	else:
		if is_instance_valid(follow) and follow.desktop != null:
			mirror(follow.desktop)   # M117.5: the title's desktop, picked up where it is
		_follow()


## M117.5: `o`'s picture (the title's desktop and the hub on its glass are one desktop): the clock
## the bugs circle on, the chosen icon, the robot.
func mirror(o: CardHub) -> void:
	t = o.t
	sel = o.sel
	bot = o.bot.duplicate()
	bot.hidden = false
	queue_redraw()


## The push is in: the hub is the screen.
func land() -> void:
	follow = null
	live = true
	transform = Transform2D.IDENTITY
	modulate.a = 1.0
	if run_due and intro == null:
		sel = first_sel()   # M146: the title's desktop stood on HOME; the robot walks to RUN 1-4
	_start_purge()   # Polish (owner 2026-12-15): on the glass it waits for the landing
	say(_line_of(String(ICONS[sel].id)))
	_start_unlock()
	_coach()


## M139: the intro from its first frame (a fresh save, or a double-click on FREE_BITS.EXE).
func play_intro() -> void:
	intro = CardIntro.new(self)
	fsel = ""
	win = ""
	target = -1
	mode = "desk"
	queue_redraw()


## M139: the intro is playing (live: it runs and takes every input).
func intro_on() -> bool:
	return intro != null and live


## M139: the intro's end (or a skip): today's fresh-save hub, the robot at its folder.
func finish_intro() -> void:
	if intro == null:
		return
	intro = null
	t = CardIntro.END_S   # the bugs go on round their orbits from where the intro left them
	sel = first_sel()
	var at := stand(sel)
	bot.x = at.x
	bot.y = at.y
	bot.flip = false
	bot.moving = false
	bot.hidden = false
	say(_line_of(String(ICONS[sel].id)))
	queue_redraw()
	intro_over.emit()


## M139: the title's own desktop drops its waiting intro once the intro was seen.
func drop_intro() -> void:
	intro = null
	intro_due = false
	queue_redraw()


## Polish (owner 2026-12-15): the tutorial is done and a hub showed it due earlier in this process:
## the robot purges the virus (once; under reduce_flashing straight to the end state).
func _start_purge() -> void:
	if tutorial_due or not _saw_due or _purge_done or purge_t >= 0.0:
		return
	_purge_done = true
	purge_from = t
	purge_t = PURGE_TIME if calm else 0.0
	if not calm:
		Sound.ui(&"hub_purge")   # M140


## M146: the first run is over and a hub showed it due earlier in this process: UPGRADES, CODEX
## and RUN 1-7 unlock (once), the robot goes to UPGRADES and SYSOP says what BYTES are for.
func _start_unlock() -> void:
	if run_due or not _saw_run_due or _unlock_done or unlocking:
		return
	_unlock_done = true
	unlocking = true
	unlock_t = UNLOCK_TIME if calm else -_unlock_wait()
	sel = _icon_of(UPGRADES)
	say(_line_of(UPGRADES))


## M146.1: true when a hub opened now with `run_due` (false: unlocked) plays M146's unlock.
static func unlock_coming(p_run_due: bool) -> bool:
	return not p_run_due and _saw_run_due and not _unlock_done


## M146.1: the coach's UPGRADES line, once (not during the intro, nor with the unlock).
func _coach() -> void:
	if coach_line == "" or unlocking or intro != null:
		return
	sel = _icon_of(UPGRADES)
	say(coach_line)
	coach_line = ""
	_coached = true   # M151: an auto CODEX waits for it to be read


## s the unlock waits for a purge playing now (it goes after it).
func _unlock_wait() -> float:
	return PURGE_TIME - purge_t if purge_t >= 0.0 and purge_t < PURGE_TIME else 0.0


## M146: folder `id`'s unlock effect: < 0 still to come (drawn locked), 0..1 playing, 1 done (or
## none playing on this hub).
func unlock_of(id: String) -> float:
	var k := UNLOCKS.find(id)
	if k < 0 or not unlocking:
		return 1.0
	return clampf((unlock_t - k * UNLOCK_STAGGER) / UNLOCK_EACH, -1.0, 1.0)


## M146: true while folder `id` waits for its unlock effect (still drawn locked).
func _unlock_pending(id: String) -> bool:
	return unlocking and UNLOCKS.has(id) and unlock_of(id) < 0.0


## M146: tests reset the process-only one-shots (the purge's and the unlock's).
static func reset_statics() -> void:
	_saw_due = false
	_purge_done = false
	_saw_run_due = false
	_unlock_done = false


## Polish (owner 2026-12-15): the TUTORIAL virus orbits: while the tutorial is due, on the glass
## while a purge waits for the landing, and in the purge until the poof.
func _virus_on() -> bool:
	if tutorial_due:
		return true
	if purge_t >= 0.0:
		return purge_t < PURGE_POP
	return not live and _saw_due and not _purge_done


## Bug `b`'s centre at time `tt` (its orbit round its icon).
func _bug_at(b: Dictionary, tt: float) -> Vector2:
	var r := icon_rect(int(b.icon))
	var a := float(b.ph) + tt * float(b.sp)
	var ry := float(b.r) * 0.6
	if String(ICONS[int(b.icon)].id) == TUTORIAL:
		# Polish (owner 2026-12-15): the TUTORIAL virus sat on the folder's corner over its label's "L":
		# its orbit flattens so the sprite's foot stays above the label (r.end.y + 2).
		ry = minf(ry, r.end.y - r.get_center().y - _sprite_size(String(b.name)).y / 2.0)
	return r.get_center() + Vector2(cos(a) * float(b.r) * 1.3, sin(a) * ry)


## SHUT DOWN: back onto the title's glass, riding the camera out; gone once the menu is back.
func lift(scene: TitleDesk) -> void:
	follow = scene
	live = false
	leaving = true
	if scene.desktop != null:
		scene.desktop.mirror(self)   # M117.5: the title's desktop goes on from here
	_follow()


## M117.5: a `frame` hub on the title's screen, in the title scene's px: the part of the screen the
## camera ends on (CAM_W scene px across, centred).
static func on_glass(frame: Vector2i) -> Transform2D:
	var f := Vector2(frame)
	var s := TitleDesk.CAM_W / f.x
	var screen := Rect2(Vector2(KitDesk.screen_at(frame)), Vector2(KitDesk.SW, KitDesk.SH))
	return Transform2D(0.0, Vector2(s, s), 0.0, screen.get_center() - f * s / 2.0)


## M117.5: the title's glass in a `frame` hub's px.
static func glass_of(frame: Vector2i) -> Rect2:
	var xf := on_glass(frame)
	var s := xf.get_scale().x
	return Rect2((Vector2(KitDesk.screen_at(frame)) - xf.origin) / s, Vector2(KitDesk.SW, KitDesk.SH) / s)


## On the glass: the hub's frame is the part of the screen the camera ends on, so the push lands on
## it exactly; the menu fades out as the hub fades in (M117.5: over the title's own desktop, the
## same picture: only the menu goes).
func _follow() -> void:
	if not is_instance_valid(follow):
		if leaving:
			queue_free()
		return
	var host := follow.get_parent() as Node2D
	transform = host.transform * follow.transform * on_glass(frame)
	glass = glass_of(frame)
	var fd := follow.fade()
	modulate.a = 1.0 - TitleDesk.step4(1.0 - fd * 2.2)
	if leaving and fd <= 0.0:
		queue_free()


# --- layout ------------------------------------------------------------------------------------

## The 534 x 300 layout's offset in the frame (centred).
func offset() -> Vector2:
	return ((Vector2(frame) - Vector2(KitHub.FW, KitHub.FH)) / 2.0).floor()


## Polish (owner 2026-12-16): the folder the player should take next, -1 none: RUN 1-4 while the
## first run locks the rest, then UPGRADES until it is first opened (after its unlock plays).
func guide_icon() -> int:
	if intro != null or not live or mode != "desk" or auto_codex:
		return -1
	if run_due:
		return _icon_of(RUN_QUICK)
	if workshop_due and not (unlocking and unlock_t < UNLOCK_TIME):
		return _icon_of(UPGRADES)
	return -1


## Icon `i`'s box in the frame (a folder 44 x 34, a tray button 18 x 18).
func icon_rect(i: int) -> Rect2:
	var ic: Dictionary = ICONS[i]
	if ic.get("tray", false):
		return Rect2(Vector2(int(ic.x) + frame.x - KitHub.FW, frame.y - KitHub.FH + int(ic.y)), Vector2(KitHub.TOOL))
	return Rect2(offset() + Vector2(int(ic.x), int(ic.y)), Vector2(KitHub.FOLDER))


## Where the robot waits beside icon `i`.
func stand(i: int) -> Vector2:
	var r := icon_rect(i)
	if ICONS[i].get("tray", false):
		return Vector2(r.position.x + 9, frame.y - 24)
	return r.end + Vector2(14, 2)


## M139: file `j`'s icon box in the frame (20 x 20).
func file_rect(j: int) -> Rect2:
	return Rect2(offset() + Vector2(int(FILES[j].x), int(FILES[j].y)), Vector2(KitIntro.FILE, KitIntro.FILE))


## M139: the file under `at` (frame px), "" none: a little round its box and its label.
func file_at(at: Vector2) -> String:
	for j in FILES.size():
		var r := file_rect(j)
		if Rect2(r.position - Vector2(4, 2), r.size + Vector2(8, 14)).has_point(at):
			return String(FILES[j].id)
	return ""


## M139: a click takes something under `at` (the game pointer's gold arrow).
func take_at(at: Vector2) -> bool:
	if intro_on() or mode != "desk" or win != "":
		return false
	return icon_at(at) >= 0 or file_at(at) != ""


## M139: a click on file `id`: NOTES.TXT and TRASH open their window (Polish), WEBSPIDER says its
## line, a double-click on FREE_BITS.EXE plays the intro again.
func open_file(id: String) -> void:
	match id:
		"notes", "trash":
			win = id
			win_t = OPEN_TIME if calm else 0.0
			Sound.ui(&"ui_open")   # M140
			queue_redraw()
		"exe":
			var now := Time.get_ticks_msec()
			# Mobile Port Phase 2: one tap on a phone (a double-tap is a mouse's habit).
			if Mobile.is_mobile() or now - _click_ms < DOUBLE_MS:
				_click_ms = -10000
				play_intro()
				return
			_click_ms = now
			say(FILE_LINES.exe)
		_:
			say(String(FILE_LINES.get(id, "")))


## M139: file `id` is hovered.
func hover_file(id: String) -> void:
	if id == "" or id == fsel:
		return
	fsel = id
	Sound.ui(&"hub_hover")   # M140
	say(String(FILE_LINES.get(id, "")))
	queue_redraw()


## Polish: file window `id`'s box in the frame: left of its icon, its top by the icon's (kept
## between the menu bar and the taskbar).
func win_rect(id: String) -> Rect2:
	var size := Vector2(KitIntro.NOTES_WIN if id == "notes" else KitIntro.TRASH_WIN)
	for j in FILES.size():
		if String(FILES[j].id) == id:
			var r := file_rect(j)
			var at := Vector2(r.position.x - 10.0 - size.x, r.position.y - 4.0)
			at.y = clampf(at.y, 18.0, frame.y - 30.0 - size.y)
			return Rect2(at, size)
	return Rect2()


func close_win() -> void:
	if win != "":
		Sound.ui(&"ui_close")   # M140
	win = ""
	queue_redraw()


## The icon under `at` (frame px), -1 none. Folders answer a little round their box and label.
func icon_at(at: Vector2) -> int:
	for i in ICONS.size():
		var r := icon_rect(i)
		if not ICONS[i].get("tray", false):
			r = Rect2(r.position - Vector2(6, 6), r.size + Vector2(12, 20))
		if r.has_point(at):
			return i
	return -1


# --- SYSOP's lines -----------------------------------------------------------------------------

func _line_of(id: String) -> String:
	if locked(id):   # M139.1
		return "%s: LOCKED. %s" % [LABELS[id], _first_due()]
	match id:
		TUTORIAL:
			return "TUTORIAL: THE BASICS, SAFE. PLAY IT ANY TIME." if tutorial_due else "TUTORIAL: CLEAN. PLAY IT AGAIN ANY TIME."   # Polish (owner 2026-12-15): its virus is gone
		RUN, RUN_QUICK:
			if id == RUN_QUICK and run_due:
				return "RUN 1-4: START HERE. 4 SECTORS, ROOT LAST."   # M146: the first run
			return "RUN 1-7: ALL 7 SECTORS INFECTED. SEND THE UNIT IN." if id == RUN else "RUN 1-4: QUICK. 4 SECTORS, ROOT LAST."
		UPGRADES:
			if workshop_due:
				return "UPGRADES: OPEN! BYTES FROM RUNS BUY PARTS THAT STAY. %d TO SPEND." % bytes   # M146: SYSOP says what BYTES are
			return "UPGRADES: THE WORKSHOP. %d BYTES TO SPEND." % bytes
		PATCH_NOTES:
			if combos.z > 0:
				return "CODEX: %d NEW COMBO%s ON THE BOARD." % [combos.z, "" if combos.z == 1 else "S"]
			return "CODEX: THE SECRET COMBOS. %d OF %d FOUND." % [combos.x, combos.y]
		DEBUG:
			return "DEBUG ROOM: A TRAINING GROUND. REAL BUGS THAT STAND STILL."
		SETTINGS:
			return "SETTINGS: SOUND, DISPLAY, COMFORT."
		QUIT:
			return "SHUT DOWN: BACK TO THE DESK."
	return ""


## M146 (PLAN 0.21.3, over M139.1's order): until the save's first run ends (run_due) UPGRADES,
## CODEX, RUN 1-7 and DEBUG ROOM are locked; RUN 1-4 and TUTORIAL are open (the tray's SETTINGS and
## SHUT DOWN never are).
func locked(id: String) -> bool:
	if id in [SETTINGS, QUIT]:
		return false
	return run_due and id in [UPGRADES, PATCH_NOTES, RUN, DEBUG]


func _first_due() -> String:
	return "FINISH A RUN FIRST: RUN 1-4."


## M126.2: where the cursor starts: M146: RUN 1-4 while the first run is due, else HOME.
func first_sel() -> int:
	return _icon_of(RUN_QUICK) if run_due else HOME


func say(s: String) -> void:
	line = s
	talk = TALK_TIME
	_type_tick = -1


# --- choosing ----------------------------------------------------------------------------------

func set_sel(i: int) -> void:
	if i < 0 or (i == sel and fsel == ""):
		return
	fsel = ""   # M139: back on a folder
	sel = i
	if live:
		Sound.ui(&"hub_hover")   # M140 (mockup v48, set B): a drive head tick
	say(_line_of(String(ICONS[i].id)))
	queue_redraw()


## Arrow `dir`: the nearest icon that way (along it, sideways counting double).
func move_dir(dir: Vector2) -> void:
	var a := icon_rect(sel).get_center()
	var best := -1
	var bs := INF
	for i in ICONS.size():
		var d := icon_rect(i).get_center() - a
		var along := d.dot(dir)
		if i == sel or along <= 4.0:
			continue
		var sc := along + absf(d.dot(Vector2(dir.y, dir.x))) * 2.0
		if sc < bs:
			bs = sc
			best = i
	set_sel(best)


## Takes the chosen icon.
func confirm() -> void:
	fsel = ""   # M139: Enter takes the folder, never a file
	var id := String(ICONS[sel].id)
	match id:
		SETTINGS, QUIT:
			if id == QUIT:
				Sound.ui(&"hub_shutdown")   # M140 (SETTINGS: the board's own ui_open)
			chosen.emit(id)
		_ when locked(id):   # M139.1: the first steps go in order
			Sound.ui(&"hub_locked")   # M140
			say(_first_due())
		_ when _unlock_pending(id):   # M146 review: still drawn LOCKED, its unlock still to come
			Sound.ui(&"hub_locked")   # no line: SYSOP's unlock line stands
		_:
			Sound.ui(&"hub_open")   # M140
			target = sel
			_set_mode("enter")


## M118: the board closed: the robot steps back out of CODEX (M126: or UPGRADES). `c`: the combos
## now (found, all, NEW); `b`: the BYTES now.
func board_closed(c := combos, b := bytes) -> void:
	combos = c
	bytes = b
	bot.hidden = false
	target = -1
	_set_mode("desk")
	say(_line_of(String(ICONS[sel].id)))


func _set_mode(m: String) -> void:
	mode = m
	mode_t = 0.0
	queue_redraw()


# --- the tick ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not live:
		_follow()
	step(delta)


func step(dt: float) -> void:
	t += dt
	mode_t += dt
	talk = maxf(0.0, talk - dt)
	if purge_t >= 0.0:
		purge_t = minf(PURGE_TIME, purge_t + dt)   # Polish (owner 2026-12-15): the purge's clock
	if unlocking and unlock_t < UNLOCK_TIME:
		var was := unlock_t
		unlock_t = minf(UNLOCK_TIME, unlock_t + dt)
		for k in UNLOCKS.size():
			var at := k * UNLOCK_STAGGER
			if was <= at and unlock_t > at:
				Sound.ui(&"hub_open")   # M146: M140's folder sound, one a folder as it opens
	win_t += dt
	_ticks()
	if intro != null:   # M139: the intro moves the scene (on the glass it waits at its first frame)
		if live and intro.advance(dt):
			finish_intro()
		queue_redraw()
		return
	match mode:
		"desk":
			var there := _walk(bot, stand(sel), WALK, dt)
			if auto_codex:
				_auto(dt, there)
		"enter":
			var r := icon_rect(target)
			if _walk(bot, Vector2(r.get_center().x, r.end.y - 6), 240.0, dt):
				bot.hidden = true
				if String(ICONS[target].id) in [PATCH_NOTES, UPGRADES]:
					_set_mode("board")   # M118: the host opens the board (M126: or the workshop); board_closed() brings the robot out
					chosen.emit(String(ICONS[target].id))
					return
				_set_mode("deploy")
				Sound.ui(&"hub_deploy")   # M140: the ten bars slam
				say("UNIT DEPLOYED. TRAINING." if String(ICONS[target].id) == DEBUG else "UNIT DEPLOYED. GOOD HUNTING.")
		"deploy":
			if mode_t >= DEPLOY_TIME and not _sent:
				_sent = true
				chosen.emit(String(ICONS[target].id))
	queue_redraw()


## M151: the auto CODEX on a quiet hub: the cursor goes to it, then the robot goes in once there.
func _auto(dt: float, there: bool) -> void:
	if not live or (purge_t >= 0.0 and purge_t < PURGE_TIME) or (unlocking and unlock_t < UNLOCK_TIME):
		return
	auto_t += dt
	var wait := AUTO_PICK + (AUTO_COACH if _coached else 0.0)
	var i := _icon_of(PATCH_NOTES)
	if auto_t < wait:
		return
	if sel != i:
		set_sel(i)
		return
	if there and auto_t >= wait + AUTO_GO:
		auto_codex = false
		confirm()


## M140 (mockup v48): hub_step when the robot's foot lands (every other walk frame), hub_type every
## third letter SYSOP's console line types.
func _ticks() -> void:
	var f := int(t * 10.0) if bot.moving and not bot.hidden and intro == null else -1
	if f != _foot and f >= 0 and f % 2 == 0:
		Sound.ui(&"hub_step")
	_foot = f
	if line == "" or intro != null or talk <= 0.0:
		return
	var w := maxf(1.0, float(_txt(line, _line_ramp(), 3).get_width()))
	var letters := int(minf(1.0, (TALK_TIME - talk) * TYPE_PX / w) * line.length())
	if letters < line.length() and letters / 3 != _type_tick:
		_type_tick = letters / 3
		Sound.ui(&"hub_type")


func _line_ramp() -> String:
	return "gold" if line.begins_with("UNIT") or line.contains("LEAVE.") else "mint"


## Walks `o` toward `to`; true once there.
static func _walk(o: Dictionary, to: Vector2, speed: float, dt: float) -> bool:
	var d := to - Vector2(o.x, o.y)
	o.moving = d.length() > 1.0
	if not o.moving:
		return true
	var s := minf(d.length(), speed * dt)
	var v := d.normalized() * s
	o.x = float(o.x) + v.x
	o.y = float(o.y) + v.y
	if absf(d.x) > 0.5:
		o.flip = d.x < 0.0
	return false


# --- input -------------------------------------------------------------------------------------

## One input event; `at`: the pointer in frame px (INF: none). Every key and click is the hub's.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if not live:
		return true   # on the glass: the push is still going
	if intro != null:   # M139: Esc, Enter, Space or a click skips; nothing else gets through
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var k := (event as InputEventKey).physical_keycode
			if k == KEY_NONE:
				k = (event as InputEventKey).keycode
			if k in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not (event as InputEventKey).alt_pressed:
				finish_intro()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			finish_intro()
		return true
	if auto_codex:   # M151: the cursor is on its way to CODEX: nothing else is taken
		return true
	if win != "":   # Polish: a file window is open: Esc, Enter, Space, E or a click closes it
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var wk := (event as InputEventKey).physical_keycode
			if wk == KEY_NONE:
				wk = (event as InputEventKey).keycode
			if wk in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E] and not (event as InputEventKey).alt_pressed:
				close_win()
			return true
		if event is InputEventMouseButton:
			if (event as InputEventMouseButton).pressed:
				close_win()
			return true
		return true
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_NONE:
			key = (event as InputEventKey).keycode
		match mode:
			"desk":
				match key:
					KEY_UP, KEY_W:
						move_dir(Vector2.UP)
					KEY_DOWN, KEY_S, KEY_TAB:
						move_dir(Vector2.DOWN)
					KEY_LEFT, KEY_A:
						move_dir(Vector2.LEFT)
					KEY_RIGHT, KEY_D:
						move_dir(Vector2.RIGHT)
					KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
						if not (event as InputEventKey).alt_pressed:
							confirm()
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		if mode == "desk":
			var i := icon_at(at)
			if i >= 0:
				set_sel(i)
			else:
				hover_file(file_at(at))   # M139
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return true
		if mode == "desk":
			var i := icon_at(at)
			if i >= 0:
				set_sel(i)
				confirm()
			else:
				var f := file_at(at)   # M139: a file says its line (FREE_BITS.EXE: a double-click replays)
				if f != "":
					hover_file(f)
					open_file(f)
		return true
	return event is InputEventMouse


# --- the picture -------------------------------------------------------------------------------

static func _tex(key: String, make: Callable) -> Texture2D:
	return KitArt.tex_of("hub|" + key, make)


func _txt(s: String, ramp: String, i: int) -> Texture2D:
	return _tex("tx|%s|%s|%d" % [s, ramp, i], func() -> KitBuf: return KitHub.text(s, ramp, i))


func _draw_c(tex: Texture2D, cx: float, y: float) -> void:
	draw_texture(tex, Vector2(roundf(cx - tex.get_width() / 2.0), roundf(y)))


func _sprite(spr: String, f: int, at: Vector2, flip: bool) -> void:
	var tex := KitArt.tex_of("title_spr|%s|%d|%s" % [spr, f, flip], func() -> KitBuf: return KitArt.sprite(spr, f, false, flip))
	draw_texture(tex, at.round())


func _sprite_size(spr: String) -> Vector2:
	return KitArt.tex_of("title_spr|%s|0|false" % spr, func() -> KitBuf: return KitArt.sprite(spr, 0)).get_size()


func _draw() -> void:
	var fr := frame
	var o := offset()
	var oi := Vector2i(o)
	if not live:   # on the glass: the wallpaper's colour to its edges
		draw_rect(glass, KitHub.col("wall"))
	var wall := _tex("wall|%d|%d" % [fr.x, fr.y], func() -> KitBuf: return KitHub.wallpaper(fr, oi))
	draw_texture(wall, Vector2.ZERO)
	if intro != null:   # M139: the drives clean until their bug lands
		intro.draw_window(o, KitHub.QUICK_WIN, "C:/RUN 1-4", 4, _icon_of(RUN_QUICK))
		intro.draw_window(o, KitHub.RUN_WIN, "C:/RUN 1-7", 7, _icon_of(RUN))
	else:
		_draw_run_window(o, KitHub.QUICK_WIN, "C:/RUN 1-4", 4, 40)
		_draw_run_window(o, KitHub.RUN_WIN, "C:/RUN 1-7", 7, rot.size())
	# The icons: a blue bar behind the chosen label, as an OS does.
	for i in ICONS.size():
		var ic: Dictionary = ICONS[i]
		if ic.get("tray", false):
			continue
		var id := String(ic.id)
		var open := target == i and mode != "desk"
		var on := i == sel and mode == "desk" and fsel == ""
		if intro != null:
			on = i == intro.sel()
		var r := icon_rect(i)
		var ramp := String(ic.ramp)
		var kind := "drive" if intro != null and id in [RUN, RUN_QUICK] and intro.drive_clean(i) else id   # M139: clean, no goo
		draw_texture(_tex("folder|%s|%s" % [kind + ramp, open], func() -> KitBuf: return KitHub.folder(ramp, open, kind)), r.position - Vector2(0, 1 if on else 0))
		var tag := _tag(id)
		var itag: Array = intro.tag(i) if intro != null else []
		var uq := unlock_of(id) if intro == null else 1.0
		if uq >= 0.0 and uq < 1.0:
			_draw_unlock(id, r, uq)   # M146: its unlock effect (UPGRADES' and RUN 1-7's tag in it), under the label
		var lb := _txt(String(LABELS[id]), "bone", 4)
		if on:
			draw_rect(Rect2(roundf(r.get_center().x - lb.get_width() / 2.0) - 3, r.end.y + 2, lb.get_width() + 5, 12), KitHub.col("pick"))
		_draw_c(lb, r.get_center().x, r.end.y + 2)
		if not itag.is_empty():
			if itag[0] != "":
				_draw_c(_txt(itag[0], itag[1], 3), r.get_center().x, r.position.y - 13)
		elif uq >= 0.0 and uq < 1.0 and id != PATCH_NOTES:
			pass
		elif id == TUTORIAL and not tutorial_due:
			# Polish (owner 2026-12-15): CLEAN is a badge, on once the virus is gone (a 1 px pop as it lands).
			if not _virus_on():
				var pop := 1.0 if purge_t >= PURGE_POP and purge_t < PURGE_POP + 0.12 else 0.0
				_draw_c(_tex("badge|%s|%s" % tag, func() -> KitBuf: return KitHub.badge(tag[0], tag[1])), r.get_center().x, r.position.y - 14 - pop)
		elif tag[0] != "":
			_draw_c(_txt(tag[0], tag[1], 3), r.get_center().x, r.position.y - 13)
	_draw_files()
	if intro != null:   # M139: the intro's own bugs, robot, browser, pointer; then the bars and its box
		intro.draw_poofs()
		intro.draw_bugs()
		intro.draw_robot()
		intro.draw_browser()
		intro.draw_pointer()
		_draw_bars(o)
		if live:
			intro.draw_box(bars_rect())
		intro.draw_tears(wall)
		_draw_scanlines()
		return
	var virus := Vector2.INF   # Polish (owner 2026-12-15): the TUTORIAL virus's centre, for the purge
	for b: Dictionary in bugs:
		var tut := String(ICONS[int(b.icon)].id) == TUTORIAL
		if tut and not _virus_on() and not _purging():
			continue
		var tt := purge_from if tut and purge_t >= 0.0 else t   # the purge stops it on its orbit
		var a := float(b.ph) + tt * float(b.sp)
		var sz := _sprite_size(String(b.name))
		var c := _bug_at(b, tt)
		if tut:
			virus = c
			if not _virus_on() or (purge_t >= 0.35 and int(purge_t * 20.0) % 2 == 1):
				continue   # gone, or blinking under the beam
		_sprite(String(b.name), int(t * 4.0 + float(b.ph)) % 2, c - sz / 2.0, sin(a) * float(b.sp) > 0.0)
	if not bot.hidden:
		var f := 2 + int(t * 10.0) % 4 if bot.moving else int(t * 2.0) % 2
		var sz := _sprite_size("player")
		var flip := bool(bot.flip)
		if _purging() and virus != Vector2.INF and not bot.moving:
			flip = virus.x < float(bot.x)   # Polish (owner 2026-12-15): it faces the virus it zaps
		_sprite("player", f, Vector2(bot.x, bot.y) - Vector2(sz.x / 2.0, sz.y), flip)
	if _purging() and virus != Vector2.INF:
		_draw_purge(virus)
	_draw_guide()
	_draw_plate()
	if mode == "deploy" and mode_t < 0.24 and target >= 0:
		var r := icon_rect(target)
		var psz := _sprite_size("fx_poof")
		_sprite("fx_poof", 0 if mode_t < 0.12 else 1, Vector2(r.get_center().x - psz.x / 2.0, r.position.y + 6), false)
	if win != "":
		_draw_win()
	_draw_bars(o)
	if mode == "deploy":
		_draw_deploy()
	_draw_scanlines()


## On the title's glass: the screen's scanlines, going as the camera gets in.
func _draw_scanlines() -> void:
	if not live and is_instance_valid(follow):
		var s := KitDesk.SW / glass.size.x
		var sl := KitArt.alpha(KitArt.ink(), 0.10 * (1.0 - follow.zt()))
		for y in range(0, KitDesk.SH, 2):
			draw_rect(Rect2(glass.position.x, glass.position.y + y / s, glass.size.x, 1.0 / s), sl)


## Polish: the open file window: three stepped outlines out of its icon (OPEN_TIME), then the window.
func _draw_win() -> void:
	var r := win_rect(win)
	if win_t < OPEN_TIME:
		var ic := Rect2()
		for j in FILES.size():
			if String(FILES[j].id) == win:
				ic = file_rect(j)
		var n := mini(3, 1 + int(win_t / (OPEN_TIME / 3.0)))
		for k in n:
			var q := (k + 1) / 3.0
			var fr := Rect2(ic.position.lerp(r.position, q).round(), ic.size.lerp(r.size, q).round())
			var col := KitArt.c("bone", 4) if k == n - 1 else KitArt.c("grey", 2)
			draw_rect(Rect2(fr.position, Vector2(fr.size.x, 1)), col)
			draw_rect(Rect2(fr.position + Vector2(0, fr.size.y - 1), Vector2(fr.size.x, 1)), col)
			draw_rect(Rect2(fr.position, Vector2(1, fr.size.y)), col)
			draw_rect(Rect2(fr.position + Vector2(fr.size.x - 1, 0), Vector2(1, fr.size.y)), col)
		return
	var id := win
	draw_texture(_tex("filewin|%s" % id, func() -> KitBuf: return KitIntro.file_window(id)), r.position.round())


## M139: ICONS' index of folder `id`.
func _icon_of(id: String) -> int:
	for i in ICONS.size():
		if String(ICONS[i].id) == id:
			return i
	return -1


## M139: the four small files, grey labels (a blue bar under the hovered one; FREE_BITS.EXE's in red
## once it cracked). While the intro plays it says which are there and lit.
func _draw_files() -> void:
	for j in FILES.size():
		var id := String(FILES[j].id)
		if intro != null and not intro.file_shown(id):
			continue
		var cracked := intro == null or intro.exe_cracked()
		var bob := intro != null and intro.sticker_bob()
		var r := file_rect(j)
		draw_texture(_tex("file|%s|%s|%s" % [id, cracked, bob], func() -> KitBuf: return KitIntro.file_icon(id, cracked, bob)),
				r.position - Vector2(KitIntro.FILE_PAD, KitIntro.FILE_PAD))
		var on := intro.file_lit(id) if intro != null else ((fsel == id or win == id) and mode == "desk")
		var lb := _txt(String(FILES[j].label), "bone" if on else ("red" if id == "exe" and cracked else "grey"), 4 if on else 3)
		if on:
			draw_rect(Rect2(roundf(r.get_center().x - lb.get_width() / 2.0) - 3, r.end.y + 2, lb.get_width() + 5, 12), KitHub.col("pick"))
		_draw_c(lb, r.get_center().x, r.end.y + 2)


## Polish (owner 2026-12-15): the purge is playing.
func _purging() -> bool:
	return purge_t >= 0.0 and purge_t < PURGE_TIME


## Polish (owner 2026-12-15): the purge round the virus at `v`: the robot's beam crawls to it in mint
## dashes (0.15 s to PURGE_POP), then a poof where it was and six mint sparks rising (no RNG:
## KitArt.hash3). Never under reduce_flashing (the purge is skipped there).
func _draw_purge(v: Vector2) -> void:
	var mint := KitArt.ramp("mint")
	if purge_t >= 0.15 and purge_t < PURGE_POP and not bot.hidden:
		var src := Vector2(bot.x, bot.y) - Vector2(0, roundf(_sprite_size("player").y * 0.6))
		var reach := clampf((purge_t - 0.15) / 0.15, 0.0, 1.0)   # it reaches the virus in 0.15 s
		var dst := src.lerp(v, reach).round()
		var pts := KitBuf.points(src.x, src.y, dst.x, dst.y)
		var crawl := int(purge_t * 60.0)
		for i in pts.size():
			if (i + crawl) % 4 < 2:
				draw_rect(Rect2(Vector2(pts[i]), Vector2.ONE), mint[4] if (i + crawl) % 8 < 2 else mint[3])
		if reach >= 1.0:   # the hit: a small mint cross on the virus
			draw_rect(Rect2(v.round() - Vector2(3, 0), Vector2(7, 1)), mint[4])
			draw_rect(Rect2(v.round() - Vector2(0, 3), Vector2(1, 7)), mint[4])
	if purge_t >= PURGE_POP:
		var q := (purge_t - PURGE_POP) / (PURGE_TIME - PURGE_POP)
		if purge_t < PURGE_POP + 0.24:
			var psz := _sprite_size("fx_poof")
			_sprite("fx_poof", 0 if purge_t < PURGE_POP + 0.12 else 1, v - psz / 2.0, false)
		for i in 6:
			var h := KitArt.hash3(i, 7, 71)
			var dx := float(h % 15) - 7.0
			var up := (6.0 + float(h / 100 % 10)) * q
			var s := 2.0 if q < 0.5 else 1.0
			draw_rect(Rect2((v + Vector2(dx, -2.0 - up)).round(), Vector2(s, s)), mint[4] if i % 2 == 0 else mint[3])


## Polish (owner 2026-12-16): guide_icon's folder gets gold corner brackets and the tutorial's gold
## arrow on its left, pointing right (above, it would sit on TUTORIAL's label and RUN 1-4's title bar).
## The brackets frame the tag, the folder and the label. Both step 1 px (the arrow nudges, the
## brackets breathe); still under reduce_flashing.
func _draw_guide() -> void:
	var i := guide_icon()
	if i < 0:
		return
	var r := icon_rect(i)
	var beat := 0 if calm else int(t * 3.0) % 2
	var box := Rect2(r.position - Vector2(8, 18), r.size + Vector2(16, 34)).grow(beat)
	var gold := KitArt.c("gold", 4)
	var ink := KitArt.ink()
	var arm := 6
	for corner: Vector2 in [box.position, Vector2(box.end.x - 1, box.position.y), Vector2(box.position.x, box.end.y - 1), box.end - Vector2.ONE]:
		var sx := 1.0 if corner.x <= box.position.x else -1.0
		var sy := 1.0 if corner.y <= box.position.y else -1.0
		for pass_i in 2:   # an ink shadow 1 px down-right, then the gold
			var c := ink if pass_i == 0 else gold
			var o := Vector2.ONE if pass_i == 0 else Vector2.ZERO
			draw_rect(Rect2(corner + o + Vector2(minf(0.0, sx * arm) + (1.0 if sx < 0.0 else 0.0), 0), Vector2(arm, 1)), c)
			draw_rect(Rect2(corner + o + Vector2(0, minf(0.0, sy * arm) + (1.0 if sy < 0.0 else 0.0)), Vector2(1, arm)), c)
	var tex := KitArt.tex_of("sysop_arrow|1", func() -> KitBuf: return KitSysop.arrow(true))
	var sz := tex.get_size() * 2.0   # x2, as the run's coach draws it: RUN 1-4's bugs orbit round it
	var tip := Vector2(box.position.x - 2 - beat, roundf(r.get_center().y))
	draw_set_transform(tip, -PI / 2.0)   # the down arrow turned to point right, its tip at `tip`
	draw_texture_rect(tex, Rect2(Vector2(-roundf(sz.x / 2.0), -sz.y), sz), false)
	draw_set_transform(Vector2.ZERO)


## Polish (owner 2026-12-16: "hint text on the bottom, you don't really see them"): SYSOP's line also
## shows on the desktop, the tutorial banner's plate (CardTutorial.banner_art) beside what it is
## about: right of the chosen folder or file (left of it when that runs off the frame), over a tray
## button. On the desk only (not going in, not on the title's glass, not in the intro).
const PLATE_WRAP := 120
const PLATE_GAP := 26                     ## px right of the box: clear of the robot standing there


func plate_rect() -> Rect2:
	if line == "" or intro != null or mode != "desk" or not live:
		return Rect2()
	var anchor := icon_rect(sel)
	var tray := bool(ICONS[sel].get("tray", false))
	if fsel != "":
		for j in FILES.size():
			if String(FILES[j].id) == fsel:
				anchor = file_rect(j)
				tray = false
	var sz := _plate_tex().get_size()
	var at := Vector2(anchor.end.x + PLATE_GAP, roundf(anchor.get_center().y - sz.y / 2.0))
	if tray:
		at = Vector2(anchor.get_center().x - sz.x / 2.0, anchor.position.y - sz.y - 6)
	elif at.x + sz.x > frame.x - 4:
		at.x = anchor.position.x - 8 - sz.x
	at.x = clampf(at.x, 4.0, frame.x - 4.0 - sz.x)
	at.y = clampf(at.y, 17.0, frame.y - 27.0 - sz.y)
	return Rect2(at.round(), sz)


func _plate_tex() -> Texture2D:
	var s := line
	return _tex("hub_plate|" + s, func() -> KitBuf: return CardTutorial.banner_art(s, PLATE_WRAP))


func _draw_plate() -> void:
	var r := plate_rect()
	if r.size.x <= 0.0:
		return
	draw_texture(_plate_tex(), r.position)


## M146: folder `id`'s unlock effect at `q` (0..1) round its box `r`, in whole steps (no ease;
## never drawn under reduce_flashing: the unlock starts at its end there).
##   UPGRADES: the folder lit, three violet rings stepping out of it, then its gold NEW tag pops.
##   CODEX: bone sparks rise off the folder.
##   RUN 1-7: the grey LOCKED tag falls 8 px and fades, then INFECTED pops in red.
func _draw_unlock(id: String, r: Rect2, q: float) -> void:
	var cx := r.get_center().x
	match id:
		UPGRADES:
			draw_rect(r, Color(1, 1, 1, 0.3 if q < 0.5 else 0.15))
			var violet := KitArt.ramp("violet")
			for j in 3:
				var k := q * 1.5 - j * 0.25
				if k < 0.0 or k > 1.0:
					continue
				var g := floorf(k * 6.0) * 2.0 + 1.0
				draw_rect(r.grow(g), violet[4 - j], false, 1.0)
			if q >= 0.7:
				var tag := _tag(UPGRADES)
				_draw_c(_txt(tag[0], tag[1], 3), cx, r.position.y - 13 - (1.0 if q < 0.8 else 0.0))
		PATCH_NOTES:
			for i in 6:
				var h := KitArt.hash3(i, 3, 83)
				var up := floorf(q * 7.0) * 2.0 + float(h / 100 % 4)
				var at := Vector2(r.position.x + 4.0 + float(h % 36), r.position.y + 6.0 - up)
				var sz := 2.0 if q < 0.5 else 1.0
				draw_rect(Rect2(at, Vector2(sz, sz)), KitArt.c("bone", 4))
		RUN:
			if q < 0.5:
				var n := floorf(q * 8.0)   # 0..3: four steps down, fading a quarter a step
				var lt := _txt("LOCKED", "grey", 3)
				draw_texture(lt, Vector2(roundf(cx - lt.get_width() / 2.0), r.position.y - 13 + n * 2.0), Color(1, 1, 1, 1.0 - n * 0.25))
			else:
				_draw_c(_txt("INFECTED", "red", 3), cx, r.position.y - 13 - (1.0 if q < 0.62 else 0.0))


func _tag(id: String) -> Array:
	if locked(id) or _unlock_pending(id):   # M139.1; M146: an unlock still to come
		return ["LOCKED", "grey"]
	match id:
		RUN:
			return ["INFECTED", "red"]
		RUN_QUICK:
			return ["QUICK", "gold"]
		TUTORIAL:
			return ["", ""] if tutorial_due else ["CLEAN", "mint"]   # M146: open, not highlighted
		DEBUG:
			return ["SAFE", "cyan"]
		UPGRADES:
			return ["NEW", "gold"] if workshop_due and not run_due else ["%d BYTES" % bytes, "cyan"]
		PATCH_NOTES:
			return ["NEW", "gold"] if combos.z > 0 else ["%d/%d" % [combos.x, combos.y], "cyan"]
	return ["", ""]


## A RUN drive (`win` in the 534 x 300 layout): a window titled `title`, its `pips` sector pips,
## the first `specks` of the rot leaking out.
func _draw_run_window(o: Vector2, win: Rect2i, title: String, pips: int, specks: int) -> void:
	var w := Rect2(o + Vector2(win.position), Vector2(win.size))
	var mid := Vector2(win.position) + Vector2(79, 60)   # the rot's and the pips' centre
	draw_rect(Rect2(w.position + Vector2(3, 3), w.size), KitHub.col("black"))
	draw_rect(w, KitHub.col("screen"))
	draw_rect(Rect2(w.position, Vector2(w.size.x, 14)), KitHub.col("run_bar"))
	draw_rect(Rect2(w.position, Vector2(w.size.x, 1)), KitHub.col("run_bar_hi"))
	draw_rect(w.grow(-0.5), KitHub.col("black"), false, 1.0)
	draw_texture(_txt(title, "bone", 4), w.position + Vector2(5, 2))
	draw_rect(Rect2(w.position + Vector2(w.size.x - 13, 3), Vector2(9, 9)), KitHub.col("black"))
	draw_rect(Rect2(w.position + Vector2(w.size.x - 11, 7), Vector2(5, 1)), KitHub.col("white"))
	for k in mini(specks, rot.size()):
		var r := rot[k]
		if not calm and sin(t * 1.3 + float(KitArt.hash3(r.x, r.y + int(mid.x), 3) % 628) / 100.0) < -0.2:
			continue
		var s := 2 if r.z == 1 else 4
		draw_rect(Rect2(o + mid + Vector2(r.x, r.y), Vector2(s, s)), KitHub.col("rot%d" % r.z))
	var x0 := mid.x - (pips * 14 - 2) / 2.0
	for i in pips:
		draw_rect(Rect2(o + Vector2(x0 + i * 14, 139), Vector2(12, 7)), KitHub.col("black"))
		var lit := i == 0 and not calm and int(t * 2.0) % 2 == 1
		draw_rect(Rect2(o + Vector2(x0 + 1 + i * 14, 140), Vector2(10, 5)), KitArt.c("gold", 3) if lit else KitHub.col("sector"))
	_draw_c(_txt("SECTOR 1/%d: BOOT SECTOR" % pips, "bone", 3), o.x + mid.x, o.y + 152)


## The menu bar, then the taskbar: SYSOP on its edge, the console field, the tray, the clock.
func _draw_bars(o: Vector2) -> void:
	# Polish (owner 2026-12-15: "the OS preview's taskbar isn't on the edge, the top isn't either"): on
	# the title's glass the bars sit on the glass's edges (it is taller and wider than the frame), and
	# they ride to the frame's edges as PLAY's camera pushes in, so the push still lands on the hub.
	var r := bars_rect()
	var fw := r.size.x
	var fh := r.size.y
	var dx := fw - KitHub.FW
	var tray := r.size - Vector2(frame)   # the tray is anchored to the frame's bottom right
	draw_set_transform(r.position)
	draw_rect(Rect2(0, 0, fw, 13), KitHub.col("bar"))
	draw_rect(Rect2(0, 0, fw, 1), KitHub.col("bar_hi"))
	draw_rect(Rect2(0, 13, fw, 1), KitHub.col("black"))
	draw_texture(_txt("SYSOP OS 0.1", "mint", 3), Vector2(6, 1))
	if intro != null and intro.frozen():   # M139: the freeze
		draw_texture(_txt("(NOT RESPONDING)", "red", 3), Vector2(84, 1))
	else:
		draw_texture(_txt("FILE   VIEW   TOOLS   HELP", "grey", 3), Vector2(84, 1))
	if version != "":
		var vt := _txt(version, "grey", 3)
		draw_texture(vt, Vector2(fw - vt.get_width() - 6, 1))
	var ty := fh - 23
	draw_rect(Rect2(0, ty, fw, 1), KitHub.col("black"))
	draw_rect(Rect2(0, ty + 1, fw, 22), KitHub.col("bar"))
	draw_rect(Rect2(0, ty + 1, fw, 1), KitHub.col("bar_hi"))
	draw_rect(Rect2(38, ty + 4, 402 + dx, 16), KitHub.col("black"))
	draw_rect(Rect2(39, ty + 5, 400 + dx, 14), KitHub.col("screen"))
	draw_rect(Rect2(39, ty + 19, 401 + dx, 1), KitHub.col("bar_hi"))
	var talking := talk > 0.0 and int(t * 8.0) % 2 == 0
	var face := "talk" if talking else "happy"
	var jolt := Vector2.ZERO
	if intro != null:   # M139: the scene's face (its panic shakes it); the text box says the lines
		face = intro.face()
		jolt = intro.jolt()
	var bob := 1 if face == "talk" else 0
	draw_texture(_tex("sysop|%s|%d" % [face, bob], func() -> KitBuf: return KitSysop.body(face, "", 3, 0, true, bob)), Vector2(6, fh - 54) + jolt)
	if line != "" and intro == null:
		var lt := _txt(line, _line_ramp(), 3)
		var shown := minf(lt.get_width(), roundf((TALK_TIME - talk) * TYPE_PX))
		if shown > 0.0:
			draw_texture_rect_region(lt, Rect2(Vector2(44, ty + 7), Vector2(shown, lt.get_height())), Rect2(Vector2.ZERO, Vector2(shown, lt.get_height())))
	for i in ICONS.size():
		if ICONS[i].get("tray", false):
			var on := i == sel and mode == "desk"
			var power := String(ICONS[i].id) == QUIT
			draw_texture(_tex("tool|%s|%s" % [power, on], func() -> KitBuf: return KitHub.tool(power, on)), icon_rect(i).position + tray)
	draw_rect(Rect2(492 + dx, ty + 4, 1, 16), KitHub.col("black"))
	var now := Time.get_time_dict_from_system()
	draw_texture(_txt("%02d:%02d" % [int(now.hour), int(now.minute)], "bone", 3), Vector2(499 + dx, ty + 7))
	if intro != null:
		if live:   # M139: the skip prompt, over the text box's line
			var sk := _txt(Mobile.copy("ESC / CLICK TO SKIP", "TAP TO SKIP"), "grey", 3)
			draw_texture(sk, Vector2(fw - sk.get_width() - 6, fh - CardIntro.BOX.position.y - 13))
	elif mode == "desk" and hint:
		var ht := _txt(Mobile.copy("ARROWS + ENTER, OR CLICK A FOLDER.", "TAP A FOLDER."), "grey", 3)
		draw_texture(ht, Vector2(fw - ht.get_width() - 6, ty - 13))
	draw_set_transform(Vector2.ZERO)


## Where the bars go: the frame, or on the title's glass its edges (to the frame as the camera pushes in).
func bars_rect() -> Rect2:
	var fr := Rect2(Vector2.ZERO, Vector2(frame))
	if live or glass.size.x <= 0.0:
		return fr
	var desk := follow if is_instance_valid(follow) else get_parent() as TitleDesk   # the title's own desktop: its parent
	var z := desk.zt() if desk != null else 0.0
	return Rect2(glass.position.lerp(fr.position, z), glass.size.lerp(fr.size, z))


## Deploying: black bars close over the desktop from alternate sides, then the line.
func _draw_deploy() -> void:
	var q := clampf((mode_t - 0.4) / 0.8, 0.0, 1.0)
	var n := 10
	var bh := ceilf(frame.y / float(n))
	for i in n:
		var w := roundf(frame.x * minf(1.0, q * 1.6 - i * 0.06) / 8.0) * 8.0
		if w > 0.0:
			draw_rect(Rect2(frame.x - w if i % 2 == 1 else 0.0, i * bh, w, bh), KitHub.col("black"))
	if q >= 1.0:
		_draw_c(_txt("DEPLOYING UNIT...", "gold", 4), frame.x / 2.0, frame.y / 2.0 - 6)
