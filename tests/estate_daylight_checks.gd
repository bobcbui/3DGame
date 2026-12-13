extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Clock := Game.Estate.Clock
var game: Game
var lamps: Game.Estate.Lighting
var folder := ""
var fixture := "user://estate-light-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(80).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
		assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	assert(Game.Profile.write(Game.Profile.defaults(), fixture) == OK)
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = fixture
	var opened_after := Time.get_unix_time_from_system()
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 8: await physics_frame
	game.set_physics_process(false)
	lamps = game.estate.lighting
	if not await check_clock(opened_after) or not check_lights() or not check_construction():
		quit(1)
		return
	if DisplayServer.get_name() != "headless":
		await photograph()
	var bag_path := game.inventory.path
	game.free()
	for path in [fixture, bag_path, fixture.get_basename() + ".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_DAY_NIGHT_OK phase transitions, old save, room clock, local light budget, construction, windows and terrain")
	quit()

func check_clock(opened_after: float) -> bool:
	var clock := game.estate.clock
	var saved := Game.Inventory.new(fixture)
	var epoch: float = saved.preference(Clock.SAVE_KEY, 0)
	# Loading the full world can outlast the first in-game half hour.
	# The initial time is assigned when the profile is opened, not on first draw.
	var now := Time.get_unix_time_from_system()
	assert(epoch >= opened_after and epoch <= now)
	var expected := Clock.FIRST_HOUR + (now - epoch) * 24.0 / Clock.DAY_SECONDS
	assert(absf(wrapf(clock.hours() - expected, -12.0, 12.0)) < .01)
	var reloaded := Clock.new()
	reloaded.open(saved)
	assert(absf(reloaded.hours() - clock.hours()) < .01)
	clock.follow_host(23.99995)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 35: await process_frame
	assert(clock.hours() < .1)
	clock.return_home()
	assert(absf(reloaded.hours() - clock.hours()) < .01)
	assert(saved.set_preference(Clock.SAVE_KEY, epoch - Clock.DAY_SECONDS * 1.25))
	reloaded.open(Game.Inventory.new(fixture))
	assert(absf(wrapf(reloaded.hours() - clock.hours() - 6.0,-12.0,12.0)) < .015)
	assert(Clock.caption(5.5).begins_with("清晨") and Clock.caption(23.5) == "夜晚  23:30")
	return true

func check_lights() -> bool:
	assert(lamps.lanterns.size() > 45 and lamps.lights.size() == lamps.MAX_LOCAL_LIGHTS)
	assert(lamps._windows.size() > 0 and not lamps._glass.is_empty() and lamps._garden_glass.shader != null)
	var home := game.estate.ground(Vector2(4,20))
	lamps.apply(13.0, home)
	assert(lamps.sun.visible and not lamps.moon.visible and active_lights() == 0)
	for mat: StandardMaterial3D in lamps._glass.values(): assert(is_zero_approx(mat.emission_energy_multiplier))
	lamps.apply(18.0, home)
	assert(lamps.lamp_strength > .2 and lamps.lamp_strength < .85)
	var dusk := lamps.lamp_strength
	lamps.apply(6.0, home)
	assert(is_equal_approx(lamps.lamp_strength,dusk))
	lamps.apply(23.0, home)
	assert(not lamps.sun.visible and lamps.moon.visible and lamps.moon.light_energy > .10)
	assert(lamps.lamp_strength == 1.0 and active_lights() == lamps.MAX_LOCAL_LIGHTS)
	for mat: StandardMaterial3D in lamps._windows.values(): assert(mat.emission_energy_multiplier > .25)
	for mat: StandardMaterial3D in lamps._glass:
		assert(mat != lamps._glass[mat] and lamps._glass[mat].emission_energy_multiplier > 1.0)
	for point: Vector2 in [Game.Estate.HORSE_SITE, Game.Estate.RACE_SITE, Game.Estate.DOCK, Game.Estate.Geo.BRIDGE, Game.Estate.Geo.CAMPS[3]]:
		lamps.apply(23.0, game.estate.ground(point))
		assert(active_lights() > 0)
	lamps.apply(23.0, game.estate.ground(Vector2(990,-3520)))
	assert(active_lights() == 0 and lamps.environment.ambient_light_energy > .20)
	return true

func active_lights() -> int:
	var count := 0
	for light in lamps.lights:
		if light.visible: count += 1
	return count

func check_construction() -> bool:
	var build := game.construction
	var owner := game.inventory.player_id()
	var count := lamps.lanterns.size()
	assert(game.inventory.award_once("light-test", {Game.Inventory.LAMP: 1}))
	var p := Vector2(52,40)
	assert(build.edit("place",owner,Game.Inventory.make_id(),Game.Inventory.LAMP,p,0,true).is_empty())
	var id: String = build.rows.keys()[0]
	var bulb := build.models[id].get_node("LanternSocket") as Marker3D
	assert(lamps.lanterns.size() == count + 1)
	var bounds := AABB()
	var glass := false
	for part: MeshInstance3D in build.models[id].find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge(build.models[id].global_transform.affine_inverse() * part.global_transform * part.get_aabb())
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == "Landmark_garden_glass":
				glass = part.get_active_material(i) == lamps._garden_glass
	assert(glass and is_equal_approx(bulb.position.y, 1.10))
	assert(bounds.end.y > 1.45 and bounds.end.y < 1.48)
	assert(bounds.size.x < .5 and bounds.size.z < .5 and bounds.position.y < 0.0)
	lamps.apply(23,bulb.global_position)
	assert(lamps.lights[0].global_position.is_equal_approx(bulb.global_position))
	assert(lamps._garden_glass.get_shader_parameter("flame_strength") > .95)
	assert(build.edit("move",owner,Game.Inventory.make_id(),id,p+Vector2(4,3),0,true,{"undoable":true}).is_empty())
	lamps.apply(23,bulb.global_position)
	assert(is_equal_approx(bulb.global_position.x,56.0) and lamps.lights[0].global_position.is_equal_approx(bulb.global_position))
	assert(build.edit("undo",owner,Game.Inventory.make_id(),"",p,0,true).is_empty())
	assert(is_equal_approx(bulb.global_position.x,52.0))
	assert(build.edit("remove",owner,Game.Inventory.make_id(),id,p,0,true).is_empty())
	lamps.apply(23,game.estate.ground(p))
	assert(lamps.lanterns.size() == count and build.rows.is_empty())
	return true

func frame_at(hour: float) -> Image:
	game.estate.clock.follow_host(hour)
	game._update_daylight(0, true)
	for i in 5: await RenderingServer.frame_post_draw
	return game.viewport.get_texture().get_image()

func capture(name: String, photo: Image) -> void:
	if not folder.is_empty(): assert(photo.save_jpg(folder.path_join(name + ".jpg"), .92) == OK)

func mean_luma(photo: Image, area: Rect2) -> float:
	var sum := 0.0
	for y in 20:
		for x in 32:
			var uv := area.position + area.size * Vector2((x+.5)/32.0,(y+.5)/20.0)
			var pixel := photo.get_pixel(floori(uv.x*photo.get_width()),floori(uv.y*photo.get_height()))
			sum += pixel.get_luminance()
	return sum / 640.0

func photograph() -> void:
	var house := game.estate
	var road := Vector2(3.7,32)
	game._walk_to(house.ground(road)+Vector3.UP*.06)
	game._update_location()
	game._update_camera(1)
	game._refresh()
	game.camera.global_position = Vector3(6.8,6.5,40.8)
	game.camera.look_at(Vector3(-.2,6.0,5.5))
	var triptych := Image.create_empty(1440,270,false,Image.FORMAT_RGB8)
	var levels := PackedFloat32Array()
	for row: Array in [[13.0,"庄园白天"],[18.0,"庄园黄昏"],[23.0,"庄园夜晚"]]:
		var picture := await frame_at(row[0])
		capture(row[1], root.get_texture().get_image())
		levels.append(mean_luma(picture, Rect2(.18,.48,.65,.48)))
		picture.resize(480,270,Image.INTERPOLATE_LANCZOS)
		picture.convert(Image.FORMAT_RGB8)
		triptych.blit_rect(picture,Rect2i(0,0,480,270),Vector2i((levels.size()-1)*480,0))
	capture("庄园昼夜对比",triptych)
	print("Courtyard ground luminance at 13:00, 18:00 and 23:00 ", levels)
	# Measure the warm pool on the actual path surface with and without its local lamp.
	var lamp_site := house.ground(Vector2(5.7,35))
	game.camera.global_position = lamp_site + Vector3(3,4.4,4)
	game.camera.look_at(lamp_site + Vector3(0,0,.5))
	var lit := await frame_at(23)
	for light in lamps.lights: light.hide()
	for i in 3: await RenderingServer.frame_post_draw
	var unlit := game.viewport.get_texture().get_image()
	var centre := Rect2(.18,.4,.63,.52)
	var gain := mean_luma(lit,centre)-mean_luma(unlit,centre)
	print("Lantern pool luminance gain ", gain)
	assert(gain > .022)
	game._walk_to(Vector3(-.45, 2.90, 76))
	game._update_location()
	game.camera.global_position = Vector3(.55, 4.10, 71.2)
	game.camera.look_at(game.camera.global_position + Vector3(.08,.24,1))
	var pier := await frame_at(21.0)
	capture("月下码头",pier)
	var bridge := Game.Estate.Geo.BRIDGE
	house.stream.follow(bridge,true,true)
	game._walk_to(house.ground(bridge+Vector2(-25,8))+Vector3.UP*.07)
	game._update_location()
	game.camera.global_position = house.ground(bridge+Vector2(-30,16))+Vector3.UP*5
	game.camera.look_at(Vector3(bridge.x,Game.Estate.Geo.river_level(bridge.y)+1.35,bridge.y))
	var forest := await frame_at(.5)
	capture("河谷夜路",forest)
	var trail := mean_luma(forest,Rect2(.2,.53,.64,.39))
	print("Midnight trail luminance ", trail)
	assert(trail > .075 and trail < .55)
	game._walk_to(house.ground(Vector2(0,2))+Vector3.UP*.05)
	game._update_location()
	game.camera.global_position = house.inside.global_position+Vector3(2.4,2.1,4.5)
	game.camera.look_at(house.inside.global_position+Vector3(-4.0,1.3,-1.8))
	var interior := await frame_at(.5)
	capture("夜间客厅",interior)
	assert(mean_luma(interior,Rect2(.13,.35,.68,.53)) > .13)
	assert(levels[0] > levels[1] and levels[1] > levels[2] and levels[2] > .075 and levels[2] < levels[0]*.78)
