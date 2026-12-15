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
##   carries the folder and the host starts the run (the tutorial first on a brand-new save), the
##   tutorial. DEBUG ROOM deploys it too (M120.2): a real room of the run, the training ground
##   (CardTraining). M126: UPGRADES opens the workshop (CardWorkshop) the way CODEX opens its board.
## - M118: PATCH NOTES (M126, owner 2026-12-13: renamed CODEX), the folder under the drives: the robot walks in, the folder stays open and
##   `chosen` carries it (the host opens the PatchBoard); board_closed() lets the robot back out. Its
##   tag counts the combos found, "NEW" in gold while the board has some to show. SETTINGS opens the board; SHUT DOWN goes back out to
##   the title (`chosen` "quit").
## Arrows (or W A S D) move between folders by direction; Enter / Space / E take; the mouse hovers
## and clicks. reduce_flashing: the rot and the first sector pip stop blinking.
## Laid out for 534 x 300 (KitHub), centred in a bigger frame; the bars run to the edges.
## Presentation and menus only: no RNG (KitArt.hash3), nothing of the run is touched.

signal chosen(id: String)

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
static var _saw_due := false              ## a hub showed the tutorial due in this process
static var _purge_done := false           ## the purge played (or was skipped) in this process

var frame := Vector2i(KitHub.FW, KitHub.FH)
var tutorial_due := false
var version := ""
var calm := false
var sel := HOME
var mode := "desk"                        ## desk | enter | deploy | board (M118: the robot is in PATCH NOTES)
var combos := Vector3i.ZERO               ## M118: combos found, in all, NEW (CODEX's tag)
var bytes := 0                            ## M126: BYTES to spend (UPGRADES' tag and line)
## M126.2 (owner 2026-12-13, the playtest): a new player goes TUTORIAL, then UPGRADES, then a RUN:
## the drives are locked while either is due (the host sets both).
var workshop_due := false
var mode_t := 0.0
var t := 0.0
var target := -1                          ## the folder going in
var line := ""                            ## the console line
var talk := 0.0
var bot := {"x": 425.0, "y": 124.0, "flip": false, "moving": false, "hidden": false}
var bugs: Array[Dictionary] = []
var rot: Array[Vector3i] = []             ## corruption specks round a drive: x, y from its window's centre, kind
var _sent := false
## M123: on the title's screen (PLAY's push in, SHUT DOWN's pull out): the camera's node to follow,
## input swallowed; `live` once it fills the frame.
var follow: TitleDesk = null
var live := true
var leaving := false
var glass := Rect2()                      ## the title's glass in hub px while on it
var hint := true                          ## M117.5: the keys hint over the taskbar (not on the title's desktop)
var purge_t := -1.0                       ## Polish (owner 2026-12-15): the purge's clock (-1: none)
var purge_from := 0.0                     ## `t` when it started (the virus stops on its orbit there)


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
	if live:
		_start_purge()
		say(_line_of(String(ICONS[sel].id)))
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
	_start_purge()   # Polish (owner 2026-12-15): on the glass it waits for the landing
	say(_line_of(String(ICONS[sel].id)))


## Polish (owner 2026-12-15): the tutorial is done and a hub showed it due earlier in this process:
## the robot purges the virus (once; under reduce_flashing straight to the end state).
func _start_purge() -> void:
	if tutorial_due or not _saw_due or _purge_done or purge_t >= 0.0:
		return
	_purge_done = true
	purge_from = t
	purge_t = PURGE_TIME if calm else 0.0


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
	match id:
		TUTORIAL:
			return "TUTORIAL: START HERE. THE BASICS, SAFE." if tutorial_due else "TUTORIAL: CLEAN. PLAY IT AGAIN ANY TIME."   # Polish (owner 2026-12-15): its virus is gone
		RUN, RUN_QUICK:
			if runs_locked():
				return "%s: LOCKED. %s" % [LABELS[id], _first_due()]
			return "RUN 1-7: ALL 7 SECTORS INFECTED. SEND THE UNIT IN." if id == RUN else "RUN 1-4: QUICK. 4 SECTORS, ROOT LAST."
		UPGRADES:
			if workshop_due:
				return "UPGRADES: YOUR FIRST BYTES. OPEN THE WORKSHOP, THEN THE RUNS OPEN."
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


## M126.2: the RUN drives wait for the tutorial, then for a first visit to the workshop.
func runs_locked() -> bool:
	return tutorial_due or workshop_due


func _first_due() -> String:
	return "THE TUTORIAL FIRST." if tutorial_due else "OPEN UPGRADES FIRST."


## M126.2: where the cursor starts: the folder that is due, else HOME.
func first_sel() -> int:
	var want := TUTORIAL if tutorial_due else (UPGRADES if workshop_due else "")
	for i in ICONS.size():
		if String(ICONS[i].id) == want:
			return i
	return HOME


func say(s: String) -> void:
	line = s
	talk = TALK_TIME


# --- choosing ----------------------------------------------------------------------------------

func set_sel(i: int) -> void:
	if i == sel or i < 0:
		return
	sel = i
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
	var id := String(ICONS[sel].id)
	match id:
		SETTINGS, QUIT:
			chosen.emit(id)
		RUN, RUN_QUICK when runs_locked():
			say(_first_due())
		_:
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
	match mode:
		"desk":
			_walk(bot, stand(sel), WALK, dt)
		"enter":
			var r := icon_rect(target)
			if _walk(bot, Vector2(r.get_center().x, r.end.y - 6), 240.0, dt):
				bot.hidden = true
				if String(ICONS[target].id) in [PATCH_NOTES, UPGRADES]:
					_set_mode("board")   # M118: the host opens the board (M126: or the workshop); board_closed() brings the robot out
					chosen.emit(String(ICONS[target].id))
					return
				_set_mode("deploy")
				say("UNIT DEPLOYED. TRAINING." if String(ICONS[target].id) == DEBUG else "UNIT DEPLOYED. GOOD HUNTING.")
		"deploy":
			if mode_t >= DEPLOY_TIME and not _sent:
				_sent = true
				chosen.emit(String(ICONS[target].id))
	queue_redraw()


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
			set_sel(icon_at(at))
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return true
		if mode == "desk":
			var i := icon_at(at)
			if i >= 0:
				set_sel(i)
				confirm()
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
	draw_texture(_tex("wall|%d|%d" % [fr.x, fr.y], func() -> KitBuf: return KitHub.wallpaper(fr, oi)), Vector2.ZERO)
	_draw_run_window(o, KitHub.QUICK_WIN, "C:/RUN 1-4", 4, 40)
	_draw_run_window(o, KitHub.RUN_WIN, "C:/RUN 1-7", 7, rot.size())
	# The icons: a blue bar behind the chosen label, as an OS does.
	for i in ICONS.size():
		var ic: Dictionary = ICONS[i]
		if ic.get("tray", false):
			continue
		var id := String(ic.id)
		var open := target == i and mode != "desk"
		var on := i == sel and mode == "desk"
		var r := icon_rect(i)
		var ramp := String(ic.ramp)
		draw_texture(_tex("folder|%s|%s" % [id, open], func() -> KitBuf: return KitHub.folder(ramp, open, id)), r.position - Vector2(0, 1 if on else 0))
		var lb := _txt(String(LABELS[id]), "bone", 4)
		if on:
			draw_rect(Rect2(roundf(r.get_center().x - lb.get_width() / 2.0) - 3, r.end.y + 2, lb.get_width() + 5, 12), KitHub.col("pick"))
		_draw_c(lb, r.get_center().x, r.end.y + 2)
		var tag := _tag(id)
		if id == TUTORIAL and not tutorial_due:
			# Polish (owner 2026-12-15): CLEAN is a badge, on once the virus is gone (a 1 px pop as it lands).
			if not _virus_on():
				var pop := 1.0 if purge_t >= PURGE_POP and purge_t < PURGE_POP + 0.12 else 0.0
				_draw_c(_tex("badge|%s|%s" % tag, func() -> KitBuf: return KitHub.badge(tag[0], tag[1])), r.get_center().x, r.position.y - 14 - pop)
		elif tag[0] != "":
			_draw_c(_txt(tag[0], tag[1], 3), r.get_center().x, r.position.y - 13)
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
	if mode == "deploy" and mode_t < 0.24 and target >= 0:
		var r := icon_rect(target)
		var psz := _sprite_size("fx_poof")
		_sprite("fx_poof", 0 if mode_t < 0.12 else 1, Vector2(r.get_center().x - psz.x / 2.0, r.position.y + 6), false)
	_draw_bars(o)
	if mode == "deploy":
		_draw_deploy()
	if not live and is_instance_valid(follow):   # the screen's scanlines, going as the camera gets in
		var s := KitDesk.SW / glass.size.x
		var line := KitArt.alpha(KitArt.ink(), 0.10 * (1.0 - follow.zt()))
		for y in range(0, KitDesk.SH, 2):
			draw_rect(Rect2(glass.position.x, glass.position.y + y / s, glass.size.x, 1.0 / s), line)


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


func _tag(id: String) -> Array:
	match id:
		RUN:
			return ["LOCKED", "grey"] if runs_locked() else ["INFECTED", "red"]
		RUN_QUICK:
			return ["LOCKED", "grey"] if runs_locked() else ["QUICK", "gold"]
		TUTORIAL:
			return ["NEW", "gold"] if tutorial_due else ["CLEAN", "mint"]
		DEBUG:
			return ["SAFE", "cyan"]
		UPGRADES:
			return ["NEW", "gold"] if workshop_due and not tutorial_due else ["%d BYTES" % bytes, "cyan"]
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
	var bob := 1 if talking else 0
	draw_texture(_tex("sysop|%s" % face, func() -> KitBuf: return KitSysop.body(face, "", 3, 0, true, bob)), Vector2(6, fh - 54))
	if line != "":
		var lt := _txt(line, "gold" if line.begins_with("UNIT") or line.contains("LEAVE.") else "mint", 3)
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
	if mode == "desk" and hint:
		var ht := _txt("ARROWS + ENTER, OR CLICK A FOLDER.", "grey", 3)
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
