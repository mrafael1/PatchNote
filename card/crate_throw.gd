class_name CrateThrow
extends Node2D
## M80 YEET (Grapple touching Crates): a crate the hook threw. It flies from where it stood along
## `dir` (the pull: back the way the hook came) at Tuning.card_yeet_speed, up to card_yeet_range.
## The first enemy its path crosses (the drawn body, like a shot) takes Tuning.card_yeet_damage
## and the crate breaks on it; a wall, another crate or the end of its range breaks it where it
## is. Breaking is the Crates module's own (what it holds is drawn then, on loot_rng through
## luck, exactly as a crate shot open), so it spills its loot where it broke. It hops a little
## (a lift over its shadow) and trails two short speed lines; nothing stops the game.
## M117.6 (owner): before it flies it is reeled in by the hook ("reel": the hook moves it) and held
## over the player's head ("held": it follows the player, no shadow) until a click throws it
## ("fly", from the player toward the cursor: Crates.throw_held).

const PX := 3.0
const HOP := 7.0             ## art px of lift at the middle of its flight
const HOLD := Vector2(0, -62)   ## M117.6: held, its middle this far from the player's (world px: over the head)

var game: CardGame
var crates: CardModule       ## the Crates module (its break_at gives what the crate holds)
var index := -1              ## the crate's place in the room's list
var dir := Vector2.RIGHT
var travelled := 0.0
var hit_foe: Node2D          ## the enemy it broke on (null: none; it may be freed since)
var on_foe := false          ## it broke on an enemy
var done := false
var phase := "fly"           ## M117.6: "reel" (the hook brings it), "held" (over the head), "fly"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3


## M117.6: held, it sits over the player's head.
func follow() -> void:
	if game != null and is_instance_valid(game.player):
		global_position = (game.player.global_position + HOLD).round()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if done or phase == "reel":
		queue_redraw()
		return
	if phase == "held":
		follow()
		return
	var a := global_position
	var b := a + dir * minf(Tuning.card_yeet_speed * delta, Tuning.card_yeet_range - travelled)
	var best: Node2D = null
	var best_t := 2.0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		var kit := e.get_node_or_null(^"Kit") as KitActor
		if foe == null or kit == null or foe.is_queued_for_deletion() or foe.has_meta(&"card_ally"):
			continue
		var box := kit.body_rect().grow(Tuning.card_shot_grace)
		box.position += foe.global_position
		var t := CardGame._segment_enters(a, b, box)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = foe
	var to := b if best == null else a.lerp(b, best_t)
	var wall := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(a, to, Tuning.LAYER_WORLD))
	if not wall.is_empty():
		global_position = (wall["position"] as Vector2) - dir * 18.0
		_land()
		return
	travelled += a.distance_to(to)
	global_position = to
	if best != null:
		var h := Component.find(best, Health) as Health
		if h != null:
			h.take(DamageInfo.make(Tuning.card_yeet_damage * (1.0 + game.card.boost("crate_throw")), &"projectile", &"player", to, &"card_yeet"))
		hit_foe = best
		on_foe = true
		_land()
		return
	if travelled >= Tuning.card_yeet_range - 0.5:
		_land()
		return
	queue_redraw()


## It breaks here: the module gives what it holds, where it is.
func _land() -> void:
	done = true
	if is_instance_valid(crates) and crates.slot >= 0:
		crates.call(&"break_at", index, global_position)
	queue_free()


func _draw() -> void:
	var tex := KitArt.tex("loot_crate", 0)
	var size := tex.get_size() * PX
	if phase == "held":
		# Over the head: no shadow, no speed lines (the player's own shadow is under it).
		draw_texture_rect(tex, Rect2(Vector2(-roundf(size.x / 2.0), -roundf(size.y / 2.0)), size), false)
		return
	var u := clampf(travelled / maxf(Tuning.card_yeet_range, 1.0), 0.0, 1.0)
	var lift := roundf(sin(minf(1.0, u * 2.5) * PI) * HOP) * PX
	var shadow := KitArt.shadow_tex(16, 4)
	var ss := shadow.get_size() * PX
	draw_texture_rect(shadow, Rect2(Vector2(-roundf(ss.x / 2.0), CardCrate.SIZE.y / 2.0 - roundf(ss.y / 2.0)), ss), false)
	var at := Vector2(-roundf(size.x / 2.0), CardCrate.SIZE.y / 2.0 - size.y + PX - lift)
	if phase == "reel":
		draw_texture_rect(tex, Rect2(at, size), false)
		return
	# Two speed lines behind it (whole art px, the grey ramp; no flash).
	var line := KitArt.c("grey", 4)
	for j in 2:
		var y0 := roundf((at.y + size.y * (0.35 + 0.3 * j)) / PX) * PX
		var p := Vector2(0.0, y0) - dir * (size.x * 0.5 + PX * (2.0 + 3.0 * j))
		for i in 4:
			draw_rect(Rect2(((p - dir * PX * i) / PX).round() * PX, Vector2(PX, PX)), line)
	draw_texture_rect(tex, Rect2(at, size), false)
