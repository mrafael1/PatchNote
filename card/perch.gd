class_name Perch
extends Node2D
## M71a (PLAN 0.16): the mascot on its ledge at the bottom-left of the view (art px; its origin
## is the ledge's top centre). It watches the run: worried when the player is hit, surprised
## then happy when a room is cleared (with one short line in a bubble), thinking on the way
## into a room that still has enemies. Lines go round in order: no dice, nothing to replay.

const CLEAR_LINES: Array[String] = ["CLEAN.", "ROOM SCRUBBED.", "NICE SWEEP.", "ONE LESS NEST.", "DOORS ARE LIT.", "THAT ONE WAS UGLY."]
const MOOD_TIME := 1.4
const BUBBLE_TIME := 2.6

var mood := KitArt.BLOB_HAPPY
var line := ""               ## the bubble's line ("" = no bubble)
var lines_said := 0
var _hop_at := -1000         ## M71b.2: msec, a module seated: one happy hop
var away := false            ## M71b: it hopped into the room with an offer (the ledge is empty)
## M113.1: the recompile plate by the mascot: a cycle glyph and "used/max", gold while one is
## left, grey once they are spent (max 0: no plate, the tutorial).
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
const PLATE_AT := Vector2(13, -10)   ## the plate's top-left (art px from the ledge's top centre)
## M113: a module chip is held and the mascot can recompile it: 1 a dim gold frame round it, 2 the
## chip is over it (a bright frame, blinking unless reduce_flashing); 0 none.
var lure := 0:
	set(v):
		if v != lure:
			lure = v
			queue_redraw()
var _mood_left := 0.0
var _bubble_left := 0.0
var _then_happy := false
var _tick := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func on_hit() -> void:
	_mood(KitArt.BLOB_WORRIED, MOOD_TIME)


func on_room_entered(has_enemies: bool) -> void:
	line = ""
	_bubble_left = 0.0
	if has_enemies:
		_mood(KitArt.BLOB_THINKING, MOOD_TIME)


## A module seated on the card: a happy hop.
func on_installed() -> void:
	_hop_at = Time.get_ticks_msec()
	_mood(KitArt.BLOB_HAPPY, 1.0)


func on_room_cleared() -> void:
	_mood(KitArt.BLOB_SURPRISED, 0.5)
	_then_happy = true
	line = CLEAR_LINES[lines_said % CLEAR_LINES.size()]
	lines_said += 1
	_bubble_left = BUBBLE_TIME


## M71c: one short line in the bubble (a locked door, the key card, the station).
func say(s: String, m := -1) -> void:
	line = s
	_bubble_left = BUBBLE_TIME
	if m >= 0:
		_mood(m, MOOD_TIME)
	queue_redraw()


func _mood(m: int, seconds: float) -> void:
	mood = m
	_mood_left = seconds
	_then_happy = false
	queue_redraw()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0:
			mood = KitArt.BLOB_HAPPY
			if _then_happy:
				_then_happy = false
			queue_redraw()
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			line = ""
			queue_redraw()
	if Time.get_ticks_msec() - _hop_at < 400 or lure == 2:
		queue_redraw()
	var t := int(RunState.real_time() * 4.0)
	if t != _tick:
		_tick = t
		queue_redraw()


func _draw() -> void:
	var ledge := KitArt.tex_of("ledge", func() -> KitBuf: return KitTower.ledge())
	draw_texture(ledge, Vector2(-14, 0))
	if away:
		return
	var blob := KitArt.tex("blob", mood)
	var size := blob.get_size()
	var bob := 1 if (maxi(_tick, 0) % 4) == 3 else 0
	var hop := (Time.get_ticks_msec() - _hop_at) / 350.0
	if hop >= 0.0 and hop < 1.0:
		bob = -roundi(sin(hop * PI) * 7.0)
	draw_texture(blob, Vector2(-roundf(size.x / 2.0), -size.y + 1 + bob))
	if lure > 0:
		var on := lure == 2 and (SaveGame.reduce_flashing() or (Time.get_ticks_msec() / 160) % 2 == 0)
		var frame := Rect2(-roundf(size.x / 2.0) - 3.5, -size.y - 2.5 + bob, size.x + 6.0, size.y + 4.0)
		draw_rect(frame.grow(1.0), KitArt.ink(), false, 1.0)
		draw_rect(frame, KitArt.c("gold", 4 if on else 2), false, 1.0)
	if recompile_max > 0:
		var u := recompile_used
		var mx := recompile_max
		draw_texture(KitArt.tex_of("recompile_plate|%d|%d" % [u, mx], func() -> KitBuf: return plate(u, mx)), PLATE_AT)
	if line != "":
		var said := line
		var b := KitArt.tex_of("bubble|" + said, func() -> KitBuf: return KitProps.bubble(said, 8, 8))
		draw_texture(b, Vector2(6, -size.y - b.get_height() + 6))


## M113.1: the recompile plate (ink, a dark window, a 1 px rim): a cycle arrow, then "used/max" in
## LCD digits. Gold while a recompile is left, grey once they are spent.
static func plate(used: int, mx: int) -> KitBuf:
	var nums := "%d" % used
	var tail := "%d" % mx
	var w := 2 + 5 + 2 + nums.length() * 4 - 1 + 1 + 3 + 1 + tail.length() * 4 - 1 + 2
	var g := KitBuf.new(w, 9)
	var left := used < mx
	var tones: Array = KitArt.ramp("gold") if left else KitArt.ramp("grey")
	g.rect(1, 0, w - 2, 9, KitArt.ink()).rect(0, 1, w, 7, KitArt.ink())
	g.rect(1, 1, w - 2, 7, tones[1]).rect(2, 2, w - 4, 5, KitArt.c("ink", 1))
	g.grid([".##.#", "#..##", "#....", "#...#", ".###."], {"#": tones[4] if left else tones[2]}, 2, 2)
	var x := 9
	var col: Color = tones[3] if left else tones[2]
	KitArt.digits(g, nums, x, 2, col)
	x += nums.length() * 4
	for i in 3:   # the slash, bottom-left to top-right
		g.put(x + i, 6 - i * 2, col).put(x + i, 5 - i * 2, col)
	KitArt.digits(g, tail, x + 4, 2, col)
	return g
