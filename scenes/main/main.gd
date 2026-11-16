extends Control

const Formatter = preload("res://scripts/number_formatter.gd")
const AdmobScript = preload("res://scripts/admob.gd")

@onready var coins_label: Label = $Layout/Tabs/Factory/TopBar/TopBarContent/CoinsRow/CoinsLabel
@onready var production_label: Label = $Layout/Tabs/Factory/TopBar/TopBarContent/ProductionLabel
@onready var tabs: TabContainer = $Layout/Tabs
@onready var buy_one_button: Button = $Layout/Tabs/Factory/BuyBar/Buy1Button
@onready var buy_ten_button: Button = $Layout/Tabs/Factory/BuyBar/Buy10Button
@onready var buy_max_button: Button = $Layout/Tabs/Factory/BuyBar/BuyMaxButton
@onready var boost_button: Button = $Layout/Controls/BoostButton
@onready var prestige_button: Button = $Layout/Controls/PrestigeButton
@onready var production_timer: Timer = $ProductionTimer
@onready var offline_popup: PopupPanel = $OfflinePopup
@onready var prestige_popup: PopupPanel = $PrestigePopup
@onready var admob_node: AdmobScript = $Admob
@onready var message_label: Label = $MessageLabel
@onready var message_timer: Timer = $MessageTimer
@onready var reset_button: Button = $Layout/Tabs/Settings/SettingsContent/ResetProgressButton
@onready var reset_confirmation: ConfirmationDialog = $ResetConfirmation

var _last_tick_ms: int = 0


func _ready() -> void:
	OS.low_processor_usage_mode = true
	SaveManager.load_game()
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.building_upgraded.connect(_on_building_upgraded)
	GameState.buy_amount_changed.connect(_refresh_buy_buttons)
	buy_one_button.pressed.connect(_on_buy_one_pressed)
	buy_ten_button.pressed.connect(_on_buy_ten_pressed)
	buy_max_button.pressed.connect(_on_buy_max_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	reset_confirmation.confirmed.connect(_on_reset_confirmed)
	_style_reset_dialog()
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
	_refresh_buy_buttons(GameState.buy_amount_mode)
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


func _refresh_buy_buttons(mode: int) -> void:
	buy_one_button.button_pressed = mode == 0
	buy_ten_button.button_pressed = mode == 1
	buy_max_button.button_pressed = mode == 2


func _on_buy_one_pressed() -> void:
	EconomyManager.set_buy_amount_mode(0)
	_refresh_buy_buttons(0)


func _on_buy_ten_pressed() -> void:
	EconomyManager.set_buy_amount_mode(1)
	_refresh_buy_buttons(1)


func _on_buy_max_pressed() -> void:
	EconomyManager.set_buy_amount_mode(2)
	_refresh_buy_buttons(2)


func _on_reset_pressed() -> void:
	reset_confirmation.popup_centered()


func _style_reset_dialog() -> void:
	var confirm_button: Button = reset_confirmation.get_ok_button()
	var cancel_button: Button = reset_confirmation.get_cancel_button()
	for button in [confirm_button, cancel_button]:
		var style: StyleBox = reset_button.get_theme_stylebox("normal") if button == confirm_button else buy_one_button.get_theme_stylebox("normal")
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_stylebox_override("pressed", style)
		button.add_theme_color_override("font_color", Color("#eaeaea"))
		button.add_theme_font_size_override("font_size", 16)


func _on_reset_confirmed() -> void:
	SaveManager.reset_progress()
	tabs.current_tab = 0
	_show_message("Progress reset.")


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
