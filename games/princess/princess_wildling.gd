extends CharacterBody3D

const Geo := preload("res://games/princess/estate_survey.gd")
const Timber := preload("res://games/princess/estate_timber.gd")
const Crested := preload("res://games/cultivation/cultivation_station_beast_view.gd")
const CRESTED := {4:"stag", 5:"wolf", 8:"serpent"}
const MELEE_RING := preload("res://games/princess/assets/estate_danger.gdshader")
const REACH_MARGIN:=.35
const WOLF_BITE_GAP:=.29
const FIELD_STRIKE_GAP:=.42
const MAX_FIELD_WARNINGS:=2
const CROWD_RADIUS:=1.34
const PouncePreview := preload("res://games/princess/estate_pounce_preview.gd")
const FIRST_WARN := .86
const SECOND_WARN := .62
const POUNCE_SECONDS:=.46
const POUNCE_RADIUS:=2.1
const POUNCE_REAR:=.9
const EXPOSED_SECONDS:=2.25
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
var _pounce_end:=Vector3.ZERO
var pounces:=0
var struck:=false
var tiger_legs: Array[Node3D]=[]
var tiger_rest: Array[Vector3]=[]
var tiger_head: Node3D
var tiger_tail: Node3D
const Fire := preload("res://games/princess/estate_spell_fire.gd")
var burn_left := 0.0
var _burn_damage := 0
var _embers: Fire
var maximum := 55
var enraged := false
var participants := {}
var prey := ""
var roles := {}
var reward_key := ""
var telegraph: MeshInstance3D
var attack_range := 1.7
var walk_speed := 3.1
const LAYER := 1 << 4
var home := Vector3.ZERO
var health := 55
signal bite_warning(source:Node3D)
signal ground_strike(source:Node3D)
var _warning_lock:=0
var warmup := 0.0
var recovery := 0.0
var stand_off := 1.44
var _make_room := 0.
var _last_prey := Vector3.INF
var _timber: Timber
var _player: CharacterBody3D
var _body_radius:=.34
var visual: Node3D
const Rig := preload("res://games/princess/estate_fauna_rig.gd")
var _wolf_pose:Rig.WolfPose
var _stag_pose:Rig.StagPose
const CranePose:=preload("res://games/princess/estate_crane_pose.gd")
const FrostGust:=preload("res://games/princess/estate_frost_gust.gd")
var _crane_pose:CranePose
const GolemPose:=preload("res://games/princess/estate_golem_pose.gd")
const Quake:=preload("res://games/princess/estate_quake.gd")
var _golem_pose:GolemPose
var shielded:=false
var stagger_left:=0.
var _plant_left:=0.
var slams:=0
const VaultPose:=preload("res://games/princess/estate_vault_pose.gd")
var _vault_pose:VaultPose
const Reaction := preload("res://games/princess/estate_fauna_reaction.gd")
var _reaction:Reaction
const SlimeRig := preload("res://games/princess/estate_slime_rig.gd")
const MovePattern := preload("res://games/princess/estate_fauna_move.gd")
const OwlDive:=preload("res://games/princess/estate_owl_dive.gd")
const ChargeCast:=preload("res://games/princess/estate_charge_cast.gd")
const FoxRush:=preload("res://games/princess/estate_fox_rush.gd")
const AnimatedCast:=preload("res://games/princess/estate_animated_cast.gd")
const MothCast:=preload("res://games/princess/estate_moth_cast.gd")
const ParasolCast:=preload("res://games/princess/estate_parasol_cast.gd")
const TurtleCast:=preload("res://games/princess/estate_pond_turtle_cast.gd")
var animated_cast:AnimatedCast
var dive:OwlDive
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
var echo_drink:=0.
var _echo_age:=0.
var _echo_left:=-1.
var _echo_normal:=Vector3.UP
# Beyond the 161 m resident retention radius, another player's territory
# can still be visible across the island. Only space out its quiet poses.
const DISTANT_ECHO:=192.
const DISTANT_STEP:=.16
var _echo_period:=0.
var _echo_elapsed:=0.
var _echo_floor_due:=false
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
	set_process(false)
	if get_parent().has_meta(Timber.Field.TIMBER):
		_timber=get_parent().get_meta(Timber.Field.TIMBER)
	collision_layer = LAYER
	collision_mask = 1
	floor_snap_length = .38
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	var size := float(SPECIES[kind][3])
	shape.radius = (.56 if kind==TIGER else .34) * size
	shape.height = (1.65 if kind==TIGER else 1.04) * size
	if kind==CRANE:
		shape.radius=.30*size
		shape.height=1.57*size
	if kind>=Fauna.LEGACY_COUNT:
		# The body also keeps a flying actor grounded. Aim at the visible torso.
		shape.radius=(.47 if Fauna.tier(kind)==Fauna.Tier.BOSS else .33)*size
		if Fauna.is_slime(kind): shape.radius=.45*size
		shape.height=maxf(shape.radius*2.0,Fauna.aim_height(kind)+size*.31)
	_body_radius=shape.radius
	col.shape = shape
	col.position.y = shape.height*.5
	add_child(col)
	visual = SPECIES[kind][1].instantiate()
	visual.scale = Vector3.ONE * float(SPECIES[kind][3])
	add_child(visual)
	if kind>=Fauna.LEGACY_COUNT:
		rig=SlimeRig.new(visual,kind) if Fauna.is_slime(kind) else Rig.new(visual,kind)
		if in_vault and kind in [Fauna.ELDER,Fauna.NINE_TAILS,Fauna.WYRM]:
			_vault_pose=VaultPose.new(visual,rig,kind)
		if kind==Fauna.MOON_OWL:
			dive=OwlDive.new(visual)
			animated_cast=dive
		elif kind==Fauna.AMBER_FOX:
			animated_cast=FoxRush.new(visual)
		elif kind==Fauna.STAR_MOTH:
			animated_cast=MothCast.new(visual)
		elif kind==Fauna.PARASOL:
			animated_cast=ParasolCast.new(visual)
		elif kind==Fauna.POND_TURTLE:
			animated_cast=TurtleCast.new(visual)
		attack=animated_cast if animated_cast else MovePattern.new()
		add_child(attack)
		attack.configure(kind)
		attack_range=attack.RANGE[attack.move]
		stand_off = minf(attack_range-.32,1.30+.53*size)
		if animated_cast is FoxRush: animated_cast.brake=stand_off
	elif kind>=4:
		stand_off = minf(attack_range-.32,1.25+.53*size)
		if kind==5: stand_off=2.16 # Leave space for the muzzle to move forward on impact.
	if kind in CRESTED:
		Crested.attach_crest(visual,CRESTED[kind])
		Rig.attach_mantle(visual,kind)
	if kind==1: _wolf_pose=Rig.WolfPose.new(visual)
	if kind==4: _stag_pose=Rig.StagPose.new(visual,int(get_meta("space_wolf",0)))
	if kind==5: _wolf_pose=visual.get_meta("wolf_pose")
	if kind==CRANE:
		for part:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
			Rig._paint(part,Rig.Finish.PLUMAGE)
		_crane_pose=CranePose.new(visual)
	# Both rock meshes have their origin at the core, not at ground level.
	if kind in [3,6]:
		rest_height = .65*visual.scale.y
		visual.position.y = rest_height
		for part:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
			Rig._paint(part)
		_golem_pose=GolemPose.new(visual,kind)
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
		telegraph=PouncePreview.new()
		add_child(telegraph)
	if kind==2: serpent_neck=visual.find_child("Neck",true,false)

func impact_center() -> Vector3:
	if animated_cast and is_instance_valid(visual) and visual.is_inside_tree(): return animated_cast.pose.center()
	return global_position+Vector3.UP*Fauna.aim_height(kind)

func react_to_hit(direction:Vector3,strength:float) -> void:
	if health<=0 or is_queued_for_deletion() or not is_inside_tree(): return
	if not is_instance_valid(visual) or visual.get_parent()!=self: return
	if not direction.is_finite() or not is_finite(strength): return
	# Allow steep descending impacts to compress the pose. Ordinary shots
	# still recoil horizontally despite differences in muzzle/aim height.
	var falling:=smoothstep(.74,.98,-direction.normalized().y)
	direction=direction.slide(Vector3.UP).normalized()
	if direction.is_zero_approx(): direction=-global_basis.z.normalized()
	direction=direction.lerp(Vector3.DOWN,falling)
	if not _reaction:
		var feet:RefCounted=animated_cast.pose if animated_cast is TurtleCast or animated_cast is ParasolCast or animated_cast is FoxRush else _crane_pose
		_reaction=Reaction.new(visual,kind,int(get_meta("space_wolf",0)),feet)
	_reaction.strike(direction,strength)
	if _golem_pose: _golem_pose.flinch(direction,strength)
	if _crane_pose: _crane_pose.flinch(direction,strength)
	set_process(true)
	_process(0.)

# Apply after the current movement/echo pose. A remote hunt may only
# receive intermittent snapshots, so let the recoil settle independently.
func _process(delta:float) -> void:
	if _reaction and is_instance_valid(visual) and visual.get_parent()==self:
		var weight:=.65 if Fauna.tier(kind)==Fauna.Tier.BOSS else 1.
		if kind==TIGER:
			match tiger_move:
				TigerMove.WARN: weight=.37
				TigerMove.POUNCE: weight=.23
				TigerMove.EXPOSED: weight=1.08
		elif _vault_pose: weight*=_vault_pose.recoil_weight()
		elif _golem_pose: weight*=_golem_pose.recoil_weight()
		elif _crane_pose: weight*=_crane_pose.recoil_weight()
		elif animated_cast: weight*=animated_cast.pose.recoil_weight()
		elif warmup>0.: weight*=.52
		var facing:=global_basis
		if _vault_pose: facing=facing*Basis(Vector3.UP,visual.rotation.y)
		if _reaction.sample(delta,facing.inverse(),weight):
			if _vault_pose: _vault_pose.ground_recoil()
			return
	_reaction=null
	set_process(false)

func windup_duration() -> float:
	return .85 if kind in [6,VIPER] else .47

# Older species share a radial strike. The tiger and the newer move rigs
# already have distinct attack geometry.
const StrikeRadius:=preload("res://games/princess/estate_strike_radius.gd")

func show_windup() -> void:
	if attack or kind in [0,TIGER]: return
	if warmup<=0:
		if telegraph: telegraph.hide()
		return
	# The same warning may reappear when a late replication packet arrives.
	if kind==5 and (not telegraph or not telegraph.visible) and health>0 and Engine.get_physics_frames()>=_warning_lock:
		_warning_lock=Engine.get_physics_frames()+ceili(.65*Engine.physics_ticks_per_second)
		bite_warning.emit(self)
	if echo_position.is_finite():
		# The host locks the circle while a visitor finishes interpolating
		# the last stride. The warning must not slide with the model.
		_mark_echo(echo_position,echo_heading,_echo_normal)
	else:
		_mark_ground(global_position,global_rotation.y,get_floor_normal() if is_on_floor() else Vector3.UP)

func _mark_echo(at:Vector3,yaw:float,normal:Vector3) -> void:
	var field:=get_parent_node_3d()
	_mark_ground(field.to_global(at) if field else at,yaw+(field.global_rotation.y if field else 0.),normal)

func _mark_ground(center:Vector3,facing:float,normal:Vector3) -> void:
	if not telegraph:
		telegraph=StrikeRadius.new(MELEE_RING)
		var paint:=telegraph.material_override as ShaderMaterial
		if kind==VIPER: paint.set_shader_parameter("edge",Color("b0d443"))
		if kind==CRANE: paint.set_shader_parameter("edge",Color("38c8f9"))
		add_child(telegraph)
	(telegraph as StrikeRadius).warn(center,facing,attack_range+REACH_MARGIN,normal,in_vault,1.-warmup/windup_duration())

# Steer on the host before neighbours converge. Compare their projected
# positions at melee range rather than waiting for their bodies to touch.
func _spacing(hero: Vector3, pack: Dictionary, approach:=Vector3.ZERO) -> Vector3:
	var outward := (position-hero).slide(Vector3.UP)
	var gap := outward.length()
	if gap > stand_off+12.: return Vector3.ZERO
	outward = outward/gap if gap>.001 else -basis.z
	var tangent := Vector3.UP.cross(outward)
	var sideways := 0.0
	var contact:=Vector3.ZERO
	var closing:=approach.dot(outward)
	if closing>1. and gap<stand_off:
		# Step off a direct charge rather than running backwards along it.
		var across:=approach.dot(tangent)
		var escape:=-1. if across>0. else 1.
		sideways+=escape*smoothstep(1.,4.,closing)*(1.-smoothstep(.6,stand_off,gap))
	for id in pack:
		var other: CharacterBody3D = pack[id]
		if other==self: continue
		var span:=position-other.position
		if absf(span.y)>1.45 or span.length_squared()>25.: continue
		span.y=0.
		var distance:=span.length()
		# When a bank blocks a sidestep, let the front row pass first.
		if distance<CROWD_RADIUS and distance>.001:
			contact+=span*((CROWD_RADIUS-distance)/distance)
		var away:=(other.position-hero).slide(Vector3.UP).normalized()
		var width:=clampf(.81*(visual.scale.x+other.visual.scale.x),1.45,2.3)
		var projected:float=(outward*stand_off-away*other.stand_off).length()
		var pressure:=(width-projected)*(1.-smoothstep(2.,5.,distance))
		var overlap:=maxf(width-distance,pressure)+.65*maxf(0.,width-distance)
		if overlap<=0.: continue
		var offset:=tangent.dot(span)
		var side:=signf(offset)
		if absf(offset)<.001: side=-1. if get_instance_id()<other.get_instance_id() else 1.
		sideways+=side*overlap
	var spread:=clampf(3.6*sideways,-3.,3.)*(1.-smoothstep(stand_off+7.,stand_off+12.,gap))
	if absf(spread)<.035: spread=0.
	return tangent*spread+outward*clampf((stand_off-.04-gap)*6.,0.,3.8)+contact*14.

# Coordinate the start of overlapping outdoor attacks. Only gate a new
# cast, never delay a warning that's already visible or extend a dodge.
func _field_cast_open(hero:Vector3,pack:Dictionary) -> bool:
	if in_vault or attack.tier==Fauna.Tier.BOSS or pack.size()<2: return true
	var winding:=0
	for id in pack:
		var other:CharacterBody3D=pack[id]
		if other==self or other.warmup<=0. or other.in_vault or not other.attack: continue
		if other.prey!=prey or other.health<=0 or other.is_queued_for_deletion(): continue
		# Independently authored groups may share a dictionary without a
		# player ID. A warning across the island cannot reserve this space.
		if other.attack.target.distance_squared_to(hero)>14.*14.: continue
		winding+=1
		if winding>=MAX_FIELD_WARNINGS or absf(attack.windup-other.warmup)<FIELD_STRIKE_GAP: return false
	return true

# Stagger nearby bites before committing to a warning. An individual
# wolf keeps the same windup, damage, recovery and planted feet.
func _strike_gap_open(hero:Vector3,pack:Dictionary) -> bool:
	if kind!=5 or pack.size()<2: return true
	for id in pack:
		var other:CharacterBody3D=pack[id]
		if other==self or other.kind!=5 or other.warmup<=0.: continue
		if other.position.distance_squared_to(hero)>16.: continue
		if windup_duration()-other.warmup<WOLF_BITE_GAP: return false
	return true

# A pack spawned at the same point needs a short step apart before it
# commits to a stationary telegraph. Never displace an active warning.
func _crowded(hero:Vector3,pack:Dictionary) -> bool:
	if pack.size()<2: return false
	if position.distance_squared_to(hero)<.81: return true
	for id in pack:
		var other:CharacterBody3D=pack[id]
		if other!=self and other.position.distance_squared_to(position)<.75: return true
	return false

# Adjacent trunks can hide each other's tangents. Merge their blocked
# angles around the requested heading, then take the nearer clear edge.
func _round_trees(desired:Vector3, gap:float) -> Vector3:
	var speed:=desired.length()
	if not _timber or speed<.01: return desired
	var heading:=desired/speed
	var blocked:Array[Vector2]=[]
	for tree in _timber.trunks_near(position,clampf(speed*.72,1.65,3.4)):
		var delta:=(tree.base-position).slide(Vector3.UP)
		var distance:=delta.length()
		if distance<.001: continue
		var angle:=heading.signed_angle_to(delta,Vector3.UP)
		var span:=asin(minf(1.,(tree.radius()+.66*visual.scale.x)/distance))
		blocked.append(Vector2(angle-span,angle+span))
	var arc:=Vector2.ZERO
	for i in blocked.size():
		var before:=arc
		for sector in blocked:
			if sector.x>=arc.y or sector.y<=arc.x: continue
			arc.x=minf(arc.x,sector.x)
			arc.y=maxf(arc.y,sector.y)
		if arc==before: break
	if arc==Vector2.ZERO: return desired
	var prior:=clampf(heading.signed_angle_to(velocity.slide(Vector3.UP),Vector3.UP),-.45,.45)
	var bend:=arc.x if prior<(arc.x+arc.y)*.5 else arc.y
	# A blocked side step should settle against the tree, not reverse.
	var stride:=lerpf(maxf(0.,cos(bend)),1.,smoothstep(stand_off,stand_off+.55,gap))
	return desired.rotated(Vector3.UP,bend)*stride

# Only the authority adjusts a field spawn. Use the same ground sampling
# as the original home and keep the first clear point near its habitat.
func place_in_field(id:int, player:CharacterBody3D) -> void:
	_player=player
	if not _timber or in_vault: return
	var trunks:=_timber.trunks_near(home,9.)
	var width:=maxf(_body_radius,.66*visual.scale.x)
	var point:=Vector2(home.x,home.z)
	for i in 49:
		var candidate:=home
		if i>0:
			var angle:=float(posmod(id,32))*.19+float(i)*2.399963
			var xy:=point+Vector2.from_angle(angle)*(.94*sqrt(float(i)+1.))
			if not Geo.hunt_contains(xy) or Geo.river_surface_contains(xy,1.): continue
			if not Geo.playable(xy) or Geo.floor_normal(xy).y<.78: continue
			candidate=Vector3(xy.x,home.y+Geo.floor_at(xy)-Geo.floor_at(point),xy.y)
		var blocked:=false
		for tree in trunks:
			if (tree.base-candidate).slide(Vector3.UP).length()<tree.radius()+width:
				blocked=true
				break
		if blocked: continue
		var probe:=global_transform
		probe.origin=candidate+Vector3.UP*.24
		if test_move(probe,Vector3.ZERO,null,.001,true): continue
		position=candidate
		home=candidate
		return

func _line_clear(hero:Vector3) -> bool:
	if in_vault: return true
	var offset:=(hero-position).slide(Vector3.UP)
	var reach:=offset.length()
	if reach<.001: return true
	if _timber and _timber.clear_distance(position,offset/reach,reach)<reach: return false
	var eye:=Vector3.UP*.85
	var ray:=PhysicsRayQueryParameters3D.create(position+eye,hero+eye,collision_mask)
	if is_instance_valid(_player): ray.exclude=[_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

# Stop a committed straight-line move at the first trunk, field edge or
# solid wall. Probe above the feet to ignore small ground undulations.
func _charge_limit(heading:Vector3, reach:float) -> float:
	if in_vault or reach<=.001: return reach
	if _timber: reach=_timber.clear_distance(position,heading,reach,_body_radius+.05)
	var steps:=ceili(reach/.35)
	for i in steps:
		var at:=position+heading*(reach*(i+1)/steps)
		if not Geo.hunt_contains(Vector2(at.x,at.z)):
			reach=reach*i/steps
			break
	if reach<=.001: return reach
	var probe:=PhysicsTestMotionParameters3D.new()
	probe.from=global_transform.translated(Vector3.UP*.24)
	probe.motion=heading*reach
	if is_instance_valid(_player): probe.exclude_bodies=[_player.get_rid()]
	var result:=PhysicsTestMotionResult3D.new()
	if PhysicsServer3D.body_test_motion(get_rid(),probe,result) and result.get_collision_normal().y<cos(floor_max_angle):
		return maxf(0.,reach*result.get_collision_safe_fraction()-.02)
	return reach

func _can_charge(hero:Vector3,stop:float) -> bool:
	if in_vault: return true
	var gap:=(hero-position).slide(Vector3.UP)
	var reach:=maxf(0.,gap.length()-stop)
	return _line_clear(hero) and _charge_limit(gap.normalized(),reach)>=reach-.001

# The local character shares layer 1 with static scenery. Walking through a
# warning must not push its origin or deflect the locked attack.
func _move_field(delta:float,locked:bool) -> void:
	if not in_vault:
		var here:=Vector2(position.x,position.z)
		var next:=here+Vector2(velocity.x,velocity.z)*delta
		if not Geo.hunt_contains(next):
			if not locked and Geo.hunt_contains(Vector2(next.x,here.y)): velocity.z=0.
			elif not locked and Geo.hunt_contains(Vector2(here.x,next.y)): velocity.x=0.
			else:
				velocity.x=0.
				velocity.z=0.
	var ignore:=locked and is_instance_valid(_player)
	if ignore: add_collision_exception_with(_player)
	move_and_slide()
	if ignore: remove_collision_exception_with(_player)

func set_ward(active:bool,broken:=false) -> void:
	shielded=active
	stagger_left=GolemPose.BREAK_SECONDS if broken else 0.
	warmup=0.
	_plant_left=0.
	recovery=0.
	velocity=Vector3.ZERO
	if telegraph: telegraph.hide()

func _release_strike() -> void:
	slams+=1
	if telegraph and telegraph.mesh:
		if _crane_pose: FrostGust.strike(telegraph,global_rotation.y,attack_range+REACH_MARGIN)
		elif _golem_pose: Quake.strike(telegraph,_golem_pose.contacts(),attack_range+REACH_MARGIN,enraged)
		ground_strike.emit(self)

func step(delta: float, hero: Vector3, pack := {}) -> int:
	if _reaction: _reaction.restore()
	if kind==TIGER: return _step_tiger(delta,hero)
	recovery = maxf(0.0,recovery-delta)
	var offset := hero - position
	enraged = kind==6 and health*2<=maximum
	if _golem_pose or _crane_pose:
		_plant_left=maxf(0.,_plant_left-delta)
		if shielded or stagger_left>0.:
			stagger_left=maxf(0.,stagger_left-delta)
			phase+=delta*3.
			_pose_body(delta,0.,false)
			return 0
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
	var approach:=Vector3.ZERO
	if disturbed and delta>0. and hero.distance_squared_to(_last_prey)<144.*delta*delta:
		approach=(hero-_last_prey)/delta
	_last_prey=hero if disturbed else Vector3.INF
	var hit := 0
	var ready:=disturbed and kind!=0 and warmup<=0. and recovery<=0. and offset.length()<attack_range
	var yielding:=ready and route.length()<stand_off+1. and _make_room<.24 and _crowded(hero,pack)
	_make_room=_make_room+delta if yielding else 0.
	var charge:=attack!=null and attack.move<=Fauna.Move.DIVE and not in_vault
	var rush:=animated_cast as ChargeCast
	var flank:=charge and ready and not yielding and not _can_charge(hero,rush.brake if rush else stand_off)
	var slam:=false
	if attack:
		var may_cast:=disturbed and not yielding and not flank
		if may_cast and ready: may_cast=_field_cast_open(hero,pack)
		hit=attack.step(self,hero,may_cast,delta)
		if charge and hit>0 and not _line_clear(hero): hit=0
	elif warmup > 0.0:
		warmup = maxf(0.0,warmup-delta)
		if warmup == 0.0:
			recovery = .96 if enraged else 1.60
			if _golem_pose or _crane_pose:
				slam=true
				_plant_left=.05 if _crane_pose else .18
			if disturbed and offset.length() < attack_range+REACH_MARGIN: hit = roundi((36 if enraged else (24 if kind>=4 else 10))*(1.0+.018*(level-1)))
	elif ready and not yielding and _strike_gap_open(hero,pack):
		warmup = windup_duration()
	var running := route.length() > (stand_off+.01 if disturbed and kind!=0 else .30) and warmup == 0.0
	var direction := route.normalized()
	var desired := direction * (walk_speed*(1.35 if enraged else 1.0) if disturbed else 1.0) if running else Vector3.ZERO
	if running and disturbed and kind!=0: desired=desired.limit_length((route.length()-stand_off)*10.)
	# Serpents recoil after striking. Cranes circle while recovering.
	if disturbed and recovery>.65 and not offset.is_zero_approx():
		if kind==VIPER: desired=-direction*2.7
		if kind==CRANE: desired=direction.rotated(Vector3.UP,1.9)*walk_speed
	if attack: desired=attack.motion(self,desired)
	if flank: desired=(direction*.3+Vector3.UP.cross(direction)).normalized()*walk_speed
	var locked_course:=rush!=null and rush.locked(self)
	if charge and (warmup>0. or locked_course) and not desired.is_zero_approx() and delta>0.:
		desired=desired.limit_length(_charge_limit(desired.normalized(),desired.length()*delta)/delta)
	var yaw_speed:=9.
	if locked_course:
		rotation.y=lerp_angle(rotation.y,rush.facing(),1.-exp(-delta*22.))
	elif _plant_left>0.:
		running=false
		desired=Vector3.ZERO
	elif disturbed and kind!=0 and warmup<=0.0:
		var steering:=_spacing(hero,pack,approach)
		desired=(desired+steering).limit_length(maxf(walk_speed,desired.length()))
		if not in_vault: desired=_round_trees(desired,route.length())
		if kind==5 and route.length()>stand_off+1. and desired.length_squared()>1.:
			direction=desired.normalized()
			yaw_speed=17.
	velocity.x = desired.x
	velocity.z = desired.z
	velocity.y = maxf(-17,velocity.y-delta*25)
	var committed:=locked_course or _plant_left>0. or ((_golem_pose or _crane_pose) and warmup>0. and warmup<windup_duration()*.32)
	if warmup>0. and animated_cast is ParasolCast:
		# Throw towards the original patch even when the player dodges past.
		direction=(attack.target-position).slide(Vector3.UP)
		committed=warmup<=attack.windup*(1.-ParasolCast.Parasol.RELEASE) or direction.length_squared()<.01
	if route.length_squared() > .08 and not committed:
		rotation.y = lerp_angle(rotation.y,atan2(direction.x,direction.z),1.0-exp(-delta*yaw_speed))
	_move_field(delta,charge and (warmup>0. or locked_course))
	if not attack: show_windup()
	phase += delta * 15.0 if running else delta * 3.0
	if rig and not _vault_pose and not animated_cast: rig.pose(phase,velocity.slide(Vector3.UP).length(),warmup>0)
	_pose_body(delta,velocity.slide(Vector3.UP).length(),running)
	if slam: _release_strike()
	if _vault_pose: _vault_pose.pose(delta,phase,velocity.slide(Vector3.UP).length(),rotation.y,warmup,attack)
	if _wolf_pose or _stag_pose:
		var viewer:=Vector3.INF
		var ignored:=RID()
		if not in_vault and is_on_floor():
			viewer=hero
			if is_instance_valid(_player):
				viewer=_player.global_position
				ignored=_player.get_rid()
		_pose_on_floor(delta,velocity.slide(Vector3.UP).length(),
			get_floor_normal() if is_on_floor() else Vector3.UP,viewer,ignored)
	if head:
		var tilt:=.97+.025*sin(phase) if drinking else 0.0
		if resident and not disturbed: tilt=.26+.24*sin(observation_clock*.68)
		pose_stag(lerpf(drink_pose,tilt,1.0-exp(-delta*5)))
	if position.y < home.y-16:
		position = home
		velocity = Vector3.ZERO
	return hit

func _pose_on_floor(delta:float,speed:float,normal:Vector3,viewer:Vector3,ignored:=RID()) -> void:
	var remaining:=warmup/windup_duration()
	if _stag_pose:
		_stag_pose.pose(visual,delta,speed,remaining,global_transform,normal,viewer,ignored,is_on_floor())
	else: _wolf_pose.follow(visual,delta,remaining,global_transform,normal,viewer,ignored)

func _pose_body(delta:float,speed:float,running:bool) -> void:
	if _golem_pose or _crane_pose or animated_cast:
		var up:=_echo_normal if echo_position.is_finite() else (get_floor_normal() if is_on_floor() else Vector3.UP)
		if animated_cast: animated_cast.animate(self,delta,speed,up)
		elif _crane_pose: _crane_pose.pose(delta,phase,speed,warmup,windup_duration(),up,recovery>.65 and speed>1.3)
		else: _golem_pose.pose(delta,phase,speed,warmup,windup_duration(),stagger_left,enraged,shielded,up)
		return
	if _stag_pose: return
	visual.rotation.z=.055*sin(phase*.48) if observation=="greet" else 0.
	if kind in CRESTED and kind!=5: Crested.pose(visual,delta,speed)
	var bounce:=.045 if rig or (resident and kind==0) else .13
	visual.position.y=rest_height+absf(sin(phase))*(bounce if running else .012)
	if rig is SlimeRig:
		visual.position.y=rig.hop(phase,speed) if warmup<=0. else 0.
	if attack: visual.position.y+=attack.lift(warmup)
	visual.rotation.x=-.11*warmup if attack else -.25*warmup/.47
	if serpent_neck: pose_basking(observation=="bask",delta)

# Traverse each measured interval once, without extrapolating through a
# wall or running on the spot when packets stop. Legacy hunt frames omit
# pace, so derive it from the last two host samples, not the rendered actor.
func sample_echo(at:Vector3,yaw:float,pace:float,period:float) -> void:
	var snap:=not echo_position.is_finite() or position.distance_squared_to(at)>64. or _echo_age>.75
	if snap:
		_echo_elapsed=0.
		_echo_period=0.
		_echo_floor_due=false
	# Guests have no floor contacts. Refresh the paws' support plane only
	# on a moving snapshot. The windup below already samples a stopped wolf.
	if (_wolf_pose or _golem_pose or _crane_pose or animated_cast) and not in_vault and (warmup<=0. or animated_cast) and (snap or at!=echo_position):
		_echo_floor_due=_echo_period>0. and warmup<=0.
		if not _echo_floor_due: _echo_normal=Geo.floor_normal(Vector2(at.x,at.z))
	var span:=_echo_age if _echo_age>=.09 and _echo_age<=.28 else period
	if pace<0.:
		pace=0. if snap else minf(walk_speed*1.35,(at-echo_position).slide(Vector3.UP).length()/span)
	if not snap and at==echo_position and yaw==echo_heading:
		# A combat update can repeat the last movement sample between ticks.
		span=minf(span,_echo_left)
	echo_position=at
	echo_heading=yaw
	echo_speed=pace
	_echo_age=0.
	_echo_left=span
	if snap:
		if _reaction:
			_reaction.restore()
			_reaction=null
			set_process(false)
		if telegraph: telegraph.hide()
		if _wolf_pose: _wolf_pose.reset()
		if _stag_pose: _stag_pose.reset()
		if _golem_pose: _golem_pose.reset()
		if _crane_pose: _crane_pose.reset()
		if animated_cast: animated_cast.pose.reset()
		_warning_lock=0
		position=at
		rotation.y=yaw
		_echo_left=0.
		reset_physics_interpolation()
	if attack and warmup>0.: attack.sync_progress(warmup)
	if warmup>0. and not attack and kind!=TIGER:
		echo_speed=0.
		_echo_floor_due=false
		_echo_normal=Vector3.UP if in_vault else Geo.floor_normal(Vector2(at.x,at.z))
		# A final warning and its contact can arrive in one render frame.
		# Store this strike's actual surface before the countdown reaches zero.
		if _golem_pose or _crane_pose: show_windup()
	if (warmup>0. and not attack) or (kind==TIGER and tiger_move==TigerMove.WARN):
		_echo_left=minf(_echo_left,.085)

func store_strike(extra:Dictionary) -> void:
	extra.slams=slams
	if _crane_pose: extra.recovery=recovery
	# The bird may already be metres into its orbit by the time the
	# visitor gets a packet. Only include the anchor during early recovery.
	if slams>0 and telegraph and warmup<=0. and recovery>(.40 if enraged else 1.04):
		var at:=telegraph.global_position-Vector3.UP*StrikeRadius.LIFT
		var field:=get_parent_node_3d()
		extra.strike_at=field.to_local(at) if field else at

func sample_strike(extra:Dictionary,at:Vector3,yaw:float) -> void:
	var count:=int(extra.get("slams",slams))
	if _crane_pose: recovery=float(extra.get("recovery",0.))
	shielded=bool(extra.get("shielded",false))
	stagger_left=float(extra.get("stagger",0.))
	enraged=kind==6 and health*2<=maximum
	# A movement packet may straddle impact. Never replay an old quake
	# when entering the area or on a repeated packet after a local landing.
	if not echo_position.is_finite() or _echo_age>.75:
		slams=count
	elif shielded or stagger_left>0.:
		slams=maxi(count,slams)
		warmup=0.
	elif count>slams and warmup<=0.:
		if not telegraph or not telegraph.visible:
			# A lost windup must never reuse a previous strike's surface.
			# Older hosts only send the animal's latest position.
			var origin:Vector3=extra.get("strike_at",at)
			_mark_echo(origin,yaw,Vector3.UP if in_vault else Geo.floor_normal(Vector2(origin.x,origin.z)))
		telegraph.hide()
		_release_strike()
		slams=count
	elif count<slams and warmup>0.: warmup=0.

# Return the elapsed pose time, or a negative interval for a skipped pose.
# The first distant pose is immediate. Stagger the rest by network ID.
func _echo_pose_delta(delta:float,viewer:Vector3) -> float:
	var elapsed:=_echo_elapsed+delta
	if viewer.is_finite() and position.distance_squared_to(viewer)>DISTANT_ECHO*DISTANT_ECHO \
			and not in_vault and warmup<=0. and not _reaction and burn_left<=0. \
			and tiger_move==TigerMove.STALK and not shielded and stagger_left<=0. \
			and not (telegraph and telegraph.visible) and not (attack and attack.visible) \
			and not (animated_cast and animated_cast._armed):
		if elapsed<_echo_period:
			_echo_elapsed=elapsed
			return -1.
		if _echo_period>0.: _echo_period=DISTANT_STEP
		else: _echo_period=DISTANT_STEP*(1+posmod(int(get_meta("space_wolf",0)),10))*.1
	else:
		_echo_period=0.
	_echo_elapsed=0.
	if _echo_floor_due:
		_echo_normal=Geo.floor_normal(Vector2(echo_position.x,echo_position.z))
		_echo_floor_due=false
	return elapsed

func follow_echo(delta: float,observer:=Vector3.INF) -> void:
	if not echo_position.is_finite(): return
	# A lethal contact can detach the model for its dissolve one packet
	# before the host removes this actor. Leave that model in world space.
	if health<=0 or not is_instance_valid(visual) or visual.get_parent()!=self:
		if telegraph: telegraph.hide()
		if attack: attack.hide()
		return
	if _reaction: _reaction.restore()
	var weight:=minf(1.,delta/_echo_left) if _echo_left>0. else 1.
	if _echo_left<0.: weight=1.-exp(-19.*delta)
	else: _echo_left=maxf(0.,_echo_left-delta)
	_echo_age+=delta
	position=position.lerp(echo_position,weight)
	rotation.y=lerp_angle(rotation.y,echo_heading,weight)
	var pace:=echo_speed if _echo_age<=.28 else 0.
	var pose_delta:=_echo_pose_delta(delta,observer)
	if burn_left>0.: sync_burn(maxf(0.,burn_left-delta))
	if kind!=TIGER:
		var running:=pace>.25
		phase+=delta*(15. if running else 3.)
		var slam:=(_golem_pose or _crane_pose) and warmup>0. and warmup<=delta and not shielded
		if _crane_pose: recovery=maxf(0.,recovery-delta)
		stagger_left=maxf(0.,stagger_left-delta)
		warmup=maxf(warmup-delta,0.)
		if pose_delta<0.:
			if animated_cast: animated_cast.follow(self,delta)
			return
		if rig:
			attack.visible=warmup>0
			if warmup>0.: attack.sync_progress(warmup)
			if animated_cast: animated_cast.follow(self,delta)
			else: rig.pose(phase,pace,warmup>0)
		if not attack: show_windup()
		_pose_body(pose_delta,pace,running)
		if slam: _release_strike()
		if head: pose_stag(lerpf(drink_pose,echo_drink,1.0-exp(-pose_delta*7.0)))
		if _wolf_pose or _stag_pose:
			var camera:=get_viewport().get_camera_3d()
			var viewer:=camera.global_position if camera and not in_vault else Vector3.INF
			# The stag learns the incline from its hooves. Its last warning
			# normal belongs to the previous patch of ground after a warp.
			var normal:=_echo_normal if _wolf_pose or warmup>0. else Vector3.UP
			_pose_on_floor(pose_delta,pace,normal,viewer)
	else:
		tiger_time=maxf(0,tiger_time-delta)
		phase+=delta*(9 if pace>2 else 2.5)
		if pose_delta>=0.: pose_tiger(pace)

# A new hit refreshes the same burn. Snapshot the damage before the
# player changes weapons, and never send a second attack for a tick.
func ignite(amount:int) -> void:
	_burn_damage=maxi(1,roundi(amount*.12))
	sync_burn(float(Fire.SECONDS))

func sync_burn(seconds:float) -> void:
	burn_left=seconds
	if seconds<=0.:
		if is_instance_valid(_embers): _embers.queue_free()
		return
	if not is_instance_valid(_embers) or _embers.is_queued_for_deletion():
		_embers=Fire.aura(self,Fauna.aim_height(kind),float(SPECIES[kind][3]))
		_embers.set_process(false)
	_embers.animate(float(Fire.SECONDS)-seconds)

# Delay the first visual only. A second hit must not switch off an existing aura.
func align_burn(delay:float) -> void:
	if not is_instance_valid(_embers) or _embers.has_meta("ignition"): return
	_embers.set_meta("ignition",true)
	_embers.hide()
	var reveal:=_embers.create_tween()
	reveal.tween_interval(delay)
	reveal.tween_callback(_embers.show)

func step_burn(delta:float) -> int:
	if burn_left<=0.: return 0
	var before:=ceili(burn_left)
	var left:=maxf(0.,burn_left-delta)
	if absf(left-roundf(left))<.00001: left=roundf(left)
	sync_burn(left)
	return (before-ceili(burn_left))*_burn_damage

func combat_hint() -> String:
	var burning:=burn_left>0. and is_instance_valid(_embers) and _embers.visible
	return (" · 灼烧 %d秒"%ceili(burn_left) if burning else "")+_attack_hint()

func _attack_hint() -> String:
	if shielded: return " · 岩盾"
	if stagger_left>0.: return " · 破盾 %.1f秒"%(ceilf(stagger_left*10.)*.1)
	if _golem_pose and warmup>0.: return " · 撼地"
	if attack and warmup>0:
		if in_vault and attack.tier==Fauna.Tier.BOSS: return ""
		return " · "+attack.move_title()
	if kind==VIPER and warmup>0: return " · 蛇吻蓄势"
	if kind==CRANE and warmup>0: return " · 霜翼旋风"
	if warmup>0 and not attack and kind!=TIGER: return " · 扑咬" if kind==5 else " · 蓄势"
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
	var reach:=clampf(position.distance_to(hero)+2.6,5.1,14.0)
	tiger_speed=_charge_limit(tiger_dir,reach)/POUNCE_SECONDS
	_pounce_end=position+tiger_dir*tiger_speed*POUNCE_SECONDS
	rotation.y=atan2(tiger_dir.x,tiger_dir.z)
	struck=false

func _step_tiger(delta: float, hero: Vector3) -> int:
	var to_hero:=(hero-position).slide(Vector3.UP)
	var near:=in_vault or (hero.distance_to(home)<48 and absf(hero.y-position.y)<8 and to_hero.length()<32)
	var direction:=Vector3.ZERO
	var speed:=0.0
	var hit:=0
	var lunging:=tiger_move==TigerMove.POUNCE
	var from:=position
	tiger_time=maxf(0.0,tiger_time-delta)
	match tiger_move:
		TigerMove.STALK:
			var destination:=hero if near else home+Vector3(3.4*sin(phase*.36),0,2.6*cos(phase*.24))
			var gap:=(destination-position).slide(Vector3.UP)
			var ready:=near and to_hero.length()<15.5 and tiger_time<=0
			if ready and _can_charge(hero,0.):
				pounces=0
				_warn_tiger(hero,FIRST_WARN)
			elif gap.length()>.85 or ready:
				direction=gap.normalized()
				speed=walk_speed if near else 1.25
				if ready: direction=(direction*.3+Vector3.UP.cross(direction)).normalized()
				if not in_vault:
					var path:=_round_trees(direction*speed,gap.length())
					direction=path.normalized()
					speed=path.length()
				rotation.y=lerp_angle(rotation.y,atan2(direction.x,direction.z),1.0-exp(-7*delta))
		TigerMove.WARN:
			if not near:
				tiger_move=TigerMove.STALK
			elif tiger_time<=0:
				tiger_move=TigerMove.POUNCE
				tiger_time=POUNCE_SECONDS
				pounces+=1
		TigerMove.POUNCE:
			direction=tiger_dir
			# Recover the small horizontal loss from sliding up a slope.
			# A newly blocked lane cannot make the tiger surge through it.
			var left:=(_pounce_end-position).dot(tiger_dir)
			var stride:=clampf(left-tiger_speed*tiger_time,0.,tiger_speed*delta*1.15)
			if delta>0.: speed=_charge_limit(direction,stride)/delta
		TigerMove.EXPOSED:
			if tiger_time<=0:
				tiger_move=TigerMove.STALK
				tiger_time=1.15
	velocity.x=direction.x*speed
	velocity.z=direction.z*speed
	velocity.y=maxf(-18,velocity.y-25*delta)
	_move_field(delta,tiger_move in [TigerMove.WARN,TigerMove.POUNCE])
	if lunging:
		# Sweep only the part traversed on this tick, including the final
		# fractional step. Lock the second launch from the actual landing.
		var length:=maxf(0.,(position-from).dot(tiger_dir))
		var ahead:=to_hero.dot(tiger_dir)
		var separation:=to_hero-tiger_dir*clampf(ahead,0.,length)
		if not struck and near and ahead> -POUNCE_REAR and separation.length()<POUNCE_RADIUS and _line_clear(hero):
			struck=true
			hit=23
		if tiger_time<=0:
			if pounces==1 and near: _warn_tiger(hero,SECOND_WARN)
			else:
				tiger_move=TigerMove.EXPOSED
				tiger_time=EXPOSED_SECONDS
	if position.y<home.y-12: position=home
	phase+=delta*(9.0 if speed>2.0 else 2.5)
	pose_tiger(speed)
	return hit

func warning_progress() -> float:
	return clampf(1.-tiger_time/(FIRST_WARN if pounces==0 else SECOND_WARN),0.,1.)

func pose_tiger(speed: float) -> void:
	if _reaction: _reaction.restore()
	var warning:=tiger_move==TigerMove.WARN
	var attack_time:=clampf(1.-tiger_time/POUNCE_SECONDS,0.,1.) if tiger_move==TigerMove.POUNCE else 0.
	var leap:=sin(PI*attack_time)
	var crouch:=0.
	var breath:=0.
	if warning:
		var progress:=warning_progress()
		crouch=.22*smoothstep(0.,.87,progress)
		if pounces>0: crouch+=.105*(1.-smoothstep(.05,.38,progress))
		var remote:=echo_position.is_finite()
		(telegraph as PouncePreview).warn(echo_position if remote else position,
			echo_heading if remote else rotation.y,tiger_speed*POUNCE_SECONDS,POUNCE_RADIUS,POUNCE_REAR,in_vault,progress)
	else:
		telegraph.hide()
		if tiger_move==TigerMove.POUNCE:
			crouch=.22*(1.-smoothstep(0.,.18,attack_time))+.105*smoothstep(.86,1.,attack_time)
		elif tiger_move==TigerMove.EXPOSED:
			breath=smoothstep(0.,.36,tiger_time)
			crouch=(.105+.042*sin((EXPOSED_SECONDS-tiger_time)*6.))*breath
	visual.position.y=leap*.65-crouch+.012*sin(phase)
	visual.rotation.x=-.19*sin(TAU*attack_time)*leap+.18*crouch
	tiger_head.rotation.x=.7*crouch-.12*leap+.21*breath
	tiger_tail.rotation.y=.24*sin(phase*.66)*(1.-.55*breath)
	for i in tiger_legs.size():
		var walk:=sin(phase+(PI if i in [1,2] else 0.0))*.28*minf(1,speed*.5) if tiger_move==TigerMove.STALK else 0.
		var leg:=tiger_legs[i]
		leg.position=tiger_rest[i]
		leg.rotation.x=walk + leap*(-.71 if i<2 else .60)+crouch*(.68 if i<2 else -.49)
		if leap<=0 and speed<2:
			var sole:=leg.to_global(Vector3(0,-tiger_rest[i].y,.14))
			var floor_y:=position.y if in_vault else Geo.floor_at(Vector2(sole.x,sole.z))
			leg.position.y+=clampf((floor_y-sole.y)/visual.scale.y,-.15,.16)

func pose_basking(resting: bool,delta: float) -> void:
	if _reaction: _reaction.restore()
	bask_pose=lerpf(bask_pose,1.0 if resting else 0.0,1.0-exp(-delta*5))
	serpent_neck.rotation.x=.88*bask_pose
	visual.position.y+=.25*bask_pose

func pose_stag(value: float) -> void:
	if _reaction: _reaction.restore()
	drink_pose=clampf(value,0,1)
	if not head or not coat: return
	var angle:=1.48*drink_pose
	head.position=WITHERS+(head_origin-WITHERS).rotated(Vector3.RIGHT,angle)
	head.rotation.x=angle
	coat.set_blend_shape_value(0,drink_pose)
