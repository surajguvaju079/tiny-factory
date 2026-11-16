extends Control

const Formatter = preload("res://scripts/number_formatter.gd")
const AdmobScript = preload("res://scripts/admob.gd")

@onready var coins_label: Label = $Layout/TopBar/TopBarContent/CoinsLabel
@onready var production_label: Label = $Layout/TopBar/TopBarContent/ProductionLabel
@onready var boost_button: Button = $Layout/Controls/BoostButton
@onready var prestige_button: Button = $Layout/Controls/PrestigeButton
@onready var production_timer: Timer = $ProductionTimer
@onready var offline_popup: PopupPanel = $OfflinePopup
@onready var prestige_popup: PopupPanel = $PrestigePopup
@onready var admob_node: AdmobScript = $Admob
@onready var message_label: Label = $MessageLabel
@onready var message_timer: Timer = $MessageTimer

var _last_tick_ms: int = 0


func _ready() -> void:
	OS.low_processor_usage_mode = true
	SaveManager.load_game()
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.building_upgraded.connect(_on_building_upgraded)
	production_timer.timeout.connect(_on_production_timer_timeout)
	prestige_button.pressed.connect(_on_prestige_pressed)
	boost_button.pressed.connect(_on_boost_pressed)
	admob_node.rewarded_ready_changed.connect(_on_rewarded_ready_changed)
	admob_node.rewarded_unavailable.connect(_on_rewarded_unavailable)
	admob_node.message_requested.connect(_show_message)
	message_timer.timeout.connect(_hide_message)
	boost_button.disabled = not admob_node.is_rewarded_ready()
	if OS.get_name() == "Android" and not admob_node.is_native_available():
		_show_message("No video available right now.")
	_refresh_labels()
	_last_tick_ms = Time.get_ticks_msec()
	production_timer.start()

	var offline_earnings: float = SaveManager.calculate_offline_earnings()
	if offline_earnings > 0.0:
		offline_popup.call_deferred("show_earnings", offline_earnings)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Keep an uncollected offline reward available on the next launch.
		if is_node_ready() and not admob_node.is_showing_rewarded() and float(offline_popup.get("pending_earnings")) <= 0.0:
			SaveManager.save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_last_tick_ms = Time.get_ticks_msec()
		if is_node_ready() and not admob_node.is_showing_rewarded() and float(offline_popup.get("pending_earnings")) <= 0.0:
			var offline_earnings: float = SaveManager.calculate_offline_earnings()
			if offline_earnings > 0.0:
				offline_popup.call_deferred("show_earnings", offline_earnings)


func _on_production_timer_timeout() -> void:
	var now_ms: int = Time.get_ticks_msec()
	# Ignore long pauses here; SaveManager awards capped offline production.
	var elapsed_seconds: float = minf(float(now_ms - _last_tick_ms) / 1000.0, 0.25)
	_last_tick_ms = now_ms
	EconomyManager.earn_coins(EconomyManager.get_total_production_per_sec() * elapsed_seconds)
	_refresh_labels()


func _refresh_labels() -> void:
	coins_label.text = "Coins: %s" % Formatter.format(GameState.coins)
	production_label.text = "%s Coins/sec" % Formatter.format(EconomyManager.get_total_production_per_sec())
	prestige_button.visible = GameState.total_coins_earned >= EconomyManager.PRESTIGE_THRESHOLD
	prestige_button.disabled = not EconomyManager.can_prestige()
	if EconomyManager.get_boost_multiplier() > 1.0:
		var minutes_left: int = ceili((GameState.boost_until_unix - Time.get_unix_time_from_system()) / 60.0)
		boost_button.text = "Boost ×2 (%dm left)" % minutes_left
	else:
		boost_button.text = "Watch Video → Boost ×2 (4h)"


func _on_coins_changed(_new_value: float) -> void:
	_refresh_labels()


func _on_building_upgraded(_index: int, _new_level: int) -> void:
	_refresh_labels()


func _on_prestige_pressed() -> void:
	if EconomyManager.can_prestige():
		prestige_popup.popup_centered()


func _on_boost_pressed() -> void:
	if not admob_node.show_rewarded(_on_boost_rewarded):
		boost_button.disabled = true
		_show_message("No video available right now.")


func _on_boost_rewarded() -> void:
	EconomyManager.activate_boost()
	SaveManager.save_game()
	_refresh_labels()
	_show_message("Production doubled for 4 hours.")


func _on_rewarded_ready_changed(is_ready: bool) -> void:
	boost_button.disabled = not is_ready


func _on_rewarded_unavailable() -> void:
	boost_button.disabled = true
	_show_message("No video available right now.")


func _show_message(message: String) -> void:
	message_label.text = message
	message_label.visible = true
	message_timer.start()


func _hide_message() -> void:
	message_label.visible = false
