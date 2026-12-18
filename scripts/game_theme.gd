extends RefCounted

const INK = Color("#182c3b")
const PAPER = Color("#edf5ef")
const MUTED = Color("#a0b5bf")
const GOLD = Color("#f7cf87")
const MINT = Color("#a4e4c8")
const COLORS = [Color("#8cdde5"), Color("#a2e5c0"), Color("#ffc49a")]

static func box(color: Color, radius: int = 14) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.border_color = color.lightened(0.13)
	style.set_border_width_all(1)
	style.shadow_color = Color(0.01, 0.04, 0.08, 0.24)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	return style

static func create() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", PAPER)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", PAPER)
	theme.set_color("font_disabled_color", "Button", Color("#7c949f"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var color: Color = Color("#304b5d")
		if state == "hover": color = Color("#3b5c6c")
		if state == "pressed": color = Color("#243c4c")
		if state == "disabled": color = Color("#233744")
		theme.set_stylebox(state, "Button", box(color, 12))
	var focus: StyleBoxFlat = box(Color(0, 0, 0, 0), 12)
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	focus.shadow_size = 0
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("panel", "PanelContainer", box(INK, 18))
	theme.set_stylebox("panel", "PopupPanel", box(Color("#1d3444"), 22))
	theme.set_stylebox("panel", "AcceptDialog", box(INK, 18))
	theme.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	var track: StyleBoxFlat = box(Color("#142b3b"), 6)
	track.shadow_size = 0
	var fill: StyleBoxFlat = box(MINT, 6)
	fill.shadow_size = 0
	for style in [track, fill]:
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = 0
	theme.set_stylebox("background", "ProgressBar", track)
	theme.set_stylebox("fill", "ProgressBar", fill)
	return theme

static func accent(button_node: Button, color: Color = MINT) -> void:
	button_node.add_theme_stylebox_override("normal", box(color, 12))
	button_node.add_theme_stylebox_override("hover", box(color.lightened(0.08), 12))
	button_node.add_theme_stylebox_override("pressed", box(color.darkened(0.13), 12))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button_node.add_theme_color_override(key, INK)

static func label(text: String, font_size: int = 15, color: Color = PAPER) -> Label:
	var node: Label = Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node

static func button(text: String, action: Callable) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.custom_minimum_size.y = 48
	node.clip_text = true
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	node.tooltip_text = text
	node.pressed.connect(action)
	return node
