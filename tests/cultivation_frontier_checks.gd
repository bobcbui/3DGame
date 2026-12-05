extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Atlas := Data.Frontier
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
var game: Session

func _initialize() -> void:
	_run.call_deferred()

func _settle() -> void:
	for i in 20:
		await physics_frame

func _run() -> void:
	assert(is_equal_approx(Atlas.BOUNDS.get_area() / Data.Yunling.CHART_BOUNDS.get_area(),100))
	var kinds := [0,0,0,0]
	for y in 10:
		for x in 10:
			var region := Atlas.site(Vector2i(x,y))
			if x + y > 0:
				kinds[region.kind] += 1
				assert(Atlas.by_id(region.id) == region and Data.Yunling.on_ground_chart(region.point, Data.MAP_LIMIT))
	assert(kinds.min() > 10 and Atlas.by_id("frontier_100").is_empty())
	game = Session.new()
	game.profile_path = ""
	game.map_loading_enabled = false
	game.character_data = Profile.defaults()
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await _settle()
	game.journal.open_page("map")
	game.journal.find_child("FrontierAtlasScope",true,false).pressed.emit()
	var chart := game.journal.find_child("FrontierChart",true,false)
	assert(chart != null)
	var village := Atlas.site(Vector2i(1,0))
	chart.selected.emit(Vector2i(1,0))
	game.journal.find_child("FrontierTravel",true,false).pressed.emit()
	await _settle()
	assert(game.player.is_on_floor() and game._area().contains(village.title))
	assert(is_instance_valid(game.landscape._frontier_resident))
	game.health = 34
	game._interact()
	assert(game.health == game._effective_max_health())
	game.journal.close_page()
	game._ground_teleport(village.camp, 0)
	await _settle()
	assert(not game.enemies.is_empty())
	var foe := game.enemies[0]
	assert(foe.level == 1 and foe.rite_kind.is_empty())
	game._hit(foe, 7)
	var fraction := float(foe.health) / foe._max_health
	game.progress.xp = 800
	await physics_frame
	await physics_frame
	assert(foe.level == 6 and foe.rite_kind.is_empty() and absf(float(foe.health)/foe._max_health - fraction) < 0.015)
	game._hit(foe, 9999)
	game._refresh_frontier_camp()
	assert(game.enemies.size() == 1)
	game.progress.xp = 0
	var hard := Atlas.site(Vector2i(8,8))
	assert(hard.level == 6 and hard.kind == 3)
	game._travel(hard.id)
	await _settle()
	assert(game._location().distance_to(hard.point) < 3 and game.player.is_on_floor())
	var checkpoint := game._capture_journey()
	var path := "user://frontier-check-%s.json" % Time.get_ticks_usec()
	var saved := Progress.new(path)
	saved.journey_checkpoint = checkpoint
	assert(saved.save() == OK)
	var restored := Progress.new(path)
	game.progress.journey_checkpoint = restored.journey_checkpoint
	game._ground_teleport(Data.GUIDE,0)
	game._restore_journey()
	assert(game._location().distance_to(hard.point) < 3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game._ground_teleport(hard.camp, 0)
	await _settle()
	assert(game.enemies.size() == 3)
	foe = game.enemies[0]
	assert(foe.level == 6 and foe.rite_kind == "kiln")
	assert(Atlas.hit_damage(16,foe.level,1) >= Data.RANKS[0].health and Atlas.hit_damage(16,6,6) < Data.RANKS[5].health)
	game._apply_enemy_damage(16,foe,false)
	assert(game._area().contains("萝莉宗") and game.health == game.progress.max_health())
	game.journal.close_page()
	game._ground_teleport(hard.point,0)
	await _settle()
	game._interact()
	assert(game.in_trial and game.active_realm == hard.id and game._realm_map.get_world_3d() != game.landscape.get_world_3d())
	assert(game.enemies.size() >= 2 and game.enemies[0].level == 6)
	for enemy in game.enemies.duplicate():
		game._hit(enemy,9999)
	assert(game.progress.realm_clears.has(hard.id))
	game._leave_trial()
	await _settle()
	assert(game._location().distance_to(hard.point) < 3 and game.player.is_on_floor())
	var seam: Vector2 = hard.point + Vector2(Atlas.CELL.x*0.5,0)
	game._ground_teleport(seam-Vector2(1.5,0),-PI*0.5)
	await _settle()
	game.set_physics_process(false)
	for i in 55:
		game.player.velocity = Vector3(4,-2.5,0)
		game.player.move_and_slide()
		await physics_frame
	game.set_physics_process(true)
	assert(game._location().x > seam.x+1 and game.player.is_on_floor())
	var lake := Atlas.pond_shape(hard)
	var shore := Vector2(lake.x,lake.y)
	assert(game.landscape.ground_height(shore.x,shore.y) < Data.Journey.WATER_Y - 1.5)
	var border := Atlas.BOUNDS.end - Vector2(5,5)
	game._ground_teleport(border,0)
	await _settle()
	assert(game.player.is_on_floor() and game._location().distance_to(border) < 1)
	assert(game.landscape.frontier_view.chunks.size() <= 25)
	game._travel("home")
	await _settle()
	assert(game._area().contains("萝莉宗"))
	print("FRONTIER_OK area=100 cells=100 village/town/realm/demon=",kinds," realm=",hard.id," gap_hit=",Atlas.hit_damage(16,6,1))
	game.queue_free()
	await process_frame
	quit()
