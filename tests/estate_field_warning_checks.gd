extends SceneTree
## Only the attack patches and the survey heightfield from the downhill fight.
const Move:=preload("res://games/princess/estate_fauna_move.gd")
const Geo:=Move.Geo
const F:=Move.Fauna
const SPOT:=Vector2(-12.12,-888.94)
var peak_error:=0.
var triangles:=0

func _initialize() -> void:
	create_timer(15.,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func ground(p:Vector2) -> Vector3:
	return Vector3(p.x,Geo.floor_at(p),p.y)

func inspect_surface(move:Move) -> void:
	assert(move.mesh.get_surface_count()==1 and move.global_position==move.origin)
	var data:=move.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var radii:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	assert(vertices.size()>0 and vertices.size()==uv.size() and uv.size()==radii.size())
	var seen:={}
	for i in range(0,vertices.size(),3):
		var center:=Vector3.ZERO
		var a:=Vector2.ZERO
		for j in range(i,i+3):
			var p:=move.to_global(vertices[j])
			var anchor:=Vector2(p.x,p.z)-uv[j]
			if j==i: a=anchor
			assert(anchor.distance_to(a)<.001 and radii[i]==radii[j])
			center+=p/3.
		var area:=Vector4(a.x,a.y,radii[i].x,radii[i].y)
		var matched:=false
		for j in move.impacts.size():
			if area.distance_to(move.impacts[j])<.001:
				matched=true
				seen[j]=true
		assert(matched)
		var error:=absf(center.y-Geo.floor_at(Vector2(center.x,center.z)))
		peak_error=maxf(peak_error,error)
		assert(error<.001)
		triangles+=1
	if move.move==F.Move.DASH:
		assert(seen.size()==1 and seen.has(2))
		var stride:Vector2=move.material_override.get_shader_parameter("dash_step")
		# A capsule would fill the notch between two disks and overstate reach.
		var flank:=stride.normalized().orthogonal()
		var mid:=Vector2(move.impacts[2].x,move.impacts[2].y)
		var r:=move.impacts[2].z
		for i in range(-2,3):
			var p:=mid+stride*i+flank*(r-.03)
			assert(move.covers(ground(p)))
			if i<2: assert(not move.covers(ground(p+stride*.5)))
	else:
		assert(seen.size()==move.impacts.size())

func run() -> void:
	Geo.generate_world(2013534544)
	var from:=ground(SPOT)
	var aim:=ground(SPOT+Vector2(3.52,1.66))
	var moves:={}
	for kind in range(F.LEGACY_COUNT,F.SPECIES.size()):
		var move:=Move.new()
		root.add_child(move)
		move.configure(kind)
		moves[move.move]=true
		move.cast(from,aim,move.tier==F.Tier.BOSS,true,false)
		inspect_surface(move)
		var clock:=move.material_override as ShaderMaterial
		assert(clock and clock.get_shader_parameter("outdoors"))
		assert(clock.get_shader_parameter("target_y")==aim.y-from.y)
		assert(clock.get_shader_parameter("enraged")==move.angry)
		assert(clock.get_shader_parameter("progress")==0.)
		var actor:={"warmup":move.windup,"in_vault":false}
		for i in range(1,4):
			assert(move.step(actor,aim,true,move.windup*.25)==0)
			assert(is_equal_approx(clock.get_shader_parameter("progress"),.25*i))
		assert(move.visible)
		move.step(actor,aim,false,.01)
		assert(not move.visible)
		if move.move in [F.Move.RING,F.Move.TIDE]:
			assert(not move.covers(from) and move.covers(aim))
			assert(not move.covers(aim+Vector3.UP*3.61))
			move.cast(from,from,false,false,false)
			assert(move.impacts[0].w==0. and move.covers(from))
			assert(move.material_override==clock and clock.get_shader_parameter("progress")==0.)
			inspect_surface(move)
		move.free()
	assert(moves.size()==F.Move.size())
	print("ESTATE_FIELD_WARNING_OK attacks=",moves.size()," triangles=",triangles," max_floor_error=",peak_error)
	quit()
