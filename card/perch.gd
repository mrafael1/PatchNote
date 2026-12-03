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
	if Time.get_ticks_msec() - _hop_at < 400:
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
	if line != "":
		var said := line
		var b := KitArt.tex_of("bubble|" + said, func() -> KitBuf: return KitProps.bubble(said, 8, 8))
		draw_texture(b, Vector2(6, -size.y - b.get_height() + 6))
