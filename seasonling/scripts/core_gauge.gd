extends Control

var large = false

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var center = size / 2
	var radius = minf(size.x, size.y) / 2 - 7
	var mint = Color("78d4bf")
	var gold = Color("c9c09a")
	if WorldState.has_core:
		draw_circle(center, radius + 4, Color(0.35, 0.72, 0.59, 0.045))
	draw_circle(center, radius, Color("193f3e"))
	# A circular liquid fill, matching the turquoise durability sketch in the brief.
	if WorldState.has_core:
		var fraction = WorldState.spirit / 100.0
		var level = lerpf(radius, -radius, fraction)
		var polygon = PackedVector2Array()
		for i in 97:
			var angle = TAU * i / 96.0
			var point = Vector2(cos(angle), sin(angle)) * (radius - 3)
			if point.y >= level:
				polygon.append(center + point)
		if polygon.size() >= 3:
			draw_colored_polygon(polygon, Color(mint, 0.78))
	draw_arc(center, radius, 0, TAU, 80, mint if WorldState.has_core else Color("58736e"), 2.5, true)
	draw_arc(center, radius + 5, 0, TAU, 80, Color(gold, 0.34), 0.8, true)
	for i in 16:
		var direction = Vector2(cos(TAU * i / 16), sin(TAU * i / 16))
		draw_line(center + direction * (radius + 3), center + direction * (radius + (8 if i % 4 == 0 else 5)), Color(gold, 0.50), 0.8, true)
	var diamond = 10.0 if large else 5.0
	draw_polyline(PackedVector2Array([center + Vector2(0, -diamond), center + Vector2(diamond * 0.6, 0), center + Vector2(0, diamond), center + Vector2(-diamond * 0.6, 0), center + Vector2(0, -diamond)]), Color("eff2d6"), 1.5, true)
