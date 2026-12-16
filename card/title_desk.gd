class_name TitleDesk
extends Node2D
## M122.1 (mockup v33, "night desk"): the start screen's scene, alive. CardTitle owns the menu (rows,
## keys, QUIT, PLAY) and feeds this node its state; this node draws KitDesk's layers and moves them.
## - Parallax: the mouse slides the wall up to 3 px one way and the desk things 2 px the other
##   (whole px, eased; only while the menu is up). Polish (owner 2026-12-15): the wall and its
##   things (the poster too) slide. Polish (owner 2026-12-16): the desk top and the things on it
##   slide together the other way, PAR_DESK (6 px across), their click boxes with them; the monitor stays.
## - M117.5 (owner: "the computer should show the current OS, it'll help for the transition"): the
##   screen shows the hub's desktop (a still CardHub on the glass, where PLAY's push lands), so the
##   push only takes the menu away; SHUT DOWN's pull out hands the hub's desktop back to it.
## - A click on the mug rattles it and puffs steam; on the WANTED poster it swings from its pin; on
##   the beetle or the one-eyed bug they hop. Every key pressed pushes a key on the desk keyboard.
## - M118: the sticky note on the monitor's side is WHAT'S NEW's: it lights under the pointer, a
##   click on it opens the card (CardTitle), and it wiggles when the card flies back into it.
## - The screen lights the desk in three hard bands (added, a slow stepped pulse).
## - PLAY (`mode` "play"): the veil and the menu fade in hard steps, the picture brightens and the
##   camera goes into the screen (this node's transform, eased over `play_time`).
## Drawn in three: `_back` (the wall, the desk, the monitor) and `desktop` behind this node, then
## this node (the veil, the menu, the glass, the desk things), then the glow.
## - QUIT (`mode` "off"): the picture squashes to a line, then a dot; the room goes dark.
## reduce_flashing (`calm`): no pulse, no brightening, no shimmer band, the LED steady.
## No RNG: the steam and the fidgets draw from KitArt.hash3 over a counter.

const PAR_WALL := Vector2(3, 1)          ## the wall's slide at the frame's edge, px
const PAR_DESK := Vector2(-6, -1)        ## the desk and its things' (Polish 2026-12-16: back on, the desk top too; was -2, -1)
const KEY_DOWN_TIME := 0.12
const HOP_TIME := 0.36
const BANDS := [[170, 50, 0.45], [130, 34, 0.5], [90, 18, 1.0]]   ## half width, height, strength
const BUGS: Array[String] = ["beetle", "spy"]
## The desk keyboard's rows, by physical key (KitDesk.keys ids "row_col").
const ROWS := [
	[KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL, KEY_BACKSPACE],
	[KEY_TAB, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_ENTER],
	[KEY_CAPSLOCK, KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_BACKSLASH],
	[KEY_SHIFT, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M, KEY_COMMA, KEY_PERIOD, KEY_SLASH],
	[KEY_CTRL, KEY_META, KEY_ALT],
]
const SPECIAL := {KEY_SPACE: "space", KEY_KP_ENTER: "1_13", KEY_UP: "p_3_1", KEY_LEFT: "p_4_0", KEY_DOWN: "p_4_1", KEY_RIGHT: "p_4_2"}

var frame := Vector2i(KitDesk.FW, KitDesk.FH)
var calm := false
## The title's state, fed each tick.
var mode := "menu"                       ## menu | play | off
var mode_t := 0.0                        ## seconds in `mode`
var play_time := 1.5
var off_time := 0.5
## Polish (owner 2026-12-15, easter egg): the monitor's power button. A click turns the screen off (QUIT's
## squash, no dark room); a second click, or NAP_TIME later, boots it again (the squash backwards).
const POWER := Rect2(399, 199, 12, 12)   ## the power button (scene px, the monitor lifted 6 px), grown
const NAP_TIME := 4.5
const NAP_SQUASH := 0.45                 ## the squash, both ways
var nap := -1.0                          ## seconds since the button turned the screen off (-1: on)
var wake := -1.0                         ## seconds into the boot (-1: none)
var sel := 0
var caps: Array = []
var version := ""
var foot := ""

var t := 0.0
var mouse := Vector2.ZERO                ## the pointer over the frame, -1..1
var pm := Vector2.ZERO                   ## its eased copy (the parallax)
var poster_a := 0.0                      ## the poster's swing, radians
var poster_va := 0.0
var mug_shake := 0.0
var note_hover := false                  ## M118: the pointer is on the sticky note
var note_bump := 0.0                     ## M118: the note's wiggle left, seconds
const NOTE_BUMP := 0.4
var hop := {"beetle": 0.0, "spy": 0.0}
var fidget := {"beetle": 0.0, "spy": 0.0}
var steam: Array[Dictionary] = []
var pressed := {}                        ## key id -> the time it comes back up
var keys := {}                           ## key id -> {id, x, y, w}
var _steam_t := 0.0
var _n := 0
var _glow: Node2D
var _back: Node2D
## M117.5: the hub's desktop on the screen (a still CardHub: no input, no line), laid where the hub
## on the glass goes (CardHub.on_glass); the hub picks it up on PLAY (CardHub.mirror).
var desktop: CardHub


func _init() -> void:
	for k: Dictionary in KitDesk.keys():
		keys[String(k.id)] = k


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_back = Node2D.new()
	_back.name = "Back"
	_back.show_behind_parent = true
	_back.draw.connect(_draw_back)
	add_child(_back)
	desktop = CardHub.new()
	desktop.name = "Desktop"
	desktop.frame = frame
	desktop.live = false
	desktop.hint = false   # the menu has its own
	desktop.show_behind_parent = true
	desktop.transform = CardHub.on_glass(frame)
	desktop.glass = CardHub.glass_of(frame)
	desktop.tutorial_due = CardProfile.tutorial_due()
	desktop.intro_due = CardProfile.intro_due()   # M139: a fresh save's screen shows the clean desktop
	desktop.run_due = CardProfile.hub_locked()   # M146: the robot waits by RUN 1-4 until a first run ends
	var at := desktop.stand(desktop.first_sel())
	desktop.bot.x = at.x
	desktop.bot.y = at.y
	add_child(desktop)
	_feed_desktop()
	_glow = Node2D.new()
	_glow.name = "Glow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


## A number in [a, b) from the counter (no RNG: presentation only).
func _rnd(a: float, b: float) -> float:
	_n += 1
	return a + float(KitArt.hash3(_n, 41, 7) % 10000) / 10000.0 * (b - a)


# --- the tick ----------------------------------------------------------------------------------

func step(dt: float) -> void:
	t += dt
	if nap >= 0.0:
		nap += dt
		if nap >= NAP_TIME or mode != "menu":
			power()
	elif wake >= 0.0:
		wake += dt
		if wake >= NAP_SQUASH:
			wake = -1.0
	var par := mouse if mode == "menu" else Vector2.ZERO
	pm += (par - pm) * minf(1.0, dt * 6.0)
	_feed_desktop()
	poster_va += (-poster_a * 40.0 - poster_va * 2.2) * dt
	poster_a += poster_va * dt
	mug_shake = maxf(0.0, mug_shake - dt)
	note_bump = maxf(0.0, note_bump - dt)
	for b: String in BUGS:
		hop[b] = maxf(0.0, float(hop[b]) - dt)
		if float(fidget[b]) > 0.0:
			fidget[b] = float(fidget[b]) - dt
		elif _rnd(0.0, 1.0) < dt / 5.0:
			fidget[b] = 0.8
	_steam_t -= dt
	if _steam_t <= 0.0:
		_steam_t = 0.32
		_puff(KitDesk.MUG.x + 6 + _rnd(0.0, 14.0), KitDesk.MUG.y + 1, _rnd(1.6, 2.6))
	for i in range(steam.size() - 1, -1, -1):
		var p := steam[i]
		p.life = float(p.life) + dt
		p.y = float(p.y) - 7.0 * dt
		if float(p.life) > float(p.max):
			steam.remove_at(i)
	for id: String in pressed.keys():
		if float(pressed[id]) < t:
			pressed.erase(id)
	_camera()
	queue_redraw()
	if _back != null:
		_back.queue_redraw()
	if _glow != null:
		_glow.queue_redraw()


## M117.5: the desktop on the screen follows the title: dark when QUIT turns it off, the build line,
## reduce_flashing; back on the menu, its robot goes home to RUN (after SHUT DOWN left it on the tray;
## M146: RUN 1-4 while the first run is due, CardHub.first_sel).
func _feed_desktop() -> void:
	if desktop == null:
		return
	desktop.visible = mode != "off" and not dark()
	desktop.calm = calm
	desktop.version = version
	if mode == "menu" and desktop.sel != desktop.first_sel():
		desktop.sel = desktop.first_sel()
		desktop.mode = "desk"


## Polish (owner 2026-12-15): the screen is off by its power button, or still booting back.
func dark() -> bool:
	return nap >= 0.0 or wake >= 0.0


## The power button: off, or back on.
func power() -> void:
	if nap >= 0.0:
		nap = -1.0
		wake = -1.0 if calm else 0.0
	elif wake < 0.0 and mode == "menu":
		nap = 0.0


func _puff(x: float, y: float, life: float) -> void:
	steam.append({"x": x, "y": y, "life": 0.0, "max": life, "ph": _rnd(0.0, 6.0)})


static func ease_io(x: float) -> float:
	return 4.0 * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0


## PLAY's progress (0..1) and the camera's (eased).
func fade() -> float:
	return clampf(mode_t / play_time, 0.0, 1.0) if mode == "play" else 0.0


func zt() -> float:
	return ease_io(fade())


const CAM_W := 252.0   ## M123: scene px across the frame once PLAY's camera is in (the hub fills them)


## The camera: into the screen's centre on PLAY, until CAM_W px of the scene fill the frame's width.
func _camera() -> void:
	var f := Vector2(frame)
	var z_t := zt()
	var sc := Vector2(KitDesk.screen_at(frame)) + Vector2(KitDesk.SW, KitDesk.SH) / 2.0
	var z := 1.0 + (f.x / CAM_W - 1.0) * z_t
	var c := f / 2.0 + (sc - f / 2.0) * z_t
	scale = Vector2(z, z)
	position = f / 2.0 - c * z


static func step4(a: float) -> float:
	return roundf(clampf(a, 0.0, 1.0) * 4.0) / 4.0


# --- input -------------------------------------------------------------------------------------

func set_mouse(at: Vector2) -> void:
	var on := note_rect().grow(2.0).has_point(at)
	if on != note_hover:
		note_hover = on
		if _back != null:
			_back.queue_redraw()
	mouse = (at / Vector2(frame) * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)


## A click on a desk thing (frame px): true when one was hit.
func click(at: Vector2) -> bool:
	var p := at - Vector2(KitDesk.offset(frame))
	if POWER.has_point(p):
		power()   # Polish (owner 2026-12-15): the easter egg
		return true
	# Polish (owner 2026-12-15): the poster slides with the wall, so its box does too; (2026-12-16) the
	# desk things slide again, so theirs follow _desk_shift().
	var pw := p - _wall_shift()
	var pd := p - _desk_shift()
	if Rect2(Vector2(KitDesk.POSTER), Vector2(KitDesk.POSTER_SIZE)).has_point(pw):
		poster_va += (1.0 if pw.x < KitDesk.POSTER.x + 35 else -1.0) * 1.1
		Sound.ui(&"desk_poster")   # M140
		return true
	if Rect2(Vector2(KitDesk.MUG) - Vector2(2, 12), Vector2(42, 44)).has_point(pd):
		mug_shake = 0.35
		Sound.ui(&"desk_mug")   # M140
		for i in 7:
			_puff(KitDesk.MUG.x + 5 + _rnd(0.0, 16.0), KitDesk.MUG.y - _rnd(0.0, 6.0), _rnd(1.2, 2.4))
		return true
	if Rect2(Vector2(KitDesk.BEETLE) - Vector2(2, 2), Vector2(24, 20)).has_point(pd):
		hop["beetle"] = HOP_TIME
		Sound.ui(&"desk_bug")   # M140
		return true
	if Rect2(Vector2(KitDesk.SPY) - Vector2(2, 2), Vector2(22, 23)).has_point(pd):
		hop["spy"] = HOP_TIME
		Sound.ui(&"desk_bug", 1.2)   # M140
		return true
	return false


## The desk key a physical key pushes (one at random, by the counter, for a key it lacks).
func key_id(code: Key) -> String:
	if SPECIAL.has(code):
		return String(SPECIAL[code])
	for r in ROWS.size():
		var i: int = (ROWS[r] as Array).find(code)
		if i >= 0 and keys.has("%d_%d" % [r, i]):
			return "%d_%d" % [r, i]
	var ids := keys.keys()
	return String(ids[int(_rnd(0.0, float(ids.size()))) % ids.size()])


func press(code: Key) -> void:
	pressed[key_id(code)] = t + KEY_DOWN_TIME
	Sound.ui(&"desk_key")   # M140


# --- the picture -------------------------------------------------------------------------------

static func _tex(key: String, make: Callable) -> Texture2D:
	return KitArt.tex_of("tdesk|" + key, make)


func _wall_shift() -> Vector2:
	return (pm * PAR_WALL).round()


func _desk_shift() -> Vector2:
	return (pm * PAR_DESK).round()


## Layer 0: the wall, its things, the poster swinging from its pin (a hard shear, row by row); layer
## 1: the desk and the monitor (behind this node, then the desktop on the screen).
func _draw_back() -> void:
	var fr := frame
	var o := Vector2(KitDesk.offset(fr))
	var w := _wall_shift()
	# Polish (owner 2026-12-15: "items on wall should still move with parallax"): the wall, its things
	# and the poster slide together; click() offsets the poster's box by the same _wall_shift().
	_back.draw_texture(_tex("wall|%d|%d" % [fr.x, fr.y], func() -> KitBuf: return KitDesk.wall_bg(fr)), Vector2(-KitDesk.WM, -KitDesk.WT) + w)
	_back.draw_texture(_tex("objs", func() -> KitBuf: return KitDesk.wall_objs()), o + w)
	var pt := _tex("poster", func() -> KitBuf: return KitDesk.poster())
	var pp := o + Vector2(KitDesk.POSTER) + w
	if absf(poster_a) < 0.004:
		_back.draw_texture(pt, pp)
	else:
		var sw := sin(poster_a)
		for y in KitDesk.POSTER_SIZE.y:
			var dx := roundf(sw * maxf(0.0, y - 2.0))
			_back.draw_texture_rect_region(pt, Rect2(pp + Vector2(dx, y), Vector2(KitDesk.POSTER_SIZE.x, 1)), Rect2(0, y, KitDesk.POSTER_SIZE.x, 1))
	# Polish (owner 2026-12-16: "parallax should move the table & items on it"): the desk top slides
	# with the things on it (_draw's props); the monitor and its shadow stay.
	_back.draw_texture(_tex("desk|%d|%d" % [fr.x, fr.y], func() -> KitBuf: return KitDesk.desk(fr)), Vector2(-KitDesk.DM, 0) + _desk_shift())
	_back.draw_texture(_tex("monitor|%d|%d" % [fr.x, fr.y], func() -> KitBuf: return KitDesk.monitor_layer(fr)), Vector2.ZERO)
	var lit := note_hover and mode == "menu"
	_back.draw_texture(_tex("note|%s" % lit, func() -> KitBuf: return KitDesk.note(lit)), note_rect().position)


## M118: the sticky note's box in the frame: on the monitor's case (still, as the monitor is), over
## the case's border; it hops while it wiggles.
func note_rect() -> Rect2:
	var up := 0.0
	if note_bump > 0.0 and not calm:
		up = roundf(sin((1.0 - note_bump / NOTE_BUMP) * PI * 3.0) * 2.0 * note_bump / NOTE_BUMP)
	return Rect2(Vector2(KitDesk.offset(frame)) + Vector2(KitDesk.NOTE) - Vector2(0, up), Vector2(KitDesk.NOTE_SIZE))


## M118: WHAT'S NEW landed back in the note.
func bump_note() -> void:
	note_bump = NOTE_BUMP


func _draw() -> void:
	var fr := frame
	var o := Vector2(KitDesk.offset(fr))
	# Polish (owner 2026-12-16: "add parallax again on first plan, I wanna see something"): the desk
	# things slide again, against the wall, wider than before; click() follows them.
	var p := _desk_shift()
	# Layer 1, over the desktop: the picture's veil and menu (or QUIT's squash), the glass, the LED.
	var s := Vector2(KitDesk.screen_at(fr))
	if mode == "off":
		_draw_off(s, mode_t / (off_time * 0.9))
	elif nap >= 0.0:
		_draw_off(s, 1.0 if calm else nap / NAP_SQUASH)
	elif wake >= 0.0:
		_draw_off(s, 1.0 - wake / NAP_SQUASH)
	else:
		_draw_screen(s)
	var ga := 1.0 - step4(zt() * 1.5)
	if ga > 0.0:
		draw_texture(_tex("glass", func() -> KitBuf: return KitDesk.glass()), s, Color(1, 1, 1, ga))
	if mode == "off" or nap >= 0.0 or (not calm and int(t * 1.25) % 4 == 3):
		draw_rect(Rect2(o + Vector2(KitDesk.LED), Vector2(5, 5)), KitDesk.led_off())
	# Layer 2: the desk things, the mug, its steam, the desk bugs, the keys pressed.
	draw_texture(_tex("props", func() -> KitBuf: return KitDesk.props()), o + p)
	var shake := roundf(sin(mug_shake * 60.0)) if mug_shake > 0.0 else 0.0
	draw_texture(_tex("mug", func() -> KitBuf: return KitDesk.mug()), o + Vector2(KitDesk.MUG) + p + Vector2(shake, 0))
	draw_texture(_tex("coaster_front", func() -> KitBuf: return KitDesk.coaster_front()), o + Vector2(KitDesk.COASTER_FRONT) + p)
	var sc := KitDesk.steam_cols()
	for q: Dictionary in steam:
		var life := float(q.life) / float(q.max)
		var al := 1.0 if life < 0.6 else (0.6 if life < 0.85 else 0.3)
		var at := o + p + Vector2(roundf(float(q.x) + sin(float(q.life) * 2.2 + float(q.ph)) * 2.0), roundf(float(q.y)))
		draw_rect(Rect2(at, Vector2.ONE), KitArt.alpha(sc[0], al))
		draw_rect(Rect2(at + Vector2.RIGHT, Vector2.ONE), KitArt.alpha(sc[1], al))
	for b: String in BUGS:
		var h := float(hop[b])
		var up := roundf(sin(h / HOP_TIME * PI) * 7.0) if h > 0.0 else 0.0
		var f := 2 if h > 0.0 else (int(float(fidget[b]) * 6.0) % 2 if float(fidget[b]) > 0.0 else 0)
		var flip := b == "spy"
		var at := Vector2(KitDesk.BEETLE if b == "beetle" else KitDesk.SPY)
		draw_texture(_tex("bug|%s|%d" % [b, f], func() -> KitBuf: return KitDesk.desk_bug(b, f, flip)), o + at + p - Vector2(0, up))
	var kc := KitDesk.key_cols()
	for id: String in pressed:
		var k: Dictionary = keys[id]
		var kp := o + p + Vector2(int(k.x), int(k.y))
		draw_rect(Rect2(kp, Vector2(int(k.w), 4)), kc[0])
		draw_rect(Rect2(kp + Vector2(0, 1), Vector2(int(k.w), 3)), kc[1])
	# QUIT at night: the only light is gone.
	if mode == "off" and mode_t > 0.3:
		draw_rect(Rect2(-Vector2(KitDesk.WM, KitDesk.WT), Vector2(fr) + Vector2(KitDesk.WM, KitDesk.WT) * 2.0), KitArt.alpha(KitArt.ink(), 0.6))


## The picture over the desktop (M117.5: the hub's, `desktop`, drawn behind): the veil, the menu,
## the scanlines.
func _draw_screen(s: Vector2) -> void:
	var fd := fade()
	var screen := Rect2(s, Vector2(KitDesk.SW, KitDesk.SH))
	draw_rect(screen, KitArt.alpha(KitArt.ink(), KitDesk.VEIL * step4(1.0 - fd * 1.4)))
	var ma := step4(1.0 - fd * 2.2)
	if ma > 0.0:
		var c := caps
		var v := version
		var ft := foot
		var cur := sel
		draw_texture(KitArt.tex_of("tdesk|menu|%d|%s|%s|%s" % [cur, ",".join(c), v, ft], func() -> KitBuf:
			return KitDesk.menu(cur, c, v, ft)), s, Color(1, 1, 1, ma))
	var line := KitArt.alpha(KitArt.ink(), 0.10)
	for y in range(0, KitDesk.SH, 2):
		draw_rect(Rect2(s.x, s.y + y, KitDesk.SW, 1), line)
	if not calm:   # the phosphor shimmer: one slow band
		var by := int(t * 22.0) % (KitDesk.SH + 40) - 20
		var r := Rect2(s.x, s.y + by, KitDesk.SW, 8).intersection(screen)
		if r.has_area():
			draw_rect(r, Color(1, 1, 1, 0.035))


## QUIT: the picture squashes to a line, the line shrinks to a dot, the dot dies.
## `q`: 0 (the full picture) .. 1 (gone).
func _draw_off(s: Vector2, q: float) -> void:
	if q >= 1.0 or q < 0.0:
		return
	var hh := maxf(2.0, roundf(KitDesk.SH * (1.0 - q / 0.6))) if q < 0.6 else 2.0
	var ww := float(KitDesk.SW) if q < 0.6 else maxf(2.0, roundf(KitDesk.SW * (1.0 - (q - 0.6) / 0.4)))
	draw_rect(Rect2(s + Vector2(roundf((KitDesk.SW - ww) / 2.0), roundf((KitDesk.SH - hh) / 2.0)), Vector2(ww, hh)), Color.WHITE)


## Added light: the screen's three bands on the desk (a slow stepped pulse) and PLAY's brightening.
func _draw_glow() -> void:
	if mode == "off" or dark():
		return
	var o := Vector2(KitDesk.offset(frame))
	var fd := fade()
	var pulse := 0.0 if calm else roundf((0.5 + 0.5 * sin(t * 1.6)) * 3.0) / 3.0
	var a := (0.05 + 0.035 * pulse) * (1.0 + (0.0 if calm else 1.5 * sin(minf(1.0, fd) * PI)))
	for bd: Array in BANDS:
		var half: float = bd[0]
		_glow.draw_rect(Rect2(o + Vector2(267.0 - half, KitDesk.DESK), Vector2(half * 2.0, float(bd[1]))), KitDesk.glow_col(a * float(bd[2])))
	if fd > 0.0 and not calm:
		_glow.draw_rect(Rect2(Vector2(KitDesk.screen_at(frame)), Vector2(KitDesk.SW, KitDesk.SH)),
				KitDesk.brighten_col(0.22 * sin(minf(1.0, fd * 1.6) * PI)))
