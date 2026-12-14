extends SceneTree

const Stream := preload("res://games/princess/estate_stream.gd")
const MeshLayer := preload("res://games/princess/estate_voxel_mesh.gd")
const Voxels := MeshLayer.Voxels
const Geo := Stream.Survey

func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var vox := Voxels.new()
	vox.restore(456,{})
	var point := Vector3(-17.5,0.,-151.5)
	var top := vox.terrain_cell(point)
	var stone := top + Vector3i.DOWN*2
	assert(vox.at(top) == "soil" and vox.at(stone) == "stone")
	var minerals := {}
	for z in 10:
		for y in range(3,16): minerals[vox.at(top+Vector3i(0,-y,z))] = true
	assert(minerals.has("coal") and minerals.has("iron_ore"))
	assert(vox.dig(top+Vector3i.DOWN) == "soil")
	assert(not vox.settle(2.) and vox.at(top) == "soil")
	assert(vox.settle(.5) and vox.at(top) == "" and vox.at(top+Vector3i.DOWN) == "soil")
	vox.dig(stone+Vector3i.DOWN)
	assert(not vox.settle(8.) and vox.at(stone) == "stone")
	assert(vox.place(top,"wood"))
	assert(vox.place(top+Vector3i.UP,"plank"))
	assert(not vox.place(top,"brick"))
	assert(not vox.place(top+Vector3i.UP*5,"stone"))
	var copy := Voxels.new()
	copy.restore(456,JSON.parse_string(JSON.stringify(vox.data())))
	assert(copy.at(top)=="wood" and copy.at(top+Vector3i.UP)=="plank")
	assert(copy.at(stone+Vector3i.DOWN)=="")
	var stream := Stream.new()
	root.add_child(stream)
	var patch := MeshLayer.new(copy)
	stream.terrain_ready.connect(patch.rebuild)
	var key := Voxels.tile_key(top)
	stream.center = key
	stream.needs_floor[key] = true
	stream._load(key)
	await physics_frame
	await physics_frame
	var body: Node3D = stream.tiles[key]
	assert(body.has_node("Floor") and body.has_node("EstateBlocks"))
	var hit := _probe(body, point, top.y)
	assert(hit and absf(hit.position.y-top.y-2.) < .015)
	copy.dig(top+Vector3i.UP)
	copy.dig(top)
	patch.refresh(stream)
	await physics_frame
	await physics_frame
	hit = _probe(body,point,top.y)
	assert(hit and absf(hit.position.y-top.y) < .015)
	var neighbor := point+Vector3.RIGHT
	hit = _probe(body,neighbor,top.y)
	assert(hit and absf(hit.position.y-Geo.floor_at(Vector2(neighbor.x,neighbor.z))) < .02)
	copy.restore(456,{})
	patch.refresh(stream)
	await physics_frame
	assert(not body.has_node("EstateBlocks") and not body.has_meta(MeshLayer.BASE))
	stream.free()
	print("ESTATE_VOXELS_OK soil, stone, seams, placement, reload, terrain and collision")
	quit()


func _probe(body: Node3D, p: Vector3, y: float) -> Dictionary:
	return body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		p+Vector3.UP*(y+6.),p+Vector3.UP*(y-6.)))
