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
var max_x = 1280.0
# The painted levels are drawn for a small Seasonling; 1.0 = the original prototype size.
const BODY_SCALE = 0.6
const SEASON_LIGHT = [Color(0.92, 0.98, 0.95), Color(0.93, 1.0, 0.92), Color(1.0, 0.9, 0.8), Color(0.84, 0.91, 1.0), Color(1.0, 0.97, 0.9)]
# Crouching (S / Down) shrinks the body so it fits the low tunnels in the painted maps.
const STAND_HEIGHT = 52 * BODY_SCALE
const CROUCH_HEIGHT = 14.5
var visual: Node2D
var collider: CollisionShape2D
var stand_shape: CapsuleShape2D
var crouch_shape: CapsuleShape2D
var crouching = false
## Test-only input: {"axis": float, "down": bool, "jump": bool}. Lets the explorer drive many bodies at once.
var bot: Dictionary = {}
var _bot_jump_was = false
## Time spent airborne without moving: wedged between two slopes. Allows a jump out.
var wedged_time = 0.0

func _ready() -> void:
	stand_shape = CapsuleShape2D.new()
	stand_shape.radius = 14 * BODY_SCALE
	stand_shape.height = STAND_HEIGHT
	crouch_shape = CapsuleShape2D.new()
	crouch_shape.radius = 7.0
	crouch_shape.height = CROUCH_HEIGHT
	collider = CollisionShape2D.new()
	collider.shape = stand_shape
	add_child(collider)
	z_index = 10
	visual = Node2D.new()
	visual.scale = Vector2(BODY_SCALE, BODY_SCALE)
	add_child(visual)
	var art_path = "res://assets/art/v2/seasonling.png"
	if ResourceLoader.exists(art_path) and not ResourceLoader.exists("res://assets/art/v2/seasonling_actions.png"):
		rig = load("res://scripts/character_visual.gd").new()
		visual.add_child(rig)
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
		visual.add_child(art_sprite)

func _physics_process(delta: float) -> void:
	clock += delta
	var squash = 1.0 if not crouching else 0.62
	visual.scale = visual.scale.lerp(Vector2(BODY_SCALE * (1.0 + (1.0 - squash) * 0.4), BODY_SCALE * squash), minf(1, delta * 18))
	visual.position.y = lerpf(visual.position.y, 7.0 if crouching else 0.0, minf(1, delta * 18))
	# Take on a little of each map's light so the character sits in the scene.
	visual.modulate = visual.modulate.lerp(SEASON_LIGHT[clampi(WorldState.season, 0, 4)], minf(1, delta * 3))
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
	var down_held = Input.is_action_pressed("climb_down")
	var jump_pressed = Input.is_action_just_pressed("jump")
	var jump_released = Input.is_action_just_released("jump")
	if not bot.is_empty():
		axis = float(bot.get("axis", 0.0))
		down_held = bool(bot.get("down", false))
		vertical = 1.0 if down_held else 0.0
		var j = bool(bot.get("jump", false))
		jump_pressed = j and not _bot_jump_was
		jump_released = _bot_jump_was and not j
		_bot_jump_was = j
	if absf(axis) > 0.1:
		facing = signf(axis)
	# Stay low while Down is held, or while the ceiling is too low to stand up.
	var want = down_held or (crouching and not can_stand())
	# Walking into a passage too low to stand in crouches automatically.
	if not want and absf(axis) > 0.1 and _fits_low_ahead(signf(axis)):
		want = true
	_set_crouch(not climbing and want)
	var speed = 135.0 if crouching else (160.0 if in_water else 270.0)
	velocity.x = move_toward(velocity.x, axis * speed, 1700 * delta)
	walking = absf(velocity.x) > 15 and is_on_floor()
	coyote = 0.12 if is_on_floor() else maxf(0, coyote - delta)
	# Pinched in a narrow crack the body rests on two steep walls and never counts as
	# standing. If it has not moved for a moment, let the player jump out anyway.
	if not is_on_floor() and get_position_delta().length() < 0.3:
		wedged_time += delta
		if wedged_time > 0.25:
			coyote = 0.12
	else:
		wedged_time = 0.0
	jump_buffer = maxf(0, jump_buffer - delta)
	if jump_pressed:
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
			velocity.y = -590
			jump_buffer = 0
			coyote = 0
			jumped.emit()
		if jump_released and velocity.y < -210:
			velocity.y = -210
	var was_airborne = not is_on_floor()
	var falling_speed = velocity.y
	move_and_slide()
	if was_airborne and is_on_floor() and falling_speed > 160:
		landed.emit()
	position.x = clampf(position.x, 10, max_x - 10)
	queue_redraw()

func can_stand() -> bool:
	return _shape_free(stand_shape, Vector2.ZERO)

func _shape_free(shape: Shape2D, offset: Vector2, margin: float = 0.5) -> bool:
	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, global_position + offset)
	query.exclude = [get_rid()]
	query.margin = margin
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

## A low opening just ahead: blocked for the standing body, free for the crouched one.
func _fits_low_ahead(direction: float) -> bool:
	var ahead = Vector2(direction * 6, -6)
	var crouch_center = ahead + Vector2(0, (STAND_HEIGHT - CROUCH_HEIGHT) / 2.0)
	return not _shape_free(stand_shape, ahead) and _shape_free(crouch_shape, crouch_center, 0.0)

## For hints: is there a low passage right in front of the Seasonling?
func low_passage_ahead() -> bool:
	return is_on_floor() and (crouching or _fits_low_ahead(facing))

func _set_crouch(value: bool) -> void:
	if value == crouching:
		return
	crouching = value
	# Keep the feet where they are: the capsule shrinks towards the ground.
	collider.shape = crouch_shape if crouching else stand_shape
	collider.position.y = (STAND_HEIGHT - CROUCH_HEIGHT) / 2.0 if crouching else 0.0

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
	draw_set_transform(Vector2(0, 28 * BODY_SCALE), 0, Vector2(1, 0.2))
	draw_circle(Vector2.ZERO, 24 * BODY_SCALE, Color(0.02, 0.08, 0.09, 0.22))
	draw_set_transform(Vector2.ZERO)

func _rounded(color: Color, radius: int) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
