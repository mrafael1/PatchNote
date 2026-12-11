class_name RuleBanner
extends Node2D
## M75: the Mutation module's banner as a room with a rule is entered: the rule's icon and name
## (M75b: and its danger after the name; M77c: as Path's red bars, the one danger look)
## on a magenta strip at the top of the room view, centred on this node. It drops in (0.15 s),
## holds, and fades (LIFE in all, real seconds). Nothing stops; under reduce_flashing it just
## shows and goes.
## M77d (Mutation evolved): `alt`: the other rule E may swap to, drawn under the banner on a darker
## opaque plate (KitMods2.rule_banner dim; the review: at 60% alpha the floor showed through and
## the red danger bars washed pink) with "E: SWAP" beside it; the banner then lives `life` (the
## swap's window).

const LIFE := 1.7
const DROP := 0.15
const FADE := 0.35

var rule := ""
var title := ""
var danger := 0              ## M75b: the rule's danger, 1..3 bars (0: none)
var age := 0.0
var life := LIFE             ## M77d: seconds it shows (longer while a swap is open)
var alt := ""                ## M77d: the other rule ("" none)
var alt_title := ""
var alt_danger := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 30


func _process(delta: float) -> void:
	age += delta
	if age >= life:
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
	var a := 1.0 if calm else clampf((life - age) / FADE, 0.0, 1.0)
	draw_texture(tex, Vector2(-roundf(tex.get_width() / 2.0), dy), Color(1, 1, 1, a))
	if alt == "":
		return
	var ar := alt
	var at := alt_title
	var ad := alt_danger
	var alt_tex := KitArt.tex_of("rule_banner|%s|%d|dim" % [ar, ad], func() -> KitBuf: return KitMods2.rule_banner(ar, at, ad, true))
	var key := KitArt.tex_of("rule_swap_key|" + KitCard.use_key, func() -> KitBuf: return KitArt.text_buf(KitCard.use_key + ": SWAP", KitArt.c("lime", 4), false, null, KitArt.ink()))
	var y := dy + tex.get_height() + 2.0
	var w := alt_tex.get_width() + 4 + key.get_width()
	var x := -roundf(w / 2.0)
	draw_texture(alt_tex, Vector2(x, y), Color(1, 1, 1, a))
	draw_texture(key, Vector2(x + alt_tex.get_width() + 4, y + roundf((alt_tex.get_height() - key.get_height()) / 2.0)), Color(1, 1, 1, a))
