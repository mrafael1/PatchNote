class_name ClockFx
extends Node2D
## M136: what the CLOCK module (mod_clock.gd) shows in the room. The beat: RoomLight asks light_beat()
## of every node in the `card_clock` group each frame and lifts the floor's ambient by it, so the room's
## own light pulses on each tick in a fight (a quick rise on the tick, gone over PULSE_S; under
## reduce_flashing a slow, shallow breath with no edge: never a flash). Nothing pulses outside a fight.
## An on-beat shot is tinted a pale violet and ringed in violet while it flies; its hit leaves a small violet ring (white first;
## steady and fading under reduce_flashing) and, once a beat, a rising "ON BEAT" sign. 1.0's free dash:
## a violet ring where the dash began. OVERCLOCKED's burst: a ring at its origin (evolved: lime round
## the player); none under reduce_flashing (the shots themselves show it).
## Looks only: it reads the module and draws pixels (it tints the on-beat shots' modulate); it changes
## no play, draws no RNG.

const PULSE_S := 0.28       ## game seconds a tick's pulse takes to go
const CALM_K := 0.3         ## reduce_flashing: the breath's top (the pulse's is 1)
const HIT_S := 0.3          ## real seconds a hit's ring shows
const DASH_S := 0.35        ## ...a free dash's ring
const SIGN_GAP := 0.5       ## real seconds between two "ON BEAT" signs at least

var clock: CardModule
var _sign_at := -100.0
var _hits_seen := 0.0       ## real time of the newest hit already signed


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS   # drawn on a STRATEGY MODE turn too (the tree held)
	z_index = 6
	add_to_group(&"card_clock")


## The pulse at `phase` (0..1 of the period since the last tick): 1 on the tick, gone after PULSE_S;
## `calm` (reduce_flashing): a cosine breath, CALM_K at the tick, no edge.
static func pulse(phase: float, calm: bool) -> float:
	var p := fposmod(phase, 1.0)
	if calm:
		return CALM_K * (0.5 + 0.5 * cos(TAU * p))
	var since := p * Tuning.card_clock_period
	var u := clampf(1.0 - since / PULSE_S, 0.0, 1.0)
	return u * u


## RoomLight: how much the beat lifts the room's light now (0 outside a fight).
func light_beat() -> float:
	if clock == null or not bool(clock.call(&"fighting")):
		return 0.0
	var p := maxf(Tuning.card_clock_period, 0.01)
	return pulse(fposmod(RunState.game_time, p) / p, SaveGame.reduce_flashing())


func _process(_delta: float) -> void:
	queue_redraw()
	_tint()
	_signs()


## The on-beat shots (and a burst's): tinted while they fly (a pale violet: the shot's gold times it; the
## ring _draw puts round each is what reads).
func _tint() -> void:
	var c := KitArt.c("violet", 4).lerp(Color.WHITE, 0.6)
	for n in get_tree().get_nodes_in_group(&"player_projectile"):
		var shot := n as Node2D
		if shot != null and shot.has_meta(&"card_clock_beat") and shot.modulate != c:
			shot.modulate = c


## Once a beat at most: "ON BEAT" rises over the newest on-beat hit.
func _signs() -> void:
	if clock == null or not is_instance_valid(get_parent()):
		return
	var hits: Array = clock.get(&"hits")
	if hits.is_empty():
		return
	var h: Array = hits.back()
	var at_t := float(h[1])
	var now := RunState.real_time()
	if at_t <= _hits_seen or now - _sign_at < SIGN_GAP:
		return
	_hits_seen = at_t
	_sign_at = now
	KitFx.rise(get_parent(), KitArt.tex_of("m109sign|ON BEAT|violet", func() -> KitBuf: return KitMods4.sign("ON BEAT", "violet")), (h[0] as Vector2) + Vector2(0, -30), 0.6)


func _pix(p: Vector2i, c: Color) -> void:
	var px := CardGame.WORLD_PX
	draw_rect(Rect2(Vector2(p) * px, Vector2(px, px)), c)


## A ring of radius `r` art px round art cell `m`, every other step of 16.
func _ring(m: Vector2i, r: float, c: Color) -> void:
	for i in 16:
		var a := TAU * float(i) / 16.0
		_pix(m + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r)), c)


func _draw() -> void:
	if clock == null or clock.game == null:
		return
	var calm := SaveGame.reduce_flashing()
	var now := RunState.real_time()
	var v := KitArt.ramp("violet")
	var px := CardGame.WORLD_PX
	# On-beat shots in flight: a violet ring round each.
	for n in get_tree().get_nodes_in_group(&"player_projectile"):
		var shot := n as Node2D
		if shot != null and shot.has_meta(&"card_clock_beat") and not shot.is_queued_for_deletion():
			var ms := Vector2i((shot.global_position / px).round())
			for d: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2), Vector2i(-2, -2), Vector2i(2, -2), Vector2i(-2, 2)]:
				_pix(ms + d, v[4])
	# On-beat hits: a small ring (white first; steady under reduce_flashing).
	for h: Array in clock.get(&"hits"):
		var age := now - float(h[1])
		if age < 0.0 or age > HIT_S:
			continue
		var u := age / HIT_S
		var c: Color = v[4] if calm or u > 0.35 else Color.WHITE
		c.a = 1.0 - u
		var m := Vector2i(((h[0] as Vector2) / px).round())
		_ring(m, 3.0 if calm else 3.0 + 3.0 * u, c)
	# 1.0: a free dash's ring where it began.
	var ld: Array = clock.get(&"last_dash")
	if ld.size() == 2:
		var age2 := now - float(ld[1])
		if age2 >= 0.0 and age2 < DASH_S:
			var u2 := age2 / DASH_S
			var c2: Color = v[4]
			c2.a = 1.0 - u2
			var m2 := Vector2i(((ld[0] as Vector2) / px).round()) + Vector2i(0, 4)
			_ring(m2, 6.0 if calm else 5.0 + 4.0 * u2, c2)
			_ring(m2, 4.0 if calm else 3.0 + 4.0 * u2, KitArt.alpha(v[2], 0.6 * (1.0 - u2)))
	# OVERCLOCKED's burst: a ring at its origin (evolved: lime, wider); none under reduce_flashing.
	var lb: Array = clock.get(&"last_burst")
	if lb.size() == 3 and not calm:
		var age3 := now - float(lb[1])
		if age3 >= 0.0 and age3 < HIT_S:
			var u3 := age3 / HIT_S
			var ring := bool(lb[2])
			var c3: Color = Color.WHITE if u3 < 0.3 else (KitArt.c("lime", 4) if ring else v[4])
			c3.a = 1.0 - u3
			_ring(Vector2i(((lb[0] as Vector2) / px).round()), (8.0 if ring else 4.0) + 8.0 * u3, c3)
