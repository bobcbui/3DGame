extends Node3D

const Streets := preload("res://games/cultivation/cultivation_market_streets.gd")
const Atlas := Streets.Atlas
const Way := Streets.Way
const Road := preload("res://games/cultivation/cultivation_road_view.gd")
const Room := preload("res://games/cultivation/cultivation_market_room.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const SPEED := 3.6
const STOP := 12.0
static var path := Curve2D.new()
var load_logs: Array[Node3D] = []
var driver: MorphAvatar

static func route() -> Curve2D:
	if path.point_count: return path
	path.bake_interval=1.0
	var start := Way.CROSSING.x-21
	var finish := Streets.UNLOAD.x
	for x in range(int(start),int(finish),4):
		var center: Vector2 = Atlas.site(Atlas.cell_at(Vector2(x,Way.CROSSING.y))).point
		var z := center.y+Atlas.road_curve(x-center.x,Atlas.CELL.x)+.75
		if absf(x-Way.CROSSING.x)<33: z=Way.CROSSING.y+.68
		path.add_point(Vector2(x,z))
	path.add_point(Vector2(finish,Way.CROSSING.y+.75))
	path.add_point(Streets.UNLOAD)
	return path

static func outbound_time() -> float: return route().get_baked_length()/SPEED

static func pose(age: float) -> Dictionary:
	var curve := route()
	var trip := outbound_time()
	var phase := fposmod(maxf(0,age),2*(trip+STOP))
	var returning := phase>=trip+STOP
	var travel := clampf(2*trip+STOP-phase if returning else phase,0,trip)*SPEED
	var point := curve.sample_baked(travel)
	var axis := curve.sample_baked(minf(curve.get_baked_length(),travel+.35))-curve.sample_baked(maxf(0,travel-.35))
	if returning: axis = -axis
	var ground := Atlas.height(point)
	var deck := Way.deck_height(point,ground,INF,true)
	var unloading := clampf((phase-trip)/STOP,0,1)
	var cargo := 1.0-unloading if phase<2*trip+STOP else clampf((phase-2*trip-STOP)/STOP,0,1)
	return {"point":Vector3(point.x,maxf(deck,ground),point.y),"yaw":atan2(axis.x,axis.y),"cargo":cargo,
		"moving":phase<trip or (returning and phase<2*trip+STOP),"delivered":age>=trip+STOP}

func _ready() -> void:
	Road._build_cart(self,Room.material("80573d"),Room.material("b28b60"),Room.material("57646a"),Room.material("b89459"),Room.material("e9be71"),false)
	for i in 6:
		var log_node := Node3D.new()
		log_node.position=Vector3((i%3-1)*.35,.78+floori(i/3.)*.29,-.18)
		add_child(log_node)
		Road._rod(log_node,Vector3.BACK*1.18,Vector3.FORWARD*1.18,.18,Room.material("ae8056"))
		load_logs.append(log_node)
	driver=Avatar.spawn_in_world(self,Profile.seeded_character("huawu_carter",{"name":"运木车夫"}))
	driver.enable_outdoor_fabric()
	driver.position.z=1.65

func update_pose(state: Dictionary, delta: float) -> void:
	position=state.point
	rotation.y=state.yaw
	for i in load_logs.size():
		load_logs[i].visible = i < ceili(state.cargo*load_logs.size())
	driver.animate(delta,1.4 if state.moving else 0.0)
