extends Node2D

var particles: Array[Dictionary] = []
var reduced_motion = false
var prompt_visible = false
var prompt_position = Vector2.ZERO
var prompt_key = "E"
var font: Font

func _ready() -> void:
	z_index = 15
	font = ThemeDB.fallback_font

func burst(at: Vector2, tint: Color, count: int = 20, force: float = 100.0) -> void:
	if reduced_motion:
		return
	for i in mini(count, 120 - particles.size()):
		var angle = randf_range(-PI, 0)
		particles.append({"p": at, "v": Vector2(cos(angle), sin(angle)) * randf_range(force * 0.25, force), "life": randf_range(0.35, 1.1), "age": 0.0, "size": randf_range(1.5, 4), "tint": tint})

func _process(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p.age += delta
		if p.age >= p.life:
			particles.remove_at(i)
			continue
		p.p += p.v * delta
		p.v += Vector2(0, 65) * delta
		p.v.x *= exp(-delta * 1.2)
	queue_redraw()

func _draw() -> void:
	for p in particles:
		var alpha: float = pow(1.0 - p.age / p.life, 1.4)
		var tint: Color = p.tint
		draw_circle(p.p, p.size * 2, Color(tint, alpha * 0.1))
		draw_circle(p.p, p.size, Color(tint, alpha * 0.7))
	if prompt_visible:
		draw_circle(prompt_position, 17, Color("10282a"))
		draw_arc(prompt_position, 17, 0, TAU, 40, Color("d6cc9f"), 1.3, true)
		draw_string(font, prompt_position + Vector2(-5, 5), prompt_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("eee8c6"))
