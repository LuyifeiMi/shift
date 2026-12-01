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
## Seconds Shift must be held to rest (end this life). Long enough that nobody does it by accident.
const REST_HOLD = 2.5
## The rest bar only appears once a press is clearly not a tap.
const REST_SHOW = 0.4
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
var theme_font: Font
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
var rebirth_ready_time = 0.0
var intro_ready_time = 0.0
var hud_fade_groups: Array = []
var season_card: Control
var season_card_title: Label
var season_card_sub: Label
var season_tween: Tween
## Stuck detection for the firefly guide.
const GUIDE_AFTER = 30.0
var guide_best = 1 << 30
var guide_stuck = 0.0
var guide_start = 0
var guide_lost = 0.0
var guide_told = false
var guide_check = 0.0

func _ready() -> void:
	_setup_input()
	theme_font = WorldState.ui_font()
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
	camera.limit_right = 1280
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
	elif "--explore" in OS.get_cmdline_user_args():
		call_deferred("_explore")
	elif "--playthrough" in OS.get_cmdline_user_args():
		call_deferred("_playthrough")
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
	forest.core_visible = true
	if state != "play":
		return
	play_time += delta
	toast_time = maxf(0, toast_time - delta)
	toast_panel.visible = toast_time > 0
	_update_hud()
	if transitioning:
		return
	_sync_camera(false)
	camera_impact = move_toward(camera_impact, 0, delta * 6)
	camera.offset = Vector2(sin(play_time * 63), cos(play_time * 49)) * camera_impact if not reduced_motion else Vector2.ZERO
	foot_timer -= delta
	if player.walking and foot_timer <= 0:
		foot_timer = 0.26
		game_audio.tone("step")
		effects.burst(player.position + Vector2(-player.facing * 6, 16), Color("bac6a0"), 2, 20)
	if player.position.y > 740:
		die(WorldState.t("掉进了深渊。"))
		return
	if not WorldState.has_core and forest.core_visible and WorldState.core_scene == WorldState.season and player.position.distance_to(WorldState.core_position) < 30:
		pickup_core()
	if forest.at_walk_exit(player.position):
		walk_to_next_scene()
		return
	_check_seal_reveal()
	_update_guide(delta)
	if Engine.get_process_frames() == ignore_action_frame:
		return
	if Input.is_action_just_pressed("pause_game"):
		show_pause()
		return
	if Input.is_action_just_pressed("inventory"):
		show_inventory()
		return
	if Input.is_action_just_pressed("shift_season"):
		shift_hold = 0
		shift_latched = false
	if Input.is_action_pressed("shift_season") and not shift_latched:
		shift_hold += delta
		if shift_hold >= REST_HOLD:
			shift_latched = true
			var at_seal = forest.at_seal(player.position)
			die(WorldState.t("在%s前长眠。") % WorldState.seal_name(WorldState.season) if at_seal else WorldState.t("在这里长眠。"), at_seal)
	if Input.is_action_just_released("shift_season"):
		# A tap shifts. Letting go once the rest bar is showing cancels the rest instead,
		# so backing out of a rest never fires a risky shift by surprise.
		if not shift_latched and shift_hold > 0 and shift_hold <= REST_SHOW:
			animate_shift()
		elif not shift_latched and shift_hold > REST_SHOW:
			toast(WorldState.t("已取消长眠"), WorldState.t("短按 Shift 跃迁；按住 2.5 秒才会长眠。"), 2.5)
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
	if state == "intro":
		if Time.get_ticks_msec() / 1000.0 >= intro_ready_time and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
			start_game(true)
			get_viewport().set_input_as_handled()
		return
	if state == "rebirth":
		if Time.get_ticks_msec() / 1000.0 >= rebirth_ready_time and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
			resume()
			get_viewport().set_input_as_handled()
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
	var s = WorldState.season
	season_label.text = WorldState.SEASON_NAMES[s]
	generation_label.text = WorldState.t("第 %d 代") % WorldState.generation
	spirit_label.text = "%d" % WorldState.spirit if WorldState.has_core else "—"
	for i in season_chips.size():
		season_chips[i].modulate = MINT if i == s else Color("6d8579")
	if s == WorldState.FINAL:
		risk_label.text = WorldState.t("最后一次跃迁  ·  不会死亡")
		risk_label.modulate = Color.WHITE
	else:
		var rate = roundi(WorldState.DEATH_RISK[s] * 100)
		risk_label.text = WorldState.t("%s → %s  ·  死亡几率 %d%%") % [WorldState.SHORT_NAMES[s], WorldState.SHORT_NAMES[0] if s == 3 else WorldState.SHORT_NAMES[s + 1], rate]
		risk_label.modulate = Color("e7b994") if rate >= 50 else Color.WHITE
	objective_label.text = _objective()
	objective_label.visible = hints_enabled
	presentation.objective_heading.visible = hints_enabled
	var context = _context()
	context_label.text = context[0]
	context_detail.text = context[1]
	if using_controller:
		context_label.text = context_label.text.replace("Shift", "RB")
	context_label.visible = hints_enabled
	context_detail.visible = hints_enabled
	presentation.controls_hint.text = WorldState.t("左摇杆  移动   A  跳跃   下  蹲下   RB  跃迁") if using_controller else WorldState.t("A / D  移动    空格  跳跃    S  蹲下    Shift  跃迁")
	presentation.controls_hint.visible = hints_enabled
	progress_line.visible = shift_hold > REST_SHOW
	progress_fill.size.x = 180 * clampf((shift_hold - REST_SHOW) / (REST_HOLD - REST_SHOW), 0, 1)
	toast_panel.modulate.a = minf(1, toast_time * 1.5)
	# Corner HUD pieces step aside when the Seasonling walks behind them.
	var screen = player.position - camera.position + Vector2(640, 360) - camera.offset
	for group in hud_fade_groups:
		var hidden = group.rect.grow(18).has_point(screen)
		for node in group.nodes:
			node.modulate.a = move_toward(node.modulate.a, 0.18 if hidden else 1.0, get_process_delta_time() * 4)
	if shift_hold > REST_SHOW:
		context_label.text = WorldState.t("长眠  ·  %d%%") % mini(100, roundi((shift_hold - REST_SHOW) / (REST_HOLD - REST_SHOW) * 100))
		context_detail.text = WorldState.t("继续按住会结束这一代，季核留在原地。松开取消。")
		context_label.show()
		context_detail.show()

## When the player makes no progress towards the goal for a while, a firefly shows the way.
## Progress is measured on the explorer's route graph (moves left to the seal or exit).
func _update_guide(delta: float) -> void:
	guide_stuck += delta
	guide_check -= delta
	if guide_check > 0:
		return
	guide_check = 0.2
	if WorldState.current_route(WorldState.season).is_empty() or transitioning:
		return
	var p = WorldState.nearest_route_point(WorldState.season, player.position)
	if p.is_empty():
		# Standing somewhere the route does not cover: probably a pit with no way back up.
		if player.is_on_floor():
			guide_lost += 0.2
		if guide_lost > 15 and not guide_told and hints_enabled:
			guide_told = true
			toast(WorldState.t("好像卡住了"), WorldState.t("试试助跑跳或蹲下。出不去的话，按住 Shift 2.5 秒长眠。下一代从春之谷开始，季核会放在能走到的地方。"), 10)
		return
	guide_lost = 0
	var d = int(p[2])
	if d < guide_best:
		guide_best = d
		guide_stuck = 0
		if forest.guide_on and guide_start - d >= 4:
			forest.guide_on = false
	if d == 0:
		forest.guide_on = false
		return
	if not forest.guide_on and guide_stuck >= GUIDE_AFTER and hints_enabled:
		forest.guide_on = true
		guide_start = guide_best
		toast(WorldState.t("萤火虫会带路"), WorldState.t("跟着光点走。按住空格跳得更高，助跑跳得更远。"), 7)
	if forest.guide_on:
		forest.guide_path = WorldState.route_path(WorldState.season, p, 10)

func _reset_guide() -> void:
	guide_best = 1 << 30
	guide_stuck = 0
	guide_lost = 0
	guide_told = false
	forest.guide_on = false
	forest.guide_path = PackedVector2Array()

func _seal_name(index: int) -> String:
	return WorldState.t("%s的%s") % [WorldState.SEASON_NAMES[index], WorldState.seal_name(index)]

func _objective() -> String:
	var s = WorldState.season
	var closed = forest.seal_closed()
	var meters = int(absf(float(forest.seal_data.get("x", 0)) - player.position.x) / 20) if closed else 0
	if not WorldState.has_core:
		if WorldState.core_scene == s:
			var dx = WorldState.core_position.x - player.position.x
			return WorldState.t("找到青色的季核  ·  %s %d 米") % ["→" if dx > 0 else "←", int(absf(dx) / 20)]
		if WorldState.core_scene > s:
			if closed:
				return WorldState.t("季核在%s，但%s还关着。没有季核不能跃迁。在季障前长眠可以打开它。") % [WorldState.SEASON_NAMES[WorldState.core_scene], _seal_name(s)]
			return WorldState.t("季核在%s。向右走。") % WorldState.SEASON_NAMES[WorldState.core_scene]
		return WorldState.t("季核在后面的%s。") % WorldState.SEASON_NAMES[WorldState.core_scene]
	if s == WorldState.FINAL:
		return WorldState.t("走到种子放置地，短按 Shift。")
	if closed and s == 3:
		return WorldState.t("冰棘只能靠长眠打开。走到冰棘前（→ %d 米），长按 Shift。") % meters
	if closed:
		return WorldState.t("走到%s（→ %d 米），在它前面跃迁或长眠。") % [_seal_name(s), meters]
	if s == 3:
		return WorldState.t("冰棘已打开。向右走到归种之地。")
	return WorldState.t("季障已打开。向右走到尽头进入下一季。")

func _context() -> Array[String]:
	var s = WorldState.season
	if forest.at_seed_site(player.position):
		if WorldState.has_core:
			return [WorldState.t("短按 Shift · 种下季核"), WorldState.t("这次跃迁不会死亡。")]
		return [WorldState.t("种子放置地 · 需要季核"), WorldState.t("季核还没带到这里。")]
	if player.low_passage_ahead() and not player.crouching:
		return [WorldState.t("低矮通道 · 自动蹲下"), ""]
	if forest.at_seal(player.position):
		var seal_name = WorldState.seal_name(WorldState.season)
		if s == 3:
			return [WorldState.t("长按 Shift · 在冰棘前长眠"), WorldState.t("冬季跃迁必定死亡。只有长眠能打开冰棘。")]
		if not WorldState.has_core:
			return [WorldState.t("长按 Shift · 长眠"), WorldState.t("没有季核不能跃迁。长眠会打开%s。") % seal_name]
		if WorldState.spirit < WorldState.SHIFT_COST:
			return [WorldState.t("季灵不足 · 长按 Shift 长眠"), WorldState.t("长眠会打开%s。季核留在这里，季灵回满。") % seal_name]
		return [WorldState.t("短按 Shift 跃迁 · 打开%s  ·  死亡几率 %d%%") % [seal_name, roundi(WorldState.DEATH_RISK[s] * 100)], WorldState.t("成功：季障打开，你进入%s。失败：这一代死亡，季障不打开。\n长按 Shift：长眠，%s一定会打开。") % [WorldState.SEASON_NAMES[s + 1], seal_name]]
	if not WorldState.has_core:
		return [WorldState.t("找到青色的季核 · 碰到就能拾取"), WorldState.t("没有季核不能跃迁。")]
	if s == WorldState.FINAL:
		return [WorldState.t("向右走，找发光的土壤  →"), WorldState.t("那里就是种子放置地。")]
	if WorldState.spirit < WorldState.SHIFT_COST:
		return [WorldState.t("季灵不足 · 长按 Shift 2.5 秒长眠"), WorldState.t("季核留在原地，季灵回满。")]
	if forest.seal_closed():
		return [WorldState.t("向右走  →"), WorldState.t("只有在季障前跃迁才能打开季障。")]
	return [WorldState.t("向右走  →"), WorldState.t("走到尽头进入下一季。")]

func pickup_core() -> void:
	game_audio.tone("pickup")
	effects.burst(player.position, MINT, 30, 120)
	WorldState.has_core = true
	WorldState.spirit = 100
	WorldState.log_echo(WorldState.t("在%s拾起季核。") % WorldState.SEASON_NAMES[WorldState.season])
	WorldState.save_game(player.position)
	toast(WorldState.t("已拾取季核 · 季灵 100"), WorldState.t("短按 Shift 跃迁到下一季，每次消耗 %d 季灵，有死亡几率。Tab 查看详情。") % WorldState.SHIFT_COST, 8)

func enter_scene(index: int) -> void:
	WorldState.season = index
	game_audio.play_track(WorldState.SCENE_KEYS[index])
	forest.build()
	player.max_x = forest.width
	player.position = WorldState.spawn(index)
	player.velocity = Vector2.ZERO
	player.climbing = false
	_reset_guide()
	_sync_camera(true)
	WorldState.save_game(player.position)
	show_season_card()

func _sync_camera(snap: bool) -> void:
	camera.limit_right = int(forest.width)
	var target = clampf(player.position.x + player.facing * 75, 640, maxf(640, forest.width - 640))
	camera.position.x = target if snap else lerpf(camera.position.x, target, 1 - exp(-get_process_delta_time() * 5))

func perform_shift(roll: float = -1.0) -> String:
	if not WorldState.has_core:
		toast(WorldState.t("尚未持有季核"), WorldState.t("先找到青色的季核。"))
		return "no_core"
	if WorldState.season == WorldState.FINAL:
		if not forest.at_seed_site(player.position):
			toast(WorldState.t("还没到种子放置地"), WorldState.t("向右寻找发光的土壤，再短按 Shift。"))
			return "far"
		if WorldState.spirit <= 0:
			toast(WorldState.t("季灵耗尽"), WorldState.t("长按 Shift 长眠。下一代拿到的季核季灵是满的。"))
			return "empty"
		WorldState.won = true
		WorldState.spirit = 0
		WorldState.add_deed(WorldState.t("在归种之地种下季核"))
		WorldState.lineage.append({"generation": WorldState.generation, "deeds": WorldState.deeds.duplicate(), "end": WorldState.t("种下了季核。")})
		WorldState.deeds.clear()
		WorldState.log_echo(WorldState.t("在归种之地种下了季核。"))
		WorldState.save_game(player.position)
		forest.queue_redraw()
		return "win"
	if WorldState.spirit < WorldState.SHIFT_COST:
		toast(WorldState.t("季灵不足，无法跃迁"), WorldState.t("长按 Shift 2.5 秒长眠。季核留在这里，季灵回满。"))
		return "empty"
	WorldState.spirit -= WorldState.SHIFT_COST
	WorldState.shifts += 1
	var sample = randf() if roll < 0 else roll
	if sample < WorldState.DEATH_RISK[WorldState.season]:
		die(WorldState.t("跃迁失败，死亡。"))
		return "death"
	game_audio.tone("shift")
	effects.burst(player.position, MINT, 55, 180)
	camera_impact = 3.0 if not reduced_motion else 0.0
	var from = WorldState.season
	var tore = forest.at_seal(player.position)
	if tore:
		WorldState.open_seal(from, "shift")
		WorldState.seals_open[str(from)].seen = true
		WorldState.add_deed(WorldState.t("打开了%s") % _seal_name(from))
		WorldState.log_echo(WorldState.t("跃迁打开了%s。") % _seal_name(from))
	else:
		WorldState.log_echo(WorldState.t("从%s跃迁到%s。") % [WorldState.SEASON_NAMES[from], WorldState.SEASON_NAMES[from + 1]])
	enter_scene(from + 1)
	if tore:
		toast(WorldState.t("打开了%s · 到达%s") % [WorldState.seal_name(from), WorldState.SEASON_NAMES[WorldState.season]], WorldState.t("这道季障以后一直是开的。"), 6)
	elif not WorldState.is_seal_open(from):
		toast(WorldState.t("到达%s") % WorldState.SEASON_NAMES[WorldState.season], WorldState.t("%s没有打开，下一代还要再打开它。") % _seal_name(from), 6)
	else:
		toast(WorldState.t("到达%s") % WorldState.SEASON_NAMES[WorldState.season], WorldState.t("从这一季的入口开始。"), 5)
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

func walk_to_next_scene() -> void:
	if transitioning:
		return
	transitioning = true
	player.enabled = false
	var tween = create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.35)
	await tween.finished
	enter_scene(WorldState.season + 1)
	WorldState.log_echo(WorldState.t("走到了%s。") % WorldState.SEASON_NAMES[WorldState.season])
	toast(WorldState.t("到达%s") % WorldState.SEASON_NAMES[WorldState.season], "", 4)
	var out = create_tween()
	out.tween_property(fade, "modulate:a", 0.0, 0.45)
	await out.finished
	transitioning = false

func die(reason: String, at_seal: bool = false) -> void:
	game_audio.tone("echo")
	var summary = WorldState.bury(player.position, reason, at_seal)
	if at_seal:
		forest.open_seal_now()
	enter_scene(0)
	shift_hold = 0
	shift_latched = true
	if state == "play" and not WorldState.test_mode:
		if season_tween:
			season_tween.kill()
		season_card.hide()
		presentation.show_rebirth(summary)
		game_audio.set_duck(0.4)
		rebirth_ready_time = Time.get_ticks_msec() / 1000.0 + 1.1
	else:
		var where = WorldState.SEASON_NAMES[WorldState.core_scene]
		toast(WorldState.t("第 %d 代出发") % WorldState.generation, WorldState.t("季核在%s，季灵已回满。") % where, 8)

## The first time a later generation sees a seal an ancestor opened, say who opened it.
func _check_seal_reveal() -> void:
	var s = WorldState.season
	var info = WorldState.seals_open.get(str(s))
	if info == null or info.get("seen", true) or forest.seal_data.is_empty():
		return
	if absf(float(forest.seal_data.x) - player.position.x) > 520:
		return
	info.seen = true
	game_audio.tone("pickup")
	var seal_name = WorldState.seal_name(WorldState.season)
	if info.how == "rest":
		toast(WorldState.t("第 %d 代在这里长眠") % int(info.generation), WorldState.t("%s因此打开了。") % seal_name, 7)
	else:
		toast(WorldState.t("第 %d 代在这里跃迁成功") % int(info.generation), WorldState.t("%s一直是开的。") % seal_name, 7)
	var span = forest.seal_data.spans[forest.seal_data.spans.size() - 1]
	effects.burst(Vector2(float(forest.seal_data.x), float(span[1]) - 10), Color(str(forest.seal_data.get("glow", "ffffff"))), 40, 130)

func show_season_card() -> void:
	if not is_instance_valid(season_card) or WorldState.test_mode:
		return
	var s = WorldState.season
	season_card_title.text = WorldState.SEASON_NAMES[s]
	season_card_sub.text = WorldState.t("第 %d 代") % WorldState.generation
	season_card.modulate.a = 0
	season_card.show()
	if season_tween:
		season_tween.kill()
	var tween = create_tween()
	season_tween = tween
	tween.tween_interval(0.35)
	tween.tween_property(season_card, "modulate:a", 1.0, 0.5)
	tween.tween_interval(1.4)
	tween.tween_property(season_card, "modulate:a", 0.0, 0.8)
	tween.tween_callback(season_card.hide)

func toast(title: String, detail: String, seconds: float = 5.0) -> void:
	toast_label.text = title
	toast_detail.text = detail
	toast_time = seconds
	toast_panel.show()

## The backstory page shown before a new journey; any key starts it.
func show_intro() -> void:
	intro_ready_time = Time.get_ticks_msec() / 1000.0 + 0.8
	game_audio.play_track("menu")
	presentation.show_intro()

func start_game(fresh: bool = false) -> void:
	journey_started = true
	if fresh:
		WorldState.reset()
		WorldState.save_game(WorldState.resume_position)
	_clear_modal()
	state = "play"
	hud.show()
	player.scale = Vector2.ONE
	forest.build()
	player.max_x = forest.width
	player.position = WorldState.resume_position
	player.velocity = Vector2.ZERO
	_sync_camera(true)
	if WorldState.won:
		show_ending()
	elif fresh:
		toast(WorldState.t("第 1 代"), WorldState.t("先在春之谷找到青色的季核。每一季的尽头有一道季障。打开四道季障，把季核带到归种之地。"), 8)
	show_season_card()

func resume() -> void:
	var from_rebirth = state == "rebirth"
	game_audio.set_duck(1.0)
	game_audio.play_track(WorldState.SCENE_KEYS[WorldState.season])
	_clear_modal()
	state = "play"
	shift_hold = 0
	shift_latched = true
	ignore_action_frame = Engine.get_process_frames()
	hud.show()
	if from_rebirth:
		show_season_card()

func show_menu() -> void:
	if journey_started:
		WorldState.save_game(player.position)
	journey_started = false
	game_audio.set_duck(1.0)
	game_audio.play_track("menu")
	presentation.show_menu()

func show_new_game_confirmation() -> void:
	presentation.show_confirmation()

func show_help() -> void:
	presentation.show_help()

func show_pause() -> void:
	game_audio.set_duck(0.6)
	presentation.show_pause()

func show_inventory() -> void:
	presentation.show_inventory()

func show_ending() -> void:
	game_audio.set_duck(1.0)
	game_audio.play_track("ending")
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

func _explore() -> void:
	var bot = load("res://tests/explore.gd").new()
	add_child(bot)
	await bot.run(self)

func _playthrough() -> void:
	var bot = load("res://tests/playthrough.gd").new()
	add_child(bot)
	await bot.run(self)

func _capture() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var args = OS.get_cmdline_user_args()
	var directory = args[args.find("--capture") + 1]
	DirAccess.make_dir_recursive_absolute(directory)
	if "--zh" in args:
		set_language("zh")
		show_menu()
		await get_tree().process_frame
	await _shot(directory, "title")
	show_help()
	await _shot(directory, "help")
	show_menu()
	show_settings()
	await _shot(directory, "settings")
	show_intro()
	await _shot(directory, "intro")
	start_game(true)
	toast_time = 0
	toast_panel.hide()
	await get_tree().physics_frame
	await _shot(directory, "spring_start")
	WorldState.has_core = true
	for i in WorldState.SCENE_KEYS.size():
		WorldState.spirit = 100 - mini(i, 3) * 25
		enter_scene(i)
		for x in [0.25, 0.75]:
			var points = WorldState.reachable(i)
			var p = points[int((points.size() - 1) * x)]
			player.position = Vector2(p[0], p[1])
			_sync_camera(true)
			_update_hud()
			toast_time = 0
			toast_panel.hide()
			await get_tree().physics_frame
			await get_tree().physics_frame
			await _shot(directory, "%s_%d" % [WorldState.SCENE_KEYS[i], int(x * 100)])
	for i in 4:
		enter_scene(i)
		var seal_x = float(forest.seal_data.x)
		var spot = Vector2.ZERO
		for p in WorldState.reachable(i):
			var v = Vector2(p[0], p[1])
			if forest.at_seal(v) and (spot == Vector2.ZERO or v.x > spot.x):
				spot = v
		player.position = spot - Vector2(40, 0)
		player.facing = 1
		_sync_camera(true)
		camera.position.x = clampf(seal_x - 200, 640, forest.width - 640)
		WorldState.has_core = true
		WorldState.spirit = 100
		_update_hud()
		toast_time = 0
		toast_panel.hide()
		await get_tree().physics_frame
		await _shot(directory, "seal_%s_closed" % WorldState.SCENE_KEYS[i])
		WorldState.open_seal(i, "rest")
		WorldState.echoes.append({"scene": i, "x": spot.x, "y": spot.y, "generation": 2})
		forest.open_seal_now()
		_update_hud()
		await get_tree().physics_frame
		await _shot(directory, "seal_%s_open" % WorldState.SCENE_KEYS[i])
	enter_scene(0)
	player.position = Vector2(800, 217)
	player.crouching = false
	player._set_crouch(true)
	player.facing = 1
	_sync_camera(true)
	_update_hud()
	for f in 20:
		await get_tree().physics_frame
	await _shot(directory, "crouch_tunnel")
	player._set_crouch(false)
	# The firefly guide, as a stuck player would see it.
	enter_scene(1)
	player.enabled = true
	player.position = Vector2(2300, 300)
	for f in 30:
		await get_tree().physics_frame
	guide_stuck = GUIDE_AFTER + 1
	guide_check = 0
	for f in 75:
		await get_tree().physics_frame
	_sync_camera(true)
	forest.guide_clock = 1.3
	await _shot(directory, "firefly_guide")
	presentation.show_rebirth({"generation": 2, "season": 1, "reason": WorldState.t("在藤幕前长眠。"), "opened": true, "carried": true, "core_scene": 1})
	await _shot(directory, "rebirth")
	resume()
	enter_scene(WorldState.FINAL)
	player.position = WorldState.seed_site()
	_sync_camera(true)
	_update_hud()
	await _shot(directory, "seed_site")
	show_inventory()
	await _shot(directory, "inventory")
	resume()
	show_pause()
	await _shot(directory, "pause")
	resume()
	WorldState.won = true
	WorldState.lineage.assign([
		{"generation": 1, "deeds": [WorldState.t("打开了春之谷的根障")], "end": WorldState.t("夏之森 · 跃迁失败，死亡。")},
		{"generation": 2, "deeds": [WorldState.t("在夏之森长眠，打开了藤幕")], "end": ""},
		{"generation": 3, "deeds": [], "end": WorldState.t("秋之崖 · 掉进了深渊。")},
		{"generation": 4, "deeds": [WorldState.t("打开了秋之崖的枯枝"), WorldState.t("在冬之冢长眠，打开了冰棘")], "end": ""},
		{"generation": 5, "deeds": [WorldState.t("在归种之地种下季核")], "end": ""}])
	WorldState.generation = 5
	show_ending()
	await _shot(directory, "ending")
	print("CAPTURE_OK " + directory)
	get_tree().quit()

func _shot(directory: String, name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(name + ".png"))

## Switch language and rebuild every piece of text on screen, staying in the settings page.
func set_language(code: String) -> void:
	WorldState.set_language(code)
	apply_preferences()
	var back = presentation.settings_return
	hud.queue_free()
	season_chips.clear()
	hud_fade_groups.clear()
	presentation.build_hud()
	hud.hide()
	ui.move_child(fade, -1)
	forest.queue_redraw()
	presentation.show_settings()
	presentation.settings_return = back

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
			WorldState.set_language(str(config.get_value("display", "language", "en")))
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
		if not fullscreen and not OS.has_feature("web"):
			DisplayServer.window_set_size([Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)][resolution_index])
	if save and not WorldState.test_mode:
		var config = ConfigFile.new()
		config.set_value("audio", "master", master_volume)
		config.set_value("audio", "music", music_volume)
		config.set_value("display", "fullscreen", fullscreen)
		config.set_value("display", "hints", hints_enabled)
		config.set_value("display", "reduced_motion", reduced_motion)
		config.set_value("display", "resolution", resolution_index)
		config.set_value("display", "language", WorldState.lang)
		config.save("user://presentation.cfg")
