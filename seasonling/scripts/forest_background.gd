extends Node2D

var painting: Texture2D
var title_tree: Texture2D
var clock = 0.0
var tree_mural: Sprite2D

func _ready() -> void:
	z_index = -5
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	var shader = ShaderMaterial.new()
	shader.shader = load("res://shaders/season_grade.gdshader")
	shader.set_shader_parameter("autumn", 1.0 if WorldState.season == 2 else 0.0)
	shader.set_shader_parameter("winter", 1.0 if WorldState.season == 3 else 0.0)
	shader.set_shader_parameter("alive", 1.0 if WorldState.won else 0.0)
	material = shader
	if title_tree:
		tree_mural = Sprite2D.new()
		tree_mural.texture = title_tree
		tree_mural.region_enabled = true
		tree_mural.region_rect = Rect2(0, 0, 1230, 864)
		tree_mural.position = Vector2(3254.25, 368)
		tree_mural.scale = Vector2(1.083333, 1.083333)
		var mural_shader = shader.duplicate()
		mural_shader.set_shader_parameter("edge_feather", true)
		tree_mural.material = mural_shader
		add_child(tree_mural)

func _process(delta: float) -> void:
	clock += delta
	if tree_mural:
		var cam = get_viewport().get_camera_2d()
		var left = maxf(0, cam.position.x - 640) if cam else 0.0
		tree_mural.modulate.a = smoothstep(2100.0, 2570.0, left)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-500, -500, 5000, 1700), Color("173b3c"))
	var cam = get_viewport().get_camera_2d()
	var left = maxf(0, cam.position.x - 640) if cam else 0.0
	if painting:
		draw_texture_rect(painting, Rect2(left * 0.94 - 90, -100, 1664, 936), false)
