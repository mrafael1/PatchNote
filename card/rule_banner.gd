class_name RuleBanner
extends Node2D
## M75: the Mutation module's banner as a room with a rule is entered: the rule's icon and name
## (M75b: and its danger after the name; M77c: as Path's red bars, the one danger look)
## on a magenta strip at the top of the room view, centred on this node. It drops in (0.15 s),
## holds, and fades (LIFE in all, real seconds). Nothing stops; under reduce_flashing it just
## shows and goes.

const LIFE := 1.7
const DROP := 0.15
const FADE := 0.35

var rule := ""
var title := ""
var danger := 0              ## M75b: the rule's danger, 1..3 bars (0: none)
var age := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 30


func _process(delta: float) -> void:
	age += delta
	if age >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var r := rule
	var t := title
	var d := danger
	var tex := KitArt.tex_of("rule_banner|%s|%d" % [r, d], func() -> KitBuf: return KitMods2.rule_banner(r, t, d))
	var calm := SaveGame.reduce_flashing()
	var dy := 0.0 if calm else -roundf((1.0 - clampf(age / DROP, 0.0, 1.0)) * 10.0)
	var a := 1.0 if calm else clampf((LIFE - age) / FADE, 0.0, 1.0)
	draw_texture(tex, Vector2(-roundf(tex.get_width() / 2.0), dy), Color(1, 1, 1, a))
