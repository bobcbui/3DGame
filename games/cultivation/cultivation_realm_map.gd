extends Node3D
## The local realm map is mounted in its own World3D by the cultivation session.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Collision := preload("res://games/cultivation/cultivation_trial_collision.gd")
const BASE_PALETTE := [Color("424a43"), Color("617867"), Color("b3e2ba")]
const CAMP_PALETTE := [Color("4b3b2c"), Color("7f6248"), Color("f3b773")]

var realm_id := ""

func _ready() -> void:
	if realm_id==Data.Frontier.Waterworks.REALM:
		_build_light(Color("426163"),Color("a7d8cc"),false)
		return
	var camp := realm_id in [Data.PINE_CAMP, Data.PINE_PRACTICE]
	var region := Data.Frontier.by_id(realm_id)
	var skin: String = region.get("skin", realm_id)
	var palette: Array = Data.Realms.PALETTES.get(skin, CAMP_PALETTE if camp else BASE_PALETTE)
	var floor_color: Color = palette[0]
	var stone_color: Color = palette[1]
	var accent: Color = palette[2]
	_build_light(floor_color, accent, camp or realm_id == "practice")
	Collision.build(self, Data.TRIAL)
	_build_chamber(floor_color, stone_color, accent, camp)

func _build_light(floor_color: Color, accent: Color, outdoors: bool) -> void:
	var ambience := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = floor_color.lightened(0.25) if outdoors else floor_color.darkened(0.61)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccd4e3").lerp(accent, 0.15)
	env.ambient_light_energy = 0.69 if outdoors else 0.65
	env.fog_enabled = true
	env.fog_density = 0.016
	env.fog_light_color = env.background_color
	ambience.environment = env
	add_child(ambience)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53, -28, 0)
	sun.light_color = Color("ffeedc").lerp(accent, 0.16)
	sun.light_energy = 0.69
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.74
	sun.directional_shadow_max_distance = 29.0
	add_child(sun)

func _build_chamber(floor_color: Color, stone_color: Color, accent: Color, camp: bool) -> void:
	var floor := _paint(floor_color.lightened(0.16))
	var dark_stone := _paint(stone_color.darkened(0.54))
	var wall := _paint(stone_color.darkened(0.27))
	var stone := _paint(stone_color)
	var trim := _paint(accent.darkened(0.37))
	var light := _paint(accent, true)
	_box("RealmGround", Vector3(0, -0.58, 0), Vector3(94, 0.68, 94), dark_stone)
	_box("ArenaFloor", Collision.DECK_OFFSET, Collision.DECK_SIZE, floor)

	for side: float in [-1.0, 1.0]:
		_box("SideBoundary", Vector3(side * Collision.SIDE_WALL_X, 0.31, 0), Collision.SIDE_WALL, stone)
		_box("EndBoundary", Vector3(0, 0.31, side * Collision.END_WALL_Z), Collision.END_WALL, stone)
		_box("OuterWall", Vector3(side * 12.0, 2.37, 0), Vector3(0.74, 5.32, 23.6), wall, true)
		_box("OuterWall", Vector3(0, 2.37, side * 11.6), Vector3(23.6, 5.32, 0.74), wall, true)
		_box("OuterWallBase", Vector3(side * 11.63, 0.54, 0), Vector3(1.05, 1.48, 22.9), dark_stone)
		_box("OuterWallBase", Vector3(0, 0.54, side * 11.20), Vector3(22.9, 1.48, 1.05), dark_stone)
		_box("WallCornice", Vector3(side * 11.85, 4.95, 0), Vector3(1.02, 0.26, 23.6), dark_stone)
		_box("WallCornice", Vector3(0, 4.95, side * 11.45), Vector3(23.6, 0.26, 1.02), dark_stone)
		for z: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
			_column(Vector3(side * 10.84, 0, z), stone, dark_stone, light, camp)
		for x: float in [-8.1, -4.1, 4.1, 8.1]:
			_column(Vector3(x, 0, side * 10.40), stone, dark_stone, light, camp)
		_box("EdgeInlay", Vector3(side * 8.42, 0.025, 0), Vector3(0.035, 0.025, 14.85), trim)
		_box("EdgeInlay", Vector3(0, 0.025, side * 7.43), Vector3(16.85, 0.025, 0.035), trim)

	if realm_id in ["trial", "practice"]:
		for radius: float in [1.85, 3.6, 5.1]:
			_ring("PracticeInlay", Vector3.UP * 0.037, radius, 0.04, trim)
	_build_exit(dark_stone, stone, light)

func _column(point: Vector3, stone: Material, base: Material, light: Material, camp: bool) -> void:
	_box("WallFooting", point + Vector3.UP * 0.13, Vector3(1.05, 0.60, 1.05), base)
	var post := _box("ChamberColumn", point + Vector3.UP * 2.36, Vector3(0.60, 4.72, 0.60), stone)
	if camp:
		post.rotation.y = PI * 0.25
	_box("Capital", point + Vector3.UP * 4.62, Vector3(0.89, 0.36, 0.86), base)
	_box("SpiritLamp", point + Vector3.UP * 2.65, Vector3(0.68, 0.16, 0.68), light)

func _build_exit(dark_stone: Material, stone: Material, light: Material) -> void:
	var landing := Data.TRIAL_EXIT
	_ring("ReturnSeal", landing + Vector3.UP * 0.061, 0.73, 0.075, light)
	_ring("InnerReturnSeal", landing + Vector3.UP * 0.066, 0.47, 0.028, light)
	for side: float in [-1.0, 1.0]:
		var marker := landing + Vector3(side * 0.97, 0, 0.11)
		_box("ReturnPlinth", marker + Vector3.UP * 0.09, Vector3(0.47, 0.18, 0.44), dark_stone)
		_box("ExitPost", marker + Vector3.UP * 0.38, Vector3(0.25, 0.57, 0.28), stone)
		var rune := _box("ExitRune", marker + Vector3.UP * 0.72, Vector3(0.22, 0.22, 0.22), light)
		rune.rotation = Vector3(0.35, 0.56, PI * 0.25)

func _paint(tint: Color, luminous := false) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.91
	if luminous:
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return surface

func _box(label: String, point: Vector3, dimensions: Vector3, surface: Material, camera_collision := false) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	var instance := _mesh(label, point, box, surface)
	if camera_collision:
		instance.create_trimesh_collision()
	return instance

func _ring(label: String, point: Vector3, radius: float, width: float, surface: Material) -> void:
	var ring := TorusMesh.new()
	ring.outer_radius = radius
	ring.inner_radius = radius - width
	ring.rings = 48
	ring.ring_segments = 6
	_mesh(label, point, ring, surface).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _mesh(label: String, point: Vector3, mesh: Mesh, surface: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.material_override = surface
	instance.position = point
	add_child(instance, true)
	return instance
