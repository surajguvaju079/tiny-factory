extends Control

const UI = preload("res://scripts/game_theme.gd")
var index: int = 0
var phase: float = 0
var pulse: float = 0
var _icon: Texture2D
var machine_button: Button
var upgrade_button: Button
var status: Label
var title: Label
var help_label: Label
var _floor_style: StyleBoxFlat
var _belt_style: StyleBoxFlat
var _machine_style: StyleBoxFlat
var _worker_style: StyleBoxFlat
signal selected(index: int)

func _ready() -> void:
	custom_minimum_size = Vector2(0, 204)
	_floor_style = UI.box(Color("#20384c"), 16)
	_belt_style = UI.box(Color("#102437"), 12)
	_machine_style = UI.box(UI.COLORS[index].darkened(0.5), 16)
	_worker_style = UI.box(UI.COLORS[index], 4)
	_icon = load("res://assets/icons/" + ["workshop", "assembler", "reactor"][index] + ".svg")
	title = UI.label("", 17)
	title.position = Vector2(14, 10)
	title.size = Vector2(300, 24)
	add_child(title)
	status = UI.label("", 12, UI.MUTED)
	status.position = Vector2(14, 36)
	status.size = Vector2(300, 22)
	add_child(status)
	help_label = UI.label("", 12, UI.COLORS[index])
	help_label.position = Vector2(130, 66)
	help_label.size = Vector2(170, 30)
	add_child(help_label)
	machine_button = UI.button("", _help)
	machine_button.position = Vector2(10, 60)
	machine_button.size = Vector2(110, 94)
	machine_button.modulate.a = 0.01
	add_child(machine_button)
	upgrade_button = UI.button("", func() -> void: selected.emit(index))
	upgrade_button.position = Vector2(14, 155)
	add_child(upgrade_button)
	GameState.timing_resolved.connect(_on_timing)
	refresh()

func refresh() -> void:
	var level: int = GameState.building_levels[index]
	title.text = str(EconomyManager.tuning.names[index]) + ("  •  Lv.%d" % level if level > 0 else "  •  Coming soon")
	status.text = "%s · %.1f / sec" % [EconomyManager.tuning.products[index], EconomyManager.get_product_rate(index)] if level > 0 else "Complete %d deliveries to open" % (3 if index == 1 else 10)
	upgrade_button.text = "Improve machine  ↗" if level > 0 else "Unlock at %d deliveries" % (3 if index == 1 else 10)
	upgrade_button.disabled = level == 0
	machine_button.disabled = level == 0
	help_label.text = "Tap machine to help  ←" if level > 0 and EconomyManager.cooldowns[index] <= 0 else "Ready in %ds" % ceili(EconomyManager.cooldowns[index]) if level > 0 else "A new friend is on the way"

func _help() -> void:
	if EconomyManager.begin_timing(index):
		selected.emit(-index - 1)

func _on_timing(which: int, success: bool) -> void:
	if which == index and success:
		pulse = 1

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not EconomyManager.enabled:
		return
	if not GameState.settings.reduced_motion:
		phase += delta * minf(2.5, 0.5 + EconomyManager.get_product_rate(index) * 0.1)
	pulse = maxf(0, pulse - delta * 2)
	queue_redraw()

func _draw() -> void:
	var unlocked: bool = GameState.building_levels[index] > 0
	var tint: Color = UI.COLORS[index] if unlocked else Color("#425467")
	draw_style_box(_floor_style, Rect2(Vector2.ZERO, size))
	# Floor tiles and a fixed pool of six products keep drawing cost bounded.
	for x in range(16, int(size.x), 24):
		draw_line(Vector2(x, 60), Vector2(x, 148), Color(0.6, 0.8, 0.8, 0.045))
	draw_style_box(_belt_style, Rect2(112, 104, maxf(80, size.x - 130), 36))
	for roller in range(7):
		var roller_x: float = 120 + roller * (size.x - 145) / 6
		draw_circle(Vector2(roller_x, 133), 4, Color("#496576"))
	if unlocked:
		for item in range(6):
			var x: float = 116 + fmod(float(item) / 6 + phase * 0.16, 1) * maxf(70, size.x - 145)
			var y: float = 112 - (sin(phase * 4 + item) * 2 if not GameState.settings.reduced_motion else 0)
			if index == 0:
				draw_circle(Vector2(x, y), 7, tint)
				draw_circle(Vector2(x, y), 3, UI.INK)
			elif index == 1:
				draw_rect(Rect2(x - 6, y - 8, 12, 14), tint)
				draw_circle(Vector2(x - 2, y - 4), 1.5, UI.INK)
				draw_circle(Vector2(x + 3, y - 4), 1.5, UI.INK)
			else:
				draw_colored_polygon(PackedVector2Array([Vector2(x, y - 11), Vector2(x + 7, y + 5), Vector2(x - 7, y + 5)]), tint)
	var bounce: float = sin(phase * 5) * 2 if unlocked and not GameState.settings.reduced_motion else 0.0
	_machine_style.bg_color = tint.darkened(0.5)
	draw_style_box(_machine_style, Rect2(17, 64 + bounce - pulse * 5, 88, 80))
	if _icon:
		draw_texture_rect(_icon, Rect2(29, 68 + bounce - pulse * 5, 64, 64), false, Color.WHITE if unlocked else Color(0.35, 0.35, 0.35))
	var level: int = GameState.building_levels[index]
	for star in range(3):
		if level >= [5, 10, 25][star]:
			draw_circle(Vector2(37 + star * 18, 141), 4, UI.GOLD)
			# Add physical fittings as the machine reaches its visual milestones.
			draw_rect(Rect2(23 + star * 24, 60 + bounce, 16, 6), UI.GOLD.darkened(star * 0.12))
	# A packing crate at the end makes the belt's destination visible.
	draw_rect(Rect2(size.x - 28, 113, 20, 22), Color("#bb8d63"))
	draw_line(Vector2(size.x - 18, 113), Vector2(size.x - 18, 135), Color("#f3d3a0"), 3)
	if GameState.managers_hired[index]:
		draw_circle(Vector2(size.x - 26, 80), 9, Color("#f6d1a6"))
		draw_style_box(_worker_style, Rect2(size.x - 36, 88, 20, 16))
