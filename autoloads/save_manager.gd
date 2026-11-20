extends Node

var save_path: String = "user://save_data.json"
const VERSION = 2
const FIELDS = ["coins", "building_levels", "total_coins_earned", "coins_earned_this_run", "prestige_points", "boost_until_unix", "efficiency_purchased", "offline_cap_purchased", "managers_hired", "buy_amount_mode", "product_totals", "deliveries", "tutorial_step", "settings"]
var legacy_pending: bool = false
var pending_offline: float = 0.0
var _saved_at: float = 0.0
var _saved_rates: Array = [0.0, 0.0, 0.0]
var _autosave: float = 0.0
var _legacy_source: String = ""

func _process(delta: float) -> void:
	if not EconomyManager.enabled:
		return
	_autosave += delta
	if _autosave >= 30:
		_autosave = 0
		save_game()

func save_game() -> void:
	if legacy_pending:
		return
	var data: Dictionary = {"version": VERSION, "saved_at": Time.get_unix_time_from_system(), "active_order": OrderManager.active, "offers": OrderManager.offers, "pending_offline": pending_offline}
	for key in FIELDS:
		data[key] = GameState.get(key)
	data["rates"] = [EconomyManager.get_product_rate(0), EconomyManager.get_product_rate(1), EconomyManager.get_product_rate(2)]
	var file: FileAccess = FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Could not write factory save")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	# Preserve a known-good previous file before atomic replacement.
	if _read(save_path) is Dictionary:
		DirAccess.copy_absolute(save_path, save_path + ".bak")
	DirAccess.rename_absolute(save_path + ".tmp", save_path)

func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return parser.data

func load_game() -> void:
	var data: Variant = _read(save_path)
	_legacy_source = save_path
	if not data is Dictionary:
		data = _read(save_path + ".bak")
		_legacy_source = save_path + ".bak"
	if not data is Dictionary:
		OrderManager.reset_orders()
		return
	if int(data.get("version", 0)) != VERSION:
		legacy_pending = true
		return
	for key in FIELDS:
		if not data.has(key):
			continue
		var value: Variant = data[key]
		var current: Variant = GameState.get(key)
		if current is Array:
			if value is Array and value.size() == 3:
				for index in range(3):
					if current[index] is bool:
						current[index] = value[index] == true
					elif (value[index] is float or value[index] is int) and is_finite(float(value[index])):
						current[index] = maxf(0, float(value[index])) if current[index] is float else clampi(int(value[index]), 0, 100000)
		elif current is bool:
			GameState.set(key, value == true)
		elif current is Dictionary and value is Dictionary:
			for setting in current:
				if value.get(setting) is bool:
					current[setting] = value[setting]
		elif (value is int or value is float) and is_finite(float(value)):
			GameState.set(key, maxf(0, float(value)) if current is float else clampi(int(value), 0, 1000000))
	GameState.building_levels[0] = maxi(1, GameState.building_levels[0])
	GameState.buy_amount_mode = clampi(GameState.buy_amount_mode, 0, 2)
	OrderManager.generate_offers()
	var contract: Variant = data.get("active_order", {})
	if _valid_contract(contract):
		OrderManager.active = contract
	var offers: Variant = data.get("offers", [])
	if offers is Array and offers.size() == 3:
		var valid: bool = true
		for offer in offers:
			valid = valid and _valid_contract(offer) and not offer.is_empty()
		if valid:
			OrderManager.offers.assign(offers)
	_saved_at = _number(data.get("saved_at", 0))
	var rates: Variant = data.get("rates", [])
	if rates is Array and rates.size() == 3:
		_saved_rates = rates.map(func(rate: Variant) -> float: return _number(rate))
	pending_offline = _number(data.get("pending_offline", 0))

func _number(value: Variant) -> float:
	return maxf(0, float(value)) if (value is float or value is int) and is_finite(float(value)) else 0.0

func _valid_contract(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	if value.is_empty():
		return true
	for key in ["requirements", "progress"]:
		if not value.get(key) is Array or value[key].size() != 3:
			return false
		for amount in value[key]:
			if not (amount is float or amount is int) or not is_finite(float(amount)) or amount < 0:
				return false
	return value.get("title") is String and _number(value.get("reward")) > 0 and _number(value.get("duration")) > 0

func prepare_offline() -> void:
	var now: float = Time.get_unix_time_from_system()
	if _saved_at <= 0 or _saved_at > now:
		_saved_at = now
		save_game()
		return
	var elapsed: float = minf(now - _saved_at, 86400 if GameState.offline_cap_purchased else 28800)
	var boosted: float = clampf(GameState.boost_until_unix - _saved_at, 0, elapsed)
	for index in range(3):
		var rate: float = _number(_saved_rates[index])
		var amount: float = rate * elapsed
		if GameState.boost_until_unix > _saved_at:
			amount = rate * boosted + rate * 0.5 * (elapsed - boosted)
		pending_offline += amount * float(EconomyManager.tuning.values[index])
		GameState.product_totals[index] += amount
		OrderManager.record_production(index, amount)
	_saved_at = now
	# Persist the pending claim and updated timestamp together before showing it.
	save_game()

func claim_offline(multiplier: float = 1.0) -> void:
	var amount: float = pending_offline
	pending_offline = 0
	EconomyManager.earn_coins(amount * multiplier)
	save_game()

func accept_restart() -> void:
	if legacy_pending:
		var archive: String = save_path + ".legacy-" + str(int(Time.get_unix_time_from_system())) + ".json"
		if DirAccess.copy_absolute(_legacy_source, archive) != OK:
			push_error("Could not archive legacy save; restart cancelled")
			return
	legacy_pending = false
	reset_progress()

func reset_progress() -> void:
	var defaults: Node = load("res://autoloads/game_state.gd").new()
	for key in FIELDS:
		var value: Variant = defaults.get(key)
		if value is Array or value is Dictionary:
			value = value.duplicate(true)
		GameState.set(key, value)
	defaults.free()
	pending_offline = 0
	_saved_at = Time.get_unix_time_from_system()
	_saved_rates = [0.0, 0.0, 0.0]
	EconomyManager.timing_index = -1
	EconomyManager.cooldowns = [0.0, 0.0, 0.0]
	OrderManager.reset_orders()
	GameState.coins_changed.emit(0)
	save_game()
