extends CharacterBody3D

const Landmark := preload("res://scripts/landmark.gd")
const District := preload("res://games/shooter/ruin_map.gd")
const Target := preload("res://games/shooter/shooter_target.gd")
const GOLEM := preload("res://games/cultivation/assets/models/golem.scn")
const TYPES := {
	"runner": {"model": preload("res://games/cultivation/assets/models/wolf.scn"), "health": 60, "speed": 3.88, "harm": 9, "eye": .92, "radius": .44, "reach": 1.50, "title": "疾奔裂兽"},
	"stone": {"model": GOLEM, "health": 142, "speed": 2.73, "harm": 15, "eye": 1.43, "radius": .56, "reach": 2.15, "title": "碎甲石卫"},
	"shaman": {"model": GOLEM, "health": 92, "speed": 2.30, "harm": 14, "eye": 1.25, "radius": .48, "reach": 12.0, "title": "裂岩术师"},
	"brute": {"model": GOLEM, "health": 265, "speed": 2.26, "harm": 23, "eye": 1.50, "radius": .70, "reach": 2.40, "title": "重甲裂兽"},
	"sentinel": {"model": GOLEM, "health": 580, "speed": 2.61, "harm": 23, "eye": 2.04, "radius": .71, "reach": 2.72, "title": "碎岩巨人"},
	"titan": {"model": GOLEM, "health": 1480, "speed": 2.17, "harm": 34, "eye": 2.68, "radius": .88, "reach": 3.25, "title": "破城巨人"},
}
const SENTINEL_COLOR := Color("d19aff")
const TITAN_COLOR := Color("ff6e37")
const RAGE_RADIUS := 5.1
const SHAMAN_COLOR := Color("c899ff")
var kind := "runner"
var health := 0
var maximum := 0
var speed := 0.0
var harm := 0
var reach := 1.65
var eye := .86
var title := ""
var stage := 0.0
var cooldown := 0.0
var windup := 0.0
var strike_radius := 0.0
var entry_gate := -1
var visual: Node3D
var token: MeshInstance3D
var token_paint: StandardMaterial3D
var _path := PackedVector3Array()
var _index := 0
var _path_left := 0.0
static var _model_bounds := {}

func setup(enemy_kind: String, wave: int) -> void:
	kind=enemy_kind
	var traits: Dictionary = TYPES[kind]
	var rank := wave - 1
	maximum = int(traits.health) + (0 if is_boss() else rank * (3 if kind == "runner" else 4))
	health = maximum
	speed = float(traits.speed) + (0.0 if is_boss() else minf(.64, rank * .042))
	harm = int(traits.harm) + (0 if is_boss() else floori(rank * .30))
	title = traits.title
	eye = traits.eye
	reach = traits.reach
	strike_radius = .72 if kind == "shaman" else reach
	collision_layer = Target.COLLISION_LAYER
	collision_mask = 1 | District.Structure.RAIL_LAYER
	floor_snap_length = .30
	var shape := CapsuleShape3D.new()
	shape.radius = traits.radius
	shape.height = eye * (1.69 if is_boss() else 1.50)
	var collider := CollisionShape3D.new()
	collider.shape=shape
	collider.position.y=shape.height*.5
	add_child(collider)
	var model := Landmark.place(self, traits.model, Vector3.ZERO)
	if is_boss(): _tint_boss(model, TITAN_COLOR if kind == "titan" else SENTINEL_COLOR)
	if not _model_bounds.has(kind):
		var parts: Array[AABB]=[]
		_collect_bounds(model,Transform3D.IDENTITY,parts)
		var extent:=parts[0]
		for part in parts: extent=extent.merge(part)
		_model_bounds[kind]=extent
	var box: AABB=_model_bounds[kind]
	var scale_to_fit:=shape.height/maxf(.01,box.size.y)
	visual=Node3D.new()
	add_child(visual)
	model.reparent(visual,false)
	model.scale*=scale_to_fit
	model.position-=Vector3(box.get_center().x,box.position.y,box.get_center().z)*scale_to_fit
	var ring:=TorusMesh.new()
	ring.outer_radius=1.0
	ring.inner_radius=.957
	ring.rings=28
	ring.ring_segments=6
	token=MeshInstance3D.new()
	token.mesh=ring
	token.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	token.position=Vector3.UP*.09
	token_paint=StandardMaterial3D.new()
	token_paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	token.material_override=token_paint
	if kind == "shaman": token_paint.albedo_color = SHAMAN_COLOR
	add_child(token)
	token.hide()

func is_boss() -> bool:
	return kind in ["sentinel", "titan"]

func assign_entry_gate(index: int) -> void:
	entry_gate = index

func _tint_boss(model: Node3D, tint: Color) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var paint := part.get_active_material(surface) as StandardMaterial3D
			if paint == null or not paint.emission_enabled: continue
			var shifted := paint.duplicate() as StandardMaterial3D
			shifted.albedo_color = shifted.albedo_color.lerp(tint, .65)
			shifted.emission = tint
			shifted.emission_energy_multiplier = .72
			part.set_surface_override_material(surface, shifted)

static func _collect_bounds(node: Node3D, local: Transform3D, parts: Array[AABB]) -> void:
	var frame:=local*node.transform
	if node is MeshInstance3D and node.mesh:
		parts.append(frame*node.get_aabb())
	for child in node.get_children():
		if child is Node3D: _collect_bounds(child,frame,parts)

func step(delta: float, target: CharacterBody3D, map: District) -> int:
	cooldown=maxf(0.0,cooldown-delta)
	_path_left-=delta
	velocity.y=maxf(-20,velocity.y-23.0*delta)
	if entry_gate >= 0 and entry_gate < map.gate_points.size() and not map.entry_gate_blocked(entry_gate) \
			and position.distance_to(map.gate_points[entry_gate]) > 2.6:
		entry_gate = -1
	var attacking_gate := entry_gate >= 0 and map.entry_gate_blocked(entry_gate)
	var attack_point := map.entry_gate_attack_position(entry_gate) if attacking_gate else target.position
	var to_target:=attack_point-position
	var target_rid:=target.get_rid()
	var enraged := kind == "titan" and health <= maximum * .5
	var radius := strike_radius if windup > 0.0 and kind != "shaman" else (RAGE_RADIUS if enraged else reach)
	var attack_reach := .88 if attacking_gate else radius
	var in_reach := absf(to_target.y) < minf(eye * .72, 1.3) and Vector2(to_target.x,to_target.z).length() <= attack_reach
	var damage:=0
	var direction:=Vector3.ZERO
	if windup>0.0:
		windup=maxf(0,windup-delta)
		if windup==0:
			if in_reach and (attacking_gate or not _blocked(target.position+Vector3.UP,eye,target_rid)):
				if attacking_gate:
					map.damage_entry_gate(entry_gate, 2 if kind == "brute" or is_boss() else 1)
				else:
					damage=harm
					if kind == "shaman": _spawn_energy_bolt(target.position + Vector3.UP * 1.0)
			cooldown = 2.5 if kind == "shaman" else 2.05 if kind == "titan" else 1.4 if is_boss() else 1.2
	elif in_reach and (attacking_gate or not _blocked(target.position+Vector3.UP,eye,target_rid)):
		if cooldown==0:
			strike_radius = .72 if kind == "shaman" else attack_reach
			windup = .72 if kind == "shaman" else 1.05 if kind == "titan" else .74 if is_boss() else .39
	else:
		direction=_chase(attack_point,map,target_rid)
	velocity.x=direction.x*speed
	velocity.z=direction.z*speed
	var facing:=to_target if windup>0 or in_reach else direction
	if Vector2(facing.x,facing.z).length_squared()>.0004:
		rotation.y=lerp_angle(rotation.y,atan2(facing.x,facing.z),1.0-exp(-delta*11.0))
	move_and_slide()
	stage+=delta*8.0
	visual.position.y=absf(sin(stage))*(.095 if kind=="runner" else .052) if not direction.is_zero_approx() else 0.0
	visual.rotation.x=sin(stage*.37)*.055 if not direction.is_zero_approx() else -windup*.22
	token.visible=windup>0.0
	token.scale = Vector3(strike_radius, 1.0, strike_radius)
	var warning := SHAMAN_COLOR if kind == "shaman" else TITAN_COLOR if kind == "titan" else SENTINEL_COLOR if kind == "sentinel" else Color("ffa964")
	token_paint.albedo_color = warning.lerp(Color("fff0c6"), 1.0 - clampf(windup * 2.35, 0, 1))
	return damage

func pause_for_summon(delta: float) -> void:
	windup = 0.0
	strike_radius = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = maxf(-20.0, velocity.y - 23.0 * delta)
	move_and_slide()
	stage += delta * 8.0
	visual.position.y = 0.0
	visual.rotation.x = 0.0
	token.hide()

func _spawn_energy_bolt(target_point: Vector3) -> void:
	var start := global_position + Vector3.UP * eye * .76
	var direction := target_point - start
	if direction.length_squared() < .1:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var bolt := MeshInstance3D.new()
	bolt.name = "ShamanBoltTrace"
	var streak := BoxMesh.new()
	streak.size = Vector3(.09, .09, direction.length())
	bolt.mesh = streak
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = SHAMAN_COLOR
	glow.emission_enabled = true
	glow.emission = SHAMAN_COLOR
	glow.emission_energy_multiplier = 2.2
	bolt.material_override = glow
	scene.add_child(bolt)
	bolt.global_transform = Transform3D(Basis.looking_at(direction.normalized(), Vector3.UP), (start + target_point) * .5)
	var fade := bolt.create_tween().set_parallel()
	fade.tween_property(glow, "albedo_color:a", 0.0, .18)
	fade.tween_property(glow, "emission_energy_multiplier", 0.0, .18)
	fade.chain().tween_callback(bolt.queue_free)

func _blocked(goal: Vector3, from_height: float, target_rid: RID) -> bool:
	var query:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*from_height,goal,1 | District.Structure.RAIL_LAYER)
	query.exclude=[target_rid]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _chase(goal: Vector3, map: District, target_rid: RID) -> Vector3:
	if absf(goal.y-position.y)<.32 and position.distance_to(goal)<6.0 and not _blocked(goal+Vector3.UP*.6,.6,target_rid):
		return Vector3(goal.x-position.x,0,goal.z-position.z).normalized()
	if _path_left<=0.0:
		_path_left=.48+(get_instance_id()%9)*.021
		_path=map.route(position,goal)
		_index=0
	while _index<_path.size():
		var offset:=_path[_index]-position
		offset.y=0
		if offset.length_squared()>.38: return offset.normalized()
		_index+=1
	return Vector3.ZERO
