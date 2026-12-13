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

# Only the first four fields are required for older visitors.
enum Field { POSITION, HEADING, MOUNT, VEHICLE, CROUCHED, RANK, GEAR, STOWED, TIGER_CLOTH, FINISH }

var avatars: Dictionary[String, RiggedAvatar] = {}
var _rides: Dictionary[String, Node3D] = {}
var estate: Estate
var room: Room
var activities: Activities
var _spawn_avatar: Callable
var _attach_gear: Callable


func _init(world: Estate, session_room: Room, events: Activities, spawn: Callable, attach: Callable) -> void:
	estate = world
	room = session_room
	activities = events
	_spawn_avatar = spawn
	_attach_gear = attach


func prune() -> void:
	for id: String in avatars.keys():
		if room.avatars.has(id): continue
		avatars[id].queue_free()
		avatars.erase(id)
		if _rides.has(id):
			_rides[id].queue_free()
			_rides.erase(id)


func _spawn(id: String, point: Vector3) -> void:
	var avatar := _spawn_avatar.call(estate, room.avatars[id], 0.0) as RiggedAvatar
	avatar.global_position = point
	avatars[id] = avatar
	var label := Label3D.new()
	label.text = room.members[id].name
	label.position.y = 2.2
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("ffebbf")
	label.pixel_size = .004
	label.visibility_range_end = 36.0
	avatar.add_child(label)


func step(delta: float, local_id: String) -> void:
	var weight := 1.0 - exp(-16.0 * delta)
	for id: String in room.positions:
		if id == local_id or not room.avatars.has(id) or not room.members.has(id): continue
		var state: Array = room.positions[id]
		if state.size() <= Field.VEHICLE: continue
		var ground: Vector3 = state[Field.POSITION]
		var riding := int(state[Field.MOUNT])
		if riding in [1, 2] and Estate.Geo.pedestrian_only(Vector2(ground.x, ground.z)):
			riding = 0
		var point := ground + Activities.CAR_LIFT + Activities.Kart.DRIVER_ROOT if riding == 2 else ground
		if not avatars.has(id):
			_spawn(id, point)
			avatars[id].rotation.y = state[Field.HEADING]
		var visitor := avatars[id]
		if visitor.settings.wardrobe != room.avatars[id].wardrobe:
			visitor.build(room.avatars[id])
		var previous_mount: Node3D = _rides.get(id)
		var origin := previous_mount.global_position if riding == 1 and is_instance_valid(previous_mount) else visitor.global_position
		var gap := origin.distance_to(point)
		var displayed := point if gap > 9.0 else origin.lerp(point, weight)
		if riding in [1, 2] and Estate.Geo.pedestrian_only(Vector2(displayed.x, displayed.z)):
			displayed = point
		visitor.global_position = displayed
		visitor.rotation.y = lerp_angle(visitor.rotation.y, float(state[Field.HEADING]), weight)
		visitor.motion.low_stance = riding == 0 and state.size() > Field.CROUCHED and state[Field.CROUCHED] == true
		visitor.animate(delta, 0.0 if riding in [Harbor.FERRY_RIDE, Gondola.RIDE] else minf(gap * 8.0, 6.5))
		var gear := str(state[Field.GEAR]) if riding == 0 and state.size() > Field.GEAR else ""
		var finish := str(state[Field.FINISH]) if state.size() > Field.FINISH else "original"
		_sync_visitor_gear(visitor, gear, state.size() > Field.STOWED and state[Field.STOWED], gap > .72, finish)
		_sync_visitor_ride(id, visitor, ground, riding, state[Field.VEHICLE], delta, minf(gap * 8.0, 10.0))
		var mount := _rides.get(id) as Horse
		if mount: mount.set_tiger_cloth(state.size() > Field.TIGER_CLOTH and state[Field.TIGER_CLOTH])


func _sync_visitor_gear(avatar: RiggedAvatar,id: String,stowed: bool,sprint: bool,finish := "original") -> void:
	var grip:=avatar.skeleton.get_node_or_null("RoyalWeaponGrip") as BoneAttachment3D
	if grip and (id!=grip.get_meta("item_id") or finish!=grip.get_meta("finish") or stowed!=(grip.bone_name=="J_Bip_C_Chest")):
		avatar.motion.set_right_weapon(null)
		avatar.skeleton.remove_child(grip)
		grip.queue_free()
		grip=null
	if Armory.slot_for(id)<0: return
	if not grip: grip = _attach_gear.call(avatar, id, stowed, finish) as BoneAttachment3D
	if not stowed and id in Armory.FIELD_DAMAGE:
		avatar.motion.carry_firearm(grip.get_child(0),avatar.global_basis.z,sprint)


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
