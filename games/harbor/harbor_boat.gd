extends CharacterBody3D

const Map := preload("res://games/harbor/harbor_map.gd")
const BODY_LAYER := 1 << 5
const MAX_SPEED := 14.3
const MESH_PATH := "res://games/harbor/assets/models/tidefin.glb"
const DRIVER := Vector3(-.44, .57, .62)
const PASSENGER := Vector3(.44, .57, .62)
const WATERLINE := .14

var speed := 0.0
var _hull: Node3D
var _wake: MeshInstance3D
var _foam: StandardMaterial3D
var _phase := 0.0

func build() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = BODY_LAYER
	collision_mask = 1 | BODY_LAYER
	var collider := CollisionShape3D.new()
	var bounds := CapsuleShape3D.new()
	bounds.radius = .87
	bounds.height = 4.62
	collider.shape = bounds
	collider.position = Vector3(0, .30, .00)
	collider.rotation.x = PI * .5
	add_child(collider)
	_hull = (load(MESH_PATH) as PackedScene).instantiate() as Node3D
	add_child(_hull)
	# The wake is a tapered ribbon on the water; its opacity follows actual speed.
	var layer := SurfaceTool.new()
	layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0,1.0]:
		var start := Vector3(side * .20, 0, 2.35)
		var edge := Vector3(side * .26, 0, 2.40)
		var outside := Vector3(side * 1.75, 0, 7.90)
		var inside := Vector3(side * 1.23, 0, 7.53)
		for vertex in [start, edge, outside, start, outside, inside]:
			layer.set_color(Color(1,1,1, .76 if vertex.z < 4.0 else .08))
			layer.add_vertex(vertex)
	_foam = StandardMaterial3D.new()
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_foam.cull_mode = BaseMaterial3D.CULL_DISABLED
	_foam.vertex_color_use_as_albedo = true
	_foam.albedo_color = Color(.73,.93,.88,0)
	_wake = MeshInstance3D.new()
	_wake.mesh = layer.commit()
	_wake.material_override = _foam
	_wake.position.y = -WATERLINE + .032
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wake)

func drive(delta: float, pedal: float, steer: float, brake: bool) -> void:
	var target := 0.0 if brake else (MAX_SPEED * pedal if pedal >= 0.0 else pedal * 3.5)
	var effort := 8.0 if brake else (2.4 if is_zero_approx(pedal) else 4.8)
	speed = move_toward(speed, target, effort * delta)
	var turn := (1.04 + .36 * (1.0 - absf(speed) / MAX_SPEED)) * clampf(absf(speed) / .95, 0.0, 1.0)
	var previous_heading := rotation.y
	rotate_y(steer * signf(speed) * turn * delta)
	var forward := -global_basis.z
	var destination := global_position + forward * speed * delta
	if absf(speed) > .001 and not can_float(destination, rotation.y):
		speed = 0.0
		rotation.y = previous_heading
	velocity = forward * speed
	position.y = Map.WATER_LEVEL + WATERLINE
	move_and_slide()
	if get_slide_collision_count() > 0:
		speed *= .32
	animate_wake(delta, steer)

func animate_wake(delta: float, steer := 0.0) -> void:
	_phase += delta * 3.8
	var travel := clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
	_hull.position.y = sin(_phase) * (.045 + .055 * travel)
	_hull.rotation.z = lerpf(_hull.rotation.z, -steer * .10 * travel + cos(_phase * .57) * .012, minf(1, delta * 5))
	_foam.albedo_color.a = smoothstep(.055,.85,travel) * .72
	_wake.scale.z = .56 + travel * .8
	_wake.visible = travel > .06

func can_float(at: Vector3, heading: float) -> bool:
	var center := Map.xz(at)
	if not Map.BOUNDS.grow(-3).has_point(center):
		return false
	var fore := Vector2(-sin(heading), -cos(heading))
	if Map.depth(center + fore * (2.0 if speed >= 0.0 else -2.0)) < .58:
		return false
	if Map.depth(center + fore.orthogonal() * .66) < .45 or Map.depth(center - fore.orthogonal() * .66) < .45:
		return false
	return Map.depth(center) >= .65
