extends SceneTree
## Ride the public roads through all four regions with real movement and streamed collision.
const Game := preload("res://games/princess/princess_session.gd")
const Estate := Game.Estate
var game: Game
var travelled := 0.0

func _initialize() -> void:
	create_timer(1400,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for frame in 8: await physics_frame
	game._walk_to(game.estate.ground(Estate.DOCK)+Vector3.UP*.08)
	game._update_location()
	key(KEY_W,true)
	await follow([Vector2(0,68),Vector2(5,47),Vector2(20,35),Vector2(21,12),Vector2(22,-26),Estate.HORSE_SITE])
	key(KEY_W,false)
	await physics_frame
	game._interact()
	assert(game.mounted)
	key(KEY_W,true)
	await follow([Vector2(22,-52),Vector2(29,-63.5)])
	game.yaw=0
	for frame in 6: await physics_frame
	key(KEY_SPACE,true)
	await physics_frame
	key(KEY_SPACE,false)
	await follow([Vector2(29,-76),Vector2(0,-160),Vector2(0,-406),Estate.Geo.GATE])
	assert(game.journal.jumps>0,"骑马越过实体障碍")
	key(KEY_SHIFT,true)
	await follow(Estate.Geo.HUNT_ROAD.slice(1))
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	for frame in 55: await physics_frame
	assert(game.journal.camps.size()==4 and travelled>4900 and game.health>0)
	assert(not game.activities.hunt_active)
	key(KEY_T,true)
	await physics_frame
	key(KEY_T,false)
	assert(game.player.global_position.distance_to(game._spawn_position())<1.5 and not game.mounted)
	print("ESTATE_WILDERNESS_OK dock to four camps over ",roundi(travelled)," m, horse jump, persistent camp discovery and safe return")
	quit()

func follow(points: Array) -> void:
	for point: Vector2 in points:
		var previous := game.player.global_position
		var max_frames := ceili(Vector2(previous.x,previous.z).distance_to(point)*24)+240
		while max_frames>0:
			var direction := point-Vector2(previous.x,previous.z)
			if direction.length()<1.2: break
			game.yaw=atan2(-direction.x,-direction.y)
			await physics_frame
			travelled+=game.player.global_position.distance_to(previous)
			previous=game.player.global_position
			max_frames-=1
		assert(max_frames>0,"路段不通 %s → %s" % [previous,point])

func key(code: Key,down: bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)

