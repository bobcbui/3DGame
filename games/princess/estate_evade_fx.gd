extends MeshInstance3D
## A pair of curling wind strokes, two fine gold edges and ten leaves.
## All share one cached mesh. Only the age and the actual dash displacement
## change per frame, so a dodge cut short by a wall cannot outrun the player.
const WIND:=preload("res://games/princess/assets/estate_evade_wind.gdshader")
const LIFE:=.54
static var _mesh:ArrayMesh
var _player:Node3D
var _age:=0.
var _carry:=Vector3.ZERO

static func play(game,heading:Vector3) -> void:
	var forward:=heading.slide(Vector3.UP).normalized()
	if forward.is_zero_approx(): forward=Vector3.FORWARD
	if not _mesh: _mesh=_build()
	var view:=new()
	view.name="PerfectEvade"
	view._player=game.player
	view.mesh=_mesh
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin=3.6
	var paint:=ShaderMaterial.new()
	paint.shader=WIND
	view.material_override=paint
	var area:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	area.add_child(view)
	view.global_transform=Transform3D(Basis.looking_at(forward,Vector3.UP),game.player.global_position)

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE or not is_instance_valid(_player) or not _player.is_inside_tree():
		queue_free()
		return
	var offset:=_player.global_position-global_position
	if offset.length_squared()>36.:
		queue_free()
		return
	# The leading edge catches up to the dash, then the accents drift free.
	if _age<.20: _carry=global_basis.transposed()*offset
	material_override.set_shader_parameter("motion",Vector4(_carry.x,_carry.y,_carry.z,_age))

static func _strip(t:SurfaceTool,ray:Vector3,part:int,seed:float,steps:int,first:int) -> int:
	t.set_uv2(Vector2(part,seed))
	for j in steps+1:
		for side in [-1.,1.]:
			t.set_uv(Vector2(float(j)/steps,side))
			t.add_vertex(ray)
		if j==0: continue
		var n:=first+j*2
		for index in [n-2,n-1,n,n,n-1,n+1]: t.add_index(index)
	return first+(steps+1)*2

static func _build() -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=0
	for side in [-1.,1.]:
		n=_strip(t,Vector3.RIGHT*side,0,0.,24,n)
		n=_strip(t,Vector3.RIGHT*side,1,0.,18,n)
	for i in 10:
		var seed:=fposmod(.618034*i+.16,1.)
		var side:=1. if i%2==0 else -1.
		var ray:=Vector3(side*(.56+.63*seed),.12+.17*cos(i*2.2),.76*sin(i*1.89+.2))
		n=_strip(t,ray,2,seed,5,n)
	return t.commit()
