extends Node

signal coins_changed(new_value: float)
signal building_upgraded(index: int, new_level: int)

var coins: float = 0.0
var building_levels: Array[int] = [1, 0, 0]
var total_coins_earned: float = 0.0
var coins_earned_this_run: float = 0.0
var prestige_points: int = 0
var boost_until_unix: float = 0.0
