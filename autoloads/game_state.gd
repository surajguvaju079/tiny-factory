extends Node

signal coins_changed(new_value: float)
signal building_upgraded(index: int, new_level: int)
signal overheated
signal lab_upgraded
signal manager_hired(index: int)
signal buy_amount_changed(mode: int)

var coins: float = 0.0
var building_levels: Array[int] = [1, 0, 0]
var total_coins_earned: float = 0.0
var coins_earned_this_run: float = 0.0
var prestige_points: int = 0
var boost_until_unix: float = 0.0
var heat: float = 0.0
var rush_level: int = 1
var cooling_level: int = 1
var is_overheated: bool = false
var efficiency_purchased: bool = false
var auto_rush_purchased: bool = false
var offline_cap_purchased: bool = false
var managers_hired: Array[bool] = [false, false, false]
var buy_amount_mode: int = 0
