extends SceneTree

const Entry := preload("res://games/shooter/game.tres")
const Game := preload("res://games/shooter/ruin_session.gd")
const Profile := preload("res://scripts/character_profile.gd")
var game: Game
var hub: Control
var fixture: String

func _initialize() -> void:
	create_timer(44,true,false,true).timeout.connect(func():
		push_error("Ruin survival checks timed out")
		quit(1))
	check.call_deferred()

func check() -> void:
	fixture="user://ruin-pve-%d.json" % OS.get_process_id()
	var appearance:=Profile.defaults()
	appearance.name="废墟试演"
	assert(Profile.write(appearance,fixture)==OK)
	hub=preload("res://game.tscn").instantiate()
	hub.profile_path=fixture
	root.add_child(hub)
	assert(Entry.title=="巨人废墟" and Entry.genre.contains("PVE"))
	(hub.screen.find_child("PlayCargoShip",true,false) as Button).pressed.emit()
	assert(hub.has_node("GameLoading"))
	await hub.game_entered
	game=hub.screen as Game
	assert(is_instance_valid(game) and game.character.settings.name=="废墟试演")
	for frame in 15: await physics_frame
	game.set_physics_process(false)
	assert(game.player.is_on_floor() and game.rounds==Game.MAGAZINE_CAPACITY and game.reserve_rounds==144)
	assert(game.viewmodel!=null and not game.lower_body.is_empty() and game.pointer_captured)
	assert(game.district.gate_points.size()==4 and game.district.supply_points.size()==3)
	var layout := game.district.structure
	var target := layout.deck_point(layout.decks.south_roof, Vector2(-2,15.5))
	# Each gate extends the reachable prefix of this route by one checkpoint.
	var checkpoints: Array[Vector3] = [
		layout.deck_point(layout.decks.west_turn, Vector2(-20,-17)),
		layout.deck_point(layout.decks.north_gallery, Vector2(0,-17)),
		layout.deck_point(layout.decks.east_roof, Vector2(20,14)),
		target,
	]
	assert(game.district.locked_gates.size() == checkpoints.size()-1)
	var opened := 0
	for stage_id: String in ["initial", "north_gallery", "upper_deck", "south_roof", "reset"]:
		if stage_id == "reset":
			game.district.reset_gates()
			opened = 0
		elif stage_id != "initial":
			assert(game.district.locked_gates[opened].id == stage_id)
			var unlocked := game.district.unlock_gate(opened)
			assert(unlocked, "Failed to open "+stage_id)
			opened += 1
		for gate: Vector3 in game.district.gate_points:
			for step in checkpoints.size():
				var path := game.district.route(gate, checkpoints[step])
				if step > opened:
					assert(path.is_empty(), "Bypassed a closed gate at %s from %s to %s" % [stage_id,gate,checkpoints[step]])
				elif step == checkpoints.size()-1:
					assert(path.size() > 40 and path[-1].distance_to(target) < 2.1 and Array(path).any(func(p: Vector3): return is_equal_approx(p.y,layout.level_height)), "Each entrance must connect to the roof by both angular ramps")
				else:
					assert(not path.is_empty() and path[-1].distance_to(checkpoints[step]) < 2.1, "Missing route at %s from %s to %s" % [stage_id,gate,checkpoints[step]])
	await check_weapon_loadout()
	await check_jump_to_pool()
	game._reset_round()
	for i in 4: await physics_frame
	press(KEY_G)
	assert(game.phase==Game.Round.FIGHTING and game.wave==1)
	game._step_round(.2)
	assert(game.enemies.size()==1)
	var mob:=game.enemies[0]
	game.player.position=Vector3(4.6,.06,23)
	game.player.velocity=Vector3.ZERO
	mob.position=Vector3(4.6,.03,18.5)
	for i in 3: await physics_frame
	game.yaw=0
	game.pitch=-.285
	game._view_kick=0
	game._update_camera(.1)
	var loaded:=game.rounds
	var trace:=game._trace_sight(96.0,5)
	assert(trace.get("collider")==mob,"Ray %s at %s from camera %s heading %s; beast at %s" % [trace.get("collider"),trace.get("position"),game.camera.global_position,-game.camera.global_basis.z,mob.position])
	game._fire()
	assert(game.rounds==loaded-1 and mob.health<mob.maximum and game.target_hits==1,"A real shot must hit the visible monster")
	game._view_kick=0
	game._update_camera(.1)
	game._fire()
	assert(game.kills==1 and game.enemies.is_empty() and Profile.Collection.owned(fixture,{}).has("navy_cap"))
	game.health=51
	check_supply(0)
	var kits := game.space_inventory.count(Game.SpaceInventory.AID_KIT)
	var purchases := 0
	var roof_supplied := false
	assert(Game.WAVE_COUNTS.size() == 20)
	var kills_expected := 0
	for stage in range(1, 21):
		var leader_count := 0
		if stage > 1:
			press(KEY_G)
		assert(game.wave == stage and game.phase == Game.Round.FIGHTING)
		while game.spawned < Game.WAVE_COUNTS[stage - 1]:
			game.next_spawn = 0.0
			game._step_round(.002)
			assert(game.enemies.size() == 1, "The scheduled monster must spawn")
			var enemy := game.enemies[0]
			if enemy.is_boss():
				leader_count += 1
				assert(enemy == game.boss)
				assert((stage == 10 and enemy.kind == "sentinel" and enemy.maximum == 580)
					or (stage == 20 and enemy.kind == "titan" and enemy.maximum == 1480))
				game._refresh_round()
				assert(game._boss_panel.visible and game._boss_title.text == enemy.title)
				kills_expected += check_boss_summons(enemy)
			hit_until_pause(enemy)
			assert(game.enemies.is_empty())
		assert(leader_count == (1 if stage in [10,20] else 0))
		game._step_round(.02)
		assert(game.phase == (Game.Round.WON if stage == 20 else Game.Round.RESTING))
		kills_expected += Game.WAVE_COUNTS[stage - 1]
		assert(game.kills == kills_expected, "Unexpected kill count after stage %d" % stage)
		if stage == 1:
			assert(game.space_inventory.count(Game.SpaceInventory.AID_KIT) == kits+3)
			assert(game.health == 71, "Clearing a wave should restore 20 health")
			press(KEY_5)
			assert(game.health == 100 and game.space_inventory.count(Game.SpaceInventory.AID_KIT) == kits+2)
		# Reach the rooftop station using only points earned in this run.
		if purchases < game.district.locked_gates.size():
			if check_gate_purchase(purchases): purchases += 1
		elif not roof_supplied and game.points >= Game.SUPPLY_PRICE:
			check_supply(2)
			roof_supplied = true
		await process_frame
	assert(roof_supplied)
	assert(game.kills == kills_expected and Profile.Collection.owned(fixture,{}).has("night_jacket"))
	assert(game._result.visible and not game.pointer_captured)
	game._reset_round()
	assert(game.wave==0 and game.health==100 and game.enemies.is_empty() and game.pointer_captured)
	assert(game.points == Game.STARTING_POINTS)
	for gate: Dictionary in game.district.locked_gates:
		assert(not gate.opened, "Restart left a gate open: "+gate.id)
	game._begin_wave()
	game._spawn_next()
	mob=game.enemies[0]
	# A newly spawned mob targets its entry barrier until it breaks.
	var lane := mob.entry_gate
	assert(game.district.entry_gate_blocked(lane))
	game.district.damage_entry_gate(lane,game.district.entry_gate_state(lane).health)
	assert(not game.district.entry_gate_blocked(lane))
	game.player.position = layout.deck_point(layout.decks.west_turn, Vector2(-20,-17))
	mob.position = layout.deck_point(layout.decks.west_ramp, Vector2(-20,-10)) + Vector3.UP*.06
	for i in 600:
		await physics_frame
		mob.step(1.0/60.0,game.player,game.district)
		if mob.position.y>game.district.deck_height-.20: break
	assert(mob.position.y>game.district.deck_height-.20,"The monster must physically climb the approach")
	game.player.position = layout.deck_point(layout.decks.east_roof, Vector2(20,14))
	mob.position = layout.deck_point(layout.decks.east_ramp, Vector2(20,7)) + Vector3.UP*.06
	mob.velocity = Vector3.ZERO
	for i in 350:
		await physics_frame
		mob.step(1.0/60.0,game.player,game.district)
		if mob.position.y > layout.roof_height - .20: break
	assert(mob.position.y > layout.roof_height - .20, "A monster must physically climb from floor two toward the roof")
	game.player.position=Vector3(5,0,25.2)
	mob.position=Vector3(5,0,24.0)
	mob.windup=.001
	game.health=1
	await physics_frame
	game._step_round(.02)
	assert(game.phase==Game.Round.LOST and game._result.visible)
	game._exit()
	assert(hub.screen.name=="Lobby")
	hub.queue_free()
	for i in 15: await process_frame
	await create_timer(.14).timeout
	for marker in DirAccess.get_files_at(Profile.Collection.directory(fixture)):
		DirAccess.remove_absolute(Profile.Collection.directory(fixture).path_join(marker))
	DirAccess.remove_absolute(Profile.Collection.directory(fixture))
	DirAccess.remove_absolute(fixture)
	print("RUIN_PVE_OK angular three-floor route, physical jump and exit, mounted gun, all 20 stages and bosses at 10 and 20")
	quit()

func check_gate_purchase(index: int) -> bool:
	var gate: Dictionary = game.district.locked_gates[index]
	game.player.position = gate.position
	var balance := game.points
	press(KEY_F)
	if balance < gate.price:
		assert(not gate.opened and game.points == balance, "Unaffordable gate charged points")
		return false
	assert(gate.opened and game.points == balance-int(gate.price), "Gate purchase failed: "+gate.id)
	return true

func check_supply(index: int) -> void:
	game.player.position = game.district.supply_points[index]+Vector3(0,0,1.5)
	game.reserve_rounds = 32
	var health := game.health
	var balance := game.points
	assert(balance >= Game.SUPPLY_PRICE)
	for attempt in 2:
		press(KEY_F)
		assert(game.health == health and game.reserve_rounds == Game.CLIP_LIMIT)
		assert(game.rounds == game.weapon_stats.capacity)
		assert(game.points == balance-Game.SUPPLY_PRICE, "A full inventory must not be charged twice")

func hit_until_pause(enemy: Game.Enemy) -> void:
	for hit in 64:
		if enemy.is_queued_for_deletion() or (enemy == game.boss and game._boss_summon_count > 0): return
		game._on_shot({"collider":enemy,"position":enemy.position+Vector3.UP*(enemy.eye + .05)})

func check_boss_summons(leader: Game.Enemy) -> int:
	var groups := [3,3,5]
	var total := 0
	for index in groups.size():
		hit_until_pause(leader)
		var count: int = groups[index]
		assert(game._boss_phase == index+2 and game._boss_summon_count == count)
		var protected_health := leader.health
		game._on_shot({"collider":leader, "position":leader.position})
		assert(leader.health == protected_health, "A summoning boss is protected")
		for i in count:
			game._step_round(1.0)
			assert(game._boss_summon_count == count-i-1 and game.enemies.size() == 2)
			var summon := game.enemies[1]
			assert(summon.kind == "runner" and game.boss == leader)
			hit_until_pause(summon)
			assert(game.enemies.size() == 1 and game.enemies[0] == leader)
		total += count
	return total

func check_jump_to_pool() -> void:
	game._reset_round()
	var layout := game.district.structure
	var start:=layout.jump_tip()+Vector3(0,.075,1.8)
	game.player.position=start
	game.player.velocity=Vector3.ZERO
	game.yaw=0
	game.set_physics_process(true)
	for i in 8: await physics_frame
	assert(game.player.is_on_floor() and game.player.position.y>layout.roof_height-.12)
	hold_move(true)
	press(KEY_SPACE)
	for i in 183:
		await physics_frame
		if game._wading: break
	hold_move(false)
	assert(game._wading and game.health==100 and game.player.position.y<0,"Jumping from the third floor must land in the water")
	game.player.position = Vector3(5,layout.pool_depth+.08,0)
	game.player.velocity=Vector3.ZERO
	game.yaw=-PI*.5
	hold_move(true)
	for i in 250:
		await physics_frame
		if game.player.position.x>layout.pool.end.x+.32: break
	hold_move(false)
	assert(not game._wading and game.player.position.y>=-.12 and game.player.position.x>layout.pool.end.x)
	game.set_physics_process(false)

func hold_move(pressed: bool) -> void:
	var movement:=InputEventKey.new()
	movement.keycode=KEY_W
	movement.physical_keycode=KEY_W
	movement.pressed=pressed
	Input.parse_input_event(movement)

func check_weapon_loadout() -> void:
	var original_arms:=game.viewmodel.arms
	press(KEY_2)
	assert(game.weapon_id==Game.Arsenal.MACHINE_GUN and game.rounds==64)
	assert(game.viewmodel.weapon.name=="LightMachineGun" and game.viewmodel.arms==original_arms)
	var hold:=game.viewmodel.weapon.get_node("SupportGrip") as Marker3D
	var left:=original_arms.find_child("LeftHandGrip",true,false) as Marker3D
	assert(left.global_position.distance_to(hold.global_position)<.018)
	game._fire()
	game._start_reload()
	assert(game.rounds==63 and game.reload_left>Game.RELOAD_TIME)
	press(KEY_3)
	assert(game.weapon_id==Game.Arsenal.ROTARY and game.rounds==90 and game.reload_left==0.0)
	game._trigger_held=true
	game._step_weapon(.1)
	assert(game.rounds==90 and game.spin>0.0 and game.spin<1.0)
	var rotor:=game.viewmodel.weapon.get_node("BarrelCluster") as Node3D
	game.viewmodel.weapon.advance_barrels(.10,game.spin)
	assert(absf(rotor.rotation.z)>0.1)
	game._step_weapon(.46)
	assert(game.rounds==89 and game.spin==1.0)
	press(KEY_2)
	assert(game.rounds==63 and game.spin==0.0 and game.reserve_rounds==144)
	game._start_reload()
	game._step_weapon(3.0)
	assert(game.rounds==64 and game.reserve_rounds==143)
	var emplacement:=game.district.emplacement
	game.player.position=emplacement.operator_position()-Vector3.UP*game.district.deck_height
	press(KEY_F)
	assert(not game.mounted)
	game.player.position=emplacement.operator_position()
	press(KEY_F)
	assert(game.mounted and not emplacement.cannon.visible and not emplacement.sign.visible and game._ammo.text=="∞")
	assert(game._movement_direction(Vector2.UP,.016)==Vector3.ZERO)
	press(KEY_R)
	assert(game.reload_left==0.0)
	game._apply_mouse_look(Vector2(2000,2000))
	assert(is_equal_approx(game.yaw,Game.Emplacement.CENTER_YAW-Game.Emplacement.TRAVERSE))
	assert(is_equal_approx(game.pitch,Game.Emplacement.MIN_PITCH))
	game.yaw=Game.Emplacement.CENTER_YAW
	var old_reserve:=game.reserve_rounds
	var enemy:=Game.Enemy.new()
	enemy.position=emplacement.position+Vector3(-1.0,.01,0)
	enemy.setup("stone",1)
	game.district.add_child(enemy)
	game.enemies.append(enemy)
	await physics_frame
	await physics_frame
	game.pitch=0
	game._update_camera(.1)
	var distance:=absf(game.camera.global_position.x-enemy.position.x)
	var height:=game.camera.global_position.y-enemy.position.y-enemy.eye*.75
	game.pitch=-atan2(height,distance)
	game._update_camera(.1)
	var health:=enemy.health
	game._trigger_held=true
	game._step_weapon(.29)
	assert(game._infinite_feed() and game.rounds==0 and game.reserve_rounds==old_reserve)
	assert(enemy.health<health,"Fixed gun fire must clear the pedestal and hit a visible enemy")
	game.enemies.erase(enemy)
	enemy.free()
	for i in 36:
		game._step_weapon(.068)
		assert(game._shot_left>0 and game.reserve_rounds==old_reserve and game.reload_left==0.0)
	press(KEY_F)
	assert(not game.mounted and emplacement.cannon.visible and emplacement.sign.visible)
	assert(game.weapon_id==Game.Arsenal.MACHINE_GUN and game.rounds==64 and game.reserve_rounds==143)

func press(key: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.physical_keycode=key
	event.pressed=true
	game._input(event)
