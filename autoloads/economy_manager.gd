extends Node

const BALANCE = preload("res://resources/balance.gd")
var tuning: Dictionary = BALANCE.DATA
var cooldowns: Array[float] = [0.0, 0.0, 0.0]
var timing_index: int = -1
var timing_elapsed: float = 0.0
var _manager_elapsed: float = 0.0
var enabled: bool = false

func get_product_rate(index: int) -> float:
	if index < 0 or index > 2 or GameState.building_levels[index] <= 0:
		return 0.0
	var level: int = GameState.building_levels[index]
	var multiplier: float = (1.0 + 0.25 * GameState.prestige_points) * get_boost_multiplier()
	for milestone in [[5, 1.5], [10, 2.0], [25, 3.0]]:
		if level >= milestone[0]:
			multiplier *= milestone[1]
	if GameState.efficiency_purchased:
		multiplier *= 1.10
	return float(tuning.rates[index]) * level * multiplier

func get_production_per_sec(index: int) -> float:
	return get_product_rate(index) * float(tuning.values[index])

func get_total_production_per_sec() -> float:
	var total: float = 0.0
	for index in range(3):
		total += get_production_per_sec(index)
	return total

func get_upgrade_cost(index: int) -> float:
	if index < 0 or index > 2 or GameState.building_levels[index] == 0:
		return INF
	return float(tuning.costs[index]) * pow(float(tuning.growth[index]), GameState.building_levels[index])

func get_upgrade_quote(index: int) -> Dictionary:
	var limit: int = [1, 10, 100][GameState.buy_amount_mode]
	var total: float = 0.0
	var count: int = 0
	var first: float = get_upgrade_cost(index)
	for offset in range(limit):
		var cost: float = first * pow(float(tuning.growth[index]), offset)
		if not is_finite(cost + total):
			break
		if GameState.buy_amount_mode == 2 and total + cost > GameState.coins:
			break
		total += cost
		count += 1
	if GameState.buy_amount_mode != 2 and count != limit:
		return {"levels": 0, "cost": INF}
	return {"levels": count, "cost": total if count > 0 else first}

func try_upgrade(index: int) -> bool:
	if index < 0 or index > 2:
		return false
	var quote: Dictionary = get_upgrade_quote(index)
	if quote.levels <= 0 or not is_finite(quote.cost) or GameState.coins < quote.cost:
		return false
	_buy(index, quote.levels, quote.cost)
	return true

func _buy(index: int, count: int, cost: float) -> void:
	GameState.coins -= cost
	GameState.building_levels[index] += count
	if GameState.tutorial_step >= 3:
		GameState.tutorial_step = 4
	GameState.building_upgraded.emit(index, GameState.building_levels[index])
	GameState.coins_changed.emit(GameState.coins)
	SaveManager.save_game()

func set_buy_amount_mode(mode: int) -> void:
	GameState.buy_amount_mode = clampi(mode, 0, 2)
	GameState.buy_amount_changed.emit(GameState.buy_amount_mode)

func earn_coins(amount: float) -> void:
	if not is_finite(amount) or amount <= 0:
		return
	GameState.coins += amount
	GameState.total_coins_earned += amount
	GameState.coins_earned_this_run += amount
	GameState.coins_changed.emit(GameState.coins)

func produce(index: int, amount: float) -> void:
	if amount <= 0 or not is_finite(amount):
		return
	GameState.product_totals[index] += amount
	earn_coins(amount * float(tuning.values[index]))
	GameState.products_produced.emit(index, amount)
	OrderManager.record_production(index, amount)

func begin_timing(index: int) -> bool:
	if not enabled or timing_index != -1 or cooldowns[index] > 0 or GameState.building_levels[index] == 0:
		return false
	timing_index = index
	timing_elapsed = 0.0
	return true

func timing_marker() -> float:
	return fmod(timing_elapsed / 2.0, 1.0)

func resolve_timing() -> bool:
	if timing_index == -1:
		return false
	var index: int = timing_index
	var success: bool = timing_marker() >= 0.375 and timing_marker() <= 0.625
	timing_index = -1
	cooldowns[index] = 8.0
	if success:
		produce(index, get_product_rate(index) * 5.0)
		GameState.tutorial_step = maxi(2, GameState.tutorial_step)
	GameState.timing_resolved.emit(index, success)
	return success

func _process(delta: float) -> void:
	if not enabled:
		return
	# Simulation is independent of product sprites and continues across tabs.
	var elapsed: float = minf(delta, 0.25)
	for index in range(3):
		cooldowns[index] = maxf(0, cooldowns[index] - elapsed)
		produce(index, get_product_rate(index) * elapsed)
	if timing_index >= 0:
		timing_elapsed += elapsed
		if timing_elapsed >= 2.0:
			resolve_timing()
	_manager_elapsed += elapsed
	if _manager_elapsed >= 3:
		_manager_elapsed = 0
		for index in range(3):
			var cost: float = get_upgrade_cost(index)
			if GameState.managers_hired[index] and is_finite(cost) and GameState.coins - cost >= cost * 0.1:
				_buy(index, 1, cost)

func get_manager_cost(index: int) -> float:
	return float(tuning.manager_costs[index])

func try_hire_manager(index: int) -> bool:
	var cost: float = get_manager_cost(index)
	if GameState.deliveries < 1 or GameState.managers_hired[index] or GameState.building_levels[index] == 0 or GameState.coins < cost:
		return false
	GameState.coins -= cost
	GameState.managers_hired[index] = true
	GameState.manager_hired.emit(index)
	GameState.coins_changed.emit(GameState.coins)
	SaveManager.save_game()
	return true

func purchase_research(key: String) -> bool:
	if GameState.deliveries < 3 or key not in ["efficiency_purchased", "offline_cap_purchased"] or GameState.get(key):
		return false
	var cost: float = float(tuning.efficiency_cost if key == "efficiency_purchased" else tuning.offline_cap_cost)
	if GameState.coins < cost:
		return false
	GameState.coins -= cost
	GameState.set(key, true)
	GameState.lab_upgraded.emit()
	GameState.coins_changed.emit(GameState.coins)
	SaveManager.save_game()
	return true

func get_boost_multiplier() -> float:
	return 2.0 if GameState.boost_until_unix > Time.get_unix_time_from_system() else 1.0

func activate_boost() -> void:
	GameState.boost_until_unix = Time.get_unix_time_from_system() + 14400
	SaveManager.save_game()

func can_prestige() -> bool:
	return GameState.coins_earned_this_run >= float(tuning.prestige_threshold)

func do_prestige() -> bool:
	if not can_prestige():
		return false
	GameState.coins = 0
	GameState.building_levels = [1, 0, 0]
	GameState.coins_earned_this_run = 0
	GameState.prestige_points += 1
	GameState.deliveries = 0
	GameState.managers_hired = [false, false, false]
	OrderManager.reset_orders()
	timing_index = -1
	cooldowns = [0.0, 0.0, 0.0]
	GameState.coins_changed.emit(0)
	SaveManager.save_game()
	return true
