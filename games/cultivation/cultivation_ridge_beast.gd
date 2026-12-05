extends "res://games/cultivation/cultivation_enemy.gd"
const Ridge := preload("res://games/cultivation/cultivation_pine_ridge.gd")
const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
enum Motion { PATROL, PAW, RUSH, REST }
var motion := Motion.PATROL
var time_left := 0.0
var flat_cave:=false
var heading := Vector2.ZERO
var home := Vector2.ZERO
var plates: Array[MeshInstance3D]=[]
var paws: Array[Node3D]=[]
var phase := 0.0
var grazed := false

func _ready() -> void:
	encounter="ridge"
	display_name="碎岩兽"
	health_override=96
	super()
	for side: float in [-1,1]:
		var socket:=Node3D.new()
		body.add_child(socket)
		socket.position=Vector3(side*.38,.57,.24)
		RoadView._round(socket,Vector3(0,-.18,.09),Vector3(.32,.54,.38),RoomPaint.stone)
		for claw in 3: RoadView._round(socket,Vector3((claw-1)*.089,-.40,.24),Vector3(.082,.11,.19),RoomPaint.stone)
		paws.append(socket)
	for i in 4:
		var at:=Vector3(0,1.46-i*.075,-.12-i*.116)
		RoadView._round(body,at,Vector3(.86-i*.06,.28,.33),RoomPaint.stone)
		for side: float in [-1,1]:
			var line:=RoadView._block(body,at+Vector3(.19*side,.118,.025),Vector3(.36,.029,.036),RoomPaint.stone)
			line.rotation.y=.33*side
			plates.append(line)
	body.scale=Vector3(1.08,.97,1.26)

func step(delta: float, game, ridge) -> void:
	var at:=Vector2(position.x,position.z)
	var hero: Vector2=game._location()
	var same_ground:=absf(game.player.position.y-position.y)<2.75
	root_left=maxf(0,root_left-delta)
	if root_left>0: return
	time_left=maxf(0,time_left-delta)
	match motion:
		Motion.PATROL:
			phase+=delta*.38
			var target:=home+Vector2(sin(phase)*3.4,cos(phase)*1.45)*(.40 if flat_cave else 1.0)
			_move(at.move_toward(target,delta*1.8),at.direction_to(target))
			if same_ground and at.distance_to(hero)<(4.1 if flat_cave else 9.4) and (not flat_cave or hero.x>-3.4):
				motion=Motion.PAW
				time_left=1.25
				heading=at.direction_to(hero)
				grazed=false
				game.sounds.play_cue("quake")
		Motion.PAW:
			windup=time_left
			body.rotation.y=atan2(heading.x,heading.y)
			body.rotation.x=.29
			body.position.y=.045*sin(time_left*29)
			for i in paws.size(): paws[i].rotation.x=-.20+.46*sin(time_left*20+i*PI)
			for i in plates.size():
				plates[i].material_override=RoomPaint.mark(floori(i/2.0)<ceili((1.25-time_left)*3.2))
			if time_left<=0:
				motion=Motion.RUSH
				time_left=1.65
		Motion.RUSH:
			var next:=at+heading*delta*11.5
			var start:=Vector3(at.x,_floor(at)+.95,at.y)
			var end:=Vector3(next.x,_floor(next)+.95,next.y)
			if not (game.progress.archive_open if flat_cave else ridge.flags().has("breached")):
				var query:=PhysicsRayQueryParameters3D.create(start,end+Vector3(heading.x,0,heading.y)*.52,1<<22)
				if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
					if flat_cave: ridge.open_drain("charge")
					else: ridge.break_wall()
					_rest()
					return
			if same_ground and not grazed and hero.distance_to(Geometry2D.get_closest_point_to_segment(hero,at,next))<1.28:
				grazed=true
				game._apply_enemy_damage(23,self,false)
			if flat_cave and (not Rect2(-6.9,-6.8,14,13.6).has_point(next) or next.x< -3.45 or (next.y< -1.82 and (not game.progress.archive_open or absf(next.x-1.2)>1.4))):
				_rest()
				return
			_move(next,heading)
			if time_left<=0: _rest()
		Motion.REST:
			recovery=time_left
			if time_left<=0: motion=Motion.PATROL

func _floor(at: Vector2) -> float:
	return 0.0 if flat_cave else Atlas.height(at)

func _move(at: Vector2,dir: Vector2) -> void:
	position=Vector3(at.x,_floor(at),at.y)
	if dir.length_squared()>.01: body.rotation.y=atan2(dir.x,dir.y)

func _rest() -> void:
	motion=Motion.REST
	time_left=2.4
	windup=0
	body.position.y=0
	body.rotation.x=0
	for paw in paws: paw.rotation.x=0
	for plate in plates: plate.material_override=RoomPaint.mark(false)

class RoomPaint:
	static var stone:=RoadView._material(Color("67766b"))
	static var amber:=RoadView._material(Color("ffd786"),true)
	static func mark(lit: bool) -> Material:
		return amber if lit else stone
