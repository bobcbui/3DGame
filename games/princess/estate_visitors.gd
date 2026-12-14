extends RefCounted
## Remote presentation only. The room owns membership and the wire format.
## Avatar and equipment factories are shared with the local character.

const Activities := preload("res://games/princess/space_activities.gd")
const Estate := Activities.Estate
const Room := Activities.Room
const Harbor := Estate.Geo.Harbor
const RiggedAvatar := preload("res://scripts/rigged_avatar.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const Horse := preload("res://games/princess/princess_mount.gd")
const Ferry := preload("res://games/princess/estate_ferry.gd")
const Gondola := preload("res://games/princess/estate_gondola.gd")
const PetView := preload("res://games/princess/estate_pet_view.gd")
const Swimming:=preload("res://games/princess/estate_swimming.gd")
const Profile:=preload("res://scripts/character_profile.gd")

# Only the first four fields are required for older visitors.
enum Field { POSITION, HEADING, MOUNT, VEHICLE, CROUCHED, RANK, GEAR, STOWED, TIGER_CLOTH, FINISH, HEALTH, PET, PET_AUTO }

# Presence is sent every .08 s. Leave one physics tick of overlap to
# absorb small delivery variations, then stop exactly at the last point.
const TRAVEL_TIME := .10
const ACTIONS := {"slash":"sword", "rising_slash":"sword", "finishing_slash":"sword",
	"thrust":"sword", "heavy":"sword", "cast":"staff", "bow_release":"bow"}

class Nameplate extends Node3D:
	const RANGE := 36.
	const MINT := Color("70e8bf")
	const AMBER := Color("ffbe60")
	var title := Label3D.new()
	var bar := Sprite3D.new()
	var strip := Image.create(128, 10, false, Image.FORMAT_RGBA8)
	var health := -2
	var height := 0.

	func _init() -> void:
		name = "VisitorNameplate"
		title.font = preload("res://assets/ui_font.ttc")
		title.font_size = 32
		title.outline_size = 4
		title.modulate = Color("eefff9")
		title.outline_modulate = Color("102135")
		title.pixel_size = .5
		bar.pixel_size = .5
		for part: GeometryInstance3D in [title, bar]:
			part.visibility_range_end = RANGE
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(part)

	func _health(value: int) -> void:
		if value == health: return
		health = value
		bar.visible = value >= 0
		title.position.y = 13. if bar.visible else 5.
		if not bar.visible: return
		# Update one small texture only when health changes. The dark rim
		# and fill share a single plane and never compete in the depth buffer.
		strip.fill(Color.TRANSPARENT)
		strip.fill_rect(Rect2i(1, 0, 126, 10), Color("102135ed"))
		if value > 0:
			strip.fill_rect(Rect2i(3, 2, roundi(value * 1.22), 6), AMBER if value <= 30 else MINT)
		if bar.texture: (bar.texture as ImageTexture).update(strip)
		else: bar.texture = ImageTexture.create_from_image(strip)

	func sync(avatar: RiggedAvatar, caption: String, hp: int, weight: float) -> void:
		if title.text != caption: title.text = caption
		_health(hp)
		var camera := get_viewport().get_camera_3d()
		visible = camera != null and camera.global_position.distance_squared_to(avatar.global_position) < RANGE * RANGE
		if not visible: return
		var rig := avatar.skeleton
		var head := rig.get_bone_global_pose(avatar.motion.head).origin
		# Use the same eye-to-height ratio as the fitted equipment. Follow
		# crouches and saddle height, damping the downward bob of each step.
		head.y += avatar.eye_y / .897 - avatar.head_y
		var crown := rig.to_global(head).y - avatar.global_position.y
		if avatar.wardrobe_nodes.has("hat"): crown += .08
		height = maxf(crown, lerpf(height, crown, weight))
		var at := avatar.global_position + Vector3.UP * (height + .055)
		var view := camera.get_camera_transform()
		var depth := (view.origin - at).dot(view.basis.z)
		if depth <= camera.near:
			hide()
			return
		# One local unit is a screen pixel. Both children use normal 3D
		# depth testing, so walls occlude the label along with the avatar.
		var screen_height:=get_viewport().get_visible_rect().size.y
		# The game can be fitted from a 960px canvas into a shorter window.
		if get_viewport().get_parent() is SubViewportContainer:
			screen_height=minf(screen_height,maxf(720.,get_window().size.y))
		var pixel := 2. * depth / (screen_height * camera.get_camera_projection().y.y)
		pixel *= 1. - .25 * smoothstep(15., RANGE, depth)
		global_transform = Transform3D(view.basis.scaled(Vector3.ONE * pixel), at + view.basis.y * 9. * pixel)

class Playback:
	var swim:=Swimming.new()
	var plate := Nameplate.new()
	var target := Vector3.INF
	var travel_left := 0.0
	var ride := 0
	var action_left := 0.0
	var turn_left := 0.0
	var turn_to := 0.0
	var pet: PetView
	var pet_id := ""
	var pet_action := 0.
	var pet_heading := 0.
	var pet_time := 0.

	func begin_turn(actor: RiggedAvatar, direction: Vector3) -> void:
		turn_to = atan2(direction.x, direction.z)
		turn_left = Activities.Combat.turn_duration(angle_difference(actor.rotation.y, turn_to))
		if turn_left == 0.: actor.rotation.y = turn_to

	func advance_turn(actor: RiggedAvatar, delta: float) -> void:
		if turn_left <= 0.: return
		actor.rotation.y = lerp_angle(actor.rotation.y, turn_to, minf(1., delta / turn_left))
		turn_left = maxf(0., turn_left - delta)

	func clear_pet() -> void:
		if is_instance_valid(pet): pet.free()
		pet = null
		pet_id = ""
		pet_action = 0.

	func sync_pet(owner: RiggedAvatar, species: String, delta: float, speed: float, snap: bool, pack: Dictionary) -> void:
		if species.is_empty():
			if pet: clear_pet()
			return
		var camera := owner.get_viewport().get_camera_3d()
		var limit := PetView.RANGE + (5. if pet else 0.)
		if camera and owner.global_position.distance_squared_to(camera.global_position) > limit * limit:
			if pet: clear_pet()
			return
		if not pet:
			pet = PetView.new()
			pet.name = "VisitorCompanion"
			# Let the visitor own the effect lifetime without inheriting the
			# avatar scale or snapping the pet through its body on sharp turns.
			pet.top_level = true
			owner.add_child(pet)
			snap = true
		if species != pet_id:
			pet_id = species
			pet.setup(species)
			pet_action = 0.
		var yaw := owner.global_rotation.y
		var weight := 1. if snap else 1. - exp(-10. * delta)
		pet_time += delta
		pet_heading = lerp_angle(pet_heading, yaw, weight)
		var hover := 1.54 + .085 * sin(pet_time * 2.35) + pet.above_pack(owner.global_position, pack, delta, snap)
		var offset := Vector3(1.18 + .08 * sin(pet_time * 1.6), hover, -.24).rotated(Vector3.UP, pet_heading)
		pet.global_position = owner.global_position + offset
		pet_action = 0. if snap else maxf(0., pet_action - delta)
		if pet_action <= 0.: pet.rotation.y = lerp_angle(pet.rotation.y, yaw, weight)
		if snap: pet.reset_physics_interpolation()
		pet.step(delta, speed)

var avatars: Dictionary[String, RiggedAvatar] = {}
var _playback: Dictionary[String, Playback] = {}
var _rides: Dictionary[String, Node3D] = {}
var estate: Estate
var room: Room
var activities: Activities
var _spawn_avatar: Callable
var _attach_gear: Callable
var _local_id := ""


func _init(world: Estate, session_room: Room, events: Activities, spawn: Callable, attach: Callable) -> void:
	estate = world
	room = session_room
	activities = events
	_spawn_avatar = spawn
	_attach_gear = attach


func prune() -> void:
	for id: String in avatars.keys():
		if room.avatars.has(id): continue
		_playback[id].clear_pet()
		avatars[id].queue_free()
		avatars.erase(id)
		_playback.erase(id)
		if _rides.has(id):
			_rides[id].queue_free()
			_rides.erase(id)


func _spawn(id: String, point: Vector3) -> void:
	var avatar := _spawn_avatar.call(estate, room.avatars[id], 0.0) as RiggedAvatar
	avatar.global_position = point
	avatar.motion.track_world_steps(true)
	avatars[id] = avatar
	_playback[id] = Playback.new()
	avatar.add_child(_playback[id].plate)


func perform(id: String, gear: String, motion: String, heading: Vector3) -> RiggedAvatar:
	var visitor: RiggedAvatar = avatars.get(id)
	if not is_instance_valid(visitor) or visitor.is_queued_for_deletion() \
			or not room.avatars.has(id) or not room.members.has(id):
		return null
	var state: Array = room.positions.get(id, [])
	var direction := heading.slide(Vector3.UP)
	if state.size() <= Field.VEHICLE or state[Field.MOUNT] != 0 or _rides.has(id) \
			or not direction.is_finite() or direction.is_zero_approx():
		return null
	var playback := _playback[id]
	if motion == "dodge":
		# Face the opponent through a sidestep or retreat, as the local rig does.
		playback.turn_left = 0.
		visitor.play_dodge_pose(direction.normalized(), .27)
		playback.action_left = .41
	else:
		if ACTIONS.get(motion) != gear: return null
		var finish := str(state[Field.FINISH]) if state.size() > Field.FINISH and state[Field.GEAR] == gear else "original"
		_sync_visitor_gear(visitor, gear, false, finish)
		# Preserve the starting heading for the rig's planted casting step.
		# Complete the turn during wind-up, before the projectile leaves.
		playback.begin_turn(visitor, direction)
		visitor.play_combat_pose(motion)
		playback.action_left = .34
	return visitor


static func _pet_species(state: Array) -> String:
	if state.size() <= Field.PET or state[Field.MOUNT] != 0 or state[Field.HEALTH] <= 0: return ""
	var species: Variant = state[Field.PET]
	return species if species is String and PetView.Pets.PETS.has(species) else ""


func pet_strike(actor: String, pet_id: String, point: Vector3) -> void:
	# Only mirror a confirmed remote attack. A late event after a dismissal,
	# species change or room exit must never restore a previous companion.
	if actor == _local_id or pet_id.is_empty() or not point.is_finite(): return
	if not room.avatars.has(actor) or not room.members.has(actor) or _rides.has(actor): return
	var visitor: RiggedAvatar = avatars.get(actor)
	if not is_instance_valid(visitor) or visitor.is_queued_for_deletion(): return
	var state: Array = room.positions.get(actor, [])
	if state.size() <= Field.PET_AUTO or state[Field.PET_AUTO] != true or _pet_species(state) != pet_id: return
	var playback := _playback[actor]
	if playback.pet_id != pet_id: playback.sync_pet(visitor, pet_id, 0., 0., false, activities._field_pack)
	var pet := playback.pet
	if not pet or playback.pet_action > 0.: return
	var direction := (point - pet.global_position).slide(Vector3.UP)
	if not direction.is_zero_approx(): pet.rotation.y = atan2(direction.x, direction.z)
	playback.pet_action = .38
	pet.strike(point)


func step(delta: float, local_id: String) -> void:
	_local_id = local_id
	for id: String in _playback:
		if _playback[id].pet and (id == local_id or not room.positions.has(id) or not room.avatars.has(id) or not room.members.has(id)):
			_playback[id].clear_pet()
	var weight := 1.0 - exp(-16.0 * delta)
	for id: String in room.positions:
		if id == local_id or not room.avatars.has(id) or not room.members.has(id): continue
		var state: Array = room.positions[id]
		if state.size() <= Field.VEHICLE:
			if _playback.has(id): _playback[id].clear_pet()
			continue
		var ground: Vector3 = state[Field.POSITION]
		var riding := int(state[Field.MOUNT])
		if riding in [1, 2] and Estate.Geo.pedestrian_only(Vector2(ground.x, ground.z)):
			riding = 0
		var point := ground + Activities.CAR_LIFT + Activities.Kart.DRIVER_ROOT if riding == 2 else ground
		if not avatars.has(id):
			_spawn(id, point)
			avatars[id].rotation.y = state[Field.HEADING]
		var visitor := avatars[id]
		var playback := _playback[id]
		var previous_mount: Node3D = _rides.get(id)
		var origin := previous_mount.global_position if riding == 1 and is_instance_valid(previous_mount) else visitor.global_position
		var snap := playback.ride != riding or origin.distance_squared_to(point) > 81.
		if point != playback.target or snap:
			playback.target = point
			playback.travel_left = 0. if snap else TRAVEL_TIME
			playback.ride = riding
		var displayed := point if playback.travel_left <= delta else origin.lerp(point, delta / playback.travel_left)
		playback.travel_left = maxf(0., playback.travel_left - delta)
		if riding in [1, 2] and Estate.Geo.pedestrian_only(Vector2(displayed.x, displayed.z)):
			displayed = point
			snap = true
		visitor.global_position = displayed
		# Use the interpolated feet so the stroke begins when the visitor
		# reaches the water, without adding a second clock to presence packets.
		if riding==0:
			playback.swim.sample(displayed,displayed.y<Swimming.Caves.origin.y+25.,Profile.height_factor(visitor.settings))
		else: playback.swim.reset()
		if snap or (playback.swim.active and playback.action_left > 0.):
			visitor.clear_combat_pose()
			playback.action_left = 0.
			playback.turn_left = 0.
		if snap:
			visitor.rotation.y = state[Field.HEADING]
			visitor.motion.track_world_steps(true)
			visitor.reset_physics_interpolation()
		# Give a reliable action priority over older presence packets. Applying
		# clothes or reattaching gear can replace the rig and cancel the strike.
		playback.action_left = maxf(0., playback.action_left - delta)
		if playback.action_left <= 0.:
			if visitor.settings.wardrobe != room.avatars[id].wardrobe:
				visitor.build(room.avatars[id])
				visitor.motion.track_world_steps(true)
			visitor.rotation.y = lerp_angle(visitor.rotation.y, float(state[Field.HEADING]), weight)
			var gear := str(state[Field.GEAR]) if riding == 0 and not playback.swim.active and state.size() > Field.GEAR else ""
			var finish := str(state[Field.FINISH]) if state.size() > Field.FINISH else "original"
			_sync_visitor_gear(visitor, gear, state.size() > Field.STOWED and state[Field.STOWED], finish)
		else:
			playback.advance_turn(visitor, delta)
		visitor.motion.low_stance = riding == 0 and state.size() > Field.CROUCHED and state[Field.CROUCHED] == true
		var speed := 0. if snap or delta <= 0. else (displayed - origin).slide(Vector3.UP).length() / delta
		var hp := clampi(int(state[Field.HEALTH]), 0, 100) if state.size() > Field.HEALTH else -1
		# The previous displayed sample is consumed once, even if the same
		# presence packet spans several physics ticks. Never infer a hit on join.
		if hp >= 0 and hp < playback.plate.health and not snap and riding == 0 and not playback.swim.active:
			visitor.motion.play_hit_response(playback.plate.health - hp, visitor.has_node("StarWard"))
		if playback.swim.active:
			visitor.animate_swim(delta,speed,playback.swim.depth)
		else:
			visitor.animate(delta, minf(speed, 8.5) if riding == 0 else 0.)
		_sync_visitor_ride(id, visitor, ground, riding, state[Field.VEHICLE], delta, minf(speed, 10.))
		var mount := _rides.get(id) as Horse
		if mount: mount.set_tiger_cloth(state.size() > Field.TIGER_CLOTH and state[Field.TIGER_CLOTH])
		playback.plate.sync(visitor, room.members[id].name, hp, weight)
		playback.sync_pet(visitor, _pet_species(state), delta, speed, snap, activities._field_pack)


func _sync_visitor_gear(avatar: RiggedAvatar, id: String, stowed: bool, finish: String) -> void:
	var grip := avatar.skeleton.get_node_or_null("RoyalWeaponGrip") as BoneAttachment3D
	if grip:
		if id == grip.get_meta("item_id") and finish == grip.get_meta("finish") \
				and stowed == (grip.bone_name == "J_Bip_C_Chest"):
			return
		avatar.skeleton.remove_child(grip)
		grip.queue_free()
	# Rebind directly on finish changes to preserve the current hand pose.
	if Armory.slot_for(id) >= 0:
		_attach_gear.call(avatar, id, stowed, finish)
	elif grip:
		avatar.motion.set_right_weapon(null)


func _sync_visitor_ride(id: String, avatar: RiggedAvatar, ground: Vector3, riding: int, vehicle: String, delta: float, speed: float) -> void:
	var kind := "ferry" if riding==Harbor.FERRY_RIDE else ("" if riding==0 else ("horse" if riding==1 else vehicle))
	if riding==Gondola.RIDE: kind = "gondola"
	var ride: Node3D = _rides.get(id)
	if is_instance_valid(ride) and ride.get_meta("ride") != kind:
		ride.queue_free()
		_rides.erase(id)
		ride = null
	avatar.visible = kind != "touring"
	if kind.is_empty():
		return
	var spawned := not is_instance_valid(ride)
	if spawned:
		match riding:
			Harbor.FERRY_RIDE: ride = Ferry.Vessel.instantiate()
			Gondola.RIDE: ride = Gondola.Cabin.instantiate()
			1: ride = Horse.new()
			_: ride = activities.make_vehicle(kind)
		ride.set_meta("ride", kind)
		estate.outside.add_child(ride)
		_rides[id] = ride
	var point := avatar.global_position
	point.y = ground.y
	if riding==Harbor.FERRY_RIDE:
		ride.global_position = avatar.global_position-Vector3.UP*Harbor.PASSENGER_Y
		ride.rotation.y = avatar.rotation.y-PI
	elif riding==Gondola.RIDE:
		ride.global_position = avatar.global_position-Vector3.UP*.079
		ride.rotation.y = avatar.rotation.y-PI
	elif ride is Horse:
		ride.follow_rider(point,avatar.rotation.y,speed,delta)
		ride.seat_rider(avatar,smoothstep(3.5,10.0,speed))
	elif ride is Activities.Kart:
		# Presence carries the avatar's +Z heading. Kart forward is -Z.
		var heading := avatar.rotation.y - PI
		var at := avatar.global_position - Activities.Kart.DRIVER_ROOT
		var steer := 0.
		if not spawned and speed > .1 and delta > 0.:
			# Estimate steering from displayed motion. Reversing inverts the yaw response.
			var forward := Vector3.FORWARD.rotated(Vector3.UP, heading)
			speed *= signf((at - ride.global_position).dot(forward))
			var turn := angle_difference(ride.rotation.y, heading)
			steer = -turn * signf(speed) / (delta * clampf(absf(speed) * .48, .1, 2.75))
		ride.global_position = at
		ride.rotation.y = heading
		ride.step(delta, speed, steer, false, false)
		ride.place_driver(avatar)
	else:
		ride.global_position = point
		ride.rotation.y = avatar.rotation.y
