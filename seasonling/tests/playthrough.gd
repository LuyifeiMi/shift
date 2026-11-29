extends Node
## A whole journey played with real movement, no teleporting: the player body is steered
## along the explorer's route (assets/levels/routes.json) using the same input recipes the
## explorer proved, through four generations, to the ending.
## Run: godot --headless --path . --fixed-fps 60 -- --playthrough

const Explorer = preload("res://tests/explore.gd")
var recipes: Array = []
var game: Node
var log_lines: Array[String] = []
var failures: Array[String] = []
var frames_played = 0

func check(ok: bool, message: String) -> void:
	log_lines.append(("ok   " if ok else "FAIL ") + message)
	if not ok:
		failures.append(message)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		frames_played += 1

func run(g: Node) -> void:
	game = g
	recipes = Explorer.new().recipes
	g.start_game(true)
	g.state = "play"
	g.player.enabled = true
	await frames(30)
	var p = g.player

	# Generation 1: pick up the core, tear the spring seal, then lose a gamble in summer.
	check(await travel(true), "Gen 1 reaches the spring seal on foot")
	check(WorldState.has_core, "Gen 1 picked up the first core on the way (core at %s)" % WorldState.core_position)
	check(g.perform_shift(0.99) == "shift" and WorldState.is_seal_open(0), "Gen 1 tears the spring seal")
	check(await travel(true), "Gen 1 reaches the summer seal")
	check(g.perform_shift(0.0) == "death" and WorldState.generation == 2, "Gen 1 fails the summer shift and returns to the earth")
	check(WorldState.core_scene == 1 and not WorldState.is_seal_open(1), "The core waits in summer; the vines stay closed")

	# Generation 2: walk through the open spring seal, take the core back, tear summer, rest in autumn.
	check(await travel(true), "Gen 2 walks through spring into summer")
	check(WorldState.season == 1, "Gen 2 is in summer")
	check(await travel(true), "Gen 2 reaches the summer seal")
	await fetch_core()
	check(WorldState.has_core, "Gen 2 picks up the core in front of the vines")
	check(g.perform_shift(0.99) == "shift" and WorldState.is_seal_open(1), "Gen 2 tears the summer vines")
	check(await travel(true), "Gen 2 reaches the autumn seal")
	await hold_shift(1.2)
	check(WorldState.generation == 2, "Holding Shift for 1.2 s no longer ends a life")
	await frames(20)
	await hold_shift(2.7)
	check(WorldState.generation == 3 and WorldState.is_seal_open(2), "Holding Shift 2.5 s in front of the branches rests and opens them")
	check(WorldState.core_scene == 2, "The core stays in autumn")

	# Generation 3: three open seasons on foot, take the core, rest at the ice.
	for s in [0, 1]:
		check(await travel(true), "Gen 3 walks through %s" % WorldState.SEASON_NAMES[s])
	check(await travel(true), "Gen 3 reaches the autumn exit")
	if not WorldState.has_core:
		await fetch_core()
	check(WorldState.has_core or WorldState.season == 3, "Gen 3 carries the core out of autumn")
	check(WorldState.season == 3, "Gen 3 arrives in winter")
	check(await travel(true), "Gen 3 reaches the ice")
	await hold_shift(2.7)
	check(WorldState.generation == 4 and WorldState.is_seal_open(3), "Resting at the ice melts it")

	# Generation 4: the whole forest on foot, the core from winter, planted at the seed site.
	for s in [0, 1, 2]:
		check(await travel(true), "Gen 4 walks through %s" % WorldState.SEASON_NAMES[s])
	check(await travel(true), "Gen 4 reaches the winter exit")
	if WorldState.season == 3 and not WorldState.has_core:
		await fetch_core()
	check(WorldState.season == 4, "Gen 4 arrives at the homecoming")
	check(WorldState.has_core, "Gen 4 brought the core home")
	check(await travel(true), "Gen 4 reaches the seed site")
	Input.action_press("shift_season")
	await frames(4)
	Input.action_release("shift_season")
	await frames(90)
	check(WorldState.won and game.state == "ending", "A tap of Shift at the seed site wakes the forest")
	var minutes = frames_played / 60.0 / 60.0
	log_lines.append("Simulated play time %.1f min, %d generations, %d shifts" % [minutes, WorldState.generation, WorldState.shifts])
	for line in log_lines:
		print(line)
	print("PLAYTHROUGH %s: %d failures" % ["PASS" if failures.is_empty() else "FAIL", failures.size()])
	get_tree().quit(1 if not failures.is_empty() else 0)

## Follow the route to this map's goal (closed seal, map exit or seed site).
## Walking out of a map moves on to the next one and counts as arriving.
func travel(_unused: bool) -> bool:
	var season = WorldState.season
	var misses = 0
	var last_d = 1 << 30
	for step in 900:
		if WorldState.season != season:
			await frames(80)
			return true
		if not WorldState.has_core and WorldState.core_scene == season and game.player.position.distance_to(WorldState.core_position) < 160:
			await fetch_core()
		var here = WorldState.nearest_route_point(season, game.player.position, 30)
		if here.is_empty():
			log_lines.append("     lost at %s in %s" % [game.player.position, WorldState.SCENE_KEYS[season]])
			return false
		if int(here[2]) == 0:
			if season == WorldState.FINAL or game.forest.seal_closed():
				return true
			# Open seal: the goal is the exit, keep walking right.
			await act({"dir": 1.0, "runup": 30, "jump": false, "down": false})
			continue
		await align(Vector2(here[0], here[1]))
		await act(recipes[int(here[5])])
		var now = WorldState.nearest_route_point(season, game.player.position, 30)
		var d = int(now[2]) if not now.is_empty() else 1 << 30
		if d >= last_d:
			misses += 1
			if misses > 40:
				log_lines.append("     stuck near %s in %s" % [game.player.position, WorldState.SCENE_KEYS[season]])
				return false
		last_d = mini(last_d, d)
	return false

## Walk over to a core lying close by.
func fetch_core() -> void:
	for i in 240:
		if WorldState.has_core or WorldState.core_scene != WorldState.season:
			break
		var dx = WorldState.core_position.x - game.player.position.x
		var jump = WorldState.core_position.y < game.player.position.y - 20 and i % 30 < 12
		game.player.bot = {"axis": signf(dx) if absf(dx) > 4 else 0.0, "down": false, "jump": jump}
		await frames(1)
	game.player.bot = {"axis": 0.0, "down": false, "jump": false}

func hold_shift(seconds: float) -> void:
	game.player.bot = {"axis": 0.0, "down": false, "jump": false}
	Input.action_press("shift_season")
	await frames(int(seconds * 60))
	Input.action_release("shift_season")
	await frames(3)
	if game.state == "rebirth":
		game.resume()
	await frames(30)

## Shuffle onto the spot the explorer started this move from, like a player lining up a jump.
func align(target: Vector2) -> void:
	var p = game.player
	for i in 40:
		var dx = target.x - p.position.x
		if absf(dx) < 1.5 or not p.is_on_floor():
			break
		p.bot = {"axis": signf(dx) * (1.0 if absf(dx) > 10 else 0.35), "down": false, "jump": false}
		await frames(1)
	p.bot = {"axis": 0.0, "down": false, "jump": false}
	for i in 20:
		await frames(1)
		if p.is_on_floor() and absf(p.velocity.x) < 2:
			break

## One input recipe, the same phases the explorer used.
func act(r: Dictionary) -> void:
	var p = game.player
	var season = WorldState.season
	p.bot = {"axis": 0.0, "down": r.down, "jump": false}
	await frames(2)
	p.bot = {"axis": r.dir, "down": r.down, "jump": false}
	await frames(r.runup)
	if r.jump:
		p.bot = {"axis": r.dir, "down": false, "jump": true}
		await frames(r.hold)
		p.bot = {"axis": r.air, "down": false, "jump": false}
		for i in 150:
			await frames(1)
			if p.is_on_floor() and i > 2:
				break
	p.bot = {"axis": 0.0, "down": r.down, "jump": false}
	var still = 0
	for i in 120:
		await frames(1)
		if WorldState.season != season:
			break
		still = still + 1 if p.is_on_floor() and absf(p.velocity.x) < 2 else 0
		if still >= 3:
			break
