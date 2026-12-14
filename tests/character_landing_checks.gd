extends SceneTree
## Drive the shared rig through a jump on a real physics floor. Sample both
## ends of each shoe from first contact through the entire hip compression.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Movement := preload("res://engine/character/locomotion.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ground := StaticBody3D.new()
	var tile := CollisionShape3D.new()
	tile.shape = WorldBoundaryShape3D.new()
	ground.add_child(tile)
	root.add_child(ground)
	var passed := true
	var trials := 0
	for style in 3:
		var profile := Avatar.Profile.defaults("female" if style < 2 else "male")
		profile.outfit_base = mini(style, 1)
		var body := CharacterBody3D.new()
		var collider := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = .27 * (1. + (float(profile.body_build) - 50.) * .002)
		capsule.height = 1.95 * Avatar.Profile.height_factor(profile)
		collider.position.y = .025 + capsule.height * .5
		collider.shape = capsule
		body.add_child(collider)
		root.add_child(body)
		var actor := Avatar.spawn_in_world(body, profile, 0., 1, Hybrid.new())
		await physics_frame
		await physics_frame
		body.position = Vector3.UP * .65
		var floor_hit := body.move_and_collide(Vector3.DOWN, true)
		assert(floor_hit != null)
		var origin := body.position + floor_hit.get_travel()
		for hz in [30, 60, 120]:
			for speed in [0., 3.65, 6.2, Movement.RUN_SPEED]:
				var phases := [0., .125, .25, .375] if hz == 60 and speed == Movement.RUN_SPEED else [0.]
				for phase in phases:
					for held in [true, false]:
						trials += 1
						if not check_jump(actor, origin, hz, speed, held, phase):
							passed = false
		body.free()
	ground.free()
	if passed: print("CHARACTER_LANDING_OK trials=", trials)
	quit(0 if passed else 1)

func check_jump(actor: Avatar, origin: Vector3, hz: int, speed: float, held: bool, phase: float) -> bool:
	var rig := actor.skeleton
	var gait: Motion = actor.motion
	var body := gait.contact_body
	var dt := 1. / hz
	body.position = origin
	for frame in ceili(.6 * hz): actor.animate(dt, 0.)
	gait.phase = phase
	var idle_knees: Array[Quaternion] = []
	for limb in gait.limbs:
		idle_knees.append(rig.get_bone_pose_rotation(limb.shin))
	var velocity := 0.
	var height := 0.
	var vertical := 0.
	var windup := Movement.JUMP_WINDUP
	var launched := false
	var landed := -1
	var worst_sink := 0.
	var first_touch := INF
	var apex_bend := INF
	var apex_height := -INF
	var cross_swing := false
	var compression := 0.
	var settled_error := 0.
	var previous := [Vector3.ZERO, Vector3.ZERO]
	var ankle_speed := 0.
	# Same acceleration, windup, impulse and held jump gravity as exploration.
	for frame in range(-hz, ceili(1.1 * hz)):
		var crouch := 0.
		if frame >= 0 and not launched:
			windup = maxf(0., windup - dt)
			if windup <= 0.:
				vertical = Movement.TAKEOFF_SPEED
				launched = true
			else:
				crouch = 1. - windup / Movement.JUMP_WINDUP
		elif launched and landed < 0:
			vertical = Movement.jump_velocity(vertical, held, dt)
		height += vertical * dt
		if launched and height <= 0. and landed < 0:
			landed = frame
			height = 0.
			vertical = 0.
		velocity = move_toward(velocity, speed, 19. * dt)
		body.position.z += velocity * dt
		body.position.y = origin.y + height
		var before := body.global_transform
		actor.animate(dt, velocity, height <= 0., vertical, 0., crouch)
		assert(body.global_transform == before)
		if not launched: continue
		var age := (frame - landed) * dt
		if height > apex_height:
			apex_height = height
			var left := gait.limbs[0]
			var right := gait.limbs[1]
			# Measure along world Z, in metres after import and character scaling.
			var forward := rig.global_basis.transposed() * Vector3.FORWARD
			var hands := rig.get_bone_global_pose(left.hand).origin - rig.get_bone_global_pose(right.hand).origin
			var knees := rig.get_bone_global_pose(left.shin).origin - rig.get_bone_global_pose(right.shin).origin
			var hand_lead := forward.dot(hands)
			cross_swing = hand_lead * forward.dot(knees) < 0. and absf(hand_lead) > .55
			apex_bend = minf(rig.get_bone_pose_rotation(left.shin).get_angle(), rig.get_bone_pose_rotation(right.shin).get_angle())
		for i in 2:
			var limb := gait.limbs[i]
			var foot := rig.global_transform * rig.get_bone_global_pose(limb.foot)
			var relative := foot.origin - body.global_position
			if landed >= 0:
				for z in [0., -limb.toe_length]:
					var sole := foot * Vector3(0., -limb.rest_ankle.y, z)
					worst_sink = maxf(worst_sink, -sole.y)
					if sole.y <= .01: first_touch = minf(first_touch, age)
				if age < .07:
					ankle_speed = maxf(ankle_speed, relative.distance_to(previous[i]) / dt)
				if speed == 0. and age > .27:
					var knee := rig.get_bone_pose_rotation(limb.shin)
					settled_error = maxf(settled_error, knee.angle_to(idle_knees[i]))
			previous[i] = relative
		if landed >= 0:
			var dip := gait.rest_hips.y - rig.get_bone_pose_position(gait.pelvis).y
			compression = maxf(compression, dip)
	print("LAND ", actor.settings.gender, actor.current_style, " swing=", cross_swing, " held=", held, " phase=", phase, " hz=", hz, " speed=", speed,
		" sink_mm=%.3f touch_ms=%.1f apex_deg=%.1f dip=%.3f ankle_mps=%.2f settled_rad=%.3f" %
		[worst_sink * 1000., first_touch * 1000., rad_to_deg(apex_bend), compression, ankle_speed, settled_error])
	# Keep the approach smooth. Snapping straight to a ground keyframe on
	# touch would pass a penetration-only check but pop at high tick rates.
	return (worst_sink < .002 and first_touch <= dt and ankle_speed < 13. and cross_swing
		and is_finite(apex_bend) and apex_bend > 1. and compression > (.08 if held else .065) and settled_error < .04)
