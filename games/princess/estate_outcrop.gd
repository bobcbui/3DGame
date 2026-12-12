extends RefCounted
## Metre-scale ledges. Isolated stacks keep a clear passage at the surveyed
## centre. River cliffs instead need a solid lip behind the falling water.

const Models := preload("res://engine/geometry/model_pipeline.gd")
enum Form { RIDGE, STACKS, FALL }
const BOUNDS := AABB(Vector3(-11.6,-4,-5.6), Vector3(23.2,16,11.2))
static var _eroded: Dictionary[Form,Mesh] = {}

static func _stratum(x: float, z: float, width: float, depth: float, top: float,
		skew: float, tilt: float, rounding: float) -> Dictionary:
	return {"op":"rounded_box", "size":Vector3(width,top+2,depth),
		"offset":Vector3(x,(top-2)*.5,z), "rotation_y":skew, "rotation_z":tilt,
		"rounding":rounding}

static func field(form: Form) -> Dictionary:
	var pieces: Array
	match form:
		Form.FALL:
			pieces = [
				_stratum(0,-.93,10.2,5.5,9.1,.01,.02,.58),
				_stratum(-5.4,.13,4.05,5.6,10.2,-.25,.15,.73),
				_stratum(5.46,.05,4.74,5.54,7.25,.23,-.22,.64),
				_stratum(-7.6,.82,4.34,5.3,5.63,-.44,-.15,.69),
				_stratum(7.8,1.38,3.86,4.79,3.78,.24,.19,.46)]
		Form.STACKS:
			pieces = [
				_stratum(-5.22,-.55,3.24,4.41,9.81,.35,-.13,.86),
				_stratum(-7.10,.01,2.51,4.88,6.15,-.15,-.27,.54),
				_stratum(-5.46,1.41,4.27,2.34,3.72,-.42,.23,.72),
				_stratum(5.19,.25,4.28,4.81,6.64,.23,.18,.97),
				_stratum(7.04,-.38,4.07,5.01,3.49,-.29,.21,.53),
				_stratum(4.19,1.60,3.02,2.77,2.61,.52,-.16,.54)]
		_:
			pieces = [
				_stratum(-4.98,-.81,4.86,4.16,5.87,-.40,-.24,.82),
				_stratum(-6.56,.32,4.03,4.55,3.65,.28,-.29,.58),
				_stratum(-4.20,1.0,3.28,3.20,2.20,.41,.14,.48),
				_stratum(6.05,-.90,4.61,5.49,7.57,.21,.27,.69),
				_stratum(4.75,1.34,4.31,3.04,3.78,-.20,-.17,.50),
				_stratum(7.67,.89,3.69,4.84,2.16,.64,.04,.47)]
	return {"op":"smooth_union", "smoothness":.38, "children":pieces}

static func mesh(models: Models, form: Form) -> Mesh:
	if _eroded.has(form): return _eroded[form]
	var source := models.resolve(field(form), BOUNDS, .39)
	if form == Form.FALL: return source # The lip is the waterfall anchor.
	# Warp the isosurface once in local space, before creating the collision.
	# Equal seam vertices sample the same strata even on the CPU fallback.
	var data := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var noise := FastNoiseLite.new()
	noise.seed = 18647
	noise.frequency = .39
	noise.fractal_octaves = 3
	for index in vertices.size():
		var v := vertices[index]
		var band := noise.get_noise_3dv(v*Vector3(.76,2.0,.81))
		var crest := smoothstep(1.,10.,v.y)
		var ridge := sin(v.z*1.62+v.x*.49+v.y*.56)
		vertices[index] += normals[index]*(band*.47+ridge*.20) + Vector3(
			-signf(v.x)*crest*.73, crest*(ridge*.53+sin(v.x)*.55),crest*.35)
	data[Mesh.ARRAY_VERTEX] = vertices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_eroded[form] = result
	return result

static func stone(palette: Color, relief: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/princess/assets/estate_cave_stone.gdshader")
	paint.set_shader_parameter("stone_grain",preload("res://games/cultivation/assets/yunling_limestone.webp"))
	paint.set_shader_parameter("palette",palette)
	paint.set_shader_parameter("wall",relief)
	return paint

static func place(world, parent: Node3D, title: String, base: Vector3, yaw: float, size: float,
		color: Color, form := Form.RIDGE, relief := .52) -> Node3D:
	var group := Node3D.new()
	group.name = title
	group.position = base
	group.rotation.y = yaw
	group.scale = Vector3.ONE * size
	parent.add_child(group)
	var rock := mesh(world.models, form)
	var paint := stone(color,relief)
	paint.set_shader_parameter("outdoors", true)
	world.models.place(group, "Ledges", rock, paint, Vector3.ZERO, true)
	return group
