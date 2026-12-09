extends SceneTree
## The public lobby entry, physical doors, shoulder controls and V1 to V2 migration.
const Game := preload("res://games/princess/princess_session.gd")
const Estate := Game.Estate
const Profile := Game.Profile
var game: Game
var fixture := "user://lakeside-entry-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(50,true,false,true).timeout.connect(func(): quit(1))
	check.call_deferred()

func check() -> void:
	var avatar:=Profile.defaults()
	avatar.name="湖湾旅人"
	assert(Profile.write(avatar,fixture)==OK)
	check_weapon_migration()
	var shelf:=Game.Inventory.new(fixture)
	var legacy:=shelf.snapshot()
	var other:=Game.Inventory.make_id()
	var local_id:=Game.Inventory.make_id()
	var remote_id:=Game.Inventory.make_id()
	legacy.version=1
	legacy.items={Game.Inventory.LAMP:2}
	legacy.placements={local_id:{"owner":shelf.player_id(),"item":Game.Inventory.LAMP},remote_id:{"owner":other,"item":Game.Inventory.PAVILION}}
	legacy.erase("settings")
	legacy.erase("hunting_rewards")
	assert(Profile.write_record(legacy,shelf.path)==OK)
	var old_story:={"format":"rosewatch_progress","version":1,"invested":true}
	var old_path:=fixture.get_basename()+".princess.json"
	assert(Profile.write_record(old_story,old_path)==OK)
	var archived:=FileAccess.get_file_as_string(old_path)
	var hub:=preload("res://game.tscn").instantiate()
	hub.profile_path=fixture
	root.add_child(hub)
	(hub.screen.find_child("PlayCultivation",true,false) as Button).pressed.emit()
	assert(hub.has_node("GameLoading"))
	await hub.game_entered
	game=hub.screen
	for i in 6: await physics_frame
	assert(game.indoors and game.character.settings.name==avatar.name and not game._first_person_view())
	assert(game.inventory.count(Game.Inventory.LAMP)==3 and game.inventory.data.refunds[remote_id].owner==other)
	var archive_path:=fixture.get_basename()+".space.v1.json"
	var previous:=Profile.read_record(archive_path)
	assert(previous.version==1 and previous.placements.size()==2 and previous.items[Game.Inventory.LAMP]==2)
	assert(Game.Inventory.new(fixture).count(Game.Inventory.LAMP)==3 and FileAccess.get_file_as_string(old_path)==archived)
	assert(Estate.Geo.polygon_area(Estate.Geo.RACE)==250000 and Estate.Geo.hunt_area()==25000000)
	assert(not Estate.Geo.hunt_contains(Estate.Geo.TARN.get_center()) and not Estate.Geo.hunt_contains(Estate.Geo.CLIFF.get_center()))
	assert(game.estate.room_at(Estate.ROOM_FLOOR.get_center())=="卧室" and game.estate.doors.size()==5)
	game._walk_to(game.estate.ground(Vector2(0,4.85))+Vector3.UP*.07,PI)
	await walk(38)
	assert(game.player.position.z<6 and game._near()=="door_gate","closed villa door")
	var before:=game.player.position
	key(KEY_F)
	assert(game.estate.gate_door.opened and game.player.position.is_equal_approx(before))
	for i in 44: await physics_frame
	await walk(86)
	assert(not game.indoors and game.player.position.z>7.0,"walk through opened door")
	key(KEY_Z)
	assert(not game._first_person_view() and not game.hud.BINDINGS.has("view"))
	for name: String in ["bedroom","study","dressing"]:
		var door: Node3D=game.estate.doors[name]
		var offset:=Vector3(0,0,-.85) if name=="dressing" else Vector3(-.70 if name=="bedroom" else .70,0,0)
		game._walk_to(door.global_position+offset+Vector3.UP*.06)
		game._update_location()
		assert(game._near()=="door_"+name)
		game._interact()
		assert(door.opened)
	game._walk_to(game.estate.ground(Estate.MIRROR_APPROACH)+Vector3.UP*.07)
	game._update_location()
	game._interact()
	assert(game._page=="bag" and game._mirror_view!=null)
	game._show("")
	game._show("options")
	game._option_changed("sensitivity",1.25)
	assert(is_equal_approx(float(game.inventory.preference("sensitivity",0)),1.25))
	game._show("map")
	assert(game.hud.chart.visible and game.hud.map_panel.visible)
	game._show("")
	game._walk_to(game.estate.ground(Vector2(12,-2))+Vector3.UP*.07)
	game._interact()
	assert(game.journal.rested and FileAccess.get_file_as_string(old_path)==archived)
	print("LAKESIDE_ENTRY_OK physical doors, mirror, map, settings, migration, actual lobby")
	hub.free()
	for path in [fixture,old_path,shelf.path,archive_path,fixture.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	quit()

func key(code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	game._input(event)

func walk(frames: int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_W
	e.keycode=KEY_W
	e.pressed=true
	Input.parse_input_event(e)
	for i in frames: await physics_frame
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await physics_frame

func check_weapon_migration() -> void:
	var path:=fixture.get_basename()+"-armory.json"
	var fresh:=Game.Inventory.new(path)
	var data:=fresh.snapshot()
	assert(not data.items.has("estate_bow") and fresh.count(Game.Inventory.PERSONAL_SWORD)==1)
	var other:=Game.Inventory.make_id()
	var stand:=Game.Inventory.make_id()
	data.version=2
	data.items.estate_bow=2
	var row:={"item":"estate_bow","owner":other,"stand":"arms","x":0,"z":0,"yaw":0}
	data.placements[stand]=row.duplicate()
	data.refunds[stand]={"owner":other,"item":"estate_bow"}
	data.outbox[stand]={"host":other,"kind":"place","item":"estate_bow"}
	data.undo_edits[other]={"kind":"remove","before":row.duplicate(),"id":stand}
	assert(Profile.write_record(data,fresh.path)==OK)
	var converted:=Game.Inventory.new(path)
	assert(converted.storage_error==OK and converted.data.version==3)
	assert(converted.count("estate_bow")==0 and converted.count(Game.Inventory.PERSONAL_SWORD)==3)
	for entry in [converted.data.placements[stand],converted.data.refunds[stand],converted.data.outbox[stand],converted.data.undo_edits[other].before]:
		assert(entry.item==Game.Inventory.PERSONAL_SWORD)
	assert(converted.data.placements[stand].owner==other and Game.Inventory.new(path).count(Game.Inventory.PERSONAL_SWORD)==3)
	DirAccess.remove_absolute(fresh.path)
