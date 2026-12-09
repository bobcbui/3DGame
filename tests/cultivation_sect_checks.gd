extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Sect := Data.Sect
const Wild := preload("res://games/cultivation/cultivation_wild_arena.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")

var game: Session

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = Session.new()
	game.character_data = Profile.defaults()
	game.profile_path = ""
	root.add_child(game)
	if not game.initial_content_built: await game.initial_content_ready
	for i in 12: await physics_frame
	assert(game._in_sect() and game._area() == Sect.TITLE and game.player.is_on_floor())
	assert(game.landscape.sect_disciples.size() == 2)
	_check_summit_grounds()
	for camp: Dictionary in Data.Stations.CAMPS.values():
		assert(not Sect.GROUNDS.grow(2.1).has_point(camp.point), str(camp))
	_check_shared_safety()
	assert(game._combat_enemies().is_empty())
	var hp := game.health
	game._apply_enemy_damage(50, null, false)
	assert(game.health == hp)
	var path := "user://sect-check-%d.json" % OS.get_process_id()
	_check_relocated_checkpoint(path)
	game.progress.path = path
	game.journal.open_page("quest")
	_press("去找桃枝")
	assert(game.journal.active_page.is_empty() and game._near(Sect.RECEPTION))
	game._interact()
	assert(game.progress.welcome == Sect.Welcome.VISITING and game.journal.active_page == "dialogue")
	game.journal.open_page("map")
	assert(game.progress.visited_map)
	game.journal.open_page("quest")
	var toggle := game.journal.page_content.find_child("GuideToggle", true, false) as Button
	toggle.pressed.emit()
	game.journal.open_page("bag")
	assert(game.progress.guide_skipped and not game.progress.visited_bag)
	game.journal.close_page()
	game._ground_teleport(Data.GUIDE + Vector2(0, 1.2), 0.0)
	game._interact()
	assert(game.progress.stage == Data.Quest.DEWDROPS and game.progress.guide_skipped)
	game.journal.close_page()
	game._ground_teleport(Sect.TAILOR + Vector2(0, 1.2), 0.0)
	game._interact()
	_press("接下试衣任务")
	_press("打开衣橱")
	assert(game.journal.active_page == "wardrobe")
	game.journal.wardrobe_apply_requested.emit({"head":"jade_pin"})
	assert(game.progress.tailoring == Sect.Tailoring.FITTED)
	game.journal.close_page()
	game._interact()
	_press("领取绯樱门佩")
	game._claim_tailoring()
	assert(game.progress.count(Sect.SASH) == 1)
	game._apply_wardrobe({"waist":Sect.SASH})
	assert(game.wardrobe_view.views.has("waist"))
	game.journal.close_page()
	game._toggle_guide()
	game.journal.open_page("bag")
	assert(game.progress.visited_bag and not game.progress.guide_complete())
	game.journal.close_page()
	game._ground_teleport(Sect.RECEPTION, 0)
	game._interact()
	assert(game.progress.guide_complete())
	var saved := Progress.new(path)
	assert(saved.guide_complete() and saved.tailoring == Sect.Tailoring.REWARDED and saved.count(Sect.SASH) == 1)
	assert(saved.wardrobe_outfit().waist == Sect.SASH)
	game.journal.close_page()
	game._travel("trial")
	assert(game.in_trial and not game._in_sect() and not game._combat_enemies().is_empty())
	game.progress.path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("SECT_OK: protected grounds, optional induction, independent skill and outfit quests, wearable reward, save and realm")
	quit()

func _check_summit_grounds() -> void:
	assert(game.player.position.y >= 58.9 and game._ground_region == "云岭")
	var lot := Sect.BUILDING_GROUND
	var level := game.landscape.ground_height(lot.get_center().x, lot.get_center().y)
	var lowest := INF
	var highest := -INF
	var space := game.landscape.get_world_3d().direct_space_state
	for x in range(int(Sect.GROUNDS.position.x), int(Sect.GROUNDS.end.x) + 1, 2):
		for z in range(int(Sect.GROUNDS.position.y), int(Sect.GROUNDS.end.y) + 1, 2):
			var floor_y := game.landscape.ground_height(x, z)
			lowest = minf(lowest, floor_y)
			highest = maxf(highest, floor_y)
			if lot.has_point(Vector2(x, z)):
				assert(absf(floor_y - level) < 0.02)
				var ray := PhysicsRayQueryParameters3D.create(Vector3(x, level + 6, z), Vector3(x, level - 0.5, z), 1)
				var hit := space.intersect_ray(ray)
				assert(not hit.is_empty() and absf(hit.position.y - level) < 0.02 and hit.normal.y > 0.995, "Plot at %s floor %f hit %s" % [Vector2(x,z),level,hit])
	assert(highest - lowest > 10.0)
	for actor in game.landscape.sect_disciples + [game.landscape.guide]:
		var pos: Vector3 = actor.global_position
		assert(Sect.contains(pos) and absf(pos.y - game.landscape.ground_height(pos.x, pos.z)) < 0.35)
	assert(not Sect.contains(Vector3.ZERO) and not Sect.OLD_GROUNDS.has_point(game._location()))

func _check_relocated_checkpoint(path: String) -> void:
	for point: Vector2 in [Vector2(2, 7.5), Data.HERBS[1]]:
		var record := {"format": Progress.FORMAT, "version": 25, "stage": Data.Quest.REPORT, "sect_map": true,
			"journey_checkpoint": {"point": [point.x, point.y], "facing": 0.42, "health": 68.0, "qi": 54.0}}
		assert(Profile.write_record(record, path) == OK)
		var migrated := Progress.new(path)
		var expected := point + Sect.COURT if Sect.OLD_GROUNDS.has_point(point) else point
		assert(migrated.journey_checkpoint.point.is_equal_approx(expected) and migrated.journey_checkpoint.health == 68)
		assert(migrated.stage == Data.Quest.REPORT and migrated.visited_map and migrated.save() == OK)
		assert(Progress.new(path).journey_checkpoint.point.is_equal_approx(expected))

func _check_shared_safety() -> void:
	var arena := Wild.new()
	root.add_child(arena)
	arena.setup(game.landscape.road_height_at)
	var camp: Vector2 = Data.Stations.CAMPS["station_camp_01"].point
	var outdoors := game._ground_landing_point(camp)
	arena.sync_actor(1, {"world":true, "point":outdoors, "facing":0.0}, game._combat_build())
	arena.tick(0.016)
	var foes := arena.combat_enemies(1)
	assert(not foes.is_empty())
	var foe := foes[0]
	var target_hp := foe.health
	var actor := arena.actors[1]
	var hp := actor.health
	arena.sync_actor(1, {"world":true, "point":game.player.position, "facing":0.0})
	assert(arena.combat_enemies(1).is_empty() and not foe.patrol_can_target(actor.position))
	assert(not arena.attack_selected(1, foe.station_camp))
	arena.hit_enemy(foe, 15, 1)
	arena._damage(actor, 15, foe)
	assert(actor.health == hp and foe.health == target_hp)
	arena.sync_actor(1, {"world":true, "point":outdoors, "facing":0.0})
	arena._damage(actor, 15, foe)
	assert(actor.health < hp)
	arena.queue_free()

func _press(caption: String) -> void:
	for button: Button in game.journal.page_content.find_children("*", "Button", true, false):
		if button.text == caption:
			button.pressed.emit()
			return
	assert(false, caption)

