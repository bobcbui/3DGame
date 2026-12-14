extends SceneTree

const Timber := preload("res://games/princess/estate_timber.gd")
const Estate := preload("res://games/princess/princess_world.gd")
const Field := Timber.Field
var estate := Estate.new()
var construction
var timber := Timber.new()


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func(): quit(1))
	_check.call_deferred()


func _aim(at: Vector3) -> Dictionary:
	return timber.target(at+Vector3(0,1.2,2.5), Vector3.FORWARD, 3.1)


func _stand(distant: bool) -> Node3D:
	var tile := Node3D.new()
	tile.position = Vector3(-256,0,-768)
	estate.outside.add_child(tile)
	if distant: tile.set_meta(Field.DISTANT,true)
	var frames: Array[Transform3D] = []
	for x in [3.,9.,15.]: frames.append(Transform3D(Basis.IDENTITY,Vector3(x,6,7)))
	Field.forest(tile,"Wood","oak",frames,750.)
	return tile


func _check() -> void:
	root.add_child(estate)
	Estate.Geo.generate_world(79483)
	timber.setup(self,{})
	for pos: Vector2 in [Vector2(-137,182),Vector2(-142,180),Vector2(-120,182),Vector2(-115,179)]:
		assert(not _aim(estate.ground(pos)).is_empty())
	var base := Vector3(-247,6,-761)
	var tile := _stand(false)
	var hit := _aim(base)
	assert(hit.position == base and absf(hit.t-2.5)<.01)
	assert(timber.rooted(Vector2(base.x,base.z)))
	assert(timber.target(base+Vector3(0,1,3),Vector3.BACK,5.).is_empty())
	assert(timber.target(base+Vector3(0,1,3),Vector3.FORWARD,2.5).is_empty())
	assert(not timber.plant(base))
	var drops := timber.fell(hit.id)
	assert(drops.wood > 0 and drops.sapling in [0,1] and drops.fruit in [0,1])
	assert(timber.fell(hit.id).is_empty() and _aim(base).is_empty())
	assert(not timber.rooted(Vector2(base.x,base.z)))
	assert(tile.get_child_count() == 2)
	for layer: MultiMeshInstance3D in tile.get_children():
		assert(layer.multimesh.visible_instance_count == 2)
		# The headless rendering stub returns identity for all transforms.
		if DisplayServer.get_name()!="headless": assert(layer.multimesh.get_instance_transform(1).origin.x == 15.)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(timber.data()))
	var adjacent := base+Vector3(6,0,0)
	assert(not _aim(adjacent).is_empty())
	tile.free()
	assert(_aim(adjacent).is_empty())
	tile = _stand(true)
	assert(tile.get_child_count() == 1 and tile.get_child(0).multimesh.visible_instance_count == 2)
	tile.free()
	tile = _stand(false)
	assert(_aim(base).is_empty() and not _aim(adjacent).is_empty())
	timber.restore({})
	assert(_aim(base).id == hit.id)
	for layer: MultiMeshInstance3D in tile.get_children():
		assert(layer.multimesh.visible_instance_count == 3)
		if DisplayServer.get_name()!="headless": assert(layer.multimesh.get_instance_transform(1).origin.x == 9.)
	timber.restore(saved)
	assert(_aim(base).is_empty())
	assert(not timber.plant(estate.ground(Estate.Geo.DRINK)))
	assert(not timber.plant(estate.ground(Estate.Geo.HUNT_ROAD[2])))
	assert(not timber.plant(estate.ground(Estate.Geo.CASTLE_ISLAND)))
	var garden := estate.ground(Vector2(-55,-725))
	assert(timber.plant(garden))
	assert(not timber.plant(garden+Vector3(1,0,0)))
	assert(_aim(garden).is_empty())
	var planted: Dictionary = JSON.parse_string(JSON.stringify(timber.data()))
	timber.restore(saved)
	timber.restore(planted)
	assert(_aim(garden).is_empty())
	timber.step(Timber.GROW_SECONDS+.1)
	var grown := _aim(garden)
	assert(not grown.is_empty() and timber.fell(grown.id).wood > 0)
	assert(_aim(garden).is_empty() and timber.data().planted.is_empty())
	assert(timber.data().removed == saved.removed)
	tile.free()
	timber.restore({"removed":0, "planted":{"invalid":[null,"wrong",{}]}})
	assert(timber.data().removed.is_empty() and timber.data().planted.is_empty())
	var stream := Estate.Stream.new()
	estate.outside.add_child(stream)
	var point := Vector2(-339,-1477)
	var key := stream.key_for(point)
	stream.plan(point+Vector2.RIGHT*stream.TILE*4)
	stream._load(key)
	var trunk := ""
	for id: String in timber._trees:
		if timber._trees[id].base.z < -1000.:
			trunk = id
			break
	assert(not trunk.is_empty())
	stream.plan(point)
	stream._load(key)
	assert(timber.fell(trunk).wood > 0)
	stream.plan(point+Vector2.RIGHT*stream.TILE*4)
	stream._load(key)
	assert(timber._trees.has(trunk) and timber.fell(trunk).is_empty())
	stream.free()
	assert(not timber._trees.has(trunk))
	await create_timer(.86).timeout
	assert(estate.outside.find_child("FallingTree*",false,false) == null)
	estate.free()
	print("ESTATE_TIMBER_OK gate orchard, full tree removal, both LODs, chunk reload, rollback, growth, harvesting")
	quit()
