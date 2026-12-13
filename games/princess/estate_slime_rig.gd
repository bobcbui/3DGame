extends "res://games/princess/estate_fauna_rig.gd"
## Keep the pivot at ground contact. Bell and crest share volume-preserving
## compression, and the crest follows through on the way down.
const Fauna := preload("res://games/princess/estate_fauna.gd")
const GEL := preload("res://games/princess/assets/fauna/slime.gdshader")
static var _gels: Dictionary = {}
var _model: Node3D
var _crown: MeshInstance3D
var _scale: float

func _init(model: Node3D, kind: int) -> void:
	super(model, kind)
	_model = model
	_scale = model.scale.y
	_crown = model.find_child("Crown",true,false) as MeshInstance3D
	var body := model.find_child("Body",true,false) as MeshInstance3D
	body.material_override = _gel(kind, false)
	_crown.material_override = _gel(kind, true)

static func _gel(kind: int, crest: bool) -> ShaderMaterial:
	var key := kind * 2 + int(crest)
	if not _gels.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = GEL
		paint.set_shader_parameter("family", kind - Fauna.DEW_SLIME)
		paint.set_shader_parameter("crown", crest)
		_gels[key] = paint
	return _gels[key]

func pose(phase: float, speed: float, casting: bool) -> void:
	var pulse := sin(phase)
	var pace := clampf(speed*.57, 0., 1.)
	var stretch := 1. + pulse * lerpf(.048, .154, pace)
	if casting:
		stretch = 1.12 if speed > .2 else .76 + .025*sin(phase*4.)
	var spread := 1./sqrt(stretch)
	_model.scale = Vector3(spread,stretch,spread)*_scale
	_crown.rotation.z = .085*sin(phase*.56)
	_crown.rotation.x = -.055 + (.072+.17*pace)*sin(phase-.92)

func hop(phase: float, speed: float) -> float:
	var arc := maxf(0.,sin(phase))
	return .165*_scale*arc*arc*clampf(speed*.57,0.,1.)
