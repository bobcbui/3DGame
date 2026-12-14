extends SceneTree
## Exercise a visitor with the real avatar and room state, without loading the map.

const Visitors := preload("res://games/princess/estate_visitors.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Characters := preload("res://engine/character/character_factory.gd")
const STEP := 1. / 60.
const ID := "guest"
var room := Visitors.Room.new()
var view: Visitors
var avatar: MorphAvatar

func _initialize() -> void:
	create_timer(10., true, false, true).timeout.connect(func(): quit(1))
	run.call_deferred()

func _attach(actor: MorphAvatar, gear: String, stowed: bool, finish: String) -> BoneAttachment3D:
	var grip := BoneAttachment3D.new()
	grip.name = "RoyalWeaponGrip"
	grip.set_meta("item_id", gear)
	grip.set_meta("finish", finish)
	grip.bone_name = "J_Bip_C_Chest" if stowed else "J_Bip_R_Hand"
	actor.skeleton.add_child(grip)
	if stowed:
		actor.motion.set_right_weapon(null)
	else:
		var model := Visitors.Armory.model(gear, actor)
		Visitors.Armory.apply_finish(model, finish)
		grip.add_child(model)
		model.transform = Motion.RIGHT_WEAPON_GRIP
		actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, gear)
	return grip

func _grip() -> BoneAttachment3D:
	return avatar.skeleton.get_node_or_null("RoyalWeaponGrip") as BoneAttachment3D

func _advance(ticks: int) -> void:
	for tick in ticks: view.step(STEP, "self")

func run() -> void:
	var estate := Visitors.Estate.new()
	var stage := SubViewport.new()
	stage.size = Vector2i(1280, 720)
	root.add_child(stage)
	stage.add_child(estate)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.current = true
	camera.position = Vector3(0., 2.4, 4.)
	camera.look_at(Vector3.UP * 1.4)
	var factory := Characters.new()
	view = Visitors.new(estate, room, Visitors.Activities.new(), factory.spawn, _attach)
	room.members[ID] = {"name":"同行者"}
	room.avatars[ID] = MorphAvatar.defaults()
	room.positions[ID] = [Vector3.ZERO, .72, 0, "rose"]
	assert(view.perform(ID, "sword", "slash", Vector3.RIGHT) == null)
	_advance(1)
	avatar = view.avatars[ID]
	assert(is_equal_approx(avatar.rotation.y, .72) and not _grip())
	assert(check_nameplate(camera))
	assert(check_travel())
	assert(check_swimmer())
	assert(check_steps())
	assert(check_turns())
	assert(check_health_response())
	assert(check_actions())
	assert(check_pet())
	var pet := view._playback[ID].pet
	assert(is_instance_valid(pet))
	room.avatars.erase(ID)
	view.prune()
	assert(not is_instance_valid(pet))
	view.pet_strike(ID, Visitors.PetView.MOTH, Vector3.ONE)
	assert(avatar.is_queued_for_deletion() and not view.avatars.has(ID) and not view._playback.has(ID))
	assert(view.perform(ID, "sword", "slash", Vector3.RIGHT) == null)
	stage.free()
	room.free()
	print("ESTATE_VISITOR_MOTION_OK")
	quit()

func check_nameplate(camera: Camera3D) -> bool:
	var plate := view._playback[ID].plate
	assert(plate.visible and plate.title.text == room.members[ID].name and not plate.bar.visible)
	assert(not plate.title.no_depth_test and not plate.bar.no_depth_test)
	assert(plate.global_position.y > avatar.eye_y * avatar.model.scale.y * avatar.scale.y + .18)
	var first := plate.global_position.y
	var state := [Vector3.ZERO, .72, 0, "rose", false, 1, "", false, false, "original", 100]
	room.positions[ID] = state
	for distance: float in [4., 12.]:
		camera.position.z = distance
		camera.look_at(Vector3.UP * 1.4)
		_advance(1)
		assert(plate.bar.visible and plate.health == 100 and plate.strip.get_pixel(124, 4) == plate.MINT)
		var top := camera.unproject_position(plate.title.to_global(Vector3.UP * plate.title.font_size * plate.title.pixel_size))
		var bottom := camera.unproject_position(plate.title.global_position)
		print("VISITOR_TAG distance ", distance, " height ", plate.global_position.y, " pixels ", bottom.y - top.y)
		assert(absf(bottom.y - top.y - 16.) < .1)
	state[10] = 24
	_advance(1)
	assert(plate.strip.get_pixel(10, 4) == plate.AMBER and plate.strip.get_pixel(50, 4) != plate.AMBER)
	state[10] = 0
	_advance(1)
	assert(plate.bar.visible and plate.strip.get_pixel(3, 4) != plate.AMBER)
	camera.position.z = 4.
	room.avatars[ID].body_height = 100.
	room.avatars[ID].wardrobe = {"hat":"field_hat"}
	state[10] = 65
	_advance(6)
	assert(plate == view._playback[ID].plate and plate.global_position.y > first + .2)
	assert(plate.strip.get_pixel(10, 4) == plate.MINT)
	var tall := plate.global_position.y
	state[4] = true
	_advance(30)
	assert(plate.global_position.y < tall - .3)
	camera.position.z = 40.
	_advance(1)
	assert(not plate.visible)
	camera.position.z = 4.
	room.avatars[ID] = MorphAvatar.defaults()
	room.positions[ID] = [Vector3.ZERO, .72, 0, "rose"]
	_advance(30)
	assert(plate.visible and not plate.bar.visible)
	return true

func check_travel() -> bool:
	var state: Array = room.positions[ID]
	# A packet arrives every five ticks. Once at speed, individual stride
	# ticks must be even and stopping must consume no more than one sample.
	for speed: float in [3.65, 6.2]:
		var error := 0.
		for tick in 60:
			if tick % 5 == 0: state[0] += Vector3.RIGHT * STEP * 5. * speed
			var x := avatar.global_position.x
			view.step(STEP, "self")
			if tick >= 30:
				error = maxf(error, absf((avatar.global_position.x - x) / STEP - speed))
		print("VISITOR_STRIDE ",speed," max speed error ",error," gait ",avatar.motion.gait)
		assert(error < .01 and absf(avatar.motion.gait - speed) < .05)
		_advance(2)
		assert(avatar.global_position.is_equal_approx(state[0]))
		var phase: float = avatar.motion.phase
		state[0] += Vector3.UP
		_advance(20)
		assert(is_equal_approx(phase, avatar.motion.phase) and avatar.motion.gait < .1)
		state[0] += Vector3.RIGHT * 18.
		_advance(1)
		assert(avatar.global_position == state[0] and is_equal_approx(phase, avatar.motion.phase))
	return true

func check_swimmer() -> bool:
	var origin:=avatar.global_position
	room.positions[ID]=[Vector3(-55.,-.94,188.),0.,0,"rose",false,1,"sword",true]
	_advance(26)
	assert(view._playback[ID].swim.active and not _grip() and avatar.motion.swim_phase>0.)
	room.positions[ID][0]=origin
	_advance(26)
	assert(not view._playback[ID].swim.active and _grip()!=null)
	return true

func check_steps() -> bool:
	# Drive only the same 12 Hz presence packets the visitor gets in play.
	# Check actual support feet as well as speed, including a moving cast.
	var state := [Vector3.ZERO, .61, 0, "rose", false, 1, "bow", false]
	room.positions[ID] = state
	_advance(35)
	var gait: Motion = avatar.motion
	var rig := avatar.skeleton
	assert(not gait.contact_body)
	for direction: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]:
		var velocity := rig.global_basis.orthonormalized() * direction * 3.65
		var previous := [Vector3.INF, Vector3.INF]
		var slip := 0.
		var samples := 0
		for frame in 90:
			if frame % 5 == 0: state[0] += velocity * (5. * STEP)
			if frame == 36: assert(view.perform(ID, "bow", "bow_release", avatar.global_basis.z))
			_advance(1)
			if frame < 28: continue
			assert(gait._step_blend > .96 and gait._travel.dot(direction) > .96)
			for i in 2:
				var limb := gait.limbs[i]
				var point := rig.to_global(rig.get_bone_global_pose(limb.foot).origin)
				var phase := fposmod(gait.phase + i * .5, 1.)
				if phase > .045 and phase < .18 and previous[i].is_finite():
					slip += (point - previous[i]).slide(Vector3.UP).length()
					samples += 1
				previous[i] = point if limb.planted else Vector3.INF
		assert(samples >= 8)
		print("VISITOR_SUPPORT ", direction, " slip_m_s=", slip / (samples * STEP))
		assert(slip / (samples * STEP) < .045)
		if direction == Vector3.LEFT:
			state[0] += Vector3.RIGHT * 16.
			_advance(1)
			assert(avatar.global_position == state[0] and gait._step_blend == 0.)
		_advance(30)
		assert(gait._step_blend == 0. and avatar.global_position.is_equal_approx(state[0]))
	return true

func check_turns() -> bool:
	var state := [avatar.global_position, .22, 0, "rose", false, 1, "staff", false, false, "original", 100]
	room.positions[ID] = state
	_advance(34)
	var playback := view._playback[ID]
	for move: String in ["cast", "bow_release", "slash"]:
		var gear: String = Visitors.ACTIONS[move]
		var before := avatar.rotation.y
		var angle := -2.83 if move == "bow_release" else 2.83
		var goal := before + angle
		var heading := Vector3.BACK.rotated(Vector3.UP, goal)
		assert(view.perform(ID, gear, move, heading) == avatar)
		assert(is_equal_approx(avatar.rotation.y, before))
		var peak := 0.
		# Old presence packets must not pull the actor back during wind-up.
		var ticks := ceili(Motion.Combat.DURATIONS[move] * Motion.Combat.CONTACT / STEP)
		for tick in ticks:
			var last := avatar.rotation.y
			if tick == 3: state[10] -= 15
			_advance(1)
			if tick == 3: assert(avatar.motion._hit_age < .03)
			peak = maxf(peak, absf(angle_difference(last, avatar.rotation.y)))
		assert(peak < .48 and absf(angle_difference(avatar.rotation.y, goal)) < .001)
		assert(playback.turn_left == 0. and avatar.motion.combat.kind == move)
		assert(absf(avatar.motion._cast_pivot) > 2.7)
		print("VISITOR_TURN ", move, " peak_deg=", rad_to_deg(peak))
		state[1] = goal
		state[6] = gear
		_advance(50)
	# Small corrections still apply immediately, even across the yaw wrap.
	var fine := avatar.rotation.y + .19
	assert(view.perform(ID, "sword", "slash", Vector3.BACK.rotated(Vector3.UP, fine)))
	assert(playback.turn_left == 0. and absf(angle_difference(avatar.rotation.y, fine)) < .001)
	_advance(28)
	assert(view.perform(ID, "staff", "cast", -avatar.global_basis.z))
	_advance(2)
	var interrupted := avatar.rotation.y
	assert(playback.turn_left > 0. and view.perform(ID, "staff", "dodge", Vector3.RIGHT))
	_advance(8)
	assert(playback.turn_left == 0. and is_equal_approx(avatar.rotation.y, interrupted))
	_advance(36)
	assert(view.perform(ID, "staff", "cast", -avatar.global_basis.z))
	_advance(2)
	state[0] += Vector3.RIGHT * 16.
	state[1] = 0.
	_advance(1)
	assert(playback.turn_left == 0. and playback.action_left == 0.)
	assert(is_zero_approx(avatar.rotation.y) and avatar.motion.combat.kind.is_empty())
	return true

func check_health_response() -> bool:
	var state: Array = room.positions[ID]
	var motion: Motion = avatar.motion
	_advance(22)
	state[10] = 100
	_advance(1)
	assert(motion._hit_weight() == 0.)
	state[10] = 80
	_advance(3)
	var strike := motion._hit_weight()
	assert(strike > .75)
	_advance(16)
	assert(motion._hit_weight() == 0.)
	# The strength follows the visible ward. No repeated reaction on
	# later polls, healing, missing legacy health or an abrupt relocation.
	var ward := Node3D.new()
	ward.name = "StarWard"
	avatar.add_child(ward)
	state[10] = 60
	_advance(3)
	var blocked := motion._hit_weight()
	assert(blocked > .3 and blocked < .51 * strike)
	ward.free()
	_advance(16)
	room.positions[ID] = state.slice(0, 8)
	_advance(1)
	state[10] = 42
	room.positions[ID] = state
	_advance(1)
	assert(motion._hit_weight() == 0.)
	state[10] = 22
	state[0] -= Vector3.RIGHT * 16.
	_advance(2)
	assert(motion._hit_weight() == 0.)
	print("VISITOR_HIT strength=",strike," guarded=",blocked)
	return true

func check_actions() -> bool:
	var point := avatar.global_position
	room.positions[ID] = [point, 0., 0, "rose", false, 1, "sword", true, false, "lake"]
	_advance(1)
	assert(_grip().bone_name == "J_Bip_C_Chest")
	assert(not view.perform(ID, "staff", "slash", Vector3.RIGHT))
	assert(not view.perform(ID, "sword", "slash", Vector3.UP))
	assert(view.perform(ID, "bow", "bow_release", Vector3.RIGHT) == avatar)
	var bow := _grip()
	var limbs := bow.get_child(0).get_child(0) as Visitors.Armory.Hand.Bow
	point += Vector3.FORWARD * .3
	room.positions[ID][0] = point
	_advance(8)
	limbs.sync_pose()
	assert(limbs.arrow.visible and avatar.global_position == point)
	_advance(2)
	limbs.sync_pose()
	assert(not limbs.arrow.visible)
	assert(_grip() == bow and bow.get_meta("item_id") == "bow" and bow.bone_name == "J_Bip_R_Hand")
	assert(avatar.motion.combat.kind == "bow_release" and avatar.motion.combat.weight > .99)
	assert(is_equal_approx(avatar.rotation.y, PI * .5))
	room.positions[ID] = [point, 0., 0, "rose", false, 1, "bow", false, false, "dusk"]
	_advance(14)
	assert(_grip().get_meta("finish") == "dusk" and avatar.motion.combat.kind == "bow_release")
	_advance(20)
	assert(avatar.motion.combat.kind.is_empty() and absf(avatar.rotation.y) < .02)
	room.positions[ID][6] = "sword"
	for kind in ["slash","rising_slash","finishing_slash"]:
		assert(view.perform(ID, "sword", kind, Vector3.BACK) == avatar)
		var grip := _grip()
		_advance(11)
		assert(avatar.motion.combat.kind == kind and avatar.motion.combat.weight > .99)
		_advance(22)
		assert(_grip() == grip)
	assert(view.perform(ID, "staff", "cast", Vector3.BACK) == avatar)
	room.avatars[ID].wardrobe = {"top":"cream_knit"}
	_advance(9)
	assert(_grip().get_meta("item_id") == "staff" and avatar.motion.combat.kind == "cast")
	room.positions[ID][7] = true
	_advance(20)
	assert(_grip().bone_name == "J_Bip_C_Chest" and avatar.motion.combat.kind.is_empty())
	assert(avatar.settings.wardrobe == room.avatars[ID].wardrobe)
	assert(view.perform(ID, "sword", "dodge", Vector3.RIGHT) == avatar)
	_advance(8)
	assert(absf(avatar.motion._dodge.direction.x) > .99 and absf(avatar.rotation.y) < .01)
	_advance(25)
	assert(not avatar.motion._dodge)
	room.positions[ID][6] = ""
	_advance(1)
	assert(not _grip() and not avatar.motion._right_weapon)
	room.positions[ID][2] = 1
	assert(not view.perform(ID, "sword", "slash", Vector3.FORWARD))
	return true

func check_pet() -> bool:
	var playback := view._playback[ID]
	assert(not playback.pet)
	var moth := Visitors.PetView.MOTH
	var bird := Visitors.PetView.BIRD
	var state := [Vector3.ZERO, 0., 0, "rose", false, 1, "sword", true, false, "lake", 100, moth, false]
	room.positions[ID] = state
	room.positions["self"] = state.duplicate()
	room.members["self"] = {"name":"自己"}
	room.avatars["self"] = MorphAvatar.defaults()
	_advance(2)
	var pet := playback.pet
	assert(is_instance_valid(pet) and pet.get_parent() == avatar and pet.top_level)
	assert(pet.global_basis.get_scale().is_equal_approx(Vector3.ONE))
	assert(pet.global_position.distance_to(avatar.global_position) < 2.3)
	assert(pet.global_position.y > 1.35 and not view.avatars.has("self"))
	var point := Vector3(5., .72, -4.)
	view.pet_strike("self", moth, point)
	view.pet_strike(ID, moth, point)
	assert(pet._shots.get_child_count() == 0) # Follow mode only.
	state[12] = true
	view.pet_strike(ID, bird, point)
	view.pet_strike(ID, moth, Vector3.INF)
	assert(pet._shots.get_child_count() == 0)
	var facing := avatar.rotation.y
	view.pet_strike(ID, moth, point)
	view.pet_strike(ID, moth, point)
	assert(pet._shots.get_child_count() == 1 and avatar.rotation.y == facing)
	assert(pet.global_basis.z.dot((point - pet.global_position).slide(Vector3.UP).normalized()) > .999)
	assert(playback.action_left == 0. and avatar.motion.combat.kind.is_empty())
	# A presence update can arrive immediately before the reliable impact.
	var previous := pet._shots
	state[11] = bird
	view.pet_strike(ID, bird, point)
	assert(playback.pet == pet and not is_instance_valid(previous))
	assert(pet._shots.get_child_count() == 1)
	state[0] = Vector3.RIGHT * 14.
	_advance(1)
	assert(pet.global_position.distance_to(avatar.global_position) < 2.3)
	assert(pet._shots.get_child_count() == 0)
	state[2] = 1
	_advance(1)
	assert(not playback.pet and not is_instance_valid(pet))
	view.pet_strike(ID, bird, point)
	assert(not playback.pet)
	state[2] = 0
	_advance(1)
	assert(playback.pet and playback.pet_id == bird)
	state[10] = 0
	_advance(1)
	assert(not playback.pet)
	state[10] = 100
	state[11] = moth
	_advance(1)
	assert(playback.pet)
	room.positions.erase(ID)
	_advance(1)
	assert(not playback.pet)
	room.positions[ID] = state
	_advance(1)
	assert(playback.pet)
	for absent: Variant in ["", "invalid", state.slice(0, 11), state.slice(0, 4)]:
		if absent is Array: room.positions[ID] = absent
		else: state[11] = absent
		_advance(1)
		view.pet_strike(ID, moth, point)
		assert(not playback.pet)
	state[11] = moth
	room.positions[ID] = state
	_advance(1)
	print("VISITOR_PET_OK")
	return true
