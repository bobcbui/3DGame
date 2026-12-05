extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")

const FONT := preload("res://assets/ui_font.ttc")
const STONE := Color("4c6060")
const WOOD := Color("654d44")
const GOLD := Color("f2c786")
const VISIT := Color("b0e7d2")

static func build_seal(parent: Node3D, at: Vector3, noun: String, progress: int, total: int) -> Node3D:
	var marker := _anchor(parent, "ChapterSeal", at)
	var kind := _seal_kind(noun)
	var tint: Color = {
		"flame": Color("ffbd7d"), "chime": Color("edce8f"), "mirror": Color("a1e6f4"),
		"shuttle": Color("bee89a"), "wheel": Color("ffc897"), "thread": Color("ffa79a"),
		"ruler": Color("8cdec6"), "inscription": Color("d2b9f3"),
	}[kind]
	var stone := _paint(STONE)
	var trim := _paint(tint.darkened(0.34))
	var shine := _paint(tint, true)
	_ring(marker, 0.49, 0.54, 0.085, shine)
	_drum(marker, Vector3.UP * 0.045, 0.28, 0.34, 0.21, stone, 8)
	_drum(marker, Vector3.UP * 0.155, 0.25, 0.27, 0.035, trim, 8)
	var cue := _anchor(marker, "SealClue", Vector3.UP * 0.2)
	_build_clue(cue, kind, trim, shine)
	var index := clampi(progress + 1, 1, maxi(total, 1))
	_caption(marker, "%s  %d / %d" % [noun, index, maxi(total, 1)], 1.28, tint.lightened(0.23))
	return marker

static func build_hunt(parent: Node3D, at: Vector3, title: String) -> Node3D:
	var marker := _anchor(parent, "ChapterHunt", at)
	var timber := _paint(WOOD)
	var slate := _paint(STONE)
	var bronze := _paint(Color("a67b51"))
	var cloth := _paint(Color("865446"))
	var glow := _paint(GOLD, true)
	var mast := Vector3(-1.08, 0, -0.92)
	_drum(marker, mast + Vector3.UP * 0.12, 0.21, 0.31, 0.28, slate, 8)
	_drum(marker, mast + Vector3.UP * 1.05, 0.031, 0.058, 2.1, timber, 8)
	_box(marker, mast + Vector3(-0.29, 1.94, 0), Vector3(0.69, 0.048, 0.059), bronze)
	_pennant(marker, mast + Vector3(-0.61, 1.93, 0.018), cloth, glow)
	var hearth := Vector3(-0.05, 0, -0.67)
	_drum(marker, hearth + Vector3.UP * 0.08, 0.27, 0.32, 0.2, slate, 8)
	_drum(marker, hearth + Vector3.UP * 0.22, 0.30, 0.15, 0.20, bronze, 10)
	_flame(marker, hearth + Vector3.UP * 0.31, glow)
	for spot: Vector3 in [Vector3(0.76, 0, -0.89), Vector3(1.29, 0, -1.05)]:
		_box(marker, spot + Vector3.UP * 0.15, Vector3(0.44, 0.34, 0.40), timber)
		_box(marker, spot + Vector3.UP * 0.305, Vector3(0.41, 0.037, 0.45), slate)
		for side: float in [-1.0, 1.0]:
			_box(marker, spot + Vector3(side * 0.13, 0.16, 0.206), Vector3(0.040, 0.31, 0.019), bronze)
	_ring(marker, 0.52, 0.57, 0.075, glow)
	_caption(marker, title if not title.is_empty() else "巡查营地", 2.43, GOLD.lightened(0.23))
	return marker

static func build_visit_hint(parent: Node3D, at: Vector3, title: String) -> Node3D:
	var marker := _anchor(parent, "ChapterVisit", at)
	var glow := _paint(VISIT, true)
	_ring(marker, 0.29, 0.34, 0.094, glow)
	var pointer := _anchor(marker, "GuidePointer", Vector3.UP * 1.01)
	var diamond := _box(pointer, Vector3.ZERO, Vector3(0.26, 0.26, 0.26), glow)
	diamond.rotation_degrees = Vector3(36, 20, 45)
	_drum(pointer, Vector3.DOWN * 0.33, 0.12, 0.012, 0.25, glow, 4)
	_caption(marker, title if not title.is_empty() else "剧情线索", 1.69, VISIT.lightened(0.17))
	if pointer.is_inside_tree():
		var pulse := pointer.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(pointer, "position:y", 1.13, 0.8)
		pulse.tween_property(pointer, "position:y", 1.01, 0.8)
	return marker

static func _seal_kind(noun: String) -> String:
	var shapes := {"尺": "ruler", "灯匣": "flame", "磬": "chime", "桩": "mirror",
		"风门": "wheel", "结": "thread", "梭": "shuttle"}
	for suffix: String in shapes:
		if noun.ends_with(suffix):
			return shapes[suffix]
	return "inscription"

static func _build_clue(cue: Node3D, kind: String, trim: Material, shine: Material) -> void:
	match kind:
		"thread":
			_drum(cue, Vector3.UP * 0.2, 0.068, 0.078, 0.48, trim, 8)
			for index in range(5):
				_ring(cue, 0.092, 0.125, 0.115 + index * 0.046, shine)
			_box(cue, Vector3(0.11, 0.22, 0.04), Vector3(0.16, 0.095, 0.057), shine).rotation.z = 0.57
		"flame":
			_drum(cue, Vector3.UP * 0.084, 0.2, 0.13, 0.17, trim, 8)
			_flame(cue, Vector3.UP * 0.23, shine)
		"chime":
			_drum(cue, Vector3.UP * 0.24, 0.099, 0.175, 0.36, trim, 10)
			_ring(cue, 0.15, 0.185, 0.075, shine)
			_ring(cue, 0.038, 0.067, 0.43, shine).rotation.x = PI * 0.5
		"mirror":
			_drum(cue, Vector3.UP * 0.235, 0.087, 0.14, 0.43, trim, 6)
			var lens := _drum(cue, Vector3(0, 0.35, 0.087), 0.14, 0.14, 0.031, shine, 12)
			lens.rotation.x = PI * 0.5
			_drum(cue, Vector3.UP * 0.47, 0.015, 0.12, 0.15, shine, 6)
		"shuttle":
			var shuttle := _anchor(cue, "Shuttle", Vector3.UP * 0.26)
			shuttle.rotation.z = -0.66
			_drum(shuttle, Vector3.UP * 0.13, 0.012, 0.12, 0.27, trim, 4)
			_drum(shuttle, Vector3.DOWN * 0.13, 0.12, 0.012, 0.27, trim, 4)
			_box(shuttle, Vector3(0, 0, 0.088), Vector3(0.042, 0.26, 0.032), shine)
		"wheel":
			_box(cue, Vector3.UP * 0.15, Vector3(0.15, 0.3, 0.14), trim)
			var wheel := _ring(cue, 0.137, 0.192, 0.30, shine)
			wheel.rotation.x = PI * 0.5
			for angle in range(3):
				var blade := _box(cue, Vector3.UP * 0.3, Vector3(0.032, 0.34, 0.035), trim)
				blade.rotation.z = angle * TAU / 6.0
		"ruler":
			var shaft := _anchor(cue, "Gauge", Vector3.UP * 0.26)
			shaft.rotation.z = -0.24
			_box(shaft, Vector3.ZERO, Vector3(0.16, 0.53, 0.073), trim)
			for index in range(5):
				var length := 0.108 if index % 2 == 0 else 0.063
				_box(shaft, Vector3(0.061 - length / 2.0, 0.17 - index * 0.086, 0.04),
					Vector3(length, 0.025, 0.017), shine)
		_:
			_box(cue, Vector3.UP * 0.225, Vector3(0.27, 0.47, 0.09), trim)
			for index in range(3):
				_box(cue, Vector3(0.016, 0.31 - index * 0.077, 0.047), Vector3(0.16, 0.029, 0.015), shine)

static func _pennant(parent: Node3D, top_left: Vector3, cloth: StandardMaterial3D, thread: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector3.ZERO, Vector3(0.63, 0, 0), Vector3(0.565, -0.58, 0),
		Vector3(0.34, -0.47, 0), Vector3(0.11, -0.57, 0)]
	for index in [0, 1, 3, 1, 2, 3, 0, 3, 4]:
		surface.add_vertex(corners[index])
	surface.generate_normals()
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(parent, surface.commit(), top_left, cloth)
	var badge := _box(parent, top_left + Vector3(0.33, -0.208, 0.013), Vector3(0.12, 0.12, 0.033), thread)
	badge.rotation.z = PI * 0.25

static func _flame(parent: Node3D, at: Vector3, shine: Material) -> void:
	var center := _drum(parent, at + Vector3.UP * 0.128, 0.014, 0.113, 0.255, shine, 6)
	center.rotation.z = -0.15
	for side: float in [-1.0, 1.0]:
		var tongue := _drum(parent, at + Vector3(side * 0.08, 0.065, 0.021), 0.014, 0.066, 0.14, shine, 6)
		tongue.rotation.z = side * 0.22

static func _anchor(parent: Node3D, name: String, at: Vector3) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = name
	anchor.position = at
	parent.add_child(anchor)
	return anchor

static func _caption(parent: Node3D, text: String, height: float, tint: Color) -> void:
	var label := CultivationNearbyCaption.new()
	label.name = "ObjectiveLabel"
	label.font = FONT
	label.text = text
	label.font_size = 36
	label.pixel_size = 0.006
	label.outline_size = 7
	label.modulate = tint
	label.position.y = height
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)

static func _paint(color: Color, unlit := false) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.91
	if unlit:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint

static func _ring(parent: Node3D, inner: float, outer: float, y: float, paint: Material) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 24
	torus.ring_segments = 6
	var instance := _mesh(parent, torus, Vector3.UP * y, paint)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance

static func _drum(parent: Node3D, at: Vector3, top: float, bottom: float,
		height: float, paint: Material, sides: int) -> MeshInstance3D:
	var drum := CylinderMesh.new()
	drum.rings = 0
	drum.top_radius = top
	drum.bottom_radius = bottom
	drum.height = height
	drum.radial_segments = sides
	return _mesh(parent, drum, at, paint)

static func _box(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(size), at, paint)

static func _mesh(parent: Node3D, geometry: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = paint
	instance.position = at
	parent.add_child(instance)
	return instance
