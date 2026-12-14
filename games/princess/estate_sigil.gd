extends MeshInstance3D
## The rim lives on the same triangles as the walking surface. Animate its
## paint in world metres so expansion never lifts the far side off a hill.
const Ground:=preload("res://games/princess/estate_cast_ground.gd")
const Paint:=preload("res://games/princess/assets/estate_sigil.gdshader")
const LIFE:=1.32
var _age:=0.

static func cast(game,center:Vector3,radius:float,tint:Color,delay:=0.) -> Ground.Patch:
	var seal:=new()
	seal.name="GroundSigil"
	var surface:=patch(game,center,radius)
	seal.mesh=surface
	seal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	paint.set_shader_parameter("accent",tint)
	seal.material_override=paint
	seal._age=-delay
	seal.visible=delay<=0.
	var area:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	area.add_child(seal)
	seal.global_position=center
	return surface

static func patch(game,center:Vector3,radius:float) -> Ground.Patch:
	return Ground.surface(game,center,radius) as Ground.Patch

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	if _age<0.: return
	if not visible: show()
	material_override.set_shader_parameter("phase",_age/LIFE)
