class_name Look
## How the game's panels, pop-ups and text boxes look: a sale bill. Cream paper ruled round
## in ink, the text in ink (Bitter), the headings in red wood type (Alfa Slab One), the chosen
## line underlined in red. Text over the world (the HUD) stays white and gold, in the same type.
## The fonts are in fonts/, under the SIL Open Font License (fonts/LICENSE-*.txt).

const PAPER := Color(0.95, 0.91, 0.8)
const SLIP := Color(0.98, 0.95, 0.86)  ## a lighter paper: the notebook, the pop-ups, a text box
const INK := Color(0.17, 0.12, 0.09)
const SOFT := Color(0.4, 0.32, 0.25)  ## the lesser lines
const KEYS := Color(0.45, 0.37, 0.3)  ## the keys at the foot of a panel
const RED := Color(0.7, 0.12, 0.09)  ## headings, the chosen line, what matters most
const BAD := RED  ## a loss, over your top bid
const GOOD := Color(0.13, 0.42, 0.17)  ## yours, on your order
const BROWN := Color(0.52, 0.3, 0.08)  ## a buyer's tell
const GOLD := Color(1.0, 0.85, 0.3)  ## over the world (the HUD): what's worth seeing
const BODY_FONT := "res://fonts/Bitter.ttf"
const HEADING_FONT := "res://fonts/AlfaSlabOne.ttf"
const BODY_WEIGHT := 600  ## Bitter's a variable font: semibold

static var _font: Font
static var _heading: Font
static var _theme: Theme
static var _lines := {}  ## line_box()'s four


## The text's type: Bitter, semibold (with the arrows and triangles from fonts/symbols.ttf).
static func font() -> Font:
	if _font == null:
		var fv := FontVariation.new()
		fv.base_font = load(BODY_FONT)
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): BODY_WEIGHT}
		fv.fallbacks = _fallbacks()
		_font = fv
	return _font


## The headings' type: Alfa Slab One, a wood type like a sale bill's.
static func heading_font() -> Font:
	if _heading == null:
		var fv := FontVariation.new()
		fv.base_font = load(HEADING_FONT)
		fv.spacing_glyph = 1
		fv.fallbacks = _fallbacks()
		_heading = fv
	return _heading


static func _fallbacks() -> Array[Font]:
	var out: Array[Font] = [load(Settings.SYMBOLS)]
	if ThemeDB.fallback_font:
		out.append(ThemeDB.fallback_font)
	return out


## What's on the paper: the type, ink, the buttons, a text box, a rule.
static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(state, "Button", INK)
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", SLIP)
	t.set_color("font_disabled_color", "Button", Color(SOFT, 0.5))
	t.set_stylebox("normal", "Button", _button(Color(1, 1, 1, 0.35), INK))
	t.set_stylebox("hover", "Button", _button(Color(1, 1, 1, 0.7), INK))
	t.set_stylebox("pressed", "Button", _button(RED, RED))
	t.set_stylebox("hover_pressed", "Button", _button(RED, RED))
	t.set_stylebox("disabled", "Button", _button(Color(1, 1, 1, 0.0), Color(SOFT, 0.4)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	var box := _button(SLIP, INK)
	box.content_margin_left = 10
	box.content_margin_right = 10
	t.set_stylebox("normal", "LineEdit", box)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = RED
	focus.set_corner_radius_all(2)
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(SOFT, 0.7))
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(RED, 0.25))
	t.set_color("font_selected_color", "LineEdit", INK)
	var rule := StyleBoxLine.new()
	rule.color = Color(SOFT, 0.45)
	rule.thickness = 1
	t.set_stylebox("separator", "HSeparator", rule)
	t.set_constant("separation", "HSeparator", 8)
	_theme = t
	return t


static func _button(fill: Color, edge: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_border_width_all(2)
	b.border_color = edge
	b.set_corner_radius_all(2)
	b.content_margin_left = 18
	b.content_margin_right = 18
	b.content_margin_top = 6
	b.content_margin_bottom = 6
	return b


## A sheet of paper for a panel: ruled round in ink, a shadow under it. `slip`: the lighter
## paper (the notebook, a pop-up).
static func paper(margin: float, slip := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(SLIP if slip else PAPER, 0.98)
	style.set_border_width_all(2)
	style.border_color = INK
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 10
	style.shadow_offset = Vector2(2, 4)
	style.set_content_margin_all(margin)
	return style


## Puts `panel` on paper, with the paper's type and colors for all that's in it.
static func on_paper(panel: PanelContainer, margin: float, slip := false) -> StyleBoxFlat:
	var style := paper(margin, slip)
	panel.add_theme_stylebox_override("panel", style)
	panel.theme = theme()
	return style


## A heading: red, in the wood type.
static func heading(label: Label) -> Label:
	label.add_theme_font_override("font", heading_font())
	label.add_theme_color_override("font_color", RED)
	return label


## A red rule, under a panel's heading.
static func rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = RED
	line.custom_minimum_size = Vector2(0, 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## A menu's line: the chosen one with a red underline on a red tint, the rest bare (the same
## room round each). `tight`: no room above and below (a menu with a lot on it).
static func line_box(chosen: bool, tight := false) -> StyleBox:
	var key := int(chosen) * 2 + int(tight)
	if not _lines.has(key):
		_lines[key] = _line_box(chosen, tight)
	return _lines[key]


static func _line_box(chosen: bool, tight: bool) -> StyleBox:
	var box: StyleBox = StyleBoxEmpty.new()
	if chosen:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(RED, 0.1)
		flat.border_width_bottom = 2
		flat.border_color = RED
		box = flat
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 0 if tight else 4
	box.content_margin_bottom = 0 if tight else 4
	return box


## Text over the world (the HUD): the type, with a thin outline and a soft shadow to read
## against the sky and the road. Big text (34 and up) in the wood type.
static func over_world(label: Label, size: int) -> Label:
	label.add_theme_font_override("font", heading_font() if size >= 34 else font())
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 6)
	return label
