extends SceneTree
## Unarmed locomotion. A slide counts only while the same heel AND toe
## remain within one centimetre of the physics floor on successive samples.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")

class Contacts:
	var anchors := [Vector3.INF, Vector3.INF]
	var previous := [Vector3.INF, Vector3.INF]
	var push := Vector3.ZERO
	var loaded := 0.
	var drift := 0.
	var ankle_gap := INF
	var knee_gap := INF
	var air := 0.
	var max_air := 0.
	var samples := 0
	var floor_error := 0.

	func measure(gait: Motion, dt: float, cruising: bool) -> void:
		var rig := gait.rig
		var to_world := rig.global_transform
		var lowest := INF
		var ankles := 0.
		var knees := 0.
		for i in 2:
			var limb := gait.limbs[i]
			var local := rig.get_bone_global_pose(limb.foot)
			ankles -= limb.side * local.origin.x
			knees -= limb.side * rig.get_bone_global_pose(limb.shin).origin.x
			var shoe := to_world * local
			var heel := shoe * Vector3(0., -limb.rest_ankle.y, 0.)
			var toe := shoe * Vector3(0., -limb.rest_ankle.y, -limb.toe_length)
			lowest = minf(lowest, minf(heel.y, toe.y))
			# A running shoe has a short stance and often lands on its toe.
			# Check actual ankle travel relative to the actor, even if a lower
			# sampling rate misses the brief interval with both ends down.
			if cruising and minf(heel.y, toe.y) <= .018 and limb.planted:
				var relative := shoe.origin - to_world.origin
				if previous[i].is_finite():
					push += (Vector3(previous[i]) - relative).slide(Vector3.UP)
				previous[i] = relative
			else:
				previous[i] = Vector3.INF
			if maxf(absf(heel.y), absf(toe.y)) > .01:
				anchors[i] = Vector3.INF
			else:
				var point := (heel + toe) * .5
				if not anchors[i].is_finite():
					anchors[i] = point
				else:
					drift = maxf(drift, (point - Vector3(anchors[i])).slide(Vector3.UP).length())
					samples += 1
		ankle_gap = minf(ankle_gap, ankles)
		knee_gap = minf(knee_gap, knees)
		air = air + dt if lowest > .022 else 0.
		max_air = maxf(max_air, air)
		floor_error = maxf(floor_error, -lowest)
		if lowest < .018: loaded += dt

var actor: Avatar
var body := CharacterBody3D.new()
var label := ""
var passed := true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ground := StaticBody3D.new()
	var tile := CollisionShape3D.new()
	tile.shape = WorldBoundaryShape3D.new()
	ground.add_child(tile)
	root.add_child(ground)
	root.add_child(body)
	await physics_frame
	await physics_frame
	for model in ["Victoria", "Shino", "Rosewatch"]:
		label = model
		var profile := Avatar.Profile.defaults("male" if model == "Rosewatch" else "female")
		if model == "Shino":
			profile.outfit_base = 1
			profile.bangs = 1
		actor = Avatar.spawn_in_world(body, profile, 0., 1, Hybrid.new())
		for hz in [30, 60, 120]:
			for speed in [3.65, 6.2]:
				for hold in ([.8,.9,1.,1.1,1.2] if hz == 60 else [1.]):
					sample(hz, speed, hold, 0.)
				for angle in [90.,180.]:
					sample(hz, speed, 1., angle)
			for angle in [-90.,180.]:
				sample(hz, 3.65, .5, angle, true)
		actor.free()
	body.free()
	ground.free()
	if passed: print("CHARACTER_STOP_OK")
	quit(0 if passed else 1)

func sample(hz: int, speed: float, hold: float, angle: float, fixed := false) -> void:
	var gait: Motion = actor.motion
	var dt := 1. / hz
	# Match the exploration capsule's 25 mm floor clearance with a 1 mm
	# contact margin. The real probe rays intersect a flat floor at y = 0.
	body.position = Vector3(0., -.024, 0.)
	actor.rotation.y = .73 if fixed else 0.
	for i in ceili(.5 * hz): actor.animate(dt, 0.)
	gait.phase = 0.
	var initial := -gait.rig.global_basis.z.normalized() * speed
	var goal := initial.rotated(Vector3.UP, deg_to_rad(angle)) if angle else Vector3.ZERO
	var v := Vector3.ZERO
	var metrics := Contacts.new()
	var change := roundi(hz * hold)
	var stopped := angle == 0.
	var settle := 0.
	for frame in change + hz:
		var desired := initial if frame < change else goal
		v = v.move_toward(desired, (22. if desired.is_zero_approx() else 19.) * dt)
		body.position += v * dt
		var yaw := actor.rotation.y
		if not fixed and v.length() > .1:
			actor.rotation.y = lerp_angle(yaw, atan2(v.x, v.z), 1. - exp(-13. * dt))
		var before := body.global_transform
		actor.animate(dt, v.length(), true, 0., angle_difference(yaw,actor.rotation.y) / dt)
		assert(body.global_transform == before)
		if frame < change or (stopped and v.length() > 0.): continue
		metrics.measure(gait, dt, not stopped and v.is_equal_approx(goal))
		if stopped and frame >= change + hz - 3:
			for limb in gait.limbs:
				var foot := gait.rig.get_bone_global_pose(limb.foot).origin
				settle = maxf(settle, (foot - limb.rest_ankle).slide(Vector3.UP).length())
	var travel := (gait.rig.global_basis * gait._travel).normalized()
	var alignment := 1. if stopped else travel.dot(goal.normalized())
	var push := metrics.push.normalized().dot(goal.normalized())
	print("STEP %s %d %.2f %.1f %.0f %s drift_mm=%.2f ankle=%.3f knee=%.3f air=%.3f samples=%d align=%.3f rest=%.4f sink=%.4f load=%.3f push=%.3f" %
		[label,hz,speed,hold,angle,fixed,metrics.drift*1000.,metrics.ankle_gap,metrics.knee_gap,
		metrics.max_air,metrics.samples,alignment,settle,metrics.floor_error,metrics.loaded,push])
	if metrics.ankle_gap < .055 or metrics.knee_gap < .035 or alignment < .97:
		passed = false
	if metrics.floor_error > .005 or metrics.loaded < .35:
		passed = false
	if stopped and (metrics.drift > .035 or metrics.samples < 8 or metrics.max_air > .08 or settle > .004):
		passed = false
	if not stopped and (push < .95 or metrics.max_air > .25 or metrics.drift > .065):
		passed = false
	if speed < 5. and (metrics.samples == 0 or metrics.drift > .035 or metrics.max_air > .16):
		passed = false
