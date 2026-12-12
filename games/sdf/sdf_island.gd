extends Node3D
## Compact, walkable SDF-built island. The field descriptions below are the
## source geometry for the land, water, paths, castle and furnishings.

signal progress_changed(percent: float, detail: String)

const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const Avatar := preload("res://games/sdf/hybrid_avatar.gd")

const STONE := Color("#8e9daa")
const LIGHT_STONE := Color("#c0b8a5")
const ROOF := Color("#5d718a")
const WOOD := Color("#755947")
const GOLD := Color("#d6ac68")

var base_height := 0.0
var gate_doors: Array[Dictionary] = []
var hall_doors: Array[Dictionary] = []
var people: Array[Dictionary] = []
var _residents: Array[Avatar] = []
var _gate_open := false
var _hall_open := false

func build(show_progress := true) -> void:
	_build_lighting()
	progress_changed.emit(8.0, "正在提取岛屿地形等值面")
	if show_progress:
		await get_tree().process_frame
	var ground_field := {"op": "island", "radius_x": 26.0, "radius_z": 25.0, "bottom": -3.0, "palette": "land"}
	var ground := _add_field(self, "SDFIslandTerrain", ground_field,
		AABB(Vector3(-27.5, -3.1, -26.5), Vector3(55.0, 14.5, 53.0)), 0.92, Color.WHITE, true)
	if ground != null:
		_add_concave_collision(ground, ground.mesh)
	progress_changed.emit(18.0, "正在生成环岛浅海")
	if show_progress:
		await get_tree().process_frame
	_add_field(self, "SDFSea", {"op": "plane", "normal": Vector3.UP, "height": -0.08, "palette": "water"},
		AABB(Vector3(-55, -0.6, -55), Vector3(110, 1.2, 110)), 2.0, Color.WHITE, false)
	progress_changed.emit(25.0, "正在生成城堡山路")
	if show_progress:
		await get_tree().process_frame
	# Use the road's visible surface for movement as well. Keep its collision
	# inside the terrain at the edges so it does not form a raised kerb.
	var road := _add_field(self, "SDFCastlePath", {
		"op": "road", "width": 2.2, "thickness": 0.38, "lift": -0.135, "palette": "stone",
		"color": Color("#d0bea0"),
		"points": [Vector2(0, 22), Vector2(-1.0, 18), Vector2(1.0, 15), Vector2(0.0, 12),
			Vector2(-1.4, 9.5), Vector2(0, 7.0), Vector2(0.0, 4.1)]
	}, AABB(Vector3(-3.4, -0.2, 3.5), Vector3(6.8, 8.0, 19.2)), 0.18, LIGHT_STONE, true)
	if road != null:
		_add_concave_collision(road, road.mesh)
	progress_changed.emit(48.0, "正在以 SDF 生成城堡石墙与屋顶")
	if show_progress:
		await get_tree().process_frame
	base_height = Mesher.island_height(0.0, -4.0)
	await _build_castle(show_progress)
	progress_changed.emit(69.0, "正在生成林木、礁石与庭院")
	if show_progress:
		await get_tree().process_frame
	await _build_landscape_props(show_progress)
	progress_changed.emit(84.0, "正在生成角色与城堡陈设")
	if show_progress:
		await get_tree().process_frame
	await _build_people_and_furnishings(show_progress)
	progress_changed.emit(95.0, "正在整理碰撞与互动入口")
	if show_progress:
		await get_tree().process_frame

func player_spawn() -> Vector3:
	return Vector3(0.0, Mesher.island_height(0.0, 18.0) + 0.18, 18.0)

func nearest_interaction(position: Vector3) -> Dictionary:
	var choices: Array[Dictionary] = [
		{"id": "gate", "name": "城堡外门", "position": Vector3(0, base_height, 3.15), "radius": 2.8},
		{"id": "hall", "name": "大厅", "position": Vector3(0, base_height, -3.85), "radius": 2.8},
		{"id": "bed", "name": "自己的房间", "position": Vector3(-2.6, base_height, -9.45), "radius": 1.8},
	]
	for person: Dictionary in people:
		choices.append({"id": "npc", "name": str(person.name), "title": str(person.title), "line": str(person.line),
			"position": person.position, "radius": 1.9})
	var best: Dictionary = {}
	var best_distance := INF
	for choice: Dictionary in choices:
		var d := Vector2(position.x - choice.position.x, position.z - choice.position.z).length()
		if d <= float(choice.radius) and d < best_distance:
			best = choice
			best_distance = d
	return best

func interact(target: Dictionary) -> String:
	var id := str(target.get("id", ""))
	if id == "gate":
		_gate_open = not _gate_open
		_animate_pair(gate_doors, _gate_open, 1.25)
		return "城堡外门已%s" % ("推开" if _gate_open else "合上")
	if id == "hall":
		_hall_open = not _hall_open
		_animate_pair(hall_doors, _hall_open, 1.38)
		return "大厅门已%s" % ("推开" if _hall_open else "关上")
	if id == "bed":
		return "这是你的房间 · 床铺、书桌和窗边都由 SDF 现场生成"
	if id == "npc":
		return "%s · %s：%s" % [str(target.name), str(target.title), str(target.line)]
	return "这里没有可交互的物件"

func _build_lighting() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#5d9ed1")
	sky_material.sky_horizon_color = Color("#c1e0eb")
	sky_material.ground_bottom_color = Color("#586d6b")
	sky_material.ground_horizon_color = Color("#c6d1c8")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d2dce3")
	environment.ambient_light_energy = 0.46
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment_node.environment = environment
	add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.name = "SDFSun"
	sun.rotation_degrees = Vector3(-41, -28, 0)
	sun.light_color = Color("#fff1dc")
	sun.light_energy = 0.36
	sun.shadow_enabled = true
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 50.0
	add_child(sun)
	# Keep the unlit side of a turning face readable without whitening light hair.
	var fill := DirectionalLight3D.new()
	fill.name = "SDFSkyFill"
	fill.rotation_degrees = Vector3(-17, 148, 0)
	fill.light_color = Color("#e5edff")
	fill.light_energy = 0.13
	fill.shadow_enabled = false
	add_child(fill)
	# A broad, warm sky bounce for the shaded side of characters. The shore
	# and white stone already receive enough fill from the environment.
	var bounce := DirectionalLight3D.new()
	bounce.name = "CharacterBounce"
	bounce.light_cull_mask = Avatar.CHARACTER_LAYER
	bounce.rotation_degrees = Vector3(-8, 162, 0)
	bounce.light_color = Color("#ffecda")
	bounce.light_energy = 0.32
	add_child(bounce)

func _build_castle(show_progress: bool) -> void:
	var castle_origin := Vector3(0, base_height, -4.0)
	var walls: Array = []
	var wall_y := 4.0
	var wall_height := 7.6
	var width := 15.0
	var depth := 15.0
	var thickness := 0.72
	walls.append(_box(Vector3(0, wall_y, -depth * 0.5), Vector3(width, wall_height, thickness), 0.11))
	walls.append(_box(Vector3(-width * 0.5, wall_y, 0), Vector3(thickness, wall_height, depth), 0.11))
	walls.append(_box(Vector3(width * 0.5, wall_y, 0), Vector3(thickness, wall_height, depth), 0.11))
	var gate_clear := 2.9
	var wing := (width - gate_clear) * 0.5
	walls.append(_box(Vector3(-(gate_clear + wing) * 0.5, wall_y, depth * 0.5), Vector3(wing, wall_height, thickness), 0.10))
	walls.append(_box(Vector3((gate_clear + wing) * 0.5, wall_y, depth * 0.5), Vector3(wing, wall_height, thickness), 0.10))
	walls.append(_box(Vector3(0, wall_y + wall_height * 0.49, depth * 0.5), Vector3(gate_clear + 0.4, 0.55, thickness), 0.10))
	walls.append(_box(Vector3(0, 0.48, 0), Vector3(width - 0.4, 0.55, depth - 0.4), 0.12))
	for z_side in [-1.0, 1.0]:
		if z_side < 0.0:
			walls.append({"op": "repeated_box", "offset": Vector3(0, 8.03, z_side * 7.25),
				"size": Vector3(0.55, 0.62, 0.90), "rounding": 0.08, "repeat_axis": "x",
				"repeat_count": 13, "repeat_spacing": 1.17,
				"bounds_size": Vector3(14.59, 0.62, 0.90)})
		else:
			for side_sign in [-1.0, 1.0]:
				walls.append({"op": "repeated_box", "offset": Vector3(side_sign * 4.68, 8.03, z_side * 7.25),
					"size": Vector3(0.55, 0.62, 0.90), "rounding": 0.08, "repeat_axis": "x",
					"repeat_count": 5, "repeat_spacing": 1.17,
					"bounds_size": Vector3(5.79, 0.62, 0.90)})
	for x_side in [-1.0, 1.0]:
		walls.append({"op": "repeated_box", "offset": Vector3(x_side * 7.25, 8.03, 0),
			"size": Vector3(0.90, 0.62, 0.55), "rounding": 0.08, "repeat_axis": "z",
			"repeat_count": 11, "repeat_spacing": 1.28,
			"bounds_size": Vector3(0.90, 0.62, 13.35)})
	var castle_field := {"op": "union", "children": walls, "palette": "stone", "color": STONE}
	var wall_mesh := _add_field(self, "SDFCastleCurtainWalls", castle_field,
		AABB(Vector3(-8.2, 0.0, -8.2), Vector3(16.4, 9.2, 16.4)), 0.30, STONE, true, castle_origin)
	if wall_mesh != null:
		_add_concave_collision(wall_mesh, wall_mesh.mesh)
	progress_changed.emit(53.0, "城堡石墙与垛口已完成，正在生成角楼")
	if show_progress:
		await get_tree().process_frame
	var towers := _add_field(self, "SDFCastleTowers", _tower_field(),
		AABB(Vector3(-9.4, 0.0, -9.4), Vector3(18.8, 12.2, 18.8)), 0.40, STONE, true, castle_origin)
	if towers != null:
		_add_concave_collision(towers, towers.mesh)
	progress_changed.emit(58.0, "正在铺设城堡庭院")
	if show_progress:
		await get_tree().process_frame
	var courtyard := _add_field(self, "SDFCourtyardFloor", _box(Vector3(0, 0.38, 0), Vector3(13.2, 0.35, 13.2), 0.12),
		AABB(Vector3(-7.0, 0.05, -7.0), Vector3(14.0, 0.85, 14.0)), 0.20, LIGHT_STONE, true, castle_origin)
	if courtyard != null:
		_add_concave_collision(courtyard, courtyard.mesh)
	await _build_hall(castle_origin, show_progress)
	_build_door_pair(gate_doors, "SDFCastleGate", Vector3(-1.45, base_height + 0.30, 3.10),
		Vector3(1.45, base_height + 0.30, 3.10), 1.45, 3.6, WOOD)
	_build_door_pair(hall_doors, "SDFHallDoors", Vector3(-1.0, base_height + 0.28, -3.85),
		Vector3(1.0, base_height + 0.28, -3.85), 1.0, 2.8, Color("#624535"))
	for x in [-7.1, 7.1]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, base_height + 5.8, 3.15)
		lamp.light_color = Color("#ffd59a")
		lamp.light_energy = 0.32
		lamp.omni_range = 5.0
		lamp.shadow_enabled = false
		add_child(lamp)
		_add_field(self, "SDFGateSconce", {"op": "rounded_box", "offset": Vector3(x, base_height + 5.6, 3.15),
			"size": Vector3(0.25, 0.56, 0.23), "rounding": 0.07, "palette": "stone", "color": GOLD},
			AABB(Vector3(x - 0.3, base_height + 5.25, 2.85), Vector3(0.6, 0.7, 0.6)), 0.07, GOLD, false)

func _build_hall(origin: Vector3, show_progress: bool) -> void:
	var walls: Array = []
	var half_w := 4.8
	var half_d := 3.7
	var h := 4.8
	var t := 0.46
	walls.append(_box(Vector3(0, h * 0.5, -half_d), Vector3(half_w * 2.0, h, t), 0.08))
	walls.append(_box(Vector3(-half_w, h * 0.5, 0), Vector3(t, h, half_d * 2.0), 0.08))
	walls.append(_box(Vector3(half_w, h * 0.5, 0), Vector3(t, h, half_d * 2.0), 0.08))
	walls.append(_box(Vector3(-(half_w + 1.05) * 0.5, h * 0.5, half_d), Vector3(half_w - 1.05, h, t), 0.08))
	walls.append(_box(Vector3((half_w + 1.05) * 0.5, h * 0.5, half_d), Vector3(half_w - 1.05, h, t), 0.08))
	var wall_mesh := _add_field(self, "SDFGreatHallWalls", {"op": "union", "children": walls, "palette": "stone", "color": LIGHT_STONE},
		AABB(Vector3(-5.3, 0, -4.15), Vector3(10.6, 5.4, 8.3)), 0.24, LIGHT_STONE, true, origin + Vector3(0, 0.36, -3.55))
	if wall_mesh != null:
		_add_concave_collision(wall_mesh, wall_mesh.mesh)
	progress_changed.emit(62.0, "正在搭建城堡大厅内部")
	if show_progress:
		await get_tree().process_frame
	var roof := _add_field(self, "SDFHallGableRoof", {"op": "gable", "offset": Vector3(0, 5.0, -3.55), "half_width": 5.55,
		"half_depth": 4.2, "rise": 2.35, "palette": "stone", "color": ROOF},
		AABB(Vector3(-5.8, 4.7, -8.0), Vector3(11.6, 3.0, 8.9)), 0.22, ROOF, true, origin)
	if roof != null:
		_add_concave_collision(roof, roof.mesh)
	progress_changed.emit(65.0, "正在修整大厅屋顶与房间地面")
	if show_progress:
		await get_tree().process_frame
	var floor_mesh := _add_field(self, "SDFHallFloor", _box(Vector3(0, 0.22, -3.55), Vector3(9.0, 0.34, 6.8), 0.12),
		AABB(Vector3(-4.8, 0.02, -7.2), Vector3(9.6, 0.7, 7.4)), 0.18, Color("#b39878"), true, origin)
	if floor_mesh != null:
		_add_concave_collision(floor_mesh, floor_mesh.mesh)
	# Interior furniture is also built from SDF box unions, with cloth and timber
	# distinguished by material color rather than imported textures.
	_add_field(self, "SDFBedroomBedFrame", {"op": "union", "palette": "stone", "color": WOOD, "children": [
		_box(Vector3(-2.7, 0.72, -5.45), Vector3(2.05, 0.34, 2.15), 0.12),
		_box(Vector3(-2.7, 1.02, -5.45), Vector3(2.0, 0.22, 2.08), 0.10),
		_box(Vector3(-2.7, 1.35, -6.35), Vector3(2.12, 0.88, 0.22), 0.08),
	]}, AABB(Vector3(-4.0, 0.3, -6.8), Vector3(2.8, 2.3, 2.8)), 0.12, WOOD, false, origin)
	_add_field(self, "SDFBedroomDesk", {"op": "union", "palette": "stone", "color": Color("#846b50"), "children": [
		_box(Vector3(2.7, 1.05, -5.5), Vector3(2.2, 0.18, 0.85), 0.08),
		_box(Vector3(1.85, 0.62, -5.5), Vector3(0.16, 0.82, 0.70), 0.05),
		_box(Vector3(3.55, 0.62, -5.5), Vector3(0.16, 0.82, 0.70), 0.05),
	]}, AABB(Vector3(1.5, 0.1, -6.1), Vector3(2.5, 1.5, 1.5)), 0.12, Color("#846b50"), false, origin)
	_add_field(self, "SDFHallTable", {"op": "union", "palette": "stone", "color": Color("#897256"), "children": [
		_box(Vector3(0.2, 1.00, -2.6), Vector3(2.5, 0.16, 0.82), 0.12),
		_box(Vector3(-0.75, 0.53, -2.6), Vector3(0.14, 0.88, 0.66), 0.06),
		_box(Vector3(1.15, 0.53, -2.6), Vector3(0.14, 0.88, 0.66), 0.06),
	]}, AABB(Vector3(-1.2, 0.2, -3.2), Vector3(2.9, 1.5, 1.4)), 0.12, Color("#897256"), false, origin)

func _build_landscape_props(show_progress: bool) -> void:
	var tree_field := {"op": "cylinder", "offset": Vector3(0, 1.35, 0), "radius": 0.25, "half_height": 1.35,
		"palette": "stone", "color": Color("#715343")}
	var tree_bounds := AABB(Vector3(-2.2, 0, -2.2), Vector3(4.4, 7.0, 4.4))
	var trunk := _add_field(self, "SDFWillowTrunk", tree_field, tree_bounds, 0.13, Color("#715343"), false)
	var crown_shape: Array = []
	for offset: Vector3 in [Vector3(-0.55, 3.1, 0), Vector3(0.48, 3.4, 0.12), Vector3(0, 3.85, -0.32), Vector3(0.1, 2.95, 0.45)]:
		crown_shape.append({"op": "ellipsoid", "offset": offset, "radii": Vector3(1.25, 1.18, 1.25)})
	var crown := _add_field(self, "SDFWillowCanopy", {"op": "union", "children": crown_shape, "palette": "leaves", "color": Color("#56966c")},
		AABB(Vector3(-2.0, 1.7, -2.0), Vector3(4.0, 4.6, 4.0)), 0.13, Color("#56966c"), false)
	if trunk != null and crown != null:
		trunk.visible = false
		crown.visible = false
		for tree_position: Vector3 in [Vector3(-10, 0, 4), Vector3(10, 0, 6), Vector3(-17, 0, -4), Vector3(18, 0, -8), Vector3(-12, 0, -16), Vector3(16, 0, 15)]:
			var h := Mesher.island_height(tree_position.x, tree_position.z)
			var yaw := float(int(absf(tree_position.x * 13.0 + tree_position.z * 9.0)) % 7) * 0.71
			var scale_factor := 0.78 + float(int(absf(tree_position.x * 7.0 + tree_position.z * 15.0)) % 5) * 0.09
			for template: MeshInstance3D in [trunk, crown]:
				var instance := MeshInstance3D.new()
				instance.mesh = template.mesh
				instance.material_override = template.material_override
				instance.position = Vector3(tree_position.x, h, tree_position.z)
				instance.rotation.y = yaw
				instance.scale = Vector3.ONE * scale_factor
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				add_child(instance)
		var tree_body := StaticBody3D.new()
		var trunk_collider := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.22
		capsule.height = 2.8
		trunk_collider.shape = capsule
		trunk_collider.position.y = 1.4
		tree_body.position = Vector3(-10, Mesher.island_height(-10, 4), 4)
		tree_body.add_child(trunk_collider)
		add_child(tree_body)
	progress_changed.emit(77.0, "岛屿树木已完成，正在生成岩石与海岸细节")
	if show_progress:
		await get_tree().process_frame
	var rock_shape := {"op": "smooth_union", "smoothness": 0.22, "palette": "stone", "color": Color("#8797a1"), "children": [
		{"op": "ellipsoid", "offset": Vector3(-0.34, 0.0, 0.0), "radii": Vector3(0.88, 0.52, 0.73)},
		{"op": "ellipsoid", "offset": Vector3(0.36, 0.11, -0.16), "radii": Vector3(0.72, 0.58, 0.67)},
		{"op": "ellipsoid", "offset": Vector3(0.03, 0.26, 0.32), "radii": Vector3(0.64, 0.50, 0.55)},
	]}
	var rock_template := _add_field(self, "SDFRockCluster", rock_shape,
		AABB(Vector3(-1.4, -0.4, -1.2), Vector3(2.8, 1.7, 2.7)), 0.12, Color("#8797a1"), false)
	if rock_template != null:
		rock_template.visible = false
		for rock_pos: Vector3 in [Vector3(-20, 0, 8), Vector3(21, 0, 5), Vector3(-19, 0, -12), Vector3(19, 0, -18), Vector3(8, 0, 21)]:
			var instance := MeshInstance3D.new()
			instance.mesh = rock_template.mesh
			instance.material_override = rock_template.material_override
			instance.position = Vector3(rock_pos.x, Mesher.island_height(rock_pos.x, rock_pos.z), rock_pos.z)
			instance.rotation.y = rock_pos.x * 0.13
			instance.scale = Vector3.ONE * (0.72 + absf(rock_pos.z) * 0.008)
			add_child(instance)

func _build_people_and_furnishings(show_progress: bool) -> void:
	var characters: Array[Dictionary] = [
		{"name": "埃德蒙", "title": "国王", "line": "城堡的门和庭院都可以亲手整理。", "position": Vector3(-4.5, base_height + 0.755, -2.6),
			"gender": "male", "skin_color": "#e6c8b0", "hair_color": "#75624c", "eye_color": "#6c7f8d", "outfit_color": "#4e617d", "body_height": 57.0},
		{"name": "伊莎贝拉", "title": "王后", "line": "欢迎回家，窗边能看到整座岛。", "position": Vector3(4.4, base_height + 0.755, -2.5),
			"gender": "female", "skin_color": "#f1d6c6", "hair_color": "#b58358", "eye_color": "#6886a7", "outfit_color": "#8a667e", "body_height": 52.0},
		{"name": "托马斯", "title": "管家", "line": "你的房间在大厅西侧，按 F 可以推门。", "position": Vector3(3.1, base_height + 0.755, -5.9),
			"gender": "male", "skin_color": "#edcfb3", "hair_color": "#554e49", "eye_color": "#786a59", "outfit_color": "#475552", "body_height": 54.0},
	]
	for index in characters.size():
		var person: Dictionary = characters[index]
		var avatar := Avatar.new()
		avatar.name = str(person.name)
		avatar.position = person.position
		avatar.rotation.y = atan2(person.position.x, person.position.z - 3.1)
		add_child(avatar)
		avatar.build(person)
		people.append(person)
		_residents.append(avatar)
		if show_progress and index < characters.size() - 1:
			progress_changed.emit(86.0 + float(index + 1) * 3.0, "正在生成城堡居民外观")
			await get_tree().process_frame

func animate_residents(delta: float) -> void:
	for resident: Avatar in _residents:
		resident.animate(delta)

func _build_door_pair(array: Array[Dictionary], prefix: String, left: Vector3, right: Vector3,
		leaf_width: float, leaf_height: float, tint: Color) -> void:
	for data: Dictionary in [{"name": prefix + "Left", "position": left, "hand": -1.0},
		{"name": prefix + "Right", "position": right, "hand": 1.0}]:
		var pivot := Node3D.new()
		pivot.name = str(data.name)
		pivot.position = data.position
		add_child(pivot)
		var field := {"op": "rounded_box", "offset": Vector3(float(data.hand) * leaf_width * 0.5,
			leaf_height * 0.5, 0), "size": Vector3(leaf_width, leaf_height, 0.28), "rounding": 0.05,
			"palette": "stone", "color": tint}
		var mesh := _add_field(pivot, "SDFDoorLeaf", field,
			AABB(Vector3(-0.08, -0.08, -0.20), Vector3(leaf_width + 0.16, leaf_height + 0.16, 0.40)), 0.07, tint, false)
		var body := StaticBody3D.new()
		body.name = "DoorCollision"
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(leaf_width, leaf_height, 0.3)
		collision.shape = box
		collision.position = Vector3(float(data.hand) * leaf_width * 0.5, leaf_height * 0.5, 0)
		body.add_child(collision)
		pivot.add_child(body)
		array.append({"pivot": pivot, "collision": collision, "hand": float(data.hand), "closed": 0.0, "open": -1.25 * float(data.hand)})

func _animate_pair(array: Array[Dictionary], opening: bool, angle: float) -> void:
	for door: Dictionary in array:
		var pivot := door.pivot as Node3D
		var collision := door.collision as CollisionShape3D
		collision.set_deferred("disabled", opening)
		var goal := angle * float(door.hand) * (-1.0 if opening else 0.0)
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(pivot, "rotation:y", goal, 0.72)

func _add_field(parent: Node3D, node_name: String, field: Dictionary, bounds: AABB, step: float,
		color: Color, collision: bool, origin := Vector3.ZERO) -> MeshInstance3D:
	field["color"] = field.get("color", color)
	var mesh := Mesher.build_mesh(field, bounds, step)
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var root: Node3D = parent
	if collision:
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		body.position = origin
		parent.add_child(body)
		root = body
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if collision else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = Vector3.ZERO if collision else origin
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.82
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = material
	root.add_child(instance)
	return instance

func _add_concave_collision(instance: MeshInstance3D, mesh: ArrayMesh) -> void:
	if instance == null or mesh == null:
		return
	var body := instance.get_parent() as StaticBody3D
	if body == null:
		return
	var faces := mesh.get_faces()
	if faces.is_empty():
		return
	var collision := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	collision.shape = shape
	body.add_child(collision)

func _box(origin: Vector3, size: Vector3, rounding: float) -> Dictionary:
	return {"op": "rounded_box", "offset": origin, "size": size, "rounding": rounding, "bounds_size": size}

func _tower_field() -> Dictionary:
	var parts: Array = []
	for x in [-7.25, 7.25]:
		for z in [-7.25, 7.25]:
			parts.append({"op": "cylinder", "offset": Vector3(x, 4.4, z), "radius": 1.16,
				"half_height": 4.65, "bounds_size": Vector3(2.32, 9.3, 2.32)})
			parts.append({"op": "ellipsoid", "offset": Vector3(x, 9.55, z), "radii": Vector3(1.0, 1.12, 1.0),
				"bounds_size": Vector3(2.0, 2.24, 2.0)})
			parts.append({"op": "ellipsoid", "offset": Vector3(x, 10.7, z), "radii": Vector3(0.58, 1.02, 0.58),
				"bounds_size": Vector3(1.16, 2.04, 1.16)})
	return {"op": "union", "children": parts, "palette": "stone", "color": STONE}
