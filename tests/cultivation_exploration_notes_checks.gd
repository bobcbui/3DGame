extends SceneTree

const Atlas := preload("res://games/cultivation/cultivation_map.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Help := preload("res://games/cultivation/cultivation_help.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WalkRoute := preload("res://games/cultivation/cultivation_walk_route.gd")
const START := Vector2(18.0, 15.0)
const NOTE_SITES := ["archive", "way_watch"]

var game: Session
var profile_path := "user://cultivation_exploration_note_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var save_path := profile_path.get_basename() + ".cultivation.json"
var legacy_profile := profile_path.get_basename() + "_legacy.json"
var legacy_save := legacy_profile.get_basename() + ".cultivation.json"
var walking_marker := Vector2.INF

func _initialize() -> void:
	create_timer(52.0, true, false, true).timeout.connect(func():
		_remove_fixtures()
		push_error("Cultivation exploration notes checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	Engine.time_scale = 1.55
	assert(_check_legacy_values())
	assert(_check_rubbing_catalog())
	await _mount(profile_path)
	assert(await _check_world_regions())
	assert(await _check_atlas_inspector())
	assert(await _check_atlas_input())
	await _unmount()
	await _mount(profile_path)
	assert(await _check_walking_arrival())
	game.set_process(false)
	assert(await _check_first_rewards_and_ground_reader())
	assert(await _check_journal_reader(save_path))
	await _unmount()
	await _mount(profile_path)
	game.set_process(false)
	assert(game.progress.field_rubbings == NOTE_SITES and game.progress.count("rubbing") == 1
		and game.progress.count("route_rubbing") == 1)
	assert(await _check_journal_reader(save_path))
	await _unmount()
	await _mount(legacy_profile)
	game.set_process(false)
	assert(game.progress.field_rubbings.size() == 2)
	assert(await _check_journal_reader(legacy_save))
	await _unmount()
	_remove_fixtures()
	print("MORPH_CULTIVATION_EXPLORATION_NOTES_OK")
	quit()

func _check_legacy_values() -> bool:
	var fixture := {"format": Progress.FORMAT, "version": 19, "travel_marker": "forest"}
	for invalid: Variant in [[Data.MAP_LIMIT + 0.1, 0.0], [80.0, -Data.MAP_LIMIT - 1.0], ["18", 11], [18], {}]:
		fixture["travel_marker_point"] = invalid
		assert(Profile.write_record(fixture, legacy_save) == OK)
		var progress := Progress.new(legacy_save)
		assert(progress.travel_marker == "forest" and not progress.travel_marker_point.is_finite())
		assert(progress.marker_position() == Data.site("forest").point)
	fixture["travel_marker_point"] = [16.5, 22.75]
	assert(Profile.write_record(fixture, legacy_save) == OK)
	var conflicting := Progress.new(legacy_save)
	assert(conflicting.marker_position() == Data.site("forest").point and not conflicting.travel_marker_point.is_finite())
	fixture["travel_marker"] = "invalid_site"
	fixture["travel_marker_point"] = [10000, -10000]
	assert(Profile.write_record(fixture, legacy_save) == OK)
	assert(not Progress.new(legacy_save).marker_position().is_finite())
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 11, "travel_marker": "forest",
		"waypoint_claims": ["way_watch"], "items": {"rubbing": 1, "route_rubbing": 1},
		"xp": 37, "spirit_stones": 43}, legacy_save) == OK)
	return true

func _check_rubbing_catalog() -> bool:
	assert(Data.Stations.RUBBINGS.size() == 20)
	var notes := {}
	for id: String in Data.Stations.RUBBINGS:
		var note := Data.Stations.rubbing_note(id)
		assert(not note.is_empty() and not notes.has(note), id)
		notes[note] = id
	return Data.Stations.rubbing_note("invalid_site").is_empty()

func _check_world_regions() -> bool:
	assert(Data.WORLD_REGIONS.size() == 10 and game._ground_region == "云岭")
	for id: String in Data.Cities.SITES:
		assert(Data.world_region_at(Data.city_gate_point(id)) == Data.Cities.SITES[id].region, id)
	assert("practice" in Help.find_sites("雁原") and "trial" in Help.find_sites("青岚 秘境"))
	assert(Data.world_region_at(Vector2(19, 14)) == "雁原")
	assert(Data.world_region_at(Vector2(19, 14), "青岚", Session.REGION_CROSSING_MARGIN) == "青岚")
	game._ground_teleport(Vector2(16, 14), 0.0)
	game.journal.notify("从青岚出发")
	assert(await _wait(game.player.is_on_floor, 50, "Player did not reach the region boundary approach"))
	var walk := InputEventKey.new()
	walk.keycode = KEY_D
	walk.physical_keycode = KEY_D
	walk.pressed = true
	Input.parse_input_event(walk)
	var crossed := await _wait(func(): return game._ground_region == "雁原", 110, "Walking did not cross into 雁原")
	walk = walk.duplicate()
	walk.pressed = false
	Input.parse_input_event(walk)
	assert(crossed and game.journal.notice_label.text == "进入雁原 · 长旗草坡")
	game.journal.notify("保留当前提示")
	await physics_frame
	await physics_frame
	assert(game.journal.notice_label.text == "保留当前提示")
	var clearing := Vector2.INF
	for z in range(-78, -24, 2):
		for x in range(20, 78, 2):
			var point := Vector2(x, z)
			if Data.world_region_at(point) == "松海" and Data.Journey.coast_distance(point) < -6 and game.landscape.region_at(point).is_empty():
				clearing = point
				break
		if clearing.is_finite():
			break
	assert(clearing.is_finite())
	game._ground_teleport(clearing, 0.0)
	assert(game._ground_region == "松海" and "松海野外" == game._area())
	assert(await _wait(func(): return game.player.is_on_floor() and game.journal.title_label.text == "松海野外",
		50, "The HUD did not show the remote region after landing"))
	assert(game.journal.minimap._region == "松海野外")
	assert(game.journal.notice_label.text == "保留当前提示", "A direct travel replaced the current notification")
	game._ground_teleport(Session.START_POINT, 0.0)
	return true

func _check_atlas_inspector() -> bool:
	_press(KEY_M)
	assert(game.journal.active_page == "map")
	await process_frame
	await process_frame
	assert(_chart().detail_mode, "A new atlas should show the selected location")
	await _click(_button("AtlasInspectButton"))
	assert(not _chart().detail_mode)
	var forest: Vector2 = Data.site("forest").point
	await _atlas_click(forest, MOUSE_BUTTON_LEFT, "forest")
	assert(game.journal.active_page.is_empty() and game._location().distance_to(forest) < 2.5,
		"Single-click quick travel did not work on a fresh atlas")
	_press(KEY_M)
	if not _button("AtlasInspectButton").button_pressed:
		await _click(_button("AtlasInspectButton"))
	assert(_chart().detail_mode)
	var before := game.player.position
	await _atlas_click(forest, MOUSE_BUTTON_LEFT, "forest")
	assert(_inspecting("forest", before))
	assert("青篁村" in _atlas_label("AtlasDetailTitle").text)
	assert("米" in _atlas_label("AtlasDetailDistance").text)
	assert(await _check_atlas_routes(before))
	assert(await _check_atlas_overlap(before))
	assert(await _check_atlas_search(before))
	assert(await _check_inspected_point(before))

	await _atlas_click(forest, MOUSE_BUTTON_LEFT, "forest")
	assert(_inspecting("forest", before))
	await _click(_button("AtlasDetailMarker"), true)
	assert(game.progress.travel_marker == "forest" and _inspecting("forest", before))
	await _atlas_click(forest, MOUSE_BUTTON_RIGHT, "forest")
	assert(not game.progress.marker_position().is_finite() and game.player.position == before)
	await _click(_button("AtlasDetailRoute_way_start"), true)
	assert(_inspecting("way_start", before))
	await _click(_button("AtlasDetailTravel"), true)
	var destination: Vector2 = Data.site("way_start").point
	assert(game.journal.active_page.is_empty() and game._location().distance_to(destination) < 2.5)
	_press(KEY_F1)
	var help := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(game.journal.active_page == "help" and help != null)
	help.text = "重叠"
	help.text_changed.emit(help.text)
	assert(game.journal.page_content.find_children("*", "Label", true, false).any(
		func(entry: Label): return "地点详情与相连驿路" in entry.text))
	help.text = "州界"
	help.text_changed.emit(help.text)
	assert(game.journal.page_content.find_children("*", "Label", true, false).any(
		func(entry: Label): return "九地地界与所在区域" in entry.text))
	_close()
	return true

func _check_atlas_routes(before: Vector3) -> bool:
	assert("way_start" in Data.waypoint_links("forest"))
	var route := _button("AtlasDetailRoute_way_start")
	assert("回钟渡" in route.text)
	await _click(route, true)
	assert(_inspecting("way_start", before))
	assert("回钟渡" in _atlas_label("AtlasDetailTitle").text)
	var chart := _chart()
	assert(chart.routes.any(func(edge: Array): return "way_start" in edge and "forest" in edge))
	var closest: Button
	for choice: Button in game.journal.page_content.find_children("AtlasDetailNearby_*", "Button", true, false):
		if choice.is_visible_in_tree() and not choice.disabled:
			closest = choice
			break
	assert(closest != null, "Selected site lacks nearby place details")
	var nearby := str(closest.name).trim_prefix("AtlasDetailNearby_")
	await _click(closest, true)
	return _inspecting(nearby, before)

func _check_atlas_overlap(before: Vector3) -> bool:
	var chart := _chart()
	game.journal.scroll.ensure_control_visible(chart)
	await process_frame
	var local := _overlapping_pixel(chart)
	assert(local.is_finite(), "No overlapping hit areas found on the live atlas")
	var candidates := chart.detail_candidates_at(local)
	var pixel := chart.get_global_transform() * local
	_motion(pixel)
	assert(root.gui_get_hovered_control() == chart)
	_mouse_click(pixel, MOUSE_BUTTON_LEFT)
	await process_frame
	var first := _chart().detail_site
	assert(first in candidates and _inspecting(first, before))
	chart = _chart()
	_motion(pixel)
	assert(root.gui_get_hovered_control() == chart)
	_mouse_click(pixel, MOUSE_BUTTON_LEFT)
	await process_frame
	var second := _chart().detail_site
	assert(second != first and second in candidates and _inspecting(second, before))
	await _click(_button("AtlasDetailOverlap_" + first), true)
	return _inspecting(first, before)

func _overlapping_pixel(chart: Atlas) -> Vector2:
	var sites := chart.sites.values()
	for index in sites.size():
		var first := chart._project(sites[index].point)
		for other in range(index + 1, sites.size()):
			var midpoint := first.lerp(chart._project(sites[other].point), 0.5)
			if chart.detail_candidates_at(midpoint).size() >= 2:
				return midpoint
	return Vector2.INF

func _check_atlas_search(before: Vector3) -> bool:
	var search := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "霁雪冰窟"
	search.text_changed.emit(search.text)
	await _click(_button("AtlasDestination_frost"), true)
	assert(game.journal.active_page == "map" and game.player.position == before and not game.in_trial)
	assert("霁雪冰窟" in _atlas_label("AtlasDetailTitle").text)
	var entrance := _atlas_label("AtlasDetailEntrance").text
	assert("冰窟洞口" in entrance and "F" in entrance)
	await _click(_button("AtlasDetailMarker"), true)
	assert(_has_free_marker(Data.Commissions.DEN_POINT), "The inspected Frost route marker did not point at the physical entrance")
	assert(game.journal.active_page == "map" and game.player.position == before)
	await _click(_button("AtlasDetailMarker"), true)
	assert(not game.progress.marker_position().is_finite())
	search.text = "逆晷砂坛"
	search.text_changed.emit(search.text)
	search.grab_focus()
	_press(KEY_ENTER)
	await process_frame
	assert(game.journal.active_page == "map" and game.player.position == before and not game.in_trial)
	assert("逆晷砂坛" in _atlas_label("AtlasDetailTitle").text)
	assert("入口" in _atlas_label("AtlasDetailEntrance").text)
	var expected := Vector2(before.x, before.z).distance_to(Data.site("sand").point)
	assert("%d" % roundi(expected) in _atlas_label("AtlasDetailDistance").text)
	return true

func _check_inspected_point(before: Vector3) -> bool:
	var search := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	if not search.text.is_empty():
		await _click(_button("AtlasListButton"))
	var point := _blank_spot(_chart(), [Vector2(35, 3), Vector2(57, -3), Vector2(43, 48), Vector2(-30, 4)])
	assert(point.is_finite())
	await _atlas_click(point, MOUSE_BUTTON_LEFT, "")
	assert(game.journal.active_page == "map" and game.player.position == before and not game.progress.marker_position().is_finite())
	var region := Data.world_region_at(game.journal._atlas_point)
	assert(_atlas_label("AtlasPointRegion").text == "%s · %s" % [region, Data.WORLD_REGIONS[region]])
	await _click(_button("AtlasDetailMarker"), true)
	assert(_has_free_marker(point) and game.player.position == before)
	await _atlas_click(point, MOUSE_BUTTON_RIGHT, "")
	return not game.progress.marker_position().is_finite()

func _inspecting(site: String, before: Vector3) -> bool:
	return game.journal.active_page == "map" and _chart().detail_site == site and game.player.position == before

func _atlas_label(id: String) -> Label:
	var control := game.journal.page_content.find_child(id, true, false) as Label
	assert(control != null and control.is_visible_in_tree(), id)
	return control

func _check_atlas_input() -> bool:
	game._ground_teleport(START, 0.0)
	assert(await _wait(game.player.is_on_floor, 50, "Player failed to reach the staging ground"))
	_press(KEY_M)
	assert(game.journal.active_page == "map")
	await process_frame
	await process_frame
	if _chart().detail_mode:
		await _click(_button("AtlasInspectButton"))
	assert(not _chart().detail_mode)
	var start := game.player.position
	var direct_point := _blank_spot(_chart(), [Vector2(35, 3), Vector2(57, -3), Vector2(43, 48), Vector2(-30, 4)])
	var preview_point := _blank_spot(_chart(), [Vector2(5, -21), Vector2(54, 40), Vector2(-40, 2), Vector2(-63, 42)])
	walking_marker = _walkable_chart_spot()
	assert(direct_point.is_finite() and preview_point.is_finite() and walking_marker.is_finite())
	assert(direct_point.distance_to(preview_point) > 5.0)
	var forest: Vector2 = Data.site("forest").point

	await _atlas_click(forest, MOUSE_BUTTON_RIGHT, "forest")
	assert(game.progress.travel_marker == "forest" and not game.progress.travel_marker_point.is_finite())
	assert(game.journal.tracked_site == forest)
	await _atlas_click(direct_point, MOUSE_BUTTON_RIGHT, "")
	assert(_has_free_marker(direct_point))
	assert(game.journal.active_page == "map" and game.player.position == start)
	var first_record := FileAccess.get_file_as_string(save_path)
	var edge := Vector2(8.0, 8.0)
	var chart := _chart()
	assert(not chart._map_rect().has_point(edge) and chart._site_at(edge).is_empty())
	_mouse_click(chart.get_global_transform() * edge, MOUSE_BUTTON_RIGHT)
	_mouse_click(chart.get_global_transform() * edge, MOUSE_BUTTON_LEFT)
	await process_frame
	assert(_has_free_marker(direct_point) and FileAccess.get_file_as_string(save_path) == first_record)

	await _atlas_click(preview_point, MOUSE_BUTTON_LEFT, "")
	assert(_has_free_marker(direct_point) and FileAccess.get_file_as_string(save_path) == first_record)
	assert(game.player.position == start)
	await _click(_button("AtlasMarkPoint"))
	assert(_has_free_marker(preview_point))
	await _atlas_click(preview_point, MOUSE_BUTTON_RIGHT, "")
	assert(not game.progress.marker_position().is_finite())

	await _atlas_click(direct_point, MOUSE_BUTTON_RIGHT, "")
	await _atlas_click(forest, MOUSE_BUTTON_RIGHT, "forest")
	assert(game.progress.travel_marker == "forest" and not game.progress.travel_marker_point.is_finite())
	await _atlas_click(forest, MOUSE_BUTTON_RIGHT, "forest")
	assert(not game.progress.marker_position().is_finite())
	await _atlas_click(preview_point, MOUSE_BUTTON_RIGHT, "")
	await _click(_button("ClearTravelMarker"))
	_hold_key(KEY_W, false)
	assert(not game.progress.marker_position().is_finite() and not game.journal.tracked_site.is_finite())

	await _atlas_click(walking_marker, MOUSE_BUTTON_RIGHT, "")
	assert(_has_free_marker(walking_marker) and game.player.position == start)
	var saved := Profile.read_record(save_path)
	assert(str(saved.get("travel_marker", "")).is_empty())
	assert((saved.get("travel_marker_point", []) as Array).size() == 2)
	assert(Vector2(saved.travel_marker_point[0], saved.travel_marker_point[1]).distance_to(walking_marker) < 0.02)
	_close()
	return true

func _check_walking_arrival() -> bool:
	assert(_has_free_marker(walking_marker))
	assert(await _wait(game.player.is_on_floor, 50, "Reloaded player did not settle"))
	var start := game._location()
	assert(start.distance_to(START) < 0.25)
	var direction := start.direction_to(walking_marker)
	game.yaw = atan2(-direction.x, -direction.y)
	game.pitch = 0.48
	game.distance = 7.65
	game._update_camera(1.0)
	_hold_key(KEY_W, true)
	var prior := start
	for frame in 130:
		await physics_frame
		var point := game._location()
		assert(point.distance_to(prior) < 0.40, "Walking to the route marker teleported the player")
		prior = point
		if not game.progress.marker_position().is_finite():
			assert(point.distance_to(walking_marker) < 1.31 and point.distance_to(start) > 1.55)
			break
		assert(_has_free_marker(walking_marker))
	_hold_key(KEY_W, false)
	assert(not game.progress.marker_position().is_finite() and not game.journal.tracked_site.is_finite())
	assert(not Progress.new(save_path).marker_position().is_finite(), "Arrival did not clear the saved waypoint")
	return true

func _check_first_rewards_and_ground_reader() -> bool:
	for id: String in NOTE_SITES:
		await _open_collection()
		assert(_optional_button("RubbingRead_" + id) == null)
		var destination := _button("RubbingDestination_" + id)
		assert("待拓印" in destination.text)
		await _click(destination, true)
		_press(KEY_F)
		assert(game.journal.active_page == "dialogue", id)
		var first_label := "拓印古碑" if id == "archive" else "拓印题记"
		assert(_dialogue_choice("重读题记") == null)
		var first := _dialogue_choice(first_label)
		assert(first != null)
		var before := _facts()
		await _click(first, true)
		assert(game.progress.field_rubbings.count(id) == 1)
		assert(game.progress.spirit_stones == int(before.stones) + 24 and game.progress.xp == int(before.xp) + 12)
		var note := Data.Stations.rubbing_note(id)
		assert(note in _dialogue_text() and "山河志已收录" in _dialogue_text())
		_close()

		_press(KEY_F)
		assert(game.journal.active_page == "dialogue" and _dialogue_choice(first_label) == null)
		var after := _facts()
		var stored := FileAccess.get_file_as_string(save_path)
		await _click(_dialogue_choice("重读题记"), true)
		assert(_dialogue_text() == note and _facts() == after)
		assert(FileAccess.get_file_as_string(save_path) == stored)
		await _click(_dialogue_choice("返回交谈"), true)
		assert(_dialogue_choice("重读题记") != null and _dialogue_choice(first_label) == null)
		_close()
		assert(_facts() == after and FileAccess.get_file_as_string(save_path) == stored)
	return true

func _check_journal_reader(path: String) -> bool:
	await _open_collection()
	var before := _facts()
	var stored := FileAccess.get_file_as_string(path)
	var point := game.player.position
	assert(_optional_button("RubbingRead_way_beacon") == null)
	for id: String in NOTE_SITES:
		assert("已收录" in _button("RubbingDestination_" + id).text)
		var reader := _button("RubbingRead_" + id)
		await _click(reader, true)
		assert(game.journal.active_page == "quest" and game.player.position == point)
		var note := game.journal.find_child("RubbingNote_" + id, true, false) as Label
		assert(note != null and note.is_visible_in_tree() and note.text == Data.Stations.rubbing_note(id))
		await _click(_button("RubbingClose_" + id), true)
		assert(game.journal.active_page == "quest" and reader.is_visible_in_tree() and reader.has_focus())
		assert(game.journal.find_child("RubbingNote_" + id, true, false) == null)
		assert(_facts() == before and FileAccess.get_file_as_string(path) == stored)
	_close()
	return true

func _open_collection() -> void:
	_press(KEY_L)
	if game.journal.quest_section != "行旅":
		await _click(_button("QuestCategory_行旅"))
	assert(game.journal.active_page == "quest")
	if not game.journal.show_field_rubbings:
		await _click(_button("FieldRubbingsToggleButton"), true)

func _has_free_marker(point: Vector2) -> bool:
	return (game.progress.travel_marker.is_empty() and game.progress.travel_marker_point.distance_to(point) < 0.025
		and game.progress.marker_position().distance_to(point) < 0.025 and game.journal.tracked_site.distance_to(point) < 0.025)

func _walkable_chart_spot() -> Vector2:
	var chart := _chart()
	var search := WalkRoute.Search.new(game)
	for point: Vector2 in [Vector2(18, 11), Vector2(21, 11), Vector2(22, 12), Vector2(22, 17),
		Vector2(19, 20), Vector2(23, 13), Vector2(18, 9), Vector2(14, 20)]:
		var floor: Vector3 = search.open_point(point)
		if floor.is_finite() and _blank_spot(chart, [point]).is_finite():
			if not WalkRoute.find(game, game.player.position, floor).is_empty():
				return point
	return Vector2.INF

func _blank_spot(chart: Atlas, candidates: Array) -> Vector2:
	for point: Vector2 in candidates:
		var local := chart._project(point)
		if chart._map_rect().has_point(local) and chart._site_at(local).is_empty():
			return point
	return Vector2.INF

func _chart() -> Atlas:
	var chart := game.journal.page_content.find_child("AtlasChart", true, false) as Atlas
	assert(chart != null and chart.is_visible_in_tree(), "World atlas is not visible")
	return chart

func _atlas_click(point: Vector2, button: MouseButton, expected_site: String) -> void:
	await process_frame
	var chart := _chart()
	var local := chart._project(point)
	assert(chart._map_rect().has_point(local) and chart._site_at(local) == expected_site)
	var pixel := chart.get_global_transform() * local
	_motion(pixel)
	assert(root.gui_get_hovered_control() == chart, "Pointer is not over the atlas")
	_mouse_click(pixel, button)
	await process_frame

func _dialogue_choice(caption: String) -> Button:
	for node in game.journal.page_content.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == caption:
			return button
	return null

func _dialogue_text() -> String:
	var label := game.journal.find_child("DialogueText", true, false) as Label
	assert(label != null and label.is_visible_in_tree())
	return label.text

func _facts() -> Dictionary:
	return {"xp": game.progress.xp, "stones": game.progress.spirit_stones,
		"items": game.progress.items.duplicate(true), "rubbings": game.progress.field_rubbings.duplicate(),
		"commission": game.progress.commission_book.snapshot()}

func _mount(path: String) -> void:
	game = Session.new()
	game.profile_path = path
	game.character_data = Profile.validate({"name": "行旅题记试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path == path.get_basename() + ".cultivation.json")
	assert(game.settings.settings_path == path.get_basename() + ".cultivation.settings.cfg")
	await process_frame
	await physics_frame

func _unmount() -> void:
	game.queue_free()
	await game.tree_exited

func _remove_fixtures() -> void:
	for fixture: String in [profile_path, legacy_profile]:
		for suffix: String in [".cultivation.json", ".cultivation.settings.cfg", ".party.json"]:
			var path := fixture.get_basename() + suffix
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _close() -> void:
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _optional_button(id: String) -> Button:
	return game.journal.find_child(id, true, false) as Button

func _button(id: String) -> Button:
	var control := _optional_button(id)
	assert(control != null, id)
	return control

func _click(control: Button, scroll_to_control := false) -> void:
	assert(control != null)
	await process_frame
	if scroll_to_control:
		game.journal.scroll.ensure_control_visible(control)
		await process_frame
	assert(control.is_visible_in_tree() and not control.disabled, str(control.name))
	var pixel := control.get_global_rect().get_center()
	assert(root.get_visible_rect().has_point(pixel), str(control.name))
	_motion(pixel)
	var hovered := root.gui_get_hovered_control()
	assert(hovered == control or (hovered != null and control.is_ancestor_of(hovered)), str(control.name))
	_mouse_click(pixel, MOUSE_BUTTON_LEFT)
	await process_frame

func _wait(check: Callable, frames: int, failure: String) -> bool:
	for frame in frames:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)

func _motion(pixel: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	root.push_input(event, true)

func _mouse_click(pixel: Vector2, button: MouseButton) -> void:
	_motion(pixel)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pixel
		event.global_position = pixel
		event.button_index = button
		event.button_mask = (1 << (button - 1)) if down else 0
		event.pressed = down
		root.push_input(event, true)

func _hold_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
