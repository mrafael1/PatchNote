class_name UiTheme
extends RefCounted
## M47.4 (PLAN 1.16): the menus' Theme, built in code. Applied only to the roots of the title,
## the menus, pause, the polished debrief and the stage card; never as the project theme,
## never to the HUD or the corner mascot.
##
## Neutral until a look is picked (M48.5's `use(look)`): its default font and size are the
## engine's fallback ones, so every control that sets no type variation renders exactly as it
## did (M47.2's band layout and bubble sizing do not move; test_front_door re-measures them).
## The type variations below are used only by the new controls (title buttons, the menu
## panel, the chat window and its bar, key chips).

const TITLE_BUTTON := &"TitleButton"
const MENU_PANEL := &"MenuPanel"
const CHAT_WINDOW := &"ChatWindow"
const CHAT_BAR := &"ChatBar"
const KEY_CHIP := &"KeyChip"

static var _theme: Theme


## The engine's fallback font until a look is picked.
static func font() -> Font:
	return ThemeDB.fallback_font


static func theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## Sets `root.theme` (the only way this theme reaches a control).
static func apply(root: Control) -> void:
	if root != null:
		root.theme = theme()


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = ThemeDB.fallback_font_size
	# Title buttons: a quiet dark face, a 2 px accent bar on the left when lit.
	t.set_type_variation(TITLE_BUTTON, &"Button")
	var normal := _box(Color(Palette.UI_PANEL, 0.0), Color(1, 1, 1, 0), 0)
	normal.content_margin_left = 18.0
	var lit := _box(Color(1, 1, 1, 0.07), Palette.ACCENT, 0)
	lit.border_width_left = 3
	lit.content_margin_left = 18.0
	t.set_stylebox(&"normal", TITLE_BUTTON, normal)
	t.set_stylebox(&"disabled", TITLE_BUTTON, normal)
	for state: StringName in [&"hover", &"pressed", &"focus", &"hover_pressed"]:
		t.set_stylebox(state, TITLE_BUTTON, lit)
	t.set_color(&"font_color", TITLE_BUTTON, Palette.UI_SOFT)
	t.set_color(&"font_hover_color", TITLE_BUTTON, Palette.UI_TEXT)
	t.set_color(&"font_focus_color", TITLE_BUTTON, Palette.ACCENT)
	t.set_color(&"font_pressed_color", TITLE_BUTTON, Palette.ACCENT)
	t.set_color(&"font_disabled_color", TITLE_BUTTON, Color(1, 1, 1, 0.3))
	t.set_font_size(&"font_size", TITLE_BUTTON, 24)
	t.set_constant(&"align_to_largest_stylebox", TITLE_BUTTON, 1)
	# The menu panel and the chat window: the UI panel colour, a 1 px accent frame.
	t.set_type_variation(MENU_PANEL, &"PanelContainer")
	var panel := _box(Palette.UI_PANEL, Color(Palette.ACCENT, 0.35), 1)
	panel.set_content_margin_all(14.0)
	t.set_stylebox(&"panel", MENU_PANEL, panel)
	t.set_type_variation(CHAT_WINDOW, &"PanelContainer")
	var window := _box(Palette.UI_PANEL, Palette.ACCENT, 1)
	window.set_content_margin_all(0.0)
	t.set_stylebox(&"panel", CHAT_WINDOW, window)
	t.set_type_variation(CHAT_BAR, &"Label")
	t.set_color(&"font_color", CHAT_BAR, Palette.UI_DIM)
	t.set_font_size(&"font_size", CHAT_BAR, 14)
	# A key chip: "[1]", "[Enter]" in a small outlined box.
	t.set_type_variation(KEY_CHIP, &"Label")
	var chip := _box(Color(Palette.SCRIM, 0.6), Color(1, 1, 1, 0.35), 1)
	chip.content_margin_left = 6.0
	chip.content_margin_right = 6.0
	chip.content_margin_top = 1.0
	chip.content_margin_bottom = 1.0
	t.set_stylebox(&"normal", KEY_CHIP, chip)
	t.set_color(&"font_color", KEY_CHIP, Palette.UI_SOFT)
	t.set_font_size(&"font_size", KEY_CHIP, 14)
	return t


static func _box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(4)
	return b


## The chat window's frame (DebriefScreen, StageCard): this theme's, or the look's UI panel.
static func window_style() -> StyleBox:
	if Skins.is_on(&"ui_panel") and Skins.current.ui_panel() != null:
		return Skins.current.ui_panel(false)
	return theme().get_stylebox(&"panel", CHAT_WINDOW)


## M47.5a: the raw terminal's monospace font, made in code (no font file): the first of
## these the system has, else Godot's own fallback.
static var _mono: SystemFont


static func mono_font() -> Font:
	if _mono == null:
		_mono = SystemFont.new()
		_mono.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "DejaVu Sans Mono",
				"Courier New", "monospace"])
		_mono.fallbacks = [ThemeDB.fallback_font]
	return _mono


## M48.5a: the version rail's pixel font (Pixelify Sans, SIL OFL 1.1, ui/rail/font/OFL.txt),
## unsmoothed so its pixels stay square; "bold" is its wght 500 (600-700 smear a C into an O at
## 16 px). Glyphs it lacks (· — ▌ ∞ ●) fall back to the mono font. Only the rail (and the
## terminal it dresses) uses it.
const PIXEL_FONT := "res://ui/rail/font/PixelifySans.ttf"
static var _pixel := {}


static func pixel_font(bold := false) -> Font:
	if Skins.ui_kit() == &"minimal" or Skins.ui_kit() == &"splat":
		return sans_font(bold)   # M66: Minimal's UI sets the cabinet's type in the sans (M67: Splat's too)
	if not _pixel.has(bold):
		var base := load(PIXEL_FONT) as FontFile
		if base == null:
			return mono_font()
		base.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		base.hinting = TextServer.HINTING_NONE
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		base.generate_mipmaps = false
		var v := FontVariation.new()
		v.base_font = base
		if bold:
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
		v.opentype_features = no_ligatures()   # M50.5a
		v.fallbacks = [mono_font()]
		# M48.5b: 0-9 come first from the rail's own pixel digits (owner nit: Pixelify's 2 read
		# as an 8 at the rail's sizes); every other glyph falls through to Pixelify.
		var top := FontVariation.new()
		top.base_font = pixel_digits(base, v, bold)
		top.opentype_features = no_ligatures()
		top.fallbacks = [v, mono_font()]
		_pixel[bold] = top
	return _pixel[bold]


## M50.6a: Pixelify's design pixel is 1/11 em, so at 9, 10 and 13 px its strokes round unevenly
## and a capital C closes into an O or a D ("PACK" read "PAOK", "CURSOR" "OURSOR" on a 1280
## px wide window, where the rail's 16 px labels land on 13). Those sizes step to the nearest
## one that keeps the C open; every other size is itself. For text drawn at its own size
## (the rail); text inside the scaled game view is resampled and cannot be fixed this way.
const SMEAR_SIZES := {9: 11, 10: 11, 13: 12}


static func pixel_size(px: int) -> int:
	return int(SMEAR_SIZES.get(px, px))


## M50.5a (owner: "Fifty" read "Aifty", "Fire rate" "Are rate", "Five pellets" "Awe pellets"):
## Pixelify's ligatures (liga: fi, fl, ff, ffi, ffl; dlig: st) swap "fi" for one joined glyph
## whose pixels read as an A at the chat's and the cards' sizes ("first" -> "Arst", "fire" ->
## "Are"). Every ligature feature off: one glyph per letter, Pixelify's own letters.
const NO_LIGATURES: Array[String] = ["liga", "clig", "dlig", "hlig"]


static func no_ligatures() -> Dictionary:
	var ts := TextServerManager.get_primary_interface()
	var out := {}
	for tag in NO_LIGATURES:
		out[ts.name_to_tag(tag)] = 0
	return out


## M48.5b: the digits 0-9 as a code-drawn bitmap font (RailArt.small_digit: whole-pixel strokes
## stretched to the font's digit height), one cache per size from DIGIT_SIZES (a size outside
## it falls back to Pixelify's own digits). Ascent, descent and each digit's advance are
## Pixelify's at that size, so every line height and text width stays the same.
const DIGIT_SIZES := Vector2i(6, 96)


static func pixel_digits(base: FontFile, metrics: Font, bold: bool) -> FontFile:
	var ff := FontFile.new()
	ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	ff.generate_mipmaps = false
	ff.fixed_size = 0
	# M50.5 (merge): its caches exist only at whole sizes, so a viewport's oversampling (the game's
	# 1280x720 SubViewport under the host: Auto's level-up cards) asked for sizes it never baked
	# and drew no digits. Fixed at 1: the digits scale with the canvas like the rest of the art.
	ff.oversampling = 1.0
	for size in range(DIGIT_SIZES.x, DIGIT_SIZES.y + 1):
		var key := Vector2i(size, 0)
		ff.set_cache_ascent(0, size, metrics.get_ascent(size))
		ff.set_cache_descent(0, size, metrics.get_descent(size))
		var h := RailArt.small_digit_h(size, bold)
		var w := RailArt.small_digit_w(size, bold)
		var img := Image.create(w * 10 + 20, h + 2, false, Image.FORMAT_RGBA8)
		for i in 10:
			var ch := str(i)
			var x0 := 1 + i * (w + 2)
			for r in RailArt.small_digit(ch, size, bold):
				img.fill_rect(Rect2i(Vector2i(x0, 1) + Vector2i(r.position), Vector2i(r.size)), Color.WHITE)
			var glyph := ch.unicode_at(0)
			var adv := metrics.get_char_size(glyph, size).x
			ff.set_glyph_advance(0, size, glyph, Vector2(adv, 0))
			ff.set_glyph_offset(0, key, glyph, Vector2(roundf((adv - w) * 0.5), -h))
			ff.set_glyph_size(0, key, glyph, Vector2(w, h))
			ff.set_glyph_uv_rect(0, key, glyph, Rect2(x0, 1, w, h))
			ff.set_glyph_texture_idx(0, key, glyph, 0)
		ff.set_texture_image(0, key, 0, img)
	return ff


## M47.6b: the dev desktop's and the dev-chat's sans font, made in code like mono_font().
static var _sans: SystemFont
static var _sans_bold: SystemFont


static func sans_font(bold := false) -> Font:
	if bold:
		if _sans_bold == null:
			_sans_bold = SystemFont.new()
			_sans_bold.font_names = PackedStringArray(["Segoe UI", "Inter", "DejaVu Sans", "Arial", "sans-serif"])
			_sans_bold.font_weight = 700
			_sans_bold.fallbacks = [ThemeDB.fallback_font]
		return _sans_bold
	if _sans == null:
		_sans = SystemFont.new()
		_sans.font_names = PackedStringArray(["Segoe UI", "Inter", "DejaVu Sans", "Arial", "sans-serif"])
		_sans.fallbacks = [ThemeDB.fallback_font]
	return _sans


## A key chip Label ("1", "Enter"): the KeyChip variation.
static func key_chip(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = KEY_CHIP
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## M66.1: labels drawn over a paper arena (Minimal's floor while the flat HUD shows): their light
## type turns ink (MinimalArt.text_color) and loses its outline; off puts back what they had.
## Called every frame by their owner (a colour set since then is inked again; it is idempotent).
static func paper_labels(labels: Array, on: bool) -> void:
	for l: Label in labels:
		if l == null:
			continue
		var was := l.has_meta(&"paper_keep")
		if on:
			if not was:
				l.set_meta(&"paper_keep", [l.has_theme_color_override(&"font_color"), l.get_theme_color(&"font_color"),
						l.get_theme_constant(&"outline_size")])
			var c := l.get_theme_color(&"font_color")
			var ink := MinimalArt.text_color(c)
			if ink != c or not l.has_theme_color_override(&"font_color"):
				l.add_theme_color_override(&"font_color", ink)
			if l.get_theme_constant(&"outline_size") != 0:
				l.add_theme_constant_override(&"outline_size", 0)
		elif was:
			var k: Array = l.get_meta(&"paper_keep")
			if bool(k[0]):
				l.add_theme_color_override(&"font_color", k[1])
			else:
				l.remove_theme_color_override(&"font_color")
			l.add_theme_constant_override(&"outline_size", int(k[2]))
			l.remove_meta(&"paper_keep")
