extends PanelContainer

const Formatter = preload("res://scripts/number_formatter.gd")

@export_range(0, 2) var building_index: int = 0

const BUILDING_NAMES: Array[String] = ["Workshop", "Assembler", "Reactor"]
const MILESTONE_LEVELS: Array[int] = [5, 10, 25]
const MILESTONE_MULTIPLIERS: Array[String] = ["×1.5", "×2", "×3"]

@onready var name_label: Label = $Content/Details/NameLabel
@onready var level_label: Label = $Content/Details/LevelLabel
@onready var production_label: Label = $Content/Details/ProductionLabel
@onready var milestone_label: Label = $Content/Details/MilestoneLabel
@onready var upgrade_button: Button = $Content/UpgradeButton


func _ready() -> void:
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.building_upgraded.connect(_on_building_upgraded)
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	_refresh()


func _refresh() -> void:
	var level: int = GameState.building_levels[building_index]
	name_label.text = BUILDING_NAMES[building_index]
	level_label.text = "Level %d" % level if level > 0 else "Locked"
	production_label.text = "%s Coins/sec" % Formatter.format(EconomyManager.get_production_per_sec(building_index))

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
	var cost: float = EconomyManager.get_upgrade_cost(building_index)
	upgrade_button.text = "Upgrade (%s)" % Formatter.format(cost)
	upgrade_button.disabled = GameState.coins < cost


func _on_upgrade_pressed() -> void:
	if GameState.building_levels[building_index] == 0:
		EconomyManager.try_unlock(building_index)
	else:
		EconomyManager.try_upgrade(building_index)


func _on_coins_changed(_new_value: float) -> void:
	_refresh()


func _on_building_upgraded(_index: int, _new_level: int) -> void:
	_refresh()
