extends CharacterBody2D

signal jumped
signal landed

var enabled = false
var facing = 1.0
var clock = 0.0
var coyote = 0.0
var jump_buffer = 0.0
var climbing = false
var climb_available = false
var in_water = false
var walking = false
var art_sprite: Sprite2D
var has_action_sheet = false
var sprite_scale = 0.077
var rig: Node2D

func _ready() -> void:
	var shape = CapsuleShape2D.new()
	shape.radius = 14
	shape.height = 52
	var collider = CollisionShape2D.new()
	collider.shape = shape
	add_child(collider)
	z_index = 10
	var art_path = "res://assets/art/v2/seasonling.png"
	if ResourceLoader.exists(art_path) and not ResourceLoader.exists("res://assets/art/v2/seasonling_actions.png"):
		rig = load("res://scripts/character_visual.gd").new()
		add_child(rig)
		return
	if ResourceLoader.exists("res://assets/art/v2/seasonling_actions.png"):
		art_path = "res://assets/art/v2/seasonling_actions.png"
		has_action_sheet = true
		sprite_scale = 0.17
	if ResourceLoader.exists(art_path):
		art_sprite = Sprite2D.new()
		art_sprite.texture = load(art_path)
		art_sprite.position = Vector2(0, -12)
		art_sprite.scale = Vector2(sprite_scale, sprite_scale)
		if has_action_sheet:
			art_sprite.hframes = 3
			art_sprite.vframes = 2
		var material = ShaderMaterial.new()
		material.shader = load("res://shaders/chroma_key.gdshader")
		art_sprite.material = material
		add_child(art_sprite)

func _physics_process(delta: float) -> void:
	clock += delta
	if rig:
		rig.pose(facing, walking, climbing, not is_on_floor() and enabled, velocity, clock)
	if art_sprite:
		art_sprite.flip_h = facing < 0
		var stretch = sin(clock * (13 if walking else 2.2)) * (0.025 if walking else 0.009)
		art_sprite.scale = Vector2(sprite_scale * (1.0 - stretch), sprite_scale * (1.0 + stretch))
		if has_action_sheet:
			art_sprite.frame = 5 if climbing else (4 if not is_on_floor() and enabled else ([1, 3, 2, 3][int(clock * 9) % 4] if walking else 0))
		art_sprite.position.y = -12 + (sin(clock * 13) * 1.6 if walking else sin(clock * 2.2) * 0.5)
		art_sprite.rotation = lerpf(art_sprite.rotation, velocity.x / 270 * 0.045, 0.15)
	if not enabled:
		queue_redraw()
		return
	var axis = Input.get_axis("move_left", "move_right")
	var vertical = Input.get_axis("climb_up", "climb_down")
	if absf(axis) > 0.1:
		facing = signf(axis)
	velocity.x = move_toward(velocity.x, axis * (160.0 if in_water else 270.0), 1700 * delta)
	walking = absf(velocity.x) > 15 and is_on_floor()
	coyote = 0.12 if is_on_floor() else maxf(0, coyote - delta)
	jump_buffer = maxf(0, jump_buffer - delta)
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.14
	climbing = climb_available and (absf(vertical) > 0.1 or climbing)
	if not climb_available:
		climbing = false
	if climbing:
		velocity.y = vertical * 190
		if jump_buffer > 0:
			climbing = false
			velocity.y = -490
			jump_buffer = 0
			jumped.emit()
	else:
		velocity.y = minf(velocity.y + 1450 * delta, 850)
		if jump_buffer > 0 and coyote > 0:
			velocity.y = -510
			jump_buffer = 0
			coyote = 0
			jumped.emit()
		if Input.is_action_just_released("jump") and velocity.y < -210:
			velocity.y = -210
	var was_airborne = not is_on_floor()
	var falling_speed = velocity.y
	move_and_slide()
	if was_airborne and is_on_floor() and falling_speed > 160:
		landed.emit()
	position.x = clampf(position.x, 70, 3950)
	queue_redraw()

func _draw() -> void:
	var bob = sin(clock * 13) * 2 if walking else sin(clock * 2.4) * 1.0
	var leg = sin(clock * 13) * 5 if walking else 0.0
	draw_ellipse_shadow()
	if art_sprite or rig:
		return
	draw_line(Vector2(-8, 13), Vector2(-9 + leg, 26), Color("303b3e"), 5, true)
	draw_line(Vector2(8, 13), Vector2(9 - leg, 26), Color("303b3e"), 5, true)
	draw_circle(Vector2(-10 + leg, 26), 4, Color("303b3e"))
	draw_circle(Vector2(10 - leg, 26), 4, Color("303b3e"))
	draw_style_box(_rounded(Color("c66e50"), 10), Rect2(-15, -5 + bob, 30, 28))
	draw_line(Vector2(-12, 1 + bob), Vector2(-22, 9 + bob), Color("af6048"), 7, true)
	draw_line(Vector2(12, 1 + bob), Vector2(22, 9 + bob), Color("af6048"), 7, true)
	draw_circle(Vector2(-22, 9 + bob), 4, Color("354448"))
	draw_circle(Vector2(22, 9 + bob), 4, Color("354448"))
	draw_circle(Vector2(0, -15 + bob), 22, Color("47555a"))
	draw_circle(Vector2(0, -12 + bob), 17, Color("2a363c"))
	draw_circle(Vector2(-7 + facing * 2, -13 + bob), 4.5, Color("f4f1bd"))
	draw_circle(Vector2(7 + facing * 2, -13 + bob), 4.5, Color("f4f1bd"))
	draw_line(Vector2(0, -34 + bob), Vector2(2, -46 + bob), Color("80a080"), 3, true)
	draw_colored_polygon(PackedVector2Array([Vector2(1, -40 + bob), Vector2(-18, -51 + bob), Vector2(-13, -39 + bob), Vector2(-1, -36 + bob)]), Color("9ab994"))
	draw_colored_polygon(PackedVector2Array([Vector2(1, -41 + bob), Vector2(17, -51 + bob), Vector2(15, -40 + bob), Vector2(1, -36 + bob)]), Color("729d83"))

func draw_ellipse_shadow() -> void:
	draw_set_transform(Vector2(0, 28), 0, Vector2(1, 0.2))
	draw_circle(Vector2.ZERO, 24, Color(0.02, 0.08, 0.09, 0.22))
	draw_set_transform(Vector2.ZERO)

func _rounded(color: Color, radius: int) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
