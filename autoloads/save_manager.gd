extends Node

const SAVE_PATH: String = "user://save_data.json"
const MAX_OFFLINE_SECONDS: float = 28_800.0
const MAX_OFFLINE_PLUS_SECONDS: float = 86_400.0

var last_saved_unix: float = 0.0
var saved_production_per_sec: float = 0.0


func save_game() -> void:
	var saved_at: float = Time.get_unix_time_from_system()
	var production_at_save: float = EconomyManager.get_total_production_per_sec()
	var data: Dictionary = {
		"coins": GameState.coins,
		"building_levels": GameState.building_levels,
		"total_coins_earned": GameState.total_coins_earned,
		"coins_earned_this_run": GameState.coins_earned_this_run,
		"prestige_points": GameState.prestige_points,
		"boost_until_unix": GameState.boost_until_unix,
		"heat": GameState.heat,
		"rush_level": GameState.rush_level,
		"cooling_level": GameState.cooling_level,
		"is_overheated": GameState.is_overheated,
		"efficiency_purchased": GameState.efficiency_purchased,
		"auto_rush_purchased": GameState.auto_rush_purchased,
		"offline_cap_purchased": GameState.offline_cap_purchased,
		"managers_hired": GameState.managers_hired,
		"buy_amount_mode": GameState.buy_amount_mode,
		"last_saved_unix": saved_at,
		"saved_production_per_sec": production_at_save,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not save game: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data))
	file.close()
	last_saved_unix = saved_at
	saved_production_per_sec = production_at_save


func load_game() -> Dictionary:
	var data: Dictionary = _default_data()
	if FileAccess.file_exists(SAVE_PATH):
		var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file == null:
			push_error("Could not load game: %s" % error_string(FileAccess.get_open_error()))
		else:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				data = _sanitize_data(parsed)
			else:
				push_warning("Save data is invalid; using a new game.")

	last_saved_unix = data["last_saved_unix"]
	saved_production_per_sec = data["saved_production_per_sec"]
	EconomyManager.restore_state(data)
	return data


func reset_progress() -> void:
	# Restore the exact new-game defaults, then replace the previous save.
	EconomyManager.restore_state(_default_data())
	save_game()


func calculate_offline_earnings() -> float:
	if last_saved_unix <= 0.0:
		return 0.0
	var current_unix: float = Time.get_unix_time_from_system()
	# A clock rollback cannot produce negative or extra offline earnings.
	if last_saved_unix > current_unix:
		return 0.0
	# Offline Cap+ extends the elapsed-time cap without changing the saved rate.
	var offline_cap: float = MAX_OFFLINE_PLUS_SECONDS if GameState.offline_cap_purchased else MAX_OFFLINE_SECONDS
	var elapsed_seconds: float = minf(current_unix - last_saved_unix, offline_cap)
	if GameState.boost_until_unix <= last_saved_unix:
		return elapsed_seconds * saved_production_per_sec
	# A four-hour boost can expire while away. Split the saved rate at its expiry.
	var boosted_seconds: float = minf(elapsed_seconds, GameState.boost_until_unix - last_saved_unix)
	var unboosted_rate: float = saved_production_per_sec / 2.0
	return boosted_seconds * saved_production_per_sec + (elapsed_seconds - boosted_seconds) * unboosted_rate


func _default_data() -> Dictionary:
	var default_levels: Array[int] = [1, 0, 0]
	var default_managers: Array[bool] = [false, false, false]
	return {
		"coins": 0.0,
		"building_levels": default_levels,
		"total_coins_earned": 0.0,
		"coins_earned_this_run": 0.0,
		"prestige_points": 0,
		"boost_until_unix": 0.0,
		"heat": 0.0,
		"rush_level": 1,
		"cooling_level": 1,
		"is_overheated": false,
		"efficiency_purchased": false,
		"auto_rush_purchased": false,
		"offline_cap_purchased": false,
		"managers_hired": default_managers,
		"buy_amount_mode": 0,
		"last_saved_unix": 0.0,
		"saved_production_per_sec": 0.0,
	}


func _sanitize_data(raw: Dictionary) -> Dictionary:
	var data: Dictionary = _default_data()
	for key in ["coins", "total_coins_earned", "coins_earned_this_run", "last_saved_unix", "saved_production_per_sec", "boost_until_unix"]:
		var value: Variant = raw.get(key)
		if (value is float or value is int) and is_finite(float(value)) and value >= 0:
			data[key] = float(value)

	var points: Variant = raw.get("prestige_points")
	if (points is float or points is int) and is_finite(float(points)) and points >= 0:
		data["prestige_points"] = int(points)

	var saved_heat: Variant = raw.get("heat")
	if (saved_heat is float or saved_heat is int) and is_finite(float(saved_heat)):
		data["heat"] = clampf(float(saved_heat), 0.0, 100.0)
	for key in ["rush_level", "cooling_level"]:
		var saved_level: Variant = raw.get(key)
		if (saved_level is float or saved_level is int) and is_finite(float(saved_level)) and saved_level >= 1:
			data[key] = int(saved_level)
	var saved_overheated: Variant = raw.get("is_overheated")
	if saved_overheated is bool:
		data["is_overheated"] = saved_overheated
	if data["is_overheated"]:
		data["heat"] = 100.0
	var saved_buy_mode: Variant = raw.get("buy_amount_mode")
	if (saved_buy_mode is float or saved_buy_mode is int) and is_finite(float(saved_buy_mode)) and saved_buy_mode >= 0 and saved_buy_mode <= 2:
		data["buy_amount_mode"] = int(saved_buy_mode)
	for key in ["efficiency_purchased", "auto_rush_purchased", "offline_cap_purchased"]:
		var purchased: Variant = raw.get(key)
		if purchased is bool:
			data[key] = purchased
	var raw_managers: Variant = raw.get("managers_hired")
	if raw_managers is Array and raw_managers.size() == 3:
		var managers: Array[bool] = []
		for hired in raw_managers:
			if not (hired is bool):
				managers.clear()
				break
			managers.append(hired)
		if managers.size() == 3:
			data["managers_hired"] = managers

	var raw_levels: Variant = raw.get("building_levels")
	if raw_levels is Array and raw_levels.size() == 3:
		var levels: Array[int] = []
		for value in raw_levels:
			if not (value is float or value is int) or not is_finite(float(value)) or value < 0:
				return data
			levels.append(int(value))
		if levels[0] >= 1:
			data["building_levels"] = levels

	return data
