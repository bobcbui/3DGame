extends SceneTree
## Deterministic game camera and route, with real world streaming and a private save.
## Run with --disable-vsync --fixed-fps 60 --resolution 1280x800 -- <label>.
const Game := preload("res://games/princess/princess_session.gd")
var game: Game
var tag := "estate"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): tag = args[0].validate_filename()
	var profile := "user://bench_estate_%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults(),profile)==OK)
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = profile
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 20: await process_frame
	game._focused = true
	game._sync_lock()
	game.estate.clock.follow_host(13.3)
	Engine.max_fps = 0
	var herd := game.activities.herds
	var spot: Vector2 = herd.habitats[11]
	await measure("hunt",spot)
	await measure("island",Game.Estate.GATE)
	game.free()
	for suffix in [".json",".space.json",".estate.json"]:
		DirAccess.remove_absolute(profile.get_basename()+suffix)
	print("ESTATE_VIEW_BENCH_OK")
	quit()

func measure(section: String,p: Vector2) -> void:
	game._walk_to(game.estate.ground(p+Vector2(0,12)) + Vector3.UP*.07,0)
	game.activities.herds.scan_left=0
	game._update_location()
	for i in 75: await process_frame
	var samples:=PackedFloat64Array()
	var draws:=0
	var tris:=0
	var start:=Time.get_ticks_usec()
	for i in 120:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		samples.append((now-start)*.001)
		start=now
		draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		tris+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	samples.sort()
	print("BENCH ",section," ",game.viewport.size," p50=",snappedf(samples[60],.01)," p95=",snappedf(samples[114],.01)," ms draws=",roundi(draws/120.)," primitives=",roundi(tris/120.0)," animals=",game.activities.herds.live.size())
	root.get_texture().get_image().save_png("res://build/"+tag+"-"+section+".png")
