extends Node

const PRESTIGE_THRESHOLD: float = 1_000_000.0
const BOOST_DURATION_SECONDS: float = 14_400.0
const BASE_PRODUCTION: Array[float] = [1.0, 8.0, 60.0]
const BASE_COST: Array[float] = [10.0, 500.0, 25_000.0]
const COST_GROWTH: Array[float] = [1.15, 1.18, 1.20]
const LAB_UNLOCK_TOTAL: float = 100_000.0
const EFFICIENCY_COST: float = 50_000.0
const AUTO_RUSH_COST: float = 250_000.0
const OFFLINE_CAP_COST: float = 500_000.0
const MANAGER_COSTS: Array[float] = [10_000.0, 100_000.0, 1_000_000.0]

var _overheat_generation: int = 0


func _ready() -> void:
	var manager_timer: Timer = Timer.new()
	manager_timer.wait_time = 3.0
	manager_timer.timeout.connect(_on_manager_timer_timeout)
	add_child(manager_timer)
	manager_timer.start()
	var auto_rush_timer: Timer = Timer.new()
	auto_rush_timer.wait_time = 2.0
	auto_rush_timer.timeout.connect(_on_auto_rush_timer_timeout)
	add_child(auto_rush_timer)
	auto_rush_timer.start()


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
	if GameState.efficiency_purchased:
		total *= 1.10
	return total


func get_upgrade_cost(building_index: int) -> float:
	if not _valid_index(building_index):
		return INF

	var level: int = GameState.building_levels[building_index]
	if level <= 0:
		return INF  # Locked buildings must be purchased through try_unlock().
	return BASE_COST[building_index] * pow(COST_GROWTH[building_index], level)


func try_upgrade(building_index: int) -> bool:
	var quote: Dictionary = get_upgrade_quote(building_index)
	var count: int = quote["levels"]
	var cost: float = quote["cost"]
	if count <= 0 or not is_finite(cost) or GameState.coins < cost:
		return false
	_buy_levels(building_index, count, cost)
	return true


func get_upgrade_quote(building_index: int) -> Dictionary:
	if not _valid_index(building_index) or GameState.building_levels[building_index] <= 0:
		return {"levels": 0, "cost": INF}
	var mode: int = GameState.buy_amount_mode
	var limit: int = 1 if mode == 0 else 10 if mode == 1 else 100
	var total_cost: float = 0.0
	var count: int = 0
	var starting_level: int = GameState.building_levels[building_index]
	for offset in range(limit):
		# Sum the same per-level cost formula used by get_upgrade_cost().
		var next_cost: float = BASE_COST[building_index] * pow(COST_GROWTH[building_index], starting_level + offset)
		if not is_finite(next_cost) or not is_finite(total_cost + next_cost):
			break
		if mode == 2 and total_cost + next_cost > GameState.coins:
			break
		total_cost += next_cost
		count += 1
	if mode == 2 and count == 0:
		return {"levels": 0, "cost": get_upgrade_cost(building_index)}
	if count < limit and mode != 2:
		return {"levels": 0, "cost": INF}
	return {"levels": count, "cost": total_cost}


func set_buy_amount_mode(mode: int) -> void:
	if mode < 0 or mode > 2 or GameState.buy_amount_mode == mode:
		return
	GameState.buy_amount_mode = mode
	GameState.buy_amount_changed.emit(mode)


func _buy_levels(building_index: int, count: int, cost: float) -> void:
	GameState.coins -= cost
	GameState.building_levels[building_index] += count
	GameState.coins_changed.emit(GameState.coins)
	GameState.building_upgraded.emit(building_index, GameState.building_levels[building_index])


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


func get_rush_amount() -> float:
	return get_total_production_per_sec() * 5.0 * GameState.rush_level


func do_rush() -> void:
	if GameState.is_overheated:
		return
	earn_coins(get_rush_amount())
	GameState.heat = minf(100.0, GameState.heat + 15.0)
	if GameState.heat >= 100.0:
		GameState.is_overheated = true
		GameState.overheated.emit()
		_overheat_generation += 1
		_reset_overheat_after_delay(_overheat_generation)


func _process(delta: float) -> void:
	# Cooling uses frame delta so it stays consistent at different frame rates.
	if not GameState.is_overheated and GameState.heat > 0.0:
		GameState.heat = maxf(0.0, GameState.heat - 5.0 * GameState.cooling_level * delta)


func _reset_overheat_after_delay(generation: int) -> void:
	# The cooldown pauses gameplay Rush for three seconds, then clears all heat.
	await get_tree().create_timer(3.0).timeout
	if generation != _overheat_generation:
		return
	GameState.is_overheated = false
	GameState.heat = 0.0


func get_rush_upgrade_cost() -> float:
	return 50.0 * pow(2.0, GameState.rush_level)


func get_cooling_upgrade_cost() -> float:
	return 100.0 * pow(2.0, GameState.cooling_level)


func upgrade_rush() -> bool:
	var cost: float = get_rush_upgrade_cost()
	if not is_finite(cost) or GameState.coins < cost:
		return false
	GameState.coins -= cost
	GameState.rush_level += 1
	GameState.coins_changed.emit(GameState.coins)
	return true


func upgrade_cooling() -> bool:
	var cost: float = get_cooling_upgrade_cost()
	if not is_finite(cost) or GameState.coins < cost:
		return false
	GameState.coins -= cost
	GameState.cooling_level += 1
	GameState.coins_changed.emit(GameState.coins)
	return true


func can_access_lab() -> bool:
	return GameState.total_coins_earned >= LAB_UNLOCK_TOTAL


func purchase_efficiency() -> bool:
	if not can_access_lab() or GameState.efficiency_purchased or GameState.coins < EFFICIENCY_COST:
		return false
	GameState.coins -= EFFICIENCY_COST
	GameState.efficiency_purchased = true
	GameState.coins_changed.emit(GameState.coins)
	GameState.lab_upgraded.emit()
	return true


func purchase_auto_rush() -> bool:
	if not can_access_lab() or GameState.auto_rush_purchased or GameState.coins < AUTO_RUSH_COST:
		return false
	GameState.coins -= AUTO_RUSH_COST
	GameState.auto_rush_purchased = true
	GameState.coins_changed.emit(GameState.coins)
	GameState.lab_upgraded.emit()
	return true


func purchase_offline_cap() -> bool:
	if not can_access_lab() or GameState.offline_cap_purchased or GameState.coins < OFFLINE_CAP_COST:
		return false
	GameState.coins -= OFFLINE_CAP_COST
	GameState.offline_cap_purchased = true
	GameState.coins_changed.emit(GameState.coins)
	GameState.lab_upgraded.emit()
	return true


func get_manager_cost(building_index: int) -> float:
	if not _valid_index(building_index):
		return INF
	return MANAGER_COSTS[building_index]


func try_hire_manager(building_index: int) -> bool:
	if not _valid_index(building_index) or GameState.building_levels[building_index] <= 0:
		return false
	if GameState.managers_hired[building_index]:
		return false
	var cost: float = get_manager_cost(building_index)
	if GameState.coins < cost:
		return false
	GameState.coins -= cost
	GameState.managers_hired[building_index] = true
	GameState.coins_changed.emit(GameState.coins)
	GameState.manager_hired.emit(building_index)
	return true


func _on_manager_timer_timeout() -> void:
	for building_index in range(GameState.managers_hired.size()):
		if not GameState.managers_hired[building_index] or GameState.building_levels[building_index] <= 0:
			continue
		var cost: float = get_upgrade_cost(building_index)
		# Keep at least 10% of this upgrade's price in the wallet after buying.
		if is_finite(cost) and GameState.coins - cost >= cost * 0.10:
			_buy_levels(building_index, 1, cost)


func _on_auto_rush_timer_timeout() -> void:
	if GameState.auto_rush_purchased:
		do_rush()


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
	GameState.heat = data["heat"]
	GameState.rush_level = data["rush_level"]
	GameState.cooling_level = data["cooling_level"]
	GameState.is_overheated = data["is_overheated"]
	GameState.efficiency_purchased = data["efficiency_purchased"]
	GameState.auto_rush_purchased = data["auto_rush_purchased"]
	GameState.offline_cap_purchased = data["offline_cap_purchased"]
	GameState.buy_amount_mode = data["buy_amount_mode"]
	var restored_managers: Array[bool] = []
	for hired in data["managers_hired"]:
		restored_managers.append(hired)
	GameState.managers_hired = restored_managers
	_overheat_generation += 1
	if GameState.is_overheated:
		# A saved overheat needs a new timer after the app is relaunched.
		_reset_overheat_after_delay(_overheat_generation)
	GameState.coins_changed.emit(GameState.coins)
	GameState.buy_amount_changed.emit(GameState.buy_amount_mode)
	for building_index in range(GameState.building_levels.size()):
		GameState.building_upgraded.emit(building_index, GameState.building_levels[building_index])
	GameState.lab_upgraded.emit()
	for building_index in range(GameState.managers_hired.size()):
		if GameState.managers_hired[building_index]:
			GameState.manager_hired.emit(building_index)


func _valid_index(building_index: int) -> bool:
	return building_index >= 0 and building_index < GameState.building_levels.size()
