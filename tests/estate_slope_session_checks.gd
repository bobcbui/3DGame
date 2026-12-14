extends "res://tests/estate_combat_playtest.gd"
## Real wetland terrain and session physics. Run with --fixed-fps 60.
## Optional arguments after -- are male and trace (every grounded frame).
const Motion := preload("res://scripts/character_motion.gd")
var _ray := PhysicsRayQueryParameters3D.new()
var _trace_feet := false
var _fallbacks := 0
var _peak_grade := 0.
var _failed := false

func run() -> void:
	create_timer(110., true, false, true).timeout.connect(func(): quit(1))
	var args := OS.get_cmdline_user_args()
	_trace_feet = "trace" in args
	var gender := "male" if "male" in args else "female"
	assert(Game.Profile.write(Game.Profile.defaults(gender), file) == OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY, 2013534544))
	await start()
	# Same site and approach as the combat replay's wetland marker.
	var site: Vector2 = game.activities.herds.habitats[Game.Wildling.CRANE]
	var offset := Vector2(3., 18.)
	game._walk_to(game.estate.ground(site + offset) + Vector3.UP * .09, atan2(offset.x, offset.y))
	_ray.exclude = [game.player.get_rid()]
	_ray.collision_mask = game.player.collision_mask
	for i in 30: await physics_frame
	game._focused = true
	game._sync_lock()
	print("WETLAND_SOLES ", gender, " origin ", game.player.global_position)
	press("F2", true)
	press("F2", false)
	await measure("staff_ready", 18)
	await measure("staff_still", 10, true)
	var heading := game.character.rotation.y
	_aim(game.yaw + 1.9)
	assert(game.character.motion.combat.kind == "cast")
	await measure("staff_turn", 32)
	assert(absf(angle_difference(game.character.rotation.y, heading)) > 1.)
	await measure("staff_rest", 12, true)
	press("F3", true)
	press("F3", false)
	await measure("bow_ready", 16)
	for direction: String in ["A", "D"]:
		var at := game.player.global_position
		press(direction, true)
		_aim(game.yaw)
		assert(game.character.motion.combat.kind == "bow_release")
		await measure("draw_" + direction, 19)
		press(direction, false)
		assert(game.player.global_position.distance_to(at) > .12)
		await measure("brake_" + direction, 27)
		await measure("rest_" + direction, 12, true)
	print("WETLAND_SOLES_END frames=", frame, " max_slope_deg=%.2f fallback_points=%d" % [_peak_grade, _fallbacks])
	game.free()
	if _failed or _peak_grade < 10.:
		quit(1)
		return
	print("ESTATE_SLOPE_SESSION_OK")
	quit()

func _aim(yaw: float) -> void:
	# Aim above the ground. The combat controller turns the character while
	# the movement axes stay camera-relative, just as in a manual shot.
	var target := game.player.global_position + Vector3.UP * 4. + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 8.
	game.combat.cast(game, 0, true, target)

func _height_error(point: Vector3) -> float:
	# Independent rays at the *solved* contact points, not the ankle targets.
	_ray.from = point + Vector3.UP * .75
	_ray.to = point + Vector3.DOWN * 1.25
	var hit := game.player.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or hit.normal.y < .45:
		_fallbacks += 1
		return point.y - Game.Estate.Geo.floor_at(Vector2(point.x, point.z))
	return point.y - float(hit.position.y)

func _sole(rig: Skeleton3D, limb: Motion.Limb) -> Vector3:
	var foot := rig.global_transform * rig.get_bone_global_pose(limb.foot)
	var heel := foot * Vector3(0., -limb.rest_ankle.y, 0.)
	var toe := foot * Vector3(0., -limb.rest_ankle.y, -limb.toe_length)
	return Vector3(_height_error(heel), _height_error((heel + toe) * .5), _height_error(toe))

func measure(label: String, ticks: int, settled := false) -> void:
	var motion: Motion = game.character.motion
	var worst := Vector4.ZERO
	var previous := [Vector3.INF, Vector3.INF]
	var grounded := 0
	var supports := 0
	var max_slope := 0.
	for i in ticks:
		await physics_frame
		frame += 1
		if not game.player.is_on_floor(): continue
		grounded += 1
		var slope := rad_to_deg(game.player.get_floor_normal().angle_to(Vector3.UP))
		max_slope = maxf(max_slope, slope)
		var feet := [_sole(motion.rig, motion.limbs[0]), _sole(motion.rig, motion.limbs[1])]
		var lowest := INF
		for j in 2:
			var gap: Vector3 = feet[j]
			assert(gap.is_finite())
			var low := gap[gap.min_axis_index()]
			var phase := fposmod(motion.phase + .5 * j, 1.)
			lowest = minf(lowest, low)
			worst.x = maxf(worst.x, -low)
			# An airborne toe is intentional on push-off. At rest every
			# landmark matters, including both ends of a shoe on a crease.
			if motion.gait < .025 or settled:
				worst.y = maxf(worst.y, gap[gap.max_axis_index()])
				supports += 1
			elif motion.limbs[j].planted and phase > .04 and phase < .16:
				worst.y = maxf(worst.y, low)
				supports += 1
			if previous[j].is_finite():
				var change: Vector3 = (gap - previous[j]).abs()
				worst.w = maxf(worst.w, change[change.max_axis_index()])
			previous[j] = gap
		worst.z = maxf(worst.z, lowest)
		if _trace_feet:
			print("SOLE_FRAME ", frame, " ", label, " at ", game.player.global_position,
				" slope %.2f phase %.3f heel/mid/toe mm " % [slope, motion.phase], feet[0] * 1000., " ", feet[1] * 1000.)
	_peak_grade = maxf(_peak_grade, max_slope)
	print("SOLE_PHASE ", label, " slope %.2f grounded %d/%d supports %d sink/support/both/step mm " %
		[max_slope, grounded, ticks, supports], worst * 1000.)
	if grounded == 0 or worst.x > .04 or worst.y > .04 or worst.z > .09:
		_failed = true
	if settled and (grounded < ticks or worst.w > .003 or game.player.get_real_velocity().length() > .05):
		_failed = true
