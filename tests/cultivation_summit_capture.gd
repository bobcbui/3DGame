extends "res://tests/cultivation_opening_checks.gd"

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Supply a screenshot directory")
		quit(1)
		return
	shots=args[0]
	path="user://summit-capture-%d/avatar.json"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	Profile.write(Profile.defaults(),path)
	var estate:={"sworn":true,"cleared":E.BUILDINGS.keys(),"repaired":E.BUILDINGS.keys(),"disciples":E.DISCIPLES.keys(),"mode":"surge","devices":{"west":"star","middle":"frost","east":"thunder"},"victories":3}
	Profile.write_record({"format":Progress.FORMAT,"version":29,"sect_revival":estate,"sect_opening":{"active":true,"timber":true,"lifted":true,"inspected":true}},Progress.path_for_profile(path))
	await load_game()
	if not ok(game.progress.opening.lifted,"capture fixture"): return
	var vp:=SubViewport.new()
	vp.size=Vector2i(1200,720)
	vp.world_3d=game.landscape.get_world_3d()
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	game.add_child(vp)
	var camera:=Camera3D.new()
	vp.add_child(camera)
	camera.current=true
	DirAccess.make_dir_recursive_absolute(shots)
	var view:=game.opening.view
	var middle: Vector3=view.bridge_end(false).lerp(view.bridge_end(true),.5)
	await go(B.BRIDGE_A)
	await shoot(vp,camera,middle+Vector3(-9,4.3,-3.8),middle,62,"北麓栈道")
	await go(B.BELL+Vector2(2.2,-1))
	var bell: Vector3=view.bell.global_position+Vector3.UP*1.55
	await shoot(vp,camera,bell+Vector3(4.4,1.2,5.6),bell,48,"开山钟")
	await go(Vector2(-91,-227))
	var court:=Vector3(-90,game.landscape.ground_height(-90,-228),-228)
	await shoot(vp,camera,court+Vector3(-2,23,-12),court,65,"宗门山道")
	var junction:=Vector3(-91,game.landscape.ground_height(-91,-226),-226)
	await shoot(vp,camera,junction+Vector3(4,3.9,6.5),junction+Vector3(-1,.8,-1),64,"营建坪岔路")
	game.journal.open_page("map")
	var chart=game.journal._atlas_chart
	chart.set_map_zoom(2.25)
	if not ok(chart.opening_active and chart.trestle_raised and chart.repaired.size()==3,"restored estate map"): return
	for i in 3: await RenderingServer.frame_post_draw
	var panel: Rect2i=Rect2i(chart.get_global_rect())
	var full:=root.get_texture().get_image()
	# The game UI can be stretched to a different physical window size.
	var factor:=Vector2(full.get_size())/root.get_visible_rect().size
	var area:=Rect2i(Vector2(panel.position)*factor,Vector2(panel.size)*factor)
	area=area.intersection(Rect2i(Vector2i.ZERO,full.get_size()))
	if not ok(area.has_area() and full.get_region(area).save_png(shots.path_join("宗门舆图.png"))==OK,"atlas screenshot"): return
	print("SUMMIT_CAPTURE_OK ",shots)
	quit()

func shoot(vp: SubViewport,camera: Camera3D,eye: Vector3,focus: Vector3,fov: float,title: String) -> void:
	camera.global_position=eye
	camera.look_at(focus)
	camera.fov=fov
	for i in 3: await RenderingServer.frame_post_draw
	var result:=vp.get_texture().get_image().save_png(shots.path_join(title+".png"))
	ok(result==OK,"capture "+title)
