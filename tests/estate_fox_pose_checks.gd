extends SceneTree
## Real foot contacts on a tilted collider. Optionally pass an output
## directory to inspect the exported fox under direct and moon light.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const DT:=1./60.
var animal:=Beast.new()
var camera:=Camera3D.new()
var light:=DirectionalLight3D.new()
var sky:=Environment.new()
var folder:=""
var checks:=0

func _initialize() -> void:
	create_timer(45.,true,false,true).timeout.connect(quit.bind(1))
	run.call_deferred()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size() and DisplayServer.get_name()!="headless": folder=args[0]
	root.add_child(camera)
	camera.fov=38.
	camera.look_at_from_position(Vector3(2.71,1.18,1.45),Vector3(0.,.62,-.11))
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("7bacbb")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("c4d4f4")
	sky.ambient_light_energy=.53
	camera.environment=sky
	root.add_child(light)
	light.rotation_degrees=Vector3(-53.,36.,0.)
	light.light_energy=.83
	light.shadow_enabled=true
	light.directional_shadow_max_distance=8.
	var floor_body:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(collider)
	var grass:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE*32.
	grass.mesh=plane
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("85a576")
	grass.material_override=mat
	floor_body.add_child(grass)
	root.add_child(floor_body)
	animal.setup(Vector3.ZERO,Beast.Fauna.AMBER_FOX)
	root.add_child(animal)
	for grade:float in [0.,.27,-.31]:
		floor_body.rotation=Vector3(-grade,0.,grade*.46)
		await physics_frame
		await physics_frame
		if await trial(floor_body.basis): checks+=1
		if grade==0.:
			for mode in ["turn","side","back","circle","run"]:
				if await steer(mode): checks+=1
	assert(checks==8)
	print("ESTATE_FOX_POSE_OK")
	quit()

func steer(mode:String) -> bool:
	var pose:=animal.animated_cast.pose as Beast.FoxRush.Fox
	pose.reset()
	var last:Dictionary={}
	var planted:=0
	var swing:=0
	var peak:=0.
	for frame in 90:
		var t:=frame*DT
		var speed:=1.35
		animal.transform=Transform3D.IDENTITY
		match mode:
			"turn":
				animal.rotation.y=2.8*t
				speed=0.
			"side": animal.position.x=t*speed
			"back": animal.position.z=-t*speed
			"run":
				speed=4.6
				animal.position.z=t*speed
			"circle":
				animal.rotation.y=1.5*t
				speed=2.4
				animal.position=animal.basis.x*(-speed/1.5)
		pose.pose(DT,t*12.,speed,0.,.60,Vector3.UP,false)
		for i in 4:
			if frame<2 or pose._lift[i]>.001:
				if frame>=16: swing+=1
				last.erase(i)
				continue
			var leg:=pose._legs[i]
			var point:=leg.foot.to_global(Vector3(0.,-.063,.018))
			if last.has(i):
				peak=maxf(peak,point.distance_to(last[i]))
				planted+=1
			last[i]=point
		if frame==47 and mode=="turn":
			await show_frame("pivot")
	print("FOX_STEER ",mode," slip_m=",peak," support=",planted," swing=",swing)
	# A dash immediately after a moving stride must settle into the crouch.
	for frame in 12:
		pose.pose(DT,1.,0.,.60-frame*DT,.60,Vector3.UP,false)
		for i in 4:
			if pose._steps[i].distance_to(pose._legs[i].rest)>.36: return false
	animal.transform=Transform3D.IDENTITY
	return planted>=80 and swing>=90 and peak<.012

func show_frame(label:String) -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var out:=root.get_texture().get_image()
	assert(out.save_jpg(folder.path_join(label+".jpg"),.96)==OK)

func trial(slope:Basis) -> bool:
	var cast:=animal.animated_cast
	var pose:=cast.pose as Beast.FoxRush.Fox
	pose.reset()
	var lowest:=INF
	var highest:=-INF
	var slip:=0.
	var measured:=0
	var last:Dictionary={}
	var times:=PackedInt64Array()
	var close:=is_zero_approx(slope.z.y)
	var p:=Vector3.ZERO
	for frame in 235:
		var speed:=2.8 if frame<100 else 0.
		p+=Vector3.BACK*speed*DT
		p.y=-slope.y.z*p.z/slope.y.y
		if frame==120:
			pose.reset()
			p=Vector3.ZERO
		animal.position=p
		animal.phase+=DT*(15. if speed else 3.)
		var remaining:=maxf(0.,(182-frame)*DT) if frame>=146 else 0.
		if frame==182: pose.landed()
		var start:=Time.get_ticks_usec()
		pose.pose(DT,animal.phase,speed,remaining,.60,slope.y,false)
		times.append(Time.get_ticks_usec()-start)
		assert(pose.center().is_finite())
		for i in 4:
			var leg:=pose._legs[i]
			var pad:=leg.foot.to_global(Vector3(0.,-.063,.018))
			if pose._lift[i]>.001 or frame<12:
				last.erase(i)
				continue
			var gap:=pad.dot(slope.y)
			lowest=minf(lowest,gap)
			highest=maxf(highest,gap)
			if frame>=20 and frame<94 and last.has(i):
				slip=maxf(slip,pad.distance_to(last[i]))
				measured+=1
			last[i]=pad
		if close and frame in [141,159,172,182]:
			await show_frame({141:"idle",159:"load",172:"leap",182:"plant"}[frame])
		if frame==203 and close:
			light.light_color=Color("bdcfff")
			light.light_energy=.65
			sky.ambient_light_energy=.38
			sky.background_color=Color("324060")
			camera.look_at_from_position(Vector3(-2.54,1.36,-1.92),Vector3(0.,.69,-.19))
			await show_frame("night")
	times.sort()
	print("FOX_FEET grade=",slope.z.y," range_m=",lowest,"..",highest," slip_m=",slip," n=",measured," median_us=",times[117]," p95_us=",times[223])
	assert(measured>75 and slip<.012 and lowest>-.012 and highest<.026)
	return true
