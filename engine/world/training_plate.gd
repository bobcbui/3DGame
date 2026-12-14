extends StaticBody3D

const COLLISION_LAYER := 1 << 2
const RESET_SECONDS := 1.45

var _plate: Node3D
var _shape: CollisionShape3D
var _reset_left := 0.0
var _impact_delay := 0.0

func _ready() -> void:
	collision_layer = COLLISION_LAYER
	collision_mask = 0
	var base := BoxMesh.new()
	base.size = Vector3(0.66, 0.12, 0.45)
	_add_mesh(self, base, Color("647174"), Vector3(0, -position.y + 0.06, 0))
	var stand := BoxMesh.new()
	stand.size = Vector3(0.10, position.y, 0.12)
	_add_mesh(self, stand, Color("46565c"), Vector3(0, -position.y * 0.5, 0))
	_plate = Node3D.new()
	_plate.name = "TrainingPlate"
	add_child(_plate)
	_disc(0.51, 0.084, 0.0, Color("293f49"), 8)
	_disc(0.425, 0.022, 0.047, Color("f0af59"))
	_disc(0.315, 0.015, 0.060, Color("233f4a"))
	_disc(0.205, 0.012, 0.070, Color("f9de9c"))
	_disc(0.089, 0.012, 0.079, Color("d16e48"))
	var center := Marker3D.new()
	center.name = "PlateCenter"
	center.position.z = 0.085
	add_child(center)
	_shape = CollisionShape3D.new()
	var bounds := CylinderShape3D.new()
	bounds.radius = 0.49
	bounds.height = 0.17
	_shape.shape = bounds
	_shape.rotation.x = PI / 2.0
	add_child(_shape)
	set_process(false)

func hit(impact_delay := 0.) -> bool:
	if _reset_left > 0.0:
		return false
	_shape.set_deferred(&"disabled", true)
	# Keep the score and reset clock authoritative while the effect travels.
	_impact_delay = clampf(impact_delay,0.,RESET_SECONDS-.54)
	_reset_left = RESET_SECONDS
	set_process(true)
	return true

func _process(delta: float) -> void:
	_reset_left = maxf(0.0, _reset_left - delta)
	var tilt := minf(smoothstep(0.0, 0.24, RESET_SECONDS - _reset_left - _impact_delay), smoothstep(0.0, 0.30, _reset_left))
	_plate.rotation.x = -1.48 * tilt
	_plate.position.y = -0.22 * tilt
	if _reset_left == 0.0:
		_shape.set_deferred(&"disabled", false)
		set_process(false)

func _disc(radius: float, depth: float, offset: float, tint: Color, sides := 32) -> void:
	var disc := CylinderMesh.new()
	disc.rings = 0
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = depth
	disc.radial_segments = sides
	_add_mesh(_plate, disc, tint, Vector3(0, 0, offset)).rotation.x = PI / 2.0

func _add_mesh(parent: Node3D, mesh: Mesh, tint: Color, point: Vector3) -> MeshInstance3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.73
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = surface
	piece.position = point
	parent.add_child(piece)
	return piece
