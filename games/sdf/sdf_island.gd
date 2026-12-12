extends Node3D
## A walkable landmark in the estate lake. Lighting, water, the horizon and
## the day/night cycle belong to the surrounding world.

signal progress_changed(percent: float, detail: String)

const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const Terrain := preload("res://games/sdf/island_terrain.gd")
const Grove := preload("res://games/sdf/island_grove.gd")
const Meadow := preload("res://games/sdf/island_meadow.gd")
const Avatar := preload("res://games/sdf/hybrid_avatar.gd")

const Facade := preload("res://games/sdf/island_keep.gdshader")
enum Finish { RAMPART, TOWER, HALL, ROOF, DOOR, LANTERN }
const FINISHES := {
	"SDFCastleCurtainWalls": Finish.RAMPART,
	"SDFCastleTowers": Finish.TOWER,
	"SDFGreatHallWalls": Finish.HALL,
	"SDFHallGableRoof": Finish.ROOF,
	"SDFDoorLeaf": Finish.DOOR,
	"SDFGateSconce": Finish.LANTERN,
}
const STONE := Color("#8e9daa")
const LIGHT_STONE := Color("#c0b8a5")
const ROOF := Color("#5d718a")
const WOOD := Color("#755947")
const GOLD := Color("#d6ac68")

var base_height := Terrain.FOUNDATION
var terrain: Terrain
var grass: ShaderMaterial
var gate_doors: Array[Dictionary] = []
var hall_doors: Array[Dictionary] = []
var people: Array[Dictionary] = []
var _residents: Array[Avatar] = []
var _active := false
var _gate_open := false
var _hall_open := false

func build(field: Terrain, show_progress: bool) -> void:
	terrain = field
	progress_changed.emit(8.0, "正在生成云岚岛山坡与城堡小径")
	if show_progress: await get_tree().process_frame
	terrain.build_surface(self)
	progress_changed.emit(48.0, "正在以 SDF 生成城堡石墙与屋顶")
	if show_progress:
		await get_tree().process_frame
	await _build_castle(show_progress)
	progress_changed.emit(69.0, "正在生成林木、礁石与庭院")
	if show_progress:
		await get_tree().process_frame
	var clearings := Grove.populate(self, terrain)
	terrain.shade_clearings(clearings)
	progress_changed.emit(76.0, "正在铺设草甸与野花")
	if show_progress: await get_tree().process_frame
	grass = Meadow.populate(self, terrain, clearings)
	progress_changed.emit(84.0, "正在生成角色与城堡陈设")
	if show_progress:
		await get_tree().process_frame
	await _build_people_and_furnishings(show_progress)
	progress_changed.emit(95.0, "正在整理碰撞与互动入口")
	if show_progress:
		await get_tree().process_frame

func follow_player(delta: float, at: Vector3) -> void:
	var near := at.distance_squared_to(global_position) < 34.0 * 34.0
	if not near and not _active: return
	grass.set_shader_parameter("footsteps", at)
	for resident: Avatar in _residents:
		if near != _active: resident.visible = near
		if near: resident.animate(delta)
	_active = near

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
		return "这是你在云岚岛的房间，窗边可以看见湖畔城堡。"
	if id == "npc":
		return "%s · %s：%s" % [str(target.name), str(target.title), str(target.line)]
	return "这里没有可交互的物件"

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
	walls.append(_box(Vector3(0, 6.035, depth * 0.5), Vector3(gate_clear + 0.4, 3.53, thickness), 0.10))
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
	_build_door_pair(gate_doors, "SDFCastleGate", Vector3(-1.45, base_height + 0.73, 3.10),
		Vector3(1.45, base_height + 0.73, 3.10), 1.45, 3.6, WOOD)
	_build_door_pair(hall_doors, "SDFHallDoors", Vector3(-1.0, base_height + 0.73, -3.85),
		Vector3(1.0, base_height + 0.73, -3.85), 1.0, 2.8, Color("#624535"))
	for x in [-2.24, 2.24]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, base_height + 3.18, 4.36)
		lamp.light_color = Color("#ffd59a")
		lamp.light_energy = 0.32
		lamp.omni_range = 5.0
		lamp.shadow_enabled = false
		add_child(lamp)
		_add_field(self, "SDFGateSconce", {"op": "rounded_box", "offset": Vector3(x, base_height + 3.18, 4.02),
			"size": Vector3(0.25, 0.56, 0.23), "rounding": 0.07, "palette": "stone", "color": GOLD},
			AABB(Vector3(x - 0.3, base_height + 2.83, 3.72), Vector3(0.6, 0.7, 0.6)), 0.07, GOLD, false)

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

func _build_people_and_furnishings(show_progress: bool) -> void:
	var characters: Array[Dictionary] = [
		{"name": "埃德蒙", "title": "国王", "line": "沿着花径走到南岸，就能看见湖畔城堡。", "position": Vector3(-4.5, base_height + 0.755, -2.6),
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
		avatar.visible = false
		people.append(person)
		_residents.append(avatar)
		if show_progress and index < characters.size() - 1:
			progress_changed.emit(86.0 + float(index + 1) * 3.0, "正在生成城堡居民外观")
			await get_tree().process_frame

func _build_door_pair(array: Array[Dictionary], prefix: String, left: Vector3, right: Vector3,
		leaf_width: float, leaf_height: float, tint: Color) -> void:
	for data: Dictionary in [{"name": prefix + "Left", "position": left, "hand": -1.0},
		{"name": prefix + "Right", "position": right, "hand": 1.0}]:
		var pivot := Node3D.new()
		pivot.name = str(data.name)
		pivot.position = data.position
		add_child(pivot)
		var field := {"op": "rounded_box", "offset": Vector3(-float(data.hand) * leaf_width * 0.5,
			leaf_height * 0.5, 0), "size": Vector3(leaf_width, leaf_height, 0.28), "rounding": 0.05,
			"palette": "stone", "color": tint}
		_add_field(pivot, "SDFDoorLeaf", field,
			AABB(Vector3(minf(0, -float(data.hand) * leaf_width) - 0.08, -0.08, -0.20), Vector3(leaf_width + 0.16, leaf_height + 0.16, 0.40)), 0.07, tint, false)
		var body := StaticBody3D.new()
		body.name = "DoorCollision"
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(leaf_width, leaf_height, 0.3)
		collision.shape = box
		collision.position = Vector3(-float(data.hand) * leaf_width * 0.5, leaf_height * 0.5, 0)
		body.add_child(collision)
		pivot.add_child(body)
		array.append({"pivot": pivot, "collision": collision, "hand": float(data.hand)})

func _animate_pair(array: Array[Dictionary], opening: bool, angle: float) -> void:
	for door: Dictionary in array:
		var pivot := door.pivot as Node3D
		var collision := door.collision as CollisionShape3D
		collision.set_deferred("disabled", opening)
		var goal := angle * float(door.hand) * (-1.0 if opening else 0.0)
		if door.has("tween"): door.tween.kill()
		var tween := create_tween()
		door.tween = tween
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(pivot, "rotation:y", goal, 0.72)

func _add_field(parent: Node3D, node_name: String, field: Dictionary, bounds: AABB, step: float,
		color: Color, collision: bool, origin := Vector3.ZERO) -> MeshInstance3D:
	field["color"] = field.get("color", color)
	if FINISHES.has(node_name): field["palette"] = "solid"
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
	if FINISHES.has(node_name):
		var material := ShaderMaterial.new()
		material.shader = Facade
		material.set_shader_parameter("kind",FINISHES[node_name])
		if node_name == "SDFDoorLeaf":
			material.set_shader_parameter("leaf_size", Vector2(field.size.x, field.size.y))
		instance.material_override = material
	else:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.82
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
