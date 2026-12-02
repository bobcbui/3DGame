extends Node3D

const Course := preload("res://games/runner/runner_course.gd")
const Chunk := preload("res://games/runner/runner_chunk.gd")
const LOOKAHEAD := 4

var chunks: Dictionary[int, Chunk] = {}
var _disc: CylinderMesh
var _gold: Material
var _face: Material
var _rock: CylinderMesh
var _mist: SphereMesh
var _roof: CylinderMesh
var _mountain_surface: StandardMaterial3D
var _cloud_surface: StandardMaterial3D
var _temple_surface: StandardMaterial3D
var _roof_surface: StandardMaterial3D
var _last_chunk := -100
var _clock := 0.0

func prepare_environment() -> void:
	name = "SkywayRuins"
	var environment := WorldEnvironment.new()
	var look := Environment.new()
	var sky := Sky.new()
	var pastel := ShaderMaterial.new()
	pastel.shader = preload("res://games/runner/runner_sky.gdshader")
	sky.sky_material = pastel
	look.sky = sky
	look.background_mode = Environment.BG_SKY
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color("#b1c8e3")
	look.ambient_light_energy = 0.63
	look.fog_enabled = true
	look.fog_light_color = Color("#ceb2be")
	look.fog_density = 0.0065
	look.fog_sky_affect = 0.10
	environment.environment = look
	add_child(environment)
	var sunrise := DirectionalLight3D.new()
	sunrise.rotation_degrees = Vector3(-29.0, 49.0, 0.0)
	sunrise.light_color = Color("#ffddba")
	sunrise.light_energy = 0.88
	sunrise.shadow_enabled = true
	sunrise.directional_shadow_max_distance = 47.0
	add_child(sunrise)

	var floor_body := StaticBody3D.new()
	floor_body.name = "StagingFloor"
	var shape := BoxShape3D.new()
	shape.size = Vector3(9.0, 0.18, 9.0)
	var collision := CollisionShape3D.new()
	collision.position.y = -0.09
	collision.shape = shape
	floor_body.add_child(collision)
	add_child(floor_body)
	_disc = CylinderMesh.new()
	_disc.top_radius = 0.263
	_disc.bottom_radius = 0.263
	_disc.height = 0.065
	_disc.radial_segments = 14
	_gold = _surface(Color("#e9a43e"), 0.25)
	_face = _surface(Color("#ffe29a"), 0.43)
	_rock = CylinderMesh.new()
	_rock.top_radius = 1.0
	_rock.bottom_radius = 0.36
	_rock.height = 2.0
	_rock.radial_segments = 7
	_roof = CylinderMesh.new()
	_roof.top_radius = 0.33
	_roof.bottom_radius = 1.0
	_roof.radial_segments = 4
	_roof.height = 0.55
	_mist = SphereMesh.new()
	_mist.radial_segments = 12
	_mist.rings = 6
	_mountain_surface = _surface(Color("#746985"))
	_cloud_surface = _surface(Color("#f4d3ce"))
	_cloud_surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_temple_surface = _surface(Color("#a68690"))
	_roof_surface = _surface(Color("#634e70"))

func prime() -> void:
	for index in range(-1, 2):
		_add_chunk(index)
	_position_chunks(0.0)

func reset() -> void:
	for chunk in chunks.values():
		remove_child(chunk)
		chunk.queue_free()
	chunks.clear()
	_last_chunk = -100
	_clock = 0.0
	sync(0.0, 0.0)

func sync(distance: float, delta: float) -> void:
	var middle := floori(distance / Course.CHUNK_LENGTH)
	if middle != _last_chunk:
		for index in chunks.keys():
			if index < middle - 1 or index > middle + LOOKAHEAD:
				var retired: Chunk = chunks[index]
				remove_child(retired)
				retired.queue_free()
				chunks.erase(index)
		for index in range(middle - 1, middle + LOOKAHEAD + 1):
			_add_chunk(index)
		_last_chunk = middle
	_position_chunks(distance)
	_clock += delta
	for index in range(middle, middle + 3):
		chunks[index].spin(_clock)

func crossed_hazard(previous: float, current: float, lateral: float, feet: float, sliding: bool) -> int:
	var section := floori(current / Course.CHUNK_LENGTH)
	var chunk: Chunk = chunks.get(section)
	return chunk.crossed_hazard(previous, current, lateral, feet, sliding) if chunk else Course.Hazard.CLEAR

func collect(previous: float, current: float, lateral: float, altitude: float) -> int:
	var section := floori(current / Course.CHUNK_LENGTH)
	var chunk: Chunk = chunks.get(section)
	return chunk.collect(previous, current, lateral, altitude) if chunk else 0

func _position_chunks(distance: float) -> void:
	var center := Course.curve(distance)
	for chunk in chunks.values():
		chunk.position = Vector3(Course.curve(chunk.start) - center, 0.0, distance - chunk.start)

func _add_chunk(index: int) -> void:
	if chunks.has(index):
		return
	var chunk := Chunk.new()
	add_child(chunk)
	chunk.build(index, _disc, _gold, _face)
	chunks[index] = chunk
	_build_view(chunk, index)

func _build_view(chunk: Chunk, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = index * 87271 + 732
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * rng.randf_range(16.0, 27.0), -rng.randf_range(5.0, 10.0), -rng.randf_range(4.0, 27.0))
		var height := rng.randf_range(4.0, 6.2)
		var width := rng.randf_range(4.0, 8.0)
		_feature(chunk, _rock, _mountain_surface, at, Vector3(width, height, width * 0.84), rng.randf() * TAU)
		_feature(chunk, _rock, _temple_surface, at + Vector3(0, height + 0.34, 0), Vector3(width * 0.96, 0.35, width * 0.81), rng.randf() * TAU)
		if posmod(index + roundi(side), 3) != 0:
			var base := at + Vector3(rng.randf_range(-1.0, 1.0), height, 0)
			var stone := BoxMesh.new()
			stone.size = Vector3.ONE
			for tier in 3:
				var layer := float(tier)
				var taper := 1.0 - layer * 0.19
				_feature(chunk, stone, _temple_surface, base + Vector3.UP * (0.92 + layer * 1.61),
					Vector3(2.9 * taper, 1.62, 2.58 * taper))
				_feature(chunk, _roof, _roof_surface, base + Vector3.UP * (1.88 + layer * 1.61),
					Vector3(2.9 * taper, 1.35, 2.8 * taper), PI * 0.25)
		var far_x := side * rng.randf_range(32.0, 45.0)
		_feature(chunk, _rock, _mountain_surface, Vector3(far_x, -10.0, at.z - 13.0), Vector3(10, 9, 7.5), rng.randf() * TAU)
		for slot in 3:
			var plume := Vector3(side * (11.0 + slot * 12.0), -12.0 + rng.randf_range(-3.5, 1.0), at.z + slot * 4.0)
			_feature(chunk, _mist, _cloud_surface, plume, Vector3(14.0 + slot * 4.0, 1.50, 7.1))
			_feature(chunk, _mist, _cloud_surface, plume + Vector3(1.4, 0.79, -0.6), Vector3(8.8, 1.85, 5.7))

func _feature(parent: Node3D, mesh: Mesh, surface: Material, point: Vector3, extent: Vector3, angle := 0.0) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = surface
	instance.position = point
	instance.scale = extent
	instance.rotation.y = angle
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _surface(tint: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.84
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = glow
	return material
