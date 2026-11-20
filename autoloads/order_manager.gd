extends Node

signal order_progress_changed
signal order_dispatched(reward: float)
var active: Dictionary = {}
var offers: Array[Dictionary] = []

func reset_orders() -> void:
	active = {}
	offers.clear()
	generate_offers()
	order_progress_changed.emit()

func generate_offers() -> void:
	offers.clear()
	for choice in range(3):
		var durations: Array[int] = [30, 60, 120]
		var duration: int = durations[choice]
		var requirements: Array[float] = [0.0, 0.0, 0.0]
		var value: float = 0
		for index in range(3):
			if GameState.building_levels[index] > 0:
				requirements[index] = maxf(1, ceil(EconomyManager.get_product_rate(index) * duration))
				value += requirements[index] * float(EconomyManager.tuning.values[index])
		offers.append({"title": ["Neighborhood toys", "Toy shop restock", "Festival delivery"][(choice + GameState.deliveries) % 3], "requirements": requirements, "progress": [0.0, 0.0, 0.0], "reward": ceil(value * 0.30), "duration": duration})

func accept_order(choice: int) -> bool:
	if not active.is_empty() or choice < 0 or choice >= offers.size():
		return false
	active = offers[choice].duplicate(true)
	GameState.tutorial_step = maxi(GameState.tutorial_step, 1)
	order_progress_changed.emit()
	SaveManager.save_game()
	return true

func record_production(index: int, amount: float) -> void:
	if active.is_empty():
		return
	active.progress[index] = minf(float(active.requirements[index]), float(active.progress[index]) + amount)
	order_progress_changed.emit()

func is_complete() -> bool:
	if active.is_empty():
		return false
	for index in range(3):
		if float(active.progress[index]) + 0.00001 < float(active.requirements[index]):
			return false
	return true

func dispatch() -> bool:
	if not is_complete():
		return false
	var reward: float = active.reward
	# Clear before awarding, so repeated taps cannot claim the same delivery.
	active = {}
	GameState.deliveries += 1
	GameState.tutorial_step = maxi(3, GameState.tutorial_step)
	if GameState.deliveries >= 3 and GameState.building_levels[1] == 0:
		GameState.building_levels[1] = 1
		GameState.building_upgraded.emit(1, 1)
	if GameState.deliveries >= 10 and GameState.building_levels[2] == 0:
		GameState.building_levels[2] = 1
		GameState.building_upgraded.emit(2, 1)
	EconomyManager.earn_coins(reward)
	generate_offers()
	SaveManager.save_game()
	order_dispatched.emit(reward)
	order_progress_changed.emit()
	return true

func abandon() -> void:
	active = {}
	# Keep the same offers; abandoning cannot reroll rewards.
	order_progress_changed.emit()
	SaveManager.save_game()
