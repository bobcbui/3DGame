extends SceneTree
## All placed tree forms share the island palette without mutating the source GLBs.
const Trees := preload("res://games/princess/estate_landmark.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Field := preload("res://games/cultivation/cultivation_field_models.gd")

func _initialize() -> void:
	create_timer(45.0,true,false,true).timeout.connect(func(): quit(1))
	_check.call_deferred()

func _check() -> void:
	var forest := Node3D.new()
	root.add_child(forest)
	for key: String in Trees.TREES:
		var path := "res://games/princess/assets/%s.glb"%key
		if key=="maple": path = "res://games/defense/assets/models/maple.glb"
		if key=="yunling_cherry": path = "res://games/cultivation/assets/models/yunling_cherry.glb"
		var scene := load(path) as PackedScene
		var raw := scene.instantiate() as Node3D
		var base := _part(raw).mesh
		var original: Array[Material] = []
		for i in base.get_surface_count(): original.append(base.surface_get_material(i))
		var tree := Trees.place(forest,scene,Vector3(1,0,-2),.31,1.15)
		var mesh := _part(tree).mesh
		assert(mesh.get_aabb().is_equal_approx(base.get_aabb()))
		assert(mesh.get_surface_count()==base.get_surface_count())
		assert(Trees.place(forest,scene,Vector3.ZERO).is_inside_tree())
		assert(_part(forest.get_child(-1)).mesh==mesh)
		var shaded := 0
		for i in mesh.get_surface_count():
			assert(base.surface_get_material(i)==original[i])
			var mat := mesh.surface_get_material(i)
			if mat==original[i]: continue
			var title := original[i].resource_name.to_lower()
			if title.contains("petal"):
				assert(mat is BaseMaterial3D and mat.albedo_color==original[i].albedo_color)
				assert(mat.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER)
				continue
			for keep in ["bark","snow","walnut","cedar plank","furrows"]:
				assert(not title.contains(keep),title)
			assert(mat is ShaderMaterial and mat.shader==Trees.Grove.Leaves)
			shaded+=1
		assert(shaded>0 or key in ["maple","yunling_cherry"],key)
		if key in Trees.FRINGE:
			var tips := tree.find_child("LeafTips*",true,false) as MultiMeshInstance3D
			assert(tips!=null and tips.visibility_range_end>0 and tips.visibility_range_end<=35.0,key)
			assert(tips.material_override.get_shader_parameter("sprigs"))
			assert(tips.multimesh.mesh.get_aabb().size.y>0)
		var group := Node3D.new()
		forest.add_child(group)
		var frames: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D(Basis.IDENTITY,Vector3(3,0,3))]
		Kit._batch(self,group,scene,"Stand",frames,300.0)
		var batch := group.get_node("Stand") as MultiMeshInstance3D
		assert(batch.multimesh.mesh==mesh and batch.multimesh.instance_count==2)
		assert(batch.visibility_range_end==300.0)
		raw.free()
	forest.free()
	print("ESTATE_LANDMARK_OK ",Trees.TREES.size()," trees and shrubs")
	quit()

func _part(model: Node3D) -> MeshInstance3D:
	if model is MeshInstance3D: return model
	return model.find_children("*","MeshInstance3D",true,false)[0]
