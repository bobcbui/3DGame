extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Sill := preload("res://games/princess/estate_threshold.gd")
var game: Game
var file:="user://visit-%s.json"%OS.get_process_id()

func _initialize() -> void:
	create_timer(135,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func frames(ticks: int) -> void:
	for i in ticks: await physics_frame

func picture(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/visit-"+label+".png")

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=file
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await frames(10)
	game.estate.prepare_scenery(Game.Harbor.town)
	var doors:=get_nodes_in_group(Sill.GROUP)
	var selected: Sill
	var keys: Dictionary={}
	for door: Sill in doors:
		assert(not keys.has(door.address()))
		keys[door.address()]=true
		if door.title=="运河民居" and not selected: selected=door
	print("TOWN_DOORS ",doors.size())
	assert(selected)
	var front:=selected.global_basis.z.normalized()
	var step:=selected.global_position+front*1.65
	game._walk_to(step+Vector3.UP*.1,atan2(front.x,front.z))
	await frames(18)
	print("AT ",game.player.position," nearest ",game._near()," door ",selected.global_position)
	assert(game._near()=="visit_enter")
	var start:=game.player.position
	await picture("front")
	game._interact()
	assert(game.visits.crossing())
	await frames(28)
	await picture("push")
	await frames(48)
	assert(game.visits.active() and game.indoors and game.player.is_on_floor())
	assert(game.inventory.preference("addresses_visited",{}).size()==1)
	assert(not game.weapon_hand.visible)
	await picture("inside")
	var home:=game.visits.interior
	game._walk_to(home.host.global_position+Vector3.BACK*1.64)
	assert(game._near()=="visit_host")
	game._interact()
	assert(game._page=="talk" and game.inventory.preference("residents_met",{}).size()==1)
	game._show("quest")
	game.hud.commission_requested.emit("friends")
	assert(game._page=="" and game.hud._waypoints[0].is_finite())
	var neighbor:=game.hud._waypoints[0]
	assert(neighbor.distance_to(Vector2(start.x,start.z))<35)
	game._walk_to(home.partition.global_position+Vector3.BACK*1.6)
	assert(game._near()=="visit_inner")
	game._interact()
	await frames(48)
	assert(home.partition.opened)
	var space:=game.player.get_world_3d().direct_space_state
	var eye:=home.partition.global_position+Vector3.UP
	assert(space.intersect_ray(PhysicsRayQueryParameters3D.create(eye+Vector3.BACK,eye+Vector3.FORWARD,1)).is_empty())
	game._walk_to(home.front.global_position+Vector3.FORWARD*1.6,PI)
	assert(game._near()=="visit_exit")
	game._interact()
	await frames(72)
	assert(not game.visits.active() and not game.indoors)
	assert(game.player.position.distance_to(start)<.28)
	assert(Game.Inventory.new(file).preference("residents_met",{}).size()==1)
	assert(neighbor==Game.Quests.destination(game,"friends"))
	game._show("quest")
	game.hud.commission_requested.emit("courier")
	for i in 6:
		var actor: Node3D=game.estate.port_town.staff[i]
		if i<3: assert(game.hud._waypoints[0]==Vector2(actor.global_position.x,actor.global_position.z))
		game._walk_to(actor.global_position+Vector3.BACK*.65)
		assert(game._near()=="harbor_staff_%d"%i,"staff %d -> %s"%[i,game._near()])
		game._interact()
		assert(game._page=="talk")
		game._show("")
		game._refresh()
	assert(not game.hud._waypoints[0].is_finite())
	game._show("quest")
	await frames(2)
	await picture("quests")
	game.hud.commission_requested.emit("courier")
	assert(game.inventory.hunter_level()>1 and Game.Quests.paid("courier",Game.Inventory.new(file)))
	game.free()
	for path in [file,file.get_basename()+".space.json",file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_VISITS_OK")
	quit()
