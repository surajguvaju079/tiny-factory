extends Control

const UI = preload("res://scripts/game_theme.gd")
const LINE = preload("res://scenes/ui/factory_line.gd")
const Formatter = preload("res://scripts/number_formatter.gd")
@onready var layout: VBoxContainer = $Layout
@onready var admob: Node = $Admob
var coins_label: Label
var income_label: Label
var guide: Label
var order_button: Button
var pages: TabContainer
var lines: Array[Control] = []
var boost: Button
var message: Label
var sheet: PopupPanel
var sheet_content: VBoxContainer
var selected: int = 0
var timing_gauge: ProgressBar
var timing_button: Button
var legacy_dialog: AcceptDialog
var _refresh_clock: float = 0
var _sheet_kind: String = ""
var _sheet_refresh: Callable
var _foreground: bool = true
var _paused_for_ad: bool = false
var _message_timer: Timer
var _setting_controls: Dictionary = {}
var _nav_buttons: Array[Button] = []
var _research_buttons: Dictionary = {}
var _veil: ColorRect
var _timing_marker: ColorRect
var _delivery_bar: ProgressBar

func _ready() -> void:
	theme = UI.create()
	SaveManager.load_game()
	_build()
	resized.connect(_apply_safe_area)
	_apply_safe_area()
	GameState.building_upgraded.connect(func(_index: int, _level: int) -> void: _refresh())
	GameState.timing_resolved.connect(_timing_resolved)
	OrderManager.order_dispatched.connect(_celebrate)
	admob.message_requested.connect(_show_message)
	admob.rewarded_ready_changed.connect(func(ready: bool) -> void: boost.disabled = not ready)
	admob.rewarded_unavailable.connect(func() -> void: _show_message("No video available right now."))
	if SaveManager.legacy_pending:
		legacy_dialog = AcceptDialog.new()
		legacy_dialog.title = "Welcome to the new Tiny Factory"
		legacy_dialog.dialog_text = "A new factory adventure is here. This version uses a new economy. Start fresh? Your previous save will be archived on this device. Close the game to keep it unchanged."
		legacy_dialog.ok_button_text = "Archive old save & start"
		legacy_dialog.exclusive = true
		legacy_dialog.min_size = Vector2i(300, 200)
		add_child(legacy_dialog)
		legacy_dialog.confirmed.connect(_restart_legacy)
		legacy_dialog.popup_centered(Vector2i(320, 260))
	else:
		_start()
	_refresh()

func _start() -> void:
	if OrderManager.offers.is_empty(): OrderManager.generate_offers()
	SaveManager.prepare_offline()
	EconomyManager.enabled = true
	FactoryAudio.refresh()
	if SaveManager.pending_offline > 0: _offline_sheet()

func _apply_safe_area() -> void:
	if OS.get_name() != "Android":
		return
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var window: Vector2i = DisplayServer.window_get_size()
	if window.x <= 0 or window.y <= 0 or safe.size.x <= 0:
		return
	var scale_x: float = size.x / float(window.x)
	var scale_y: float = size.y / float(window.y)
	layout.offset_left = 10 + maxf(0, safe.position.x) * scale_x
	layout.offset_right = -10 - maxf(0, window.x - safe.end.x) * scale_x
	layout.offset_top = 8 + maxf(0, safe.position.y) * scale_y
	layout.offset_bottom = -maxf(0, window.y - safe.end.y) * scale_y

func _restart_legacy() -> void:
	SaveManager.accept_restart()
	if SaveManager.legacy_pending:
		legacy_dialog.popup_centered()
		return
	_start()

func _build() -> void:
	var brand: Label = UI.label("TINY FACTORY", 13, UI.MUTED)
	brand.add_theme_constant_override("outline_size", 0)
	_insert(brand)
	var wallet: PanelContainer = PanelContainer.new()
	wallet.add_theme_stylebox_override("panel", UI.box(Color("#203b4b"), 16))
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	var coin: TextureRect = TextureRect.new()
	coin.texture = load("res://assets/icons/coin.svg")
	coin.custom_minimum_size = Vector2(26, 26)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(coin)
	coins_label = UI.label("", 25, UI.GOLD)
	coins_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	coins_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(coins_label)
	income_label = UI.label("", 13, UI.COLORS[1])
	income_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	income_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(income_label)
	wallet.add_child(header)
	_insert(wallet)
	guide = UI.label("", 13, UI.MUTED)
	_insert(guide)
	order_button = UI.button("", _orders_sheet)
	order_button.custom_minimum_size.y = 52
	order_button.add_theme_font_size_override("font_size", 14)
	UI.accent(order_button)
	_insert(order_button)
	_delivery_bar = ProgressBar.new()
	_delivery_bar.custom_minimum_size.y = 5
	_delivery_bar.show_percentage = false
	_delivery_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_insert(_delivery_bar)
	pages = TabContainer.new()
	pages.tabs_visible = false
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_insert(pages)
	var factory: ScrollContainer = ScrollContainer.new()
	factory.name = "Factory"
	factory.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(factory)
	var floor_list: VBoxContainer = VBoxContainer.new()
	floor_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_list.add_theme_constant_override("separation", 12)
	factory.add_child(floor_list)
	for index in range(3):
		var line: Control = Control.new()
		line.set_script(LINE)
		line.set("index", index)
		floor_list.add_child(line)
		line.connect("selected", _select_machine)
		lines.append(line)
	var research: ScrollContainer = ScrollContainer.new()
	research.name = "Research"
	research.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(research)
	var research_list: VBoxContainer = VBoxContainer.new()
	research_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	research_list.add_theme_constant_override("separation", 12)
	research.add_child(research_list)
	research_list.add_child(UI.label("Small ideas. Big possibilities.", 22, UI.GOLD))
	research_list.add_child(UI.label("Permanent improvements · opens after 3 deliveries", 13, UI.MUTED))
	for entry in [["efficiency_purchased", "A little more efficient", "Every machine makes 10% more products.", "Research · 5K Coins"], ["offline_cap_purchased", "The longer night shift", "Keep earning while away for up to 24 hours.", "Research · 25K Coins"]]:
		var card: PanelContainer = PanelContainer.new()
		var content: VBoxContainer = VBoxContainer.new()
		content.add_theme_constant_override("separation", 8)
		card.add_child(content)
		content.add_child(UI.label(entry[1], 18))
		content.add_child(UI.label(entry[2], 14, UI.MUTED))
		var purchase: Button = UI.button(entry[3], _research.bind(entry[0]))
		UI.accent(purchase, UI.COLORS[0])
		content.add_child(purchase)
		_research_buttons[entry[0]] = purchase
		research_list.add_child(card)
	research_list.add_child(UI.label("A fresh beginning", 20, UI.GOLD))
	research_list.add_child(UI.label("Earn 250K Coins this run to start a new factory with +25% permanent production.", 14, UI.MUTED))
	research_list.add_child(UI.button("Start a new factory", _prestige))
	var settings_scroll: ScrollContainer = ScrollContainer.new()
	settings_scroll.name = "Settings"
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(settings_scroll)
	var settings: VBoxContainer = VBoxContainer.new()
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_scroll.add_child(settings)
	settings.add_theme_constant_override("separation", 8)
	settings.add_child(UI.label("Make yourself at home", 22, UI.GOLD))
	settings.add_child(UI.label("YOUR PLAY PREFERENCES", 11, UI.MUTED))
	for pair in [["sound", "Machine sounds"], ["ambience", "Factory ambience"], ["haptics", "Touch vibration"], ["reduced_motion", "Reduce motion"]]:
		var toggle: CheckButton = CheckButton.new()
		toggle.text = pair[1]
		toggle.custom_minimum_size.y = 48
		toggle.button_pressed = GameState.settings[pair[0]]
		_setting_controls[pair[0]] = toggle
		toggle.toggled.connect(_setting_changed.bind(pair[0]))
		settings.add_child(toggle)
	settings.add_child(UI.label("Progress is saved on this device. Gameplay works offline.", 14, UI.MUTED))
	settings.add_child(UI.button("Reset all progress", _confirm_reset))
	var navigation: HBoxContainer = HBoxContainer.new()
	for index in range(3):
		var nav: Button = UI.button(["Factory", "Research", "Settings"][index], _navigate.bind(index))
		nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav.add_theme_font_size_override("font_size", 13)
		nav.toggle_mode = true
		_nav_buttons.append(nav)
		navigation.add_child(nav)
	_insert(navigation)
	boost = UI.button("Video bonus · ×2 production for 4h", _boost)
	boost.add_theme_font_size_override("font_size", 12)
	boost.disabled = not admob.is_rewarded_ready()
	_insert(boost)
	message = UI.label("", 13, UI.GOLD)
	message.visible = false
	_insert(message)
	_message_timer = Timer.new()
	_message_timer.one_shot = true
	_message_timer.wait_time = 4
	_message_timer.timeout.connect(message.hide)
	add_child(_message_timer)
	_veil = ColorRect.new()
	_veil.color = Color(0.02, 0.06, 0.1, 0.72)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.hide()
	add_child(_veil)
	sheet = PopupPanel.new()
	sheet.theme = theme
	add_child(sheet)
	sheet_content = VBoxContainer.new()
	sheet_content.add_theme_constant_override("separation", 10)
	sheet.add_child(sheet_content)
	sheet_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet_content.offset_left = 16
	sheet_content.offset_right = -16
	sheet_content.offset_top = 16
	sheet_content.offset_bottom = -16
	sheet.about_to_popup.connect(_veil.show)
	sheet.popup_hide.connect(func() -> void: _sheet_kind = ""; _sheet_refresh = Callable(); _veil.hide())

func _insert(node: Control) -> void:
	layout.add_child(node)
	layout.move_child(node, layout.get_child_count() - 2)

func _new_sheet(kind: String, height: int = 360) -> void:
	for child in sheet_content.get_children():
		sheet_content.remove_child(child)
		child.queue_free()
	_sheet_kind = kind
	_sheet_refresh = Callable()
	sheet.popup_centered(Vector2i(320, height))
	_fit_sheet.call_deferred(kind, height)

func _fit_sheet(kind: String, minimum_height: int) -> void:
	if _sheet_kind != kind or not sheet.visible: return
	# Let wrapped text and button minimum sizes settle before sizing the window.
	await get_tree().process_frame
	if _sheet_kind != kind or not sheet.visible: return
	var height: int = maxi(minimum_height, ceili(sheet_content.get_combined_minimum_size().y) + 32)
	sheet.size = Vector2i(320, height)
	sheet.position = Vector2i((get_viewport_rect().size - Vector2(sheet.size)) * 0.5)

func _orders_sheet() -> void:
	if SaveManager.pending_offline > 0:
		_offline_sheet()
		return
	_new_sheet("orders", 420)
	sheet_content.add_child(UI.label("Delivery dock", 23, UI.GOLD))
	if OrderManager.active.is_empty():
		for index in range(OrderManager.offers.size()):
			var offer: Dictionary = OrderManager.offers[index]
			var offer_button: Button = UI.button("%s\n~%ds  ·  +%s Coins" % [offer.title, offer.duration, Formatter.format(offer.reward)], _accept_order.bind(index))
			offer_button.custom_minimum_size.y = 70
			offer_button.add_theme_font_size_override("font_size", 14)
			if index == 0: UI.accent(offer_button)
			sheet_content.add_child(offer_button)
	else:
		var progress: Label = UI.label("", 17)
		sheet_content.add_child(progress)
		var dispatch_button: Button = UI.button("Dispatch delivery", _dispatch)
		UI.accent(dispatch_button, UI.GOLD)
		sheet_content.add_child(dispatch_button)
		_sheet_refresh = func() -> void:
			if OrderManager.active.is_empty(): return
			var contract: Dictionary = OrderManager.active
			var text: String = str(contract.title) + "\n"
			for index in range(3):
				if contract.requirements[index] > 0:
					text += "%s: %d / %d\n" % [EconomyManager.tuning.products[index], int(contract.progress[index]), int(contract.requirements[index])]
			progress.text = text
			dispatch_button.disabled = not OrderManager.is_complete()
		_sheet_refresh.call()
		sheet_content.add_child(UI.button("Abandon order", func() -> void: OrderManager.abandon(); _orders_sheet()))
	sheet_content.add_child(UI.button("Back to factory", sheet.hide))

func _accept_order(index: int) -> void:
	OrderManager.accept_order(index)
	sheet.hide()
	FactoryAudio.play()

func _dispatch() -> void:
	if OrderManager.dispatch(): sheet.hide()

func _select_machine(index: int) -> void:
	if index < 0:
		_timing_sheet(-index - 1)
		return
	selected = index
	_new_sheet("upgrade", 390)
	sheet_content.add_child(UI.label(str(EconomyManager.tuning.names[index]), 24, UI.COLORS[index]))
	var details: Label = UI.label("", 15)
	sheet_content.add_child(details)
	var buy_modes: HBoxContainer = HBoxContainer.new()
	for mode in range(3):
		var mode_button: Button = UI.button(["Buy 1", "Buy 10", "Buy Max"][mode], func() -> void: EconomyManager.set_buy_amount_mode(mode))
		mode_button.toggle_mode = true
		mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_modes.add_child(mode_button)
	sheet_content.add_child(buy_modes)
	var upgrade: Button = UI.button("", _upgrade)
	UI.accent(upgrade, UI.COLORS[index])
	sheet_content.add_child(upgrade)
	var manager: Button = UI.button("", func() -> void: EconomyManager.try_hire_manager(selected))
	sheet_content.add_child(manager)
	_sheet_refresh = func() -> void:
		var quote: Dictionary = EconomyManager.get_upgrade_quote(selected)
		var level: int = GameState.building_levels[selected]
		var next: int = 5 if level < 5 else 10 if level < 10 else 25 if level < 25 else 0
		details.text = "Level %d · %.1f Coins/sec\n%s" % [level, EconomyManager.get_production_per_sec(selected), "New machine detail at Lv.%d" % next if next else "Fully decorated!"]
		upgrade.text = "Upgrade +%d · %s Coins" % [quote.levels, Formatter.format(quote.cost)] if is_finite(quote.cost) else "Upgrade unavailable"
		upgrade.disabled = quote.levels <= 0 or GameState.coins < quote.cost
		manager.text = "Manager hired" if GameState.managers_hired[selected] else "Hire manager · %s" % Formatter.format(EconomyManager.get_manager_cost(selected))
		manager.disabled = GameState.managers_hired[selected] or GameState.deliveries < 1 or GameState.coins < EconomyManager.get_manager_cost(selected)
		for mode in range(3):
			var mode_button: Button = buy_modes.get_child(mode)
			mode_button.set_pressed_no_signal(GameState.buy_amount_mode == mode)
			mode_button.add_theme_color_override("font_pressed_color", UI.MINT)
	_sheet_refresh.call()
	sheet_content.add_child(UI.button("Back", sheet.hide))

func _upgrade() -> void:
	if EconomyManager.try_upgrade(selected):
		FactoryAudio.play(520)
		PopupManager.spawn_popup("Level %d!" % GameState.building_levels[selected], get_viewport_rect().size * 0.5, UI.GOLD)

func _timing_sheet(index: int) -> void:
	_new_sheet("timing", 290)
	sheet_content.add_child(UI.label("Help the " + str(EconomyManager.tuning.names[index]), 22, UI.GOLD))
	sheet_content.add_child(UI.label("Stop the marker inside the mint zone.\nA perfect tap makes a bonus batch!", 15, UI.MUTED))
	timing_gauge = ProgressBar.new()
	timing_gauge.custom_minimum_size.y = 32
	timing_gauge.max_value = 100
	timing_gauge.show_percentage = false
	timing_gauge.add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	# The target and marker use the exact same normalized positions as the game.
	var target: ColorRect = ColorRect.new()
	target.color = Color("#70bfa3")
	target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.anchor_left = 0.375
	target.anchor_right = 0.625
	target.anchor_bottom = 1
	timing_gauge.add_child(target)
	_timing_marker = ColorRect.new()
	_timing_marker.color = Color("#fff3ce")
	_timing_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timing_marker.size = Vector2(4, 32)
	timing_gauge.add_child(_timing_marker)
	sheet_content.add_child(timing_gauge)
	timing_button = UI.button("STOP", func() -> void: EconomyManager.resolve_timing())
	UI.accent(timing_button, UI.GOLD)
	sheet_content.add_child(timing_button)

func _timing_resolved(index: int, success: bool) -> void:
	if success:
		PopupManager.spawn_popup("Bonus batch! +%s" % Formatter.format(EconomyManager.get_production_per_sec(index) * 5), get_viewport_rect().size * 0.5, UI.COLORS[1])
	_show_message("Perfect! A bonus batch is on the belt." if success else "Keep it moving! Try again in 8 seconds.")
	if _sheet_kind == "timing": sheet.hide()

func _offline_sheet() -> void:
	_new_sheet("offline", 320)
	sheet_content.add_child(UI.label("The night shift kept busy", 24, UI.GOLD))
	sheet_content.add_child(UI.label("Your factory made %s Coins while you were away." % Formatter.format(SaveManager.pending_offline), 20))
	var collect: Button = UI.button("Collect earnings", func() -> void: SaveManager.claim_offline(); sheet.hide())
	UI.accent(collect)
	sheet_content.add_child(collect)
	sheet_content.add_child(UI.button("Optional video · double", _offline_video))

func _offline_video() -> void:
	if not admob.show_rewarded(_offline_reward):
		SaveManager.claim_offline()
		sheet.hide()
		_show_message("No video available. Normal earnings collected.")

func _offline_reward() -> void:
	SaveManager.claim_offline(2)
	sheet.hide()

func _boost() -> void:
	if not admob.show_rewarded(EconomyManager.activate_boost): _show_message("No video available right now.")

func _research(key: String) -> void:
	if GameState.get(key): _show_message("Already researched. Your improvement is permanent.")
	elif EconomyManager.purchase_research(key): _show_message("Research complete!"); FactoryAudio.play(720)
	else: _show_message("Complete 3 deliveries and save enough Coins first.")

func _prestige() -> void:
	if not EconomyManager.can_prestige():
		_show_message("Earn %s / 250K Coins this run." % Formatter.format(GameState.coins_earned_this_run))
		return
	_confirm("Start a new factory?", "Restart machines and deliveries for a permanent +25% production. Research stays.", func() -> void: EconomyManager.do_prestige(); _refresh())

func _confirm_reset() -> void:
	_confirm("Reset all progress?", "This deletes this factory, research, and prestige. This cannot be undone.", func() -> void: SaveManager.reset_progress(); pages.current_tab = 0; _refresh())

func _confirm(title_text: String, body: String, action: Callable) -> void:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = title_text
	dialog.dialog_text = body
	add_child(dialog)
	dialog.confirmed.connect(action)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(320, 200))

func _setting_changed(value: bool, key: String) -> void:
	GameState.settings[key] = value
	GameState.settings_changed.emit()
	SaveManager.save_game()

func _navigate(index: int) -> void:
	pages.current_tab = index
	FactoryAudio.play(340)

func _celebrate(reward: float) -> void:
	_show_message("Delivery sent! +%s Coins" % Formatter.format(reward))
	if GameState.settings.reduced_motion: return
	for index in range(16):
		var piece: ColorRect = ColorRect.new()
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.color = UI.COLORS[index % 3]
		piece.size = Vector2(6, 9)
		piece.position = Vector2(size.x * 0.5, 120)
		add_child(piece)
		var tween: Tween = piece.create_tween().set_parallel()
		tween.tween_property(piece, "position", Vector2(float(index) * size.x / 16, 280), 0.9)
		tween.tween_property(piece, "modulate:a", 0.0, 0.9)
		tween.finished.connect(piece.queue_free)
	var cart: TextureRect = TextureRect.new()
	cart.texture = load("res://assets/factory/truck.svg")
	cart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cart.size = Vector2(144, 80)
	cart.position = Vector2(10, 150)
	cart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cart)
	var travel: Tween = cart.create_tween()
	travel.tween_property(cart, "position:x", size.x + 100, 1.3)
	travel.finished.connect(cart.queue_free)

func _show_message(text: String) -> void:
	message.text = text
	message.show()
	_message_timer.start()

func _refresh() -> void:
	for index in range(_nav_buttons.size()):
		var active: bool = pages.current_tab == index
		_nav_buttons[index].set_pressed_no_signal(active)
		_nav_buttons[index].add_theme_color_override("font_pressed_color", UI.MINT)
	for key in _research_buttons:
		var purchase: Button = _research_buttons[key]
		var cost: float = EconomyManager.tuning.efficiency_cost if key == "efficiency_purchased" else EconomyManager.tuning.offline_cap_cost
		purchase.disabled = GameState.get(key) or GameState.deliveries < 3 or GameState.coins < cost
		purchase.text = "Researched  ✓" if GameState.get(key) else "Opens after 3 deliveries" if GameState.deliveries < 3 else "Research · %s Coins" % Formatter.format(cost)
	for key in _setting_controls:
		_setting_controls[key].set_pressed_no_signal(GameState.settings[key])
	coins_label.text = Formatter.format(GameState.coins)
	income_label.text = "EARNING\n+%s / sec" % Formatter.format(EconomyManager.get_total_production_per_sec())
	var steps: Array[String] = ["Welcome! Choose your first delivery below.", "Tap the Workshop machine to help make a batch.", "Great! Finish your order, then dispatch it.", "Improve a machine with your delivery earnings.", "Your little factory is growing."]
	guide.text = steps[clampi(GameState.tutorial_step, 0, 4)]
	if GameState.tutorial_step >= 4:
		guide.text = "%d deliveries · %s" % [GameState.deliveries, "Assembler opens at 3" if GameState.deliveries < 3 else "Reactor opens at 10" if GameState.deliveries < 10 else "All lines open · build your next factory"]
	order_button.text = "Choose a delivery  →" if OrderManager.active.is_empty() else "Delivery ready! Dispatch  →" if OrderManager.is_complete() else "Packing: " + str(OrderManager.active.title)
	if not OrderManager.active.is_empty() and not OrderManager.is_complete():
		var done: float = 0
		var required: float = 0
		for index in range(3):
			done += float(OrderManager.active.progress[index])
			required += float(OrderManager.active.requirements[index])
		order_button.text = "Packing %d%% · %s" % [int(100 * done / maxf(1, required)), OrderManager.active.title]
		_delivery_bar.value = 100 * done / maxf(1, required)
	else:
		_delivery_bar.value = 100 if OrderManager.is_complete() else 0
	_delivery_bar.visible = not OrderManager.active.is_empty()
	if SaveManager.pending_offline > 0:
		order_button.text = "Collect night-shift earnings  →"
	for line in lines: line.call("refresh")
	if _sheet_refresh.is_valid() and sheet.visible: _sheet_refresh.call()

func _process(delta: float) -> void:
	_refresh_clock += delta
	if _refresh_clock > 0.15:
		_refresh_clock = 0
		_refresh()
	if _sheet_kind == "timing" and is_instance_valid(timing_gauge):
		timing_gauge.value = EconomyManager.timing_marker() * 100
		if is_instance_valid(_timing_marker):
			_timing_marker.position.x = EconomyManager.timing_marker() * maxf(0, timing_gauge.size.x - 4)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		_foreground = false
		_paused_for_ad = admob.is_showing_rewarded()
		EconomyManager.enabled = false
		if not SaveManager.legacy_pending: SaveManager.save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and not _foreground:
		_foreground = true
		if not SaveManager.legacy_pending:
			if not _paused_for_ad:
				SaveManager.load_game()
				SaveManager.prepare_offline()
			EconomyManager.enabled = true
			FactoryAudio.refresh()
			if not _paused_for_ad and SaveManager.pending_offline > 0: _offline_sheet()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		SaveManager.save_game()
