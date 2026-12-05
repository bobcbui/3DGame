extends "res://tests/cultivation_opening_checks.gd"

const Summit := preload("res://games/cultivation/cultivation_yunling.gd")

func run() -> void:
	path="user://summit-walk-%d/avatar.json"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	Profile.write(Profile.defaults(),path)
	await load_game()
	var image:=preload("res://games/cultivation/assets/sect_footpaths.png").get_image()
	var bounds: Array=Summit.SECT_PATHS.data.bounds
	var rect:=Rect2(bounds[0],bounds[1],bounds[2],bounds[3])
	for i in Summit.sect_paths.size():
		var line:=Summit.sect_paths[i]
		await go(line[0])
		for p in line:
			var uv: Vector2=(p-rect.position)/rect.size
			if not ok(image.get_pixelv(Vector2i(uv*Vector2(image.get_size()))).r>.85,"paint follows route"): return
		for j in range(1,line.size()):
			if not await walk(line[j],260): return
		print("WALK_OK ",i)
	game.journal.open_page("map")
	var chart=game.journal._atlas_chart
	if not ok(is_instance_valid(chart),"open map"): return
	chart.zoom=2.0
	chart.queue_redraw()
	await process_frame
	if not ok(not chart.opening_active and chart.repaired.is_empty(),"fresh estate map"): return
	print("SUMMIT_OK paths and map")
	quit()
