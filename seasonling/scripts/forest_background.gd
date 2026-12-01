extends Node2D
## The painted forest behind the playable rock, nearly fixed to the screen (slight parallax).

var painting: Texture2D
var autumn = false
var winter = false
var alive = false
var haze = Color("173b3c")

func _ready() -> void:
	z_index = -10
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	var shader = ShaderMaterial.new()
	shader.shader = load("res://shaders/season_grade.gdshader")
	shader.set_shader_parameter("autumn", 1.0 if autumn else 0.0)
	shader.set_shader_parameter("winter", 1.0 if winter else 0.0)
	shader.set_shader_parameter("alive", 1.0 if alive else 0.0)
	material = shader

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var cam = get_viewport().get_camera_2d()
	var left = maxf(0, cam.position.x - 640) if cam else 0.0
	draw_rect(Rect2(left - 200, -400, 1680, 1520), haze)
	if painting:
		var drift = minf(left * 0.06, 300.0)
		draw_texture_rect(painting, Rect2(left - 60 - drift, -40, 1664, 936), false)
