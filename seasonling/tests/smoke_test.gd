extends Node
## Runs the actual scene with real physics on the painted levels. Never touches player saves.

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

func settle(game: Node) -> void:
	game.player.enabled = true
	await frames(45)

func run(game: Node) -> void:
	game.start_game(true)
	game.state = "play"
	check(WorldState.DEATH_RISK == [0.2, 0.3, 0.5, 1.0, 0.0], "Shift risks per map")
	check(WorldState.season == 0 and not WorldState.has_core and WorldState.core_scene == 0, "Fresh journey starts in spring without the core")
	check(game.perform_shift(0.99) == "no_core", "Cannot shift without core")

	# Every map loads its art and collision, and the spawn point is solid ground.
	for i in WorldState.SCENE_KEYS.size():
		game.enter_scene(i)
		check(game.forest.get_child_count() >= 2, "%s: art and collision loaded" % WorldState.SCENE_KEYS[i])
		await settle(game)
		var p: Vector2 = game.player.position
		check(game.player.is_on_floor() and p.y < 700, "%s: player stands at spawn (at %s)" % [WorldState.SCENE_KEYS[i], p])
		# Walking right from the spawn moves the player; the floor is real collision.
		Input.action_press("move_right")
		await frames(40)
		Input.action_release("move_right")
		check(game.player.position.x > p.x + 20 and game.player.position.y < 700, "%s: can walk from spawn" % WorldState.SCENE_KEYS[i])

	for i in 4:
		check(WorldState.level(i).get("walk_through", false), "%s can be walked through" % WorldState.SCENE_KEYS[i])

	# Real physics: the opening carved in the autumn wall lets the player through.
	game.enter_scene(2)
	game.player.enabled = true
	game.player.position = Vector2(1505, 318)
	await frames(20)
	Input.action_press("move_right")
	for k in 8:
		Input.action_press("jump")
		await frames(14)
		Input.action_release("jump")
		await frames(16)
	Input.action_release("move_right")
	check(game.player.position.x > 1620 and game.player.position.y < 700, "Autumn wall opening is passable (at %s)" % game.player.position)

	# The first core lies on reachable spring ground and is picked up by touch.
	game.enter_scene(0)
	game.player.enabled = true
	game.player.position = WorldState.core_position
	await frames(4)
	check(WorldState.has_core and WorldState.spirit == 100, "Spring core picked up")

	# A survived shift costs spirit and moves to the next map's start.
	check(game.perform_shift(0.99) == "shift", "Shift succeeds on a high roll")
	check(WorldState.season == 1 and WorldState.spirit == 100 - WorldState.SHIFT_COST, "Shift moves to summer and costs %d" % WorldState.SHIFT_COST)
	check(game.player.position.distance_to(WorldState.spawn(1)) < 1, "Shift starts at the summer entrance")

	# Walking off the right edge of a passable map enters the next one.
	var points = WorldState.reachable(1)
	var last = points[points.size() - 1]
	game.player.position = Vector2(last[0], last[1])
	game.player.velocity = Vector2.ZERO
	Input.action_press("move_right")
	await frames(70)
	Input.action_release("move_right")
	await frames(40)
	check(WorldState.season == 2, "Walking out of summer reaches autumn")

	# A failed shift buries this life; the core waits where it fell.
	game.player.position = WorldState.spawn(2) + Vector2(40, 0)
	check(game.perform_shift(0.0) == "death", "Shift fails on a low roll")
	check(WorldState.generation == 2 and WorldState.season == 0 and not WorldState.has_core, "New generation starts in spring")
	check(WorldState.core_scene == 2, "Core stays in autumn")
	check(WorldState.spirit == 100, "Dropped core is refilled")

	# A core dropped in winter stays in winter, on ground the next generation can reach.
	WorldState.has_core = true
	game.enter_scene(3)
	game.player.position = WorldState.spawn(3) + Vector2(30, 0)
	game.die("Winter test")
	check(WorldState.core_scene == 3, "Core dropped in winter stays in winter")
	var on_ground = false
	for q in WorldState.reachable(3):
		if WorldState.core_position == Vector2(q[0], q[1]):
			on_ground = true
	check(on_ground, "Dropped core rests on reachable ground")

	# Winter shifts always end the life.
	WorldState.has_core = true
	WorldState.spirit = 100
	game.enter_scene(3)
	check(game.perform_shift(0.99) == "death", "Winter shift always buries")

	# Long press buries by choice, but only after a deliberate 2.5 s hold.
	WorldState.has_core = true
	game.enter_scene(1)
	var before = WorldState.generation
	var shifts_before = WorldState.shifts
	game.player.enabled = true
	Input.action_press("shift_season")
	await frames(90)
	Input.action_release("shift_season")
	await frames(40)
	check(WorldState.generation == before and WorldState.season == 1, "A 1.5 s hold does not end the life")
	check(WorldState.shifts == shifts_before, "Letting go after the rest bar shows cancels; it does not shift")
	Input.action_press("shift_season")
	await frames(160)
	Input.action_release("shift_season")
	await frames(3)
	check(WorldState.generation == before + 1 and WorldState.core_scene == 1, "Holding 2.5 s buries and leaves the core")
	WorldState.has_core = true
	WorldState.spirit = 100
	game.enter_scene(0)
	game.player.enabled = true
	Input.action_press("shift_season")
	await frames(5)
	Input.action_release("shift_season")
	await frames(60)
	check(WorldState.shifts == shifts_before + 1, "A quick tap still shifts")
	await frames(30)

	# Final map: shifting anywhere but the seed site does nothing; at the site it wins.
	WorldState.has_core = true
	WorldState.spirit = 25
	game.enter_scene(4)
	check(game.perform_shift(0.0) == "far", "Final shift needs the seed site")
	game.player.position = WorldState.seed_site()
	check(game.perform_shift(0.0) == "win" and WorldState.won, "Final shift at the seed site wins")

	await _seal_checks(game)
	await _crouch_checks(game)
	await _safety_checks(game)
	await _language_checks(game)

	# Read/write round trip uses a separate test file, never the user's real save.
	var clone = load("res://scripts/world_state.gd").new()
	clone.save_file = "user://smoke_test_only.json"
	clone.reset()
	clone.generation = 7
	clone.season = 2
	clone.core_scene = 1
	clone.has_core = true
	clone.spirit = 25
	clone.save_game(Vector2(1500, 300))
	clone.reset()
	clone.load_game()
	check(clone.generation == 7 and clone.season == 2 and clone.core_scene == 1, "Save reload retains journey")
	check(clone.has_core and clone.spirit == 25 and clone.resume_position == Vector2(1500, 300), "Save reload retains item and position")
	clone.reset()
	clone.open_seal(0, "rest")
	clone.add_deed("test deed")
	clone.bury(Vector2(100, 300), "test")
	clone.save_game(Vector2(10, 10))
	clone.reset()
	clone.load_game()
	check(clone.is_seal_open(0) and not clone.is_seal_open(1) and clone.seals_open["0"].how == "rest", "Save reload retains opened seals")
	check(clone.lineage.size() == 1 and clone.lineage[0].deeds == ["test deed"], "Save reload retains the lineage")
	# A version 2 save (before seals) still loads, with every seal closed.
	var old = FileAccess.open(clone.save_file, FileAccess.WRITE)
	old.store_string(JSON.stringify({"version": 2, "season": 1, "generation": 3, "spirit": 50, "has_core": true, "core_scene": 1, "core_position": [500, 300], "resume_position": [600, 300], "echoes": [], "history": [], "deaths": 2, "shifts": 1, "won": false}))
	old.close()
	clone.reset()
	clone.load_game()
	check(clone.generation == 3 and clone.season == 1 and clone.seals_opened_count() == 0 and clone.load_notice.is_empty(), "Version 2 saves migrate with closed seals")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(clone.save_file))
	clone.free()
	print("SMOKE_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("  FAIL: " + failure)
	get_tree().quit(0 if failures.is_empty() else 1)

## A reachable standing point in front of the seal of map `index`.
func _seal_spot(game: Node, index: int) -> Vector2:
	game.enter_scene(index)
	var best = Vector2.ZERO
	for p in WorldState.reachable(index):
		var v = Vector2(p[0], p[1])
		if game.forest.at_seal(v) and (best == Vector2.ZERO or v.x > best.x):
			best = v
	return best

func _seal_checks(game: Node) -> void:
	WorldState.reset()
	for i in 4:
		var data = WorldState.seal(i)
		check(not data.is_empty() and not data.spans.is_empty(), "%s has a seal" % WorldState.SCENE_KEYS[i])
		var spot = _seal_spot(game, i)
		check(spot != Vector2.ZERO, "%s seal can be reached on foot" % WorldState.SCENE_KEYS[i])
		check(game.forest.seal_closed(), "%s seal starts closed" % WorldState.SCENE_KEYS[i])
		# Real physics: walking into a closed seal stops at it.
		game.player.enabled = true
		game.player.position = spot
		game.player.velocity = Vector2.ZERO
		Input.action_press("move_right")
		for k in 4:
			Input.action_press("jump")
			await frames(12)
			Input.action_release("jump")
			await frames(18)
		Input.action_release("move_right")
		check(game.player.position.x < float(data.x), "%s seal blocks the way (at %s)" % [WorldState.SCENE_KEYS[i], game.player.position])
	check(WorldState.seal(4).is_empty(), "The final map has no seal")

	# A survived shift in front of the spring seal tears it open for good.
	WorldState.reset()
	WorldState.has_core = true
	game.player.position = _seal_spot(game, 0)
	check(game.perform_shift(0.99) == "shift" and WorldState.season == 1, "Shift at the spring seal reaches summer")
	check(WorldState.is_seal_open(0) and WorldState.seals_open["0"].how == "shift", "Shift at the seal opens it")
	check(WorldState.t("撕开了%s") % (WorldState.t("%s的%s") % [WorldState.SEASON_NAMES[0], WorldState.seal_name(0)]) in WorldState.deeds, "Tearing a seal is remembered")

	# Shifting away from the seal crosses the season but leaves the seal closed.
	WorldState.has_core = true
	WorldState.spirit = 100
	game.enter_scene(1)
	game.player.position = WorldState.spawn(1)
	check(game.perform_shift(0.99) == "shift" and not WorldState.is_seal_open(1), "Shift away from the seal leaves it closed")

	# A failed shift at a seal ends the life; the seal stays and the core waits in front of it.
	WorldState.has_core = true
	WorldState.spirit = 100
	game.player.position = _seal_spot(game, 1)
	var gen = WorldState.generation
	check(game.perform_shift(0.0) == "death" and WorldState.generation == gen + 1, "Failed shift at the seal buries")
	check(not WorldState.is_seal_open(1), "Failed shift does not open the seal")
	check(WorldState.core_scene == 1 and WorldState.core_position.x < float(WorldState.seal(1).x), "Core waits in front of the closed seal")

	# Resting in front of a seal (long press) opens it, even without the core.
	WorldState.has_core = false
	game.player.position = _seal_spot(game, 2)
	game.player.velocity = Vector2.ZERO
	game.player.enabled = true
	await frames(2)
	Input.action_press("shift_season")
	await frames(160)
	Input.action_release("shift_season")
	await frames(3)
	check(WorldState.is_seal_open(2) and WorldState.seals_open["2"].how == "rest", "Resting at the autumn seal opens it")
	check(WorldState.lineage.size() >= 2 and not WorldState.lineage[-1].deeds.is_empty(), "The lineage remembers the rest")
	# Real physics: the next generation walks through where the seal stood.
	var spot = _seal_spot(game, 2)
	game.enter_scene(2)
	check(not game.forest.seal_closed(), "Opened seal has no wall")
	var autumn = WorldState.seal(2)
	var start = Vector2.ZERO
	for p in WorldState.reachable(2):
		if p[0] < float(autumn.x) and p[0] > float(autumn.x) - 190 and p[1] > 200 and (start == Vector2.ZERO or p[0] > start.x):
			start = Vector2(p[0], p[1])
	game.player.position = start
	game.player.velocity = Vector2.ZERO
	game.player.enabled = true
	Input.action_press("move_right")
	for k in 6:
		Input.action_press("jump")
		await frames(12)
		Input.action_release("jump")
		await frames(18)
	Input.action_release("move_right")
	check(game.player.position.x > float(autumn.x) + 20, "The opened autumn seal can be walked through (at %s)" % game.player.position)

	# Winter: a shift always buries and never melts the ice; resting does.
	WorldState.has_core = true
	WorldState.spirit = 100
	game.player.position = _seal_spot(game, 3)
	check(game.perform_shift(0.99) == "death" and not WorldState.is_seal_open(3), "Winter shift never opens the ice")
	game.player.position = _seal_spot(game, 3)
	game.die("rest", game.forest.at_seal(game.player.position))
	check(WorldState.is_seal_open(3), "Resting at the winter seal opens it")

	# The dropped core never lands beyond a closed seal, from anywhere near it.
	WorldState.has_core = true
	WorldState.season = 1
	var summer = WorldState.seal(1)
	var drop = WorldState._drop_point(1, Vector2(float(summer.x) + 6, 300))
	check(drop.x < float(summer.x), "Drop point stays in front of a closed seal")
	WorldState.season = 0
	WorldState.has_core = false
	WorldState.reset()

## Spring's low tunnels: too low to walk through standing, passable crouched.
func _tunnel_run(game: Node, from: Vector2, direction: String, crouch: bool, jump: bool, season: int = 0) -> Vector2:
	for i in 4:
		WorldState.seals_open[str(i)] = {"generation": 1, "how": "rest", "seen": true}
	game.enter_scene(season)
	game.player.enabled = true
	game.player.position = from
	game.player.velocity = Vector2.ZERO
	await frames(20)
	Input.action_press(direction)
	if crouch:
		Input.action_press("climb_down")
	for k in 6:
		if jump:
			Input.action_press("jump")
		await frames(10)
		Input.action_release("jump")
		await frames(20)
	Input.action_release(direction)
	Input.action_release("climb_down")
	await frames(30)
	return game.player.position

## Softlock safety: explorer routes exist, cores never drop into pits, wedged bodies can jump
## out, and the firefly guide appears for a player who stops making progress.
func _safety_checks(game: Node) -> void:
	WorldState.reset()
	for i in 5:
		for open in ([false, true] if i < 4 else [true]):
			check(not WorldState.route(i, open).is_empty(), "%s (%s): explorer route data present" % [WorldState.SCENE_KEYS[i], "open" if open else "closed"])
	# A core lost at the bottom of the old autumn pit comes to rest on a route spot.
	WorldState.season = 2
	var drop = WorldState._drop_point(2, Vector2(1400, 600))
	check(not WorldState.nearest_route_point(2, drop, 4).is_empty(), "A core dropped in a pit lands where the route continues (at %s)" % drop)
	# Wedged in a crack: no floor, no movement, yet a jump gets out.
	game.enter_scene(2)
	game.player.enabled = true
	game.player.position = Vector2(2118, 412)
	game.player.velocity = Vector2.ZERO
	await frames(40)
	var wedged_at = game.player.position
	Input.action_press("jump")
	await frames(14)
	Input.action_release("jump")
	await frames(4)
	check(game.player.is_on_floor() or game.player.position.y < wedged_at.y - 20 or game.player.wedged_time == 0.0, "A wedged body can jump out of a crack (from %s to %s)" % [wedged_at, game.player.position])
	# Standing still away from the goal for a while brings the firefly.
	game.enter_scene(1)
	game.player.enabled = true
	await frames(30)
	game.guide_stuck = game.GUIDE_AFTER + 1
	game.guide_check = 0
	await frames(20)
	check(game.forest.guide_on and game.forest.guide_path.size() > 1, "The firefly guide appears when stuck")
	var first = game.forest.guide_path[1] if game.forest.guide_path.size() > 1 else Vector2.ZERO
	check(WorldState.nearest_route_point(1, first, 4).size() > 0 and int(WorldState.nearest_route_point(1, first, 4)[2]) < int(WorldState.nearest_route_point(1, game.player.position)[2]), "The firefly leads closer to the seal")
	game.enter_scene(0)
	check(not game.forest.guide_on, "The guide resets on a new map")
	WorldState.reset()

## English is the default; Chinese can be chosen in settings and every screen rebuilds.
func _language_checks(game: Node) -> void:
	check(WorldState.lang == "en" and WorldState.SEASON_NAMES[0] == "Spring Vale", "English is the default language")
	check(WorldState.t("设置") == "Settings" and WorldState.seal_name(3) == "Ice Thorns", "English text is looked up")
	game.show_menu()
	game.show_settings()
	game.set_language("zh")
	await frames(2)
	check(WorldState.lang == "zh" and WorldState.SEASON_NAMES[0] == "春之谷" and WorldState.t("设置") == "设置", "Switching to Chinese")
	check(game.state == "settings" and game.season_chips.size() == 5 and game.season_chips[0].text == "春", "Settings stay open and the HUD rebuilds in Chinese")
	game.set_language("en")
	await frames(2)
	check(game.season_chips[0].text == "Spring" and game.presentation.settings_return == "menu", "Switching back to English keeps the way back to the menu")
	game.show_menu()

func _crouch_checks(game: Node) -> void:
	WorldState.reset()
	var p: Vector2
	p = await _tunnel_run(game, Vector2(705, 250), "move_right", true, false)
	check(p.x > 880, "Crouching passes the upper spring tunnel (at %s)" % p)
	p = await _tunnel_run(game, Vector2(705, 250), "move_right", false, false)
	check(p.x > 880, "Walking into the upper spring tunnel crouches automatically (at %s)" % p)
	p = await _tunnel_run(game, Vector2(900, 250), "move_left", false, false)
	check(p.x < 700, "The upper spring tunnel works both ways (at %s)" % p)
	check(game.player.crouching == false or not game.player.can_stand(), "Player stands up again once there is room")
	p = await _tunnel_run(game, Vector2(530, 615), "move_left", true, false)
	check(p.x < 370, "Crouching passes the lower spring tunnel (at %s)" % p)
	p = await _tunnel_run(game, Vector2(320, 665), "move_right", false, true)
	check(p.x > 470, "The lower spring tunnel works both ways (at %s)" % p)
	p = await _tunnel_run(game, Vector2(1922, 161), "move_right", false, true, 2)
	check(p.x > 2030, "Crouching passes the narrow autumn tube (at %s)" % p)
	p = await _tunnel_run(game, Vector2(700, 400), "move_right", false, false, 4)
	check(p.x > 840, "The final map's low passage can be walked into (at %s)" % p)
	WorldState.reset()
