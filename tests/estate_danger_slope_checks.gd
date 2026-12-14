extends SceneTree
## Isolate the downhill replay. The wolf has spherical reach, while the
## parasol projects a vertical cylinder onto the same blade-covered slope.
const Ring:=preload("res://games/princess/estate_strike_radius.gd")
const Beast:=preload("res://games/princess/princess_wildling.gd")
const Paint:=preload("res://games/princess/assets/estate_danger.gdshader")
const Survey:=preload("res://games/princess/estate_survey.gd")
const Meadow:=preload("res://games/princess/estate_meadow.gd")
const RADIUS:=3.05
const SPOT:=Vector2(-12.12,-888.94)
const PLAYER:=Vector2(-9.98,-888.56)
const VIEWS:=[Vector2(PI,.56),Vector2(PI,.30),Vector2(0.,.275),Vector2(1.4,.30)]
var camera:=Camera3D.new()
var view:=SubViewport.new()
var meadow:=Meadow.new()
var points:=PackedVector3Array()

func _initialize() -> void:
	_run.call_deferred()

static func _at(p:Vector2) -> Vector3:
	return Vector3(p.x,Survey.floor_at(p),p.y)

func _terrain() -> void:
	# Just 49 walking cells. Deliberately fill both layers of grass to the
	# maximum, including where the stream would thin them beside a path.
	var faces:=PackedVector3Array()
	var count:=0
	for row in range(-3,4):
		for col in range(-3,4):
			var cell:=Vector2i((SPOT/Survey.CELL).floor())+Vector2i(col,row)
			var p:=Vector2(cell)*Survey.CELL
			var a:=_at(p)
			var b:=_at(p+Vector2.RIGHT*Survey.CELL)
			var c:=_at(p+Vector2.DOWN*Survey.CELL)
			var d:=_at(p+Vector2.ONE*Survey.CELL)
			faces.append_array(PackedVector3Array([a,b,c,b,d,c]))
			var center:=(b+c)*.5
			var frame:=Transform3D(Basis(Vector3.UP,posmod(hash(cell),4)*PI*.5),center)
			var height:=Color(a.y-center.y,b.y-center.y,c.y-center.y,d.y-center.y)
			for batch in [meadow.multimesh,meadow._detail.multimesh]:
				meadow._set_patch(batch,count,frame,height,Color.WHITE)
			count+=1
	for batch in [meadow.multimesh,meadow._detail.multimesh]:
		batch.visible_instance_count=count
	meadow._paint.set_shader_parameter("footsteps",PLAYER)
	view.add_child(meadow)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=faces
	var ground:=MeshInstance3D.new()
	ground.mesh=ArrayMesh.new()
	ground.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("608c45")
	ground.material_override=mat
	view.add_child(ground)
	ground.create_trimesh_collision()

func _boundary() -> void:
	var at:=_at(SPOT)
	for i in 180:
		var v:=Vector2.RIGHT.rotated(TAU*i/180.)
		var lo:=0.
		var hi:=RADIUS
		for j in 14:
			var mid:=(lo+hi)*.5
			if at.distance_to(_at(SPOT+v*mid))>RADIUS: hi=mid
			else: lo=mid
		points.append(_at(SPOT+v*lo))

static func _has_rim(img:Image,pos:Vector2) -> bool:
	var center:=Vector2i(pos.round())
	for y in range(center.y-3,center.y+4):
		for x in range(center.x-3,center.x+4):
			if pos.distance_squared_to(Vector2(x,y))>9.: continue
			var c:=img.get_pixel(x,y)
			if c.r>.76 and c.r>c.g+.06 and c.r>c.b+.31: return true
	return false

func _measure(img:Image) -> void:
	var found:=0
	var total:=0
	for p in points:
		var pos:=camera.unproject_position(p)-Vector2(.5,.5)
		if not Rect2(Vector2.ZERO,Vector2(view.size)).grow(-21.).has_point(pos): continue
		total+=1
		if _has_rim(img,pos): found+=1
	print("grass=",meadow.visible," within 3px=",found,"/",total)
	# Allow a few grass blades to cross the line. Without grass, every
	# visible point should be within one antialiased edge of the hit test.
	assert(total>=90 and found>=total*(.83 if meadow.visible else .98))

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("This check requires a renderer.")
		quit(1)
		return
	Survey.generate_world(2013534544)
	view.size=Vector2i(1280,720)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("305480")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color.WHITE
	view.add_child(world)
	camera.fov=68.
	camera.current=true
	view.add_child(camera)
	_terrain()
	_boundary()
	var ring:=Ring.new(Paint)
	view.add_child(ring)
	await physics_frame
	await physics_frame
	var at:=_at(SPOT)
	var space:=ring.get_world_3d().direct_space_state
	var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1))
	ring.warn(at,1.397,RADIUS,hit.normal,false,.5)
	assert(ring.mesh is Ring.Patch)
	print("Wolf bite")
	await _check_views()
	ring.free()
	var caster:=Beast.new()
	caster.setup(_at(SPOT+Vector2(-3.,-2.)),Beast.Fauna.PARASOL)
	view.add_child(caster)
	caster.visual.hide()
	var cast:=caster.attack as Beast.ParasolCast
	cast.cast(caster.position,at,false,false,false)
	cast.sync_progress(cast.windup*.5)
	points.clear()
	for i in 180:
		var direction:=Vector2.from_angle(TAU*i/180.)
		var r:=cast.impacts[0].z
		assert(cast.covers(_at(SPOT+direction*(r-.001))))
		assert(not cast.covers(_at(SPOT+direction*(r+.001))))
		points.append(_at(SPOT+direction*r))
	print("Parasol spores")
	await _check_views()
	view.free()
	print("ESTATE_DANGER_SLOPE_OK")
	quit()

func _check_views() -> void:
	for dense in [false,true]:
		meadow.visible=dense
		for angle:Vector2 in VIEWS:
			var yaw:=angle.x
			var pitch:=angle.y
			var focus:=_at(PLAYER)+Vector3.UP*1.45+Vector3(cos(yaw),0,-sin(yaw))*.55
			camera.position=focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*3.75
			camera.look_at(focus)
			for i in 2: await RenderingServer.frame_post_draw
			_measure(view.get_texture().get_image())
