extends SceneTree
## Compare the visible pass and the pose cost for one and eight turtles.
## This isolated stage deliberately excludes map, UI, shadows and combat FX.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const DT:=1./60.
var actors:Array[Beast]=[]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var gpu:=DisplayServer.get_name()!="headless"
	var single_draws:=0
	var args:=OS.get_cmdline_user_args()
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(2.4,4.7,8.),Vector3(0.,.48,0.))
	camera.fov=43.
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("91babc")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("cedafa")
	sky.ambient_light_energy=.78
	camera.environment=sky
	var light:=DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees=Vector3(-52.,-36.,0.)
	light.light_energy=1.55
	for count in [1,8]:
		while actors.size()<count:
			var i:=actors.size()
			var turtle:=Beast.new()
			turtle.setup(Vector3((i%4-1.5)*2.1,0.,-1.25 if i<4 else 1.25),Beast.Fauna.POND_TURTLE)
			turtle.in_vault=true
			root.add_child(turtle)
			turtle.rotation.y=i*.42-.85
			turtle.phase=float(i)
			actors.append(turtle)
		var times:=PackedInt64Array()
		for frame in 72:
			var start:=Time.get_ticks_usec()
			for b in actors:
				b.phase+=DT*3.5
				b.animated_cast.animate(b,DT,0.,Vector3.UP)
			if frame>=12: times.append(Time.get_ticks_usec()-start)
			if gpu: await RenderingServer.frame_post_draw
			else: await process_frame
		times.sort()
		var primitives:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var draws:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		print("TURTLE_GROUP n=",count," visible_primitives=",primitives," draws=",draws," idle_us median=",times[29]," p95=",times[56])
		if gpu:
			# Automatic mesh LOD can reduce the triangle count at these distances.
			if count==1: single_draws=draws
			assert(primitives>0 and single_draws>0 and single_draws<=17)
			assert(draws<=single_draws*count)
			for b in actors: assert(camera.is_position_in_frustum(b.animated_cast.pose.center()))
			if args.size()>0:
				var path:=args[0].path_join("group-%d.jpg"%count)
				assert(root.get_texture().get_image().save_jpg(path,.96)==OK)
	print("ESTATE_TURTLE_GROUP_OK")
	quit()
