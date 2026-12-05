extends RefCounted
const Hill := preload("res://games/cultivation/hill_farm/hill_map.gd")
const Record := preload("res://games/cultivation/hill_farm/farm_record.gd")
const SPECIES := ["wolf","serpent","golem","stag"]
class Beast extends Node3D:
	var hp := 35
	var gate := 0
	var speed := 3.0
	var attack := 0.0
	var stride := 0.0
	var next_trail_step := 0
	var visual: Node3D
class Shot extends MeshInstance3D:
	var target: Beast
	var end := Vector3.ZERO
	var damage := 0
	var speed := 30.0
	var splash := false
class Soldier extends Node3D:
	var station := 0
	var attack := 0.0

var foes: Array[Beast] = []
var shots: Array[Shot] = []
var soldiers: Array[Soldier] = []
var build_clock := [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]
var trails: Array[PackedVector2Array] = []
var orb := SphereMesh.new()
var arrow := CylinderMesh.new()
var jade := Hill.material(Color("72f4d8"),true)
var amber := Hill.material(Color("ffd66c"),true)

func _init() -> void:
	for lane in Hill.GATES.size():
		var points:=PackedVector2Array()
		var gate: Vector2=Hill.GATES[lane]
		for i in roundi(gate.length()/Hill.TRAIL_STEP)+1:
			points.append(Hill.trail(lane,i*Hill.TRAIL_STEP))
		trails.append(points)
	orb.radius=.19
	orb.height=.38
	orb.radial_segments=12
	orb.rings=5
	arrow.top_radius=.018
	arrow.bottom_radius=.059
	arrow.height=.85
	arrow.radial_segments=6

func clear() -> void:
	for list in [foes,shots,soldiers]:
		for n in list: n.free()
		list.clear()
	build_clock.fill(0.0)

func spawn(map: Hill, lane: int, point: Vector2, hp: int) -> Beast:
	var mob:=Beast.new()
	mob.gate=lane
	mob.hp=hp
	var gate: Vector2=Hill.GATES[lane]
	mob.next_trail_step=clampi(ceili(point.dot(gate.normalized())/Hill.TRAIL_STEP)-1,0,trails[lane].size()-1)
	mob.speed=[3.6,3.15,2.45,3.35][lane]
	mob.stride=point.x*.17+point.y*.13
	map.add_child(mob)
	mob.position=map.at(point)
	mob.visual=Hill.asset(mob,Hill.MODELS+SPECIES[lane]+".scn",Vector3.ZERO,1.5 if lane==2 else 1.1)
	foes.append(mob)
	return mob

func nearest(origin: Vector3, reach: float, facing := Vector3.ZERO) -> Beast:
	var best: Beast
	var best_score:=INF
	for foe in foes:
		var offset:=foe.position-origin
		var distance:=offset.length()
		if distance>reach: continue
		var flat:=Vector3(offset.x,0,offset.z).normalized()
		var alignment:=1.0 if facing.is_zero_approx() else facing.dot(flat)
		if alignment<.42 and distance>2.7: continue
		var score:=distance*(1.4-.4*alignment)
		if score<best_score:
			best=foe
			best_score=score
	return best

func fire(map: Hill, origin: Vector3, target: Beast, endpoint: Vector3, staff: bool, power: int) -> void:
	var shot:=Shot.new()
	shot.mesh=orb if staff else arrow
	shot.material_override=jade if staff else amber
	shot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shot.target=target
	shot.end=endpoint
	shot.damage=power
	shot.speed=24 if staff else 46
	shot.splash=staff
	map.add_child(shot)
	shot.position=origin
	shots.append(shot)

func damage(foe: Beast, power: int) -> void:
	foe.hp-=power
	if foe.hp<=0:
		foes.erase(foe)
		foe.queue_free()

func tick_shots(delta: float) -> void:
	for i in range(shots.size()-1,-1,-1):
		var shot:=shots[i]
		if is_instance_valid(shot.target) and not shot.target.is_queued_for_deletion():
			shot.end=shot.target.position+Vector3.UP*.64
		var previous:=shot.position
		shot.position=previous.move_toward(shot.end,shot.speed*delta)
		var direction:=shot.position-previous
		if not shot.splash and direction.length_squared()>.00001:
			shot.quaternion=Quaternion(Vector3.UP,direction.normalized())
		var arrived:=shot.position.distance_squared_to(shot.end)<.001
		var hit: Beast
		for foe in foes:
			var p:=foe.position+Vector3.UP*.64
			var closest:=previous if direction.length_squared()<.00001 else Geometry3D.get_closest_point_to_segment(p,previous,shot.position)
			if closest.distance_to(p)<.62:
				hit=foe
				break
		if hit or arrived:
			if shot.splash:
				for foe in foes.duplicate():
					if shot.position.distance_to(foe.position+Vector3.UP*.64)<=3.25: damage(foe,shot.damage)
			elif hit: damage(hit,shot.damage)
			shots.remove_at(i)
			shot.queue_free()

func tick_foes(delta: float, map: Hill, goal: Vector3, attack_radius: float, record: Record=null) -> int:
	var hits:=0
	for foe in foes:
		var flat:=Vector2(foe.position.x,foe.position.z)
		var target:=Vector2(goal.x,goal.z)
		var dir:=target-flat
		foe.attack=maxf(0,foe.attack-delta)
		if dir.length()<=attack_radius:
			if foe.attack==0:
				hits+=1
				foe.attack=1.7
		else:
			var previous:=flat
			if record and foe.next_trail_step>0:
				flat=_advance_on_trail(foe,flat,delta,record)
			else: flat=flat.move_toward(target,foe.speed*delta)
			if previous.is_equal_approx(flat): continue
			dir=flat-previous
			foe.position=map.at(flat)
			foe.rotation.y=atan2(dir.x,dir.y)
			foe.stride+=delta*7.5
			foe.visual.position.y=.07*absf(sin(foe.stride))
			foe.visual.rotation.z=.055*sin(foe.stride)
	return hits

func _advance_on_trail(foe: Beast, point: Vector2, delta: float, record: Record) -> Vector2:
	var lane:=foe.gate
	var budget:=foe.speed*delta
	var stop:=roundi(Hill.PASS_RADIUS/Hill.TRAIL_STEP)
	while budget>0.001 and foe.next_trail_step>0:
		if foe.next_trail_step==stop and record.barricades[lane]>0:
			if foe.attack<=0:
				var damage:=8+mini(record.wave,12)
				record.barricades[lane]=maxi(0,record.barricades[lane]-damage)
				foe.attack=1.5
			break
		var waypoint:=trails[lane][foe.next_trail_step]
		var distance:=point.distance_to(waypoint)
		if distance>budget: return point.move_toward(waypoint,budget)
		point=waypoint
		budget-=distance
		foe.next_trail_step-=1
	return point

func soldier(map: Hill, station: int, point: Vector3) -> void:
	var guard:=Soldier.new()
	guard.station=station
	map.add_child(guard)
	guard.position=point
	guard.add_child(Hill.unit(Hill.Rules.ENEMIES.scout.color.to_html()))
	guard.scale=Vector3.ONE*.8
	soldiers.append(guard)

func defenses(delta: float,map: Hill,record: Record) -> void:
	for i in record.pad_count():
		build_clock[i]=maxf(0,build_clock[i]-delta)
		if build_clock[i]>0 or record.pads[i]=="": continue
		var base:=map.at(Hill.PADS[i])
		if record.pads[i]=="tower":
			var target:=nearest(base,26)
			if target:
				fire(map,base+Vector3.UP*2.6,target,target.position,false,19)
				build_clock[i]=1.1
		else:
			var count:=0
			for unit in soldiers:
				if unit.station==i: count+=1
			if count>=3: continue
			soldier(map,i,base+Vector3(1.8,0,1.5))
			build_clock[i]=10.0
	for guard in soldiers:
		guard.attack=maxf(0,guard.attack-delta)
		var target:=nearest(guard.position,29)
		var goal:Vector3=target.position if target else map.at(Hill.PADS[guard.station])+Vector3(2,0,2)
		var offset:=goal-guard.position
		if offset.length()>1.55:
			var p:=guard.position.move_toward(goal,4.8*delta)
			guard.position=map.at(Vector2(p.x,p.z))
			guard.rotation.y=atan2(offset.x,offset.z)
		elif target and guard.attack==0:
			guard.attack=1.05
			fire(map,guard.position+Vector3.UP*.55,target,target.position,false,9)
