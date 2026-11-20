extends RefCounted

const INK = Color("#17283d")
const PAPER = Color("#eaf2ed")
const MUTED = Color("#91aeb6")
const GOLD = Color("#ffd16b")
const COLORS = [Color("#67c6f1"), Color("#80d9a4"), Color("#ffaf73")]

static func box(color: Color, radius: int = 14) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_color = Color(0, 0, 0, 0.2)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 3)
	return style

static func create() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_disabled_color", "Button", MUTED)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var color: Color = Color("#34536b")
		if state == "hover": color = Color("#49748b")
		if state == "pressed": color = Color("#9a567b")
		if state == "disabled": color = Color("#24394b")
		theme.set_stylebox(state, "Button", box(color, 8))
	theme.set_stylebox("panel", "PanelContainer", box(INK))
	theme.set_stylebox("panel", "PopupPanel", box(INK))
	theme.set_stylebox("panel", "AcceptDialog", box(INK))
	return theme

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
	node.pressed.connect(action)
	return node
