class_name LagEvent
extends StageEvent
## M111a LAG (v21 stages_design.md 4, scene 8): in a stage 5 LAG room while its fight lasts, the
## player's ghost follows Tuning.network_lag_delay seconds behind on the player's own path. A hit
## on the ghost is a hit on the player: an enemy shot that reaches it (it is used up) or a body
## that lunges or flies through it (a Mover's dash, a PING in flight) makes the ghost flash red
## for Tuning.network_lag_flash, then the player takes the hit through Health.take (a dash's
## invulnerability lets it pass: that is the time to react). Nothing hits the ghost for
## network_lag_safe after that, nor while it stands within network_lag_merge of the player (a shot
## that would hit both hits once). A walking enemy's plain touch does not count. Fixed timings, no
## draws. What is drawn: the ghost (the player's sprite in bone, see-through; red while it
## flashes), the dotted path between it and the player, a LAG plate; under reduce_flashing the red
## is steady.

enum Lag { CALM, FLASH }

signal ghost_hit(at: Vector2)

var state: Lag = Lag.CALM
var trail: Array[Dictionary] = []    ## [{at, flip, run}] the player's spots, one a physics frame, newest last
var hits := 0                        ## hits the ghost took (tests)
var landed := 0                      ## ...that the player then took (tests)
var left := 0.0                      ## seconds left of the red flash
var safe := 0.0                      ## seconds before the ghost can be hit again
var _flip := false


func _ready() -> void:
	super()
	z_index = 0
	add_to_group(&"lag_event")


static func keep() -> int:
	return maxi(1, ceili(Tuning.network_lag_delay * Engine.physics_ticks_per_second))


## True once the ghost is out (the trail is a full delay long).
func out() -> bool:
	return trail.size() >= keep()


## Where the ghost stands (Vector2.INF before it is out).
func ghost_at() -> Vector2:
	return (trail[0]["at"] as Vector2) if out() else Vector2.INF


## True while the ghost stands on the player: nothing hits it then.
func merged() -> bool:
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	return p == null or not out() or p.global_position.distance_to(ghost_at()) <= Tuning.network_lag_merge


func _physics_process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p == null:
		return
	var vel := (p as CharacterBody2D).velocity if p is CharacterBody2D else Vector2.ZERO
	if absf(vel.x) > 10.0:
		_flip = vel.x < 0.0
	trail.append({"at": p.global_position, "flip": _flip, "run": vel.length() > 30.0})
	while trail.size() > keep():
		trail.pop_front()
	if not out():
		return
	safe = maxf(0.0, safe - delta)
	match state:
		Lag.CALM:
			if safe <= 0.0 and not held() and not merged() and _struck():
				state = Lag.FLASH
				left = Tuning.network_lag_flash
				hits += 1
				ghost_hit.emit(ghost_at())
		Lag.FLASH:
			left -= delta
			if left <= 0.0:
				state = Lag.CALM
				safe = Tuning.network_lag_safe
				_land(p)


## True when something hits the ghost this tick: an enemy shot within Tuning.network_lag_reach (it
## is used up), or an enemy body that lunges or flies through it.
func _struck() -> bool:
	var at := ghost_at()
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		var n := s as Node2D
		if n != null and not n.is_queued_for_deletion() and n.global_position.distance_to(at) <= Tuning.network_lag_reach:
			n.queue_free()
			return true
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion() or n.has_meta(&"card_ally"):
			continue
		var m := Component.find(n, Mover) as Mover
		var flying := (m != null and m.is_dashing()) or (n.has_method(&"lag_hits") and bool(n.call(&"lag_hits")))
		if not flying:
			continue
		var half: Variant = n.get(&"half_width")
		if n.global_position.distance_to(at) <= (float(half) if half != null else 15.0) + Tuning.network_lag_reach:
			return true
	return false


## The flash is over: the hit is the player's.
func _land(p: Node2D) -> void:
	var hp := Component.find(p, Health) as Health
	var pm := Component.find(p, Mover) as Mover
	if hp == null or (pm != null and pm.is_airborne()):
		return
	if hp.take(DamageInfo.make(1.0, &"projectile", &"enemy", ghost_at())):
		landed += 1


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var fr := StageRoom.floor_rect()
	var pt := KitArt.tex_of("raster_plate|LAG|2", func() -> KitBuf: return KitRaster.plate("LAG", 2))
	var ps := pt.get_size() * PX
	draw_texture_rect(pt, Rect2(Vector2(fr.position.x + 6.0 * PX, fr.position.y + 4.0 * PX), ps), false)   # the top-left corner: clear of every door's plate
	if not out():
		return
	var calm := SaveGame.reduce_flashing()
	var k := int(RunState.real_time() * 8.0)
	var red := state == Lag.FLASH
	# The path between the ghost and the player: a dot every few spots.
	var dot := KitArt.alpha(KitArt.c("red", 3) if red else KitArt.c("bone", 4), 0.8)
	for i in range(4, trail.size() - 4, 5):
		draw_rect(Rect2(((trail[i]["at"] as Vector2) + Vector2(0, 12)).round(), Vector2(PX, PX)), dot)
	var g: Dictionary = trail[0]
	var flip := bool(g["flip"])
	var frame: int = KitArt.ANIM_PLAYER["run"][k % 4] if bool(g["run"]) else KitArt.ANIM_PLAYER["idle"][(k >> 2) % 2]
	var hot := red and (calm or int(RunState.real_time() * 16.0) % 2 == 0)
	var gt := KitArt.tex_of("network_ghost|%d|%d|%d" % [frame, int(flip), int(red) + int(hot)], func() -> KitBuf:
		return KitNetwork.ghost(KitArt.sprite("player", frame, false, flip), red, hot))
	var gs := gt.get_size() * PX
	var at: Vector2 = g["at"]
	draw_texture_rect(gt, Rect2(Vector2(roundf(at.x - gs.x / 2.0), roundf(at.y + 15.0 - gs.y + PX)), gs), false, Color(1, 1, 1, 0.85))
	if red:
		# A red ring closing on the ghost while the hit is on its way to the player.
		var u := clampf(left / maxf(Tuning.network_lag_flash, 0.001), 0.0, 1.0)
		var r := (10.0 + 10.0 * u) * PX
		for i in 12:
			var a := TAU * i / 12.0
			draw_rect(Rect2((at + Vector2(cos(a) * r, sin(a) * r * 0.8)).round() - Vector2(PX, PX), Vector2(PX, PX) * 2.0), KitArt.c("red", 3))
