extends MeshInstance3D
## The light follows the lamp through the upward stroke, then leaves the
## hand. A dodge or a weapon swap cannot drag a released trail sideways.
const Paint:=preload("res://games/princess/assets/estate_star_rise.gdshader")
const Pose:=preload("res://scripts/character_combat_motion.gd")
const LAMP:=Vector3.UP*.945
const LIFE:=.78
static var _shape:ArrayMesh
var _lamp:Node3D
var _age:=0.

static func cast(game,weapon:Node3D,heading:Vector3) -> void:
	if not is_instance_valid(weapon) or not weapon.get_child_count(): return
	if weapon==game.weapon_view and game._camera_in_first_person: return
	var lamp:=weapon.get_child(0) as Node3D
	if not lamp or not lamp.is_visible_in_tree(): return
	if not _shape:
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var first:=0
		# One batch. Trails and sparks share an elapsed time, in seconds.
		for i in 25:
			var ribbon:=i<3
			var cuts:=26 if ribbon else 1
			tool.set_uv2(Vector2(0. if ribbon else (2. if i==24 else 1.),i/3. if ribbon else fposmod(i*.618034,1.)))
			for k in cuts+1:
				for edge:float in [-1.,1.]:
					tool.set_uv(Vector2(float(k)/cuts,edge))
					tool.add_vertex(Vector3.ZERO)
				if k>0:
					for index:int in [first-2,first-1,first,first,first-1,first+1]: tool.add_index(index)
				first+=2
		_shape=tool.commit()
	var view:=new()
	view.name="StarRise"
	view._lamp=lamp
	view.mesh=_shape
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	paint.render_priority=11
	paint.set_shader_parameter("heading",heading)
	paint.set_shader_parameter("release_at",Pose.STAR_PEAK)
	view.material_override=paint
	view.custom_aabb=AABB(Vector3(-3.,-1.,-3.),Vector3(6.,8.,6.))
	var field:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	field.add_child(view)
	view.global_position=lamp.to_global(LAMP)

func _process(delta:float) -> void:
	if _age<Pose.STAR_PEAK and is_instance_valid(_lamp) and _lamp.is_visible_in_tree():
		global_position=_lamp.to_global(LAMP)
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	material_override.set_shader_parameter("age",_age)
