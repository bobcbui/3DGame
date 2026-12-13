extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Sill := preload("res://games/princess/estate_threshold.gd")
var game: Game
var file:="user://visit-%s.json"%OS.get_process_id()

func _initialize() -> void:
	create_timer(330,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func frames(ticks: int) -> void:
	for i in ticks: await physics_frame

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=file
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await frames(10)
	game.estate.prepare_scenery(Game.Harbor.town)
	game.set_physics_process(false)
	for i in range(1,108):
		game.estate.prepare_scenery(Game.Estate.Geo.Atlas.position_of(i))
	await frames(5)
	var tests:=0
	var open:=0
	var keys:={}
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.34
	capsule.height=1.74
	var shape:=PhysicsShapeQueryParameters3D.new()
	shape.shape=capsule
	shape.collision_mask=1
	shape.exclude=[game.player.get_rid()]
	var physics:=game.player.get_world_3d().direct_space_state
	for door: Sill in get_nodes_in_group(Sill.GROUP):
		tests+=1
		if keys.has(door.address()): print("Duplicate ",door.address())
		keys[door.address()]=true
		var front:=door.global_basis.z.normalized()
		var dx:=door.global_basis.x.normalized()
		var found:=false
		for offset: float in [0.,-.9,.9,-1.6,1.6]:
			for dist: float in [1.36,2.2,.8,2.75]:
				var hit:=door.global_position+front*dist+dx*offset
				var pt:=Vector2(hit.x,hit.z)
				if not Game.Estate.Geo.playable(pt): continue
				var contact:=physics.intersect_ray(PhysicsRayQueryParameters3D.create(hit+Vector3.UP*1.65,hit-Vector3.UP*1.7,1,[game.player.get_rid()]))
				hit.y=contact.position.y if contact else game.estate.ground(pt).y
				shape.transform=Transform3D(Basis(),hit+Vector3.UP*.98)
				if not physics.intersect_shape(shape,1).is_empty(): continue
				game.player.position=hit
				game.indoors=game.estate.in_residence(hit)
				if game.visits.closest(game)==door and game._near()=="visit_enter":
					found=true
					break
			if found: break
		if not found:
			print("BLOCKED ",door.title, " ",door.global_position," face ",front)
			continue
		# Exercise the regular interaction path. Skip only the wait between
		# animation frames, covered at real speed by estate_visits_checks.
		var doorstep:=game.player.position
		game._interact()
		assert(game.visits.crossing())
		game.visits.step(game,1.1)
		var room:=game.visits.interior
		assert(room and room.address==door.address() and is_instance_valid(room.host))
		game.player.position=room.partition.global_position+Vector3.BACK*1.6
		assert(game._near()=="visit_inner")
		game._interact()
		assert(room.partition.opened)
		game.player.position=room.front.global_position+Vector3.FORWARD*1.6
		assert(game._near()=="visit_exit")
		game._interact()
		game.visits.step(game,1.1)
		assert(not game.visits.active() and game.player.position.is_equal_approx(doorstep))
		open+=1
		await frames(1)
	assert(game.inventory.preference("addresses_visited",{}).size()==open)
	var suffix:=file.get_basename()
	game.free()
	for path in [file,suffix+".space.json",suffix+".estate.json"]: DirAccess.remove_absolute(path)
	if tests<116 or keys.size()!=tests or open!=tests:
		push_error("Accessible doorways %d/%d, distinct addresses %d"%[open,tests,keys.size()])
		quit(1)
		return
	print("ESTATE_THRESHOLDS_OK ",open)
	quit()
