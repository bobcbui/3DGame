extends SceneTree
## Fixed views of landscape generation and landmark planting. Render with a
## desktop renderer and pass the file prefix after --. No player save is used.
const World := preload("res://games/princess/princess_world.gd")
const Views := preload("res://games/princess/estate_scene_views.gd")
const STATIONS := {
	"pasture": [Vector2(62,-770),Vector2(3,-7)],
	"valley": [Vector2(-339,-1477),Vector2(5,8)],
	"manor": [Vector2(-114,-122),Vector2(-1,-9)],
	"garden": [Vector2(15,35),Vector2(6,-8)],
	"shore": [Vector2(101,56),Vector2(9,4)],
	"trail": [Vector2(-12,42),Vector2(-3,-9)],
	"lane": [Vector2(0,-126),Vector2(1,12)],
	"road": [Vector2(84,-798),Vector2(-5,-12)],
	"park": [Vector3(-2.2,1.57,-29),Vector3(-4.18,.73,-32)],
	"country": 39,
	"orchard": 33,
	"pine": 10,
	"wetland": 71,
	"winter": 82,
}

func _initialize() -> void:
	create_timer(240.0,true,false,true).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	var flags := OS.get_cmdline_user_args()
	var prefix := "flora" if flags.is_empty() else flags[0].validate_filename()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var world := World.new()
	root.add_child(world)
	world.build_landscape(false)
	world.build_estate(true)
	world.build_interior()
	var camera := Camera3D.new()
	camera.far = 1450.0
	camera.fov = 54.0
	root.add_child(camera)
	for tag: String in STATIONS:
		if flags.size()>1 and not flags.has(tag): continue
		var point: Vector2
		var target: Vector3
		world.inside.visible = tag=="park"
		if tag=="park":
			camera.position = world.inside.to_global(STATIONS[tag][0])
			point = Vector2(camera.position.x,camera.position.z)
			target = world.inside.to_global(STATIONS[tag][1])
		elif STATIONS[tag] is Array:
			point = STATIONS[tag][0]
			camera.position = world.ground(point)+Vector3.UP*2.26
			target = world.ground(point+STATIONS[tag][1])+Vector3.UP*1.18
		else:
			var view: Dictionary = Views.entries()[STATIONS[tag]]
			point = Vector2(view.stand.x,view.stand.z)
			camera.position = view.eye
			target = view.aim
			if tag=="orchard":
				var site := World.Geo.Atlas.position_of(33)
				point = site+Vector2(7,10)
				camera.position = world.ground(point)+Vector3.UP*2.1
				target = world.ground(site)+Vector3.UP*1.5
		camera.look_at(target)
		world.lighting.apply(12.8,camera.position)
		world.stream.follow(point,true,true)
		for job: Dictionary in world.pending_scenery(point): world.load_scenery(job)
		if DisplayServer.get_name() != "headless":
			if flags.has("settle"):
				while not world.stream.queue.is_empty():
					world.stream.follow(point)
			for frame in 6: await RenderingServer.frame_post_draw
			var output := "res://build/%s-%s.png" % [prefix,tag]
			if root.get_texture().get_image().save_png(output)!=OK:
				quit(1)
				return
		print(tag, " ",point, " primitives=", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
				" draws=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	world.free()
	await process_frame
	print("VEGETATION_REVIEW_OK")
	quit()
