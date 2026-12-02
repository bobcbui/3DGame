extends SceneTree

const Atlas := preload("res://games/cultivation/cultivation_map.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Stations := Data.Stations

var profile_path := "user://cultivation_station_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(60).timeout.connect(func():
		DirAccess.remove_absolute(save_path)
		push_error("Cultivation station checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_check_catalog())
	assert(_check_legacy())
	_open_session()
	assert(await _check_actor_grounding())
	assert(_check_directory())
	assert(await _check_contracts())
	assert(await _check_rubbings())
	assert(await _check_cast())
	assert(DirAccess.remove_absolute(save_path) == OK)
	print("MORPH_CULTIVATION_STATIONS_OK")
	quit()

func _check_actor_grounding() -> bool:
	var world := game.landscape
	for frame in 3:
		await physics_frame
	var residents := world.actors.values() + [world.guide, world.wolf_hunter, world.pine_master, world.pine_scout]
	for actor: MorphAvatar in residents:
		var floor := world._actor_floor(actor.global_position)
		assert(not floor.is_empty() and actor.has_meta("floor_normal"), actor.settings.name)
		assert(absf(actor.global_position.y - float(floor.position.y)) < 0.12, actor.settings.name)
		assert(actor.get_parent().has_node("FootContact"))
	return true

func _check_catalog() -> bool:
	assert(Stations.STATIONS.size() == 15 and Stations.RUBBINGS.size() == 16 and Stations.CAMPS.size() == 135)
	for id: String in Stations.STATIONS + Stations.RUBBINGS:
		assert((Data.site(id).has("actor") or id == "home") and Data.site(id).point is Vector2)
		assert(not (id in Stations.STATIONS and id in Stations.RUBBINGS))
	var camps_by_species := {}
	for camp: Dictionary in Stations.CAMPS.values():
		assert(camp.enemies.size() == 2 and camp.enemies[0].offset != camp.enemies[1].offset)
		for entry: Dictionary in camp.enemies:
			assert(entry.species == camp.species and entry.health > 0 and not entry.display_name.is_empty())
		camps_by_species[camp.species] = camps_by_species.get(camp.species, 0) + 1
	return camps_by_species.size() == 5

func _check_legacy() -> bool:
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 11, "travel_marker": "way_watch",
		"items": {"rubbing": 1, "route_rubbing": 1, "sage": 2}, "xp": 39, "spirit_stones": 55,
		"chapter_book": {"tracked": "echo_08", "records": {"echo_08": {"step": 1, "count": 1, "claimed": false}}},
		"waypoint_claims": ["way_watch", "way_pine_grove"], "deliveries": 2}, save_path) == OK)
	var old := Progress.new(save_path)
	assert(old.field_rubbings == ["way_watch", "archive"])
	assert(old.waypoint_claims == ["way_watch", "way_pine_grove"] and old.count("sage") == 2)
	assert(old.station_book.delivery_target.is_empty() and old.deliveries == 2)
	assert(old.chapter_book.tracked == "echo_08" and old.chapter_book.step_count("echo_08") == 1)
	assert(old.save() == OK and Profile.read_record(save_path).version >= 12)
	var resaved := Progress.new(save_path)
	assert(resaved.field_rubbings == old.field_rubbings and resaved.travel_marker == "way_watch")
	assert(resaved.chapter_book.snapshot() == old.chapter_book.snapshot())
	assert(resaved.xp == 39 and resaved.spirit_stones == 55 and resaved.count("rubbing") == 1)
	return DirAccess.remove_absolute(save_path) == OK

func _check_directory() -> bool:
	_press(KEY_L)
	_named("StationDirectoryButton").pressed.emit()
	assert(game.journal.active_page == "map")
	for id: String in Stations.STATIONS:
		assert(_named("AtlasDestination_" + id) != null)
	for id: String in Stations.RUBBINGS:
		assert(_named("AtlasDestination_" + id) == null)
	_named("AtlasDestination_home").pressed.emit()
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue")
	assert(_choice("接取驿路传书") != null and _choice("揭下巡猎悬赏") != null)
	_close_page()
	return true

func _check_contracts() -> bool:
	_talk("way_start")
	_choice("接取驿路传书").pressed.emit()
	var book := game.progress.station_book
	assert(book.delivery_origin == "way_start" and book.delivery_target == "forest")
	_reopen_actor("way_start")
	_choice("揭下巡猎悬赏").pressed.emit()
	var camp := book.bounty_camp
	assert(book.bounty_station == "way_start" and camp == _nearest_camp("way_start"))
	_close_page()
	_press(KEY_L)
	assert(_named("StationContractTravelButton") != null and _named("StationDeliveryTravelButton") != null)
	assert(_has_text(game.journal.page_content, "已击退 0 / 2") and _has_text(game.journal.page_content, "无时限"))
	_press(KEY_M)
	var map := _map()
	assert(map != null and map.station_target == Stations.CAMPS[camp].point)
	_close_page()

	_talk("snow")
	assert(_find_button(game.journal.page_content, "送达驿路传书") == null)
	assert(_find_button(game.journal.page_content, "结算驿站巡猎") == null)
	assert(book.delivery_target == "forest" and book.bounty_kills == 0)
	_close_page()
	_press(KEY_L)
	_named("StationDeliveryTravelButton").pressed.emit()
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue")
	var before_xp := game.progress.xp
	var before_stones := game.progress.spirit_stones
	_choice("送达驿路传书").pressed.emit()
	assert(book.deliveries == 1 and book.delivery_target.is_empty())
	assert(game.progress.spirit_stones == before_stones + 45 and game.progress.xp == before_xp + 18)
	_reopen_actor("forest")
	var expected := _nearest_unvisited("forest", book.visited)
	_choice("接取驿路传书").pressed.emit()
	var second_target := book.delivery_target
	assert(second_target == expected and second_target not in book.visited)
	_close_page()

	var other_camp := _nearest_camp("snow")
	assert(other_camp != camp)
	_move_to_camp(other_camp)
	var outsiders := _members(other_camp)
	assert(outsiders.size() == 2)
	var outsider_health := outsiders[0].health
	game._teleport(outsiders[0].position + Vector3.UP * 0.2, 0.0)
	_press(KEY_1)
	assert(outsiders[0].health < outsider_health)
	game._hit(outsiders[0], 9999)
	assert(book.bounty_kills == 0)
	game.journal.travel_requested.emit("frost")
	assert(game.in_trial and game.station_patrols.enemies.is_empty())
	game._hit(game.enemies[0], 9999)
	assert(book.bounty_kills == 0)
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(not game.in_trial)

	_press(KEY_L)
	_named("StationContractTravelButton").pressed.emit()
	assert(game._location().distance_to(Stations.CAMPS[camp].point) < 13.0)
	game.station_patrols.refresh(game._location())
	var members := _members(camp)
	assert(members.size() == 2)
	# Defeat the second member first to detect respawns keyed only by the count.
	var defeated := members[1].station_member
	var remaining := members[0].station_member
	assert(defeated == 1 and remaining == 0)
	game._hit(members[1], 9999)
	assert(book.bounty_kills == 1 and book.bounty_member_defeated(camp, defeated))
	var finished_session := game
	finished_session.queue_free()
	await finished_session.tree_exited
	_open_session()
	book = game.progress.station_book
	assert(book.delivery_target == second_target and book.bounty_camp == camp and book.bounty_kills == 1)
	_move_to_camp(camp)
	members = _members(camp)
	assert(members.size() == 1 and members[0].station_member == remaining)
	game._hit(members[0], 9999)
	assert(book.bounty_kills == 2 and book.bounty_target() == "way_start")
	_press(KEY_L)
	assert(_has_text(game.journal.page_content, "已击退 2 / 2"))
	_named("StationContractTravelButton").pressed.emit()
	_press(KEY_F)
	before_xp = game.progress.xp
	before_stones = game.progress.spirit_stones
	_choice("结算驿站巡猎").pressed.emit()
	assert(book.bounties == 1 and book.bounty_station.is_empty())
	assert(game.progress.spirit_stones == before_stones + 60 and game.progress.xp == before_xp + 24)
	_reopen_actor("way_start")
	assert(_find_button(game.journal.page_content, "结算驿站巡猎") == null)
	_choice("揭下巡猎悬赏").pressed.emit()
	assert(book.bounty_station == "way_start" and book.bounty_kills == 0)
	_move_to_camp(camp)
	assert(_members(camp).size() == 2)

	_talk(second_target)
	before_xp = game.progress.xp
	before_stones = game.progress.spirit_stones
	_choice("送达驿路传书").pressed.emit()
	assert(book.deliveries == 2 and book.delivery_target.is_empty())
	assert(game.progress.spirit_stones == before_stones + 70 and game.progress.xp == before_xp + 18)
	_close_page()
	return true

func _check_rubbings() -> bool:
	for id: String in Stations.RUBBINGS:
		_press(KEY_L)
		if not game.journal.show_field_rubbings:
			_named("FieldRubbingsToggleButton").pressed.emit()
		var destination := _named("RubbingDestination_" + id)
		assert(destination != null and "待拓印" in destination.text)
		destination.pressed.emit()
		_press(KEY_F)
		assert(game.journal.active_page == "dialogue", "No rubbing host at " + id)
		var caption := "拓印古碑" if id == "archive" else "拓印题记"
		var before_xp := game.progress.xp
		var before_stones := game.progress.spirit_stones
		_choice(caption).pressed.emit()
		assert(id in game.progress.field_rubbings)
		assert(game.progress.xp == before_xp + 12 and game.progress.spirit_stones == before_stones + 24)
		_reopen_actor(id)
		assert(_find_button(game.journal.page_content, caption) == null)
		_close_page()
		await process_frame
	_press(KEY_L)
	assert(_has_text(game.journal.page_content, "拓印 16 / 16"))
	assert("已收录" in _named("RubbingDestination_way_watch").text)
	_close_page()
	var saved := Progress.new(save_path)
	assert(saved.field_rubbings.size() == 16 and saved.count("rubbing") == 1 and saved.count("route_rubbing") == 15)
	assert(saved.station_book.deliveries == 2 and saved.station_book.bounties == 1)
	return true

func _check_cast() -> bool:
	var found_species := {}
	for id: String in Stations.CAMPS:
		var species: String = Stations.CAMPS[id].species
		if found_species.has(species):
			continue
		_move_to_camp(id)
		var members := _members(id)
		assert(members.size() == 2)
		if species == "human":
			for member in members:
				assert(member.fighter_avatar is Avatar and member.fighter_avatar.skeleton != null)
			assert(members[0].fighter_avatar.settings != members[1].fighter_avatar.settings)
		else:
			for member in members:
				assert(_has_species(member, species), "Missing beast model for " + species)
		found_species[species] = true
		await process_frame
		if found_species.size() == 5:
			break
	assert(found_species.size() == 5)
	return true

func _nearest_camp(site: String) -> String:
	var position: Vector2 = Data.site(site).point
	var choice := ""
	var closest := INF
	for id: String in Stations.CAMPS:
		var distance := position.distance_squared_to(Stations.CAMPS[id].point)
		if distance < closest:
			closest = distance
			choice = id
	return choice

func _nearest_unvisited(origin: String, visited: Array[String]) -> String:
	var point: Vector2 = Data.site(origin).point
	var choice := ""
	var closest := INF
	for id: String in Stations.STATIONS:
		if id in visited or id == origin:
			continue
		var distance := point.distance_squared_to(Data.site(id).point)
		if distance < closest:
			closest = distance
			choice = id
	return choice

func _open_session() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.defaults()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _talk(site: String) -> void:
	game.journal.travel_requested.emit(site)
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue", "No dialogue at " + site)

func _reopen_actor(site: String) -> void:
	_close_page()
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue", "Cannot return to dialogue at " + site)

func _move_to_camp(id: String) -> void:
	_close_page()
	game._ground_teleport(Stations.CAMPS[id].point, 0.0)
	game.station_patrols.refresh(game._location())

func _members(id: String) -> Array[Enemy]:
	var members: Array[Enemy] = []
	for member in game.station_patrols.enemies:
		if member.station_camp == id:
			members.append(member)
	return members

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)

func _close_page() -> void:
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _named(name: String) -> Button:
	return game.journal.page_content.find_child(name, true, false) as Button

func _choice(caption: String) -> Button:
	var choice := _find_button(game.journal.page_content, caption)
	assert(choice != null and not choice.disabled, "Missing dialogue action " + caption)
	return choice

func _find_button(parent: Node, caption: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text == caption:
			return child
		var choice := _find_button(child, caption)
		if choice != null:
			return choice
	return null

func _has_text(parent: Node, caption: String) -> bool:
	for child in parent.get_children():
		if child is Label and caption in child.text:
			return true
		if _has_text(child, caption):
			return true
	return false

func _map() -> Atlas:
	for child in game.journal.page_content.get_children():
		if child is Atlas:
			return child
	return null

func _has_species(root_node: Node, species: String) -> bool:
	if root_node.has_meta("species") and root_node.get_meta("species") == species:
		return true
	for child in root_node.get_children():
		if _has_species(child, species):
			return true
	return false
