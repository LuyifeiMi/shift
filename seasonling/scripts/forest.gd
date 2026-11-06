extends Node2D
## One collision layout, with painted scenery, seasonal materials and ecological changes.

const PALETTES = [
	["#dce8cb", "#bdcfae", "#96b798", "#5a8270", "#314e47", "#a7c98b", "#ecdbad"],
	["#c8ded1", "#a1c3b5", "#75a58f", "#416e60", "#274b43", "#83bba1", "#efe1b2"],
	["#edd5b6", "#d2b49b", "#b58e77", "#856a57", "#514c43", "#d9a66e", "#f6d69b"],
	["#cedce2", "#aebfca", "#829da9", "#506e7c", "#344d5b", "#bacfd0", "#eef2d5"]
]
var solids: Array[Dictionary] = []
var phase = 0.0
var font: Font
var core_visible = true
var seed_x = 602.0
var seed_moving = false
var background: Texture2D
var soil_texture: Texture2D
var stone_texture: Texture2D
var flora_texture: Texture2D
var mother_texture: Texture2D
var keyed_material: ShaderMaterial
var reduced_motion = false
var foliage: Array[Rect2] = [Rect2(0, 54, 480, 412), Rect2(494, 197, 526, 270), Rect2(1040, 178, 488, 288), Rect2(8, 540, 470, 349), Rect2(501, 583, 520, 308), Rect2(1068, 564, 440, 330)]

func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	soil_texture = _texture("soil")
	stone_texture = _texture("stone")
	if not soil_texture:
		soil_texture = stone_texture
	flora_texture = _texture("flora")
	mother_texture = _texture("mother_tree")
	keyed_material = ShaderMaterial.new()
	keyed_material.shader = load("res://shaders/chroma_key.gdshader")
	build()

func color_at(index: int) -> Color:
	return Color(PALETTES[WorldState.season][index])

func build() -> void:
	var asset_name: String = ["spring", "summer", "autumn", "winter"][WorldState.season]
	var art_path = "res://assets/art/v2/%s.png" % asset_name
	if not ResourceLoader.exists(art_path):
		art_path = "res://assets/art/%s.png" % asset_name
	if not ResourceLoader.exists(art_path) and WorldState.season == 2:
		art_path = "res://assets/art/v2/summer.png"
	background = load(art_path) if ResourceLoader.exists(art_path) else null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	solids.clear()
	seed_x = 800 if WorldState.seed_planted else 602
	for floor_rect in [Rect2(-100, 550, 1150, 330), Rect2(1360, 550, 580, 330), Rect2(2140, 550, 510, 330), Rect2(2870, 550, 1230, 330)]:
		_add_solid(floor_rect, "soil")
	_add_solid(Rect2(450, 425, 270, 52), "cave")
	_add_solid(Rect2(330, 500, 62, 50), "rock")
	# The low tunnel has a full-height route above and a narrow route below.
	if not WorldState.seed_planted:
		_add_solid(Rect2(905, 350, 32, 200), "root_gate")
	if WorldState.seed_planted and WorldState.generation > WorldState.seed_generation:
		_add_solid(Rect2(950, 463, 70, 87), "grown")
		_add_solid(Rect2(1010, 407, 110, 24), "branch")
		_add_solid(Rect2(1150, 440, 110, 24), "branch")
		_add_solid(Rect2(1280, 485, 80, 24), "branch")
	elif WorldState.season == 1:
		_add_solid(Rect2(1100, 486, 78, 160), "grown")
		_add_solid(Rect2(1220, 450, 82, 196), "grown")
	elif WorldState.season == 2:
		_add_solid(Rect2(1130, 502, 90, 28), "branch")
		_add_solid(Rect2(1255, 485, 65, 28), "branch")
	elif WorldState.season == 3:
		_add_solid(Rect2(1130, 520, 75, 24), "ice")
		_add_solid(Rect2(1255, 495, 65, 24), "ice")
	_add_solid(Rect2(1810, 365, 130, 185), "cliff")
	# Recovery route: a dropped core must remain reachable from the next spring even
	# when the previous life climbed the summer vine without redirecting it.
	if WorldState.generation > 1:
		_add_solid(Rect2(1500, 515, 80, 35), "root_bridge")
		_add_solid(Rect2(1570, 465, 140, 85), "root_bridge")
		_add_solid(Rect2(1700, 408, 110, 142), "root_bridge")
	if WorldState.vine_turned:
		_add_solid(Rect2(1600, 465, 92, 22), "branch")
		_add_solid(Rect2(1720, 408, 90, 22), "branch")
		_add_solid(Rect2(1965, 405, 85, 22), "branch")
		_add_solid(Rect2(2080, 470, 70, 22), "branch")
	_add_solid(Rect2(2470 if WorldState.stream_diverted else 2320, 470, 82, 80), "boulder")
	if WorldState.stream_diverted:
		for rect in [Rect2(2200, 516, 60, 34), Rect2(2300, 495, 65, 55), Rect2(2400, 510, 60, 40), Rect2(2700, 492, 65, 26), Rect2(2800, 505, 65, 26)]:
			_add_solid(rect, "rock")
	elif WorldState.season == 3:
		_add_solid(Rect2(2690, 520, 72, 24), "ice")
		_add_solid(Rect2(2805, 490, 65, 24), "ice")
	_add_solid(Rect2(2980, 493, 95, 57), "rock")
	_add_solid(Rect2(3110, 440, 80, 110), "rock")
	if not WorldState.winter_open:
		_add_solid(Rect2(3430, 280, 46, 270), "winter_gate")
	for index in WorldState.root_bridges:
		var gap = WorldState.GAPS[index]
		_add_solid(Rect2(gap.x - 12, 535, gap.y - gap.x + 24, 27), "root_bridge")
	_add_solid(Rect2(3610, 518, 235, 32), "altar")
	var backdrop = load("res://scripts/forest_background.gd").new()
	backdrop.painting = background
	backdrop.title_tree = _texture("title")
	add_child(backdrop)
	_decorate()
	queue_redraw()

func _add_solid(rect: Rect2, kind: String) -> void:
	solids.append({"rect": rect, "kind": kind})
	var body = StaticBody2D.new()
	var shape = RectangleShape2D.new()
	shape.size = rect.size
	var collider = CollisionShape2D.new()
	collider.shape = shape
	# Branches can be climbed through from below and stood on from above.
	collider.one_way_collision = kind == "branch"
	collider.one_way_collision_margin = 4.0
	body.position = rect.get_center()
	body.add_child(collider)
	add_child(body)

func clear_position(pos: Vector2) -> Vector2:
	# Switching seasons preserves x. Only lift enough to escape newly solid terrain.
	var result = pos
	for iteration in 12:
		var overlaps = false
		var player_box = Rect2(result - Vector2(14, 26), Vector2(28, 52))
		for data in solids:
			var rect: Rect2 = data.rect
			if player_box.intersects(rect):
				result.y = minf(result.y, rect.position.y - 27)
				overlaps = true
		if not overlaps:
			break
	return result

func can_climb(pos: Vector2) -> bool:
	return WorldState.season == 1 and Rect2(1575, 260, 150, 310).has_point(pos)

func _process(delta: float) -> void:
	if not reduced_motion:
		phase += delta
	if seed_moving:
		seed_x = move_toward(seed_x, 800, delta * 280)
		if seed_x >= 800:
			seed_moving = false
	queue_redraw()

func _draw() -> void:
	# Soft light haze separates distant painted scenery from playable terrain.
	for i in 12:
		var y = 390 + i * 14
		draw_rect(Rect2(-100, y, 4300, 14), Color(color_at(5), sin(i / 12.0 * PI) * 0.015))
	for data in solids:
		_paint_terrain(data.rect, data.kind)
	_draw_seed()
	_draw_vine()
	_draw_water()
	_draw_winter()
	_draw_tree()
	for echo in WorldState.echoes:
		var x = float(echo.x)
		var tint = Color("adc6a0")
		draw_polyline(PackedVector2Array([Vector2(x - 25, 554), Vector2(x - 12, 545), Vector2(x, 548), Vector2(x + 18, 541), Vector2(x + 31, 551)]), Color("709b78"), 5, true)
		draw_line(Vector2(x, 547), Vector2(x - 2, 526), tint, 2, true)
		_leaf(Vector2(x - 2, 530), Vector2(x + 11, 520), tint)
	if not WorldState.has_core and core_visible:
		_draw_core(WorldState.core_position)
	# Drifting leaves / snow are season-specific, not a static image overlay.
	for i in 70:
		var snow = WorldState.season == 3
		var x = fposmod(i * 79.31 + phase * (9 if snow else 5) + sin(phase * 0.4 + i) * 10, 4100)
		var y = fposmod(i * 123.43 + phase * (15 if snow else -3), 670)
		var alpha = 0.22 + sin(phase + i) * 0.16
		if WorldState.season == 2:
			draw_line(Vector2(x, y), Vector2(x + 4, y + 2), Color(0.8, 0.55, 0.27, alpha), 2, true)
		else:
			draw_circle(Vector2(x, y), 1.2 + i % 3 * 0.5, Color(0.85, 0.95, 0.82, alpha))

func _draw_seed() -> void:
	draw_arc(Vector2(810, 547), 40, PI, TAU, 24, Color("788c68"), 4, true)
	for i in 7:
		draw_line(Vector2(778 + i * 10, 548), Vector2(775 + i * 10, 542), Color("b3a67b"), 1, true)
	if not WorldState.seed_planted or seed_moving:
		draw_circle(Vector2(seed_x + 2, 543), 19, Color(0.02, 0.06, 0.04, 0.25))
		draw_circle(Vector2(seed_x, 530), 19, Color("8e7954"))
		draw_arc(Vector2(seed_x, 530), 14, PI + 0.2, TAU + 0.2, 24, Color("c0af7c"), 3, true)
		draw_polyline(PackedVector2Array([Vector2(seed_x - 8, 540), Vector2(seed_x - 1, 531), Vector2(seed_x - 4, 520)]), Color("5b6145"), 2, true)
		_leaf(Vector2(seed_x - 1, 516), Vector2(seed_x + 12, 508), Color("8ba57b"))
	else:
		draw_line(Vector2(800, 545), Vector2(800, 519), Color("87ae7e"), 3, true)
		_leaf(Vector2(800, 528), Vector2(782, 512), Color("a7bb88"))
		_leaf(Vector2(800, 520), Vector2(819, 505), Color("8daa79"))
		if WorldState.generation > WorldState.seed_generation:
			var trunk = PackedVector2Array([Vector2(943, 550), Vector2(973, 491), Vector2(982, 359), Vector2(994, 318), Vector2(1006, 361), Vector2(1005, 495), Vector2(1030, 550)])
			draw_colored_polygon(trunk, Color("4f5f42"))
			for i in 16:
				var p = Vector2(984 + sin(i * 11.0) * 67, 336 + cos(i * 7.0) * 36)
				_leaf(p, p + Vector2(cos(i) * 37, -30), color_at(5).darkened(0.05 + i % 3 * 0.06))

func _draw_vine() -> void:
	var vine_color = Color("66865d") if WorldState.season == 1 else Color("687c5b")
	var points = PackedVector2Array()
	for i in 44:
		points.append(Vector2(1645 + sin(i * 0.40 + 0.4) * 7, 550 - i * 6.8))
	draw_polyline(points, Color("3b5541"), 9, true)
	draw_polyline(points, vine_color, 5, true)
	for i in 12:
		var p = Vector2(1645 + sin(i * 2) * 6, 530 - i * 23)
		var tip = p + Vector2(22 if i % 2 else -23, -10)
		_leaf(p, tip, vine_color.lightened(0.12))
	var crown = PackedVector2Array([Vector2(1645, 260), Vector2(1707, 300), Vector2(1770, 340), Vector2(1830, 366)]) if WorldState.vine_turned else PackedVector2Array([Vector2(1645, 260), Vector2(1570, 252), Vector2(1500, 235)])
	draw_polyline(crown, Color("455c41"), 9, true)
	draw_polyline(crown, vine_color.lightened(0.15), 2, true)
	if WorldState.vine_turned:
		for i in 7:
			_leaf(Vector2(1655 + i * 24, 270 + i * 14), Vector2(1670 + i * 24, 245 + i * 14), vine_color)

func _draw_water() -> void:
	var water = Color("6eaaa2")
	if WorldState.stream_diverted:
		draw_rect(Rect2(2150, 527, 300, 23), Color(water, 0.55))
		for i in 18:
			var x = 2150 + fposmod(i * 19.0 + phase * 28, 295)
			var y = 531 + sin(i * 2 + phase) * 4
			draw_line(Vector2(x, y), Vector2(x + 7 + i % 5, y), Color(0.75, 0.87, 0.75, 0.42), 1.0, true)
		var flow = PackedVector2Array([Vector2(2390, 548), Vector2(2470, 570), Vector2(2600, 601), Vector2(2730, 642)])
		draw_polyline(flow, Color(water, 0.30), 24, true)
		draw_polyline(flow, Color(water.lightened(0.2), 0.44), 10, true)
	else:
		draw_line(Vector2(2356, 429), Vector2(2356, 470), Color(water, 0.35), 18, true)
		for i in 8:
			var y = 431 + fposmod(phase * 38 + i * 5, 39)
			draw_line(Vector2(2352 + i % 3 * 3, y), Vector2(2352 + i % 3 * 3, y + 5), Color(water.lightened(0.2), 0.60), 1, true)

func _draw_winter() -> void:
	var weight_y = 465.0 if WorldState.winter_open else 348.0
	for x in [3275, 3306]:
		draw_line(Vector2(x, 250), Vector2(x, weight_y), Color("526e68"), 3, true)
	var weight = Rect2(3256, weight_y, 68, 35)
	_surface(weight, stone_texture, Color("99aaa0"), false)
	draw_rect(Rect2(3238, 541, 100, 9), Color("5f807b"))
	draw_line(Vector2(3238, 541), Vector2(3338, 541), Color("80bfad") if WorldState.winter_open else Color("b3a883"), 2, true)
	for i in 4:
		var p = Vector2(3258 + i * 20, 546)
		draw_circle(p, 1.8, Color("a7cfb3"))
	if WorldState.winter_open:
		draw_polyline(PackedVector2Array([Vector2(3327, 549), Vector2(3430, 548), Vector2(3540, 551), Vector2(3710, 547)]), Color("638f73"), 3, true)

func _draw_tree() -> void:
	if _texture("title") and not mother_texture:
		return
	if mother_texture:
		var tint = Color("94d9bd") if WorldState.won else Color("668f89")
		draw_circle(Vector2(3780, 327), 48 + sin(phase * 1.5) * 3, Color(tint, 0.045))
		return
	var alive = WorldState.won
	var trunk = Color("44685a") if alive else color_at(4)
	var base = Vector2(3780, 525)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-110, 0), base + Vector2(-45, -100), base + Vector2(-35, -345), base + Vector2(14, -445), base + Vector2(54, -345), base + Vector2(62, -90), base + Vector2(140, 0)]), trunk)
	for i in 7:
		var side = 1 if i % 2 else -1
		var start = base + Vector2(5, -150 - i * 34)
		var end = start + Vector2(side * (100 + i * 7), -70)
		draw_line(start, end, trunk, 18 - i * 1.3, true)
		draw_line(end, end + Vector2(side * 35, -44), trunk, 7, true)
		if alive:
			draw_circle(end, 58, Color("9fba83"))
	var glow = Color("8cd6b6") if alive else Color("9cb7b1")
	draw_circle(Vector2(3780, 390), 35 + sin(phase * 2) * 3, Color(glow, 0.15))
	draw_arc(Vector2(3780, 390), 24, 0, TAU, 40, glow, 2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(3780, 373), Vector2(3790, 390), Vector2(3780, 407), Vector2(3770, 390)]), glow)
	_sign(Vector2(3600, 240), "母树之心", "THE HEART OF ALL SEASONS")

func _draw_core(at: Vector2) -> void:
	var float_y = sin(phase * 3) * 5
	var p = at + Vector2(0, float_y)
	draw_circle(p, 30, Color(0.42, 0.85, 0.75, 0.10))
	draw_circle(p, 21, Color(0.42, 0.85, 0.75, 0.15))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -15), p + Vector2(11, 0), p + Vector2(0, 15), p + Vector2(-11, 0)]), Color("a2e2cd"))
	draw_line(p + Vector2(-5, -4), p + Vector2(0, -10), Color("f0f2d7"), 2, true)

func _sign(at: Vector2, title: String, subtitle: String) -> void:
	draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(color_at(4), 0.85))
	draw_string(font, at + Vector2(0, 22), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(color_at(4), 0.60))

func _texture(id: String) -> Texture2D:
	var path = "res://assets/art/v2/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null

func _decorate() -> void:
	if flora_texture:
		for i in 29:
			var x = 85.0 + i * 139 + sin(i * 13.6) * 25
			var safe = true
			for station in [602.0, 835.0, 1645.0, 2360.0, 3290.0, 3750.0]:
				if absf(x - station) < 100:
					safe = false
			for gap in WorldState.GAPS:
				if x > gap.x - 38 and x < gap.y + 38:
					safe = false
			if safe:
				var variant = [0, 1, 3, 5, 1, 0, 2][i % 7]
				var width = 74.0 + i % 4 * 18
				_prop(variant, Vector2(x, 553), width, false)
		# Foreground plants remain below the walking surface, framing the lower edge.
		for i in 11:
			_prop(0 if i % 2 else 3, Vector2(i * 397 - 30, 745), 275.0, true)
	if mother_texture:
		var tree = Sprite2D.new()
		tree.texture = mother_texture
		tree.material = keyed_material
		tree.position = Vector2(3780, 233)
		tree.scale = Vector2(0.43, 0.43)
		tree.z_index = 1
		tree.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
		tree.modulate = Color("d5e4bb") if WorldState.won else Color("b5c7cb")
		add_child(tree)

func _prop(index: int, at: Vector2, width: float, foreground: bool) -> void:
	var region = foliage[index]
	var texture = AtlasTexture.new()
	texture.atlas = flora_texture
	texture.region = region
	var sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.material = keyed_material
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	var scale_amount = width / region.size.x
	sprite.scale = Vector2(scale_amount, scale_amount)
	sprite.position = at - Vector2(0, region.size.y * scale_amount / 2)
	sprite.z_index = 12 if foreground else 2
	var tints = [Color("b3c19b"), Color("a1b68b"), Color("c2aa7f"), Color("8dadaf")]
	sprite.modulate = tints[WorldState.season].darkened(0.48 if foreground else 0.0)
	add_child(sprite)

func _surface(rect: Rect2, texture: Texture2D, tint: Color, moss: bool) -> void:
	var points = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y)])
	if rect.size.y < 45:
		points.append(rect.end - Vector2(5, 2))
		points.append(Vector2(rect.position.x + 7, rect.end.y + 2))
	else:
		points.append(Vector2(rect.end.x - 3, rect.position.y + rect.size.y * 0.35))
		points.append(rect.end - Vector2(1, 0))
		points.append(Vector2(rect.position.x + 4, rect.end.y))
		points.append(Vector2(rect.position.x + 2, rect.position.y + rect.size.y * 0.6))
	if texture:
		var uv = PackedVector2Array()
		for point in points:
			uv.append((point - rect.position) / Vector2(410, 225))
		draw_polygon(points, PackedColorArray([tint]), uv, texture)
	else:
		draw_colored_polygon(points, tint.darkened(0.4))
	if moss:
		var edge = PackedVector2Array()
		for i in range(int(rect.size.x / 9) + 1):
			edge.append(rect.position + Vector2(minf(i * 9, rect.size.x), sin(i * 2.13 + rect.position.x) * 1.3 + 2))
		if edge.size() >= 2:
			draw_polyline(edge, color_at(5).darkened(0.28), 5, true)
		for x in range(int(rect.position.x) + 7, int(rect.end.x) - 5, 18):
			var height = 3 + absf(sin(x * 1.73)) * 9
			draw_line(Vector2(x, rect.position.y + 2), Vector2(x + sin(x) * 3, rect.position.y - height), color_at(5).darkened(0.10), 1.1, true)

func _paint_terrain(rect: Rect2, kind: String) -> void:
	var soil_tints = [Color("8a9a76"), Color("718b6a"), Color("b19a75"), Color("8fa6b0")]
	var tint: Color = soil_tints[WorldState.season]
	if kind in ["soil", "cave"]:
		_surface(rect, soil_texture, tint, true)
	elif kind in ["rock", "boulder", "cliff", "altar"]:
		_surface(rect, stone_texture, tint.lightened(0.10), kind != "boulder")
		if kind == "altar":
			for x in range(int(rect.position.x) + 12, int(rect.end.x) - 10, 31):
				draw_arc(Vector2(x, rect.position.y + 16), 5, 0, PI, 9, Color("92b9a2"), 1, true)
	elif kind == "ice":
		_surface(rect, stone_texture, Color("bacfcb"), false)
		draw_line(rect.position + Vector2(2, 1), Vector2(rect.end.x - 2, rect.position.y + 1), Color("d2e0d6"), 3, true)
	elif kind in ["branch", "root_bridge"] and rect.size.y < 45:
		var center_y = rect.position.y + rect.size.y / 2
		var points = PackedVector2Array()
		for i in 13:
			points.append(Vector2(lerpf(rect.position.x - 2, rect.end.x + 2, i / 12.0), center_y + sin(i * 0.65) * 1.5))
		draw_polyline(points, Color("3f5140"), rect.size.y + 1, true)
		draw_polyline(points, Color("768667"), rect.size.y * 0.7, true)
		draw_polyline(points, Color("b0ab7b"), 1.2, true)
		for i in 5:
			var at = Vector2(lerpf(rect.position.x + 9, rect.end.x - 8, i / 4.0), rect.position.y + 5)
			_leaf(at, at + Vector2(12, -9), color_at(5).darkened(0.05))
	elif kind in ["grown", "root_bridge"]:
		_surface(rect, soil_texture, tint, true)
		for i in 3:
			var x = rect.position.x + rect.size.x * (0.2 + i * 0.27)
			draw_line(Vector2(x, rect.end.y), Vector2(x + 8, rect.position.y + 8), Color("677657"), 3, true)
	elif kind.ends_with("gate"):
		for i in 4:
			var points = PackedVector2Array()
			for j in 22:
				points.append(rect.position + Vector2(6 + i * 9 + sin(j * 0.6 + i) * 5, j / 21.0 * rect.size.y))
			draw_polyline(points, Color("7b999d") if kind == "winter_gate" else Color("506443"), 8, true)
			draw_polyline(points, Color("adc4c0") if kind == "winter_gate" else Color("8b976a"), 1, true)

func _leaf(base: Vector2, tip: Vector2, color: Color) -> void:
	var delta = tip - base
	var normal = delta.orthogonal().normalized() * delta.length() * 0.22
	var middle = base.lerp(tip, 0.52)
	draw_colored_polygon(PackedVector2Array([base, middle + normal, tip, middle - normal]), color)
	draw_line(base, tip, color.lightened(0.13), 0.7, true)
