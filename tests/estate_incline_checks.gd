extends "res://tests/estate_ground_aim_checks.gd"
## A short isolated stretch of the same one-diagonal height field as the world.
const Combat:=preload("res://games/princess/princess_combat.gd")
const Seal:=preload("res://games/princess/estate_sigil.gd")
var grade:=.36
var crest:=false

func active() -> bool: return false
func skill(slot:int) -> Array: return Combat.weapon_skill(equipped,slot)

func ground(p:Vector2) -> Vector3:
	var rise:=8.-absf(p.y+8.) if crest else -p.y
	return BASE+Vector3(p.x,rise*grade+p.x*.08,p.y)

func slope() -> StaticBody3D:
	var faces:=PackedVector3Array()
	for z in range(-44,8,4):
		var a:=ground(Vector2(-32,z))
		var b:=ground(Vector2(32,z))
		var c:=ground(Vector2(-32,z+4))
		var d:=ground(Vector2(32,z+4))
		faces.append_array(PackedVector3Array([a,b,c,b,d,c]))
	var terrain:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var body:=ConcavePolygonShape3D.new()
	body.set_faces(faces)
	collision.shape=body
	terrain.add_child(collision)
	root.add_child(terrain)
	return terrain

func check_patch(patch:Mesh,center:Vector3,radius:float) -> void:
	var surface:=patch.surface_get_arrays(0)
	var index:PackedInt32Array=surface[Mesh.ARRAY_INDEX]
	var v:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=surface[Mesh.ARRAY_TEX_UV]
	var error:=0.
	for i in range(0,index.size(),3):
		var p:=(v[index[i]]+v[index[i+1]]+v[index[i+2]])/3.+center
		var expected:=ground(Vector2(p.x,p.z)).y+.12
		error=maxf(error,absf(p.y-expected))
		var q:=v[index[i]]
		assert(Vector2(q.x,q.z).distance_to(uv[index[i]]*radius)<.0002)
	assert(error<.001)
	print("GROUND triangles ",index.size()/3," max height error ",error)

func _run() -> void:
	create_timer(10.,true,false,true).timeout.connect(func():quit(1))
	combat=self
	dungeons=self
	estate=self
	outside=Node3D.new()
	root.add_child(outside)
	viewport=root.get_visible_rect()
	equipped=Combat.Weapon.BOW
	player.position=BASE
	root.add_child(player)
	root.add_child(camera)
	var eye:=BASE+Vector3.UP*Area.Ground.EYE
	for slope_y in [.36,-.36]:
		grade=slope_y
		var surface:=slope()
		await physics_frame
		await physics_frame
		var destination:=ground(Vector2(0,-11))
		camera.position=BASE+Vector3(.5,3.,3.8)
		camera.look_at(destination)
		var cursor:=camera.unproject_position(destination)
		for slot in [Combat.FAN_SLOT,11]:
			var lane:=Area.new()
			lane.setup(self,slot,KEY_5 if slot==Combat.FAN_SLOT else KEY_R,cursor)
			var end:=Area.path_end(self,eye,lane.heading,lane.reach)
			assert(absf(end.z+lane.reach)<.01 and absf(end.y-eye.y-grade*lane.reach)<.003)
			assert(lane.mesh.get_aabb().position.z< -lane.reach+.01)
			assert(lane.covers(destination))
			print("LANE ",slope_y," ",slot," depth ",-end.z," span ",lane.mesh.get_aabb().size)
			lane.free()
		var wall:=_wall(Vector3(0,grade*7.,-7.),Vector3(19.,12.,.25))
		await physics_frame
		await physics_frame
		var stopped:=Area.path_end(self,eye,Vector3.FORWARD,skill(11)[2])
		assert(absf(stopped.z+6.875)<.001)
		wall.free()
		surface.free()
	grade=.45
	crest=true
	var hill:=slope()
	await physics_frame
	await physics_frame
	var last:=Area.path_end(self,eye,Vector3.FORWARD,24.)
	assert(last.z< -8. and last.z> -12.)
	camera.position=BASE+Vector3(.5,7.,3.8)
	var spot:=ground(Vector2(.37,-7.32))
	camera.look_at(spot)
	equipped=Combat.Weapon.STAFF
	var area:=Area.new()
	area.setup(self,12,KEY_T,camera.unproject_position(spot))
	assert(area.allowed)
	var first:=area.mesh
	check_patch(first,area.global_position,area.width)
	var started:=Time.get_ticks_usec()
	for i in 80:
		var cursor:=spot+Vector3(.78*i/80.,.08*.78*i/80.,0.)
		area.cursor=camera.unproject_position(cursor)
		area.refresh(self)
		assert(area.mesh==first and absf(area.point.x-cursor.x)<.003)
		var shift:Vector2=area.material_override.get_shader_parameter("cursor_offset")
		assert(absf(area.global_position.x+shift.x*area.width-cursor.x)<.003)
	print("CAST_CURSOR_80 ",Time.get_ticks_usec()-started," us, one patch")
	area.cursor=camera.unproject_position(spot+Vector3(1.6,.128,0.))
	area.refresh(self)
	assert(area.mesh!=first and area.allowed)
	var mark:=area.point
	Seal.cast(self,mark,area.width,Color.CYAN,.15)
	var seal:=outside.get_node("GroundSigil") as Seal
	assert(not seal.visible)
	check_patch(seal.mesh,mark,area.width)
	area.free()
	for i in 15: await physics_frame
	assert(seal.visible and seal.global_position==mark)
	for i in 90: await physics_frame
	assert(not is_instance_valid(seal))
	hill.free()
	print("ESTATE_INCLINE_OK uphill, downhill, cross-slope, wall, ridge, cache, impact and cleanup")
	quit()
