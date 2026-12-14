extends "res://tests/estate_sole_checks.gd"
## Use the outdoor capsule's actual resting height. Its centreline floats
## above a steep floor even when the capsule is touching the terrain.
const ANGLES := [0., 31., 49.]

func run() -> void:
	var ground := StaticBody3D.new()
	root.add_child(ground)
	for i in ANGLES.size():
		var basis := Basis(Vector3.BACK, deg_to_rad(ANGLES[i]))
		var box := BoxShape3D.new()
		box.size = Vector3(36., .25, 36.)
		var tile := CollisionShape3D.new()
		tile.shape = box
		tile.transform = Transform3D(basis, Vector3.RIGHT * i * 38. + basis * Vector3.DOWN * .125)
		ground.add_child(tile)
	var body := CharacterBody3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .27
	capsule.height = 1.95
	var collider := CollisionShape3D.new()
	collider.position.y = .025 + capsule.height * .5
	collider.shape = capsule
	body.add_child(collider)
	root.add_child(body)
	await physics_frame
	await physics_frame
	for gender: String in ["female", "male"]:
		var actor := Avatar.spawn_in_world(body, Avatar.Profile.defaults(gender), 0., 1, Hybrid.new())
		var grip := BoneAttachment3D.new()
		grip.bone_name = "J_Bip_R_Hand"
		actor.skeleton.add_child(grip)
		for i in ANGLES.size():
			var base := Vector3.RIGHT * i * 38.
			body.position = base + Vector3.UP * .65
			var hit := body.move_and_collide(Vector3.DOWN, true)
			assert(hit != null)
			var normal := hit.get_normal()
			assert(absf(rad_to_deg(normal.angle_to(Vector3.UP)) - ANGLES[i]) < .2)
			var origin := body.position + hit.get_travel()
			actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "staff")
			var turn := traverse(actor, base, origin, normal, 0.)
			actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "bow")
			var lateral := Vector4.ZERO
			for speed: float in [-3.65, 3.65, -6.2, 6.2]:
				lateral = lateral.max(traverse(actor, base, origin, normal, speed))
			print("SLOPE ", gender, " ", ANGLES[i], " sink/support/stopped/sway turn ", turn, " strafe ", lateral)
			assert(turn.x < .001 and turn.y < .001 and turn.z < .001)
			assert(lateral.x < .001 and lateral.y < .007 and lateral.z < .001 and lateral.w < .001)
		actor.free()
	body.free()
	ground.free()
	print("ESTATE_SLOPE_FOOTWORK_OK")
	quit()

func traverse(actor: Avatar, base: Vector3, origin: Vector3, normal: Vector3, speed: float) -> Vector4:
	var rig := actor.skeleton
	var motion: Motion = actor.motion
	var slopes := Vector3(-normal.x / normal.y, 0., 0.)
	var previous := [Vector3.ZERO, Vector3.ZERO]
	var worst := Vector4.ZERO
	var supports := 0
	var velocity := 0.
	var distance := 0.
	motion.phase = 0.
	for frame in range(-26, 104):
		var active := frame >= 0 and frame < 64
		var rotating := active and speed == 0.
		velocity = move_toward(velocity, speed if active else 0., 88. * STEP)
		distance += velocity * STEP
		motion.contact_body.position = origin + Vector3(distance, slopes.x * distance, 0.)
		var before := motion.contact_body.global_transform
		actor.rotation.y = frame * TAU / 64. if rotating else 0.
		if frame == 20:
			actor.play_combat_pose("cast" if rotating else "bow_release")
		actor.animate(STEP, absf(velocity), true, 0., TAU / (64. * STEP) if rotating else 0., 0., normal)
		assert(motion.contact_body.global_transform == before)
		if frame < 0:
			continue
		for j in 2:
			var limb := motion.limbs[j]
			var gap := gaps(rig, limb, base, slopes)
			assert(gap.is_finite())
			var lowest := gap[gap.min_axis_index()]
			var error := gap.abs()
			var highest := error[error.max_axis_index()]
			worst.x = maxf(worst.x, -lowest)
			var phase := fposmod(motion.phase + .5 * j, 1.)
			if rotating or (active and limb.planted and phase > .04 and phase < .16):
				supports += 1
				worst.y = maxf(worst.y, highest if rotating else lowest)
			if frame >= 88:
				worst.z = maxf(worst.z, highest)
			if frame >= 96:
				worst.w = maxf(worst.w, previous[j].distance_to(gap))
			previous[j] = gap
	assert(supports >= 8)
	return worst
