extends SceneTree

const ROOT := "res://games/cultivation/assets/models/"
var stage: String
var failure := false

func _initialize() -> void:
	stage = OS.get_cmdline_user_args()[0]
	var landscape := load(ROOT+"landscape.res") as MeshLibrary
	for slot in landscape.get_item_list():
		var title := landscape.get_item_name(slot)
		var model := read_mesh("field--"+title)
		if not model: quit(1); return
		var old := landscape.get_item_mesh(slot).surface_get_material(0)
		if title.begins_with("StoneCluster"):
			model.surface_set_material(0, old)
		landscape.set_item_mesh(slot, model)
	save_bank(landscape,ROOT+"landscape.res")
	if failure: quit(1); return
	print("TOY_BANKS_READY")
	quit()

func read_mesh(stem: String) -> ArrayMesh:
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	if doc.append_from_file(stage.path_join(stem+".glb"),state)!=OK:
		return null
	var scene := doc.generate_scene(state)
	var parts := scene.find_children("*","MeshInstance3D",true,false)
	if parts.size()!=1:
		scene.free()
		return null
	var mesh: ArrayMesh = parts[0].mesh
	var baker := ImporterMesh.new()
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		material.vertex_color_use_as_albedo = true
		baker.add_surface(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(i),[],{},material)
	baker.generate_lods(35,.2,[])
	scene.free()
	return baker.get_mesh()

func save_bank(bank: MeshLibrary,path: String) -> void:
	if ResourceSaver.save(bank,path,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Cannot save "+path)
		failure=true
