extends SceneTree
const Rain:=preload("res://games/princess/estate_skyfall.gd")
const Vault:={"BASE":Vector3.ZERO}
var arena:=Node3D.new()
var player:=CharacterBody3D.new()
var combat_audio:=preload("res://games/princess/estate_combat_audio.gd").new()
var dungeons

func active() -> bool: return true
func _initialize() -> void: review.call_deferred()

func review() -> void:
	dungeons=self
	create_timer(10.).timeout.connect(func():quit(1))
	root.add_child(arena)
	arena.add_child(player)
	arena.add_child(combat_audio)
	var cam:=Camera3D.new()
	arena.add_child(cam)
	cam.position=Vector3(0,3.4,11)
	cam.look_at(Vector3(0,2.4,0))
	player.position=Vector3(0,0,6.)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("162439")
	cam.environment=env
	for arrow in [true,false]:
		Rain.cast(self,Vector3.ZERO,4.5,Color("ffe590" if arrow else "cb9bff"),arrow)
		var obj:=arena.get_node("Skyfall") as Rain
		assert(obj and obj.multimesh.instance_count==27)
		assert(obj.multimesh.mesh.get_surface_count()==1 and obj.multimesh.custom_aabb.end.y>=9.)
		# The headless dummy renderer has no instance buffer. Check the generated
		# layout everywhere, then compare the GPU instance buffer on a real renderer.
		for i in 27:
			var foot:=Rain.landing(self,Vector3.ZERO,4.5,i)
			var impact:=Rain.timing(i).r
			assert(absf(foot.y-.08)<.001 and foot.length()<4.5)
			assert(obj.multimesh.custom_aabb.has_point(foot+Vector3.UP*9.))
			assert(impact>=.459 and impact<1.)
			if DisplayServer.get_name()!="headless":
				assert(obj.multimesh.get_instance_transform(i).origin.distance_to(foot)<.01)
				assert(absf(obj.multimesh.get_instance_custom_data(i).r-impact)<.001)
		for i in 104:
			await process_frame
			if (i in [18,33,52] or (not arrow and i==8)) and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var pic:=root.get_texture().get_image()
				var dir:="res://build/estate-skyfall/"
				DirAccess.make_dir_recursive_absolute(dir)
				assert(pic.save_png(dir+("bow" if arrow else "staff")+"-%d.png"%i)==OK)
				# A valid batch and draw call alone cannot detect an invisible shader.
				var visible:=0
				for y in pic.get_height():
					for x in pic.get_width():
						var color:=pic.get_pixel(x,y)
						if color.r>.43 and color.g>.29 and (color.r>color.b if arrow else color.b>color.g):
							visible+=1
				print("SKYFALL ",arrow," time ",obj._age," visible ",visible," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				if i==8:
					assert(obj._age<Rain.Pose.STAR_PEAK and visible==0)
				else:
					assert(visible>pic.get_width()*pic.get_height()*.00025)
		assert(not is_instance_valid(obj))
		assert(combat_audio._cache.has(&"shower" if arrow else &"starlight"))
	print("ESTATE_SKYFALL_OK")
	quit()
