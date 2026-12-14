extends SceneTree
## Real karts, avatars and visitor playback in a small stage, without either map.
const Session := preload("res://games/princess/princess_session.gd")
const Racing := preload("res://games/racing/racing_session.gd")
const Kart := Racing.Kart
const DT := 1. / 60.

class EstateOnly extends Session:
	func _update_camera(_delta: float) -> void: pass
	func _note(_caption: String) -> void: pass

class RaceOnly extends Racing:
	func _update_camera(_delta: float) -> void: pass
	func _update_hud() -> void: pass
	func _held(first: Key, _second: Key) -> bool: return first == KEY_D

func _initialize() -> void:
	create_timer(20.).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _seated(driver: MorphAvatar, kart: Kart) -> bool:
	var rig := driver.skeleton
	var local := kart.global_transform.affine_inverse() * rig.global_transform
	if local.basis.z.normalized().dot(Vector3.BACK) < .999: return false
	var hips := local * rig.get_bone_global_pose(driver.motion.pelvis).origin
	if absf(hips.y - Kart.SEAT.y) > .001 or absf(hips.z - Kart.SEAT.z) > .08: return false
	for limb in driver.motion.limbs:
		var wrist := local * rig.get_bone_global_pose(limb.hand)
		var shoulder := local * rig.get_bone_global_pose(limb.arm).origin
		var elbow := local * rig.get_bone_global_pose(limb.elbow).origin
		if driver.current_style == 0 and not driver.masculine \
				and not driver.wardrobe_nodes.has("top") and not driver.wardrobe_nodes.has("pants"):
			# The seam of the puff sleeve rolls into the shoulder at full lock
			# if all of the twist is absorbed above the elbow.
			var upper := rig.get_bone_pose_rotation(limb.arm)
			var swing := Quaternion(limb.arm_rest, (upper * limb.arm_rest).normalized())
			if upper.angle_to(swing) > deg_to_rad(23.): return false
		var bend := (elbow - shoulder).angle_to(wrist.origin - elbow)
		if bend < .4 or bend > 1.95 or elbow.x * limb.side > -.15: return false
		if rig.get_bone_pose_rotation(limb.hand).angle_to(Quaternion.IDENTITY) > .6: return false
		# Measure the actual palm in the wheel plane, including roll and steering.
		var palm := wrist * Vector3(-limb.side * .064, -.022, 0.)
		var radial := (palm - Kart.WHEEL_CENTER).rotated(Vector3.RIGHT, -Kart.WHEEL_TILT)
		var target: Vector3 = Vector3.LEFT * limb.side * Kart.WHEEL_RADIUS
		target = target.rotated(Vector3.BACK, -kart.steering * Kart.STEERING_ARC)
		if radial.distance_to(target) > .002: return false
		# Keep room for the skin around the thumb joint, without lifting
		# the thumb away from the wheel. The rim tube radius is 24.5 mm.
		var thumb := local * rig.get_bone_global_pose(limb.thumb_joints[1]).origin
		var tip := (thumb - Kart.WHEEL_CENTER).rotated(Vector3.RIGHT, -Kart.WHEEL_TILT)
		var clearance := Vector2(Vector2(tip.x, tip.y).length() - Kart.WHEEL_RADIUS, tip.z).length() - .0245
		if clearance < .008 or clearance > .018: return false
		var knee := local * rig.get_bone_global_pose(limb.shin).origin
		if palm.y - knee.y < .16: return false
	if driver.current_style == 1 and not driver.masculine and not driver.wardrobe_nodes.has("pants"):
		# The pleated side panels need to overlap the hip above the raised thigh.
		var pelvis := rig.get_bone_global_pose(driver.motion.pelvis).affine_inverse()
		for panel in driver.motion.skirt_panels:
			if panel.section != "Side": continue
			var seam := pelvis * rig.get_bone_global_pose(panel.bone).origin
			if seam.y - rig.get_bone_rest(panel.thigh).origin.y < .033: return false
	return true

func _race(world: Node3D) -> bool:
	var race := RaceOnly.new()
	race.track = Racing.Track.new()
	world.add_child(race.track)
	race.track.prepare_route()
	race._build_rivals()
	race.player = CharacterBody3D.new()
	world.add_child(race.player)
	race.kart = Kart.new()
	race.player.add_child(race.kart)
	race.kart.build(Color.AQUA)
	race.character = race._spawn_avatar(race.player, Session.Profile.defaults(), PI)
	race._motor = AudioStreamPlayer.new()
	race._reset_grid()
	var original := race.character.scale
	for base in ["Shino", "Victoria", "Rosewatch"]:
		var data := Session.Profile.defaults("male" if base == "Rosewatch" else "female")
		data.outfit_base = 0 if base == "Victoria" else 1
		for height in [0., 30., 50., 85., 100.]:
			data.body_height = height
			race.character.build(data)
			for steer in [-1., -.5, 0., .5, 1.]:
				race.kart.rotation.z = -.1 * steer
				race.kart.step(0., 20., steer, false, false)
				race.kart.place_driver(race.character)
				assert(_seated(race.character, race.kart) and race.character.scale.is_equal_approx(original))
	race._reset_grid()
	assert(is_zero_approx(race.kart.steering))
	for tick in 15: race._run(DT)
	assert(race.kart.steering > .9 and race.kart.rotation.z < -.03)
	assert(_seated(race.character, race.kart))
	for rival in race.rivals:
		assert(_seated(rival.driver, rival.vehicle))
		assert(is_equal_approx(rival.driver.motion.elapsed, DT * 15))
	race._motor.free()
	race.free()
	return true

func _estate(world: Node3D) -> bool:
	var game := EstateOnly.new()
	game.estate = Session.Estate.new()
	world.add_child(game.estate)
	game.room = Session.Room.new()
	game.inventory = Session.Inventory.new()
	game.player = CharacterBody3D.new()
	world.add_child(game.player)
	var col := CollisionShape3D.new()
	col.shape = CapsuleShape3D.new()
	game.player.add_child(col)
	game.character_data = Session.Profile.defaults()
	game.character = game._spawn_avatar(game.player, game.character_data, PI)
	game.weapon_hand = Session.WeaponGrip.new()
	game.armory = Session.Armory.new(game.inventory)
	var events := game.activities
	events.setup(game)
	game.player.position = events.kart.position
	var parked := events.kart.position
	events.enter_car(game)
	assert(events.car and events.kart.position.is_equal_approx(parked) and _seated(game.character, events.kart))
	var visitors := Session.Visitors.new(game.estate, game.room, events, game._spawn_avatar, Callable())
	game.room.members.guest = {"name":"guest"}
	game.room.avatars.guest = game.character_data
	for direction in [-1., 1.]:
		for tick in 18:
			var travel := events.drive(Vector2(1., direction), DT)
			game.player.position += travel * absf(events.speed) * DT
			game.character.animate(DT, absf(events.speed))
			events._step_car(game, DT)
			assert(_seated(game.character, events.kart))
			if tick % 5 == 0:
				game.room.positions.guest = [game.player.position, game.character.rotation.y, 2, "rose"]
			visitors.step(DT, "host")
			assert(_seated(visitors.avatars.guest, visitors._rides.guest))
			assert(visitors._rides.guest.global_basis.z.dot(events.kart.global_basis.z) > .9)
		assert(visitors._rides.guest.steering > .25)
		events.speed = 0.
	assert(is_equal_approx(game.character.motion.elapsed, DT * 36))
	assert(is_equal_approx(visitors.avatars.guest.motion.elapsed, DT * 36))
	var thumb: int = game.character.motion.limbs[0].thumb_joints[0]
	var grip := game.character.skeleton.get_bone_pose_rotation(thumb)
	events.leave_car(game)
	assert(game.character.skeleton.get_bone_pose_rotation(thumb).angle_to(grip) > .2)
	assert(not events.car and game.character.position.is_zero_approx() and game.weapon_hand.visible)
	assert(is_zero_approx(game.character.motion.gait) and col.shape.height > 1.5)
	assert(is_zero_approx(events.kart.steering))
	parked = events.kart.position
	events.enter_car(game)
	events.leave_car(game)
	assert(events.kart.position.is_equal_approx(parked))
	# A driver can switch vehicle type or board shared transport. The other
	# ride types keep their own axis, visibility and deck offsets.
	var point := game.player.position
	game.room.positions.guest = [point, .5, 2, "sprint"]
	visitors.step(DT, "host")
	assert(_seated(visitors.avatars.guest, visitors._rides.guest))
	game.room.positions.guest = [point, .5, 2, "touring"]
	visitors.step(DT, "host")
	assert(not visitors.avatars.guest.visible and visitors._rides.guest is Session.Activities.Touring)
	game.room.positions.guest = [point, .5, Session.Harbor.FERRY_RIDE, "rose"]
	visitors.step(DT, "host")
	assert(visitors.avatars.guest.visible and visitors.avatars.guest.global_position == point)
	assert(visitors._rides.guest.position.is_equal_approx(point - Vector3.UP * Session.Harbor.PASSENGER_Y))
	game.room.positions.guest = [point, .5, Session.Gondola.RIDE, "rose"]
	visitors.step(DT, "host")
	assert(visitors._rides.guest.position.is_equal_approx(point - Vector3.UP * .079))
	game.room.positions.guest = [game.player.position, game.character.rotation.y, 0, "rose"]
	visitors.step(DT, "host")
	assert(not visitors._rides.has("guest") and visitors.avatars.guest.global_position == game.player.position)
	game.room.free()
	game.weapon_hand.free()
	game.cues.free()
	game.combat_audio.free()
	game.sandbox.visuals.free()
	game.free()
	return true

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	assert(_race(world))
	assert(_estate(world))
	world.free()
	await process_frame
	await process_frame
	print("CHARACTER_DRIVER_OK")
	quit()
