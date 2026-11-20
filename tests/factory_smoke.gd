extends SceneTree

var state: Variant
var economy: Variant
var orders: Variant
var saves: Variant

func _initialize() -> void:
	call_deferred("run_tests")

func check(condition: bool, explanation: String) -> void:
	if not condition:
		push_error(explanation)
		quit(1)
		assert(condition, explanation)

func run_tests() -> void:
	state = root.get_node("GameState")
	economy = root.get_node("EconomyManager")
	orders = root.get_node("OrderManager")
	saves = root.get_node("SaveManager")
	saves.save_path = "user://factory_test_only.json"
	saves.reset_progress()
	economy.enabled = true
	check(is_equal_approx(economy.get_product_rate(0), 1), "Workshop starts producing immediately")
	check(orders.accept_order(0), "First contract accepts")
	check(not orders.accept_order(1), "Only one active contract")
	check(economy.begin_timing(0), "Timing opens")
	economy.timing_elapsed = 1.0
	check(economy.resolve_timing(), "Center target succeeds")
	check(is_equal_approx(state.coins, 5), "Timing awards a five-second batch")
	check(not economy.begin_timing(0), "Timing cooldown blocks repeat")
	economy.cooldowns[0] = 0
	economy.begin_timing(0)
	check(not economy.resolve_timing(), "Miss has no bonus")
	for count in range(100): economy._process(0.25)
	check(orders.is_complete(), "Normal production fills order")
	check(orders.dispatch(), "Delivery dispatches")
	check(not orders.dispatch(), "Repeated dispatch cannot duplicate reward")
	state.coins = 1000
	economy.set_buy_amount_mode(1)
	var quote: Dictionary = economy.get_upgrade_quote(0)
	state.coins = quote.cost - 0.01
	check(not economy.try_upgrade(0), "Buy ten is atomic when unaffordable")
	state.coins = quote.cost
	check(economy.try_upgrade(0), "Buy ten succeeds with exact price")
	check(state.building_levels[0] == 11, "Buy ten adds ten levels")
	state.coins = 1e14
	economy.set_buy_amount_mode(2)
	check(economy.get_upgrade_quote(0).levels == 100, "Buy Max is bounded")
	# Simulate twenty minutes without writing saves at every transaction.
	saves.legacy_pending = true
	for tick in range(4800):
		if orders.active.is_empty(): orders.accept_order(0)
		economy._process(0.25)
		if orders.is_complete(): orders.dispatch()
	check(state.deliveries >= 10, "Long session unlocks all lines")
	check(state.building_levels[2] > 0, "Reactor unlocked by deliveries")
	saves.legacy_pending = false
	state.coins = 1000000
	check(economy.try_hire_manager(0), "Manager can be hired")
	var manager_level: int = state.building_levels[0]
	var manager_cost: float = economy.get_upgrade_cost(0)
	state.coins = manager_cost * 1.09
	economy._manager_elapsed = 3.0
	# Zero delta isolates the purchase reserve from incoming production.
	economy._process(0.0)
	check(state.building_levels[0] == manager_level, "Manager keeps the reserve")
	state.coins = manager_cost * 1.11
	economy._manager_elapsed = 3.0
	economy._process(0.0)
	check(state.building_levels[0] == manager_level + 1, "Manager buys one level despite Max mode")
	state.coins = 1e6
	state.coins_earned_this_run = 250000
	state.efficiency_purchased = true
	check(economy.do_prestige(), "Prestige cycle works")
	check(state.prestige_points == 1 and state.building_levels[0] == 1 and state.building_levels[1] == 0, "Prestige resets run")
	check(state.efficiency_purchased, "Research survives prestige")
	state.coins = 321
	saves.save_game()
	state.coins = 0
	saves.load_game()
	check(is_equal_approx(state.coins, 321), "Save round trip")
	saves.save_game()
	var broken: FileAccess = FileAccess.open(saves.save_path, FileAccess.WRITE)
	broken.store_string("broken")
	broken.close()
	saves.load_game()
	check(is_equal_approx(state.coins, 321), "Backup recovers corrupted main save")
	saves._saved_at = Time.get_unix_time_from_system() - 100000
	saves._saved_rates = [1.0, 0.0, 0.0]
	state.boost_until_unix = 0
	state.offline_cap_purchased = false
	saves.pending_offline = 0
	saves.prepare_offline()
	check(is_equal_approx(saves.pending_offline, 28800), "Eight-hour cap")
	saves.claim_offline()
	var collected: float = state.coins
	saves.claim_offline()
	check(is_equal_approx(state.coins, collected), "Offline claim is idempotent")
	state.offline_cap_purchased = true
	saves._saved_at = Time.get_unix_time_from_system() - 100000
	saves.prepare_offline()
	check(is_equal_approx(saves.pending_offline, 86400), "Twenty-four-hour cap")
	saves.pending_offline = 0
	saves._saved_at = Time.get_unix_time_from_system() + 100
	saves.prepare_offline()
	check(is_zero_approx(saves.pending_offline), "Clock rollback awards zero")
	economy.enabled = false
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(saves.save_path + suffix): DirAccess.remove_absolute(saves.save_path + suffix)
	print("PASS: timing, orders, buy modes, 20-minute simulation, prestige, saves, recovery, offline caps")
	quit()
