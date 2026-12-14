extends SceneTree
## Standalone collision fixture. Two 4 metre triangles per cell, matching
## the field stream's diagonal, with a ridge or a hollow crossing the bite.
const Ring:=preload("res://games/princess/estate_strike_radius.gd")
const Paint:=preload("res://games/princess/assets/estate_danger.gdshader")
const BASE:=Vector3(-64.,3.,-592.)
var actor:=Node3D.new()
var ring:=Ring.new(Paint)

func _initialize() -> void:
	_run.call_deferred()

static func _point(x:float,z:float,sign_y:float) -> Vector3:
	return Vector3(x,sign_y*.43*absf(x+z),z)

func _terrain(sign_y:float) -> StaticBody3D:
	var faces:=PackedVector3Array()
	for row in range(-2,2):
		for col in range(-2,2):
			var x:=col*4.
			var z:=row*4.
			var a:=_point(x,z,sign_y)
			var b:=_point(x+4.,z,sign_y)
			var c:=_point(x,z+4.,sign_y)
			var d:=_point(x+4.,z+4.,sign_y)
			faces.append_array(PackedVector3Array([a,b,c, b,d,c]))
	var terrain:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var sheet:=ConcavePolygonShape3D.new()
	sheet.set_faces(faces)
	collision.shape=sheet
	terrain.add_child(collision)
	terrain.position=BASE
	root.add_child(terrain)
	return terrain

func _run() -> void:
	create_timer(5.).timeout.connect(func():quit(1))
	actor.position=BASE
	actor.rotation.y=1.23
	root.add_child(actor)
	actor.add_child(ring)
	# A layer-1 moving body above the ground must not become part of the patch.
	var hero:=CharacterBody3D.new()
	var contact:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1.,.22,1.)
	contact.shape=box
	hero.add_child(contact)
	hero.position=BASE+Vector3.UP*.37
	root.add_child(hero)
	for sign_y:float in [1.,-1.]:
		var terrain:=_terrain(sign_y)
		var at:=BASE+_point(.68,.41,sign_y)
		actor.position=at
		await physics_frame
		await physics_frame
		for radius:float in [2.05,3.05,4.85]:
			ring.hide()
			ring.warn(at,.2,radius,Vector3.UP,false,.08)
			assert(ring.visible and ring.name==&"StrikeRadius")
			assert(ring.global_basis.is_equal_approx(Basis.IDENTITY))
			assert(ring.mesh is Ring.Patch and ring.mesh.get_surface_count()==1)
			assert(is_equal_approx(ring.mesh.size.x,radius*2.))
			assert(is_equal_approx(ring.material_override.get_shader_parameter("radius"),radius))
			var vertices:PackedVector3Array=ring.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=ring.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
			var worst:=0.
			var old_error:=0.
			for i in range(0,indices.size(),3):
				var local:=(vertices[indices[i]]+vertices[indices[i+1]]+vertices[indices[i+2]])/3.
				if local.length()>radius: continue
				var p:=ring.to_global(local)-BASE
				var height:=_point(p.x,p.z,sign_y).y
				worst=maxf(worst,absf(p.y-height-Ring.LIFT))
				old_error=maxf(old_error,absf(sign_y*.43*(p.x+p.z)-height))
			print("sign=",sign_y," range=",radius," vertices=",vertices.size()," gap=",worst," tangent gap=",old_error)
			assert(worst<.002 and old_error>.5)
			# The host's strike stays put during a guest's last interpolated step.
			var patch:=ring.mesh
			for i in 20:
				actor.position.x+=.02
				actor.rotation.y+=.16
				ring.warn(at,.2+i*.04,radius,Vector3.UP,false,.05*i)
				assert(ring.mesh==patch and ring.global_position.distance_to(at+Vector3.UP*.16)<.001)
			assert(is_equal_approx(ring.material_override.get_shader_parameter("progress"),.95))
		ring.hide()
		ring.warn(at,0.,3.05,Vector3.UP,true,.6)
		assert(ring.mesh is PlaneMesh and ring.material_override.get_shader_parameter("slope")==Vector2.ZERO)
		terrain.free()
	hero.free()
	await physics_frame
	ring.hide()
	ring.warn(BASE,0.,3.05,Vector3(.2,1.,0.).normalized(),false,.6)
	assert(ring.mesh is PlaneMesh and is_equal_approx(ring.mesh.size.x,6.1))
	assert(is_equal_approx(ring.material_override.get_shader_parameter("slope").x,-.2))
	print("ESTATE_STRIKE_RADIUS_OK")
	quit()
