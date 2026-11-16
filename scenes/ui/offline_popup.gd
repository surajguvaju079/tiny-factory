extends PopupPanel

const Formatter = preload("res://scripts/number_formatter.gd")
const AdmobScript = preload("res://scripts/admob.gd")

var pending_earnings: float = 0.0

@onready var earnings_label: Label = $Content/EarningsLabel
@onready var collect_button: Button = $Content/Buttons/CollectButton
@onready var double_button: Button = $Content/Buttons/DoubleButton
@onready var admob_node: AdmobScript = $"../Admob"

var _waiting_for_video: bool = false


func _ready() -> void:
	collect_button.pressed.connect(_on_collect_pressed)
	double_button.pressed.connect(_on_double_pressed)
	admob_node.rewarded_unavailable.connect(_on_video_unavailable)


func show_earnings(amount: float) -> void:
	pending_earnings = maxf(amount, 0.0)
	earnings_label.text = "You earned %s Coins while away." % Formatter.format(pending_earnings)
	popup_centered()


func _on_collect_pressed() -> void:
	if pending_earnings > 0.0:
		EconomyManager.earn_coins(pending_earnings)
	pending_earnings = 0.0
	SaveManager.save_game()
	hide()


func _on_double_pressed() -> void:
	if _waiting_for_video or pending_earnings <= 0.0:
		return
	_waiting_for_video = true
	if not admob_node.show_rewarded(_on_video_rewarded):
		_waiting_for_video = false
		admob_node.show_message("No video available right now. Collecting normal earnings.")
		_on_collect_pressed()


func _on_video_rewarded() -> void:
	if not _waiting_for_video:
		return
	_waiting_for_video = false
	EconomyManager.earn_coins(pending_earnings * 2.0)
	pending_earnings = 0.0
	SaveManager.save_game()
	hide()


func _on_video_unavailable() -> void:
	if _waiting_for_video:
		_waiting_for_video = false
		_on_collect_pressed()
