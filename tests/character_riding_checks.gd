extends SceneTree
## Exercise the local rider, horse, collision and rig without loading the estate.
const Session := preload("res://games/princess/princess_session.gd")

class RideOnly extends Session:
	func _movement_axis() -> Vector2: return Vector2.UP
	func _sprint_held() -> bool: return false
	func _update_camera(_delta: float) -> void: pass
	func _note(_caption: String) -> void: pass

var game := RideOnly.new()

func _initialize() -> void:
	create_timer(12.).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _seated() -> bool:
	var rider := game.character
	var horse := game.horse
	if not game.mounted or game.weapon_hand.visible: return false
	if not is_equal_approx(horse.reins.get_blend_shape_value(0), 1.0): return false
	if rider.global_basis.z.normalized().dot(horse.global_basis.z.normalized()) < .999: return false
	var hips := rider.skeleton.to_global(rider.motion.rest_hips)
	if hips.distance_to(horse.seat.global_position + Vector3.UP * .10) > .001: return false
	for limb in rider.motion.limbs:
		var hand := rider.skeleton.to_global(rider.skeleton.get_bone_global_pose(limb.hand).origin)
		var rein := horse.body.to_global(Vector3(limb.side * .270, 2.018, .243))
		if hand.distance_to(rein) > .003: return false
	return true

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var site := Session.Estate.HORSE_SITE
	var floor_body := StaticBody3D.new()
	var ground := CollisionShape3D.new()
	ground.shape = BoxShape3D.new()
	ground.shape.size = Vector3(24., .2, 24.)
	floor_body.add_child(ground)
	floor_body.position = Vector3(site.x, -.1, site.y)
	world.add_child(floor_body)
	game.player = CharacterBody3D.new()
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	game.player.add_child(capsule)
	game.player.position = Vector3(site.x, .06, site.y)
	world.add_child(game.player)
	game.camera = Camera3D.new()
	world.add_child(game.camera)
	game.horse = Session.Horse.new()
	game.horse.position = Vector3(site.x, 0., site.y)
	game.horse.rotation.y = .97
	world.add_child(game.horse)
	game.profile_path = ""
	game.sandbox.game = game
	game.journal = Session.Journal.new()
	game.inventory = Session.Inventory.new()
	game.armory = Session.Armory.new(game.inventory)
	game.character_data = Session.Profile.defaults()
	game.character = game.characters.spawn(game.player, game.character_data)
	game.character.skeleton_rebuilt.connect(game._rebind_avatar)
	game._rebind_avatar()
	game._set_capsule(false)
	await physics_frame
	await physics_frame

	var clock: float = game.character.motion.elapsed
	game._mount()
	assert(_seated())
	assert(is_equal_approx(capsule.shape.height, 2.65))
	for i in 60:
		game.yaw += .017
		game._step_player(1. / 60.)
		assert(_seated())
		await physics_frame
	assert(is_equal_approx(game.character.motion.elapsed - clock, 1.0))
	assert(is_zero_approx(game.character.motion.gait) and game.horse.beat > 0.)
	assert(game.player.get_real_velocity().slide(Vector3.UP).length() > 6.)
	game._dismount()
	assert(_seated())
	game.player.velocity = Vector3.ZERO
	game._dismount()
	assert(not game.mounted and game.weapon_hand.visible and game.character.position.is_zero_approx())
	assert(is_zero_approx(game.horse.reins.get_blend_shape_value(0)))
	assert(capsule.shape.height < 2.65 and game.player.position.distance_to(game.horse.position) > .9)
	assert(is_equal_approx(game.character.motion.elapsed - clock, 1.0))
	for limb in game.character.motion.limbs:
		assert(game.character.skeleton.get_bone_pose_rotation(limb.thigh).get_angle() < .4)

	game._mount()
	var old_rig := game.character.skeleton
	game.character_data = Session.Profile.defaults("male")
	game.character.build(game.character_data)
	assert(game.character.skeleton != old_rig)
	assert(_seated())
	clock = game.character.motion.elapsed
	game._dismount()
	assert(not game.mounted and game.weapon_hand.visible)
	assert(is_equal_approx(game.character.motion.elapsed, clock))
	game._step_player(1. / 60.)
	assert(game.character.motion.gait > 0.)

	# A movement correction may reposition both actors. Map travel must still
	# detach them even when no safe dismount surface is available.
	game._mount()
	clock = game.character.motion.elapsed
	game._walk_to(game.player.position + Vector3.RIGHT * 24., .35)
	assert(_seated() and game.horse.position.is_equal_approx(game.player.position))
	game._dismount()
	assert(_seated())
	game._dismount(true)
	assert(not game.mounted and game.character.position.is_zero_approx())
	assert(is_zero_approx(game.horse.reins.get_blend_shape_value(0)))
	assert(is_equal_approx(game.character.motion.elapsed, clock))

	game.cues.free()
	game.combat_audio.free()
	game.sandbox.visuals.free()
	game.free()
	world.free()
	await process_frame
	await process_frame
	print("CHARACTER_RIDING_OK")
	quit()
