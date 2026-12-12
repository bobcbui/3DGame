extends SceneTree
## Exercise the playable island, including the physics step after a jump.

const Game := preload("res://games/sdf/game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const DNA := preload("res://scripts/character_dna.gd")

func _initialize() -> void:
	create_timer(45.0, true, false, true).timeout.connect(func():
		push_error("Island character test timed out")
		quit(1))
	_run.call_deferred()

func _run() -> void:
	var game := Game.instantiate()
	var data := Profile.defaults("male")
	data.wardrobe = {"glasses":"round_gold", "top":"mint_jacket"}
	var packet := DNA.encode(data, 8412)
	game.character_data = packet
	root.add_child(game)
	for frame in 40: await physics_frame
	assert(game.initial_content_built and game.player.is_on_floor())
	assert(game.avatar.export_dna() == packet and game.avatar.rig.sculpted)
	assert(game.avatar.rig.motion.contact_body == game.player)
	assert(game.world._residents.size() == 3)
	var skeletons := [game.avatar.rig.skeleton]
	for resident in game.world._residents:
		assert(resident.rig.sculpted and not skeletons.has(resident.rig.skeleton))
		skeletons.append(resident.rig.skeleton)
	var skills := game.find_child("SkillHotbar", true, false) as HBoxContainer
	assert(skills.is_visible_in_tree() and skills.get_child_count() == 5)

	# Simulate releasing the direction key while moving, then jumping in place.
	game._pointer_captured = false
	game.avatar.rotation.y = 1.25
	var origin: Vector3 = game.player.global_position
	game.player.velocity.x = game.WALK_SPEED
	for frame in 22: await physics_frame
	assert(game.player.global_position.x > origin.x + 0.1)
	assert(is_zero_approx(game.player.velocity.x))
	assert(is_equal_approx(game.avatar.rotation.y, 1.25))
	game._jump_buffer = 0.12
	for frame in 3: await physics_frame
	assert(not game.player.is_on_floor() and game.player.velocity.y > 0.0)
	var peak: float = game.player.global_position.y
	for frame in 70:
		await physics_frame
		peak = maxf(peak, game.player.global_position.y)
		assert(game.avatar.locks.attachment.global_transform.is_finite())
		assert(game.camera.global_transform.is_finite())
	assert(peak > origin.y + 0.8 and game.player.is_on_floor())
	assert(is_equal_approx(game.avatar.rotation.y, 1.25))
	game.free()
	await process_frame
	print("HYBRID_GAME_OK")
	quit()
