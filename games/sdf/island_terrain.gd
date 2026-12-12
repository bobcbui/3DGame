extends RefCounted
## This island is a height field: the zero of d(x,y,z) = y - h(x,z)
## is known analytically. Sample it once, including the submerged shelf.
## Rendering, contact, plants, shoreline and both maps share the same grid.

const Ground := preload("res://games/sdf/island_ground.gdshader")
const HALF := 30.0
const CELLS := 240
const STEP := 2.0 * HALF / CELLS
const STRIDE := CELLS + 1
const COURT := Rect2(-7.3, -11.3, 14.6, 14.6)
const HOUSE := Rect2(-4.8, -11.25, 9.6, 7.4)
const GATE_Z := 3.1
const GATE_SIGN_OFFSET := Vector3(0, 2.84, 1.19)
const FOUNDATION := 2.10
const GATE_SILL := FOUNDATION + 0.755
const SEABED := -3.0

var seed_value: int
var sea_level := -0.08
var _shape := FastNoiseLite.new()
var _patch := FastNoiseLite.new()
var _heights := PackedFloat32Array()
var _normals := PackedVector3Array()
var _masks := PackedVector2Array()
var _paint := ShaderMaterial.new()

func _init(world_seed: int = ProjectSettings.get_setting("cultivation/world_seed", 108071)) -> void:
	seed_value = world_seed
	_shape.seed = seed_value
	_shape.frequency = 0.085
	_shape.fractal_octaves = 3
	_patch.seed = seed_value ^ 0x51AC
	_patch.frequency = 0.36
	_patch.fractal_octaves = 2
	_heights.resize(STRIDE * STRIDE)
	_normals.resize(_heights.size())
	_masks.resize(_heights.size())
	for row in STRIDE:
		var z := row * STEP - HALF
		for col in STRIDE:
			var x := col * STEP - HALF
			var i := row * STRIDE + col
			var trail := path_distance(x, z)
			var noise := _shape.get_noise_2d(x, z)
			var fine := _patch.get_noise_2d(x, z)
			_heights[i] = _elevation(x, z, trail, noise, fine)
			_masks[i] = Vector2(trail, 0.5 + noise * 0.48 + fine * 0.35)
	for row in STRIDE:
		for col in STRIDE:
			var i := row * STRIDE + col
			if col == 0 or row == 0 or col == CELLS or row == CELLS:
				_normals[i] = Vector3.UP
			else:
				_normals[i] = Vector3(_heights[i-1] - _heights[i+1], 2.0 * STEP,
						_heights[i-STRIDE] - _heights[i+STRIDE]).normalized()

static func courtyard_distance(x: float, z: float) -> float:
	var q := Vector2(absf(x), absf(z + 4.0)) - Vector2(7.6, 7.6)
	return q.max(Vector2.ZERO).length() + minf(0.0, maxf(q.x, q.y)) - 0.9

static func path_center(z: float) -> float:
	return 1.25 * sin((z - 12.0) * 0.57) * smoothstep(5.0, 9.2, z)

static func path_distance(x: float, z: float) -> float:
	var along := clampf(z, 3.2, 22.0)
	var dx := x - path_center(along)
	var slope := 0.71 * cos((along - 12.0) * 0.57) * smoothstep(5.0, 9.2, along)
	var width := 1.26 + 0.15 * cos(along * 0.81) + 0.31 * (1.0 - smoothstep(3.2, 6.5, along))
	return Vector2(dx / sqrt(1.0 + slope * slope), z - along).length() - width

static func _hill(x: float, z: float, rx: float, rz: float) -> float:
	return exp(-Vector2(x / rx, z / rz).length_squared())

func _elevation(x: float, z: float, trail: float, noise: float, fine: float) -> float:
	# Keep the irregular waterline and submerged shelf. Ease the dry beach
	# onto a broader contour so each inlet does not cut a gully up the hill.
	var coast := 23.8 - Vector2(x * 0.943, z).length()
	var windward := smoothstep(2.5, 10.0, absf(x))
	var bend := sin(x * 0.39 + z * 0.28) * 0.65
	var shore := coast + (noise * 3.9 + fine * 0.48 + bend) * windward
	if shore < -4.0: return SEABED
	var sand := sea_level + 0.22 * shore + 0.07 * fine
	var shelf := lerpf(SEABED, sand, smoothstep(-4.0, -0.25, shore))
	var inland := coast + (noise * 0.78 + bend) * windward
	var beach := lerpf(shelf, sea_level + 0.17 * inland, smoothstep(0.4, 4.8, shore))
	var high := FOUNDATION
	high += 0.35 * _hill(x + 8.7, z - 11.1, 6.8, 6.4)
	high += 0.44 * _hill(x - 11.0, z - 8.3, 6.2, 6.8)
	high += 0.34 * _hill(x + 12.8, z + 8.0, 7.4, 9.2)
	high += 0.22 * noise + 0.022 * fine + 0.06 * sin(x * 0.69 + z * 0.38)
	# A single rounded shoulder on either side instead of two narrow steps.
	var ledge := Vector2((x - 14.6) / 5.6, (z + 4.3) / 9.1).length()
	var spur := Vector2((x + 15.0) / 5.2, (z + 7.3) / 6.7).length()
	high += 0.52 * (1.0 - smoothstep(0.12, 1.35, minf(ledge, spur)))
	var rise := smoothstep(1.0, 11.6, inland) * smoothstep(0.4, 3.6, shore)
	var land := lerpf(beach, high, rise)
	land = lerpf(FOUNDATION, land, smoothstep(0.0, 4.6, courtyard_distance(x, z)))
	# A continuous cubic grade, level at the gate and tangent to the beach.
	var run := clampf((z - 3.4) / (23.8 - 3.4), 0.0, 1.0)
	var ramp := lerpf(GATE_SILL - 0.012, sea_level, run * run * (1.8 - 0.8 * run))
	ramp -= 0.055 * (1.0 - smoothstep(2.6, 3.2, z))
	var approach := (1.0 - smoothstep(-0.05, 4.2, trail)) * smoothstep(1.45, 3.07, z)
	approach *= 1.0 - smoothstep(22.0, 23.3, z)
	return lerpf(land, ramp, approach)

func build_surface(parent: Node3D) -> void:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	points.resize(_heights.size())
	indices.resize(6 * CELLS * CELLS)
	var j := 0
	for row in STRIDE:
		for col in STRIDE:
			var i := row * STRIDE + col
			points[i] = Vector3(col * STEP - HALF, _heights[i], row * STEP - HALF)
			if col == CELLS or row == CELLS: continue
			indices[j] = i
			indices[j+1] = i + 1
			indices[j+2] = i + STRIDE
			indices[j+3] = i + 1
			indices[j+4] = i + STRIDE + 1
			indices[j+5] = i + STRIDE
			j += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _masks
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := StaticBody3D.new()
	ground.name = "SDFIslandTerrainBody"
	parent.add_child(ground)
	var mesh := MeshInstance3D.new()
	mesh.name = "SDFIslandTerrain"
	mesh.mesh = surface
	_paint.shader = Ground
	_paint.set_shader_parameter("sea_level", sea_level)
	mesh.material_override = _paint
	ground.add_child(mesh)
	var collision := CollisionShape3D.new()
	collision.shape = surface.create_trimesh_shape()
	ground.add_child(collision)

func shade_clearings(clearings: Array[Vector3]) -> void:
	var shadows := PackedByteArray()
	shadows.resize(_heights.size())
	for disk in clearings:
		var center := (Vector2(disk.x, disk.y) + Vector2.ONE * HALF) / STEP
		var reach := maxf(disk.z * 2.0, 1.0) / STEP
		for row in range(maxi(0, floori(center.y - reach)), mini(STRIDE, ceili(center.y + reach) + 1)):
			for col in range(maxi(0, floori(center.x - reach)), mini(STRIDE, ceili(center.x + reach) + 1)):
				var d := center.distance_to(Vector2(col, row)) / reach
				var i := row * STRIDE + col
				shadows[i] = maxi(shadows[i], roundi(255.0 * (1.0 - smoothstep(0.29, 1.0, d))))
	var image := Image.create_from_data(STRIDE, STRIDE, false, Image.FORMAT_R8, shadows)
	_paint.set_shader_parameter("contact_map", ImageTexture.create_from_image(image))

## Row-major RF texture data for the surrounding lake's shallow-water mask.
func height_bytes() -> PackedByteArray:
	return _heights.to_byte_array()

func height_at(x: float, z: float) -> float:
	if absf(x) >= HALF or absf(z) >= HALF: return SEABED
	var u := (x + HALF) / STEP
	var v := (z + HALF) / STEP
	var i := floori(v) * STRIDE + floori(u)
	u -= floorf(u)
	v -= floorf(v)
	# Interpolate the very same diagonal as the collision triangles.
	if u + v <= 1.0:
		return _heights[i] * (1.0 - u - v) + _heights[i+1] * u + _heights[i+STRIDE] * v
	return _heights[i+STRIDE+1] * (u + v - 1.0) + _heights[i+1] * (1.0 - v) + _heights[i+STRIDE] * (1.0 - u)

func normal_at(x: float, z: float) -> Vector3:
	return _normals[clampi(roundi((z + HALF) / STEP), 0, CELLS) * STRIDE + clampi(roundi((x + HALF) / STEP), 0, CELLS)]

func meadow_at(x: float, z: float) -> float:
	return _masks[clampi(roundi((z + HALF) / STEP), 0, CELLS) * STRIDE + clampi(roundi((x + HALF) / STEP), 0, CELLS)].y
