extends PopupPanel

@onready var confirm_button: Button = $Content/Buttons/ConfirmButton
@onready var cancel_button: Button = $Content/Buttons/CancelButton


func _ready() -> void:
	confirm_button.pressed.connect(_on_confirm_pressed)
	cancel_button.pressed.connect(hide)


func _on_confirm_pressed() -> void:
	if EconomyManager.do_prestige():
		SaveManager.save_game()
	hide()
