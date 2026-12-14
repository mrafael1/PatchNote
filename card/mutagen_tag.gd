class_name MutagenTag
extends Node2D
## M138.2 MUTAGEN (Evolve + Mutation): the small plate under the player's feet while the room's rule
## works for you too: the rule's icon (the banner's) and what it does for you (Mutation's MINE line);
## GIANTS' plate goes grey once its first hit is taken. Looks only: it reads the module and draws
## pixels (KitMods2.mutagen_tag); it changes no rule. Nothing flashes.

const Y := 56.0   ## world px under the player's middle (under the Overheat bar's place)

var mutation: CardModule


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if mutation == null or mutation.game == null or not is_instance_valid(mutation.game.player):
		return
	var r := String(mutation.get(&"rule"))
	var text := String(mutation.call(&"mine_title"))
	if r == "" or text == "":
		return
	var dim := r == "giants" and bool(mutation.get(&"skin_spent"))
	var tex := KitArt.tex_of("mutagen_tag|%s|%s|%s" % [r, text, dim], func() -> KitBuf: return KitMods2.mutagen_tag(r, text, dim))
	var px := CardGame.WORLD_PX
	var size := tex.get_size() * px
	var at: Vector2 = mutation.game.player.global_position + Vector2(0, Y)
	draw_texture_rect(tex, Rect2((at / px).round() * px - (size / 2.0 / px).round() * px, size), false)
