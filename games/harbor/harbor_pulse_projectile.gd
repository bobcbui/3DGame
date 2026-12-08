extends Node3D

const Rival := preload("res://games/harbor/harbor_rival.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const Boat := preload("res://games/harbor/harbor_boat.gd")
const Aircraft := preload("res://games/harbor/harbor_plane.gd")

signal rival_hit(target: Rival, point: Vector3)

const SPEED := 62.0
const RANGE := 48.0
const STUN_SECONDS := 2.6

var _direction := Vector3.FORWARD
var _distance_left := RANGE
var _owner_player: CharacterBody3D
var _orb: MeshInstance3D
var _glow: OmniLight3D

func _ready() -> void:
	_build_visual()

func launch(owner: CharacterBody3D, origin: Vector3, direction: Vector3) -> void:
	_owner_player = owner
	global_position = origin
	_direction = direction.normalized()
	_distance_left = RANGE
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	var advance := minf(SPEED * delta, _distance_left)
	var start := global_position
	var finish := start + _direction * advance
	var excluded: Array[RID] = []
	if is_instance_valid(_owner_player):
		excluded.append(_owner_player.get_rid())
	var mask := 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER
	var query := PhysicsRayQueryParameters3D.create(start, finish, mask, excluded)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		var target := hit.collider as Rival
		if target and target.pulse_stun(STUN_SECONDS, _direction):
			rival_hit.emit(target, hit.position)
		queue_free()
		return
	global_position = finish
	_distance_left -= advance
	_orb.rotate_y(delta * 8.0)
	_orb.rotate_x(delta * 4.5)
	_glow.light_energy = 1.8 + sin(Time.get_ticks_msec() * 0.012) * 0.35
	if _distance_left <= 0.0:
		queue_free()

func _build_visual() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.105
	sphere.height = 0.21
	sphere.radial_segments = 12
	sphere.rings = 8
	var core := StandardMaterial3D.new()
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.albedo_color = Color("9afff0")
	core.emission_enabled = true
	core.emission = Color("35ffe4")
	core.emission_energy_multiplier = 2.8
	_orb = MeshInstance3D.new()
	_orb.mesh = sphere
	_orb.material_override = core
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_orb)
	var halo := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.15
	ring.outer_radius = 0.19
	ring.rings = 12
	ring.ring_segments = 6
	var aura := StandardMaterial3D.new()
	aura.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura.albedo_color = Color("6fffe855")
	aura.emission_enabled = true
	aura.emission = Color("55ffe0")
	aura.emission_energy_multiplier = 1.6
	halo.mesh = ring
	halo.material_override = aura
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.rotation.x = PI * 0.5
	add_child(halo)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("49ffe1")
	_glow.light_energy = 1.8
	_glow.omni_range = 2.4
	_glow.shadow_enabled = false
	add_child(_glow)
