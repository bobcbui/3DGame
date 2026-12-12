extends SceneTree
## GPU review of the actual game, using fixed world-space camera stations.
## Pass a short output prefix after --. Files are written under build/.

const Game := preload("res://games/princess/game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const STATIONS := {
	"path": [Vector3(0, 4.86, 25.01), Vector3(0, 3.21, 18)],
	"meadow": [Vector3(-2.8, 3.65, 18.7), Vector3(-11, 3.15, 12.0)],
	"bank": [Vector3(6.5, 4.1, 14), Vector3(13.0, 2.9, 18.1)],
	"coast": [Vector3(-10, 2.2, 22), Vector3(0, 2.7, 16.6)],
	"island": [Vector3(23, 25, 44), Vector3(0, 2, 1)],
	"gate": [Vector3(-0.65, 5.1, 12.6), Vector3(0, 6.1, 3.1)],
	"twilight": [Vector3(4.1, 8.6, 27.8), Vector3(0, 6.2, 4.1)],
}

func _initialize() -> void:
	create_timer(180.0,true,false,true).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var prefix := "island" if args.is_empty() else args[0].validate_filename()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var start := Time.get_ticks_msec()
	var game := Game.instantiate()
	var data := Profile.defaults()
	data.wardrobe = {"top":"mint_jacket", "pants":"denim", "shoes":"cream_shoes"}
	game.profile_path = "res://build/%s-profile.json" % prefix
	assert(Profile.write(Profile.defaults(),game.profile_path)==OK)
	game.character_data = data
	root.add_child(game)
	while not game.initial_content_built: await process_frame
	await game._teleport_map_view(game.Map.Views.YUNLAN_ID,-1)
	assert(game.hud.area.text == "漂游岛")
	game.estate.clock.follow_host(10.75)
	game._update_daylight(0.0,true)
	game._set_holstered(true)
	print("Startup and first teleport ms: ", Time.get_ticks_msec() - start)
	for frame in 45: await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game.camera.fov = 55.0
	var offset: Vector3 = game.yunlan.global_position
	for station: String in STATIONS:
		if station == "twilight":
			game.estate.lighting.apply(18.45, game.player.global_position)
		game.camera.global_position = offset + STATIONS[station][0]
		game.camera.look_at(offset + STATIONS[station][1])
		for frame in 6: await RenderingServer.frame_post_draw
		var shot: Image = game.viewport.get_texture().get_image()
		if shot.save_png("res://build/%s-%s.png" % [prefix, station]) != OK:
			quit(1)
			return
		print(station, " 3D primitives: ", game.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" draws: ", game.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	game.free()
	await process_frame
	quit()
