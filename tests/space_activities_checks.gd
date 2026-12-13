extends SceneTree

const LegacyProgress := preload("res://games/cultivation/cultivation_progress.gd")
const Space := preload("res://games/princess/princess_session.gd")
const Ruins := preload("res://games/shooter/ruin_session.gd")
const Estate := Space.Estate
const Inventory := Space.Inventory
const Profile := Space.Profile
var game: Space
var fixture := "user://space-activities-check-%d.json" % OS.get_process_id()
var _keys := {}

func _initialize() -> void:
	create_timer(650.0).timeout.connect(func(): quit(1))
	check.call_deferred()

func check() -> void:
	assert(Profile.write(Profile.defaults(), fixture) == OK)
	var shelf := Inventory.new(fixture)
	assert(shelf.award_once("fixture", {Inventory.LIGHT_GUN: 1, Inventory.TOURING: 1, Inventory.SPRINT: 1}))
	var legacy := LegacyProgress.new(LegacyProgress.path_for_profile(fixture))
	legacy.adjust("pill", 1)
	assert(legacy.save() == OK)
	for item: String in ["navy_cap", "cargo", "jogger", "mint_jacket", "berry_beanie", "sand_pack"]:
		assert(Profile.Collection.grant(fixture, item) == OK)
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = fixture
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	var world := game.estate
	for i in 6: await physics_frame
	assert(game.player.is_on_floor())
	for item: Array in [["hat", "navy_cap"], ["pants", "cargo"], ["pants", "jogger"], ["top", "mint_jacket"],
		["hat", "berry_beanie"], ["backpack", "sand_pack"]]:
		game._wear(item[0], item[1])
		assert(Profile.read(fixture).wardrobe[item[0]] == item[1] and game.character.wardrobe_nodes.has(item[0]))
	game.health = 44
	game._use_legacy_medicine("pill")
	assert(LegacyProgress.new(legacy.path).count("pill") == 2 and game.health == 76)
	game._show("")
	game._walk_to(world.ground(Estate.STABLE_PATH[0])+Vector3.UP*.06)
	game._update_location()
	await follow(Estate.STABLE_PATH.slice(1),1.1)
	assert(game._near() == "mount")
	game._interact()
	assert(game.mounted)
	_set_key(KEY_SHIFT,true)
	await follow(Estate.HUNT_PATH.slice(1),1.1)
	_set_key(KEY_SHIFT,false)
	for i in 80:
		await physics_frame
		if Vector2(game.player.velocity.x,game.player.velocity.z).length()<1.0: break
	game._interact()
	assert(not game.mounted,game.hud.notice.text)
	await follow([Estate.HUNT_SITE], .85)
	assert(game._near() == "hunt", "%s while at %s" % [game._near(), game.player.position])
	game._interact()
	assert(game.activities.hunt_left == 2)
	await follow(Estate.Trails.TRAILS[0].slice(1),1.2)
	assert(int(game.journal.tracks["0"])==3 and game._wildlings.any(func(n): return n.kind==0))
	game._select_firearm("machine_gun")
	assert(game.firearm.id == "machine_gun" and game.combat.equipped == Space.Weapon.GUN)
	var sight := InputEventMouseButton.new()
	sight.button_index = MOUSE_BUTTON_RIGHT
	sight.pressed = true
	game._input(sight)
	for i in 4: await physics_frame
	assert(game.firearm.view.visible and is_instance_valid(game.firearm.view.arms))
	var ammo := game.firearm.rounds
	game.combat.cast(game, Space.Skill.NORMAL, true)
	assert(game.firearm.rounds == ammo - 1)
	var reload_key := InputEventKey.new()
	reload_key.physical_keycode = KEY_R
	reload_key.pressed = true
	game._input(reload_key)
	assert(game.firearm.reload_left > 0.0)
	sight.pressed = false
	game._input(sight)
	game._select_firearm("carbine")
	for wolf: Node3D in game.activities._wolves.values():
		for skill in [Space.Skill.CHARGED,Space.Skill.NORMAL]:
			game.combat.active_skill=skill
			if wolf in game._wildlings: game._hit({"position":wolf.global_position,"collider":wolf},28)
	assert(not game.activities.hunt_active and game.inventory.count(Inventory.TROPHY)>=1)
	assert(Profile.Collection.owned(fixture,{}).has("pine_water_hat"))
	game._walk_to(world.ground(Estate.STAND+Vector2(0,1.45))+Vector3.UP*.06)
	game._update_location()
	game._interact()
	assert(game._page=="gallery" and game.construction.rows.is_empty())
	game.gallery.title.text="风铃浅滩的第一对鹿角"
	game.gallery.turn.value=35
	game.gallery.save_button.pressed.emit()
	assert(game.journal.displayed and game.construction.rows.size()==1)
	assert(game.construction.rows.values()[0].plaque=="风铃浅滩的第一对鹿角")
	game._show("")
	var worn:=game.construction.rows.keys()[0] as String
	assert(game.inventory.data.placements[worn].exhibit)
	game._walk_to(world.ground(Estate.RANGE_SITE)+Vector3.UP*.06)
	game._update_location()
	game._interact()
	for board in world.targets:
		game._hit({"position": board.global_position, "collider": board}, 20)
	assert(game.journal.target_count() == 3 and game.activities.range_marks[game.inventory.player_id()] == 7)
	game._walk_to(world.ground(Estate.SPARRING_SITE+Vector2(0,1.7)))
	game._update_location()
	game._equip(Space.Weapon.SWORD)
	game.combat.cast(game,Space.Skill.NORMAL,true)
	assert(game.journal.sword_hits==1)
	game._walk_to(world.ground(Estate.GARAGE)+Vector3.UP*.06)
	game._update_location()
	game._interact()
	assert(game._page=="garage")
	game._garage_action("touring")
	assert(game.activities.kart is Space.Activities.Touring)
	game._garage_action("#539baa")
	assert(game.inventory.preference("vehicle_paints",{}).has("touring"))
	game._garage_action("sprint")
	assert(game.activities.selected_vehicle=="sprint")
	game._garage_action("drive")
	assert(game.activities.car)
	# Start at the official line and drive the complete two-kilometre circuit.
	game._walk_to(world.ground(Estate.RACE_SITE)+Vector3.UP*.07)
	game.activities.heading=0
	game.activities.request(game,"race_begin")
	assert(game.activities.races.has(game.inventory.player_id()))
	await drive_loop()
	assert(game.activities.races[game.inventory.player_id()].time > 0, "%s at %s" % [game.activities.races, game.player.position])
	var record: Dictionary=game.inventory.preference("vehicle_laps",{}).get("sprint",{})
	assert(record.best.sectors.size()==3 and record.last.path.size()>2)
	game._interact()
	assert(not game.activities.car and game.estate == world)
	await check_exhibition_exchange()
	DirAccess.remove_absolute(shelf.path)
	DirAccess.remove_absolute(legacy.path)
	DirAccess.remove_absolute(game.journal.path)
	DirAccess.remove_absolute(fixture)
	game.free()
	for item: String in DirAccess.get_files_at(Profile.Collection.directory(fixture)):
		DirAccess.remove_absolute(Profile.Collection.directory(fixture).path_join(item))
	DirAccess.remove_absolute(Profile.Collection.directory(fixture))
	print("SPACE_ACTIVITIES_OK riding across estate, hunting loot, exhibition, garage paint, driven lap, shared clothing and supplies")
	quit()

func check_exhibition_exchange() -> void:
	var armament := Ruins.Arsenal.CRYSTAL
	var stand := Estate.GUN_STAND+Vector2(0,1.45)
	assert(game.inventory.claim_hunt("boss-one",{"boss":true}))
	game._select_firearm(armament)
	assert(game.firearm.id==armament)
	game._walk_to(game.estate.ground(stand))
	game._update_location()
	assert(game._near()=="gun_rack")
	game._interact()
	assert(game.inventory.count(Inventory.CRYSTAL_CARBINE)==0 and game.firearm.id==armament and game.firearm.allowed(game.inventory,armament))
	assert(game.construction.rows.values().any(func(row): return row.get("stand")=="firearm" and row.exhibit))
	assert(game.inventory.claim_hunt("boss-two",{"boss":true}) and game.inventory.count(Inventory.CRYSTAL_CARBINE)==0)
	game._interact()
	assert(game.inventory.count(Inventory.CRYSTAL_CARBINE)==1)
	var supplies := game.inventory.count(Inventory.AID_KIT)
	root.remove_child(game)
	var ruins: Ruins = preload("res://games/shooter/ruin_game.tscn").instantiate()
	ruins.profile_path=fixture
	root.add_child(ruins)
	for frame in 5: await physics_frame
	ruins._select_weapon(3)
	assert(ruins.weapon_id==armament)
	assert(Ruins.Arsenal.PROFILES[armament].damage!=Space.Firearm.FIELD_DAMAGE[armament])
	ruins.health=43
	ruins._use_aid_kit()
	assert(ruins.health==88 and Inventory.new(fixture).count(Inventory.AID_KIT)==supplies-1)
	root.remove_child(ruins)
	ruins.free()
	var lobby:=preload("res://game.tscn").instantiate()
	lobby.profile_path=fixture
	root.add_child(lobby)
	var tabs := lobby.screen.find_child("LobbyTabs",true,false) as TabBar
	tabs.current_tab=lobby.LobbyTab.BAG
	var hat := lobby.screen.find_child("BagItem_pine_water_hat",true,false) as Button
	assert(hat and hat.is_visible_in_tree())
	hat.pressed.emit()
	(lobby.screen.find_child("WearItem",true,false) as Button).pressed.emit()
	tabs.current_tab=lobby.LobbyTab.GAMES
	assert(Profile.read(fixture).wardrobe.hat=="pine_water_hat")
	(lobby.screen.find_child("PlayCultivation",true,false) as Button).pressed.emit()
	await lobby.game_entered
	var revisited:=lobby.screen as Space
	assert(revisited.character.settings.wardrobe.hat=="pine_water_hat" and revisited.journal.displayed)
	assert(revisited.construction.rows.values().any(func(row): return row.item==Inventory.TROPHY))
	lobby.queue_free()
	await lobby.tree_exited

func _set_key(code: Key, down: bool) -> void:
	if down == bool(_keys.get(code, false)):
		return
	_keys[code] = down
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func follow(stops: Array, arrival: float) -> void:
	_set_key(KEY_W, true)
	for stop: Vector2 in stops:
		var left := 6200
		while left > 0:
			var point := Vector2(game.player.position.x, game.player.position.z)
			var offset := stop - point
			if offset.length() < arrival:
				break
			game.yaw = atan2(-offset.x, -offset.y)
			left -= 1
			await physics_frame
		assert(left > 0, "route blocked approaching %s at %s" % [str(stop), str(game.player.position)])
	_set_key(KEY_W, false)

func drive_loop() -> void:
	var curve := Estate.race_curve()
	var index := 0
	for frame in 23000:
		var point := Vector2(game.player.position.x, game.player.position.z)
		while index < curve.size() - 1 and point.distance_to(curve[index]) < 5.3:
			index += 1
		var target := curve[index] - point
		var wanted := atan2(-target.x, -target.y)
		var turn := angle_difference(game.activities.heading, wanted)
		_set_key(KEY_A, turn > .095)
		_set_key(KEY_D, turn < -.095)
		_set_key(KEY_W, absf(turn) < .57 or absf(game.activities.speed) < 1.9)
		_set_key(KEY_SPACE, absf(turn) > .77 and absf(game.activities.speed) > 3.0)
		await physics_frame
		if game.activities.races.get(game.inventory.player_id(),{}).get("time",0)>0:
			break
	for code: Key in [KEY_W, KEY_A, KEY_D, KEY_SPACE]:
		_set_key(code, false)
