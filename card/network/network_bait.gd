class_name NetworkBait
extends Node2D
## M111a a PHISHER's fake pickup (v21 stages_design.md 4): it looks like a heart or a bit, but it
## does not bob, does not glint, never flies to the player, and wears a hook stub on top. The
## player who walks onto it (Tuning.pickup_take_radius) is bitten for Tuning.network_phisher_bite
## hearts through Health.take (a dash's invulnerability passes over it) and it is gone either way.
## Not a Pickup: no module, magnet or floor memory touches it. Its Phisher frees it.

const PX := 3.0
const GROUP := &"network_bait"

var look := "heart"                  ## "heart" or "bit"
var bitten := false                  ## it bit the player (tests)
var touched := false                 ## the player walked onto it (tests)
var owner_foe: Node = null


func _ready() -> void:
	z_index = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(GROUP)


func _physics_process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p == null or touched or p.global_position.distance_to(global_position) > Tuning.pickup_take_radius:
		return
	var pm := Component.find(p, Mover) as Mover
	if pm != null and pm.is_airborne():
		return
	touched = true
	var hp := Component.find(p, Health) as Health
	if hp != null:
		bitten = hp.take(DamageInfo.make(Tuning.network_phisher_bite, &"contact", &"enemy", global_position))
	queue_free()


func _draw() -> void:
	var fake_look := look
	var tex := KitArt.tex_of("network_bait|%s" % fake_look, func() -> KitBuf: return KitNetwork.bait(fake_look))
	var size := tex.get_size() * PX
	var sh := KitArt.shadow_tex(maxi(6, int(tex.get_width()) - 2), 3)
	var ss := sh.get_size() * PX
	draw_texture_rect(sh, Rect2(Vector2(-roundf(ss.x / 2.0), 6.0 - roundf(ss.y / 2.0)), ss), false)
	draw_texture_rect(tex, Rect2(Vector2(-roundf(size.x / 2.0), 6.0 - size.y + PX), size), false)
