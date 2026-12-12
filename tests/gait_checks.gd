extends SceneTree
## Check both shoes in world space while the avatar moves at gameplay speed.
const Avatar = preload("res://scripts/rigged_avatar.gd")
const Game = preload("res://scripts/exploration.gd")

class Step:
	var min_knee := 180.0
	var max_knee := 0.0
	var max_height := 0.0
	var hand_min := INF
	var hand_max := -INF
	var tracking := false
	var anchor := Vector2.ZERO
	var drift := 0.0
	var contacts := 0

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for style in [0, 1]:
		var avatar := Avatar.new()
		root.add_child(avatar)
		avatar.scale = Vector3.ONE * 0.55
		var settings := Avatar.defaults()
		settings.outfit_base = style
		settings.bangs = style
		avatar.build(settings)
		for hz in [30, 60]:
			for speed: float in [Game.WALK_SPEED, Game.RUN_SPEED]:
				_check_stride(avatar, speed, hz, style)
		avatar.free()
	quit(1 if failed else 0)

func _check_stride(avatar: Node3D, speed: float, hz: int, style: int) -> void:
	var rig: Skeleton3D = avatar.skeleton
	var steps := [Step.new(), Step.new()]
	var sprint := speed == Game.RUN_SPEED
	for frame in 5 * hz:
		avatar.position.z += speed / hz
		avatar.animate(1.0 / hz, speed)
		if frame < hz:
			continue
		for i in steps.size():
			var limb = avatar.motion.limbs[i]
			var step: Step = steps[i]
			var thigh := rig.get_bone_global_pose(limb.thigh).origin
			var knee := rig.get_bone_global_pose(limb.shin).origin
			var foot := rig.get_bone_global_pose(limb.foot)
			var bend := 180.0 - rad_to_deg((thigh - knee).angle_to(foot.origin - knee))
			step.min_knee = minf(step.min_knee, bend)
			step.max_knee = maxf(step.max_knee, bend)
			step.max_height = maxf(step.max_height, foot.origin.y - limb.rest_ankle.y)
			var hand := rig.get_bone_global_pose(limb.hand).origin.z
			step.hand_min = minf(step.hand_min, hand)
			step.hand_max = maxf(step.hand_max, hand)
			var cycle := fposmod(avatar.motion.phase + 0.5 * i, 1.0)
			if cycle < 0.10 or cycle > (0.26 if sprint else 0.36):
				step.tracking = false
				continue
			var sole := Vector3(0.0, -limb.rest_ankle.y, -limb.toe_length) if sprint else Vector3.ZERO
			var world := rig.to_global(foot * sole)
			var contact := Vector2(world.x, world.z)
			if not step.tracking:
				step.tracking = true
				step.anchor = contact
				step.contacts += 1
			step.drift = maxf(step.drift, contact.distance_to(step.anchor))
	var left: Step = steps[0]
	var right: Step = steps[1]
	var knee_gap := absf(left.min_knee - right.min_knee)
	var hand_gap := maxf(absf(left.hand_min - right.hand_min), absf(left.hand_max - right.hand_max))
	var drift := maxf(left.drift, right.drift)
	print("rig=%d speed=%.2f hz=%d knee_gap=%.2f deg support_drift=%.3f m" % [style, speed, hz, knee_gap, drift])
	if knee_gap > 2.0 or absf(left.max_height - right.max_height) > 0.012 or hand_gap > 0.025:
		push_error("Unequal left and right strides")
		failed = true
	if mini(left.contacts, right.contacts) < 3 or drift > 0.035:
		push_error("Support foot slips at gameplay speed")
		failed = true
	for step: Step in steps:
		if step.min_knee < 5.0 or (sprint and step.max_knee < 100.0):
			push_error("Leg locks in extension or loses its running recovery")
			failed = true
