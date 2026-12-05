extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")
## Realm encounters and decorations for the independent maps.

const SITES := {
	"frost": {
		"title": "霁雪冰窟", "point": Vector2(-22, -15),
		"summary": "让开蓝色扑击路径，可引寒魄守灵撞碎冰柱，趁它失衡出招。全程避开扑击并开匣，可获得披风「踏雪无痕」。",
	},
	"thunder": {
		"title": "鸣岚雷台", "point": Vector2(20, -39),
		"summary": "雷仪在你站过的位置锁下雷印。半血后左右各多一道，预警出现就移出圆圈。",
	},
	"tide": {
		"title": "月汐水庭", "point": Vector2(-24, -39),
		"summary": "潮守向前分出三道扇形排列的窄潮线，半血后增至五道。走入潮线之间或绕向侧后方。",
	},
	"grove": {
		"title": "松籁藤庭", "point": Vector2(12, 12),
		"summary": "藤脉沿根灵脚下的环纹涌起。贴近根灵或退到圈外可躲，半血后留意两道藤环之间的空隙。",
	},
	"sand": {
		"title": "逆晷砂坛", "point": Vector2(-13, 22),
		"summary": "两条砂针交叉穿过你站过的位置，半血后增至三条。沿亮线之间的空隙撤离。",
	},
	"bell": {
		"title": "落钟回廊", "point": Vector2(-40, 6),
		"summary": "金圈收拢后会形成钟牢，被困时分两次按 F 内震。守灵还会放出两条并排钟波，半血后两道之间会多出一圈回响。",
	},
	"mirror": {
		"title": "映霁镜渊", "point": Vector2(40, 5),
		"summary": "镜池同时映出你脚下与对岸的落点。半血后镜间会贯穿一道细刃，留在泉池侧翼。",
	},
	"kiln": {
		"title": "赤壤烟窑", "point": Vector2(1, 43),
		"summary": "窑灵向正面喷火，脚下同时升温。半血后后方也有烟道，沿两侧绕开。",
	},
	"loom": {
		"title": "浮经星台", "point": Vector2(-9, -51),
		"summary": "四条星线围住你原来的位置。半血前格心安全，半血后格心也会爆发，从四角之间的空隙撤离。",
	},
	"pine_camp": {
		"title": "松岫劫营", "point": Vector2(-47, 22),
		"summary": "北侧木笼救符师可得一张替命符，南侧货车可追截劫货。每轮选一路。避开狼王锁定的火印，半血后还会喷出一条火线。",
	},
}

const CLEAR_REWARDS := {
	"frost": {"stones": 40, "xp": 48},
	"thunder": {"stones": 55, "xp": 68},
	"grove": {"stones": 65, "xp": 84},
	"tide": {"stones": 85, "xp": 110},
	"sand": {"stones": 60, "xp": 58},
	"bell": {"stones": 68, "xp": 72},
	"mirror": {"stones": 74, "xp": 78},
	"kiln": {"stones": 82, "xp": 92},
	"loom": {"stones": 110, "xp": 135},
	"pine_camp": {"stones": 55, "xp": 65},
}
const DEFEAT_STONES := 8
const DEFEAT_XP := 6

const LINEUPS := {
	"frost": [
		{"offset": Vector3(-3.4, 0, -0.7), "guardian": false, "display_name": "霜屑灵", "health": 54, "behavior": "frost"},
		{"offset": Vector3(3.4, 0, -1.3), "guardian": false, "display_name": "霜屑灵", "health": 54, "behavior": "frost"},
		{"offset": Vector3(0, 0, -4.2), "guardian": true, "display_name": "寒魄守灵", "health": 154, "behavior": "frost", "species": "wolf"},
	],
	"thunder": [
		{"offset": Vector3(-3.5, 0, -1.0), "guardian": false, "display_name": "引电灵", "health": 58, "behavior": "thunder"},
		{"offset": Vector3(3.5, 0, -1.0), "guardian": false, "display_name": "引电灵", "health": 58, "behavior": "thunder"},
		{"offset": Vector3(0, 0, -4.1), "guardian": true, "display_name": "紫宵雷仪", "health": 166, "behavior": "thunder"},
	],
	"tide": [
		{"offset": Vector3(-3.8, 0, -1.0), "guardian": false, "display_name": "回湾潮灵", "health": 64, "behavior": "tide"},
		{"offset": Vector3(3.8, 0, -1.7), "guardian": false, "display_name": "回湾潮灵", "health": 64, "behavior": "tide"},
		{"offset": Vector3(0, 0, -4.4), "guardian": true, "display_name": "皎月潮守", "health": 181, "behavior": "tide"},
	],
}

const NEW_ROSTERS := {
	"grove": [["藤芽团灵", 60], ["听松古根", 188]],
	"sand": [["砂砾守卫", 64], ["逆针晷灵", 194]],
	"bell": [["钟砂回声", 66], ["沉钟回灵", 203]],
	"mirror": [["镜面游灵", 68], ["镜魄守泉", 215]],
	"kiln": [["赤壤炉灵", 68], ["燃颅窑魂", 225]],
	"loom": [["抱梭星灵", 70], ["悬经星魄", 235]],
}

const PALETTES := {
	"frost": [Color("294954"), Color("487382"), Color("a5e9f0")],
	"thunder": [Color("383747"), Color("514563"), Color("daae67")],
	"tide": [Color("1f4549"), Color("35656c"), Color("7ed8be")],
	"grove": [Color("263d30"), Color("536648"), Color("a8d385")],
	"sand": [Color("463b30"), Color("896a4e"), Color("edcc83")],
	"bell": [Color("302635"), Color("765e5d"), Color("e1bd74")],
	"mirror": [Color("29404d"), Color("658190"), Color("c4e2f1")],
	"kiln": [Color("46302e"), Color("8b5043"), Color("fb9166")],
	"loom": [Color("252634"), Color("545177"), Color("b9baf5")],
}

static func lineup(realm_id: String) -> Array[Dictionary]:
	var actors: Array[Dictionary] = []
	if NEW_ROSTERS.has(realm_id):
		var roster: Array = NEW_ROSTERS[realm_id]
		for offset: Vector3 in [Vector3(-3.5, 0, -1.1), Vector3(3.5, 0, -1.1)]:
			actors.append(_roster_enemy(roster[0], realm_id, offset, false))
		actors.append(_roster_enemy(roster[1], realm_id, Vector3(0, 0, -4.35), true))
		return actors
	var source: Array = LINEUPS.get(realm_id, [])
	actors.assign(source.duplicate(true))
	return actors

static func _roster_enemy(entry: Array, behavior: String, offset: Vector3, guardian: bool) -> Dictionary:
	return {
		"offset": offset,
		"guardian": guardian,
		"display_name": entry[0],
		"health": entry[1],
		"behavior": behavior,
	}

static func decorate(parent: Node3D, realm_id: String, center: Vector3) -> Node3D:
	if not PALETTES.has(realm_id):
		return null
	var palette: Array = PALETTES[realm_id]
	var deck := _material(palette[0])
	var border := _material(palette[1])
	var light := _material(palette[2], true)
	var root := Node3D.new()
	root.position = center
	parent.add_child(root)
	# Cover the old sigils and preserve the return gate at the southern edge.
	_block(root, Vector3(0, 0.094, -0.38), Vector3(17.36, 0.018, 14.04), deck)
	_block(root, Vector3(0, 0.025, -7.1), Vector3(17.45, 0.11, 0.16), border)
	for side: float in [-1.0, 1.0]:
		_block(root, Vector3(side * 8.36, 0.12, -0.25), Vector3(0.075, 0.025, 13.16), light)

	match realm_id:
		"frost":
			_frost(root, border, light)
		"thunder":
			_thunder(root, border, light)
		"tide":
			_tide(root, border, light)
		"grove":
			_grove(root, border, light)
		"sand":
			_sand(root, border, light)
		"bell":
			_bell(root, border, light)
		"mirror":
			_mirror(root, border, light)
		"kiln":
			_kiln(root, border, light)
		"loom":
			_loom(root, border, light)
	return root

static func _frost(root: Node3D, stone: Material, light: Material) -> void:
	for radius: float in [1.6, 3.25, 4.9]:
		_ring(root, Vector3(0, 0.13, -0.72), radius, light, 6)
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.9, -1.8, 3.0]:
			var sprite := Vector3(side * 7.45, 0, z)
			_shard(root, sprite + Vector3.UP * 0.54, 1.08, 0.30, stone, side * 0.16)
			_shard(root, sprite + Vector3(-side * 0.34, 0.41, -0.23), 0.82, 0.14, light, -side * 0.33)
			_shard(root, sprite + Vector3(side * 0.23, 0.28, 0.25), 0.56, 0.18, stone, side * 0.35)

static func _thunder(root: Node3D, stone: Material, light: Material) -> void:
	var origin := Vector3(0, 0.13, -0.62)
	_ring(root, origin, 2.65, light, 12)
	_ring(root, origin, 4.05, light, 12)
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var line := _block(root, origin + direction * 4.76, Vector3(1.22, 0.025, 0.052), light)
		line.rotation.y = -angle
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.6, 2.8]:
			var foot := Vector3(side * 7.58, 0.10, z)
			_block(root, foot + Vector3.UP * 0.22, Vector3(0.96, 0.44, 0.96), stone)
			_block(root, foot + Vector3.UP * 1.10, Vector3(0.34, 1.92, 0.34), stone)
			_block(root, foot + Vector3.UP * 1.06, Vector3(0.42, 0.09, 0.42), light)
			_shard(root, foot + Vector3.UP * 2.17, 0.42, 0.20, light, 0.0)

static func _tide(root: Node3D, stone: Material, light: Material) -> void:
	for side: float in [-1.0, 1.0]:
		for inset: float in [5.12, 6.63, 7.88]:
			_block(root, Vector3(side * inset, 0.12, -0.50), Vector3(0.34, 0.02, 11.20), stone)
			_block(root, Vector3(side * inset, 0.14, -0.50), Vector3(0.044, 0.02, 11.20), light)
		for z: float in [-5.1, 0.0, 4.4]:
			var base := Vector3(side * 7.55, 0.18, z)
			var pedestal := CylinderMesh.new()
			pedestal.rings = 0
			pedestal.radial_segments = 24
			pedestal.top_radius = 0.27
			pedestal.bottom_radius = 0.46
			pedestal.height = 0.30
			_mesh(root, pedestal, stone, base)
			_ring(root, base + Vector3.UP * 0.18, 0.30, light, 16)
	for radius: float in [1.5, 3.0, 4.5]:
		_ring(root, Vector3(0, 0.13, -0.75), radius, light, 28)

static func _grove(root: Node3D, bark: Material, leaf: Material) -> void:
	for radius: float in [1.75, 3.25, 4.25, 5.80]:
		_ring(root, Vector3(0, 0.125, -0.75), radius, bark, 44)
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.8, -2.2, 2.1, 5.55]:
			var foot := Vector3(side * 7.8, 0.1, z)
			_shard(root, foot + Vector3.UP * 1.05, 2.1, 0.35, bark, side * 0.12)
			for branch: float in [-1.0, 1.0]:
				_shard(root, foot + Vector3(0.42 * branch, 0.78, 0.12), 1.25, 0.21, leaf, branch * 0.34)
			var bloom := SphereMesh.new()
			bloom.radial_segments = 20
			bloom.rings = 10
			bloom.radius = 0.42
			bloom.height = 0.44
			_mesh(root, bloom, leaf, foot + Vector3.UP * 1.56)
			_trace(root, foot - Vector3(side * 0.20, -0.05, 0.08),
				foot - Vector3(side * 1.85, -0.05, -0.35), 0.086, bark)

static func _sand(root: Node3D, sandstone: Material, gold: Material) -> void:
	var dial := Vector3(0, 0.125, -0.75)
	_ring(root, dial, 5.3, gold, 36)
	_ring(root, dial, 4.75, sandstone, 36)
	for i in 12:
		var direction := Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0))
		_trace(root, dial + direction * 4.20, dial + direction * 4.68, 0.055, gold)
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.5, -0.65, 4.45]:
			var pedestal := Vector3(side * 7.62, 0.14, z)
			_block(root, pedestal + Vector3.UP * 0.10, Vector3(0.9, 0.20, 0.8), sandstone)
			_shard(root, pedestal + Vector3.UP * 0.85, 1.55, 0.39, sandstone, 0.0)
			_ring(root, pedestal + Vector3.UP * 0.18, 0.54, gold, 12)

static func _bell(root: Node3D, bronze: Material, gold: Material) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.3, -1.1, 3.55]:
			var frame := Vector3(side * 7.48, 0.10, z)
			for leg: float in [-0.53, 0.53]:
				_block(root, frame + Vector3(0, 1.32, leg), Vector3(0.17, 2.64, 0.17), bronze)
			_block(root, frame + Vector3.UP * 2.68, Vector3(0.38, 0.15, 1.41), bronze)
			var cup := CylinderMesh.new()
			cup.rings = 0
			cup.radial_segments = 24
			cup.height = 0.71
			cup.bottom_radius = 0.46
			cup.top_radius = 0.22
			_mesh(root, cup, gold, frame + Vector3.UP * 1.86)
			_block(root, frame + Vector3.UP * 2.35, Vector3(0.06, 0.40, 0.06), bronze)
			_ring(root, frame + Vector3.UP * 0.06, 0.84, bronze, 22)
		_trace(root, Vector3(side * 6.48, 0.14, -6.42), Vector3(side * 6.48, 0.14, 5.95), 0.115, gold)

static func _mirror(root: Node3D, frame: Material, light: Material) -> void:
	var silver := _material(Color("9ac0d2"))
	silver.metallic = 0.43
	silver.roughness = 0.23
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.2, 0.0, 4.8]:
			var origin := Vector3(side * 7.82, 0.1, z)
			_block(root, origin + Vector3.UP * 0.19, Vector3(0.75, 0.38, 1.36), frame)
			_block(root, origin + Vector3.UP * 1.26, Vector3(0.14, 1.73, 1.42), frame)
			_block(root, origin + Vector3(-side * 0.09, 1.26, 0), Vector3(0.07, 1.47, 1.19), silver)
		_ring(root, Vector3(side * 4.3, 0.126, -0.75), 2.10, light, 40)
		_trace(root, Vector3(side * 1.8, 0.14, -6.56), Vector3(side * 1.8, 0.14, 5.91), 0.085, frame)

static func _kiln(root: Node3D, clay: Material, ember: Material) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-4.6, 1.8]:
			var hearth := Vector3(side * 7.64, 0.1, z)
			_block(root, hearth + Vector3.UP * 0.68, Vector3(1.32, 1.36, 1.38), clay)
			_block(root, hearth + Vector3(-side * 0.67, 0.51, 0), Vector3(0.05, 0.41, 0.76), ember)
			_shard(root, hearth + Vector3.UP * 1.65, 0.70, 0.26, clay, 0)
		for x: float in [5.92, 7.02]:
			_trace(root, Vector3(side * x, 0.13, -6.46), Vector3(side * x, 0.13, 5.82), 0.104, ember)
	_ring(root, Vector3(0, 0.125, -0.68), 3.40, clay, 36)

static func _loom(root: Node3D, stone: Material, light: Material) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.55, -0.20, 5.05]:
			var pedestal := Vector3(side * 8.01, 0.04, z)
			_block(root, pedestal + Vector3.UP * 0.20, Vector3(0.73, 0.4, 0.73), stone)
			_shard(root, pedestal + Vector3.UP * 0.94, 1.67, 0.24, stone, 0)
			_shard(root, pedestal + Vector3.UP * 2.03, 0.52, 0.18, light, 0)
		for x: float in [1.78, 3.56, 5.34, 7.12]:
			_trace(root, Vector3(side * x, 0.13, -6.52), Vector3(side * x, 0.13, 5.94), 0.056, stone)
	for z: float in [-6.52, -4.74, -2.96, -1.18, 0.60, 2.38, 4.16, 5.94]:
		_trace(root, Vector3(-7.12, 0.127, z), Vector3(7.12, 0.127, z), 0.056, stone)
	_ring(root, Vector3(0, 0.15, -0.68), 3.96, light, 8)

static func _trace(parent: Node3D, from: Vector3, to: Vector3, width: float, surface: Material) -> void:
	var stroke := _block(parent, (from + to) * 0.5, Vector3(width, 0.025, from.distance_to(to)), surface)
	var heading := to - from
	stroke.rotation.y = atan2(heading.x, heading.z)

static func _material(tint: Color, luminous := false) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.88
	if luminous:
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return surface

static func _mesh(parent: Node3D, shape: Mesh, surface: Material, position: Vector3) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.mesh = shape
	prop.material_override = surface
	prop.position = position
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(prop)
	return prop

static func _block(parent: Node3D, position: Vector3, size: Vector3, surface: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(size), surface, position)

static func _ring(parent: Node3D, position: Vector3, radius: float, surface: Material, sides: int) -> void:
	var shape := TorusMesh.new()
	shape.outer_radius = radius
	shape.inner_radius = radius - 0.05
	shape.rings = sides
	shape.ring_segments = 6
	_mesh(parent, shape, surface, position)

static func _shard(parent: Node3D, position: Vector3, height: float, radius: float, surface: Material, tilt: float) -> void:
	var shape := CylinderMesh.new()
	shape.rings = 0
	shape.top_radius = 0.025
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 5
	var crystal := _mesh(parent, shape, surface, position)
	crystal.rotation.z = tilt
