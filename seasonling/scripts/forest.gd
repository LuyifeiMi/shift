extends Node2D
## One map per season, painted by the artist. Collision is traced from the terrain layer
## by tools/build_levels.py and stored as outline segments in level.json.

## Per map: background painting and the colours the terrain shader paints rock with.
const LOOKS = [
	{"art": "res://assets/art/spring.png", "haze": "1f4040", "rock": "8a9a76", "deep": "4a5a4c", "rim": "1d2924", "cap": "a7c98b", "cap_shade": "5f8a5c", "cap_depth": 8, "flora": "b3c19b"},
	{"art": "res://assets/art/v2/summer.png", "haze": "173b3c", "rock": "718b6a", "deep": "3b5446", "rim": "16241e", "cap": "8cc07f", "cap_shade": "4d7f57", "cap_depth": 8, "flora": "a1b68b"},
	{"art": "res://assets/art/v2/summer.png", "haze": "3b2a1c", "rock": "b19a75", "deep": "65493a", "rim": "2a1d14", "cap": "dba76a", "cap_shade": "a8693a", "cap_depth": 7, "flora": "c2aa7f"},
	{"art": "res://assets/art/v2/winter.png", "haze": "26394a", "rock": "8fa6b0", "deep": "485a68", "rim": "1b252e", "cap": "eef3f4", "cap_shade": "b9cbd3", "cap_depth": 10, "flora": "8dadaf"},
	{"art": "res://assets/art/v2/title.png", "haze": "173b3c", "rock": "8a9a76", "deep": "40523f", "rim": "1a2620", "cap": "b5cf8f", "cap_shade": "6a9160", "cap_depth": 8, "flora": "b3c19b"},
]
## Plant cut-outs in assets/art/v2/flora.png (magenta background, keyed out by a shader).
const FLORA = [Rect2(0, 54, 480, 412), Rect2(494, 197, 526, 270), Rect2(1040, 178, 488, 288), Rect2(8, 540, 470, 349), Rect2(501, 583, 520, 308), Rect2(1068, 564, 440, 330)]
var look: Dictionary = {}
var width = 1280.0
var phase = 0.0
var core_visible = true
var reduced_motion = false
var exit_x = 0.0
var walk_through = false
var font: Font
var seal_body: StaticBody2D
var seal_data: Dictionary = {}
const SEAL_REACH = 190.0
## Firefly guide shown to a player who has been stuck for a while (set by game.gd).
var guide_path = PackedVector2Array()
var guide_alpha = 0.0
var guide_on = false
## Runs even with reduced motion: the guide is information, not decoration.
var guide_clock = 0.0

func _ready() -> void:
	font = WorldState.ui_font()
	build()

func build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var data = WorldState.level(WorldState.season)
	width = float(data.get("width", 1280))
	exit_x = float(data.get("exit", [width - 80, 0])[0])
	walk_through = bool(data.get("walk_through", false))
	var folder = "res://assets/levels/%s/" % WorldState.SCENE_KEYS[WorldState.season]
	look = LOOKS[WorldState.season]
	var backdrop = load("res://scripts/forest_background.gd").new()
	backdrop.painting = load(look.art)
	backdrop.autumn = WorldState.season == 2
	backdrop.winter = WorldState.season == 3
	backdrop.alive = WorldState.won
	backdrop.haze = Color(look.haze)
	add_child(backdrop)
	# Rock is painted by a shader from the traced terrain; the artist's painting is only
	# the reference the terrain was traced from.
	var rock = ShaderMaterial.new()
	rock.shader = load("res://shaders/terrain.gdshader")
	rock.set_shader_parameter("stone", load("res://assets/art/v2/stone.png"))
	for key in ["rock", "deep", "rim", "cap", "cap_shade"]:
		rock.set_shader_parameter(key, Color(look[key]))
	rock.set_shader_parameter("cap_depth", float(look.cap_depth))
	for tile in data.get("terrain", []):
		var sprite = Sprite2D.new()
		sprite.texture = load(folder + tile.file)
		sprite.centered = false
		sprite.position = Vector2(float(tile.x), 0)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.material = rock
		sprite.z_index = -5
		add_child(sprite)
	_plant(data.get("props", []))
	# Every outline (outer edges and cave holes alike) becomes a closed chain of segments,
	# so caves inside solid rock need no polygon decomposition.
	var body = StaticBody2D.new()
	for contour in data.get("contours", []):
		var points = PackedVector2Array()
		for i in range(0, contour.size(), 2):
			points.append(Vector2(contour[i], contour[i + 1]))
		var segments = PackedVector2Array()
		for i in points.size():
			segments.append(points[i])
			segments.append(points[(i + 1) % points.size()])
		var shape = ConcavePolygonShape2D.new()
		shape.segments = segments
		var collider = CollisionShape2D.new()
		collider.shape = shape
		body.add_child(collider)
	for ramp in WorldState.ramps(WorldState.season):
		var poly = PackedVector2Array()
		for q in ramp.points:
			poly.append(Vector2(q[0], q[1]))
		var ramp_shape = CollisionPolygon2D.new()
		ramp_shape.polygon = poly
		body.add_child(ramp_shape)
	add_child(body)
	seal_body = null
	seal_data = WorldState.seal(WorldState.season)
	if not seal_data.is_empty() and not WorldState.is_seal_open(WorldState.season):
		# A full-height wall: whatever tunnel the player takes, the seal stops it.
		seal_body = StaticBody2D.new()
		var wall = CollisionShape2D.new()
		var rect = RectangleShape2D.new()
		rect.size = Vector2(22, 1600)
		wall.shape = rect
		wall.position = Vector2(float(seal_data.x), 360)
		seal_body.add_child(wall)
		add_child(seal_body)
	queue_redraw()

func _plant(spots: Array) -> void:
	var atlas = load("res://assets/art/v2/flora.png")
	var keyed = ShaderMaterial.new()
	keyed.shader = load("res://shaders/chroma_key.gdshader")
	for spot in spots:
		var region: Rect2 = FLORA[int(spot[2]) % FLORA.size()]
		var texture = AtlasTexture.new()
		texture.atlas = atlas
		texture.region = region
		var sprite = Sprite2D.new()
		sprite.texture = texture
		sprite.material = keyed
		var amount = float(spot[3]) / region.size.x
		sprite.scale = Vector2(amount, amount) * Vector2(-1 if int(spot[0]) % 3 == 0 else 1, 1)
		# Sink the base a little into the moss so plants grow out of the ground.
		sprite.position = Vector2(float(spot[0]), float(spot[1]) + 3 - region.size.y * amount / 2)
		sprite.modulate = Color(look.flora)
		sprite.z_index = 2
		add_child(sprite)

func seal_closed() -> bool:
	return seal_body != null

## Standing in front of a closed seal: the place where shifting or resting opens it.
func at_seal(pos: Vector2) -> bool:
	if not seal_closed():
		return false
	var x = float(seal_data.x)
	if pos.x < x - SEAL_REACH or pos.x > x - 6:
		return false
	for span in seal_data.spans:
		if pos.y > float(span[0]) - 90 and pos.y < float(span[1]) + 40:
			return true
	return false

func open_seal_now() -> void:
	if seal_body:
		remove_child(seal_body)
		seal_body.queue_free()
		seal_body = null
	queue_redraw()

## Walking off the right edge of a passable map leads into the next one.
func at_walk_exit(pos: Vector2) -> bool:
	return WorldState.season < WorldState.FINAL and walk_through and pos.x >= width - 40

func at_seed_site(pos: Vector2) -> bool:
	return WorldState.season == WorldState.FINAL and pos.distance_to(WorldState.seed_site()) < 110

func _process(delta: float) -> void:
	if not reduced_motion:
		phase += delta
	guide_clock += delta
	guide_alpha = move_toward(guide_alpha, 1.0 if guide_on and guide_path.size() > 1 else 0.0, delta * 1.5)
	queue_redraw()

func _draw() -> void:
	# Ramps are baked into the terrain tiles, so only seals, graves and pickups are drawn here.
	if not seal_data.is_empty():
		_draw_seal(seal_data, seal_closed())
	for echo in WorldState.echoes:
		if int(echo.get("scene", -1)) == WorldState.season:
			_draw_echo(Vector2(float(echo.x), float(echo.get("y", 0)) + 16), int(echo.get("generation", 0)))
	if WorldState.season == WorldState.FINAL:
		_draw_seed_site(WorldState.seed_site())
	if not WorldState.has_core and core_visible and WorldState.core_scene == WorldState.season:
		_draw_core(WorldState.core_position)
	_draw_particles()
	if guide_alpha > 0.01 and guide_path.size() > 1:
		_draw_guide()

func _draw_guide() -> void:
	# Warm amber with a dark rim so it reads on pale summer and winter backgrounds too.
	var glow = Color("ffc94d")
	var rim = Color(0.05, 0.08, 0.1, 0.45 * guide_alpha)
	for i in range(1, guide_path.size()):
		var dot = guide_path[i] + Vector2(0, -6)
		draw_circle(dot, 3.6, rim)
		draw_circle(dot, 2.4, Color(glow, 0.75 * guide_alpha))
	# The firefly hops from landing spot to landing spot, arcing over jumps.
	var span = float(guide_path.size() - 1)
	var t = fmod(guide_clock * 1.6, span + 1.0)
	if t > span:
		return
	var i = mini(int(t), guide_path.size() - 2)
	var f = t - i
	var a = guide_path[i]
	var b = guide_path[i + 1]
	var lift = clampf(a.distance_to(b) * 0.3, 4, 46) + maxf(0, a.y - b.y) * 0.4
	var at = a.lerp(b, f) + Vector2(0, -sin(PI * f) * lift - 12)
	var fade = minf(1, minf(t * 3, (span - t) * 3 + 0.3)) * guide_alpha
	draw_circle(at, 16, Color(glow, 0.16 * fade))
	draw_circle(at, 9, Color(glow, 0.35 * fade))
	draw_circle(at, 5.2, Color(0.05, 0.08, 0.1, 0.5 * fade))
	draw_circle(at, 4.2, Color(glow, fade))
	draw_circle(at, 2.0, Color(1, 1, 0.92, fade))

func _draw_particles() -> void:
	var count = int(width / 60)
	for i in count:
		var x = fposmod(i * 79.31 + phase * 7 + sin(phase * 0.4 + i) * 10, width)
		var y = fposmod(i * 123.43 + phase * (14 if WorldState.season == 3 else -4), 700)
		var alpha = 0.20 + sin(phase + i) * 0.14
		if WorldState.season == 2:
			draw_line(Vector2(x, y), Vector2(x + 4, y + 2), Color(0.95, 0.62, 0.27, alpha), 2, true)
		else:
			draw_circle(Vector2(x, y), 1.0 + i % 3 * 0.4, Color(0.92, 0.97, 0.88, alpha))

func _draw_echo(at: Vector2, gen: int) -> void:
	# A small mound and sprout where an earlier Seasonling returned to the soil.
	var tint = Color("adc6a0")
	var sway = sin(phase * 1.6 + at.x) * 1.5
	draw_circle(at + Vector2(0, -8), 16, Color(0.66, 0.9, 0.78, 0.06 + sin(phase * 2 + at.x) * 0.02))
	draw_polyline(PackedVector2Array([at + Vector2(-14, 0), at + Vector2(-6, -5), at + Vector2(1, -3), at + Vector2(10, -6), at + Vector2(17, 0)]), Color("709b78"), 3, true)
	draw_line(at + Vector2(0, -4), at + Vector2(-1 + sway, -16), tint, 1.5, true)
	_leaf(at + Vector2(-1 + sway, -14), at + Vector2(7 + sway, -20), tint)
	_leaf(at + Vector2(-1 + sway, -11), at + Vector2(-8 + sway, -15), Color("8fb589"))
	if gen > 0:
		var text = WorldState.t("第%d代") % gen
		draw_string_outline(font, at + Vector2(-16, -26), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0.03, 0.08, 0.07, 0.55))
		draw_string(font, at + Vector2(-16, -26), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.93, 0.82, 0.75))

## Seals are drawn in the map's own silhouette colour so they belong to the painting;
## a faint pulsing seam in the season's light marks them as something that can change.
func _draw_seal(data: Dictionary, closed: bool) -> void:
	var x = float(data.x)
	var wall = Color(look.get("deep", str(data.get("wall", "202020")))).darkened(0.25)
	var glow = Color(str(data.get("glow", "ffffff")))
	var kind = str(data.get("kind", "roots"))
	var pulse = 0.5 + 0.5 * sin(phase * 2.2)
	for span in data.spans:
		var top = float(span[0]) - 6
		var bottom = float(span[1]) + 6
		var h = bottom - top
		if closed:
			for i in 5:
				draw_circle(Vector2(x, lerpf(top + 10, bottom - 10, i / 4.0)), 22, Color(glow, 0.025 + pulse * 0.02))
			match kind:
				"roots": _draw_roots(x, top, bottom, wall, glow)
				"vines": _draw_vines(x, top, bottom, wall, glow)
				"branches": _draw_branches(x, top, bottom, wall, glow)
				"ice": _draw_ice(x, top, bottom, wall, glow)
			# The seam: a thin seasonal light running through the tangle.
			var seam = PackedVector2Array()
			for i in 13:
				var t = i / 12.0
				seam.append(Vector2(x + sin(t * 9.0 + phase * 1.3) * 3.0, lerpf(top + 4, bottom - 4, t)))
			draw_polyline(seam, Color(glow, 0.35 + pulse * 0.35), 1.6, true)
			if h > 60:
				var c = Vector2(x, top + h * 0.5)
				var r = 7.0 + pulse * 1.5
				draw_circle(c, r * 2.6, Color(glow, 0.08 + pulse * 0.06))
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, 0), c + Vector2(0, r), c + Vector2(-r * 0.62, 0)]), Color(glow, 0.85))
		else:
			_draw_opened(x, top, bottom, wall, glow, kind)

func _strand(points: PackedVector2Array, color: Color, width: float) -> void:
	draw_polyline(points, color, width, true)

func _draw_roots(x: float, top: float, bottom: float, wall: Color, glow: Color) -> void:
	for k in 14:
		var offset = (k - 6.5) * 3.6
		var pts = PackedVector2Array()
		for i in 21:
			var t = i / 20.0
			var sway = sin(t * (5.0 + k * 0.7) + k * 1.9 + phase * 0.25) * (9.0 + k % 3 * 4.0)
			pts.append(Vector2(x + offset + sway, lerpf(top, bottom, t)))
		_strand(pts, wall, 8.0 - k % 3 * 1.5)
		# Thorns along every other strand.
		if k % 2 == 0:
			for i in range(2, 19, 3):
				var p = pts[i]
				var dir = 1.0 if (i + k) % 2 == 0 else -1.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3), p + Vector2(9 * dir, -1), p + Vector2(0, 3)]), wall)
	for i in 4:
		var bud = Vector2(x + sin(i * 2.3) * 14, lerpf(top + 20, bottom - 20, i / 3.0))
		draw_circle(bud, 2.2, Color(glow, 0.55))

func _draw_vines(x: float, top: float, bottom: float, wall: Color, glow: Color) -> void:
	# A curtain of vines hanging from the ceiling, leaves on every strand.
	for k in 11:
		var offset = (k - 5) * 4.6
		var length = 1.0 - (k % 4) * 0.04
		var pts = PackedVector2Array()
		for i in 15:
			var t = i / 14.0 * length
			var sway = sin(t * 6.0 + k * 1.3 + phase * 0.8) * (4.0 + t * 8.0)
			pts.append(Vector2(x + offset + sway, lerpf(top, bottom, t)))
		_strand(pts, wall, 4.0 - k % 2)
		for i in range(2, 14, 3):
			var p = pts[i]
			var side = 1.0 if (i + k) % 2 == 0 else -1.0
			_leaf(p, p + Vector2(10 * side, 5), wall)
	for i in 5:
		draw_circle(Vector2(x + sin(i * 1.7 + phase) * 16, lerpf(top + 14, bottom - 10, i / 4.0)), 1.8, Color(glow, 0.6))

func _draw_branches(x: float, top: float, bottom: float, wall: Color, glow: Color) -> void:
	# Fallen, crossed branches wedged in the passage.
	var h = bottom - top
	var count = maxi(3, int(h / 22))
	for k in count:
		var y = top + (k + 0.5) * h / count
		var tilt = (18.0 if k % 2 == 0 else -18.0) + sin(k * 2.1) * 6
		var a = Vector2(x - 30, y - tilt * 0.5)
		var b = Vector2(x + 30, y + tilt * 0.5)
		draw_line(a, b, wall, 7.0 - k % 2 * 2, true)
		var twig = a.lerp(b, 0.3 + (k % 3) * 0.2)
		draw_line(twig, twig + Vector2(8, -12 if k % 2 == 0 else 12), wall, 3, true)
		draw_line(twig, twig + Vector2(-6, 10 if k % 2 == 0 else -10), wall, 2.5, true)
	for k in 3:
		var pts = PackedVector2Array()
		for i in 9:
			var t = i / 8.0
			pts.append(Vector2(x + (k - 1) * 12 + sin(t * 4 + k) * 6, lerpf(top, bottom, t)))
		_strand(pts, wall, 5.0)
	for i in 6:
		var leaf = Vector2(x + sin(i * 2.7 + phase * 0.3) * 20, lerpf(top + 8, bottom - 8, i / 5.0))
		_leaf(leaf, leaf + Vector2(6, 4), Color(glow, 0.7))

func _draw_ice(x: float, top: float, bottom: float, wall: Color, glow: Color) -> void:
	# Pale ice thorns growing from floor and ceiling until they interlock.
	var h = bottom - top
	var ice = Color("c9dcea")
	var edge = Color("5d7486")
	for k in 9:
		var dx = (k - 4) * 6.0 + sin(k * 2.3) * 3
		var w = 6.0 + (k % 3) * 2.5
		var down = h * (0.50 + (k % 3) * 0.09)
		var up = h * (0.58 + ((k + 1) % 3) * 0.08)
		var tip_d = Vector2(x + dx + sin(k * 1.7) * 5, top + down)
		var tip_u = Vector2(x + dx + cos(k * 1.3) * 5, bottom - up)
		var shard_d = PackedVector2Array([Vector2(x + dx - w, top - 2), Vector2(x + dx + w, top - 2), tip_d])
		var shard_u = PackedVector2Array([Vector2(x + dx - w, bottom + 2), Vector2(x + dx + w, bottom + 2), tip_u])
		draw_colored_polygon(shard_d, Color(ice, 0.92))
		draw_colored_polygon(shard_u, Color(ice, 0.92))
		draw_polyline(PackedVector2Array([shard_d[0], tip_d, shard_d[1]]), edge, 1.2, true)
		draw_polyline(PackedVector2Array([shard_u[0], tip_u, shard_u[1]]), edge, 1.2, true)
		draw_line(Vector2(x + dx - w * 0.2, bottom - 2), tip_u.lerp(Vector2(x + dx, bottom), 0.25), Color(1, 1, 1, 0.7), 1.0, true)
	for i in 4:
		var p = Vector2(x + sin(i * 2.1 + phase) * 14, lerpf(top + 12, bottom - 12, i / 3.0))
		draw_circle(p, 1.6, Color(glow, 0.9))

func _draw_opened(x: float, top: float, bottom: float, wall: Color, glow: Color, kind: String) -> void:
	# What is left once a seal has opened: the tangle drawn back to the walls, and blossoms.
	var h = bottom - top
	var arch = minf(h * 0.22, 30)
	for side in [-1.0, 1.0]:
		var pts = PackedVector2Array()
		for i in 9:
			var t = i / 8.0
			pts.append(Vector2(x + side * (26 + sin(t * PI) * 6), lerpf(top, bottom, t)))
		_strand(pts, wall, 5)
	var crown = PackedVector2Array()
	for i in 11:
		var t = i / 10.0
		crown.append(Vector2(x - 28 + t * 56, top + sin(t * PI) * arch))
	_strand(crown, wall, 5)
	var bloom = Color("f3e9b5") if kind != "ice" else Color("e6f6ff")
	for i in 7:
		var t = i / 6.0
		var p = Vector2(x - 26 + t * 52, top + sin(t * PI) * arch + 3)
		draw_circle(p, 2.8 + sin(phase * 2 + i) * 0.5, Color(bloom, 0.85))
		draw_circle(p, 6, Color(glow, 0.10))

func _draw_seed_site(at: Vector2) -> void:
	var ground = at + Vector2(0, 16)
	var glow = Color("8cd6b6") if not WorldState.won else Color("f3e9a6")
	var pulse = sin(phase * 2) * 3
	draw_circle(ground, 46 + pulse, Color(glow, 0.08))
	draw_circle(ground, 28 + pulse, Color(glow, 0.14))
	draw_arc(ground + Vector2(0, -2), 22, PI, TAU, 24, glow, 2, true)
	if WorldState.won:
		draw_line(ground, ground + Vector2(0, -40), Color("87ae7e"), 3, true)
		_leaf(ground + Vector2(0, -26), ground + Vector2(-20, -40), Color("a7bb88"))
		_leaf(ground + Vector2(0, -34), ground + Vector2(20, -50), Color("8daa79"))
	draw_string_outline(font, at + Vector2(-34, -54), WorldState.t("种子放置地"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0.03, 0.1, 0.08, 0.8))
	draw_string(font, at + Vector2(-34, -54), WorldState.t("种子放置地"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(glow, 0.95))

func _draw_core(at: Vector2) -> void:
	var p = at + Vector2(0, sin(phase * 3) * 4)
	draw_circle(p, 22, Color(0.42, 0.85, 0.75, 0.10))
	draw_circle(p, 15, Color(0.42, 0.85, 0.75, 0.16))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(8, 0), p + Vector2(0, 11), p + Vector2(-8, 0)]), Color("a2e2cd"))
	draw_line(p + Vector2(-4, -3), p + Vector2(0, -7), Color("f0f2d7"), 1.5, true)

func _leaf(base: Vector2, tip: Vector2, color: Color) -> void:
	var delta = tip - base
	var normal = delta.orthogonal().normalized() * delta.length() * 0.22
	var middle = base.lerp(tip, 0.52)
	draw_colored_polygon(PackedVector2Array([base, middle + normal, tip, middle - normal]), color)
