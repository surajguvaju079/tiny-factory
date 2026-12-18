extends Control

const UI = preload("res://scripts/game_theme.gd")
var index: int = 0
var phase: float = 0
var pulse: float = 0
var _machine: Texture2D
var _product: Texture2D
var _crate: Texture2D
var _worker: Texture2D
var machine_button: Button
var upgrade_button: Button
var status: Label
var title: Label
var badge: Label
var help_label: Label
var _floor_style: StyleBoxFlat
var _belt_style: StyleBoxFlat
var _last_unlocked: bool = false
signal selected(index: int)

func _ready() -> void:
	_floor_style = UI.box(Color("#203b4b"), 18)
	_belt_style = UI.box(Color("#112633"), 8)
	_belt_style.shadow_size = 0
	_machine = load("res://assets/factory/" + ["workshop", "assembler", "reactor"][index] + ".svg")
	_product = load("res://assets/factory/" + ["gear", "robot", "rocket"][index] + ".svg")
	_crate = load("res://assets/factory/crate.svg")
	_worker = load("res://assets/factory/worker.svg")
	title = UI.label("", 17)
	title.position = Vector2(16, 12)
	add_child(title)
	badge = UI.label("", 11, UI.COLORS[index])
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(badge)
	status = UI.label("", 12, UI.MUTED)
	status.position = Vector2(16, 37)
	add_child(status)
	help_label = UI.label("", 11, UI.COLORS[index])
	add_child(help_label)
	machine_button = UI.button("", _help)
	machine_button.position = Vector2(12, 58)
	machine_button.size = Vector2(142, 116)
	for state in ["normal", "hover", "pressed", "disabled"]:
		machine_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	machine_button.tooltip_text = "Help this machine make a bonus batch"
	add_child(machine_button)
	upgrade_button = UI.button("", func() -> void: selected.emit(index))
	upgrade_button.add_theme_font_size_override("font_size", 13)
	add_child(upgrade_button)
	GameState.timing_resolved.connect(_on_timing)
	resized.connect(_arrange)
	refresh()

func _arrange() -> void:
	if not is_instance_valid(title): return
	title.size = Vector2(maxf(110, size.x - 96), 24)
	badge.position = Vector2(size.x - 82, 16)
	badge.size = Vector2(64, 20)
	status.size = Vector2(size.x - 32, 20)
	upgrade_button.position = Vector2(16, 178)
	upgrade_button.size = Vector2(size.x - 32, 48)
	help_label.position = Vector2(158, 64 if _last_unlocked else 60)
	help_label.size = Vector2(maxf(90, size.x - 212), 64)

func refresh() -> void:
	var level: int = GameState.building_levels[index]
	var unlocked: bool = level > 0
	_last_unlocked = unlocked
	custom_minimum_size = Vector2(0, 240 if unlocked else 146)
	title.text = str(EconomyManager.tuning.names[index])
	badge.text = "LV %02d" % level if unlocked else "LOCKED"
	status.text = "%s  ·  %.1f / sec" % [EconomyManager.tuning.products[index], EconomyManager.get_product_rate(index)] if unlocked else "Next on your factory floor"
	upgrade_button.text = "Improve machine  →"
	upgrade_button.disabled = not unlocked
	upgrade_button.visible = unlocked
	machine_button.disabled = not unlocked or EconomyManager.cooldowns[index] > 0
	machine_button.visible = unlocked
	if unlocked:
		help_label.text = "HELP OUT\nTap the machine\nfor a bonus batch" if EconomyManager.cooldowns[index] <= 0 else "RECHARGING\nReady in %ds" % ceili(EconomyManager.cooldowns[index])
	else:
		var target: int = 3 if index == 1 else 10
		help_label.text = "OPENS AFTER\n%d deliveries\n%d / %d complete" % [target, mini(GameState.deliveries, target), target]
	_arrange()
	queue_redraw()

func _help() -> void:
	if EconomyManager.begin_timing(index): selected.emit(-index - 1)

func _on_timing(which: int, success: bool) -> void:
	if which == index and success: pulse = 1

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not EconomyManager.enabled or not _last_unlocked:
		return
	if not GameState.settings.reduced_motion:
		phase += delta * minf(2.5, 0.5 + EconomyManager.get_product_rate(index) * 0.1)
	pulse = maxf(0, pulse - delta * 2)
	queue_redraw()

func _draw() -> void:
	if not _floor_style: return
	var unlocked: bool = GameState.building_levels[index] > 0
	var tint: Color = UI.COLORS[index]
	_floor_style.bg_color = Color("#203b4b") if unlocked else Color("#1c303e")
	draw_style_box(_floor_style, Rect2(Vector2.ZERO, size))
	# Subtle floor seams sit below the artwork and never compete with text.
	for x in range(18, int(size.x), 32):
		draw_line(Vector2(x, 64), Vector2(x, 166 if unlocked else 128), Color(0.6, 0.8, 0.8, 0.035))
	var art_rect: Rect2 = Rect2(8, 56, 148, 118) if unlocked else Rect2(20, 57, 110, 88)
	var bounce: float = sin(phase * 4) * 1.2 if unlocked and not GameState.settings.reduced_motion else 0.0
	art_rect.position.y += bounce - pulse * 4
	if unlocked:
		draw_style_box(_belt_style, Rect2(126, 136, maxf(50, size.x - 144), 25))
		for roller in range(7):
			draw_circle(Vector2(133 + roller * (size.x - 158) / 6, 156), 2.5, Color("#56717d"))
		for item in range(4):
			var x: float = 130 + fmod(float(item) / 4 + phase * 0.12, 1) * maxf(50, size.x - 158)
			draw_texture_rect(_product, Rect2(x, 117, 24, 24), false)
		draw_texture_rect(_crate, Rect2(size.x - 42, 124, 32, 32), false)
	if _machine:
		draw_texture_rect(_machine, art_rect, false, Color.WHITE if unlocked else Color(0.47, 0.56, 0.6, 0.65))
	if not unlocked:
		draw_line(Vector2(18, size.y - 10), Vector2(size.x - 18, size.y - 10), Color("#334b58"), 2)
		var target: float = 3 if index == 1 else 10
		draw_line(Vector2(18, size.y - 10), Vector2(18 + (size.x - 36) * minf(1, GameState.deliveries / target), size.y - 10), tint.darkened(0.3), 2)
	for star in range(3):
		if GameState.building_levels[index] >= [5, 10, 25][star]:
			draw_circle(Vector2(36 + star * 15, 164), 3, UI.GOLD)
	if GameState.managers_hired[index]:
		draw_texture_rect(_worker, Rect2(size.x - 46, 81, 32, 43), false)
