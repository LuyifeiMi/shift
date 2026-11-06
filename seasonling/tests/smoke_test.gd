extends Node
## Runs the actual scene, real physics and model transitions. Never touches player saves.

var checks = 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("FAIL: " + message)

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func tap_key(key: Key) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = false
	Input.parse_input_event(event)
	await frames(3)

func tap_joy(button: JoyButton) -> void:
	var event = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = false
	Input.parse_input_event(event)
	await frames(3)

func walk_to(game: Node, target: float, budget: int = 500) -> bool:
	var jump_frames = 0
	Input.action_press("move_right")
	for i in budget:
		await get_tree().physics_frame
		if game.player.position.x >= target - 8:
			Input.action_release("move_right")
			Input.action_release("jump")
			await frames(32)
			return true
		if jump_frames > 0:
			jump_frames -= 1
			if jump_frames == 0:
				Input.action_release("jump")
		if game.player.is_on_floor() and jump_frames == 0:
			var feet: float = game.player.position.y + 26
			var ahead: float = game.player.position.x + 58
			var floor_ahead = false
			var obstacle = false
			for data in game.forest.solids:
				var rect: Rect2 = data.rect
				if rect.has_point(Vector2(ahead, feet + 30)):
					floor_ahead = true
				if rect.position.x < ahead and rect.end.x > game.player.position.x + 14 and rect.position.y < feet - 15 and rect.end.y > game.player.position.y - 20:
					obstacle = true
			if obstacle or not floor_ahead:
				Input.action_press("jump")
				jump_frames = 13
	Input.action_release("move_right")
	Input.action_release("jump")
	print("PATH_BLOCKED target=", target, " player=", game.player.position, " season=", WorldState.season)
	return false

func run(game: Node) -> void:
	game.start_game(true)
	game.state = "test"
	game.player.enabled = false
	check(WorldState.DEATH_RISK == [0.2, 0.3, 0.5, 1.0], "Revised design probabilities")
	check(game.perform_shift(0.99) == "no_core", "Cannot shift without core")
	game.player.position = Vector2(602, 520)
	game.interact()
	check(WorldState.seed_planted, "Spring seed puzzle")
	game.pickup_core()
	check(WorldState.has_core and WorldState.spirit == 100, "Initial pickup")
	game.player.position = Vector2(1000, 515)
	var before: Vector2 = game.player.position
	check(game.perform_shift(0.99) == "shift", "Spring to summer success")
	check(WorldState.season == 1 and WorldState.spirit == 75, "Shift cost")
	check(is_equal_approx(game.player.position.x, before.x), "Same map coordinate retained")
	game.player.position = Vector2(1645, 515)
	game.interact()
	check(WorldState.vine_turned, "Summer vine puzzle")
	check(game.forest.can_climb(Vector2(1645, 400)), "Summer climbing zone")
	check(game.perform_shift(0.99) == "shift", "Summer to autumn success")
	game.player.position = Vector2(2360, 515)
	game.interact()
	check(WorldState.stream_diverted, "Autumn water puzzle")
	check(game.perform_shift(0.99) == "shift", "Autumn to winter success")
	game.player.position = Vector2(3290, 515)
	game.interact()
	check(WorldState.winter_open, "Winter weight puzzle")
	check(WorldState.spirit == 25, "Enough energy remains at altar")
	game.player.position = Vector2(3750, 490)
	WorldState.spirit = 1
	check(game.perform_shift(0.0) == "win", "One spirit wins and ignores winter death probability")
	check(WorldState.won and WorldState.spirit == 0, "Final energy transferred")
	WorldState.won = false
	WorldState.spirit = 0
	check(game.perform_shift(0.99) == "empty", "Empty core cannot win")
	game.player.position = Vector2(2400, 515)
	WorldState.spirit = 10
	check(game.perform_shift(0.99) == "empty", "Insufficient spirit cannot ordinary shift")
	var generation = WorldState.generation
	game.die("Test burial")
	check(WorldState.generation == generation + 1 and WorldState.season == 0, "Death creates spring generation")
	check(not WorldState.has_core and WorldState.spirit == 100, "Death drops and refills core")
	check(WorldState.core_position.x != 835, "Core remains by death site")
	check(WorldState.seed_planted and WorldState.vine_turned and WorldState.stream_diverted and WorldState.winter_open, "All ecological changes persist")
	check(WorldState.root_bridges.size() == 1, "Burial grows physical root bridge")
	check(WorldState.generation > WorldState.seed_generation, "Planted seed grows next generation")
	game.pickup_core()
	check(game.perform_shift(0.19) == "death", "Spring below 20 percent dies")
	check(WorldState.season == 0 and not WorldState.has_core, "Random death restarts correctly")
	game.pickup_core()
	check(game.perform_shift(0.20) == "shift", "Spring 20 percent boundary survives")
	check(game.perform_shift(0.29) == "death", "Summer below 30 percent dies")
	game.pickup_core()
	WorldState.season = 2
	check(game.perform_shift(0.49) == "death", "Autumn below 50 percent dies")
	game.pickup_core()
	WorldState.season = 3
	check(game.perform_shift(0.9999) == "death", "Ordinary winter always dies")
	# Phase collision test: newly appearing blocks lift the character to their surface.
	WorldState.season = 0
	game.forest.build()
	var safe: Vector2 = game.forest.clear_position(Vector2(1840, 510))
	check(safe.y < 340, "Season change cannot trap player inside new cliff")
	# Real movement test, including the early obstacle and low tunnel.
	game.start_game(true)
	game.state = "play"
	game.player.enabled = true
	await frames(8)
	Input.action_press("move_right")
	await frames(23)
	Input.action_press("jump")
	await frames(19)
	Input.action_release("jump")
	await frames(100)
	Input.action_release("move_right")
	await frames(8)
	check(game.player.position.x > 480, "Player can cross first obstacle and enter low tunnel: x=%f" % game.player.position.x)
	check(game.player.position.y < 560, "Physics player stays on map")
	# Long-press semantics are exercised via real Input and the scene process loop.
	game.player.position = Vector2(600, 515)
	game.interact()
	game.pickup_core()
	game.state = "play"
	Input.action_press("shift_season")
	await frames(85)
	Input.action_release("shift_season")
	await frames(4)
	check(WorldState.generation == 2, "Hold shift triggers exactly one burial")
	check(WorldState.season == 0 and not WorldState.has_core, "Hold release never also performs short shift")
	game.show_inventory()
	check(game.state == "inventory" and not game.player.enabled, "Inventory freezes player")
	game.resume()
	check(game.state == "play", "Inventory can resume")
	game.show_inventory()
	await tap_key(KEY_TAB)
	check(game.state == "play", "Tab closes inventory without reopening it")
	game.show_pause()
	await tap_key(KEY_ESCAPE)
	check(game.state == "play", "Escape closes pause without reopening it")
	await tap_joy(JOY_BUTTON_START)
	check(game.state == "pause" and game.using_controller, "Controller Start pauses")
	await tap_joy(JOY_BUTTON_START)
	check(game.state == "play", "Controller Start resumes")
	await tap_joy(JOY_BUTTON_Y)
	check(game.state == "inventory", "Controller Y opens relic page")
	await tap_joy(JOY_BUTTON_Y)
	check(game.state == "play", "Controller Y closes relic page")
	game.show_settings()
	check(game.state == "settings" and not game.player.enabled, "Settings freeze game")
	await tap_key(KEY_F11)
	check(game.fullscreen and game.presentation.fullscreen_check.button_pressed, "F11 keeps fullscreen setting synchronized")
	await tap_key(KEY_F11)
	game.master_volume = 0.25
	game.reduced_motion = true
	game.hints_enabled = false
	game.apply_preferences(false, false)
	game._update_hud()
	check(game.game_audio.master == 0.25 and game.effects.reduced_motion and game.forest.reduced_motion, "Audio and motion preferences applied")
	check(not game.objective_label.visible and not game.context_label.visible, "Hints can be hidden")
	game.master_volume = 0.8
	game.reduced_motion = false
	game.hints_enabled = true
	game.apply_preferences(false, false)
	await tap_key(KEY_ESCAPE)
	check(game.state == "pause", "Settings return to paused game")
	game.resume()
	# Traverse the complete route with real movement, collision and jump input.
	game.start_game(true)
	await frames(8)
	check(await walk_to(game, 602), "Playable route: seed tunnel")
	game.interact()
	check(await walk_to(game, 835), "Playable route: initial core")
	await frames(8)
	check(WorldState.has_core, "Touch pickup on actual route")
	check(await walk_to(game, 995), "Playable route: first gap approach")
	game.perform_shift(0.99)
	await frames(3)
	check(await walk_to(game, 1635), "Playable route: summer tree platforms")
	game.interact()
	await frames(3)
	Input.action_press("climb_up")
	await frames(85)
	Input.action_release("climb_up")
	check(game.player.position.y < 320, "Real W input climbs the summer vine")
	check(await walk_to(game, 2210), "Playable route: vine highlands")
	game.perform_shift(0.99)
	await frames(3)
	check(await walk_to(game, 2360), "Playable route: autumn boulder")
	game.interact()
	await frames(3)
	check(await walk_to(game, 3290), "Playable route: water stones and winter gate")
	game.perform_shift(0.99)
	await frames(3)
	game.interact()
	check(await walk_to(game, 3750), "Playable route: mother tree altar")
	check(game.perform_shift(0) == "win", "Full physics playthrough wins")
	# After a remote death, spring must still be able to retrieve the only core.
	WorldState.won = false
	game.die("Recovery route test")
	await frames(5)
	check(await walk_to(game, 1635, 700), "Recovery route: grown seed and first gap in spring")
	check(await walk_to(game, 2210), "Recovery route: spring root stairs reach highlands without core")
	check(await walk_to(game, 3740, 800), "Recovery route: dropped core is reachable across the map")
	await frames(5)
	check(WorldState.has_core and WorldState.spirit == 100, "Remote core reclaimed at full durability")
	# Read/write round trip uses a separate test file, never the user's real save.
	var clone = load("res://scripts/world_state.gd").new()
	clone.save_file = "user://smoke_test_only.json"
	clone.reset()
	clone.seed_planted = true
	clone.generation = 7
	clone.root_bridges.assign([0, 2])
	clone.has_core = true
	clone.spirit = 25
	clone.save_game(Vector2(1500, 515))
	clone.reset()
	clone.load_game()
	check(clone.generation == 7 and clone.seed_planted and clone.root_bridges == [0, 2], "Save reload retains ecology")
	check(clone.has_core and clone.spirit == 25 and clone.resume_position == Vector2(1500, 515), "Save reload retains item and position")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(clone.save_file))
	clone.free()
	print("SMOKE_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("  FAIL: " + failure)
	get_tree().quit(0 if failures.is_empty() else 1)
