extends Node
## The only persistent model. The four visual seasons share these ecological changes.

const SAVE_PATH = "user://forest_v1.json"
const SEASON_NAMES = ["春之谷", "夏之森", "秋之崖", "冬之冢"]
const SEASON_EN = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const DEATH_RISK = [0.20, 0.30, 0.50, 1.0]
const SHIFT_COST = 25
const GAPS = [Vector2(1050, 1360), Vector2(1940, 2140), Vector2(2650, 2870)]

var season = 0
var generation = 1
var spirit = 100
var has_core = false
var core_found = false
var core_position = Vector2(835, 514)
var resume_position = Vector2(180, 515)
var seed_planted = false
var seed_generation = 0
var vine_turned = false
var stream_diverted = false
var winter_open = false
var root_bridges: Array[int] = []
var echoes: Array[Dictionary] = []
var history: Array[String] = []
var deaths = 0
var shifts = 0
var won = false
var has_save = false
var load_notice = ""
var test_mode = false
var save_file = SAVE_PATH

func _ready() -> void:
	test_mode = "--self-test" in OS.get_cmdline_user_args() or "--capture" in OS.get_cmdline_user_args()
	if not test_mode:
		load_game()

func reset() -> void:
	season = 0
	generation = 1
	spirit = 100
	has_core = false
	core_found = false
	core_position = Vector2(835, 514)
	resume_position = Vector2(180, 515)
	seed_planted = false
	seed_generation = 0
	vine_turned = false
	stream_diverted = false
	winter_open = false
	root_bridges.clear()
	echoes.clear()
	history.clear()
	deaths = 0
	shifts = 0
	won = false
	log_echo("第一代季芽在春之谷苏醒。")

func log_echo(message: String) -> void:
	history.push_front("第 %d 代  ·  %s" % [generation, message])
	if history.size() > 24:
		history.resize(24)

func safe_ground_x(x: float) -> float:
	var result = clampf(x, 110.0, 3870.0)
	for gap in GAPS:
		if result > gap.x - 30 and result < gap.y + 30:
			result = gap.x - 65 if result < (gap.x + gap.y) / 2 else gap.y + 65
	# Keep a dropped core away from the rock, tall ledges, and sealed gate.
	if result > 1740 and result < 1940:
		result = 1690
	if result > 2290 and result < 2450:
		result = 2230
	if result > 3380 and result < 3490:
		result = 3340
	return result

func bury(at: Vector2, reason: String) -> void:
	var x = safe_ground_x(at.x)
	echoes.append({"x": x, "generation": generation, "season": season})
	if echoes.size() > 40:
		echoes.pop_front()
	var nearest = 0
	var distance = INF
	for i in GAPS.size():
		var candidate = absf(at.x - (GAPS[i].x + GAPS[i].y) / 2.0)
		if candidate < distance:
			distance = candidate
			nearest = i
	if not nearest in root_bridges:
		root_bridges.append(nearest)
	log_echo(reason + " 养分让第 %d 处断谷长出根桥。" % (nearest + 1))
	if has_core:
		core_position = Vector2(x, 514)
		has_core = false
	spirit = 100
	generation += 1
	deaths += 1
	season = 0
	resume_position = Vector2(180, 515)

func save_game(at: Vector2) -> void:
	if test_mode:
		return
	resume_position = at
	var data = {
		"version": 1, "season": season, "generation": generation, "spirit": spirit,
		"has_core": has_core, "core_found": core_found,
		"core_position": [core_position.x, core_position.y],
		"resume_position": [at.x, at.y], "seed_planted": seed_planted,
		"seed_generation": seed_generation, "vine_turned": vine_turned,
		"stream_diverted": stream_diverted, "winter_open": winter_open,
		"root_bridges": root_bridges, "echoes": echoes, "history": history,
		"deaths": deaths, "shifts": shifts, "won": won
	}
	var file = FileAccess.open(save_file + ".tmp", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(save_file + ".tmp"), ProjectSettings.globalize_path(save_file))
		has_save = true

func load_game() -> void:
	if not FileAccess.file_exists(save_file):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_file))
	if not data is Dictionary or data.get("version") != 1:
		load_notice = "存档无法读取，可以开始新的旅程。"
		return
	season = clampi(int(data.get("season", 0)), 0, 3)
	generation = maxi(1, int(data.get("generation", 1)))
	spirit = clampi(int(data.get("spirit", 100)), 0, 100)
	has_core = bool(data.get("has_core", false))
	core_found = bool(data.get("core_found", false))
	core_position = _vector(data.get("core_position"), Vector2(835, 514))
	resume_position = _vector(data.get("resume_position"), Vector2(180, 515))
	seed_planted = bool(data.get("seed_planted", false))
	seed_generation = int(data.get("seed_generation", 0))
	vine_turned = bool(data.get("vine_turned", false))
	stream_diverted = bool(data.get("stream_diverted", false))
	winter_open = bool(data.get("winter_open", false))
	for bridge in data.get("root_bridges", []):
		if int(bridge) in [0, 1, 2] and not int(bridge) in root_bridges:
			root_bridges.append(int(bridge))
	for echo in data.get("echoes", []):
		if echo is Dictionary and echo.has("x"):
			echoes.append(echo)
	for entry in data.get("history", []):
		history.append(str(entry))
	deaths = maxi(0, int(data.get("deaths", 0)))
	shifts = maxi(0, int(data.get("shifts", 0)))
	won = bool(data.get("won", false))
	has_save = true

func _vector(value: Variant, fallback: Vector2) -> Vector2:
	if value is Array and value.size() == 2 and value[0] is float and value[1] is float:
		return Vector2(clampf(value[0], 80, 3900), clampf(value[1], 120, 540))
	return fallback
