extends Node2D
## Rig the generated artwork in the engine; no baked background and no T-pose walking.

const SCALE = 0.077
var left_arm: Node2D
var right_arm: Node2D
var left_leg: Node2D
var right_leg: Node2D
var head: Node2D
var texture: Texture2D
var keyed: ShaderMaterial

func _ready() -> void:
	texture = load("res://assets/art/v2/seasonling.png")
	keyed = ShaderMaterial.new()
	keyed.shader = load("res://shaders/chroma_key.gdshader")
	left_leg = _part(Rect2(354, 810, 154, 181), Vector2(432, 824))
	right_leg = _part(Rect2(525, 810, 154, 181), Vector2(598, 824))
	left_arm = _part(Rect2(142, 407, 253, 145), Vector2(379, 435))
	right_arm = _part(Rect2(663, 407, 231, 145), Vector2(675, 435))
	_part(Rect2(322, 371, 393, 464), Vector2(518, 603))
	head = _part(Rect2(326, 0, 394, 398), Vector2(520, 367))

func _part(region: Rect2, pivot: Vector2) -> Node2D:
	var joint = Node2D.new()
	joint.position = (pivot - Vector2(512, 512)) * SCALE
	add_child(joint)
	var atlas = AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region
	var sprite = Sprite2D.new()
	sprite.texture = atlas
	sprite.material = keyed
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	sprite.position = (region.get_center() - pivot) * SCALE
	sprite.scale = Vector2(SCALE, SCALE)
	joint.add_child(sprite)
	return joint

func pose(facing: float, walking: bool, climbing: bool, airborne: bool, velocity: Vector2, time: float) -> void:
	var gait = sin(time * 13) if walking else sin(time * 2) * 0.04
	scale = Vector2(facing, 1.0)
	position.y = -10 + (absf(sin(time * 13)) * -1.1 if walking else sin(time * 2) * 0.25)
	rotation = velocity.x / 270 * 0.025
	left_arm.rotation = -1.10 + gait * 0.34
	right_arm.rotation = 1.10 + gait * 0.34
	left_leg.rotation = gait * 0.42
	right_leg.rotation = -gait * 0.42
	head.rotation = sin(time * 2) * 0.018
	if climbing:
		left_arm.rotation = 0.8 + sin(time * 9) * 0.25
		right_arm.rotation = -0.8 + sin(time * 9) * 0.25
		left_leg.rotation = sin(time * 9) * 0.38
		right_leg.rotation = -sin(time * 9) * 0.38
	elif airborne:
		left_arm.rotation = -0.65
		right_arm.rotation = 0.65
		left_leg.rotation = 0.30
		right_leg.rotation = -0.22
