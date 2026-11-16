extends Control

const Formatter = preload("res://scripts/number_formatter.gd")

@onready var locked_view: CenterContainer = $LockedView
@onready var lab_content: ScrollContainer = $LabContent
@onready var efficiency_button: Button = $LabContent/LabMargin/UpgradeList/EfficiencyCard/Content/EfficiencyButton
@onready var auto_rush_button: Button = $LabContent/LabMargin/UpgradeList/AutoRushCard/Content/AutoRushButton
@onready var offline_cap_button: Button = $LabContent/LabMargin/UpgradeList/OfflineCapCard/Content/OfflineCapButton


func _ready() -> void:
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.lab_upgraded.connect(_refresh)
	efficiency_button.pressed.connect(_on_efficiency_pressed)
	auto_rush_button.pressed.connect(_on_auto_rush_pressed)
	offline_cap_button.pressed.connect(_on_offline_cap_pressed)
	_refresh()


func _refresh() -> void:
	var unlocked: bool = EconomyManager.can_access_lab()
	locked_view.visible = not unlocked
	lab_content.visible = unlocked
	if not unlocked:
		return
	_update_button(efficiency_button, "Efficiency", EconomyManager.EFFICIENCY_COST, GameState.efficiency_purchased)
	_update_button(auto_rush_button, "Auto-Rush", EconomyManager.AUTO_RUSH_COST, GameState.auto_rush_purchased)
	_update_button(offline_cap_button, "Offline Cap+", EconomyManager.OFFLINE_CAP_COST, GameState.offline_cap_purchased)


func _update_button(button: Button, label: String, cost: float, purchased: bool) -> void:
	button.text = "%s Purchased" % label if purchased else "Buy %s (%s)" % [label, Formatter.format(cost)]
	button.disabled = purchased or GameState.coins < cost


func _on_coins_changed(_new_value: float) -> void:
	_refresh()


func _on_efficiency_pressed() -> void:
	EconomyManager.purchase_efficiency()


func _on_auto_rush_pressed() -> void:
	EconomyManager.purchase_auto_rush()


func _on_offline_cap_pressed() -> void:
	EconomyManager.purchase_offline_cap()
