class_name DoorGate
extends ExitGate
## M68 (PLAN 0.12, Doors with rewards): one door in a room's right wall, or the prize in a room's
## middle (`prize`). A door has a sign (the reward's icon, its name, its risk in skulls) and, with the
## player close, a peek of the room behind it (its enemies as dots, its prize). Walking into the
## doorway is the pick: ExitGate's `reached`, on a physics tick. A prize is taken the same way.
## The DoorRoad owns the rules; this node is the place and the drawing. It reads no RNG.

const PEEK_TILES := 6.0     ## the player this close sees the room behind the door
const PRIZE_REACH := 0.7    ## tiles: walking on a prize takes it
const ROLES := {&"heal": &"hit", &"genre": &"card_bar", &"guarded": &"lock", &"hard": &"danger"}

var kind: StringName = &"genre"
var title := ""             ## the sign's name ("PACK", "ELITE · RARE PACK")
var note := ""              ## a prize's second line ("+30% damage")
var risk := 1               ## skulls on the sign
var prize := false
var fight: Array = []       ## the room behind: [[archetype, count, big], ...] (the peek)


func _ready() -> void:
	super()
	if prize:
		reach_tiles = PRIZE_REACH


## The colour of reward `k`.
static func color_of(k: StringName) -> Color:
	return Palette.color(ROLES.get(k, &"pickup"))


## Reward `k`'s icon, centred on `at`, about `u` px across: a heart (heal), a card (the genre's
## prize), a padlock (guarded), a horned head (the hard door).
static func draw_icon(ci: CanvasItem, k: StringName, at: Vector2, u: float) -> void:
	var c := color_of(k)
	var ink := Color(Palette.color(&"outline"), 0.9)
	match k:
		&"heal":
			ci.draw_circle(at + Vector2(-0.22, -0.12) * u, 0.27 * u, c)
			ci.draw_circle(at + Vector2(0.22, -0.12) * u, 0.27 * u, c)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.47, 0.0) * u, at + Vector2(0.47, 0.0) * u,
					at + Vector2(0.0, 0.5) * u]), c)
		&"guarded":
			ci.draw_arc(at + Vector2(0, -0.12) * u, 0.24 * u, PI, TAU, 12, c, maxf(2.0, 0.12 * u))
			ci.draw_rect(Rect2(at + Vector2(-0.36, -0.1) * u, Vector2(0.72, 0.55) * u), c)
			ci.draw_rect(Rect2(at + Vector2(-0.06, 0.06) * u, Vector2(0.12, 0.22) * u), ink)
		&"hard":
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.45, -0.5) * u, at + Vector2(-0.2, -0.2) * u,
					at + Vector2(-0.42, -0.1) * u]), c)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0.45, -0.5) * u, at + Vector2(0.2, -0.2) * u,
					at + Vector2(0.42, -0.1) * u]), c)
			ci.draw_circle(at, 0.36 * u, c)
			ci.draw_rect(Rect2(at + Vector2(-0.2, 0.2) * u, Vector2(0.4, 0.26) * u), c)
			ci.draw_circle(at + Vector2(-0.14, -0.04) * u, 0.08 * u, ink)
			ci.draw_circle(at + Vector2(0.14, -0.04) * u, 0.08 * u, ink)
		_:
			ci.draw_rect(Rect2(at + Vector2(-0.3, -0.42) * u, Vector2(0.6, 0.84) * u), c)
			ci.draw_rect(Rect2(at + Vector2(-0.3, -0.42) * u, Vector2(0.6, 0.84) * u), ink, false, maxf(1.0, 0.06 * u))
			ci.draw_circle(at, 0.13 * u, ink)


## A small skull, `u` px across.
static func draw_skull(ci: CanvasItem, at: Vector2, u: float, c: Color) -> void:
	ci.draw_circle(at + Vector2(0, -0.08) * u, 0.4 * u, c)
	ci.draw_rect(Rect2(at + Vector2(-0.22, 0.18) * u, Vector2(0.44, 0.26) * u), c)
	var ink := Color(Palette.color(&"outline"), 0.9)
	ci.draw_circle(at + Vector2(-0.15, -0.08) * u, 0.1 * u, ink)
	ci.draw_circle(at + Vector2(0.15, -0.08) * u, 0.1 * u, ink)


func _text(at: Vector2, text: String, size: int, c: Color) -> void:
	var f := UiTheme.font()
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, 4, Color(Palette.color(&"outline"), 0.9))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, c)


func _draw() -> void:
	var t := float(Tuning.TILE)
	var pulse := 0.5 + 0.5 * sin(_t * 5.0) if not SaveGame.reduce_flashing() else 0.5
	var c := color_of(kind)
	if prize:
		_draw_prize(t, pulse, c)
		return
	# The doorway: the notch in the wall this gate sits in, lit and framed in the reward's colour.
	var gap := Rect2(-0.5 * t, -1.0 * t, 1.0 * t, 2.0 * t)
	draw_rect(gap, Color(Palette.color(&"shadow"), 0.6))
	draw_rect(gap, Color(c, 0.16 + 0.16 * pulse if armed else 0.08))
	draw_rect(gap, c, false, 4.0)
	# The sign over the door: the icon, the name, the skulls.
	var f := UiTheme.font()
	var size := 20
	var w := maxf(3.4 * t, f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x + 1.1 * t + risk * 0.42 * t + 20.0)
	var sign := Rect2(0.4 * t - w, -2.05 * t, w, 0.9 * t)
	draw_rect(sign, Palette.color(&"ui_panel"))
	draw_rect(sign, c, false, 3.0)
	draw_icon(self, kind, sign.position + Vector2(0.5 * t, 0.45 * t), 0.62 * t)
	_text(sign.position + Vector2(0.98 * t, 0.45 * t + size * 0.36), title, size, Palette.color(&"ui_text"))
	for i in risk:
		draw_skull(self, Vector2(sign.end.x - 0.3 * t - i * 0.42 * t, sign.position.y + 0.45 * t), 0.34 * t, Palette.color(&"ui_soft"))
	if peeking():
		_draw_peek(Rect2(sign.position.x - 3.1 * t, -2.4 * t, 2.9 * t, 1.6 * t), c)


## The player is close enough to see behind this door.
func peeking() -> bool:
	return not prize and is_instance_valid(player) and player.global_position.distance_to(global_position) <= PEEK_TILES * Tuning.TILE


## The room behind the door, small: its floor, its enemies as dots (a big one bigger), its prize.
func _draw_peek(r: Rect2, c: Color) -> void:
	draw_rect(r, Color(Palette.color(&"bg"), 0.96))
	draw_rect(r, c, false, 2.0)
	var n := 0
	for group: Array in fight:
		n += int(group[1])
	var i := 0
	for group: Array in fight:
		var big := group.size() > 2 and bool(group[2])
		for k in int(group[1]):
			var fx := 0.62 + 0.3 * (float(i % 2))
			var fy := (float(i) + 0.5) / maxf(1.0, float(n))
			draw_circle(r.position + Vector2(fx, fy) * r.size, (9.0 if big else 5.0), Palette.color(&"enemy"))
			i += 1
	draw_icon(self, kind, r.position + Vector2(0.3, 0.5) * r.size, 0.5 * r.size.y)


func _draw_prize(t: float, pulse: float, c: Color) -> void:
	draw_circle(Vector2.ZERO, 0.62 * t, Color(c, 0.14 + 0.16 * pulse))
	draw_arc(Vector2.ZERO, 0.62 * t, 0.0, TAU, 32, c, 3.0)
	draw_icon(self, kind, Vector2.ZERO, 0.8 * t)
	var f := UiTheme.font()
	var size := 18
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	_text(Vector2(-w * 0.5, -0.85 * t), title, size, Palette.color(&"ui_text"))
	if note != "":
		var nw := f.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x
		_text(Vector2(-nw * 0.5, 1.15 * t), note, 14, Palette.color(&"ui_soft"))
