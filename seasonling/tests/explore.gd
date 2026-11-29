extends Node
## Play-tester bot: explores every map with real player physics to find softlocks.
## Many bodies run at once; each tries short input recipes (walk, crouch, run-up jumps of
## several heights, mid-air steering) from every place the explorer has landed so far.
## Run: godot --headless --path . --fixed-fps 60 -- --explore OUT.json [season]

const PlayerScript = preload("res://scripts/player.gd")
const CELL = 12.0
const BOTS = 128
const MAX_NODES = 5000

var game: Node
var bots: Array = []
var jobs: Array = []           # [node_key, recipe]
var nodes = {}                 # key -> {"pos": Vector2, "crouch": bool}
var edges = {}                 # key -> {key: recipe index}
var frontier: Array = []
var wedges: Array = []
var falls = 0
var recipes: Array = []
## Every move is tried from the spot and from 5 px to either side. Only moves that land in
## the same place all three times count for the route: no frame-perfect jumps.
const OFFSETS = [0.0, -5.0, 5.0]
var pending = {}               # "from|recipe" -> [landing keys or ""]
var fragile = 0

func _init() -> void:
	process_physics_priority = -100
	for dir in [-1.0, 1.0]:
		for runup in [0, 14]:
			for hold in [4, 18]:
				for air in [dir, 0.0]:
					recipes.append({"dir": dir, "runup": runup, "jump": true, "hold": hold, "air": air, "down": false})
		recipes.append({"dir": dir, "runup": 6, "jump": false, "down": false})
		recipes.append({"dir": dir, "runup": 22, "jump": false, "down": false})
		recipes.append({"dir": dir, "runup": 22, "jump": false, "down": true})
		# Jump straight up, then steer: climbs onto ledges right above.
		for hold in [6, 18]:
			recipes.append({"dir": 0.0, "runup": 0, "jump": true, "hold": hold, "air": dir, "down": false})

func run(g: Node) -> void:
	game = g
	var args = OS.get_cmdline_user_args()
	var out_path = args[args.find("--explore") + 1]
	var only = -1
	if args.size() > args.find("--explore") + 2:
		only = int(args[args.find("--explore") + 2])
	g.start_game(true)
	g.state = "play"
	var report = []
	for season in 5:
		if only >= 0 and season != only:
			continue
		for open in ([false, true] if season < 4 else [true]):
			var started = Time.get_ticks_msec()
			var result = await _explore(season, open)
			result["seconds"] = (Time.get_ticks_msec() - started) / 1000.0
			var brief = result.duplicate()
			brief.erase("route")
			print("EXPLORE ", JSON.stringify(brief))
			report.append(result)
	var file = FileAccess.open(out_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	get_tree().quit()

func _explore(season: int, open: bool) -> Dictionary:
	WorldState.seals_open.clear()
	for i in 4:
		if i < season or (i == season and open):
			WorldState.seals_open[str(i)] = {"generation": 1, "how": "rest", "seen": true}
	WorldState.season = season
	game.enter_scene(season)
	game.player.enabled = false
	game.player.collision_layer = 0
	game.player.position = Vector2(-9000, -9000)
	for b in bots:
		b.body.queue_free()
	bots.clear()
	await get_tree().physics_frame
	for i in BOTS:
		var b = PlayerScript.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.visible = false
		game.player.get_parent().add_child(b)
		b.max_x = game.forest.width
		b.enabled = false
		b.position = Vector2(-9000 - i * 50, -9000)
		bots.append({"body": b, "job": null})
	nodes.clear()
	edges.clear()
	frontier.clear()
	jobs.clear()
	pending.clear()
	fragile = 0
	wedges.clear()
	falls = 0
	var start = WorldState.spawn(season)
	var start_key = _add_node(start, false)
	while true:
		if jobs.is_empty() and not frontier.is_empty():
			var key = frontier.pop_front()
			for r in recipes:
				for o in OFFSETS:
					jobs.append([key, r, o])
		var busy = false
		for slot in bots:
			if slot.job == null and not jobs.is_empty():
				_begin(slot, jobs.pop_back())
			if slot.job != null:
				busy = true
		if not busy and jobs.is_empty() and frontier.is_empty():
			break
		await get_tree().physics_frame
		for slot in bots:
			if slot.job != null:
				_step(slot)
		if nodes.size() >= MAX_NODES:
			break
	return _analyse(season, open, start_key)

func _begin(slot: Dictionary, job: Array) -> void:
	var b = slot.body
	var n = nodes[job[0]]
	b.position = n.pos + Vector2(job[2], -2.0 if job[2] != 0.0 else 0.0)
	b.velocity = Vector2.ZERO
	b._set_crouch(n.crouch)
	b.enabled = true
	b.bot = {"axis": 0.0, "down": false, "jump": false}
	b._bot_jump_was = false
	slot.job = {"from": job[0], "r": job[1], "t": 0, "phase": "pre", "pt": 0, "still": 0, "o": job[2]}

func _step(slot: Dictionary) -> void:
	var b = slot.body
	var j = slot.job
	var r = j.r
	j.t += 1
	j.pt += 1
	var on_floor = b.is_on_floor()
	match j.phase:
		"pre":
			b.bot = {"axis": 0.0, "down": r.down, "jump": false}
			if j.pt >= 2:
				j.phase = "run"; j.pt = 0
		"run":
			b.bot = {"axis": r.dir, "down": r.down, "jump": false}
			if j.pt >= r.runup:
				j.phase = "hold" if r.jump else "settle"; j.pt = 0
		"hold":
			b.bot = {"axis": r.dir, "down": false, "jump": true}
			if j.pt >= r.hold:
				j.phase = "air"; j.pt = 0
		"air":
			b.bot = {"axis": r.air, "down": false, "jump": false}
			if (on_floor and j.pt > 2) or j.pt > 150:
				j.phase = "settle"; j.pt = 0
		"settle":
			b.bot = {"axis": 0.0, "down": r.down, "jump": false}
			j.still = j.still + 1 if on_floor and absf(b.velocity.x) < 2 else 0
			if j.still >= 3:
				_finish(slot, true)
				return
			if j.pt > 120:
				_finish(slot, false)
				return
	if b.position.y > 740:
		falls += 1
		_finish(slot, null)

func _finish(slot: Dictionary, landed) -> void:
	var b = slot.body
	var j = slot.job
	slot.job = null
	b.enabled = false
	var key = ""
	if landed == false:
		wedges.append([roundi(b.position.x), roundi(b.position.y)])
	elif landed == true:
		key = _add_node(b.position, b.crouching)
	b.position = Vector2(-9000, -9000)
	var ri = recipes.find(j.r)
	var tag = "%s|%d" % [j.from, ri]
	if not pending.has(tag):
		pending[tag] = {}
	pending[tag][j.o] = key
	if pending[tag].size() < OFFSETS.size():
		return
	var lands = pending[tag]
	pending.erase(tag)
	var main = lands[0.0]
	if main == "":
		return
	var robust = true
	for o in lands:
		if lands[o] == "" or nodes[lands[o]].pos.distance_to(nodes[main].pos) > 26:
			robust = false
	if robust:
		if not edges[j.from].has(main):
			edges[j.from][main] = ri
	else:
		fragile += 1

func _key(p: Vector2) -> String:
	return "%d,%d" % [floori(p.x / CELL), floori(p.y / CELL)]

func _add_node(p: Vector2, crouch: bool) -> String:
	var key = _key(p)
	if not nodes.has(key):
		nodes[key] = {"pos": p, "crouch": crouch}
		edges[key] = {}
		frontier.append(key)
	return key

func _goal(season: int, open: bool, p: Vector2) -> bool:
	if season == WorldState.FINAL:
		return game.forest.at_seed_site(p)
	if open:
		return p.x >= game.forest.width - 40
	return game.forest.at_seal(p)

func _analyse(season: int, open: bool, start_key: String) -> Dictionary:
	# Cells that can still reach the goal (reverse search over the landed-move graph).
	var reverse = {}
	for a in edges:
		for b in edges[a]:
			if not reverse.has(b):
				reverse[b] = []
			reverse[b].append(a)
	var good = {}            # key -> moves left to the goal
	var queue = []
	for k in nodes:
		if _goal(season, open, nodes[k].pos):
			good[k] = 0
			queue.append(k)
	var head = 0
	while head < queue.size():
		var k = queue[head]
		head += 1
		for a in reverse.get(k, []):
			if not good.has(a):
				good[a] = good[k] + 1
				queue.append(a)
	# Guide data for the in-game firefly: every cell's next step towards the goal.
	var route = []
	for k in good:
		var p = nodes[k].pos
		var next = p
		var how = -1
		for b in edges[k]:
			if good.has(b) and good[b] == good[k] - 1:
				next = nodes[b].pos
				how = edges[k][b]
				break
		route.append([roundi(p.x), roundi(p.y), good[k], roundi(next.x), roundi(next.y), how])
	var traps = []
	for k in nodes:
		if not good.has(k):
			traps.append([roundi(nodes[k].pos.x), roundi(nodes[k].pos.y)])
	traps.sort()
	# Level points the game may drop the core on: are they reachable and not in a trap?
	var drop_bad = []
	var drop_unreached = []
	var limit = INF
	if not open and season < 4:
		limit = float(WorldState.seal(season).x) - 24
	for p in WorldState.reachable(season):
		if p[0] > limit:
			continue
		var point = Vector2(p[0], p[1])
		var near = ""
		var best = 24.0 * 24.0
		for k in nodes:
			var d = nodes[k].pos.distance_squared_to(point)
			if d < best:
				best = d
				near = k
		if near == "":
			drop_unreached.append(p)
		elif not good.has(near):
			drop_bad.append(p)
	var max_x = 0.0
	for k in nodes:
		max_x = maxf(max_x, nodes[k].pos.x)
	var core_ok = true
	if season == 0:
		core_ok = false
		for k in nodes:
			if nodes[k].pos.distance_to(WorldState._first_core_position()) < 30:
				core_ok = true
	return {
		"season": season, "open": open, "nodes": nodes.size(), "goal_reached": good.has(start_key),
		"max_x": roundi(max_x), "width": game.forest.width, "traps": traps, "wedges": wedges.slice(0, 40),
		"falls": falls, "fragile": fragile, "drop_bad": drop_bad, "drop_unreached": drop_unreached, "first_core_reachable": core_ok,
		"route": route
	}
