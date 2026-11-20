extends Label


func play() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	if not GameState.settings.reduced_motion:
		tween.tween_property(self, "position", position + Vector2(0.0, -50.0), 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 1.0)
	tween.finished.connect(queue_free)
