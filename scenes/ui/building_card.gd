extends PanelContainer

const Formatter = preload("res://scripts/number_formatter.gd")

@export_range(0, 2) var building_index: int = 0

const BUILDING_NAMES: Array[String] = ["Workshop", "Assembler", "Reactor"]
const MILESTONE_LEVELS: Array[int] = [5, 10, 25]
const MILESTONE_MULTIPLIERS: Array[String] = ["×1.5", "×2", "×3"]

@onready var name_badge: PanelContainer = $Content/Details/NameBadge
@onready var icon: TextureRect = $Content/Icon
@onready var name_label: Label = $Content/Details/NameBadge/NameLabel
@onready var level_label: Label = $Content/Details/LevelLabel
@onready var production_label: Label = $Content/Details/ProductionLabel
@onready var milestone_label: Label = $Content/Details/MilestoneLabel
@onready var upgrade_button: Button = $Content/Actions/UpgradeButton
@onready var hire_manager_button: Button = $Content/Actions/HireManagerButton

var _badge_style: StyleBoxFlat
var _badge_tween: Tween
var _last_badge_tier: int = -1


func _ready() -> void:
	match building_index:
		0:
			icon.texture = load("res://assets/icons/workshop.svg") as Texture2D
		1:
			icon.texture = load("res://assets/icons/assembler.svg") as Texture2D
		2:
			icon.texture = load("res://assets/icons/reactor.svg") as Texture2D
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.building_upgraded.connect(_on_building_upgraded)
	GameState.manager_hired.connect(_on_manager_hired)
	GameState.lab_upgraded.connect(_refresh)
	GameState.buy_amount_changed.connect(_on_buy_amount_changed)
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	hire_manager_button.pressed.connect(_on_hire_manager_pressed)
	_badge_style = name_badge.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	name_badge.add_theme_stylebox_override("panel", _badge_style)
	_refresh()


func _refresh() -> void:
	var level: int = GameState.building_levels[building_index]
	icon.modulate = Color(0.3, 0.3, 0.3, 1.0) if level == 0 else Color(1, 1, 1, 1)
	_update_badge(level)
	name_label.text = BUILDING_NAMES[building_index]
	level_label.text = "Level %d" % level if level > 0 else "Locked"
	var production: float = EconomyManager.get_production_per_sec(building_index)
	if GameState.efficiency_purchased:
		production *= 1.10
	production_label.text = "%s Coins/sec" % Formatter.format(production)
	_refresh_manager()

	if level == 0:
		var prerequisite: int = building_index - 1
		milestone_label.text = "Requires %s Lv.10" % BUILDING_NAMES[prerequisite]
		upgrade_button.text = "Unlock (%s)" % Formatter.format(EconomyManager.get_unlock_cost(building_index))
		upgrade_button.disabled = GameState.building_levels[prerequisite] < 10 or GameState.coins < EconomyManager.get_unlock_cost(building_index)
		return

	milestone_label.text = "All milestones reached"
	for i in range(MILESTONE_LEVELS.size()):
		if level < MILESTONE_LEVELS[i]:
			milestone_label.text = "Next: Lv.%d → %s" % [MILESTONE_LEVELS[i], MILESTONE_MULTIPLIERS[i]]
			break
	var quote: Dictionary = EconomyManager.get_upgrade_quote(building_index)
	var count: int = quote["levels"]
	var cost: float = quote["cost"]
	if not is_finite(cost):
		upgrade_button.text = "Upgrade unavailable"
		upgrade_button.disabled = true
		return
	match GameState.buy_amount_mode:
		1:
			upgrade_button.text = "Upgrade x10 (%s)" % Formatter.format(cost)
		2:
			upgrade_button.text = "Upgrade Max x%d (%s)" % [count, Formatter.format(cost)] if count > 0 else "Upgrade Max (Need %s)" % Formatter.format(cost)
		_:
			upgrade_button.text = "Upgrade (%s)" % Formatter.format(cost)
	upgrade_button.disabled = count <= 0 or GameState.coins < cost


func _update_badge(level: int) -> void:
	var tier: int = 0
	var target: Color = Color("#2a2a3e")
	if level >= 50:
		tier = 3
		target = Color("#f5c518")
	elif level >= 25:
		tier = 2
		target = Color("#533483")
	elif level >= 10:
		tier = 1
		target = Color("#4a90d9")
	if tier == _last_badge_tier:
		return
	_last_badge_tier = tier
	name_label.add_theme_color_override("font_color", Color("#1a1a2e") if tier == 3 else Color("#eaeaea"))
	if _badge_tween and _badge_tween.is_running():
		_badge_tween.kill()
	_badge_tween = create_tween()
	_badge_tween.tween_property(_badge_style, "bg_color", target, 0.25)


func _refresh_manager() -> void:
	if GameState.managers_hired[building_index]:
		hire_manager_button.text = "Manager Hired"
		hire_manager_button.disabled = true
		return
	var manager_cost: float = EconomyManager.get_manager_cost(building_index)
	hire_manager_button.text = "Hire Manager (%s)" % Formatter.format(manager_cost)
	hire_manager_button.disabled = GameState.building_levels[building_index] <= 0 or GameState.coins < manager_cost


func _on_upgrade_pressed() -> void:
	var old_level: int = GameState.building_levels[building_index]
	if old_level == 0:
		EconomyManager.try_unlock(building_index)
	else:
		EconomyManager.try_upgrade(building_index)
	var new_level: int = GameState.building_levels[building_index]
	if new_level > old_level:
		PopupManager.spawn_popup("Level %d!" % new_level, upgrade_button.get_global_rect().get_center(), Color("#f5c518"))


func _on_hire_manager_pressed() -> void:
	EconomyManager.try_hire_manager(building_index)


func _on_coins_changed(_new_value: float) -> void:
	_refresh()


func _on_building_upgraded(_index: int, _new_level: int) -> void:
	_refresh()


func _on_manager_hired(_index: int) -> void:
	_refresh_manager()


func _on_buy_amount_changed(_mode: int) -> void:
	_refresh()
