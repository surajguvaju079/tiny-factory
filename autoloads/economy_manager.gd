extends Node

const PRESTIGE_THRESHOLD: float = 1_000_000.0
const BOOST_DURATION_SECONDS: float = 14_400.0
const BASE_PRODUCTION: Array[float] = [1.0, 8.0, 60.0]
const BASE_COST: Array[float] = [10.0, 500.0, 25_000.0]
const COST_GROWTH: Array[float] = [1.15, 1.18, 1.20]


func get_production_per_sec(building_index: int) -> float:
	if not _valid_index(building_index):
		return 0.0

	var level: int = GameState.building_levels[building_index]
	if level <= 0:
		return 0.0

	var milestone_multiplier: float = 1.0
	if level >= 5:
		milestone_multiplier *= 1.5
	if level >= 10:
		milestone_multiplier *= 2.0
	if level >= 25:
		milestone_multiplier *= 3.0

	var prestige_multiplier: float = 1.0 + 0.25 * GameState.prestige_points
	return BASE_PRODUCTION[building_index] * level * milestone_multiplier * prestige_multiplier * get_boost_multiplier()


func get_total_production_per_sec() -> float:
	var total: float = 0.0
	for building_index in range(GameState.building_levels.size()):
		total += get_production_per_sec(building_index)
	return total


func get_upgrade_cost(building_index: int) -> float:
	if not _valid_index(building_index):
		return INF

	var level: int = GameState.building_levels[building_index]
	if level <= 0:
		return INF  # Locked buildings must be purchased through try_unlock().
	return BASE_COST[building_index] * pow(COST_GROWTH[building_index], level)


func try_upgrade(building_index: int) -> bool:
	var cost: float = get_upgrade_cost(building_index)
	if not is_finite(cost) or GameState.coins < cost:
		return false

	GameState.coins -= cost
	GameState.building_levels[building_index] += 1
	GameState.coins_changed.emit(GameState.coins)
	GameState.building_upgraded.emit(building_index, GameState.building_levels[building_index])
	return true


func try_unlock(building_index: int) -> bool:
	if building_index < 1 or building_index >= GameState.building_levels.size():
		return false
	if GameState.building_levels[building_index] != 0:
		return false
	if GameState.building_levels[building_index - 1] < 10:
		return false

	var cost: float = BASE_COST[building_index]
	if GameState.coins < cost:
		return false

	GameState.coins -= cost
	GameState.building_levels[building_index] = 1
	GameState.coins_changed.emit(GameState.coins)
	GameState.building_upgraded.emit(building_index, 1)
	return true


func get_unlock_cost(building_index: int) -> float:
	if building_index < 1 or building_index >= BASE_COST.size():
		return INF
	return BASE_COST[building_index]


func earn_coins(amount: float) -> void:
	# Use this for production and rewards so both earnings counters stay in sync.
	if not is_finite(amount) or amount <= 0.0:
		return
	GameState.coins += amount
	GameState.total_coins_earned += amount
	GameState.coins_earned_this_run += amount
	GameState.coins_changed.emit(GameState.coins)


func get_boost_multiplier() -> float:
	return 2.0 if GameState.boost_until_unix > Time.get_unix_time_from_system() else 1.0


func activate_boost() -> void:
	GameState.boost_until_unix = Time.get_unix_time_from_system() + BOOST_DURATION_SECONDS


func can_prestige() -> bool:
	return GameState.coins_earned_this_run >= PRESTIGE_THRESHOLD


func try_prestige() -> bool:
	# The confirmation popup should call this only after the player confirms.
	if not can_prestige():
		return false
	GameState.coins = 0.0
	GameState.building_levels = [1, 0, 0]
	GameState.coins_earned_this_run = 0.0
	GameState.prestige_points += 1
	GameState.coins_changed.emit(GameState.coins)
	for building_index in range(GameState.building_levels.size()):
		GameState.building_upgraded.emit(building_index, GameState.building_levels[building_index])
	return true


func do_prestige() -> bool:
	return try_prestige()


func restore_state(data: Dictionary) -> void:
	# SaveManager validates save values before calling this method.
	GameState.coins = data["coins"]
	GameState.building_levels = data["building_levels"]
	GameState.total_coins_earned = data["total_coins_earned"]
	GameState.coins_earned_this_run = data["coins_earned_this_run"]
	GameState.prestige_points = data["prestige_points"]
	GameState.boost_until_unix = data["boost_until_unix"]
	GameState.coins_changed.emit(GameState.coins)
	for building_index in range(GameState.building_levels.size()):
		GameState.building_upgraded.emit(building_index, GameState.building_levels[building_index])


func _valid_index(building_index: int) -> bool:
	return building_index >= 0 and building_index < GameState.building_levels.size()
