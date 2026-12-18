extends VariantBoss
## M164 NIMBUS (mockup v61): THE CLOUD's boss, a cloud with a server rack in its belly. It floats
## from side to side over the top of its arena, and two banks drift through (DRIFT, as in the
## stage). CURTAIN: a curtain of rain crosses the arena with one gap (the tell: the drops line up
## on the wall they come from, the gap left empty). BOLTS: lightning on marked rings (where the
## player stands, where their run leads, and across the arena from them). Phase 2 (an outage): it
## turns storm grey, curtains also come from the side, more bolts, and the arena goes dark for
## Tuning.cloud_nimbus_dark seconds at a time: the marks, the rain's tell and its eyes stay bright.

const CURTAIN := &"curtain"
const BOLTS := &"bolts"
const GAPS: Array[float] = [0.3, 0.72, 0.5, 0.15, 0.85, 0.42, 0.62]

var gap_at := 0.5                      ## 0..1 along the wall the curtain comes from
var side := false                      ## the curtain told now comes from the left wall (else the top)
var curtains := 0
var bolts := 0                         ## strikes that hurt the player (tests)
var dark := 0.0                        ## 0..1: how dark the arena is now
var outages := 0
var _home := Vector2.ZERO
var _t := 0.0
var _dark_left := 0.0
var _dark_next := 0.0
var _overlay: Node2D


func _init() -> void:
	card_look = "nimbus"
	kit_ground = 114.0
	kit_hit = Rect2(-126, -90, 252, 174)
	touch = Vector2(110, 70)


func sound_of(what: StringName) -> String:
	return "ring" if what == CURTAIN else "corrupt"


func _hp() -> float:
	return Tuning.cloud_nimbus_hp


func _ready() -> void:
	super()
	collision_mask = 0
	_home = global_position
	var d := CloudDrift.of(get_tree())
	if d != null and d.banks.is_empty():
		d.add_banks(int(global_position.x) + 7, Tuning.cloud_banks)
	_overlay = Node2D.new()
	_overlay.name = "NimbusDark"
	_overlay.z_index = 6
	_overlay.draw.connect(_draw_dark)
	get_parent().add_child.call_deferred(_overlay)


func _exit_tree() -> void:
	super()
	if is_instance_valid(_overlay):
		_overlay.queue_free()


func _cycle() -> Array[StringName]:
	var one: Array[StringName] = [CURTAIN, BOLTS]
	return one


func _phase2() -> void:
	look("nimbus2")
	_dark_next = 1.5


func _begin(what: StringName, _to_player: Vector2) -> void:
	if what == CURTAIN:
		gap_at = GAPS[curtains % GAPS.size()]
		side = phase == 2 and curtains % 2 == 1
		curtains += 1
	else:
		var p := player_body()
		if p == null:
			return
		var fr := StageRoom.floor_rect()
		var at := p.global_position
		var spots: Array[Vector2] = [at, at + (p as CharacterBody2D).velocity * Tuning.cloud_thunder_lead if p is CharacterBody2D else at,
			fr.get_center() * 2.0 - at]
		if phase == 2:
			spots.append_array([at + Vector2(150, 0), at + Vector2(-150, 0)])
		var seen: Array[Vector2] = []
		for s in spots:
			var q := HeapFoe.inside(s, 30.0)
			var near := false
			for o in seen:
				if o.distance_to(q) < Tuning.cloud_thunder_r:
					near = true
			if near:
				continue
			seen.append(q)
			var strike := SkyStrike.at(get_parent(), q, Tuning.cloud_thunder_r, _tell_time, "gold", func() -> void: bolts += 1)
			strike.z_index = 7   # over the dark


## Where the curtain's drops start: along the top wall (or the left one), the gap left out.
func curtain_spots() -> Array[Vector2]:
	var fr := StageRoom.floor_rect()
	var out: Array[Vector2] = []
	var length := fr.size.y if side else fr.size.x
	var n := int(length / Tuning.cloud_nimbus_drop_gap)
	for i in n + 1:
		var u := i * Tuning.cloud_nimbus_drop_gap
		if absf(u - gap_at * length) <= Tuning.cloud_nimbus_gap * 0.5:
			continue
		out.append(Vector2(fr.position.x + 8.0, fr.position.y + u) if side else Vector2(fr.position.x + u, fr.position.y + 8.0))
	return out


func _fire(what: StringName) -> void:
	if what == CURTAIN:
		for at in curtain_spots():
			CardFoes.shoot(at, Vector2.RIGHT if side else Vector2.DOWN, Tuning.cloud_nimbus_rain, 0.0)


func _tick(delta: float, _player: Node2D, _to_player: Vector2) -> void:
	_t += delta
	var fr := StageRoom.floor_rect()
	global_position = Vector2(_home.x + sin(_t * 0.5) * fr.size.x * 0.28, _home.y)
	if phase == 2 and not shifting:
		if _dark_left > 0.0:
			_dark_left -= delta
			if _dark_left <= 0.0:
				_dark_next = Tuning.cloud_nimbus_light
		else:
			_dark_next -= delta
			if _dark_next <= 0.0:
				_dark_left = Tuning.cloud_nimbus_dark
				outages += 1
	dark = move_toward(dark, 1.0 if _dark_left > 0.0 else 0.0, delta / 0.5)
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


## The outage, over the bodies: the dark, then what stays bright (its eyes, the rain's tell).
func _draw_dark() -> void:
	var on := _overlay
	if dark > 0.0:
		var fr := StageRoom.floor_rect()
		on.draw_rect(fr.grow(60.0), KitArt.alpha(KitArt.c("storm", 0), dark * (0.4 if SaveGame.reduce_flashing() else 0.6)))
		for ex: float in [-30.0, 18.0]:
			on.draw_rect(Rect2(global_position + Vector2(ex, -30.0), Vector2(12, 12)), KitArt.c("gold", 4))
	if tell_on and doing == CURTAIN:
		var lit := int(curtain_spots().size() * tell_u()) + 1
		var k := 0
		for at in curtain_spots():
			on.draw_rect(Rect2((at / PX).floor() * PX - Vector2(PX, PX), Vector2(PX, PX) * 3.0), KitArt.c("red", 3 if k < lit else 1))
			k += 1


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in get_tree().get_nodes_in_group(&"sky_strike"):
		out.append({"kind": "zone", "attack": BOLTS, "at": (s as Node2D).global_position, "r": float(s.get(&"r"))})
	return out
