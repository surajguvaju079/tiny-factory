extends Node

const SAVE_PATH: String = "user://save_data.json"
const MAX_OFFLINE_SECONDS: float = 28_800.0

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


func calculate_offline_earnings() -> float:
	if last_saved_unix <= 0.0:
		return 0.0
	var current_unix: float = Time.get_unix_time_from_system()
	# A clock rollback cannot produce negative or extra offline earnings.
	if last_saved_unix > current_unix:
		return 0.0
	# Limit elapsed time to eight hours, using the production rate saved on pause.
	var elapsed_seconds: float = minf(current_unix - last_saved_unix, MAX_OFFLINE_SECONDS)
	if GameState.boost_until_unix <= last_saved_unix:
		return elapsed_seconds * saved_production_per_sec
	# A four-hour boost can expire while away. Split the saved rate at its expiry.
	var boosted_seconds: float = minf(elapsed_seconds, GameState.boost_until_unix - last_saved_unix)
	var unboosted_rate: float = saved_production_per_sec / 2.0
	return boosted_seconds * saved_production_per_sec + (elapsed_seconds - boosted_seconds) * unboosted_rate


func _default_data() -> Dictionary:
	var default_levels: Array[int] = [1, 0, 0]
	return {
		"coins": 0.0,
		"building_levels": default_levels,
		"total_coins_earned": 0.0,
		"coins_earned_this_run": 0.0,
		"prestige_points": 0,
		"boost_until_unix": 0.0,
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
