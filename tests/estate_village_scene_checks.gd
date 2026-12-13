extends SceneTree

const Estate := preload("res://games/princess/princess_world.gd")
const Scene := preload("res://games/princess/estate_village_scene.gd")
const Threshold := preload("res://games/princess/estate_threshold.gd")

func _initialize() -> void:
	create_timer(15.0).timeout.connect(func(): quit(1))
	_verify.call_deferred()

func _verify() -> void:
	var world := Estate.new()
	root.add_child(world)
	world.lighting = Estate.Lighting.new()
	world.add_child(world.lighting)
	world.exterior_light = DirectionalLight3D.new()
	world.add_child(world.exterior_light)
	world.lighting.setup(Environment.new(), world.exterior_light, [])
	var plots: Array[Dictionary] = []
	var paths: Array[PackedVector2Array] = [PackedVector2Array([Vector2(-8, 15), Vector2(0, 15)]),
		PackedVector2Array([Vector2(0, 15), Vector2(100, 15)])]
	for home: Array in Scene.Plan.HOUSES:
		var center := Vector2(23 * plots.size(), 0)
		var yaw := .35 if plots.size() % 2 == 0 else -.45
		var offset := float(home[2]) * Scene.Plan.HOUSE_SCALE
		var direction := Vector2(sin(yaw), cos(yaw))
		plots.append({"center":center, "yaw":yaw, "half":home[1], "model":home[0]})
		paths.append(PackedVector2Array([center + direction * (15.0 / direction.y), center + direction * offset]))
	var addresses := PackedStringArray()
	for pass_index in 2:
		var chunk := Node3D.new()
		world.outside.add_child(chunk)
		Scene.build(world, chunk, {"name":"晴风村", "plots":plots, "paths":paths})
		var doors := get_nodes_in_group(Threshold.GROUP)
		assert(doors.size() == plots.size())
		for i in plots.size():
			var door := doors[i] as Threshold
			var pos := door.global_position
			assert(Vector2(pos.x, pos.z).distance_to(paths[i+2][-1]) < .001)
			assert(door.get_parent().find_children("*", "StaticBody3D", true, false).size() == 1)
			if pass_index == 0:
				addresses.append(door.address())
			else:
				assert(door.address() == addresses[i])
		assert(chunk.find_children("*", "Label3D", true, false).size() == 1)
		assert(world.lighting.lanterns.size() == plots.size() * 2)
		world.lighting.apply(21, Vector3.ZERO)
		chunk.free()
		assert(get_nodes_in_group(Threshold.GROUP).is_empty())
		assert(world.lighting.lanterns.is_empty())
	# A connector along the first facade must suppress its garden props.
	var crossed := Node3D.new()
	world.outside.add_child(crossed)
	var yaw: float = plots[0].yaw
	var lane := PackedVector2Array([Vector2(-9, 6).rotated(-yaw), Vector2(9, 6).rotated(-yaw)])
	Scene.build(world, crossed, {"plots":[plots[0]], "paths":[lane]})
	assert(crossed.get_child_count() == 1)
	crossed.free()
	world.free()
	print("ESTATE_VILLAGE_SCENE_OK 5 house types, doorstep alignment, reload and lamp lifetime")
	quit()
