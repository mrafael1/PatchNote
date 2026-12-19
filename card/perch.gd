class_name Perch
extends Node2D
## M71a (PLAN 0.16): the mascot at the bottom-left of the view. It watches the run: worried when
## the player is hit, surprised then happy when a room is cleared (with one short line), thinking
## on the way into a room that still has enemies. Lines go round in order: no dice, nothing to replay.
## M116.1 (mockup v23, owner 2026-12-10 "build with default"): the mascot is SYSOP, a beige terminal
## (KitSysop) sitting on the frame's bottom edge (owner: no dock, a bit bigger); its origin is its
## base's centre, 1 px above that edge. Its lines type out on the
## console line in the bezel under the room: no bubble over the floor. While enemies live it says
## nothing (`fighting`): a line in the first OPEN_TIME s of a room shows, a later one waits
## (`waiting`, only the newest is kept) and is said when the room is clear; a "loud" room (a boss,
## the tutorial) still talks. In a fight the screen dims to narrow eyes; a hit shows a "!" badge.
## The recompile: the antenna is a reroll sign (gold and glowing when ready, dim in a fight, grey once
## used; the plate is gone), the base's drive takes the chip.

const CLEAR_LINES: Array[String] = ["CLEAN.", "ROOM SCRUBBED.", "NICE SWEEP.", "ONE LESS NEST.", "DOORS ARE LIT.", "THAT ONE WAS UGLY."]
const MOOD_TIME := 1.4
const BUBBLE_TIME := 2.6     ## a page shows at least this long
const HOLD_TIME := 1.8       ## M116.1: a page stays this long once typed
const TYPE_CPS := 40.0       ## M116.1: characters typed a second
const OPEN_TIME := 2.0       ## M116.1: a room's first seconds, when a line may show in a fight
const BUSY_TIME := 0.9       ## M116.1: the drive's recompile turn
const FACE_NAMES: Array[String] = ["happy", "thinking", "worried", "surprised"]

var mood := KitArt.BLOB_HAPPY
## Mobile (owner 2026-12-19): with the drawer out the terminal is drawn at stage_at (from the origin,
## its feet's middle) and stage_scale times its size: a target a finger finds. ZERO / 1 anywhere else.
var stage_at := Vector2.ZERO
var stage_scale := 1.0
var line := ""               ## the mascot's line: on the console, or waiting for the clear ("" = none)
var waiting := false         ## M116.1: `line` waits for the room to be clear
var fighting := false        ## M116.1: enemies live in this room
var loud := false            ## M116.1: this room talks through its fight (a boss, the tutorial)
var lines_said := 0
var _hop_at := -1000         ## M71b.2: msec, a module seated: one happy hop
var away := false            ## M71b: it hopped into the room with an offer (its spot is empty)
var console_w := 384         ## M116.1: the console line's width (art px), set by the game
var band_w := 432            ## M116.1: the bezel band's width (the room's)
var band_h := 15             ## M116.1: its height (to the frame's bottom)
var band_y := -14            ## M116.1: its top, from the origin (the room's bottom 9 px)
## M113.1: the recompiles per stage and those used (M116.1: the pips on the drive; max 0: none, the
## tutorial).
var recompile_max := 0:
	set(v):
		if v != recompile_max:
			recompile_max = v
			queue_redraw()
var recompile_used := 0:
	set(v):
		if v != recompile_used:
			recompile_used = v
			queue_redraw()
var recompile_now := true:   ## M116.1: a recompile could be used now (out of a fight)
	set(v):
		if v != recompile_now:
			recompile_now = v
			queue_redraw()
## M113: a module chip is held and the mascot can recompile it: 1 the drive's slot lights and it
## looks at the chip, 2 the chip is over it (amber screen, the cycle sign, the slot blinks); 0 none.
var lure := 0:
	set(v):
		if v != lure:
			lure = v
			queue_redraw()
var _mood_left := 0.0
var _bubble_left := 0.0      ## the time the line has left on the console (all its pages)
var _then_happy := false
var _tick := -1
var _room_t := 0.0
var _badge_left := 0.0
var _busy_left := 0.0
var _pages: Array[String] = []
var _page := 0
var _page_t := 0.0
## Polish (owner 2026-12-15): a new stage gave back a used reroll: "REROLL RESET" rises over the
## antenna for RESET_MS (msec clock; it starts at _reset_at, which may be a little ahead).
const RESET_MS := 1200
const RESET_WORD := "REROLL RESET"
var _reset_at := -100000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func on_hit() -> void:
	_mood(KitArt.BLOB_WORRIED, MOOD_TIME)
	_badge_left = MOOD_TIME


func on_room_entered(has_enemies: bool, p_loud := false) -> void:
	line = ""
	waiting = false
	_bubble_left = 0.0
	fighting = has_enemies
	loud = p_loud
	_room_t = 0.0
	if has_enemies:
		_mood(KitArt.BLOB_THINKING, MOOD_TIME)


## A module seated on the card: a happy hop.
func on_installed() -> void:
	_hop_at = Time.get_ticks_msec()
	_mood(KitArt.BLOB_HAPPY, 1.0)


## M116.1: a chip went into the drive: the sign turns, a pip goes out.
func on_recompiled() -> void:
	_busy_left = BUSY_TIME
	_mood(KitArt.BLOB_HAPPY, 1.0)


## Polish (owner 2026-12-15): the reroll used on the last stage is back: the pop over the antenna,
## `delay` seconds from now (after the arrival's wipe).
func on_reroll_reset(delay := 0.0) -> void:
	_reset_at = Time.get_ticks_msec() + roundi(delay * 1000.0)
	queue_redraw()


## Polish (owner 2026-12-15): true while the "REROLL RESET" pop shows (or waits to).
func reset_shown() -> bool:
	return Time.get_ticks_msec() - _reset_at < RESET_MS


func on_room_cleared() -> void:
	_mood(KitArt.BLOB_SURPRISED, 0.5)
	_then_happy = true
	var held := line if waiting else ""
	fighting = false
	waiting = false
	lines_said += 1
	_show(held if held != "" else CLEAR_LINES[(lines_said - 1) % CLEAR_LINES.size()])


## M116.1: the fight is over without the plain clear (a boss down): a waiting line is said now.
func on_fight_over() -> void:
	fighting = false
	if waiting:
		waiting = false
		_show(line)


## M71c: one short line (a locked door, the key card, the station). M116.1: on the console; in a
## fight, after the room's first seconds, it waits for the clear.
func say(s: String, m := -1) -> void:
	if m >= 0:
		_mood(m, MOOD_TIME)
	if fighting and not loud and _room_t > OPEN_TIME:
		line = s
		waiting = true
		_bubble_left = 0.0
		queue_redraw()
		return
	waiting = false
	_show(s)


## The line the console shows now ("" while it waits).
func spoken() -> String:
	return "" if waiting else line


func _show(s: String) -> void:
	line = s
	_pages = pages(s, console_w - KitSysop.TEXT_X * 2)
	_page = 0
	_page_t = 0.0
	_bubble_left = 0.0
	for p in _pages:
		_bubble_left += _page_time(p)
	queue_redraw()


## A line cut into pages that fit the console (word by word; a "\n" is a space here).
static func pages(s: String, max_w: int) -> Array[String]:
	var out: Array[String] = []
	var cur := ""
	for word in s.replace("\n", " ").split(" ", false):
		var next := word if cur == "" else cur + " " + word
		if cur != "" and KitArt.text_width(next) > max_w:
			out.append(cur)
			cur = word
		else:
			cur = next
	if cur != "":
		out.append(cur)
	return out


static func _page_time(p: String) -> float:
	return maxf(BUBBLE_TIME, p.length() / TYPE_CPS + HOLD_TIME)


func _mood(m: int, seconds: float) -> void:
	mood = m
	_mood_left = seconds
	_then_happy = false
	queue_redraw()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_room_t += delta
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0:
			mood = KitArt.BLOB_HAPPY
			if _then_happy:
				_then_happy = false
			queue_redraw()
	for v: StringName in [&"_badge_left", &"_busy_left"]:
		if float(get(v)) > 0.0:
			set(v, float(get(v)) - delta)
			queue_redraw()
	if line != "" and not waiting:
		if _pages.is_empty():   # set from outside (a test): show it as it is
			_show(line)
		_bubble_left -= delta
		_page_t += delta
		if _page_t >= _page_time(_pages[mini(_page, _pages.size() - 1)]):
			_page += 1
			_page_t = 0.0
			if _page >= _pages.size():
				line = ""
				_pages.clear()
		queue_redraw()
	if Time.get_ticks_msec() - _hop_at < 400 or lure > 0 or (recompile_max > 0 and sign_state() == 2) or reset_shown():   # Polish (owner 2026-12-15): the reset pop
		queue_redraw()
	var t := int(RunState.real_time() * 4.0)
	if t != _tick:
		_tick = t
		queue_redraw()


## M116.1: the antenna's reroll sign: 2 ready (gold, glowing), 1 one is left but not now (a fight:
## dim amber), 0 used this stage (dark grey).
func sign_state() -> int:
	if recompile_max - recompile_used <= 0:
		return 0
	return 2 if recompile_now else 1


func _state() -> String:
	if _busy_left > 0.0:
		return "busy"
	return ["", "held", "over"][clampi(lure, 0, 2)]


func _face(st: String, typing: bool) -> String:
	if st == "held":
		return "surprised"
	if _mood_left > 0.0 and mood != KitArt.BLOB_HAPPY:
		return FACE_NAMES[clampi(mood, 0, 3)]
	if typing:
		return "talk" if maxi(_tick, 0) % 2 == 1 else "happy"
	if fighting:
		return "combat"
	return "happy"


func _draw() -> void:
	var bw := band_w
	var bh := band_h
	var lw := console_w
	draw_texture(KitArt.tex_of("sysop_band|%d|%d|%d" % [bw, bh, lw], func() -> KitBuf: return KitSysop.band(bw, bh, lw)), Vector2(-16, band_y))
	var calm := SaveGame.reduce_flashing()
	var shown := spoken()
	var lcd := Vector2(KitSysop.LCD_X, band_y + KitSysop.LCD_Y)
	var typing := false
	if shown != "" and not _pages.is_empty():
		var page := _pages[mini(_page, _pages.size() - 1)]
		var n := mini(page.length(), int(_page_t * TYPE_CPS) + 1)
		typing = n < page.length()
		var tex := KitArt.tex_of("lcd|" + page, func() -> KitBuf: return KitArt.text_buf(page, KitArt.c("mint", 3)))
		var w := KitArt.text_width(page.substr(0, n)) + 1
		var at := lcd + Vector2(KitSysop.TEXT_X, KitSysop.TEXT_Y)
		draw_texture_rect_region(tex, Rect2(at, Vector2(w, tex.get_height())), Rect2(Vector2.ZERO, Vector2(w, tex.get_height())))
		if typing and (calm or maxi(_tick, 0) % 2 == 0):
			draw_rect(Rect2(at + Vector2(w + 1, 0), Vector2(4, 7)), KitArt.c("mint", 2))
	else:
		draw_texture(KitArt.tex_of("sysop_idle", func() -> KitBuf: return KitSysop.idle()), lcd + Vector2(5, 8))
	var on := shown != "" or not fighting
	draw_texture(KitArt.tex_of("sysop_led|%d" % int(on), func() -> KitBuf: return KitSysop.led(on)), lcd + Vector2(lw + 4, 3))
	if away:
		return
	# Mobile: beside the open drawer the terminal stands bigger (stage_at, stage_scale; the band stays).
	draw_set_transform(stage_at, 0.0, Vector2(stage_scale, stage_scale))
	var st := _state()
	var face := _face(st, typing)
	var f := maxi(_tick, 0) % 4
	var bob := 1 if not fighting and st == "" and f == 3 else 0
	var hop := (Time.get_ticks_msec() - _hop_at) / 350.0
	var lift := 0
	if hop >= 0.0 and hop < 1.0:
		lift = -roundi(sin(hop * PI) * 7.0)
	var n := maxi(0, recompile_max - recompile_used)
	var key := "sysop|%s|%s|%d|%d|%d|%d" % [face, st, mini(n, 1), f, int(calm), bob]
	var at := Vector2(-KitSysop.W / 2, 1 - KitSysop.H + lift)
	var gilded := recompile_max > 0 and sign_state() == 2
	if gilded:
		# M117.2 (owner: "mascot could be golden too when reroll is available"): a gold rim round the
		# whole terminal, breathing with the antenna's glow (steady under reduce_flashing).
		var ga := 0.85 if calm else 0.6 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 0.7)
		var rim := KitArt.tex_of("sysop_gold|" + key, func() -> KitBuf: return gold_rim(KitSysop.body(face, st, n, f, calm, bob)))
		draw_texture(rim, at - Vector2(2, 2), Color(1, 1, 1, ga))
	# M117.3 (owner 2026-12-13: "mascot is golden (texture) + glow"): its case is gold too.
	draw_texture(KitArt.tex_of(("sysop_golden|" if gilded else "") + key, func() -> KitBuf:
		var body := KitSysop.body(face, st, n, f, calm, bob)
		return golden(body) if gilded else body), at)
	# M116.1 (owner, mockup v28): the antenna is the reroll sign; it glows while one is ready.
	var top := at + Vector2(KitSysop.SIGN_X, bob - KitSysop.SIGN_TOP)
	if recompile_max <= 0:
		draw_texture(KitArt.tex_of("sysop_cap", func() -> KitBuf: return KitSysop.cap()), at + Vector2(16, bob))
	else:
		var ss := sign_state()
		if ss == 2:
			var a := 0.4 if calm else 0.32 + 0.2 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 0.7)
			draw_texture(KitArt.tex_of("sysop_glow", func() -> KitBuf: return KitSysop.glow(1.0)), top + Vector2(-4, -3), Color(1, 1, 1, a))
		var glint := ss == 2 and not calm and f == 3
		draw_texture(KitArt.tex_of("sysop_sign|%d|%d" % [ss, int(glint)], func() -> KitBuf: return KitSysop.sign(ss, glint)), top)
	if lure > 0:   # M116.1: a chip in hand: an arrow over it says "drop it here"
		var over := lure == 2
		var dip := 0 if calm else roundi(sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.6) * 1.5)
		draw_texture(KitArt.tex_of("sysop_arrow|%d" % int(over), func() -> KitBuf: return KitSysop.arrow(over)),
				Vector2(-4, top.y - 11 + dip))
	if _badge_left > 0.0:
		draw_texture(KitArt.tex_of("sysop_badge|!", func() -> KitBuf: return KitSysop.badge("!")), Vector2(-KitSysop.W / 2 - 9, 5 - KitSysop.H + lift))
	_draw_reset(top.y, calm)


## Polish (owner 2026-12-15): "REROLL RESET" in gold over the antenna: it rises 6 px and fades out
## over its last 30%. Under reduce_flashing it stands still at full alpha and is gone at the end.
func _draw_reset(top_y: float, calm: bool) -> void:
	var a := Time.get_ticks_msec() - _reset_at
	if a < 0 or a >= RESET_MS:
		return
	var u := float(a) / RESET_MS
	var word := KitArt.tex_of("sysop_reset", func() -> KitBuf:
		return KitArt.text_buf(RESET_WORD, KitArt.c("gold", 4), false, null, KitArt.c("orange", 1)).outlined(KitArt.ink()))
	var rise := 0.0 if calm else roundf(u * 6.0)
	var fade := 1.0 if calm else clampf((1.0 - u) / 0.3, 0.0, 1.0)
	draw_texture(word, Vector2(-roundf(word.get_width() / 2.0), top_y - word.get_height() - 2.0 - rise), Color(1, 1, 1, fade))


## M117.3: the terminal's beige case in the gold ramp, step for step (its screen, face and ink stay).
static func golden(body: KitBuf) -> KitBuf:
	var gold := KitArt.ramp("gold")
	var map := {}
	for i in 5:
		map[KitSysop.beige(i).to_html(false)] = gold[i]
	return body.mapped(func(c: Color, _x: int, _y: int) -> Color: return map.get(c.to_html(false), c))


## M117.2: a body's silhouette as a two-pixel gold rim (bright inside, soft outside), 4 px wider and
## taller than the body (drawn 2 px up and left of it).
static func gold_rim(body: KitBuf) -> KitBuf:
	var gold := KitArt.ramp("gold")
	var inner := body.outlined(gold[4])
	var outer := inner.outlined(gold[2])
	return outer
