extends Control
## Decorative canvas layer; keeps interactive controls independent of the artwork.

var mode = "hud"
var clock = 0.0
var reduced_motion = false
var art: Texture2D
var opacity = 1.0

func _ready() -> void:
	add_to_group("screen_art")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode in ["title", "intro"] and ResourceLoader.exists("res://assets/art/v2/title.png"):
		art = load("res://assets/art/v2/title.png")

func _process(delta: float) -> void:
	if not reduced_motion:
		clock += delta
	queue_redraw()

func _draw() -> void:
	var bounds = Vector2(1280, 720)
	if mode == "title":
		if art:
			var scale_up = 1.025 + sin(clock * 0.06) * 0.008
			draw_texture_rect(art, Rect2((bounds - bounds * scale_up) / 2 + Vector2(sin(clock * 0.04) * 5, 0), bounds * scale_up), false)
		for i in 256:
			var x = float(i) * 5
			var alpha = pow(1.0 - float(i) / 256, 1.8) * 0.90
			draw_rect(Rect2(x, 0, 5, 720), Color(0.025, 0.055, 0.065, alpha))
		for i in 35:
			var p = Vector2(fposmod(650 + i * 131.4 + sin(clock * 0.3 + i) * 12, 1280), fposmod(i * 51.3 - clock * (3 + i % 4), 720))
			draw_circle(p, 0.7 + i % 3 * 0.45, Color(0.75, 0.90, 0.69, 0.12 + sin(clock + i) * 0.10))
		_ornament(Vector2(87, 117), 196)
		_ornament(Vector2(87, 415), 260)
	elif mode == "intro":
		# The cover art under a translucent black panel; the story text sits on top.
		if art:
			draw_texture_rect(art, Rect2(Vector2.ZERO, bounds), false)
		draw_rect(Rect2(Vector2.ZERO, bounds), Color(0, 0, 0, 0.68))
	elif mode == "hud":
		# Subtle corner gradients leave the playable centre completely unobstructed.
		for i in 28:
			var alpha = pow(1.0 - i / 28.0, 2.4) * 0.64
			draw_rect(Rect2(0, i * 4, 1280, 4), Color(0.018, 0.045, 0.05, alpha))
			var lower = pow(1.0 - i / 28.0, 2.0) * 0.52
			draw_rect(Rect2(0, 716 - i * 4, 1280, 4), Color(0.018, 0.045, 0.05, lower))
		# A quiet frame around the screen, using the same botanical brass accent as menus.
		draw_line(Vector2(24, 24), Vector2(47, 24), Color(0.76, 0.74, 0.55, 0.32), 1)
		draw_line(Vector2(24, 24), Vector2(24, 47), Color(0.76, 0.74, 0.55, 0.32), 1)
	else:
		for y in range(0, 720, 4):
			var a = 0.06 + sin(float(y) * 0.036) * 0.015
			draw_line(Vector2(0, y), Vector2(1280, y), Color(0.10, 0.16, 0.14, a), 1)
		_ornament(Vector2(68, 62), 1144)
		_ornament(Vector2(68, 659), 1144)

func _ornament(at: Vector2, width: float) -> void:
	var gold = Color(0.76, 0.74, 0.55, 0.46)
	draw_line(at, at + Vector2(width, 0), gold, 1, true)
	for offset in [0.0, width]:
		var p = at + Vector2(offset, 0)
		draw_polyline(PackedVector2Array([p + Vector2(0, -4), p + Vector2(4, 0), p + Vector2(0, 4), p + Vector2(-4, 0), p + Vector2(0, -4)]), gold, 1, true)
