extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/estate_projectile_checks.gd
## Only the spell meshes and tween clock are needed. No map or player profile.

const Fx:=preload("res://games/princess/estate_skill_fx.gd")
const Combat:=preload("res://games/princess/princess_combat.gd")
const Impact:=preload("res://games/princess/estate_ranged_impact.gd")
const ORIGIN:=Vector3(-62,7,-590)
const ANCHOR:=Vector3(0.,1.2,0.)
const OFFSET:=Vector3(.19,0.,0.)

class Field extends Node3D:
	func active() -> bool: return false

	func _effect(mesh:Mesh,tint:Color,at:Vector3) -> MeshInstance3D:
		var view:=MeshInstance3D.new()
		view.mesh=mesh
		var paint:=StandardMaterial3D.new()
		paint.albedo_color=tint
		view.material_override=paint
		add_child(view)
		view.global_position=at
		return view

var field:=Field.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(field)
	create_timer(8.).timeout.connect(func():quit(1))
	if not await _shot(true,false): return
	if not await _shot(false,false): return
	if not await _shot(true,true): return
	if not await _vertical(): return
	if not await _piercing(): return
	if not await _impacts(): return
	print("estate projectile OK: moving bow/staff, delayed path, despawn, windup removal, free cast, piercing contacts, impacts, cleanup")
	quit()

func _piercing() -> bool:
	var pulse:=MeshInstance3D.new()
	field.add_child(pulse)
	pulse.global_position=ORIGIN+Vector3.UP*1.79+Vector3.FORWARD*.62
	var start:=ORIGIN+Vector3.UP*1.32
	Fx.pierce(field,pulse,start,start+Vector3.FORWARD*24.,Fx.SUN)
	var elapsed:=0.
	var visits:=0
	var targets:Array[float]=[3.,9.,18.]
	var last:=0.
	while not field.has_node("FlyingLight"):
		await process_frame
		elapsed+=field.get_process_delta_time()
	var head:=field.get_node("FlyingLight") as MeshInstance3D
	assert(head.get_aabb().size.x>2.)
	pulse.free()
	while is_instance_valid(head):
		var forward:=ORIGIN.z-head.global_position.z
		assert(forward>last)
		last=forward
		if forward>5.: assert(absf(head.global_position.y-ORIGIN.y-1.05)<.002)
		if visits<targets.size() and forward>=targets[visits]:
			var point:=start+Vector3.FORWARD*targets[visits]
			var contact:=Combat.contact_delay(Combat.Weapon.BOW,11,0,ORIGIN,point)
			assert(absf(contact-elapsed)<=.035,"contact %f missed crossing %f at %f m"%[contact,elapsed,targets[visits]])
			visits+=1
		await process_frame
		elapsed+=field.get_process_delta_time()
	assert(visits==3)
	while field.has_node("ProjectileWake"): await process_frame
	assert(field.get_child_count()==0)
	return true

func _impacts() -> bool:
	var camera:=Camera3D.new()
	field.add_child(camera)
	camera.global_position=ORIGIN+Vector3.BACK*8.
	var game:={"dungeons":field,"camera":camera,"estate":{"outside":field}}
	var target:=Node3D.new()
	field.add_child(target)
	target.global_position=ORIGIN
	Impact.play(game,target,ORIGIN,Vector3.FORWARD,Fx.SUN,true,1.)
	Impact.play(game,target,ORIGIN,Vector3.DOWN,Fx.ICE,false,.75)
	var arrow:=field.get_node("ArrowImpact") as Impact
	var spell:=field.get_node("SpellImpact") as Impact
	assert(arrow.mesh==spell.mesh and arrow.material_override!=spell.material_override)
	assert(arrow.material_override.get_shader_parameter("arrow") and not spell.material_override.get_shader_parameter("arrow"))
	assert(spell.global_basis.is_finite() and -spell.global_basis.z==Vector3.DOWN)
	var at:=arrow.global_position
	assert(at.z>ORIGIN.z and at.distance_to(ORIGIN)<.5)
	target.position+=Vector3.RIGHT
	target.free()
	camera.free()
	await create_timer(.17).timeout
	assert(arrow.global_position==at and is_instance_valid(spell))
	await create_timer(.4).timeout
	assert(field.get_child_count()==0)
	return true

func _shot(arrow:bool,detach_early:bool) -> bool:
	var focus:=Node3D.new()
	var pulse:=MeshInstance3D.new()
	field.add_child(focus)
	field.add_child(pulse)
	pulse.global_position=ORIGIN
	focus.global_position=ORIGIN+Vector3.FORWARD*28.
	Fx.bolt(field,pulse,focus.global_position+ANCHOR,Fx.ICE,arrow,not arrow,focus,OFFSET)
	focus.position.x+=2.
	var last:=focus.global_position+ANCHOR
	for i in 3: await process_frame
	if detach_early:
		field.remove_child(focus)
		await process_frame
		field.add_child(focus)
		focus.position.x+=10.
	while not field.has_node("FlyingLight"): await process_frame
	var head:=field.get_node("FlyingLight") as MeshInstance3D
	var wake:=field.get_node("ProjectileWake") as MeshInstance3D
	assert(head.mesh and wake.mesh)
	if arrow: assert(head.get_aabb().end.z<.26 and head.get_aabb().position.z<-.24)
	var visited:Array[Vector3]=[ORIGIN+OFFSET]
	var strip:=wake.get_node("FlightRibbon") as MeshInstance3D
	var samples:=0
	var frames:=0
	pulse.free()
	while is_instance_valid(head):
		frames+=1
		var pos:=head.global_position
		var prev:Vector3=visited.back()
		if prev.distance_to(pos)>.001:
			assert((-head.global_basis.z).dot(prev.direction_to(pos))>.999)
			visited.append(pos)
		if wake.visible:
			assert(strip.is_visible_in_tree() and strip.mesh.get_surface_count()==1)
			# The second vertex of each segment is the spine at the newer sample.
			var points:PackedVector3Array=strip.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			assert(points.size()>=12 and points.size()%12==0)
			assert(strip.to_global(points[points.size()-11]).distance_to(pos)<.025)
			var error:=INF
			var alignment:=0.
			for i in range(1,visited.size()):
				var a:=visited[i-1]
				var b:=visited[i]
				var nearest:=Geometry3D.get_closest_point_to_segment(wake.global_position,a,b)
				var distance:=nearest.distance_to(wake.global_position)
				if distance<error:
					error=distance
					alignment=(-wake.global_basis.z).normalized().dot(a.direction_to(b))
			assert(error<.002 and alignment>.999)
			assert(wake.global_position.distance_to(pos)>.01)
			samples+=1
		if not detach_early and frames<=11:
			focus.position+=Vector3(.32,.08,0.)
			last=focus.global_position+ANCHOR
		if frames==12: focus.free()
		await process_frame
	await create_timer(.04).timeout
	await process_frame
	assert(samples>=12 and is_instance_valid(wake))
	assert(wake.global_position.distance_to(last)<.002)
	assert(wake.scale.x<.9 and wake.scale.x>=.36)
	while is_instance_valid(wake): await process_frame
	assert(not is_instance_valid(strip) and field.get_child_count()==0)
	return true

func _vertical() -> bool:
	var pulse:=MeshInstance3D.new()
	field.add_child(pulse)
	pulse.global_position=ORIGIN
	Fx.bolt(field,pulse,ORIGIN+Vector3.UP,Fx.ICE,false)
	while not field.has_node("FlyingLight"): await process_frame
	var head:=field.get_node("FlyingLight") as MeshInstance3D
	pulse.free()
	while is_instance_valid(head):
		assert(not field.has_node("ProjectileWake"))
		assert(head.global_basis.is_finite() and -head.global_basis.z.y>.999)
		await process_frame
	assert(field.get_child_count()==0)
	return true
