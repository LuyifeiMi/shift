extends SceneTree
## Regression: closing title-screen settings must not save the decorative menu actor.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var state = root.get_node("WorldState")
	state.save_file = "user://menu_save_test_only.json"
	state.test_mode = false
	state.resume_position = Vector2(2400, 515)
	state.save_game(state.resume_position)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.show_settings()
	game.quit_game()
	await create_timer(0.04).timeout
	var data = JSON.parse_string(FileAccess.get_file_as_string(state.save_file))
	var preserved = data.resume_position == [2400.0, 515.0]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(state.save_file))
	print("MENU_SAVE_TEST: " + ("PASS" if preserved else "FAIL"))
	if not preserved:
		quit(1)
