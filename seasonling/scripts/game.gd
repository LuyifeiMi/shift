extends Node2D

const UIScript = preload("res://scripts/game_ui.gd")
const EffectsScript = preload("res://scripts/forest_effects.gd")
const AudioScript = preload("res://scripts/game_audio.gd")
const ForestScript = preload("res://scripts/forest.gd")
const PlayerScript = preload("res://scripts/player.gd")
const GaugeScript = preload("res://scripts/core_gauge.gd")
const INK = Color("10252a")
const PAPER = Color("e7e8ce")
const MINT = Color("89d6bf")
const MUTED = Color("a8beb3")

var forest: Node2D
var player: CharacterBody2D
var camera: Camera2D
var ui: Control
var hud: Control
var modal: Control
var fade: ColorRect
var season_label: Label
var generation_label: Label
var objective_label: Label
var spirit_label: Label
var risk_label: Label
var context_label: Label
var context_detail: Label
var toast_label: Label
var toast_detail: Label
var toast_panel: Panel
var progress_line: ColorRect
var progress_fill: ColorRect
var season_chips: Array[Label] = []
var state = "menu"
var transitioning = false
var shift_hold = 0.0
var shift_latched = false
var toast_time = 0.0
var play_time = 0.0
var auto_save_time = 0.0
var ignore_action_frame = -1
var theme_font: SystemFont
var presentation
var effects: Node2D
var game_audio: Node
var master_volume = 0.8
var music_volume = 0.45
var fullscreen = false
var hints_enabled = true
var reduced_motion = false
var resolution_index = 0
var using_controller = false
var foot_timer = 0.0
var camera_impact = 0.0
var quitting = false
var journey_started = false

func _ready() -> void:
	_setup_input()
	theme_font = SystemFont.new()
	theme_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	forest = ForestScript.new()
	add_child(forest)
	player = PlayerScript.new()
	player.position = Vector2(980, 470)
	player.scale = Vector2(2.6, 2.6)
	add_child(player)
	camera = Camera2D.new()
	camera.position = Vector2(640, 360)
	camera.position_smoothing_enabled = false
	camera.limit_left = 0
	camera.limit_right = 4000
	camera.limit_top = 0
	camera.limit_bottom = 720
	add_child(camera)
	var layer = CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var app_theme = Theme.new()
	app_theme.default_font = theme_font
	app_theme.default_font_size = 17
	ui.theme = app_theme
	layer.add_child(ui)
	presentation = UIScript.new(self)
	effects = EffectsScript.new()
	add_child(effects)
	game_audio = AudioScript.new()
	add_child(game_audio)
	load_preferences()
	player.jumped.connect(func(): effects.burst(player.position + Vector2(0, 24), Color("adbd94"), 9, 55))
	player.landed.connect(func(): effects.burst(player.position + Vector2(0, 25), Color("b8c79d"), 12, 65); camera_impact = 1.6 if not reduced_motion else 0.0)
	_build_hud()
	fade = ColorRect.new()
	fade.color = INK
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0
	ui.add_child(fade)
	show_menu()
	get_tree().auto_accept_quit = false
	if "--self-test" in OS.get_cmdline_user_args():
		call_deferred("_run_tests")
	elif "--capture" in OS.get_cmdline_user_args():
		call_deferred("_capture")
	elif "--check-launch" in OS.get_cmdline_user_args():
		get_tree().create_timer(0.5).timeout.connect(quit_game)

func _setup_input() -> void:
	var bindings = {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "climb_up": [KEY_W, KEY_UP],
		"climb_down": [KEY_S, KEY_DOWN], "interact": [KEY_E],
		"shift_season": [KEY_SHIFT], "inventory": [KEY_TAB, KEY_I], "pause_game": [KEY_ESCAPE]
	}
	for action in bindings:
		InputMap.add_action(action)
		for key in bindings[action]:
			var event = InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

	var joy_buttons = {"move_left": JOY_BUTTON_DPAD_LEFT, "move_right": JOY_BUTTON_DPAD_RIGHT, "climb_up": JOY_BUTTON_DPAD_UP, "climb_down": JOY_BUTTON_DPAD_DOWN, "jump": JOY_BUTTON_A, "interact": JOY_BUTTON_X, "shift_season": JOY_BUTTON_RIGHT_SHOULDER, "inventory": JOY_BUTTON_Y, "pause_game": JOY_BUTTON_START}
	for action in joy_buttons:
		var event = InputEventJoypadButton.new()
		event.button_index = joy_buttons[action]
		InputMap.action_add_event(action, event)
	for action in ["move_left", "move_right", "climb_up", "climb_down"]:
		var event = InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_X if action in ["move_left", "move_right"] else JOY_AXIS_LEFT_Y
		event.axis_value = -1 if action in ["move_left", "climb_up"] else 1
		InputMap.action_add_event(action, event)
		InputMap.action_set_deadzone(action, 0.25)

func _build_hud() -> void:
	presentation.build_hud()

func _process(delta: float) -> void:
	player.enabled = state == "play" and not transitioning
	forest.core_visible = WorldState.seed_planted or WorldState.core_found
	if state != "play":
		return
	play_time += delta
	toast_time = maxf(0, toast_time - delta)
	toast_panel.visible = toast_time > 0
	_update_hud()
	if transitioning:
		return
	camera.position.x = lerpf(camera.position.x, clampf(player.position.x + player.facing * 75, 640, 3360), 1 - exp(-delta * 5))
	camera_impact = move_toward(camera_impact, 0, delta * 6)
	camera.offset = Vector2(sin(play_time * 63), cos(play_time * 49)) * camera_impact if not reduced_motion else Vector2.ZERO
	foot_timer -= delta
	if player.walking and foot_timer <= 0:
		foot_timer = 0.26
		game_audio.tone("step")
		effects.burst(player.position + Vector2(-player.facing * 9, 26), Color("bac6a0"), 2, 25)
	_update_interaction_prompt()
	player.climb_available = forest.can_climb(player.position)
	player.in_water = WorldState.stream_diverted and Rect2(2150, 510, 300, 80).has_point(player.position)
	if player.position.y > 790:
		die("季芽落入断谷，化作了森林的养分。")
		return
	if not WorldState.has_core and forest.core_visible and player.position.distance_to(WorldState.core_position) < 44:
		pickup_core()
	if Engine.get_process_frames() == ignore_action_frame:
		return
	if Input.is_action_just_pressed("pause_game"):
		show_pause()
		return
	if Input.is_action_just_pressed("inventory"):
		show_inventory()
		return
	if Input.is_action_just_pressed("interact"):
		interact()
	if Input.is_action_just_pressed("shift_season"):
		shift_hold = 0
		shift_latched = false
	if Input.is_action_pressed("shift_season") and not shift_latched:
		shift_hold += delta
		if shift_hold >= 1.2:
			shift_latched = true
			die("季芽选择在此长眠，将道路留给下一代。")
	if Input.is_action_just_released("shift_season"):
		if not shift_latched and shift_hold > 0:
			animate_shift()
		shift_hold = 0
	auto_save_time += delta
	if auto_save_time >= 8 and player.is_on_floor():
		auto_save_time = 0
		WorldState.save_game(player.position)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		using_controller = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_controller = false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		fullscreen = not fullscreen
		apply_preferences(true)
		if state == "settings" and is_instance_valid(presentation.fullscreen_check):
			presentation.fullscreen_check.set_pressed_no_signal(fullscreen)
		get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or event.is_echo():
		return
	if state == "settings" and (event.is_action("pause_game") or event.is_action("ui_cancel")):
		presentation.close_settings()
		ignore_action_frame = Engine.get_process_frames()
		get_viewport().set_input_as_handled()
	elif state in ["help", "confirm"] and (event.is_action("pause_game") or event.is_action("ui_cancel")):
		show_menu()
		get_viewport().set_input_as_handled()
	elif state in ["pause", "inventory"] and (event.is_action("pause_game") or event.is_action("inventory") or event.is_action("ui_cancel")):
		resume()
		get_viewport().set_input_as_handled()

func _update_hud() -> void:
	season_label.text = WorldState.SEASON_NAMES[WorldState.season]
	generation_label.text = "第 %d 代  ·  %s" % [WorldState.generation, ["萌发", "舒展", "回响", "归根"][WorldState.season]]
	spirit_label.text = "%d" % WorldState.spirit if WorldState.has_core else "—"
	for i in 4:
		season_chips[i].modulate = MINT if i == WorldState.season else Color("6d8579")
	var rate = roundi(WorldState.DEATH_RISK[WorldState.season] * 100)
	risk_label.text = "%s → %s  ·  归土风险 %d%%" % [["春", "夏", "秋", "冬"][WorldState.season], ["夏", "秋", "冬", "春"][WorldState.season], rate]
	risk_label.modulate = Color("e7b994") if rate >= 50 else Color.WHITE
	objective_label.text = _objective().replace("当前目标  /  ", "").replace("最终目标  /  ", "")
	objective_label.visible = hints_enabled
	presentation.objective_heading.visible = hints_enabled
	var context = _context()
	context_label.text = context[0]
	context_detail.text = context[1]
	if using_controller:
		context_label.text = context_label.text.replace("Shift", "RB").replace("E ·", "X ·").replace("W / S", "左摇杆 ↑ / ↓")
	context_label.visible = hints_enabled
	context_detail.visible = hints_enabled
	presentation.controls_hint.text = "左摇杆  移动   A  跳跃   X  交互   RB  换季" if using_controller else "A / D  移动    空格  跳跃    E  交互"
	presentation.controls_hint.visible = hints_enabled
	progress_line.visible = shift_hold > 0.2
	progress_fill.size.x = 180 * clampf(shift_hold / 1.2, 0, 1)
	toast_panel.modulate.a = minf(1, toast_time * 1.5)
	if shift_hold > 0.20:
		context_label.text = "归土长眠  ·  %d%%" % mini(100, roundi(shift_hold / 1.2 * 100))
		context_detail.text = "将养分和道路留给下一代。"
		context_label.show()
		context_detail.show()

func _objective() -> String:
	if not WorldState.seed_planted:
		return "推动圆种核入土，释放青色季核。"
	if not WorldState.has_core:
		return "找回前代的季核  ·  %s %d 米" % ["→" if player.position.x < WorldState.core_position.x else "←", int(absf(player.position.x - WorldState.core_position.x) / 20)]
	if not WorldState.vine_turned:
		return "在夏季引导藤蔓，登上高地。"
	if not WorldState.stream_diverted:
		return "在秋季移开巨石，让溪水改道。"
	if not WorldState.winter_open:
		return "在冬季压下承重台，打开母树之门。"
	return "带着仍有季灵的季核，抵达母树祭坛。"

func _context() -> Array[String]:
	var x = player.position.x
	if absf(x - 3750) < 145:
		return ["短按 Shift · 将剩余季灵注入母树", "祭坛跃迁不会随机死亡；只需仍有季灵。长按 Shift 仍会长眠。"]
	if absf(x - 3290) < 110 and not WorldState.winter_open:
		return ["E · 压下承重石台" if WorldState.season == 3 else "承重石台 · 需要冬季共生能力", "季芽的形体不变，冬季与根系共鸣后可以承受重石。"]
	if absf(x - 2360) < 165 and not WorldState.stream_diverted:
		return ["E · 推动巨石，释放溪流" if WorldState.season == 2 else "堵塞的溪流 · 需要秋季力量", "改道后旧路会积水，新的踏脚石将出现在断谷中。"]
	if absf(x - 1645) < 170 and not WorldState.vine_turned:
		return ["E · 改变藤蔓方向    W / S · 攀爬" if WorldState.season == 1 else "藤蔓高地 · 夏季可以攀爬和引导藤蔓", "同一位置，四季会出现不同的通路；已经引导的枝干会跨代保留。"]
	if absf(x - 1645) < 170 and WorldState.season == 1:
		return ["W / S · 沿藤蔓攀爬，登高后向右", "先沿藤蔓上升，再踩枝干通过高台。空格可以从藤蔓上跳离。"]
	if x > 500 and x < 880 and not WorldState.seed_planted:
		return ["E · 将圆种核推向右侧土床", "圆形棕色种核是环境机关；青色菱形季核才是换季道具。"]
	if not WorldState.has_core:
		return ["寻找青色季核 · 触碰即可拾取", "死亡后道具停留在原坐标，可在春季找回；先前改变的森林仍在。"]
	if x > 930 and x < 1410 and not 0 in WorldState.root_bridges and WorldState.season == 0:
		return ["断谷无法直接跳过 · 试试短按 Shift", "夏季此处会长出树木。跃迁保留位置，春 → 夏归土概率为 20%。"]
	if WorldState.spirit < WorldState.SHIFT_COST:
		return ["季灵不足 · 长按 Shift 1.2 秒长眠", "下一代找回季核后，季灵恢复至 100；若已到祭坛，余下 1 点也能通关。"]
	return ["向母树前进  →", "短按 Shift 换季消耗 25 季灵；用 E 改变环境，前代留下的道路不会重置。"]

func interact() -> void:
	var x = player.position.x
	if absf(x - 602) < 130 and absf(player.position.y - 520) < 95 and not WorldState.seed_planted:
		WorldState.seed_planted = true
		WorldState.seed_generation = WorldState.generation
		WorldState.log_echo("将种核推入土床；低处根门打开，来世会长出新树。")
		forest.build()
		forest.seed_x = 602
		forest.seed_moving = true
		toast("种核落土 · 根门松开", "触碰右侧的青色季核。下一代，新树会形成平台，也会挡住低处旧路。", 7)
	elif absf(x - 1645) < 130 and not WorldState.vine_turned:
		if WorldState.season != 1:
			toast("藤蔓尚未舒展", "在夏季按 E 引导生长，W / S 攀爬藤蔓。")
			return
		WorldState.vine_turned = true
		WorldState.log_echo("重引藤蔓，枝干连接了高地与河岸。")
		forest.build()
		toast("生态回响 · 藤蔓改向", "枝干已朝右延伸。攀爬或踩着新枝前往高地，这条路线会被继承。")
	elif absf(x - 2360) < 135 and not WorldState.stream_diverted:
		if WorldState.season != 2:
			toast("巨石纹丝不动", "在秋季借助根系力量，按 E 推开巨石。")
			return
		WorldState.stream_diverted = true
		WorldState.log_echo("移走巨石，溪流改道。旧路积水，新路露出石阶。")
		forest.build()
		toast("生态回响 · 溪流改道", "浅水会减慢移动，但断谷中出现了可用的踏脚石。")
	elif absf(x - 3290) < 95 and absf(player.position.y - 520) < 90 and not WorldState.winter_open:
		if WorldState.season != 3:
			toast("石台需要更多承重", "冬季可与根系共鸣，在石台上按 E 打开永冬之门。")
			return
		WorldState.winter_open = true
		WorldState.log_echo("承受重石，打开永冬之门。母树的祭坛已经可达。")
		forest.build()
		toast("生态回响 · 永冬之门开启", "向右抵达母树。保留季灵，在祭坛短按 Shift 注入剩余能量。", 7)
	else:
		toast("森林的细语", "靠近种核、藤蔓、巨石或承重石台时，用 E 与环境互动。", 3)
	player.position = forest.clear_position(player.position)
	game_audio.tone("echo")
	effects.burst(player.position, MINT, 24, 130)
	WorldState.save_game(player.position)

func pickup_core() -> void:
	game_audio.tone("pickup")
	effects.burst(player.position, MINT, 30, 120)
	WorldState.has_core = true
	WorldState.core_found = true
	WorldState.spirit = 100
	WorldState.log_echo("拾起季核，季灵重新充满。")
	WorldState.save_game(player.position)
	toast("已拾取季核 · 季灵 100", "束手无策时，试试短按 Shift。每次消耗 25 季灵并有归土风险；Tab 查看详情。", 8)

func perform_shift(roll: float = -1.0) -> String:
	if not WorldState.has_core:
		toast("尚未持有季核", "先解开春之谷的土床机关，或前往前代遗落季核的位置。")
		return "no_core"
	# The altar consumes any positive amount, without applying ordinary cost or death risk.
	if absf(player.position.x - 3750) < 145 and player.position.y > 400 and WorldState.winter_open:
		if WorldState.spirit <= 0:
			toast("母树仍在等待", "季灵已经耗尽。长按 Shift 长眠，下一代拾回满能量的季核。")
			return "empty"
		WorldState.won = true
		WorldState.spirit = 0
		WorldState.log_echo("将最后的季灵注入母树，四季重新开始流动。")
		WorldState.save_game(player.position)
		forest.queue_redraw()
		return "win"
	if WorldState.spirit < WorldState.SHIFT_COST:
		toast("季灵不足，无法跃迁", "长按 Shift 1.2 秒长眠。季核将留在这里，以满季灵等待下一代。")
		return "empty"
	WorldState.spirit -= WorldState.SHIFT_COST
	WorldState.shifts += 1
	var sample = randf() if roll < 0 else roll
	if sample < WorldState.DEATH_RISK[WorldState.season]:
		die("跨季灵力燃尽，季芽归土。")
		return "death"
	game_audio.tone("shift")
	effects.burst(player.position, MINT, 55, 180)
	camera_impact = 3.0 if not reduced_motion else 0.0
	WorldState.season = (WorldState.season + 1) % 4
	forest.build()
	player.position = forest.clear_position(player.position)
	player.velocity.y = minf(player.velocity.y, 0)
	player.climbing = false
	WorldState.save_game(player.position)
	toast("已抵达 " + WorldState.SEASON_NAMES[WorldState.season], "位置没有改变。观察地形的新通路，已发生的生态回响仍然存在。", 5)
	return "shift"

func animate_shift() -> void:
	if transitioning:
		return
	transitioning = true
	player.enabled = false
	var tween = create_tween()
	tween.tween_property(fade, "modulate:a", 0.9, 0.18)
	await tween.finished
	var result = perform_shift()
	var out = create_tween()
	out.tween_property(fade, "modulate:a", 0.0, 0.45)
	await out.finished
	transitioning = false
	if result == "win":
		show_ending()

func die(reason: String) -> void:
	game_audio.tone("echo")
	WorldState.bury(player.position, reason)
	forest.build()
	player.position = WorldState.resume_position
	effects.burst(player.position, MINT, 38, 110)
	player.velocity = Vector2.ZERO
	player.climbing = false
	shift_hold = 0
	shift_latched = true
	camera.position.x = 640
	WorldState.save_game(player.position)
	toast("归土之后 · 第 %d 代苏醒" % WorldState.generation, "季核留在原坐标，季灵回满。前代化作一座根桥；森林记得发生过的一切。", 8)

func toast(title: String, detail: String, seconds: float = 5.0) -> void:
	toast_label.text = title
	toast_detail.text = detail
	toast_time = seconds
	toast_panel.show()

func start_game(fresh: bool = false) -> void:
	journey_started = true
	if fresh:
		WorldState.reset()
		WorldState.save_game(WorldState.resume_position)
	_clear_modal()
	state = "play"
	hud.show()
	player.scale = Vector2.ONE
	player.position = WorldState.resume_position
	player.velocity = Vector2.ZERO
	forest.build()
	player.position = forest.clear_position(player.position)
	camera.position.x = clampf(player.position.x, 640, 3360)
	if WorldState.won:
		show_ending()
	elif fresh:
		toast("最后的灵种 · 第一代", "母树在永冬尽头沉睡。先向右探索矮洞，把圆形种核推入土床。", 7)

func resume() -> void:
	_clear_modal()
	state = "play"
	shift_hold = 0
	shift_latched = true
	ignore_action_frame = Engine.get_process_frames()
	hud.show()

func show_menu() -> void:
	if journey_started:
		WorldState.save_game(player.position)
	journey_started = false
	presentation.show_menu()

func show_new_game_confirmation() -> void:
	presentation.show_confirmation()

func show_help() -> void:
	presentation.show_help()

func show_pause() -> void:
	presentation.show_pause()

func show_inventory() -> void:
	presentation.show_inventory()

func show_ending() -> void:
	presentation.show_ending()

func _begin_modal(opacity: float = 0.83) -> void:
	_clear_modal()
	player.enabled = false
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(modal)
	var shade = ColorRect.new()
	shade.color = Color(0.035, 0.09, 0.10, opacity)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)

func _clear_modal() -> void:
	if is_instance_valid(modal):
		ui.remove_child(modal)
		modal.queue_free()
		modal = null

func _box(color: Color, radius: int = 8) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(mini(radius, 3))
	return style

func _panel(parent: Node, rect: Rect2, color: Color, radius: int = 8) -> Panel:
	var panel = Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	var panel_style = _box(color, radius)
	panel_style.border_color = Color(0.73, 0.72, 0.51, 0.23)
	panel_style.set_border_width_all(1)
	panel_style.shadow_color = Color(0, 0, 0, 0.18)
	panel_style.shadow_size = 14
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _label(parent: Node, text_value: String, at: Vector2, font_size: int, color: Color = PAPER) -> Label:
	var label = Label.new()
	label.text = text_value
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.01, 0.035, 0.04, 0.65))
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(parent: Node, text_value: String, rect: Rect2, callback: Callable, primary: bool = false) -> Button:
	var button = Button.new()
	button.text = text_value
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", INK if primary else PAPER)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_focus_color", INK if primary else PAPER)
	button.add_theme_stylebox_override("normal", _box(MINT if primary else Color("1a3536")))
	button.add_theme_stylebox_override("hover", _box(Color("c8d5ae")))
	button.add_theme_stylebox_override("pressed", _box(Color("6ab29b")))
	var focus_box = _box(Color(0, 0, 0, 0))
	focus_box.border_color = PAPER
	focus_box.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus_box)
	button.pressed.connect(func(): game_audio.tone("click"); callback.call())
	button.mouse_entered.connect(func(): game_audio.tone("hover"))
	parent.add_child(button)
	return button

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()

func _run_tests() -> void:
	var suite = load("res://tests/smoke_test.gd").new()
	add_child(suite)
	await suite.run(self)

func _capture() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var args = OS.get_cmdline_user_args()
	var directory = args[args.find("--capture") + 1]
	DirAccess.make_dir_recursive_absolute(directory)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("title.png"))
	show_help()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("help.png"))
	show_menu()
	show_settings()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("settings.png"))
	start_game(true)
	player.position = Vector2(585, 524)
	camera.position.x = 640
	_update_hud()
	toast_time = 0
	toast_panel.hide()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("spring_start.png"))
	WorldState.seed_planted = true
	WorldState.seed_generation = 1
	WorldState.core_found = true
	WorldState.has_core = true
	toast_time = 0
	toast_panel.hide()
	for i in 4:
		WorldState.season = i
		WorldState.spirit = 100 - i * 25
		player.position = Vector2(1500, 524)
		forest.build()
		camera.position.x = 1550
		_update_hud()
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory.path_join("season_%d.png" % i))
	show_inventory()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("inventory.png"))
	resume()
	show_pause()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("pause.png"))
	resume()
	WorldState.winter_open = true
	WorldState.vine_turned = true
	WorldState.stream_diverted = true
	player.position = Vector2(3740, 492)
	camera.position.x = 3360
	forest.build()
	_update_hud()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("mother_tree.png"))
	WorldState.won = true
	forest.build()
	show_ending()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("ending.png"))
	if "--capture-sizes" in args:
		show_menu()
		DisplayServer.window_set_size(Vector2i(1600, 900))
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory.path_join("title_1600.png"))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory.path_join("title_1920.png"))
	print("CAPTURE_OK " + directory)
	get_tree().quit()

func show_settings() -> void:
	presentation.show_settings()

func quit_game() -> void:
	if quitting:
		return
	quitting = true
	if journey_started:
		WorldState.save_game(player.position)
	state = "quitting"
	game_audio.shutdown()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()

func load_preferences() -> void:
	using_controller = not Input.get_connected_joypads().is_empty()
	if not WorldState.test_mode:
		var config = ConfigFile.new()
		if config.load("user://presentation.cfg") == OK:
			master_volume = clampf(float(config.get_value("audio", "master", 0.8)), 0, 1)
			music_volume = clampf(float(config.get_value("audio", "music", 0.45)), 0, 1)
			fullscreen = bool(config.get_value("display", "fullscreen", false))
			hints_enabled = bool(config.get_value("display", "hints", true))
			reduced_motion = bool(config.get_value("display", "reduced_motion", false))
			resolution_index = clampi(int(config.get_value("display", "resolution", 0)), 0, 2)
	apply_preferences(true, false)

func apply_preferences(update_window: bool = false, save: bool = true) -> void:
	game_audio.master = master_volume
	game_audio.music_level = music_volume
	game_audio.apply_levels()
	effects.reduced_motion = reduced_motion
	forest.reduced_motion = reduced_motion
	for canvas in get_tree().get_nodes_in_group("screen_art"):
		canvas.reduced_motion = reduced_motion
	if update_window and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		if not fullscreen:
			DisplayServer.window_set_size([Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)][resolution_index])
	if save and not WorldState.test_mode:
		var config = ConfigFile.new()
		config.set_value("audio", "master", master_volume)
		config.set_value("audio", "music", music_volume)
		config.set_value("display", "fullscreen", fullscreen)
		config.set_value("display", "hints", hints_enabled)
		config.set_value("display", "reduced_motion", reduced_motion)
		config.set_value("display", "resolution", resolution_index)
		config.save("user://presentation.cfg")

func _update_interaction_prompt() -> void:
	effects.prompt_visible = false
	if not hints_enabled:
		return
	var x = player.position.x
	var target = -1000.0
	if not WorldState.seed_planted:
		target = 602
	elif not WorldState.vine_turned and WorldState.season == 1:
		target = 1645
	elif not WorldState.stream_diverted and WorldState.season == 2:
		target = 2360
	elif not WorldState.winter_open and WorldState.season == 3:
		target = 3290
	if absf(x - target) < 115:
		effects.prompt_visible = true
		effects.prompt_position = player.position + Vector2(0, -88)
		effects.prompt_key = "X" if using_controller else "E"
