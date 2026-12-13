extends CharacterBody3D

const Geo := preload("res://games/princess/estate_survey.gd")
const Crested := preload("res://games/cultivation/cultivation_station_beast_view.gd")
const CRESTED := {4:"stag", 5:"wolf", 8:"serpent", 9:"crane"}
const TIGER := 7
const VIPER := 8
const CRANE := 9
enum TigerMove { STALK, WARN, POUNCE, EXPOSED }
const Fauna := preload("res://games/princess/estate_fauna.gd")
const SPECIES := Fauna.SPECIES
var resident := false
var in_vault := false
var kind := 1
var level := 1
var tiger_move:=TigerMove.STALK
var tiger_time:=0.0
var tiger_dir:=Vector3.FORWARD
var tiger_speed:=0.0
var pounces:=0
var struck:=false
var tiger_legs: Array[Node3D]=[]
var tiger_rest: Array[Vector3]=[]
var tiger_head: Node3D
var tiger_tail: Node3D
var maximum := 55
var enraged := false
var participants := {}
var roles := {}
var reward_key := ""
var telegraph: MeshInstance3D
var attack_range := 1.7
var walk_speed := 3.1
const LAYER := 1 << 4
var home := Vector3.ZERO
var health := 55
var warmup := 0.0
var recovery := 0.0
var stand_off := 1.44
var visual: Node3D
const Rig := preload("res://games/princess/estate_fauna_rig.gd")
const SlimeRig := preload("res://games/princess/estate_slime_rig.gd")
const MovePattern := preload("res://games/princess/estate_fauna_move.gd")
var attack: MovePattern
var rig: Rig
var rest_height := 0.0
var head: Node3D
const WITHERS:=Vector3(0,.80,.24)
var head_origin:=Vector3.ZERO
var coat: MeshInstance3D
var drink_pose:=0.0
var serpent_neck: Node3D
var bask_pose:=0.0
var observation_clock:=0.0
var meeting: Vector3=Vector3.INF
var observation := ""
var habitat := ""
var partner: Vector3=Vector3.INF
var echo_position:=Vector3.INF
var echo_heading:=0.0
var echo_speed:=0.0
var phase := 0.0

func setup(point: Vector3, species := 1, beast_level := 1) -> void:
	kind = clampi(species,0,SPECIES.size()-1)
	level=clampi(beast_level,1,50)
	maximum=2*roundi(float(SPECIES[kind][2])*(1.0+.014*(level-1))*.5)
	health = maximum
	walk_speed = float(SPECIES[kind][4])
	attack_range = 4.5 if kind==6 else (2.7 if kind>=4 else 1.7)
	if kind==VIPER: attack_range=3.9
	if kind==CRANE: attack_range=3.1
	home = point
	position = point

func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 1
	floor_snap_length = .38
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	var size := float(SPECIES[kind][3])
	shape.radius = (.56 if kind==TIGER else .34) * size
	shape.height = (1.65 if kind==TIGER else 1.04) * size
	if kind>=Fauna.LEGACY_COUNT:
		# The body also keeps a flying actor grounded. Aim at the visible torso.
		shape.radius=(.47 if Fauna.tier(kind)==Fauna.Tier.BOSS else .33)*size
		if Fauna.is_slime(kind): shape.radius=.45*size
		shape.height=maxf(shape.radius*2.0,Fauna.aim_height(kind)+size*.31)
	col.shape = shape
	col.position.y = shape.height*.5
	add_child(col)
	visual = SPECIES[kind][1].instantiate()
	visual.scale = Vector3.ONE * float(SPECIES[kind][3])
	add_child(visual)
	if kind>=Fauna.LEGACY_COUNT:
		rig=SlimeRig.new(visual,kind) if Fauna.is_slime(kind) else Rig.new(visual,kind)
		attack=MovePattern.new()
		add_child(attack)
		attack.configure(kind)
		attack_range=attack.RANGE[attack.move]
		stand_off = minf(attack_range-.32,1.30+.53*size)
	elif kind>=4:
		stand_off = minf(attack_range-.32,1.25+.53*size)
	if kind in CRESTED:
		Crested.attach_crest(visual,CRESTED[kind])
		Rig.attach_mantle(visual,kind)
	# Both rock meshes have their origin at the core, not at ground level.
	if kind in [3,6]:
		rest_height = .65*visual.scale.y
		visual.position.y = rest_height
	if kind==0:
		head=visual.find_child("Head",true,false)
		coat=visual.find_child("Flanks",true,false) as MeshInstance3D
		if head: head_origin=head.position
		var paint:=ShaderMaterial.new()
		paint.shader=preload("res://games/cultivation/assets/beast_coat.gdshader")
		for part:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
			for i in part.mesh.get_surface_count():
				var mat:=part.get_active_material(i)
				if mat is StandardMaterial3D: mat.vertex_color_use_as_albedo=true
				if mat and mat.resource_name=="Coat": part.set_surface_override_material(i,paint)
	if kind==TIGER:
		for limb in ["ForeL","ForeR","HindL","HindR"]:
			var joint:=visual.find_child(limb,true,false) as Node3D
			tiger_legs.append(joint)
			tiger_rest.append(joint.position)
		tiger_head=visual.find_child("TigerHead",true,false)
		tiger_tail=visual.find_child("TigerTail",true,false)
		telegraph=MeshInstance3D.new()
		var strip:=ImmediateMesh.new()
		var paint:=StandardMaterial3D.new()
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.cull_mode=BaseMaterial3D.CULL_DISABLED
		paint.albedo_color=Color(1,.66,.24,.67)
		strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES,paint)
		for corner: Vector2 in [Vector2(-.13,0),Vector2(.13,0),Vector2(-.23,.78),Vector2(.13,0),Vector2(.23,.78),Vector2(-.23,.78),Vector2(-.68,.75),Vector2(.68,.75),Vector2(0,1)]:
			strip.surface_add_vertex(Vector3(corner.x,.11,corner.y))
		strip.surface_end()
		telegraph.mesh=strip
		add_child(telegraph)
		telegraph.hide()
	if kind==2: serpent_neck=visual.find_child("Neck",true,false)
	if kind in [6,VIPER,CRANE]:
		telegraph = MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = attack_range-.13
		ring.outer_radius = attack_range
		ring.rings = 40
		ring.ring_segments = 6
		telegraph.mesh = ring
		var paint := StandardMaterial3D.new()
		paint.albedo_color = {VIPER:Color("99e74c"),CRANE:Color("66e2ff")}.get(kind,Color("ff8b55"))
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		telegraph.material_override = paint
		telegraph.position.y = .12
		add_child(telegraph)
		telegraph.hide()

# Spread along the engagement ring. Only the host steers residents, so the
# rest of the party sees the same formation via the usual transform stream.
func _spacing(hero: Vector3, pack: Dictionary) -> Vector3:
	var outward := (position-hero).slide(Vector3.UP)
	var gap := outward.length()
	if gap > stand_off+2.0: return Vector3.ZERO
	outward = outward/gap if gap>.001 else -basis.z
	var tangent := Vector3.UP.cross(outward)
	var sideways := 0.0
	for id in pack:
		var other: CharacterBody3D = pack[id]
		if other == self or other.position.distance_squared_to(position)>3.24: continue
		var delta := position-other.position
		var overlap := 1.60-delta.length()
		if overlap<=0.: continue
		var side := signf(tangent.dot(delta))
		if side == 0.: side = -1. if get_instance_id()<other.get_instance_id() else 1.
		sideways += side*overlap
	return tangent*clampf(3.4*sideways,-2.7,2.7)+outward*clampf((stand_off-.08-gap)*5.,0.,3.4)

func step(delta: float, hero: Vector3, pack := {}) -> int:
	if kind==TIGER: return _step_tiger(delta,hero)
	recovery = maxf(0.0,recovery-delta)
	var offset := hero - position
	enraged = kind==6 and health*2<=maximum
	if telegraph: telegraph.visible = warmup>0
	var disturbed := in_vault or (absf(offset.y)<9 and offset.length_squared()<900 and hero.distance_squared_to(home)<1600 and Geo.hunt_contains(Vector2(hero.x,hero.z)))
	observation_clock+=delta
	var patrol:=home+Vector3(sin(phase*.08)*2,0,cos(phase*.06)*2)
	if resident:
		var trail_beat:=observation_clock*.12
		patrol=home+Vector3(5*sin(trail_beat)+1.5*sin(trail_beat*.5),0,4*cos(trail_beat*.78))
	var drinking := habitat=="drink" and health==maximum and offset.length()>4.5 and position.distance_to(home)<3.5 and fmod(observation_clock,8.5)<6.0
	var route := offset if disturbed else patrol-position
	if kind==0:
		route = Vector3.ZERO if drinking else (position-hero if disturbed and position.distance_to(home)<16 else home-position)
	observation="drink" if drinking and drink_pose>.85 else ""
	if kind==0 and not drinking and not disturbed: route=(patrol if resident else home)-position
	var quiet:=health==maximum and offset.length()>7.5
	if habitat=="bask" and quiet:
		disturbed=false
		route=home-position
		if route.length()<1.25:
			route=Vector3.ZERO
			observation="bask"
	if habitat=="greet" and partner.is_finite() and meeting.is_finite() and quiet:
		disturbed=false
		var gather:=fmod(observation_clock,17.0)<12.0
		var destination:=meeting+meeting.direction_to(home)*1.35 if gather else home
		route=destination-position
		if gather and route.length()<1.5 and position.distance_to(partner)<3.35:
			route=Vector3.ZERO
			observation="greet"
			rotation.y=lerp_angle(rotation.y,atan2(partner.x-position.x,partner.z-position.z),1.0-exp(-delta*4.0))
	if not observation.is_empty(): disturbed=false
	route.y = 0.0
	var hit := 0
	if attack:
		hit=attack.step(self,hero,disturbed,delta)
	elif warmup > 0.0:
		warmup = maxf(0.0,warmup-delta)
		if warmup == 0.0:
			recovery = .96 if enraged else 1.60
			if disturbed and offset.length() < attack_range+.35: hit = roundi((36 if enraged else (24 if kind>=4 else 10))*(1.0+.018*(level-1)))
	elif kind!=0 and disturbed and offset.length() < attack_range and recovery == 0.0:
		warmup = .85 if kind in [6,VIPER] else .47
	var running := route.length() > (stand_off if disturbed and kind!=0 else .30) and warmup == 0.0
	var direction := route.normalized()
	var desired := direction * (walk_speed*(1.35 if enraged else 1.0) if disturbed else 1.0) if running else Vector3.ZERO
	# Serpents recoil after striking. Cranes circle while recovering.
	if disturbed and recovery>.65 and not offset.is_zero_approx():
		if kind==VIPER: desired=-direction*2.7
		if kind==CRANE: desired=direction.rotated(Vector3.UP,1.9)*walk_speed
	if attack: desired=attack.motion(self,desired)
	if disturbed and kind!=0 and warmup<=0.0:
		desired += _spacing(hero,pack)
	velocity.x = desired.x
	velocity.z = desired.z
	velocity.y = maxf(-17,velocity.y-delta*25)
	if route.length_squared() > .08:
		rotation.y = lerp_angle(rotation.y,atan2(direction.x,direction.z),1.0-exp(-delta*9.0))
	if not in_vault and not Geo.hunt_contains(Vector2(position.x+velocity.x*delta,position.z+velocity.z*delta)):
		velocity.x=0
		velocity.z=0
	move_and_slide()
	phase += delta * 15.0 if running else delta * 3.0
	var bounce:=.045 if rig or (resident and kind==0) else .13
	if rig: rig.pose(phase,velocity.slide(Vector3.UP).length(),warmup>0)
	if kind in CRESTED: Crested.pose(visual,delta,velocity.slide(Vector3.UP).length())
	visual.position.y = rest_height + absf(sin(phase)) * (bounce if running else .012)
	if rig is SlimeRig:
		visual.position.y = rig.hop(phase,velocity.slide(Vector3.UP).length()) if warmup<=0. else 0.
	if attack: visual.position.y+=attack.lift(warmup)
	visual.rotation.x = -.11*warmup if attack else -.25*warmup/.47
	if serpent_neck: pose_basking(observation=="bask",delta)
	visual.rotation.z=.055*sin(phase*.48) if observation=="greet" else 0.0
	if head:
		var tilt:=.97+.025*sin(phase) if drinking else 0.0
		if resident and not disturbed: tilt=.26+.24*sin(observation_clock*.68)
		pose_stag(lerpf(drink_pose,tilt,1.0-exp(-delta*5)))
	if position.y < home.y-16:
		position = home
		velocity = Vector3.ZERO
	return hit

func follow_echo(delta: float) -> void:
	if not echo_position.is_finite(): return
	var weight:=1.0-exp(-19.0*delta)
	position=position.lerp(echo_position,weight)
	rotation.y=lerp_angle(rotation.y,echo_heading,weight)
	if kind!=TIGER:
		phase+=delta*(9.0 if echo_speed>1.5 else 3.0)
		if rig:
			warmup=maxf(warmup-delta,0)
			attack.visible=warmup>0
			rig.pose(phase,echo_speed,warmup>0)
		if kind in CRESTED: Crested.pose(visual,delta,echo_speed)
		visual.position.y=rest_height+absf(sin(phase))*(.095 if echo_speed>1.5 else .015)
		if rig is SlimeRig:
			visual.position.y = rig.hop(phase,echo_speed) if warmup<=0. else 0.
		if attack: visual.position.y+=attack.lift(warmup)
		if head: pose_stag(lerpf(drink_pose,bask_pose,1.0-exp(-delta*7.0)))
	else:
		tiger_time=maxf(0,tiger_time-delta)
		phase+=delta*(9 if echo_speed>2 else 2.5)
		pose_tiger(echo_speed)

func combat_hint() -> String:
	if attack and warmup>0: return " · "+str(attack.NAMES[attack.move])
	if kind==VIPER and warmup>0: return " · 蛇吻蓄势"
	if kind==CRANE and recovery>.65: return " · 盘旋"
	if kind!=TIGER: return ""
	match tiger_move:
		TigerMove.WARN: return " · 伏身蓄势"
		TigerMove.POUNCE: return " · 飞扑"
		TigerMove.EXPOSED: return " · 破绽"
	return ""

func _warn_tiger(hero: Vector3, seconds: float) -> void:
	tiger_move=TigerMove.WARN
	tiger_time=seconds
	tiger_dir=(hero-position).slide(Vector3.UP).normalized()
	if tiger_dir.is_zero_approx(): tiger_dir=global_basis.z
	tiger_speed=clampf(position.distance_to(hero)+2.6,5.1,14.0)/.46
	rotation.y=atan2(tiger_dir.x,tiger_dir.z)
	struck=false

func _step_tiger(delta: float, hero: Vector3) -> int:
	var to_hero:=(hero-position).slide(Vector3.UP)
	var near:=in_vault or (hero.distance_to(home)<48 and absf(hero.y-position.y)<8 and to_hero.length()<32)
	var direction:=Vector3.ZERO
	var speed:=0.0
	var hit:=0
	tiger_time=maxf(0.0,tiger_time-delta)
	match tiger_move:
		TigerMove.STALK:
			var destination:=hero if near else home+Vector3(3.4*sin(phase*.36),0,2.6*cos(phase*.24))
			var gap:=(destination-position).slide(Vector3.UP)
			if near and to_hero.length()<15.5 and tiger_time<=0:
				pounces=0
				_warn_tiger(hero,.86)
			elif gap.length()>.85:
				direction=gap.normalized()
				speed=walk_speed if near else 1.25
				rotation.y=lerp_angle(rotation.y,atan2(direction.x,direction.z),1.0-exp(-7*delta))
		TigerMove.WARN:
			if not near:
				tiger_move=TigerMove.STALK
			elif tiger_time<=0:
				tiger_move=TigerMove.POUNCE
				tiger_time=.46
				pounces+=1
		TigerMove.POUNCE:
			direction=tiger_dir
			speed=tiger_speed
			if not struck and near and to_hero.length()<2.1 and to_hero.dot(tiger_dir)>-.9:
				struck=true
				hit=23
			if tiger_time<=0:
				if pounces==1 and near: _warn_tiger(hero,.62)
				else:
					tiger_move=TigerMove.EXPOSED
					tiger_time=2.25
		TigerMove.EXPOSED:
			if tiger_time<=0:
				tiger_move=TigerMove.STALK
				tiger_time=1.15
	velocity.x=direction.x*speed
	velocity.z=direction.z*speed
	velocity.y=maxf(-18,velocity.y-25*delta)
	move_and_slide()
	if position.y<home.y-12: position=home
	phase+=delta*(9.0 if speed>2.0 else 2.5)
	pose_tiger(speed)
	return hit

func pose_tiger(speed: float) -> void:
	var leap:=sin(PI*clampf(1.0-tiger_time/.46,0,1)) if tiger_move==TigerMove.POUNCE else 0.0
	var crouch:=.22 if tiger_move==TigerMove.WARN else (.10 if tiger_move==TigerMove.EXPOSED else 0.0)
	visual.position.y=leap*.65-crouch+.012*sin(phase)
	visual.rotation.x=-.16*leap+.18*crouch
	tiger_head.rotation.x=.7*crouch-.12*leap
	tiger_tail.rotation.y=.24*sin(phase*.66)
	for i in tiger_legs.size():
		var walk:=sin(phase+(PI if i in [1,2] else 0.0))*.28*minf(1,speed*.5)
		var leg:=tiger_legs[i]
		leg.position=tiger_rest[i]
		leg.rotation.x=walk + leap*(-.71 if i<2 else .60)+crouch*(.68 if i<2 else -.49)
		if leap<=0 and speed<2:
			var sole:=leg.to_global(Vector3(0,-tiger_rest[i].y,.14))
			var floor_y:=position.y if in_vault else Geo.floor_at(Vector2(sole.x,sole.z))
			leg.position.y+=clampf((floor_y-sole.y)/visual.scale.y,-.15,.16)
	telegraph.visible=tiger_move==TigerMove.WARN
	telegraph.scale.z=maxf(1,tiger_speed*.46)

func pose_basking(resting: bool,delta: float) -> void:
	bask_pose=lerpf(bask_pose,1.0 if resting else 0.0,1.0-exp(-delta*5))
	serpent_neck.rotation.x=.88*bask_pose
	visual.position.y+=.25*bask_pose

func pose_stag(value: float) -> void:
	drink_pose=clampf(value,0,1)
	if not head or not coat: return
	var angle:=1.48*drink_pose
	head.position=WITHERS+(head_origin-WITHERS).rotated(Vector3.RIGHT,angle)
	head.rotation.x=angle
	coat.set_blend_shape_value(0,drink_pose)
