extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Profile := preload("res://scripts/character_profile.gd")
var game: Session

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = Session.new()
	game.character_data = Profile.defaults()
	game.profile_path = ""
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 5: await physics_frame
	game.progress.path = "user://bend-test-%d.json" % Time.get_ticks_usec()
	await _check_commission()
	_check_bridge()
	await _walk_bridge()
	_check_vistas()
	await _check_footing()
	DirAccess.remove_absolute(game.progress.path)
	game.free()
	print("SPRING_BEND_OK")
	quit()

func _press_f() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_F
	press.physical_keycode = KEY_F
	press.pressed = true
	game._input(press)

func _choose(caption: String) -> void:
	for choice: Node in game.journal.page_content.find_children("*","Button",true,false):
		if choice.text == caption:
			choice.pressed.emit()
			return
	assert(false,"Missing dialogue action: "+caption)

func _assert_tracking(target: Vector2, hint: String) -> void:
	assert(Progress.new(game.progress.path).tracked_herb_point() == target)
	assert(game._destination() == target and game.journal.target_map == target)
	assert(game.journal.minimap.waypoint == target)
	assert(game.journal.activity_title.text == "溪畔凝露" and game.journal.objective_label.text.contains(hint))
	game.journal.open_page("map")
	assert(game.journal._atlas_chart.destination == target)
	game.journal.close_page()

func _walk(route: PackedVector2Array, observe_bridge := false) -> void:
	var steps: Array[AudioStream] = []
	var chain_rattles := 0
	var latched := false
	var forward := InputEventKey.new()
	forward.physical_keycode = KEY_W
	forward.pressed = true
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	for point: Vector2 in route:
		var limit := ceili(game._location().distance_to(point) * 32) + 90
		for frame in limit:
			var offset := point - game._location()
			if offset.length() < 0.50:
				break
			game.yaw = atan2(-offset.x, -offset.y)
			await physics_frame
			if observe_bridge:
				var sample := game.sounds._step.stream
				if sample != null and (steps.is_empty() or steps.back() != sample):
					steps.append(sample)
				if not latched and game.sounds._chain_latched:
					chain_rattles += 1
				latched = game.sounds._chain_latched
		assert(game._location().distance_to(point) < 0.50,"Blocked walking to %s at %s" % [point,game.player.position])
	forward.pressed = false
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	if observe_bridge:
		assert(steps == [game.sounds.STONE,game.sounds.PLANK,game.sounds.STONE],str(steps))
		assert(chain_rattles == 1 and game.sounds._chain.stream == game.sounds.CHAIN)

func _walk_bridge() -> void:
	var ridge := Data.Yunling
	var start := ridge.bridge_start - ridge.bridge_direction * 3.7
	game._ground_teleport(start,0)
	for frame in 10: await physics_frame
	await _walk(PackedVector2Array([ridge.bridge_start,ridge.bridge_end,ridge.bridge_end+ridge.bridge_direction*3.7]),true)
	print("BRIDGE_SOUND_OK stone to wood to stone, single midspan chain")

func _check_commission() -> void:
	var doctor := Data.Sect.PHARMACIST + Vector2(.65,.6)
	game._ground_teleport(doctor,0)
	_press_f()
	assert(game.journal.page_title.text.contains("青蘅"))
	_choose("接取并追踪")
	_choose("暂缓委托")
	var paused := Progress.new(game.progress.path)
	assert(paused.herb_tracked and paused.herb_paused and not paused.tracked_herb_point().is_finite())
	assert(not game.landscape.spring_herb.visible)
	_choose("继续委托")
	game.journal.close_page()
	game.journal.open_page("quest")
	_choose("支线")
	_choose("取消追踪")
	assert(not Progress.new(game.progress.path).herb_tracked)
	_choose("追踪此任务")
	game.journal.close_page()
	_assert_tracking(Data.Sect.SPRING_HERB,"瀑口")
	var route := PackedVector2Array([doctor,Data.Sect.COURT,Vector2(-66,-215),Vector2(-70,-215),
		Vector2(-73,-215.1),Vector2(-76,-214),Vector2(-76.4,-210.7)])
	var ascent := Data.Yunling.descent.slice(24,30)
	ascent.reverse()
	route.append_array(ascent)
	route.append(Data.Sect.SPRING_HERB+Vector2(1.05,0))
	await _walk(route)
	assert(game.landscape.spring_herb.visible and game._prompt().contains("凝露穗"))
	_press_f()
	assert(game.progress.spring_herb == Data.Sect.Herb.GATHERED)
	assert(not game.landscape.spring_herb.visible)
	_assert_tracking(Data.Sect.PHARMACIST,"青蘅")
	route.reverse()
	await _walk(route)
	_press_f()
	var before := game.progress.count(Data.Equipment.ORE)
	_choose("交付凝露穗")
	game._advance_herb_at_pharmacist()
	var loaded := Progress.new(game.progress.path)
	assert(loaded.spring_herb == Data.Sect.Herb.COMPLETE and not loaded.herb_tracked)
	assert(loaded.count(Data.Equipment.ORE) == before+Data.Sect.HERB_ORE_REWARD)
	var words := game.journal.page_content.find_child("DialogueText",true,false) as Label
	assert(words.text.contains("许照") and words.text.contains("已存入背包"))
	game.journal.close_page()
	game.progress.adjust("blade",1)
	game.progress.assign_weapon("blade",0)
	game.progress.activate_weapon_slot(0)
	_press_f()
	words = game.journal.page_content.find_child("DialogueText",true,false) as Label
	assert(words.text.contains("+0 → +1") and words.text.contains("3 / 2"))
	_choose("查看强化")
	assert(game.journal.active_page == "bag" and game.journal.selected_bag_item == "blade")
	var forge := game.journal.bag_detail_content.get_node("ForgeWeapon") as Button
	assert(not forge.disabled)
	forge.pressed.emit()
	loaded = Progress.new(game.progress.path)
	assert(loaded.weapon_upgrades.get("blade") == 1 and loaded.count(Data.Equipment.ORE) == before+1)
	game.journal.close_page()
	_press_f()
	words = game.journal.page_content.find_child("DialogueText",true,false) as Label
	assert(words.text.contains("还差 3 块"))
	game.journal.close_page()
	print("HERB_OK walked out and back, tracked on both maps, one reward, forged once, shortage shown")

func _check_bridge() -> void:
	var point := Data.Yunling.bridge_start.lerp(Data.Yunling.bridge_end,.5)
	var levels := game.landscape.atlas_levels(point)
	assert(levels.y-levels.x > 4)
	game.journal.open_page("map")
	var chart := game.journal._atlas_chart
	chart.set_map_zoom(2.5)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = chart._project(point)
	chart._gui_input(click)
	assert(game.journal.point_layer(game.journal._atlas_point) != "")
	point = game.journal._atlas_point
	game.journal._atlas_details.layer_requested.emit("deck")
	var desc: Label = game.journal._atlas_details.get_node("AtlasElevation")
	assert(desc.text.contains("%.1f" % levels.y))
	game.journal._mark_atlas_point(point)
	assert(game.progress.travel_marker_layer == "deck")
	game.journal._atlas_details.layer_requested.emit("valley")
	desc = game.journal._atlas_details.get_node("AtlasElevation")
	assert(desc.text.contains("%.1f" % levels.x))
	game.journal._mark_atlas_point(point)
	assert(Progress.new(game.progress.path).travel_marker_layer == "valley")
	game.journal.close_page()
	game._ground_teleport(point,0)
	game._check_waypoint_arrival()
	assert(game.progress.travel_marker_layer == "valley")
	game._ground_teleport(point,0,levels.x)
	game._check_waypoint_arrival()
	assert(not game.progress.marker_position().is_finite())
	print("ATLAS_LAYERS_OK valley %.2f, deck %.2f" % [levels.x,levels.y])

func _check_vistas() -> void:
	var space := game.landscape.get_world_3d().direct_space_state
	for pair: Array in [[Vector2(-40,-146.4),Vector3(-39.4,93.85,-142.3)],
			[Vector2(-76.5,-201.5),Vector3(-93.6,61.4,-199.35)],
			[Vector2(-76.4,-210.7),Vector3(-77,68,-221.5)]]:
		var p: Vector2 = pair[0]
		var eye := Vector3(p.x,game.landscape.ground_height(p.x,p.y)+1.67,p.y)
		var ray := PhysicsRayQueryParameters3D.create(eye,eye.lerp(pair[1],.86),1,[game.player.get_rid()])
		var hit := space.intersect_ray(ray)
		assert(hit.is_empty(),"View obstructed at "+str(p)+" by "+str(hit))
	var bridge := preload("res://games/cultivation/cultivation_yunling_view.gd")
	var crown := bridge.FAR_BANK_TREE
	var gate := bridge.SECT_GATE
	var shoulder := Vector2(Data.Yunling.bridge_direction.y,-Data.Yunling.bridge_direction.x)*.90
	var mid := Data.Yunling.bridge_start.lerp(Data.Yunling.bridge_end,bridge.BRIDGE_VIEW)+shoulder
	for sight: Array in [[Vector2(-52,-203),Vector3(crown.x,Data.Yunling.floor_at(crown)+8,crown.y)],
			[mid,Vector3(8,1,-191.4)], [bridge.RETURN_LOOKOUT,Vector3(gate.x,Data.Yunling.floor_at(gate)+4.5,gate.y)]]:
		var station: Vector2 = sight[0]
		var eye := Vector3(station.x,game.landscape.road_height_at(station.x,station.y)+1.77,station.y)
		var ray := PhysicsRayQueryParameters3D.create(eye,eye.lerp(sight[1],.90),1,[game.player.get_rid()])
		var hit := space.intersect_ray(ray)
		assert(hit.is_empty(),"Bridge sightline obstructed from %s at %s"%[station,hit.get("position","")])
	print("VISTAS_OK shrine seep, cascade, ginkgo and three bridge views")

func _check_footing() -> void:
	# Two adjacent treads, both inside the capsule footprint.
	game.set_physics_process(false)
	game.player.global_position=Vector3(-63,120,-216)
	game.character.rotation.y=0
	var motion = game.character.motion
	var middle := game.player.global_position
	var left: Vector3 = motion.rig.to_global(motion.limbs[0].rest_ankle)
	var right: Vector3 = motion.rig.to_global(motion.limbs[1].rest_ankle)
	var across := Vector3(left.x-right.x,0,left.z-right.z).normalized()
	var center := Vector3((left.x+right.x)*.5,middle.y,(left.z+right.z)*.5)
	for side: float in [-1.0,1.0]:
		var step := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size=Vector3(1,.4,2)
		hit.shape=box
		step.add_child(hit)
		game.landscape.add_child(step)
		step.global_basis=Basis(across,Vector3.UP,across.cross(Vector3.UP))
		step.global_position=center+across*side*.5+Vector3.UP*(.09*side-.2)
	for i in 4: await physics_frame
	for i in 70: game.character.animate(1.0/60)
	var high: float=motion.limbs[0].support_offset
	var low: float=motion.limbs[1].support_offset
	assert(high-low > .12)
	var foot_l: Vector3 = motion.rig.get_bone_global_pose(motion.limbs[0].foot).origin
	var foot_r: Vector3 = motion.rig.get_bone_global_pose(motion.limbs[1].foot).origin
	assert(foot_l.y-foot_r.y > .10)
	assert(motion.rig.get_bone_pose_position(motion.pelvis).y < motion.rest_hips.y-.025)
	for i in 60: game.character.animate(1.0/60)
	assert(absf(motion.limbs[0].support_offset-high)<.0002 and absf(motion.limbs[1].support_offset-low)<.0002)
	print("FOOTING_OK offsets %.3f / %.3f" % [high,low])
