extends SceneTree
## Verify the transition from skyline trees to playable groves without a GPU.
const Stream := preload("res://games/princess/estate_stream.gd")
const Field := Stream.Field

func _initialize() -> void:
	create_timer(45.0,true,false,true).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	var host := Node3D.new()
	root.add_child(host)
	var frames: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D(Basis.IDENTITY,Vector3(5,0,1))]
	for kind: String in ["oak","willow","pine","cedar","bush"]:
		Field.forest(host,kind,kind,frames,300.0)
		var near := host.get_node(kind) as MultiMeshInstance3D
		var far := host.get_node(kind+"Distant") as MultiMeshInstance3D
		assert(near.multimesh.instance_count==frames.size())
		assert(near.multimesh.mesh.get_surface_count()==(2 if kind=="bush" else 3))
		assert(far.multimesh.mesh.get_surface_count()==near.multimesh.mesh.get_surface_count()-1)
		assert(near.custom_aabb==far.custom_aabb and near.visibility_range_end==far.visibility_range_begin)
		assert(near.cast_shadow!=0 and far.cast_shadow==0)
		assert(near.multimesh.mesh==Field._mesh(kind,false,Vector3.ONE,0.0))
		assert(near.multimesh.mesh.surface_get_material(near.multimesh.mesh.get_surface_count()-1).get_shader_parameter("sprigs"))
		for i in frames.size():
			assert(near.multimesh.get_instance_transform(i)==far.multimesh.get_instance_transform(i))
	var cover := Field.cover_paint()
	host.set_meta(Field.COVER,cover)
	for model: int in [Field.Model.GRASS,Field.Model.FLOWERS]:
		Field.batch(host,model,frames)
		var plants := host.get_child(-1) as MultiMeshInstance3D
		assert(plants.material_override==cover and plants.multimesh.use_custom_data)
	var count := host.get_child_count()
	Field.understory(host,frames,Vector2.ZERO,func(_p): return false)
	assert(host.get_child_count()==count)
	host.free()
	var stream := Stream.new()
	root.add_child(stream)
	var total := 0
	for point in [Vector2(62,-770),Vector2(-339,-1477),Vector2(-23703,-9028),Vector2(1207,3376)]:
		var key := Stream.key_for(point)
		stream.plan(point+Vector2.RIGHT*Stream.TILE*4)
		stream._load(key)
		var tile: MeshInstance3D = stream.tiles[key]
		var skyline := tile.get_node("Decoration")
		assert(skyline.has_meta(Field.DISTANT))
		var distant := _trees(skyline,true)
		stream.plan(point+Vector2.RIGHT*Stream.TILE*2)
		assert(stream.queue.has(key))
		stream._load(key)
		var detail := tile.get_node("Decoration")
		assert(detail!=skyline and not detail.has_meta(Field.DISTANT))
		var trees := _trees(detail,false)
		for stamp in distant:
			assert(trees.has(stamp),"Missing tree after approach at %s" % point)
			total += 1
		stream.plan(point)
		stream._load(key)
		assert(tile.get_node("Decoration")==detail and tile.has_node("Floor"))
		stream.plan(point+Vector2.RIGHT*Stream.TILE*4)
		stream._load(key)
		assert(_trees(tile.get_node("Decoration"),true)==distant)
	assert(total>0)
	stream.free()
	print("ESTATE_FIELD_OK stable trees=",total)
	quit()

func _trees(group: Node, far: bool) -> Dictionary:
	var frames := {}
	for node: MultiMeshInstance3D in group.get_children():
		var mesh := node.multimesh.mesh
		if not mesh.resource_name.begins_with("Estate_") or mesh.resource_name.contains("bush"): continue
		if far!=mesh.resource_name.ends_with("_far"): continue
		for i in node.multimesh.instance_count:
			frames[node.multimesh.get_instance_transform(i)] = mesh.resource_name.get_slice("_",1)
	return frames
