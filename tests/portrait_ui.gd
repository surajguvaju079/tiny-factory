extends SceneTree

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var saves: Variant = root.get_node("SaveManager")
	saves.save_path = "user://factory_ui_test_only.json"
	saves.reset_progress()
	var scene: Control = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var banner: Control = scene.get_node("Layout/BannerAdContainer")
	banner.show()
	for dimensions in [Vector2i(360, 800), Vector2i(360, 640), Vector2i(412, 915)]:
		root.size = dimensions
		await create_timer(0.15).timeout
		assert(scene.pages.size.y > 120, "Factory has usable scroll space")
		assert(scene.income_label.get_parent().get_parent().size.y < 100, "Wallet text must not wrap into a tall column")
		assert(scene.layout.get_global_rect().end.x <= scene.size.x + 1, "No horizontal clipping")
		print("LAYOUT ", dimensions, " root ", scene.size, " layout ", scene.layout.size, " banner ", banner.get_global_rect(), " pages ", scene.pages.size)
		assert(banner.get_global_rect().end.y <= scene.size.y + 1, "Banner stays inside viewport")
		assert(scene.boost.get_global_rect().end.y <= banner.global_position.y + 1, "Boost above banner")
		for page in range(3):
			scene.pages.current_tab = page
			assert(scene.boost.visible and banner.visible)
	scene._orders_sheet()
	await process_frame
	assert(scene.sheet.size.x <= 360)
	scene._accept_order(0)
	await create_timer(0.1).timeout
	scene._select_machine(0)
	await create_timer(0.1).timeout
	assert(scene.sheet.visible)
	assert(scene.sheet_content.get_combined_minimum_size().y + 32 <= scene.sheet.size.y, "Upgrade sheet contains all buttons")
	scene.sheet.hide()
	var economy: Variant = root.get_node("EconomyManager")
	economy.begin_timing(0)
	scene._timing_sheet(0)
	economy.timing_elapsed = 1
	economy.resolve_timing()
	await process_frame
	assert(not scene.sheet.visible, "Timing resolves and closes")
	# Verify legacy detection never overwrites a save before confirmation.
	scene.queue_free()
	await process_frame
	economy.enabled = false
	var file: FileAccess = FileAccess.open(saves.save_path, FileAccess.WRITE)
	file.store_string('{"coins":1234}')
	file.close()
	saves.load_game()
	assert(saves.legacy_pending)
	saves.save_game()
	assert(FileAccess.get_file_as_string(saves.save_path) == '{"coins":1234}')
	saves.legacy_pending = false
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(saves.save_path + suffix): DirAccess.remove_absolute(saves.save_path + suffix)
	print("PASS: portrait layouts, pages, banner spacing, order/upgrade/timing UI, legacy preservation")
	quit()
