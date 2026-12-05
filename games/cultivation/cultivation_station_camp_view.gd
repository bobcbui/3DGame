extends RefCounted

const FONT := preload("res://assets/ui_font.ttc")
const FieldModels := preload("res://games/cultivation/cultivation_field_models.gd")
const AMBER := Color("ffd29b")
const JADE := Color("a6e2c4")
const CLOTH_COLORS := {
	"road_wolf": Color("a76858"), "thunder": Color("8a79b1"), "grove": Color("659674"),
	"tide": Color("5b9aa5"), "frost": Color("8aaac1"), "sand": Color("b68c5c"),
	"bell": Color("9d7856"), "mirror": Color("709caf"), "kiln": Color("bd6e53"),
	"loom": Color("a578a4"),
}

enum State { IDLE, ORDERED, CLEARED }

static var _frame: ArrayMesh
static var _supplies: ArrayMesh
static var _cloth: ArrayMesh
static var _lamp: BoxMesh
static var _cube := BoxMesh.new()
static var _wood: StandardMaterial3D
static var _iron: StandardMaterial3D
static var _ordered_glow: StandardMaterial3D
static var _cleared_glow: StandardMaterial3D
static var _cloth_materials: Dictionary = {}
static var _idle_glows: Dictionary = {}

static func build(parent: Node3D, ground: Vector3, title: String, behavior: String) -> Node3D:
	_prepare_meshes()
	if not _cloth_materials.has(behavior):
		var color: Color = CLOTH_COLORS.get(behavior, Color("839486"))
		_cloth_materials[behavior] = _paint(color)
		_idle_glows[behavior] = _paint(color.lightened(0.15), true)
	var rig := Node3D.new()
	rig.name = "StationCamp"
	rig.position = ground
	parent.add_child(rig)
	_mesh(rig, _frame, Vector3.ZERO, _wood, 84.0)
	_mesh(rig, _supplies, Vector3.ZERO, _iron, 43.0)
	_mesh(rig, _cloth, Vector3.ZERO, _cloth_materials[behavior], 84.0)
	var variant := posmod(behavior.hash(), FieldModels.VARIANTS)
	var crate := FieldModels.place(rig, FieldModels.Model.CRATE, Vector3(1.22, -0.06, -1.0),
		Vector3(0.50, 0.62, 0.47), -0.10, variant)
	crate.visibility_range_end = 43.0
	crate.visibility_range_end_margin = 2.0
	crate = FieldModels.place(rig, FieldModels.Model.CRATE, Vector3(1.71, -0.055, -0.63),
		Vector3(0.36, 0.34, 0.36), 0.19, variant + 1)
	crate.visibility_range_end = 43.0
	crate.visibility_range_end_margin = 2.0
	var lamp := _mesh(rig, _lamp, Vector3(0.61, 1.69, -0.74), _idle_glows[behavior], 84.0)
	lamp.name = "Signal"
	lamp.rotation.z = PI * 0.25
	var sign := CultivationNearbyCaption.new()
	sign.name = "Sign"
	sign.font = FONT
	sign.text = title
	sign.font_size = 40
	sign.pixel_size = 0.0067
	sign.outline_size = 7
	sign.modulate = Color("efe4d0")
	sign.position = Vector3(-0.14, 2.80, -0.85)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.visibility_range_end = 37.0
	sign.visibility_range_end_margin = 2.0
	rig.add_child(sign)
	rig.set_meta("camp_title", title)
	rig.set_meta("camp_behavior", behavior)
	rig.set_meta("visual_state", State.IDLE)
	return rig

static func sync(rig: Node3D, active_order: bool, defeated: int) -> void:
	if not is_instance_valid(rig):
		return
	var state := State.IDLE
	if defeated > 0:
		state = State.CLEARED
	elif active_order:
		state = State.ORDERED
	if rig.get_meta("visual_state") == state:
		return
	var sign := rig.get_node("Sign") as Label3D
	var lamp := rig.get_node("Signal") as MeshInstance3D
	var title: String = rig.get_meta("camp_title")
	match state:
		State.CLEARED:
			sign.text = "%s · 已肃清" % title
			sign.modulate = JADE
			lamp.material_override = _cleared_glow
		State.ORDERED:
			sign.text = "%s · 执令目标" % title
			sign.modulate = AMBER
			lamp.material_override = _ordered_glow
		_:
			sign.text = title
			sign.modulate = Color("efe4d0")
			lamp.material_override = _idle_glows[rig.get_meta("camp_behavior")]
	rig.set_meta("visual_state", state)

static func _prepare_meshes() -> void:
	if _frame != null:
		return
	_wood = _paint(Color("6f5547"))
	_iron = _paint(Color("484c4d"))
	_ordered_glow = _paint(AMBER, true)
	_cleared_glow = _paint(JADE.darkened(0.10), true)
	_lamp = BoxMesh.new()
	_lamp.size = Vector3(0.19, 0.19, 0.19)
	var timber := SurfaceTool.new()
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two uprights and a sloping rail make a recognizable profile from the trail.
	_box(timber, Vector3(-1.25, 1.08, -0.89), Vector3(0.16, 2.34, 0.17), 0.06)
	_box(timber, Vector3(0.70, 1.13, -0.89), Vector3(0.16, 2.61, 0.16), -0.05)
	_box(timber, Vector3(-0.25, 2.32, -0.86), Vector3(2.54, 0.16, 0.20), 0.11)
	_box(timber, Vector3(-0.97, 1.98, -0.90), Vector3(0.12, 0.75, 0.11), -0.84)
	_box(timber, Vector3(0.42, 2.03, -0.89), Vector3(0.12, 0.78, 0.11), 0.80)
	_box(timber, Vector3(0.29, 0.13, -1.43), Vector3(1.10, 0.22, 0.36))
	_box(timber, Vector3(0.26, 0.29, -1.53), Vector3(1.06, 0.12, 0.16))
	_frame = timber.commit()
	var fasteners := SurfaceTool.new()
	fasteners.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-1.19, 0.64]:
		_box(fasteners, Vector3(x, 0.07, -0.89), Vector3(0.29, 0.29, 0.27))
		_box(fasteners, Vector3(x, 2.07, -0.87), Vector3(0.25, 0.074, 0.24), 0.11)
	_box(fasteners, Vector3(0.61, 1.94, -0.74), Vector3(0.052, 0.38, 0.059))
	_box(fasteners, Vector3(0.61, 1.52, -0.74), Vector3(0.25, 0.081, 0.25))
	_supplies = fasteners.commit()
	var banner := SurfaceTool.new()
	banner.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The two cloth sections hang apart so they are distinct from the expedition pennant.
	_box(banner, Vector3(-0.59, 1.92, -0.73), Vector3(0.94, 0.53, 0.052), 0.11)
	_box(banner, Vector3(-0.76, 1.56, -0.73), Vector3(0.23, 0.29, 0.052), 0.11)
	_box(banner, Vector3(-0.38, 1.61, -0.73), Vector3(0.25, 0.25, 0.052), 0.11)
	_cloth = banner.commit()

static func _box(surface: SurfaceTool, at: Vector3, size: Vector3, roll := 0.0) -> void:
	var basis := Basis(Vector3.BACK, roll).scaled_local(size)
	surface.append_from(_cube, 0, Transform3D(basis, at))

static func _mesh(parent: Node3D, geometry: Mesh, at: Vector3, paint: Material, distance: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = paint
	part.position = at
	part.visibility_range_end = distance
	part.visibility_range_end_margin = 2.0
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _paint(color: Color, unlit := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	if unlit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
