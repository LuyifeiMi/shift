extends RefCounted
## All presentation lives here; game state and puzzle rules stay in game.gd.

const ScreenArt = preload("res://scripts/screen_art.gd")
const GOLD = Color("c6b889")
const DIM = Color("8fa69a")
const PANEL = Color("10252a")
var g: Node
var settings_return = "menu"
var controls_hint: Label
var serif: SystemFont
var objective_heading: Label
var fullscreen_check: CheckBox

func _init(game: Node) -> void:
	g = game
	serif = SystemFont.new()
	serif.font_names = PackedStringArray(["Noto Serif CJK SC", "Source Han Serif SC", "SimSun", "serif"])

func art(parent: Node, mode: String) -> Control:
	var canvas = ScreenArt.new()
	canvas.mode = mode
	canvas.reduced_motion = g.reduced_motion
	canvas.size = Vector2(1280, 720)
	parent.add_child(canvas)
	return canvas

func title(parent: Node, text: String, at: Vector2, size: int = 32) -> Label:
	var label = g._label(parent, text, at, size, g.PAPER)
	label.add_theme_font_override("font", serif)
	return label

func line(parent: Node, at: Vector2, length: float, vertical: bool = false) -> void:
	var rect = ColorRect.new()
	rect.position = at
	rect.size = Vector2(1, length) if vertical else Vector2(length, 1)
	rect.color = Color(GOLD, 0.21)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)

func menu_button(parent: Node, text: String, rect: Rect2, callback: Callable, prominent: bool = false) -> Button:
	var button = g._button(parent, text, rect, callback, false)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 20 if prominent else 17)
	button.add_theme_color_override("font_color", g.PAPER if prominent else Color("b9c8b8"))
	button.add_theme_color_override("font_hover_color", Color("f2e7be"))
	button.add_theme_color_override("font_focus_color", Color("f2e7be"))
	var normal = g._box(Color(0, 0, 0, 0), 1)
	normal.content_margin_left = 16
	button.add_theme_stylebox_override("normal", normal)
	var hover = g._box(Color(0.68, 0.76, 0.56, 0.09), 1)
	hover.border_color = GOLD
	hover.border_width_left = 2
	hover.content_margin_left = 16
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	return button

func build_hud() -> void:
	g.hud = Control.new()
	g.hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(g.hud)
	art(g.hud, "hud")
	g.season_label = title(g.hud, "春之谷", Vector2(43, 34), 25)
	g.generation_label = g._label(g.hud, "第一代 · 萌发", Vector2(45, 72), 12, GOLD)
	for i in 4:
		g.season_chips.append(g._label(g.hud, ["春", "夏", "秋", "冬"][i], Vector2(536 + i * 62, 39), 14, DIM))
	var gauge = g.GaugeScript.new()
	gauge.position = Vector2(1160, 24)
	gauge.size = Vector2(74, 74)
	g.hud.add_child(gauge)
	g.spirit_label = g._label(g.hud, "—", Vector2(1073, 35), 23, g.MINT)
	g._label(g.hud, "季 灵", Vector2(1095, 67), 11, DIM)
	g.risk_label = g._label(g.hud, "", Vector2(927, 108), 12, Color("c1cdb7"))
	g.risk_label.size = Vector2(302, 24)
	g.risk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu_button(g.hud, "Ⅱ", Rect2(1237, 31, 35, 38), g.show_pause)
	objective_heading = g._label(g.hud, "林 间 指 引", Vector2(41, 590), 10, GOLD)
	g.objective_label = g._label(g.hud, "", Vector2(41, 612), 14, Color("d7dfcd"))
	g.objective_label.size = Vector2(366, 65)
	g.objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.context_label = g._label(g.hud, "", Vector2(453, 607), 16, g.PAPER)
	g.context_label.size = Vector2(656, 27)
	g.context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.context_detail = g._label(g.hud, "", Vector2(453, 638), 11, Color("b4c5b3"))
	g.context_detail.size = Vector2(656, 35)
	g.context_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.context_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.progress_line = ColorRect.new()
	g.progress_line.position = Vector2(678, 683)
	g.progress_line.size = Vector2(180, 2)
	g.progress_line.color = Color("284b42")
	g.progress_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.hud.add_child(g.progress_line)
	g.progress_fill = ColorRect.new()
	g.progress_fill.color = g.MINT
	g.progress_fill.size = Vector2(0, 2)
	g.progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.progress_line.add_child(g.progress_fill)
	controls_hint = g._label(g.hud, "A / D  移动    空格  跳跃    E  交互", Vector2(41, 686), 11, DIM)
	menu_button(g.hud, "Tab  季核", Rect2(1143, 665, 120, 35), g.show_inventory)
	g.toast_panel = g._panel(g.hud, Rect2(408, 100, 466, 82), Color(0.04, 0.10, 0.115, 0.94), 2)
	g.toast_label = title(g.toast_panel, "", Vector2(21, 10), 19)
	g.toast_detail = g._label(g.toast_panel, "", Vector2(21, 42), 12, Color("b5cbb8"))
	g.toast_detail.size = Vector2(423, 35)
	g.toast_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.toast_panel.hide()

func show_menu() -> void:
	g.state = "menu"
	g.hud.hide()
	g._begin_modal(0.15)
	art(g.modal, "title")
	g._label(g.modal, "A FOREST REMEMBERS", Vector2(89, 84), 11, GOLD)
	title(g.modal, "季  芽", Vector2(79, 160), 85)
	g._label(g.modal, "S E A S O N L I N G", Vector2(91, 269), 15, Color("d6d8bd"))
	title(g.modal, "四季回响", Vector2(91, 317), 27)
	g._label(g.modal, "未走完的路，留给下一颗灵种。", Vector2(91, 371), 14, Color("a9b9a5"))
	var y = 448.0
	var first: Button
	if WorldState.has_save:
		first = menu_button(g.modal, "继续旅程   ·   第 %d 代" % WorldState.generation, Rect2(75, y, 330, 47), func(): g.start_game(), true)
		y += 49
		menu_button(g.modal, "新的灵种", Rect2(75, y, 330, 41), g.show_new_game_confirmation)
	else:
		first = menu_button(g.modal, "开始旅程   →", Rect2(75, y, 330, 47), func(): g.start_game(true), true)
	y += 47
	menu_button(g.modal, "旅途须知", Rect2(75, y, 330, 39), g.show_help)
	menu_button(g.modal, "设置", Rect2(75, y + 41, 330, 39), g.show_settings)
	menu_button(g.modal, "离开森林", Rect2(75, y + 82, 330, 39), g.quit_game)
	g._label(g.modal, "GGOSS   /   生命循环 · 生态因果", Vector2(90, 680), 10, Color("6f9285"))
	g._label(g.modal, "v0.2  ·  四季回响", Vector2(1100, 680), 10, Color("93aa98"))
	if g.using_controller:
		first.grab_focus()
	if not WorldState.load_notice.is_empty():
		g._label(g.modal, WorldState.load_notice, Vector2(455, 673), 12, GOLD)

func show_confirmation() -> void:
	g.state = "confirm"
	g._begin_modal(0.88)
	art(g.modal, "modal")
	var card = g._panel(g.modal, Rect2(345, 214, 590, 286), PANEL, 3)
	title(card, "再种下一颗灵种", Vector2(35, 29), 30)
	g._label(card, "当前的世代与森林变化将被新的旅程替代。", Vector2(35, 97), 16, DIM)
	g._button(card, "新的旅程", Rect2(35, 174, 248, 51), func(): g.start_game(true), true)
	g._button(card, "留在这片森林", Rect2(305, 174, 248, 51), g.show_menu)

func show_pause() -> void:
	if g.transitioning:
		return
	g.state = "pause"
	g.shift_hold = 0
	WorldState.save_game(g.player.position)
	g._begin_modal(0.62)
	art(g.modal, "modal")
	g._label(g.modal, "NATURE AT REST", Vector2(118, 163), 11, GOLD)
	title(g.modal, "林间小憩", Vector2(113, 201), 42)
	g._label(g.modal, "%s   /   第 %d 代   /   已保存" % [WorldState.SEASON_NAMES[WorldState.season], WorldState.generation], Vector2(119, 274), 13, DIM)
	line(g.modal, Vector2(119, 315), 325)
	var first = menu_button(g.modal, "继续旅程", Rect2(102, 341, 340, 49), g.resume, true)
	menu_button(g.modal, "季核与森林回响", Rect2(102, 396, 340, 44), g.show_inventory)
	menu_button(g.modal, "设置", Rect2(102, 447, 340, 44), g.show_settings)
	menu_button(g.modal, "保存并回到标题", Rect2(102, 498, 340, 44), g.show_menu)
	g._label(g.modal, "Esc 返回森林", Vector2(119, 592), 12, GOLD)
	if g.using_controller:
		first.grab_focus()

func show_help() -> void:
	g.state = "help"
	g._begin_modal(0.94)
	art(g.modal, "modal")
	title(g.modal, "旅途须知", Vector2(92, 103), 33)
	g._label(g.modal, "LEAVE A PATH FOR THOSE WHO FOLLOW", Vector2(95, 155), 11, GOLD)
	var keys = ["A / D   ·   ← / →", "空格", "W / S", "E", "Shift · 短按", "Shift · 长按", "Tab / I", "Esc / F11"]
	var meanings = ["行走", "跳跃；短按降低跳跃高度", "夏季攀爬藤蔓", "与身边的森林互动", "消耗 25 季灵，跨入下一季", "按住 1.2 秒，归土长眠", "查看季核与生态回响", "暂停 / 切换全屏"]
	for i in keys.size():
		g._label(g.modal, keys[i], Vector2(97, 217 + i * 43), 15, g.MINT)
		g._label(g.modal, meanings[i], Vector2(286, 217 + i * 43), 15, g.PAPER)
	line(g.modal, Vector2(658, 211), 330, true)
	title(g.modal, "森林记得。", Vector2(718, 219), 27)
	var story = g._label(g.modal, "在矮洞中把圆种核推入土床，\n拾取释放的青色季核。\n\n四季改变的是同一片森林。\n你留下的种子、藤蔓、溪水和根桥，\n会成为下一代的道路。\n\n归土后，从春季找回遗落的季核。\n带着任意剩余季灵抵达母树祭坛，\n短按 Shift，让四季再次流动。", Vector2(720, 278), 16, DIM)
	story.size = Vector2(420, 300)
	g._label(g.modal, "手柄：左摇杆移动 · A 跳跃 · X 交互 · RB 换季 · Y 季核 · Start 暂停", Vector2(97, 606), 12, GOLD)
	g._button(g.modal, "返回", Rect2(973, 593, 190, 43), g.show_menu, true)

func show_inventory() -> void:
	if g.transitioning or g.state == "menu":
		return
	g.state = "inventory"
	g.shift_hold = 0
	g._begin_modal(0.92)
	art(g.modal, "modal")
	title(g.modal, "季核与森林回响", Vector2(92, 99), 30)
	g._label(g.modal, "ONE RELIC. MANY LIFETIMES.", Vector2(95, 149), 11, GOLD)
	line(g.modal, Vector2(478, 202), 360, true)
	var gauge = g.GaugeScript.new()
	gauge.position = Vector2(185, 207)
	gauge.size = Vector2(190, 190)
	gauge.large = true
	g.modal.add_child(gauge)
	title(g.modal, "季 核", Vector2(240, 412), 28)
	var spirit = "%d  /  100" % WorldState.spirit if WorldState.has_core else "未持有"
	g._label(g.modal, spirit, Vector2(229, 464), 23, g.MINT)
	g._label(g.modal, "四季灵力的结晶\n归土后，留在原处等待下一代。", Vector2(154, 518), 14, DIM)
	title(g.modal, "跃迁与季灵", Vector2(535, 205), 24)
	g._label(g.modal, "短按 Shift  −25 季灵    /    长按 1.2 秒  归土\n祭坛接受任意剩余季灵，最后一次跃迁不会随机死亡。", Vector2(538, 251), 14, DIM)
	var risks = ["春 → 夏  20%", "夏 → 秋  30%", "秋 → 冬  50%", "冬 → 春  100%"]
	for i in 4:
		g._label(g.modal, risks[i], Vector2(540 + i * 155, 319), 13, GOLD)
	line(g.modal, Vector2(538, 358), 625)
	title(g.modal, "留给后来者的森林", Vector2(535, 386), 23)
	var names = ["种核入土", "藤蔓改向", "溪流改道", "冬门开启"]
	var values = [WorldState.seed_planted, WorldState.vine_turned, WorldState.stream_diverted, WorldState.winter_open]
	for i in 4:
		g._label(g.modal, ("◆  " if values[i] else "◇  ") + names[i], Vector2(540 + i * 155, 437), 14, g.MINT if values[i] else DIM)
	var history = "根桥 %d 处  ·  第 %d 代" % [WorldState.root_bridges.size(), WorldState.generation]
	if not WorldState.history.is_empty():
		history += "\n" + WorldState.history[0]
	var note = g._label(g.modal, history, Vector2(540, 483), 13, DIM)
	note.size = Vector2(620, 68)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g._button(g.modal, "返回森林   [ Tab / Esc ]", Rect2(918, 591, 247, 44), g.resume, true)

func show_ending() -> void:
	g.state = "ending"
	g.hud.hide()
	g._begin_modal(0.64)
	art(g.modal, "modal")
	g._label(g.modal, "THE FOREST REMEMBERS", Vector2(99, 158), 12, GOLD)
	title(g.modal, "四季，再次流动。", Vector2(91, 211), 45)
	g._label(g.modal, "母树之心收到了最后一缕季灵。\n那些未走完的路，终于被后来者走到尽头。\n\n季芽不会继承记忆。森林会。", Vector2(99, 316), 18, g.PAPER)
	g._label(g.modal, "第 %d 代  ·  %d 次归土  ·  %d 处根桥" % [WorldState.generation, WorldState.deaths, WorldState.root_bridges.size()], Vector2(99, 474), 13, g.MINT)
	g._button(g.modal, "再种下一颗灵种", Rect2(99, 545, 273, 48), g.show_new_game_confirmation, true)
	menu_button(g.modal, "回到标题", Rect2(389, 546, 184, 47), g.show_menu)

func show_settings() -> void:
	settings_return = "menu" if g.state == "menu" else "pause"
	g.state = "settings"
	g.shift_hold = 0
	g._begin_modal(0.95)
	art(g.modal, "modal")
	title(g.modal, "设置", Vector2(94, 103), 34)
	g._label(g.modal, "MAKE YOURSELF AT HOME", Vector2(97, 156), 11, GOLD)
	title(g.modal, "声音", Vector2(99, 215), 23)
	_slider("主音量", g.master_volume, Vector2(99, 273), func(v): g.master_volume = v; g.apply_preferences())
	_slider("音乐", g.music_volume, Vector2(99, 348), func(v): g.music_volume = v; g.apply_preferences())
	line(g.modal, Vector2(643, 214), 335, true)
	title(g.modal, "显示与体验", Vector2(706, 215), 23)
	fullscreen_check = _checkbox("全屏   [ F11 ]", g.fullscreen, Vector2(706, 267), func(v): g.fullscreen = v; g.apply_preferences(true))
	_checkbox("林间指引与交互提示", g.hints_enabled, Vector2(706, 322), func(v): g.hints_enabled = v; g.apply_preferences())
	_checkbox("减少动态效果", g.reduced_motion, Vector2(706, 377), func(v): g.reduced_motion = v; g.apply_preferences())
	g._label(g.modal, "窗口分辨率", Vector2(710, 445), 14, DIM)
	var option = OptionButton.new()
	option.position = Vector2(871, 435)
	option.size = Vector2(260, 43)
	for text in ["1280 × 720", "1600 × 900", "1920 × 1080"]:
		option.add_item(text)
	option.select(g.resolution_index)
	option.item_selected.connect(func(index): g.resolution_index = index; g.apply_preferences(true))
	g.modal.add_child(option)
	g._label(g.modal, "设置会自动保存。\n手柄与键鼠可随时切换。", Vector2(100, 453), 14, DIM)
	g._button(g.modal, "完成", Rect2(941, 591, 220, 44), close_settings, true)

func _slider(text: String, value: float, at: Vector2, callback: Callable) -> void:
	g._label(g.modal, text, at, 15, g.PAPER)
	var number = g._label(g.modal, "%d%%" % roundi(value * 100), at + Vector2(421, 0), 14, GOLD)
	var slider = HSlider.new()
	slider.position = at + Vector2(149, 0)
	slider.size = Vector2(243, 30)
	slider.min_value = 0
	slider.max_value = 1
	slider.step = 0.01
	slider.value = value
	var track = g._box(Color("2e4845"), 1)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var fill = g._box(g.MINT, 1)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.value_changed.connect(func(v): number.text = "%d%%" % roundi(v * 100); callback.call(v))
	g.modal.add_child(slider)

func _checkbox(text: String, value: bool, at: Vector2, callback: Callable) -> CheckBox:
	var check = CheckBox.new()
	check.text = text
	check.position = at
	check.size = Vector2(425, 40)
	check.button_pressed = value
	check.add_theme_color_override("font_color", g.PAPER)
	check.add_theme_icon_override("unchecked", load("res://assets/ui/check_off.svg"))
	check.add_theme_icon_override("checked", load("res://assets/ui/check_on.svg"))
	check.toggled.connect(callback)
	g.modal.add_child(check)
	return check

func close_settings() -> void:
	if settings_return == "menu":
		g.show_menu()
	else:
		g.show_pause()
