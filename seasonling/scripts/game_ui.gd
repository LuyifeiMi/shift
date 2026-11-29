extends RefCounted
## All presentation lives here; game state and puzzle rules stay in game.gd.

const ScreenArt = preload("res://scripts/screen_art.gd")
const GOLD = Color("c6b889")
const DIM = Color("8fa69a")
const PANEL = Color("10252a")
var g: Node
var settings_return = "menu"
var controls_hint: Label
var serif: Font
var objective_heading: Label
var fullscreen_check: CheckBox

func _init(game: Node) -> void:
	g = game
	serif = WorldState.ui_font(true)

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
	g.season_label = title(g.hud, WorldState.t("春之谷"), Vector2(43, 34), 25)
	g.generation_label = g._label(g.hud, WorldState.t("第一代 · 萌发"), Vector2(45, 72), 12, GOLD)
	for i in WorldState.SHORT_NAMES.size():
		var step = 62 if WorldState.lang == "zh" else 80
		g.season_chips.append(g._label(g.hud, WorldState.SHORT_NAMES[i], Vector2(640 - step * 2 - 12 + i * step, 39), 14, DIM))
	var gauge = g.GaugeScript.new()
	gauge.position = Vector2(1160, 24)
	gauge.size = Vector2(74, 74)
	g.hud.add_child(gauge)
	g.spirit_label = g._label(g.hud, "—", Vector2(1073, 35), 23, g.MINT)
	g._label(g.hud, WorldState.t("季 灵"), Vector2(1095, 67), 11, DIM)
	g.risk_label = g._label(g.hud, "", Vector2(927, 108), 12, Color("c1cdb7"))
	g.risk_label.size = Vector2(302, 24)
	g.risk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu_button(g.hud, "Ⅱ", Rect2(1237, 31, 35, 38), g.show_pause)
	objective_heading = g._label(g.hud, WorldState.t("林 间 指 引"), Vector2(41, 590), 10, GOLD)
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
	controls_hint = g._label(g.hud, WorldState.t("A / D  移动    空格  跳跃    S  蹲下    Shift  跃迁"), Vector2(41, 686), 11, DIM)
	menu_button(g.hud, WorldState.t("Tab  季核"), Rect2(1143, 665, 120, 35), g.show_inventory)
	g.toast_panel = g._panel(g.hud, Rect2(408, 100, 466, 82), Color(0.04, 0.10, 0.115, 0.94), 2)
	g.toast_label = title(g.toast_panel, "", Vector2(21, 10), 19)
	g.toast_detail = g._label(g.toast_panel, "", Vector2(21, 42), 12, Color("b5cbb8"))
	g.toast_detail.size = Vector2(423, 35)
	g.toast_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.toast_panel.hide()
	# Season title card shown on entering a map.
	g.season_card = Control.new()
	g.season_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.season_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.hud.add_child(g.season_card)
	g.season_card_title = title(g.season_card, "", Vector2(0, 236), 54)
	g.season_card_title.size = Vector2(1280, 80)
	g.season_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.season_card_sub = g._label(g.season_card, "", Vector2(0, 318), 13, GOLD)
	g.season_card_sub.size = Vector2(1280, 24)
	g.season_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line(g.season_card, Vector2(560, 352), 160)
	g.season_card.hide()
	var top_left = []
	var top_right = []
	var bottom_left = []
	for child in g.hud.get_children():
		if child is Control and child != g.season_card and child != g.toast_panel and child.size.x < 700:
			var at = child.position
			if at.y < 150 and at.x < 400:
				top_left.append(child)
			elif at.y < 150 and at.x > 900:
				top_right.append(child)
			elif at.y > 570 and at.x < 440:
				bottom_left.append(child)
	g.hud_fade_groups = [
		{"rect": Rect2(20, 20, 330, 90), "nodes": top_left},
		{"rect": Rect2(1050, 15, 230, 120), "nodes": top_right},
		{"rect": Rect2(30, 580, 400, 125), "nodes": bottom_left},
	]

func show_menu() -> void:
	g.state = "menu"
	g.hud.hide()
	g._begin_modal(0.15)
	art(g.modal, "title")
	g._label(g.modal, "A FOREST REMEMBERS", Vector2(89, 84), 11, GOLD)
	title(g.modal, WorldState.t("季  芽"), Vector2(79, 160), 85)
	g._label(g.modal, "S E A S O N L I N G" if WorldState.lang == "zh" else "季 芽  ·  四 季 回 响", Vector2(91, 269), 15, Color("d6d8bd"))
	title(g.modal, WorldState.t("四季回响"), Vector2(91, 317), 27)
	g._label(g.modal, WorldState.t("未走完的路，留给下一颗灵种。"), Vector2(91, 371), 14, Color("a9b9a5"))
	var y = 448.0
	var first: Button
	if WorldState.has_save:
		first = menu_button(g.modal, WorldState.t("继续旅程   ·   第 %d 代") % WorldState.generation, Rect2(75, y, 330, 47), func(): g.start_game(), true)
		y += 49
		menu_button(g.modal, WorldState.t("新的灵种"), Rect2(75, y, 330, 41), g.show_new_game_confirmation)
	else:
		first = menu_button(g.modal, WorldState.t("开始旅程   →"), Rect2(75, y, 330, 47), func(): g.start_game(true), true)
	y += 47
	menu_button(g.modal, WorldState.t("旅途须知"), Rect2(75, y, 330, 39), g.show_help)
	menu_button(g.modal, WorldState.t("设置"), Rect2(75, y + 41, 330, 39), g.show_settings)
	if not OS.has_feature("web"):
		menu_button(g.modal, WorldState.t("离开森林"), Rect2(75, y + 82, 330, 39), g.quit_game)
	g._label(g.modal, WorldState.t("GGOSS   /   生命循环 · 生态因果"), Vector2(90, 680), 10, Color("6f9285"))
	g._label(g.modal, WorldState.t("v1.0  ·  四季回响"), Vector2(1100, 680), 10, Color("93aa98"))
	if g.using_controller:
		first.grab_focus()
	if not WorldState.load_notice.is_empty():
		g._label(g.modal, WorldState.load_notice, Vector2(455, 673), 12, GOLD)

func show_confirmation() -> void:
	g.state = "confirm"
	g._begin_modal(0.88)
	art(g.modal, "modal")
	var card = g._panel(g.modal, Rect2(345, 214, 590, 286), PANEL, 3)
	title(card, WorldState.t("再种下一颗灵种"), Vector2(35, 29), 30)
	g._label(card, WorldState.t("当前的世代与森林变化将被新的旅程替代。"), Vector2(35, 97), 16, DIM)
	g._button(card, WorldState.t("新的旅程"), Rect2(35, 174, 248, 51), func(): g.start_game(true), true)
	g._button(card, WorldState.t("留在这片森林"), Rect2(305, 174, 248, 51), g.show_menu)

func show_pause() -> void:
	if g.transitioning:
		return
	g.state = "pause"
	g.shift_hold = 0
	WorldState.save_game(g.player.position)
	g._begin_modal(0.62)
	art(g.modal, "modal")
	g._label(g.modal, "NATURE AT REST", Vector2(118, 163), 11, GOLD)
	title(g.modal, WorldState.t("林间小憩"), Vector2(113, 201), 42)
	g._label(g.modal, WorldState.t("%s   /   第 %d 代   /   已保存") % [WorldState.SEASON_NAMES[WorldState.season], WorldState.generation], Vector2(119, 274), 13, DIM)
	line(g.modal, Vector2(119, 315), 325)
	var first = menu_button(g.modal, WorldState.t("继续旅程"), Rect2(102, 341, 340, 49), g.resume, true)
	menu_button(g.modal, WorldState.t("季核与森林回响"), Rect2(102, 396, 340, 44), g.show_inventory)
	menu_button(g.modal, WorldState.t("设置"), Rect2(102, 447, 340, 44), g.show_settings)
	menu_button(g.modal, WorldState.t("保存并回到标题"), Rect2(102, 498, 340, 44), g.show_menu)
	g._label(g.modal, WorldState.t("Esc 返回森林"), Vector2(119, 592), 12, GOLD)
	if g.using_controller:
		first.grab_focus()

func show_help() -> void:
	g.state = "help"
	g._begin_modal(0.94)
	art(g.modal, "modal")
	title(g.modal, WorldState.t("旅途须知"), Vector2(92, 103), 33)
	g._label(g.modal, "LEAVE A PATH FOR THOSE WHO FOLLOW", Vector2(95, 155), 11, GOLD)
	var keys = ["A / D   ·   ← / →", WorldState.t("空格"), "S   ·   ↓", WorldState.t("Shift · 短按"), WorldState.t("Shift · 长按"), "Tab / I", "Esc / F11"]
	var meanings = [WorldState.t("行走；季障打开后，走到尽头进入下一季"), WorldState.t("跳跃；短按降低跳跃高度"), WorldState.t("蹲下；走进低矮通道时会自动蹲下"), WorldState.t("消耗 %d 季灵跃迁；在季障前成功会撕开它") % WorldState.SHIFT_COST, WorldState.t("按住 2.5 秒归土；在季障前长眠会打开它"), WorldState.t("查看季核、季障与旅途"), WorldState.t("暂停 / 切换全屏")]
	for i in keys.size():
		g._label(g.modal, keys[i], Vector2(97, 217 + i * 43), 15, g.MINT)
		g._label(g.modal, meanings[i], Vector2(286, 217 + i * 43), 15, g.PAPER)
	line(g.modal, Vector2(658, 211), 330, true)
	title(g.modal, WorldState.t("森林记得。"), Vector2(718, 219), 27)
	var story = g._label(g.modal, WorldState.t("每一季的尽头都有一道季障。\n\n在季障前短按 Shift：赌上性命跃迁，\n成功则撕开它，带着季核前进。\n在季障前长按 Shift：长眠于此，\n季障从此为后来者敞开。\n\n冬之冢的冰棘只为长眠者融化。\n打开四道季障，把季核带到归种之地。"), Vector2(720, 268), 16, DIM)
	story.size = Vector2(440, 320)
	g._label(g.modal, WorldState.t("手柄：左摇杆移动 · A 跳跃 · RB 跃迁 · Y 季核 · Start 暂停"), Vector2(97, 606), 12, GOLD)
	g._label(g.modal, "Music: Scott Buckley (scottbuckley.com.au)  ·  Kevin MacLeod (incompetech.com)  ·  CC BY 4.0", Vector2(97, 631), 11, DIM)
	g._button(g.modal, WorldState.t("返回"), Rect2(973, 593, 190, 43), g.show_menu, true)

func show_inventory() -> void:
	if g.transitioning or g.state == "menu":
		return
	g.state = "inventory"
	g.shift_hold = 0
	g._begin_modal(0.92)
	art(g.modal, "modal")
	title(g.modal, WorldState.t("季核与森林回响"), Vector2(92, 99), 30)
	g._label(g.modal, "ONE RELIC. MANY LIFETIMES.", Vector2(95, 149), 11, GOLD)
	line(g.modal, Vector2(478, 202), 360, true)
	var gauge = g.GaugeScript.new()
	gauge.position = Vector2(185, 207)
	gauge.size = Vector2(190, 190)
	gauge.large = true
	g.modal.add_child(gauge)
	title(g.modal, WorldState.t("季 核"), Vector2(240, 412), 28)
	var spirit = "%d  /  100" % WorldState.spirit if WorldState.has_core else WorldState.t("未持有")
	g._label(g.modal, spirit, Vector2(229, 464), 23, g.MINT)
	g._label(g.modal, WorldState.t("四季灵力的结晶\n归土后，留在原处等待下一代。"), Vector2(154, 518), 14, DIM)
	title(g.modal, WorldState.t("跃迁与季灵"), Vector2(535, 205), 24)
	g._label(g.modal, WorldState.t("短按 Shift  −%d 季灵   /    长按 2.5 秒  归土\n在季障前跃迁成功或长眠，季障会永久打开。") % WorldState.SHIFT_COST, Vector2(538, 251), 14, DIM)
	var risks = [WorldState.t("春 → 夏  20%"), WorldState.t("夏 → 秋  30%"), WorldState.t("秋 → 冬  50%"), WorldState.t("冬 → 春  100%")]
	for i in 4:
		g._label(g.modal, risks[i], Vector2(540 + i * 155, 319), 13, GOLD)
	line(g.modal, Vector2(538, 358), 625)
	title(g.modal, WorldState.t("这段旅途"), Vector2(535, 386), 23)
	var core_where = WorldState.t("随身携带") if WorldState.has_core else WorldState.t("留在%s") % WorldState.SEASON_NAMES[WorldState.core_scene]
	var facts = [WorldState.t("第 %d 代") % WorldState.generation, WorldState.t("归土 %d 次") % WorldState.deaths, WorldState.t("跃迁 %d 次") % WorldState.shifts, WorldState.t("季核 · %s") % core_where]
	for i in 4:
		g._label(g.modal, facts[i], Vector2(540 + i * 155, 437), 14, g.MINT)
	for i in 4:
		var opened = WorldState.is_seal_open(i)
		var info = WorldState.seals_open.get(str(i), {})
		var text = "%s · %s" % [WorldState.SHORT_NAMES[i], WorldState.seal_name(i)]
		# English names are longer: put the status on its own line.
		text += "\n" if WorldState.lang != "zh" else ""
		text += (WorldState.t("  已开 · 第%d代") % int(info.get("generation", 0))) if opened and not info.is_empty() else WorldState.t("  封闭")
		g._label(g.modal, text, Vector2(540 + i * 155, 470), 12, g.MINT if opened else Color("8a9a8f"))
	if not WorldState.history.is_empty():
		var note = g._label(g.modal, WorldState.history[0], Vector2(540, 520 if WorldState.lang != "zh" else 510), 13, DIM)
		note.size = Vector2(620, 68)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g._button(g.modal, WorldState.t("返回森林   [ Tab / Esc ]"), Rect2(918, 591, 247, 44), g.resume, true)

func show_rebirth(summary: Dictionary) -> void:
	g.state = "rebirth"
	g.hud.hide()
	g._begin_modal(0.96)
	art(g.modal, "modal")
	var gen = int(summary.generation)
	g._label(g.modal, "RETURNED TO THE SOIL", Vector2(99, 150), 12, GOLD)
	title(g.modal, WorldState.t("第 %d 代 · 归土") % gen, Vector2(93, 182), 44)
	var reason = g._label(g.modal, str(summary.reason), Vector2(99, 262), 17, g.PAPER)
	reason.size = Vector2(620, 50)
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line(g.modal, Vector2(99, 322), 520)
	var lines: Array[String] = []
	var season_index = int(summary.season)
	if summary.opened:
		lines.append(WorldState.t("◆  %s的%s吸收了它的养分，从此为后来者敞开。") % [WorldState.SEASON_NAMES[season_index], WorldState.seal_name(season_index)])
	elif season_index < WorldState.FINAL and not WorldState.is_seal_open(season_index):
		lines.append(WorldState.t("·  %s的%s仍然封闭。") % [WorldState.SEASON_NAMES[season_index], WorldState.seal_name(season_index)])
	if summary.carried:
		lines.append(WorldState.t("·  季核留在了%s，季灵已经回满。") % WorldState.SEASON_NAMES[int(summary.core_scene)])
	else:
		lines.append(WorldState.t("·  季核仍在%s等待。") % WorldState.SEASON_NAMES[WorldState.core_scene])
	lines.append(WorldState.t("·  已打开的季障：%d / 4") % WorldState.seals_opened_count())
	for i in lines.size():
		var label = g._label(g.modal, lines[i], Vector2(99, 350 + i * 36), 16, g.MINT if lines[i].begins_with("◆") else DIM)
		label.size = Vector2(700, 30)
	title(g.modal, WorldState.t("第 %d 代季芽，在春之谷苏醒。") % WorldState.generation, Vector2(99, 520), 24)
	g._label(g.modal, WorldState.t("季芽不会继承记忆。森林会。"), Vector2(101, 566), 14, DIM)
	var hint = g._label(g.modal, WorldState.t("按任意键继续"), Vector2(1040, 640), 13, GOLD)
	hint.modulate.a = 0
	var tween = g.create_tween()
	tween.tween_interval(1.1)
	tween.tween_property(hint, "modulate:a", 1.0, 0.4)

func show_ending() -> void:
	g.state = "ending"
	g.hud.hide()
	g._begin_modal(0.8)
	art(g.modal, "modal")
	g._label(g.modal, "THE FOREST REMEMBERS", Vector2(99, 158), 12, GOLD)
	title(g.modal, WorldState.t("四季，再次流动。"), Vector2(91, 211), 45)
	g._label(g.modal, WorldState.t("季核落入归种之地，四季重新连成一片。\n那些未走完的路，终于被后来者走到尽头。\n\n季芽不会继承记忆。森林会。"), Vector2(99, 316), 18, g.PAPER)
	g._label(g.modal, WorldState.t("第 %d 代  ·  %d 次归土  ·  %d 次跃迁") % [WorldState.generation, WorldState.deaths, WorldState.shifts], Vector2(99, 474), 13, g.MINT)
	# The lineage: every generation and what it left behind.
	title(g.modal, WorldState.t("森林记得"), Vector2(760, 200), 22)
	line(g.modal, Vector2(760, 238), 420)
	var rows = 8 if WorldState.lang == "zh" else 7
	var step = 44 if WorldState.lang == "zh" else 54
	var entries = WorldState.lineage.slice(maxi(0, WorldState.lineage.size() - rows))
	for i in entries.size():
		var e = entries[i]
		var what = WorldState.t("、").join(e.deeds) if not e.deeds.is_empty() else e.end
		var row = g._label(g.modal, WorldState.t("第 %d 代   %s") % [int(e.generation), what], Vector2(760, 254 + i * step), 13, g.MINT if not e.deeds.is_empty() else DIM)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size = Vector2(430, 0)
		row.size = Vector2(430, 40)
	g._button(g.modal, WorldState.t("再种下一颗灵种"), Rect2(99, 545, 273, 48), g.show_new_game_confirmation, true)
	menu_button(g.modal, WorldState.t("回到标题"), Rect2(389, 546, 184, 47), g.show_menu)

func show_settings() -> void:
	settings_return = "menu" if g.state == "menu" else "pause"
	g.state = "settings"
	g.shift_hold = 0
	g._begin_modal(0.95)
	art(g.modal, "modal")
	title(g.modal, WorldState.t("设置"), Vector2(94, 103), 34)
	g._label(g.modal, "MAKE YOURSELF AT HOME", Vector2(97, 156), 11, GOLD)
	title(g.modal, WorldState.t("声音"), Vector2(99, 215), 23)
	_slider(WorldState.t("主音量"), g.master_volume, Vector2(99, 273), func(v): g.master_volume = v; g.apply_preferences())
	_slider(WorldState.t("音乐"), g.music_volume, Vector2(99, 348), func(v): g.music_volume = v; g.apply_preferences())
	line(g.modal, Vector2(643, 214), 335, true)
	title(g.modal, WorldState.t("显示与体验"), Vector2(706, 215), 23)
	fullscreen_check = _checkbox(WorldState.t("全屏   [ F11 ]"), g.fullscreen, Vector2(706, 267), func(v): g.fullscreen = v; g.apply_preferences(true))
	_checkbox(WorldState.t("林间指引与交互提示"), g.hints_enabled, Vector2(706, 322), func(v): g.hints_enabled = v; g.apply_preferences())
	_checkbox(WorldState.t("减少动态效果"), g.reduced_motion, Vector2(706, 377), func(v): g.reduced_motion = v; g.apply_preferences())
	# Language: always labelled in both languages so anyone can find it.
	g._label(g.modal, "Language  ·  语言", Vector2(99, 430), 15, g.PAPER)
	var language = OptionButton.new()
	language.position = Vector2(248, 420)
	language.size = Vector2(243, 43)
	language.add_item("English")
	language.add_item("简体中文")
	language.select(WorldState.LANGUAGES.find(WorldState.lang))
	language.item_selected.connect(func(index): g.set_language(WorldState.LANGUAGES[index]))
	g.modal.add_child(language)
	if OS.has_feature("web"):
		g._label(g.modal, WorldState.t("设置会自动保存。\n手柄与键鼠可随时切换。"), Vector2(100, 520), 14, DIM)
		g._button(g.modal, WorldState.t("完成"), Rect2(941, 591, 220, 44), close_settings, true)
		return
	g._label(g.modal, WorldState.t("窗口分辨率"), Vector2(710, 445), 14, DIM)
	var option = OptionButton.new()
	option.position = Vector2(871, 435)
	option.size = Vector2(260, 43)
	for text in ["1280 × 720", "1600 × 900", "1920 × 1080"]:
		option.add_item(text)
	option.select(g.resolution_index)
	option.item_selected.connect(func(index): g.resolution_index = index; g.apply_preferences(true))
	g.modal.add_child(option)
	g._label(g.modal, WorldState.t("设置会自动保存。\n手柄与键鼠可随时切换。"), Vector2(100, 520), 14, DIM)
	g._button(g.modal, WorldState.t("完成"), Rect2(941, 591, 220, 44), close_settings, true)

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
