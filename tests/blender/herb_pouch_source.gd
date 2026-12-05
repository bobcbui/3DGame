extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
static var meshes: Dictionary[String, ArrayMesh] = {}

static func model(id: String) -> ArrayMesh:
	if meshes.has(id):
		return meshes[id]
	var colors := Wardrobe.item("backpack", id)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = colors[2]
	cloth.roughness = 0.92
	var trim := cloth.duplicate() as StandardMaterial3D
	trim.albedo_color = colors[3]
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("d6ad65")
	brass.metallic = 0.52
	brass.roughness = 0.48
	var canvas := SurfaceTool.new()
	var binding := SurfaceTool.new()
	var clasp := SurfaceTool.new()
	for tool: SurfaceTool in [canvas,binding,clasp]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_oval(canvas, Vector3.ZERO, Vector3(.087,.091,.052))
	_oval(binding, Vector3(0,.048,-.021), Vector3(.081,.046,.043))
	for side: float in [-1.,1.]:
		_oval(binding, Vector3(side*.045,.093,.006), Vector3(.009,.043,.010), side*.24)
		_oval(binding, Vector3(side*.020,-.013,-.051), Vector3(.009,.022,.004), -side*.57)
	_oval(clasp, Vector3(0,.028,-.063), Vector3(.010,.010,.005))
	for n in 6:
		var a := float(n)/5.0*PI
		_oval(clasp, Vector3(.062*cos(a),.048-.020*sin(a),-.053-.008*sin(a)), Vector3(.0028,.0028,.002))
	var mesh := ArrayMesh.new()
	canvas.set_material(cloth)
	binding.set_material(trim)
	clasp.set_material(brass)
	for tool: SurfaceTool in [canvas,binding,clasp]:
		tool.commit(mesh)
	meshes[id] = mesh
	return mesh

static func _oval(tool: SurfaceTool, center: Vector3, size: Vector3, tilt := 0.0) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	var pose := Basis(Vector3.BACK,tilt).scaled_local(size)
	tool.append_from(sphere,0,Transform3D(pose,center))
