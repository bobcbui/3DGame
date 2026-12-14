extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Estate := Game.Estate
const Bag := Game.Inventory
const Evidence := Bag.Specimens
const Geo := Estate.Geo
var game: Game
var fixture := "user://fieldwork-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(160).timeout.connect(func(): quit(1))
	check.call_deferred()

func check() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),fixture)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=fixture
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 6: await physics_frame
	specimens_and_gallery()
	building()
	await field_marks()
	await crossings()
	await laps()
	var bag:=Bag.new(fixture)
	assert(bag.preference("vehicle_laps",{}).rose.last.sectors.size()==3)
	assert(bag.pieces(Bag.TROPHY).size()==2 and bag.data.refunds.is_empty() and bag.data.undo_edits.is_empty())
	game.free()
	for path in [bag.path,fixture,fixture.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	for item in DirAccess.get_files_at(Game.Profile.Collection.directory(fixture)):
		DirAccess.remove_absolute(Game.Profile.Collection.directory(fixture).path_join(item))
	DirAccess.remove_absolute(Game.Profile.Collection.directory(fixture))
	print("ESTATE_FIELDWORK_OK four regional collections, exact loan and return, gallery revision, previews, undo, mounted ford, driven bridge, three-sector per-car ghosts")
	quit()

func specimens_and_gallery() -> void:
	var id:=game.inventory.player_id()
	var crew:={"0123456789abcdef0123456789abcdef":"同行者"}
	crew[id]="我"
	for region in 4:
		var item: String=Evidence.ITEMS[region]
		for visit in 2:
			var kill:="region-%d-%d" % [region,visit]
			assert(game.inventory.record_hunt(kill,crew,region==3,region,Evidence.TARGETS[region]))
			var slip: Dictionary=game.inventory.data.hunting_rewards[kill+"/"+id]
			game.room.deliver_hunt_rewards()
			assert(game.inventory.claim_hunt(kill+"/"+id,slip) and game.inventory.count(item)==visit+1)
		var variants:=game.inventory.pieces(item)
		assert(variants.size()==2 and variants[0].pattern==0 and variants[1].pattern>0)
		assert(variants[1].crew.has("同行者") and variants[1].region==Geo.NAMES[region])
	assert(Evidence.for_kill(0,1).is_empty() and game.inventory.count(Bag.CRYSTAL_CARBINE)==1)
	goto(Estate.STAND+Vector2(0,1.5))
	game._interact()
	assert(game._page=="gallery" and game.gallery.options.size()==8)
	var alt: Dictionary=game.inventory.pieces(Bag.TROPHY)[1]
	select(alt.id)
	game.gallery.title.text="雨后浅滩"
	game.gallery.turn.value=65
	game.gallery.save_button.pressed.emit()
	var stand:=game.construction.nearest(Estate.STAND,.65)
	var row: Dictionary=game.construction.rows[stand]
	assert(row.piece.id==alt.id and row.plaque=="雨后浅滩" and is_equal_approx(float(row.yaw),deg_to_rad(65)))
	var meshes:=game.construction.models[stand].find_children("*","MeshInstance3D",true,false)
	assert(meshes.any(func(mesh): return mesh.material_overlay!=null))
	game.gallery.title.text="与同行者在草原"
	game.gallery.turn.value=-30
	game.gallery.save_button.pressed.emit()
	assert(game.construction.rows[stand].plaque=="与同行者在草原")
	var quartz: Dictionary=game.inventory.pieces(Bag.QUARTZ)[1]
	select(quartz.id)
	game.gallery.save_button.pressed.emit()
	stand=game.construction.nearest(Estate.STAND,.65)
	assert(game.construction.rows[stand].piece.id==quartz.id and game.inventory.data.specimens[alt.id].plaque=="与同行者在草原")
	game.room.submit("remove",stand,Estate.STAND,0)
	assert(game.inventory.data.specimens[quartz.id].crew.has("同行者"))
	game._show("")

func select(serial: String) -> void:
	var picker:=game.gallery
	for i in picker.options.size():
		if str(picker.options[i].id)==serial:
			picker.list.select(i)
			picker.list.item_selected.emit(i)
			return
	assert(false,"未找到所选标本")

func goto(p: Vector2, facing:=0.0) -> void:
	game._walk_to(game.estate.ground(p)+Vector3.UP*.07,facing)
	game._update_location()

func building() -> void:
	var point:=Vector2(45,35)
	goto(point+Vector2(0,2.85))
	game._toggle_build()
	var button: Button=game.hud._build_items[Bag.SETTEE]
	button.mouse_entered.emit()
	assert(game.construction.preview_item==Bag.SETTEE and game.hud.build_feedback.text.contains("可以摆放"))
	button.pressed.emit()
	var id: String=game.construction.nearest(point,1.0)
	assert(not id.is_empty() and game.inventory.count(Bag.SETTEE)==0)
	game.hud.edit_requested.emit("undo")
	assert(game.construction.rows.is_empty() and game.inventory.count(Bag.SETTEE)==1)
	button.pressed.emit()
	id=game.construction.nearest(point,1.0)
	var original:=game.construction.position_of(game.construction.rows[id])
	game.room.submit("move",id,point+Vector2(3,0),.9,{"undoable":true})
	var undo:=InputEventKey.new()
	undo.physical_keycode=KEY_Z
	undo.pressed=true
	undo.ctrl_pressed=true
	game._input(undo)
	assert(game.construction.position_of(game.construction.rows[id])!=original)
	undo.ctrl_pressed=false
	game._input(undo)
	assert(game.construction.position_of(game.construction.rows[id])==original)
	game.room.submit("remove",id,point,0,{"undoable":true})
	assert(not game.construction.rows.has(id))
	game._undo_build()
	assert(game.construction.rows.has(id) and game.inventory.count(Bag.SETTEE)==0)
	game.room.submit("move",id,point+Vector2(3,0),.9,{"undoable":true})
	assert(game.construction.edit("move",Bag.make_id(),Bag.make_id(),id,point+Vector2(4,0),.45,false)=="")
	game._undo_build()
	assert(game.hud.notice.text.contains("其他人") and game.construction.position_of(game.construction.rows[id])==point+Vector2(4,0))
	game.room.submit("remove",id,point,0,{"undoable":true})
	game._toggle_build()
	assert(game.inventory.count(Bag.SETTEE)==1 and not is_instance_valid(game.construction.preview))
	goto(Estate.GATE+Vector2(0,2.85))
	game._toggle_build()
	button.mouse_entered.emit()
	assert(not game.hud.build_feedback.text.contains("可以摆放"))
	button.pressed.emit()
	assert(game.inventory.count(Bag.SETTEE)==1)
	game._toggle_build()

func field_marks() -> void:
	var me:=game.inventory.player_id()
	goto(Estate.Trails.TRAILS[0][2])
	await physics_frame
	game._step_landmarks()
	var event:=InputEventKey.new()
	event.keycode=KEY_G
	event.physical_keycode=KEY_G
	event.pressed=true
	game._input(event)
	assert(game.activities.marks.active.get(me,{}).get("kind","")=="线索")
	game._show("map")
	game.hud._waypoints[0]=Geo.BRIDGE
	game._input(event)
	assert(game.activities.marks.active[me].point==Geo.BRIDGE and game.hud.chart.party_marks[me].point==Geo.BRIDGE)
	game._show("")
	game.activities.marks.expiry[me]=Time.get_ticks_msec()-1
	game.activities.marks.prune(game)
	assert(not game.hud.marks_readout.visible and game.hud.mini.party_marks.is_empty())

func crossings() -> void:
	var trails:=game.estate.trails
	assert(trails.direction_at(Geo.FORK,Geo.CAMPS[2],0,true).contains("河谷石桥"))
	assert(trails.direction_at(Geo.FORK,Geo.FORD,0,false).contains("浅渡"))
	assert(trails.direction_at(Geo.FORK+Vector2(20,30),Geo.CAMPS[2],0,true)=="")
	assert(not game.estate.drivable(Geo.FORD))
	goto(Estate.HORSE_SITE)
	game._mount()
	goto(Geo.FORD-Vector2(27,0),-PI/2)
	key(KEY_W,true)
	var wet:=false
	for frame in 640:
		if absf(game.player.position.x-Geo.FORD.x)<4: wet=game.player.position.y<=Geo.river_level(Geo.FORD.y)+.2
		if game.player.position.x>Geo.FORD.x+22: break
		await physics_frame
	key(KEY_W,false)
	assert(wet and game.player.position.x>Geo.FORD.x+22,"马经过水面下的连续河床")
	game._dismount(true)
	goto(Estate.GARAGE+Vector2(0,3))
	game.activities.enter_car(game)
	game.activities.heading=-PI/2
	goto(Geo.BRIDGE-Vector2(31,0),-PI/2)
	key(KEY_W,true)
	var on_deck:=false
	for frame in 700:
		if absf(game.player.position.x-Geo.BRIDGE.x)<4: on_deck=game.player.position.y>Geo.river_level(Geo.BRIDGE.y)+.95
		if game.player.position.x>Geo.BRIDGE.x+27: break
		await physics_frame
	key(KEY_W,false)
	assert(on_deck and game.player.position.x>Geo.BRIDGE.x+27,"车辆应通过有实体桥面的河谷石桥")
	game.activities.leave_car(game)

func laps() -> void:
	goto(Estate.GARAGE+Vector2(0,3))
	game.activities.enter_car(game)
	for attempt in 2:
		goto(Estate.RACE_SITE)
		game.activities.request(game,"race_begin")
		for gate: int in Game.Activities.GATES:
			goto(Estate.RACE_POINTS[gate])
			for frame in 3: await physics_frame
			if attempt==1 and gate==2: assert(is_instance_valid(game.activities.lap.ghost))
		var result: Dictionary=game.activities.races[game.inventory.player_id()]
		assert(result.sectors.size()==3 and int(result.sectors[0])+int(result.sectors[1])+int(result.sectors[2])==int(result.time))
		if attempt==1: assert("快" in game.activities.lap.split_text or "慢" in game.activities.lap.split_text)
		assert(game.inventory.preference("vehicle_laps",{}).rose.last.path.size()>1)
	game.activities.leave_car(game)
	game.activities.select_vehicle(game,"touring")
	game.activities.enter_car(game)
	goto(Estate.RACE_SITE)
	game.activities.request(game,"race_begin")
	for gate: int in Game.Activities.GATES:
		goto(Estate.RACE_POINTS[gate])
		for frame in 3: await physics_frame
	assert(game.inventory.preference("vehicle_laps",{}).size()==2 and not is_instance_valid(game.activities.lap.ghost))

func key(code: Key,pressed: bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
