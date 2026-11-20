extends Node

signal coins_changed(value: float)
signal building_upgraded(index: int, level: int)
signal lab_upgraded
signal manager_hired(index: int)
signal buy_amount_changed(mode: int)
signal products_produced(index: int, amount: float)
signal timing_resolved(index: int, success: bool)
signal settings_changed

var coins: float = 0.0
var building_levels: Array[int] = [1, 0, 0]
var total_coins_earned: float = 0.0
var coins_earned_this_run: float = 0.0
var prestige_points: int = 0
var boost_until_unix: float = 0.0
var efficiency_purchased: bool = false
var offline_cap_purchased: bool = false
var managers_hired: Array[bool] = [false, false, false]
var buy_amount_mode: int = 0
var product_totals: Array[float] = [0.0, 0.0, 0.0]
var deliveries: int = 0
var tutorial_step: int = 0
var settings: Dictionary = {"sound": true, "ambience": true, "haptics": true, "reduced_motion": false}
