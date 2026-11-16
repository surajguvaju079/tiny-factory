extends Node

const POPUP_TEXT = preload("res://scenes/ui/popup_text.tscn")


func spawn_popup(message: String, screen_position: Vector2, tint: Color) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var popup: Label = POPUP_TEXT.instantiate()
	popup.text = message
	popup.modulate = tint
	scene.add_child(popup)
	popup.global_position = screen_position - popup.get_combined_minimum_size() * 0.5
	popup.call("play")
