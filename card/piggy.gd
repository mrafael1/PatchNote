class_name Piggy
extends Node2D
## M75: the Bank module's piggy bank (M82, v17: drawn as the memory-bank chip): it trots after the player (a little behind, bobbing) and
## shoots the nearest enemy within the Bank's reach() every fire_s() at shot_damage() (M90: the
## reach grows at 1.0; the tiers and the overclock make it faster and harder). Its shots are the player's (they never emit
## projectile_fired: no muzzle flash at the gun, no bullet mods); their source is
## &"card_piggy" (Bank counts its kills). In the armory it waits out of sight.

const PROJECTILE := preload("res://entities/projectile.tscn")
const FOLLOW := 6.0          ## how fast it closes on its place (per second, an ease)
const FLASH_MS := 160
const TWIN_X := 76.0         ## M77d review: the twin's distance from the player (clear of the gun)

var game: CardGame
var bank: CardModule
var shots := 0
var twin := false            ## M77d: the evolved Bank's second piggy (it trots on the player's other side)
var _cool := 0.6
var _shot_at := -100000
var _flip := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1


## True a moment after it shot (the widget's coin slot lights).
func shot_flash() -> bool:
	return Time.get_ticks_msec() - _shot_at < FLASH_MS


func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game.player):
		return
	visible = not game.terminal.is_open
	if not visible:
		return
	var p := game.player.global_position
	var kit := game.player.get_node_or_null(^"Kit") as KitActor
	var side := 1.0 if kit != null and kit.aim.x < 0.0 else -1.0
	if twin:
		side = -side
	# M77d review: the twin trots on the gun side, further out (at 46 px it hid the held gun's barrel).
	var want := p + Vector2(side * (TWIN_X if twin else 46.0), 14.0 + (10.0 if twin else 0.0))
	var gap := want - global_position
	if gap.length() > 400.0:
		global_position = want
	else:
		global_position += gap * minf(1.0, FOLLOW * delta)
	if absf(gap.x) > 2.0:
		_flip = gap.x < 0.0
	_cool -= delta
	if _cool <= 0.0:
		var target := _target()
		if target != null:
			_fire(target)
			# M90: the Bank's tier and state set the pace (fire_s) and the damage (shot_damage).
			_cool = Tuning.card_piggy_fire_s_1 if bank == null else float(bank.call(&"fire_s"))
		else:
			_cool = 0.2
	queue_redraw()


func _target() -> Node2D:
	var best: Node2D = null
	var best_d := Tuning.card_piggy_range if bank == null else float(bank.call(&"reach"))   # M90: further from 1.0
	var focus: Node2D = bank.call(&"team_focus") if bank != null else null   # M129 PIGGYBACK: the team's target first
	if focus != null and focus.global_position.distance_to(global_position) < best_d:
		return focus
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if not EnemyCommon.targetable(foe) or foe.process_mode == Node.PROCESS_MODE_DISABLED and foe.has_meta(&"card_transforming") \
				or foe.has_meta(&"card_ally"):   # M77d: not a Swarm ally
			continue
		var d := foe.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = foe
	return best


func _fire(target: Node2D) -> void:
	var from := global_position + Vector2(0, -18)
	var dir := (target.global_position - from).normalized()
	if dir == Vector2.ZERO:
		return
	var shot := RunState.spawn(PROJECTILE, from + dir * 12.0, {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": dir * Tuning.card_piggy_speed, &"damage": Tuning.card_piggy_damage_1 if bank == null else float(bank.call(&"shot_damage")),
		&"size": 0.7, &"source_patch": &"card_piggy"})
	if shot == null:
		return
	shot.set_meta(&"card_piggy", true)
	shots += 1
	_shot_at = Time.get_ticks_msec()
	_flip = dir.x < 0.0


func _draw() -> void:
	var k := KitActor.tick()
	var f := (k >> 1) % 2
	var t := 0 if bank == null else int(bank.call(&"tier"))
	var fl := _flip
	var lit := shot_flash()
	var grumpy := bank != null and int(bank.get(&"debt")) > 0   # M80 PAY TO WIN: red while in debt
	var st := 1 if bank == null else int(bank.get(&"state"))   # M82 (v17): the chip escalates with the state
	var tex := KitArt.tex_of("piggy|%d|%d|%d|%d|%d|%d" % [f, t, int(fl), int(lit), int(grumpy), st], func() -> KitBuf: return KitMods2.piggy(f, t, fl, lit, grumpy, st))
	var px := CardGame.WORLD_PX
	var size := tex.get_size() * px
	var shadow := KitArt.shadow_tex(10, 3)
	draw_texture_rect(shadow, Rect2(Vector2(-15, -4.5), Vector2(10, 3) * px), false)
	draw_texture_rect(tex, Rect2(Vector2(-roundf(size.x / 2.0), -size.y + px - (px if f == 1 else 0.0)), size), false)
