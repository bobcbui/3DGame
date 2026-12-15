extends "res://scripts/exploration.gd"

const World := preload("res://games/harbor/harbor_world.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const Boat := preload("res://games/harbor/harbor_boat.gd")
const Aircraft := preload("res://games/harbor/harbor_plane.gd")
const Rival := preload("res://games/harbor/harbor_rival.gd")
const Pulse := preload("res://games/harbor/harbor_pulse_projectile.gd")
const Citizen := preload("res://games/harbor/harbor_citizen.gd")
const Traffic := preload("res://games/harbor/harbor_traffic.gd")
const Radar := preload("res://games/harbor/harbor_radar.gd")
const Navigation := preload("res://games/harbor/harbor_navigation.gd")
const Room := preload("res://games/harbor/harbor_room.gd")
const RoomPanel := preload("res://games/harbor/harbor_room_panel.gd")
const Progress := preload("res://games/harbor/harbor_progress.gd")
const Activities := preload("res://games/harbor/harbor_activities.gd")
const SpaceInventory := preload("res://scripts/space_inventory.gd")
const Motion := preload("res://scripts/character_motion.gd")
const FirstPersonArms := preload("res://engine/character/first_person_arms.gd")
const WeaponModel := preload("res://games/shooter/shooter_weapon_model.gd")

const CARD_COLOR := Color("#14252de9")
const MINT := Color("#92e4d7")
const IVORY := Color("#f8eddb")
const FADED := Color("#b6c9c7")
const GOLD := Color("#f1cc8d")
const SWIM_WALK_DEPTH := 0.82
const PULSE_SPEED := 62.0
const CAR_SERVICE_POINT := Vector2(-42.0, 6.0)
const HEALTH_KIT_PRICE := 60
const PULSE_CHARGE_MAX := 8
const GUN_MAGAZINE_SIZE := 30
const GUN_START_RESERVE := 120
const GUN_RELOAD_SECONDS := 1.18
const GUN_DAMAGE := 24
const GUN_RANGE := 150.0
const GUN_HIP_POSITION := Vector3(0.27, -0.196, -0.73)
const GUN_AIM_POSITION := Vector3(0.0, -WeaponModel.SIGHT_HEIGHT, -0.74)
const GUN_HIP_ROTATION := Vector3(0.016, 0.225, -0.076)
static var _tracer_material: StandardMaterial3D

var harbor: World
var cars: Array[Car] = []
var boats: Array[Boat] = []
var rivals: Array[Rival] = []
var citizens: Array[Citizen] = []
var _citizen_catalog: Array[Dictionary] = []
var _citizen_nodes: Dictionary = {}
var _crowd_refresh_left := 0.0
var _claimed_vehicle_save_left := 0.0
var traffic: Traffic
var driving: Car
var boating: Boat
var flying: Aircraft
var plane: Aircraft
var room: Room
var _lan_panel: RoomPanel
var _passenger: CharacterBody3D
var _fleet := {}
var _visitors: Dictionary[int, RiggedAvatar] = {}
var _presence_left := 0.0
var swimming := false
var health := 100.0
var navigation := Navigation.new()
var progress: Progress
var activities := Activities.new()
var _route_origin := Vector2.INF
var _route_is_sea := false
var _route_is_air := false
var _route_target := ""

var _controls: Label
var _district: Label
var _time_weather: Label
var _credits_label: Label
var _mission_label: Label
var _activity_label: Label
var _weapon_readout: Label
var _action_key: Label
var _hint: Label
var _notice: Label
var _status: Label
var _prompt_panel: PanelContainer
var _dialogue_panel: PanelContainer
var _dialogue_title: Label
var _dialogue_text: Label
var _dialogue_hint: Label
var _dialogue_person: Citizen
var _dialogue_line_index := 0
var _health_bar: ProgressBar
var _meters: VBoxContainer
var _radar: Radar
var _chart: Radar
var _map_screen: ColorRect
var _route_label: Label
var _menu: Control
var _resume: Button
var _splash: MeshInstance3D
var _splash_material: StandardMaterial3D
var _horn_audio: AudioStreamPlayer3D
var _engine_audio: AudioStreamPlayer3D
var _engine_streams: Dictionary[String, AudioStreamWAV] = {}
var _engine_kind := ""
var _impact: Label3D
var _impact_time := 0.0
var _wake_phase := 0.0
var _notice_time := 0.0
var _camera_hold := 0.0
var _safe_time := 0.0
var _pulse_charge := PULSE_CHARGE_MAX
var _pulse_cooldown := 0.0
var _pulse_recharge_left := 0.0
var _firearm_grip: BoneAttachment3D
var _hand_firearm: WeaponModel
var _view_firearm: WeaponModel
var _view_firearm_rig: Node3D
var _view_arms: Node3D
var _firearm_rounds := GUN_MAGAZINE_SIZE
var _firearm_reserve := GUN_START_RESERVE
var _firearm_reload_left := 0.0
var _firearm_cooldown := 0.0
var _firearm_flash_left := 0.0
var _aiming := false
var _interact_requested := false
var _talk_requested := false
var _captured := false
var _alt_pressed := false
var _window_focused := true
var _first_person_view := false
var _inside_hotel := false
var _hotel_transition := false
var _inside_room_id := ""

func _prepare_session() -> void:
	progress = Progress.new(profile_path)
	health = progress.player_health
	yaw = -2.03
	pitch = 0.29
	distance = 6.4
	_window_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()

func _create_world() -> Node3D:
	harbor = World.new()
	return harbor

func _save_vehicle_condition(value: float, id: String) -> void:
	progress.remember_vehicle_condition(id, value)

func _save_claimed_vehicle_states() -> void:
	var states := {}
	for car in cars:
		var id := String(car.name)
		if progress.is_claimed_vehicle(id):
			states[id] = {"x":car.position.x, "z":car.position.z, "yaw":car.rotation.y}
	progress.remember_claimed_vehicle_states(states)

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(34, "正在生成潮汐港整座岛屿")
	viewport.add_child(world)
	harbor.terrain_progress.connect(func(value: float):
		if is_loading():
			loading_screen.update_progress(34.0 + value * 19.0, "正在生成地形区块 · %d%%" % roundi(value * 100.0)))
	harbor.district_progress.connect(func(value: float):
		if is_loading():
			loading_screen.update_progress(53.0 + value * 15.0, "正在铺设道路、聚落与植被 · %d%%" % roundi(value * 100.0)))
	await harbor.prepare_ground()
	await _initial_load_step(53, "正在铺设环岛道路与聚落")
	await harbor.build_districts()
	await _initial_load_step(68, "正在准备车辆与岛上居民")
	var paint := [Color("#ed8844"), Color("#468e94"), Color("#c6a45f"), Color("#658c78"),
		Color("#9a6a78"), Color("#828d79"), Color("#c99c70"), Color("#70899a"), Color("#c7c3b4")]
	for i in World.CAR_SPOTS.size():
		var car := Car.new()
		car.name = "HarborCar%d" % (i + 1)
		var spot: Vector3 = World.CAR_SPOTS[i]
		car.position = Vector3(spot.x, World.Map.road_height(Vector2(spot.x, spot.z)) + 0.025, spot.z)
		harbor.add_child(car)
		car.build(paint[i])
		car.set_class(progress.vehicle_class_for(String(car.name)))
		car.condition = progress.condition_for(String(car.name))
		car.integrity_changed.connect(_save_vehicle_condition.bind(String(car.name)))
		cars.append(car)
		_fleet[String(car.name)] = car
	for dock: String in World.Map.DOCKS:
		var row: Dictionary = World.Map.DOCKS[dock]
		var boat := Boat.new()
		boat.name = "Tidefin_" + dock
		boat.position = Vector3(row.parking.x, World.WATER_LEVEL + Boat.WATERLINE, row.parking.y)
		boat.rotation.y = row.heading
		harbor.add_child(boat)
		boat.build()
		boat.condition = progress.condition_for(String(boat.name))
		boat.integrity_changed.connect(_save_vehicle_condition.bind(String(boat.name)))
		boats.append(boat)
		_fleet[String(boat.name)] = boat
	for spot: Dictionary in World.Map.MACRO_BOAT_SPOTS:
		var boat := Boat.new()
		boat.name = String(spot.name)
		var point: Vector2 = spot.point
		boat.position = Vector3(point.x, World.WATER_LEVEL + Boat.WATERLINE, point.y)
		boat.rotation.y = float(spot.heading)
		harbor.add_child(boat)
		boat.build()
		boat.condition = progress.condition_for(String(boat.name))
		boat.integrity_changed.connect(_save_vehicle_condition.bind(String(boat.name)))
		boats.append(boat)
		_fleet[String(boat.name)] = boat
	plane = Aircraft.new()
	plane.name = "Tidewing"
	var runway_spawn := Vector2(World.Map.AIRFIELD_RUNWAY.position.x + World.Map.AIRFIELD_RUNWAY.size.x * .5,
		World.Map.AIRFIELD_RUNWAY.end.y - 7.0)
	plane.position = Vector3(runway_spawn.x, World.Map.ground(runway_spawn) + Aircraft.ROOT_HEIGHT, runway_spawn.y)
	plane.rotation.y = 0.0
	harbor.add_child(plane)
	plane.build()
	plane.condition = progress.condition_for(String(plane.name))
	plane.integrity_changed.connect(_save_vehicle_condition.bind(String(plane.name)))
	_fleet[String(plane.name)] = plane
	plane.took_off.connect(func(): _message("已起飞 · W 加速，空格爬升，X 下降"))
	plane.landed.connect(func(): _message("已在北湾飞行场平稳降落"))
	plane.recovered.connect(func(_condition: float): _message("飞行器受损 · 已返回最近安全跑道"))
	var presets := [
		Profile.seeded_character("harbor_cen", {"name": "阿岑", "outfit_color": "#a56052", "hair_color": "#806350"}),
		Profile.seeded_character("harbor_tang", {"name": "小唐", "outfit_color": "#497483"}),
	]
	for i in World.RIVAL_SPOTS.size():
		var rival := Rival.new()
		rival.name = "HarborRival%d" % (i + 1)
		harbor.add_child(rival)
		rival.setup(presets[i], World.RIVAL_SPOTS[i])
		rivals.append(rival)
	_build_citizen_catalog()
	traffic = Traffic.new()
	traffic.name = "HarborTraffic"
	harbor.add_child(traffic)
	traffic.setup()

func _restore_claimed_vehicles() -> void:
	for id: String in progress.claimed_vehicle_ids():
		var record := progress.claimed_vehicle_for(id)
		var point := Vector2(float(record.x), float(record.z))
		if not World.Map.BOUNDS.has_point(point):
			continue
		traffic.discard_vehicle(id)
		var car := Car.new()
		car.name = id
		car.position = Vector3(point.x, World.Map.road_height(point) + 0.025, point.y)
		car.rotation.y = float(record.yaw)
		harbor.add_child(car)
		var paint_index := posmod(int(id.trim_prefix("HarborTraffic")) - 1, Traffic.PAINTS.size())
		car.build(Traffic.PAINTS[paint_index])
		car.enable_damage_fx()
		car.set_class(progress.vehicle_class_for(id))
		car.condition = progress.condition_for(id)
		car.integrity_changed.connect(_save_vehicle_condition.bind(id))
		cars.append(car)
		_fleet[id] = car
		traffic.register_owned_vehicle(car)

func _build_citizen_catalog() -> void:
	var districts: Array[Dictionary] = [
		{"id":"plaza", "points":[Vector2(-34,3.4),Vector2(-29,3.4),Vector2(-15,3.4),Vector2(-12,3.4)],
			"lines":PackedStringArray(["沿着海岸往西走，就能到金沙湾步道。","港口广场的长椅边，傍晚看海很舒服。","海岛渔村最近新开了几家小店。"] )},
		{"id":"station", "points":[Vector2(-9,-103.5),Vector2(-14,-103.5),Vector2(-16,-101),Vector2(-10,-101)],
			"lines":PackedStringArray(["跨海桥通往近海岛，桥下的码头也能搭快艇。","听潮灯塔在岛上的高处，开车或乘船都能去。","潮汐大酒店的露台能看见日落。"] )},
		{"id":"boardwalk", "points":[Vector2(-145,5),Vector2(-140,8),Vector2(-135,8),Vector2(-131,4)],
			"lines":PackedStringArray(["金沙湾的木栈道沿着海岸一直向北。","退潮的时候能看见礁石上的小水洼。"] )},
		{"id":"cargo", "points":[Vector2(-179,-12),Vector2(-174,-12),Vector2(-174,-4),Vector2(-181,-4)],
			"lines":PackedStringArray(["货运港白天很忙，傍晚吊机就停工了。","沿货场外侧的路可以回到海湾主城。"] )},
		{"id":"wetland", "points":[Vector2(143,-54),Vector2(149,-50),Vector2(157,-50),Vector2(161,-54)],
			"lines":PackedStringArray(["芦汀湿地的水道很浅，快艇别开得太靠岸。","观测站那边能看到迁徙的海鸟。"] )},
		{"id":"village", "points":[Vector2(79,111),Vector2(80,117),Vector2(80,124),Vector2(83,127)],
			"lines":PackedStringArray(["渔村的船每天清早出港。","从村子沿山路走一小段就能到听潮灯塔。"] )},
		{"id":"lighthouse", "points":[Vector2(101,143),Vector2(106,145),Vector2(111,143),Vector2(109,148)],
			"lines":PackedStringArray(["灯塔的光每隔几秒就会扫过整片海面。","天气好的时候能从山顶看到整座港城。"] )},
		{"id":"hotel", "points":[Vector2(14,-121),Vector2(16,-121),Vector2(16,-108),Vector2(14,-108)],
			"lines":PackedStringArray(["酒店旁边的滨海路夜景很漂亮。","晚风起来以后，海面会有一层金色的光。"] )},
		{"id":"airfield", "points":[Vector2(156,-111),Vector2(157,-109),Vector2(157,-106),Vector2(155,-108)],
			"lines":PackedStringArray(["北湾飞行场可以租一架水上飞机。","起飞前记得沿着跑道加速，再拉起机头。"] )},
	]
	var names := PackedStringArray(["小唐", "阿岑"])
	for surname in ["林","顾","沈","苏","周","许","唐","陆","叶","白","江","程","谢","温","何","宋","秦","夏","安"]:
		for given in ["宁","晴","月"]:
			names.append(surname + given)
	names.resize(59)
	for i in names.size():
		var district: Dictionary = districts[i % districts.size()]
		var points: Array = district["points"]
		var shift := floori(float(i) / districts.size()) % points.size()
		var drift := Vector2.from_angle(float(i) * 2.399963) * 1.1
		var route := PackedVector3Array()
		for step in points.size():
			var point: Vector2 = points[(step + shift) % points.size()] + drift
			route.append(Vector3(point.x, World.Map.ground(point) + .045, point.y))
		var dialogue: PackedStringArray = district["lines"]
		if i == 2:
			names[i] = "维多利亚·里奥斯"
			dialogue = PackedStringArray(["旧电车线路停了很久，新站棚终于修好了。","能去霓光站帮我看看轨道和站牌是否完工吗？"])
			route = PackedVector3Array()
			for point in [Vector2(-27,-60), Vector2(-25,-62), Vector2(-23,-62), Vector2(-22,-59)]:
				route.append(Vector3(point.x, World.Map.ground(point) + .045, point.y))
		elif i == 5:
			names[i] = "莫妮卡·卡布雷拉"
			dialogue = PackedStringArray(["海岛的灯塔最近重新亮起来了。","有空的话，替我去山顶看看信标是否正常转动。"])
		var id := "harbor_citizen_plaza" if i == 0 else ("harbor_citizen_station" if i == 1 else "harbor_citizen_%02d" % i)
		var overrides := {"name":names[i]}
		if i == 0:
			overrides.merge({"outfit_color":"#497483"}, true)
		elif i == 1:
			overrides.merge({"outfit_color":"#a56052", "hair_color":"#806350"}, true)
		_citizen_catalog.append({"id":id, "name":names[i], "route":route,
			"lines":dialogue, "appearance":Profile.seeded_character(id, overrides),
			"anchor":World.Map.xz(route[0])})
	var mark_id := "harbor_citizen_mark_bell"
	var trailhead := Vector2(156, -151)
	var mark_route := PackedVector3Array([Vector3(trailhead.x, World.Map.ground(trailhead) + .045, trailhead.y)])
	_citizen_catalog.append({"id":mark_id, "name":"马克·贝尔", "route":mark_route,
		"lines":PackedStringArray(["北面的木岭步道通往山脊观景台。", "沿着步道走到尽头，那里能俯瞰整座潮汐港。"]),
		"appearance":Profile.seeded_character(mark_id, {"name":"马克·贝尔", "outfit_color":"#526b79"}),
		"anchor":trailhead})
	var asha_id := "harbor_citizen_asha_cole"
	var airfield_point := Vector2(158, -100)
	var asha_route := PackedVector3Array([Vector3(airfield_point.x, World.Map.ground(airfield_point) + .045, airfield_point.y)])
	_citizen_catalog.append({"id":asha_id, "name":"阿莎·科尔", "route":asha_route,
		"lines":PackedStringArray(["北湾航线有一封急件要送到海滨大道。", "先从跑道起飞并爬升到 80 米，随后按导航飞往邮亭。"]),
		"appearance":Profile.seeded_character(asha_id, {"name":"阿莎·科尔", "outfit_color":"#718b91"}),
		"anchor":airfield_point})
	var felipe_id := "harbor_citizen_felipe_navarro"
	var harbor_office := Vector2(-5, 13)
	var felipe_route := PackedVector3Array([Vector3(harbor_office.x, World.Map.ground(harbor_office) + .045, harbor_office.y)])
	_citizen_catalog.append({"id":felipe_id, "name":"费利佩·纳瓦罗", "route":felipe_route,
		"lines":PackedStringArray(["这份货运单要送到碧湾港西栈桥。", "送达后我会给你一笔辛苦费，沿导航就能找到栈桥入口。"]),
		"appearance":Profile.seeded_character(felipe_id, {"name":"费利佩·纳瓦罗", "outfit_color":"#8a714f"}),
		"anchor":harbor_office})
	var nico_id := "harbor_citizen_nico_flores"
	var dash_start := Vector2(-55, 14)
	var nico_route := PackedVector3Array([Vector3(dash_start.x, World.Map.ground(dash_start) + .045, dash_start.y)])
	_citizen_catalog.append({"id":nico_id, "name":"尼科·弗洛雷斯", "route":nico_route,
		"lines":PackedStringArray(["想试试从滨海湾一路跑到霓光站要多久吗？", "先到西侧海岸的起点，按 G 开始步行计时。"]),
		"appearance":Profile.seeded_character(nico_id, {"name":"尼科·弗洛雷斯", "outfit_color":"#607b6a"}),
		"anchor":dash_start})
	_add_landmark_citizen("harbor_citizen_west_coast", "艾琳·马雷", Vector2(-185, -112), "#739188",
		PackedStringArray(["西侧海岸的潮池里，常能找到带着彩色花纹的小鱼。", "这里离主城不远，但海风要清凉许多。"]))
	_add_landmark_citizen("harbor_citizen_ridge_surveyor", "罗文·凯", Vector2(18, -194), "#8b755c",
		PackedStringArray(["这条山道的坡度会慢慢变陡，沿着山脊走就不会迷路。", "天气晴朗时，东边还能看到飞行场的跑道。"]))
	_add_landmark_citizen("harbor_citizen_east_coast", "米拉·桑托斯", Vector2(205, -113), "#9a7380",
		PackedStringArray(["东海岸的礁石边有一条安静的小路，适合慢慢散步。", "芦汀湿地的木栈道从南边绕过去就能到。"]))
	_add_landmark_citizen("harbor_citizen_island_grower", "乔安·罗萨", Vector2(132, 125), "#788b5e",
		PackedStringArray(["海岛土壤很适合种耐风的香草。", "沿村道再往南走，就能回到跨海桥和码头。"]))
	_add_landmark_citizen("harbor_citizen_west_cape_fisher", "诺拉·维加", Vector2(-35512, -2478), "#558792",
		PackedStringArray(["西岬的海水很清，清晨渔船会从湾口出发。", "渔村屋后有条小路，可以一直走到西海岸。"]))
	_add_landmark_citizen("harbor_citizen_west_cape_cook", "埃利奥·马丁", Vector2(-35478, -2491), "#c18463",
		PackedStringArray(["今天刚送来一筐海胆，晚上可以做海鲜汤。", "穿过村口沿海岸向东，能接上环岛公路。"]))
	_add_landmark_citizen("harbor_citizen_west_cape_sailor", "卢卡·费雷尔", Vector2(-35518, -2540), "#73836e",
		PackedStringArray(["西岬海面风大，出航前记得检查船舵。", "岸边停着一艘能开的快艇。 "]))
	_add_landmark_citizen("harbor_citizen_west_woods_guide", "艾达·诺瓦克", Vector2(-24512, -9977), "#788b5e",
		PackedStringArray(["风杉林里有几条旧猎径，跟着黄色路标就能回到林地镇。", "林子深处的树群和港湾南边的林子是同一种树。 "]))
	_add_landmark_citizen("harbor_citizen_west_woods_lumber", "伊万·彼得罗夫", Vector2(-24486, -10008), "#8b755c",
		PackedStringArray(["这片杉木林的树龄都不小，风过的时候会有松脂香。", "林缘那条路能通往西岬渔村。 "]))
	_add_landmark_citizen("harbor_citizen_west_woods_herbalist", "梅芙·奥康纳", Vector2(-24528, -10027), "#8f7790",
		PackedStringArray(["林地背阴处能找到薄荷和野莓。", "镇上的屋子都能推门进去看看。 "]))
	_add_landmark_citizen("harbor_citizen_north_guide", "萨米尔·哈达德", Vector2(-9515, -17575), "#8b755c",
		PackedStringArray(["北面的山脊会有大雾，沿着山麓公路走更安全。", "晴天从村口可以看到很远的海岸。 "]))
	_add_landmark_citizen("harbor_citizen_north_surveyor", "艾薇·科恩", Vector2(-9485, -17593), "#718b91",
		PackedStringArray(["我在记录北境的地形变化，越过林子就是连绵山坡。", "从村口向南能一直开回潮汐港城区。 "]))
	_add_landmark_citizen("harbor_citizen_north_blacksmith", "里卡多·罗西", Vector2(-9524, -17629), "#a56052",
		PackedStringArray(["山里找到的铁矿石要先筛掉碎石。", "镇上的铁匠铺就在旅社旁边。 "]))
	_add_landmark_citizen("harbor_citizen_east_farmer", "泰奥·桑托斯", Vector2(14485, -5478), "#788b5e",
		PackedStringArray(["东部的坡地适合种葡萄，秋天能看到整片金色藤架。", "海湾另一侧停着一艘可以驾驶的快艇。 "]))
	_add_landmark_citizen("harbor_citizen_east_mechanic", "玛蒂娜·席尔瓦", Vector2(14515, -5491), "#82908e",
		PackedStringArray(["镇口留了停车位，长途旅行前可以在这儿检修车辆。", "沿环岛公路向西，经过高地后就会看到北境山。 "]))
	_add_landmark_citizen("harbor_citizen_east_musician", "丹尼尔·里德", Vector2(14478, -5528), "#9a7380",
		PackedStringArray(["晚上我会在广场弹手风琴，海风会把声音带到坡顶。", "海岸边的快艇可以带你绕到岛的另一面。 "]))
	_add_landmark_citizen("harbor_citizen_south_farmer", "塞西莉娅·罗梅罗", Vector2(-9515, 14022), "#8f7790",
		PackedStringArray(["南湾草原的土质很松，适合种向日葵和香草。", "每年夏天镇上都会办一场海边集市。 "]))
	_add_landmark_citizen("harbor_citizen_south_fisher", "何塞·加西亚", Vector2(-9485, 14009), "#558792",
		PackedStringArray(["从南湾出海能沿着岛岸一路向北航行。", "有艘快艇停在南边的海湾出口。 "]))
	_add_landmark_citizen("harbor_citizen_south_post", "艾玛·威尔逊", Vector2(-9522, 13972), "#c18463",
		PackedStringArray(["南湾邮站每天都会收到从主城送来的信。", "村道两旁的树都是港湾同款的层叠树冠。 "]))

func _add_landmark_citizen(id: String, display_name: String, point: Vector2, outfit_color: String,
		lines: PackedStringArray) -> void:
	var route := PackedVector3Array([Vector3(point.x, World.Map.ground(point) + .045, point.y)])
	_citizen_catalog.append({"id":id, "name":display_name, "route":route, "lines":lines,
		"appearance":Profile.seeded_character(id, {"name":display_name, "outfit_color":outfit_color}), "anchor":point})

func _stream_citizens() -> void:
	if _citizen_catalog.is_empty() or not is_instance_valid(harbor):
		return
	var focus := World.Map.xz(player.global_position)
	var candidates: Array[Dictionary] = []
	for record: Dictionary in _citizen_catalog:
		var id: String = record["id"]
		var gap: float = focus.distance_to(record["anchor"])
		var limit := 60.0 if _citizen_nodes.has(id) else 44.0
		if gap <= limit:
			candidates.append({"id":id, "gap":gap, "record":record})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["gap"]) < float(b["gap"]))
	if candidates.size() > 18:
		candidates.resize(18)
	var wanted := {}
	for item: Dictionary in candidates:
		var record: Dictionary = item["record"]
		var id: String = record["id"]
		wanted[id] = true
		if _citizen_nodes.has(id):
			continue
		var resident := Citizen.new()
		resident.name = id
		harbor.add_child(resident)
		resident.setup(record["appearance"], record["route"], record["lines"])
		_citizen_nodes[id] = resident
		citizens.append(resident)
	for id: String in _citizen_nodes.keys():
		if wanted.has(id):
			continue
		var resident: Citizen = _citizen_nodes[id]
		citizens.erase(resident)
		resident.queue_free()
		_citizen_nodes.erase(id)

func _spawn_position() -> Vector3:
	return World.Map.safe_position(progress.safe) if progress and progress.safe != "port" else World.SPAWN

func _movement_limit() -> float:
	return 45000.0

func _movement_speed(running: bool) -> float:
	return 6.4 if running else 3.35

func _finish_session_setup() -> void:
	camera.far = 10000.0
	player.collision_mask |= Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER
	_build_feedback()
	_equip_firearm()
	_setup_room()
	if room.mode == Room.Mode.SOLO:
		_restore_claimed_vehicles()
	activities.install(self)
	_stream_citizens()
	_radar.buildings = harbor.buildings
	_chart.buildings = harbor.buildings
	_refresh_readout()
	if not is_loading():
		_loading_visibility_changed()

func _equip_firearm() -> void:
	if not is_instance_valid(character.skeleton) or character.skeleton.find_bone("J_Bip_R_Hand") < 0:
		return
	_firearm_grip = BoneAttachment3D.new()
	_firearm_grip.name = "HarborFirearmGrip"
	_firearm_grip.bone_name = "J_Bip_R_Hand"
	character.skeleton.add_child(_firearm_grip)
	_hand_firearm = WeaponModel.make("carbine") as WeaponModel
	_hand_firearm.transform = Motion.RIGHT_WEAPON_GRIP
	_firearm_grip.add_child(_hand_firearm)
	character.motion.set_right_weapon(_firearm_grip)
	_set_weapon_layers(_hand_firearm, character.render_layer)

	_view_firearm_rig = Node3D.new()
	_view_firearm_rig.name = "HarborFirstPersonFirearmRig"
	camera.add_child(_view_firearm_rig)
	_view_firearm = WeaponModel.make("carbine") as WeaponModel
	_view_firearm.position = GUN_HIP_POSITION
	_view_firearm.rotation = GUN_HIP_ROTATION
	_view_firearm_rig.add_child(_view_firearm)
	_set_weapon_layers(_view_firearm, 1)
	_view_arms = FirstPersonArms.build(character, Vector3.ZERO, _view_firearm.support)
	_view_firearm_rig.add_child(_view_arms)
	_view_firearm_rig.visible = false
	_update_weapon_readout()

func _set_weapon_layers(weapon: Node3D, layer_mask: int) -> void:
	for part: MeshInstance3D in weapon.find_children("*", "MeshInstance3D", true, false):
		part.layers = layer_mask
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if weapon == _view_firearm else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _animate_player(delta: float, ground_speed: float, turn_rate: float) -> void:
	super._animate_player(delta, ground_speed, turn_rate)
	if not is_instance_valid(_hand_firearm) or swimming or _ridden_vehicle():
		if is_instance_valid(_firearm_grip):
			_firearm_grip.visible = false
		if is_instance_valid(_view_firearm_rig):
			_view_firearm_rig.visible = false
		_aiming = false
		return
	_firearm_grip.visible = true
	if _aiming:
		character.rotation.y = yaw + PI
	var view_forward := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var running := _sprint_held() and not _movement_axis().is_zero_approx()
	character.motion.carry_firearm(_hand_firearm, view_forward, running)
	if is_instance_valid(_view_firearm_rig):
		_view_firearm_rig.visible = _first_person_view
		_view_firearm.position = _view_firearm.position.lerp(
			GUN_AIM_POSITION if _aiming else GUN_HIP_POSITION, 1.0 - exp(-delta * 15.0))
		_view_firearm.rotation = _view_firearm.rotation.lerp(
			Vector3.ZERO if _aiming else GUN_HIP_ROTATION, 1.0 - exp(-delta * 15.0))
		FirstPersonArms.set_trigger_pressure(_view_arms, 0.48 if _firearm_flash_left > 0.0 else 0.24)
		FirstPersonArms.set_support_pose(_view_arms, _view_firearm.support, 0.0)

func _loading_visibility_changed() -> void:
	_alt_pressed = Input.is_physical_key_pressed(KEY_ALT)
	_sync_pointer()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_window_focused = false
		_alt_pressed = false
		if is_instance_valid(_menu):
			_sync_pointer()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = true
		_alt_pressed = Input.is_physical_key_pressed(KEY_ALT)
		if is_instance_valid(_menu):
			_sync_pointer()

func _input(event: InputEvent) -> void:
	if is_loading() or not is_instance_valid(_menu) or not _window_focused:
		return
	if event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_ALT:
			_alt_pressed = event.pressed or Input.is_physical_key_pressed(KEY_ALT)
			_sync_pointer()
			return
		if _dialogue_panel.visible:
			if key == KEY_ESCAPE and event.pressed:
				_close_dialogue()
				get_viewport().set_input_as_handled()
			elif key == KEY_F and event.pressed:
				_advance_dialogue()
				get_viewport().set_input_as_handled()
			return
		match key:
			KEY_ESCAPE:
				if event.pressed:
					if _lan_panel.visible:
						show_room(false)
					elif _map_screen.visible:
						_show_map(false)
					else:
						_set_menu(not _menu.visible)
					get_viewport().set_input_as_handled()
				return
			KEY_M:
				if event.pressed and not _menu.visible and not _lan_panel.visible:
					_show_map(not _map_screen.visible)
					get_viewport().set_input_as_handled()
				return
			KEY_F6:
				if event.pressed and not _menu.visible and not _map_screen.visible:
					show_room(not _lan_panel.visible)
					get_viewport().set_input_as_handled()
				return
			KEY_G:
				if event.pressed and _captured:
					var damaged := _available_damaged_vehicle() if not _ridden_vehicle() else null
					if damaged:
						_request_vehicle_repair(String(damaged.name))
					else:
						activities.request(self)
					get_viewport().set_input_as_handled()
				return
			KEY_T:
				if event.pressed and _captured:
					_recover_from_stuck()
					get_viewport().set_input_as_handled()
				return
			KEY_C:
				if event.pressed and _captured and room.mode == Room.Mode.SOLO:
					var target_car := driving if driving else (_available_car() if not _ridden_vehicle() and not swimming else null)
					if target_car:
						_cycle_car_class(target_car)
					get_viewport().set_input_as_handled()
				return
			KEY_E:
				if event.pressed and _captured:
					_interact_requested = true
					get_viewport().set_input_as_handled()
				return
			KEY_F:
				if event.pressed and _captured:
					_talk_requested = true
					get_viewport().set_input_as_handled()
				return
			KEY_Q:
				if event.pressed and _captured:
					_fire_pulse()
					get_viewport().set_input_as_handled()
				return
			KEY_R:
				if event.pressed and _captured:
					_reload_firearm()
					get_viewport().set_input_as_handled()
				return
			KEY_H:
				if event.pressed and _captured:
					if driving:
						_honk()
					elif not _ridden_vehicle() and not swimming and _near_first_aid_station():
						_buy_health_kit()
					get_viewport().set_input_as_handled()
				return
			KEY_V:
				if event.pressed and _captured and not _map_screen.visible and not _lan_panel.visible:
					_set_view_mode(not _first_person_view)
					get_viewport().set_input_as_handled()
				return
	if not _captured:
		return
	if _dialogue_panel.visible:
		return
	if event is InputEventMouseMotion:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_aiming = event.pressed and not _ridden_vehicle() and not swimming
			get_viewport().set_input_as_handled()
		elif event.pressed:
			match event.button_index:
				MOUSE_BUTTON_LEFT:
					_fire_weapon()
					get_viewport().set_input_as_handled()
				MOUSE_BUTTON_WHEEL_UP:
					if not _first_person_view:
						distance = maxf(3.4, distance - 0.42)
				MOUSE_BUTTON_WHEEL_DOWN:
					if not _first_person_view:
						distance = minf(9.2, distance + 0.42)
	elif not _ridden_vehicle() and not swimming:
		super._input(event)

func _world_camera_input(_event: InputEvent) -> void:
	pass

func _apply_mouse_look(motion: Vector2) -> void:
	if not motion.is_zero_approx():
		yaw = wrapf(yaw - motion.x * 0.0036, -PI, PI)
		pitch = clampf(pitch + motion.y * 0.0035, -1.10, 1.15) if _first_person_view else clampf(pitch + motion.y * 0.0035, -0.12, 0.76)
		_camera_hold = 1.55

func _set_view_mode(first_person_mode: bool) -> void:
	_first_person_view = first_person_mode
	first_person = first_person_mode
	_aiming = false
	camera.fov = 72.0 if first_person_mode else 55.0
	if is_instance_valid(_view_firearm_rig):
		_view_firearm_rig.visible = first_person_mode
	if first_person_mode:
		pitch = clampf(pitch, -1.10, 1.15)
		character.hide()
	else:
		pitch = clampf(pitch, -0.12, 0.76)
		character.show()
		if driving and room.mode == Room.Mode.SOLO:
			character.hide()
	_camera_hold = 0.0
	_update_camera(0.2)
	_message("第一人称视角" if first_person_mode else "第三人称视角")

func _movement_axis() -> Vector2:
	return super._movement_axis() if _captured else Vector2.ZERO

func _sync_pointer() -> void:
	var dialog := is_instance_valid(_map_screen) and _map_screen.visible
	dialog = dialog or (is_instance_valid(_lan_panel) and _lan_panel.visible)
	var lock := _window_focused and not _menu.visible and not dialog and not _alt_pressed and not is_loading()
	if lock != _captured or (lock and Input.mouse_mode != _pointer_capture_mode()):
		_captured = lock
		_set_pointer_capture(lock)
	if not lock:
		_interact_requested = false
		_talk_requested = false
		jump_buffer = 0.0
		windup_left = 0.0
		jump_held = false
		_aiming = false

func _set_menu(open: bool) -> void:
	_menu.visible = open
	_sync_pointer()
	if open:
		_save_claimed_vehicle_states()
		_resume.grab_focus()
	else:
		_resume.release_focus()

func _physics_process(delta: float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	if _menu.visible and room.mode == Room.Mode.SOLO:
		return
	_notice_time = maxf(0.0, _notice_time - delta)
	_safe_time = maxf(0.0, _safe_time - delta)
	_pulse_cooldown = maxf(0.0, _pulse_cooldown - delta)
	_tick_firearm(delta)
	if _pulse_recharge_left > 0.0:
		_pulse_recharge_left = maxf(0.0, _pulse_recharge_left - delta)
		if _pulse_recharge_left <= 0.0:
			_pulse_charge = mini(_pulse_charge + 1, PULSE_CHARGE_MAX)
			_pulse_recharge_left = 2.6 if _pulse_charge < PULSE_CHARGE_MAX else 0.0
			if _pulse_charge == PULSE_CHARGE_MAX:
				_message("脉冲器已充满")
	if _interact_requested:
		_interact_requested = false
		_interact()
	if _talk_requested:
		_talk_requested = false
		var person := _available_citizen()
		if person:
			_talk_to_citizen(person)
	_step_vehicles(delta)
	_claimed_vehicle_save_left -= delta
	if _claimed_vehicle_save_left <= 0.0:
		_claimed_vehicle_save_left = 4.0
		_save_claimed_vehicle_states()
	var vehicle := _ridden_vehicle()
	if vehicle:
		player.position = vehicle.position
		if vehicle is Boat:
			_pose_boat_rider(character, vehicle, _passenger == null, delta)
		elif vehicle is Aircraft:
			_pose_plane_rider(character, vehicle, _passenger == null, delta)
		elif character.visible and vehicle is Car:
			_pose_car_rider(character, vehicle, _passenger == null, delta)
		_update_camera(delta)
	else:
		if _dialogue_panel.visible:
			player.velocity = Vector3.ZERO
			_update_camera(delta)
		else:
			_update_water_state()
			if swimming:
				_swim(delta)
			else:
				super._physics_process(delta)
	_process_fight(delta)
	for citizen in citizens:
		citizen.tick(delta, player.global_position)
	_crowd_refresh_left -= delta
	if _crowd_refresh_left <= 0.0:
		_crowd_refresh_left = 1.0
		_stream_citizens()
	traffic.step(delta)
	activities.step(self, delta)
	_advance_coastal_patrol()
	_advance_streetcar_errand()
	_advance_lighthouse_visit()
	_advance_mountain_outlook()
	_advance_air_mail()
	_advance_freight_delivery()
	_update_presence(delta)
	_update_engine_audio(delta)
	_update_feedback(delta)
	harbor.advance_environment(delta, player.global_position)
	_refresh_readout()

func _drive_axis(positive: Key, negative: Key) -> float:
	if not _captured:
		return 0.0
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func _ridden_vehicle() -> CharacterBody3D:
	return driving if driving else (boating if boating else (flying if flying else _passenger))

func _step_vehicles(delta: float) -> void:
	var throttle := _drive_axis(KEY_W, KEY_S)
	var steering := _drive_axis(KEY_A, KEY_D)
	var contextual := float(not _captured or Input.is_physical_key_pressed(KEY_SPACE))
	if flying:
		contextual = float(_captured and Input.is_physical_key_pressed(KEY_SPACE)) - \
			float(_captured and Input.is_physical_key_pressed(KEY_X))
	var control := Vector3(throttle, steering, contextual)
	if room.mode == Room.Mode.GUEST:
		if driving or boating or flying:
			room.report_pilot(control)
		for key: String in room.frames:
			var body := vehicle_named(key)
			if body == null:
				continue
			var frame: Array = room.frames[key]
			var gap := body.position.distance_to(frame[0])
			var blend := 1.0 if gap > 12 else 1.0 - exp(-delta * 16)
			body.position = body.position.lerp(frame[0], blend)
			body.rotation.y = lerp_angle(body.rotation.y, float(frame[1]), blend)
			body.speed = float(frame[2])
			if body is Boat:
				body.animate_wake(delta)
			elif body is Aircraft:
				var aircraft := body as Aircraft
				var previous_condition := aircraft.condition
				aircraft.apply_remote(frame)
				if absf(aircraft.condition - previous_condition) >= .5:
					_save_vehicle_condition(aircraft.condition, String(aircraft.name))
			elif frame.size() > 3:
				var condition := float(frame[3])
				if absf(_vehicle_condition(body) - condition) >= .5:
					body.set("condition", condition)
					_save_vehicle_condition(condition, String(body.name))
	else:
		for id: String in _fleet:
			var body: CharacterBody3D = _fleet[id]
			var driver := room.driver_of(id) if room.mode == Room.Mode.HOST else (1 if body in [driving, boating, flying] else 0)
			var axes := control if driver == 1 else (room.pilot_for(driver, Vector3.ZERO if body is Aircraft else Vector3(0,0,1)) if driver > 1 else (Vector3.ZERO if body is Aircraft else Vector3(0,0,1)))
			var previous_condition := _vehicle_condition(body)
			var previous_speed := absf(float(body.get("speed")))
			if body is Aircraft:
				body.fly(delta, axes.x, axes.y, axes.z > .5, axes.z < -.5)
			else:
				body.drive(delta, axes.x, axes.y, axes.z > .5)
			if body is Car and body == driving and previous_condition > body.condition:
				var impact_damage := mini(35, roundi((previous_speed - 6.0) * 1.8)) if previous_speed > 8.0 else 0
				if impact_damage > 0:
					_apply_player_injury(impact_damage, 1.35)
	var vehicle := _ridden_vehicle()
	if vehicle:
		_camera_hold = maxf(0.0, _camera_hold - delta)
		if not _passenger and _camera_hold <= 0.0 and absf(vehicle.speed) > 1.0:
			yaw = lerp_angle(yaw, vehicle.rotation.y, 1.0 - exp(-2.65 * delta))

func _pose_car_rider(avatar: RiggedAvatar, car: Car, driver: bool, delta: float) -> void:
	var seat := Car.DRIVER if driver else Car.PASSENGER
	var hands := Vector3(seat.x, .97, -.43) if driver else Vector3(seat.x, .79, -.19)
	_seat_avatar(avatar, car, seat, hands + Vector3.LEFT * .15, hands + Vector3.RIGHT * .15, delta)

func _pose_boat_rider(avatar: RiggedAvatar, vessel: Boat, driver: bool, delta: float) -> void:
	var left := Vector3(-.59,.79,.13) if driver else Vector3(.23,.66,.32)
	var right := Vector3(-.27,.79,.13) if driver else Vector3(.75,.46,.40)
	_seat_avatar(avatar, vessel, Boat.DRIVER if driver else Boat.PASSENGER, left, right, delta)

func _pose_plane_rider(avatar: RiggedAvatar, aircraft: Aircraft, driver: bool, delta: float) -> void:
	var seat := Aircraft.PILOT_SEAT if driver else Aircraft.PILOT_SEAT + Vector3(0.52, .02, .76)
	var left := Vector3(-.22, 1.43, -1.22) if driver else Vector3(.30, 1.37, -.40)
	var right := Vector3(.22, 1.43, -1.22) if driver else Vector3(.72, 1.37, -.40)
	_seat_avatar(avatar, aircraft, seat, left, right, delta)

func _seat_avatar(avatar: RiggedAvatar, vehicle: Node3D, seat: Vector3, left: Vector3, right: Vector3, delta: float) -> void:
	avatar.rotation.y = vehicle.rotation.y + PI
	avatar.animate(delta, 0.0, true)
	if not avatar.has_meta("harbor_seated_pelvis"):
		avatar.motion.seat_driver(vehicle.to_global(left), vehicle.to_global(right))
		var rig: Skeleton3D = avatar.motion.rig
		var hips := rig.to_global(rig.get_bone_global_pose(avatar.motion.pelvis).origin)
		avatar.set_meta("harbor_seated_pelvis", avatar.to_local(hips))
		var head := rig.to_global(rig.get_bone_global_pose(avatar.motion.head).origin)
		avatar.set_meta("harbor_seated_head", avatar.to_local(head))
	var offset: Vector3 = avatar.get_meta("harbor_seated_pelvis")
	avatar.global_position = vehicle.to_global(seat) - avatar.global_basis * offset
	if vehicle is Car:
		var head: Vector3 = avatar.get_meta("harbor_seated_head")
		var ceiling := vehicle.global_position.y + 1.14
		avatar.global_position.y -= maxf(0.0, avatar.to_global(head).y - ceiling)
	avatar.motion.seat_driver(vehicle.to_global(left), vehicle.to_global(right))

func _available_boat() -> Boat:
	var nearest: Boat
	var gap := INF
	for boat in boats:
		if absf(boat.speed) > 1.5 or (room.mode != Room.Mode.SOLO and not room.has_seat(String(boat.name))):
			continue
		var distance := player.position.distance_to(boat.position)
		if distance < 4.05 and distance < gap and (swimming or _dock_for(boat, player.position, 3.3).is_finite()):
			nearest = boat
			gap = distance
	return nearest

func _available_plane() -> Aircraft:
	if not is_instance_valid(plane) or not plane.can_board():
		return null
	if room.mode != Room.Mode.SOLO and not room.has_seat(String(plane.name)):
		return null
	return plane if Vector2(player.position.x - plane.position.x, player.position.z - plane.position.z).length() < 5.0 else null

func _dock_for(boat: Boat, walker := Vector3.INF, walking_reach := 0.0) -> Vector3:
	var nearest := 5.1
	var landing := Vector3.INF
	for row: Dictionary in World.Map.DOCKS.values():
		var distance: float = World.Map.xz(boat.position).distance_to(row.berth)
		if distance < nearest and (not walker.is_finite() or walker.distance_to(row.landing) < walking_reach):
			nearest = distance
			landing = row.landing
	for row: Dictionary in World.Map.MACRO_BOAT_SPOTS:
		var distance: float = World.Map.xz(boat.position).distance_to(row.point)
		if distance >= nearest:
			continue
		var shore: Vector2 = row.landing
		var shore_position := Vector3(shore.x, World.Map.ground(shore) + .06, shore.y)
		if walker.is_finite() and walker.distance_to(shore_position) >= walking_reach:
			continue
		nearest = distance
		landing = shore_position
	return landing

func _enter_boat(boat: Boat) -> void:
	boating = boat
	swimming = false
	player.velocity = Vector3.ZERO
	player.collision_layer = 0
	player.collision_mask = 0
	character.clear_combat_pose()
	for mark in contact_marks:
		mark.hide()
	yaw = boat.rotation.y
	pitch = .29
	_camera_hold = 0.0
	_message("驶向码头，减速停稳后可离艇")

func _enter_plane(aircraft: Aircraft) -> void:
	flying = aircraft
	swimming = false
	player.velocity = Vector3.ZERO
	player.collision_layer = 0
	player.collision_mask = 0
	character.clear_combat_pose()
	character.hide()
	for mark in contact_marks:
		mark.hide()
	yaw = aircraft.rotation.y
	pitch = .12
	_camera_hold = 0.0
	progress.remember("airfield")
	_message("W 加速，达到起飞速度后按空格爬升；X 下降，回到跑道减速后可离机")

func _leave_plane() -> void:
	if not flying.can_exit():
		_message("请降落在跑道并完全停稳后再离机")
		return
	var landing := flying.exit_position()
	flying = null
	character.position = Vector3.ZERO
	player.position = landing
	player.velocity = Vector3.ZERO
	player.collision_layer = 1
	player.collision_mask = 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER
	player.floor_snap_length = .2
	character.rotation.y = plane.rotation.y + PI
	character.visible = not _first_person_view

func _leave_boat() -> void:
	if absf(boating.speed) > 1.65:
		_message("减速停稳后再离艇")
		return
	var landing := _dock_for(boating)
	if not landing.is_finite():
		_message("驶近标有泊位的码头即可离艇")
		return
	boating = null
	character.position = Vector3.ZERO
	player.position = landing
	player.velocity = Vector3.ZERO
	player.collision_layer = 1
	player.collision_mask = 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER
	player.floor_snap_length = .2

func _available_car() -> Car:
	var best: Car
	var nearest := 3.15
	for car in cars:
		if room.mode != Room.Mode.SOLO and not room.has_seat(String(car.name)):
			continue
		var offset := car.position - player.position
		var local_offset := offset.rotated(Vector3.UP, -car.rotation.y)
		var gap := Vector2(maxf(0.0, absf(local_offset.x) - 0.69), maxf(0.0, absf(local_offset.z) - 1.73)).length()
		if gap < nearest and absf(offset.y) < 1.05:
			nearest = gap
			best = car
	if room.mode == Room.Mode.SOLO:
		var stopped := traffic.nearest_stopped_vehicle(player.position, nearest)
		if stopped and (best == null or stopped.position.distance_to(player.position) < nearest):
			best = stopped
	return best

func _cycle_car_class(car: Car) -> void:
	var title := car.cycle_class()
	if not String(car.name).begins_with("HarborTraffic") or progress.is_claimed_vehicle(String(car.name)):
		progress.remember_vehicle_class(String(car.name), car.class_id)
	_message("车型已调整：%s" % title)

func _available_citizen() -> Citizen:
	if swimming or _ridden_vehicle():
		return null
	var best: Citizen
	var nearest := 4.8
	for person in citizens:
		var offset := person.position - player.position
		var gap := Vector2(offset.x, offset.z).length()
		if gap < nearest and absf(offset.y) < 1.15:
			nearest = gap
			best = person
	return best

func _available_damaged_vehicle() -> CharacterBody3D:
	if swimming or _ridden_vehicle():
		return null
	var best: CharacterBody3D
	var nearest := 4.8
	for value: Variant in _fleet.values():
		var vehicle := value as CharacterBody3D
		if not is_instance_valid(vehicle) or _vehicle_condition(vehicle) >= 99.9:
			continue
		var offset := vehicle.position - player.position
		var gap := Vector2(offset.x, offset.z).length()
		if gap < nearest and absf(offset.y) < 2.2:
			nearest = gap
			best = vehicle
	return best

func _talk_to_citizen(person: Citizen) -> void:
	if person.name == "harbor_citizen_nico_flores":
		if progress.unlock_foot_trial():
			navigation.target = "neon_mile_dash"
			_update_route(World.Map.xz(player.position))
			_message("霓光站步行挑战已解锁 · 前往海岸起点准备冲刺")
		else:
			_message("挑战进度暂时无法保存")
		_open_dialogue(person)
		return
	if person.name == "harbor_citizen_felipe_navarro":
		if progress.freight_delivery == 0:
			if progress.set_freight_delivery(1):
				navigation.target = "port_azure_west_pier"
				_update_route(World.Map.xz(player.position))
				_message("碧湾港货运委托已接取 · 将货运单送到西栈桥")
			else:
				_message("委托记录暂时无法保存")
		elif progress.freight_delivery == 1:
			_message("货运单还没送到。前往碧湾港西栈桥入口完成交接。")
		else:
			_message("货运单已经送达，港口最近恢复了正常周转。")
		_open_dialogue(person)
		return
	if person.name == "harbor_citizen_asha_cole":
		if progress.air_mail == 0:
			if progress.set_air_mail(1):
				_message("海岸邮递委托已接取 · 驾驶水上飞机起飞并爬升至 80 米")
			else:
				_message("委托记录暂时无法保存")
		elif progress.air_mail == 1:
			_message("急件还在机库待命。请驾驶跑道上的水上飞机起飞，升至 80 米。")
		elif progress.air_mail == 2:
			_message("急件已装载 · 沿导航飞往海滨大道邮亭。")
		else:
			_message("急件准时送达了。感谢你帮北湾航线恢复邮递。")
		_open_dialogue(person)
		return
	if person.name == "harbor_citizen_mark_bell":
		if progress.mountain_outlook == 0:
			if progress.set_mountain_outlook(1):
				navigation.target = "north_lookout"
				_update_route(World.Map.xz(player.position))
				_message("山脊远眺委托已接取 · 沿木岭步道前往观景台")
			else:
				_message("委托记录暂时无法保存")
		elif progress.mountain_outlook == 1:
			_message("沿山脚的木岭步道一直向北，抵达山脊观景台即可完成委托。")
		else:
			_message("天气晴朗时，站在山脊能看到整座港城和近海岛。")
		_open_dialogue(person)
		return
	if person.name == "harbor_citizen_plaza" and progress.coastal_patrol == 0:
		if progress.set_coastal_patrol(1):
			navigation.target = "port_azure"
			_message("接下港口巡查 · 前往碧湾货运港调查")
			_open_dialogue(person)
			return
		_message("委托记录暂时无法保存")
		_open_dialogue(person)
		return
	if person.name == "harbor_citizen_02":
		if progress.streetcar_errand == 0:
			if progress.set_streetcar_errand(1):
				navigation.target = "neon_streetcar_stop"
				_update_route(World.Map.xz(player.position))
				_message("接下旧电车站委托 · 前往霓光站查看新站棚")
			else:
				_message("委托记录暂时无法保存")
			_open_dialogue(person)
			return
		if progress.streetcar_errand == 1:
			_message("请沿主城北路前往霓光站，确认站棚和轨道已经修好。")
			_open_dialogue(person)
			return
	if person.name == "harbor_citizen_05":
		if progress.lighthouse_visit == 0:
			if progress.set_lighthouse_visit(1):
				navigation.target = "island_light"
				_update_route(World.Map.xz(player.position))
				_message("莫妮卡的托付 · 前往听潮灯塔查看旋转信标")
			else:
				_message("委托记录暂时无法保存")
			_open_dialogue(person)
			return
		if progress.lighthouse_visit == 1:
			_message("请到海岛山顶的听潮灯塔，近距离确认信标正在工作。")
			_open_dialogue(person)
			return
	_open_dialogue(person)

func _open_dialogue(person: Citizen) -> void:
	_dialogue_person = person
	_dialogue_line_index = 0
	character.clear_combat_pose()
	_dialogue_title.text = person.display_name
	_dialogue_text.text = person.dialogue[0] if not person.dialogue.is_empty() else "欢迎来到潮汐港。"
	_dialogue_panel.show()
	_dialogue_hint.text = "F 继续对话    Esc 结束交谈"
	var direction := person.global_position - player.global_position
	if Vector2(direction.x, direction.z).length_squared() > .01:
		yaw = atan2(direction.x, direction.z)
		character.rotation.y = yaw
		_camera_hold = 0.0

func _advance_dialogue() -> void:
	if not is_instance_valid(_dialogue_person):
		_close_dialogue()
		return
	_dialogue_line_index += 1
	if _dialogue_line_index >= _dialogue_person.dialogue.size():
		_close_dialogue()
		return
	_dialogue_text.text = _dialogue_person.dialogue[_dialogue_line_index]

func _close_dialogue() -> void:
	_dialogue_panel.hide()
	_dialogue_person = null
	_dialogue_line_index = 0

func _advance_coastal_patrol() -> void:
	if progress.coastal_patrol == 1 and progress.landmarks.has("port_azure"):
		if progress.set_coastal_patrol(2):
			navigation.target = "island_light"
			_message("货运港巡查完成 · 接着前往听潮灯塔")
	elif progress.coastal_patrol == 2 and progress.landmarks.has("island_light"):
		if progress.set_coastal_patrol(3):
			navigation.target = ""
			var inventory := SpaceInventory.new(profile_path)
			var earned := progress.grant_credits(120)
			if inventory.award_once("harbor_coastal_patrol", {SpaceInventory.PAVILION: 1}):
				_message("海湾巡查完成 · 获得观景亭，可放入我的空间%s" % (" · 港币 +120" if earned else ""))
			else:
				_message("海湾巡查完成%s" % (" · 港币 +120" if earned else ""))
			_update_route(World.Map.xz(player.position))

func _advance_streetcar_errand() -> void:
	if progress.streetcar_errand != 1 or not progress.landmarks.has("neon_streetcar_stop"):
		return
	if not progress.set_streetcar_errand(2):
		return
	if navigation.target == "neon_streetcar_stop":
		navigation.target = ""
	_update_route(World.Map.xz(player.position))
	var earned := progress.grant_credits(90)
	_message("霓光站勘察完成 · 新站棚与轨道已经开放%s" % (" · 港币 +90" if earned else ""))

func _advance_lighthouse_visit() -> void:
	if progress.lighthouse_visit != 1 or not progress.landmarks.has("island_light"):
		return
	if not progress.set_lighthouse_visit(2):
		return
	if navigation.target == "island_light":
		navigation.target = ""
	_update_route(World.Map.xz(player.position))
	var earned := progress.grant_credits(150)
	_message("灯塔信标巡查完成 · 听潮灯塔已记录到航海图%s" % (" · 港币 +150" if earned else ""))

func _advance_mountain_outlook() -> void:
	if progress.mountain_outlook != 1 or _ridden_vehicle() or swimming:
		return
	if World.Map.xz(player.position).distance_to(World.Map.LANDMARKS.north_lookout.point) > 10.0:
		return
	if not progress.set_mountain_outlook(2):
		return
	if navigation.target == "north_lookout":
		navigation.target = ""
	_update_route(World.Map.xz(player.position))
	var inventory := SpaceInventory.new(profile_path)
	var earned := progress.grant_credits(130)
	if inventory.award_once("harbor_mountain_outlook", {SpaceInventory.PAVILION: 1}):
		_message("山脊远眺完成 · 获得观景亭，可放入我的空间%s" % (" · 港币 +130" if earned else ""))
	else:
		_message("山脊远眺完成 · 港城全景已记录%s" % (" · 港币 +130" if earned else ""))

func _advance_air_mail() -> void:
	if progress.air_mail == 1:
		if not flying or not flying.airborne or flying.altitude() < 80.0:
			return
		if progress.set_air_mail(2):
			navigation.target = "ocean_drive_pier"
			_update_route(World.Map.xz(player.position))
			_message("已爬升至 80 米 · 急件装载完成，飞往海滨大道")
		return
	if progress.air_mail != 2 or not flying or not flying.airborne:
		return
	var delivery: Dictionary = World.Map.LANDMARKS.ocean_drive_pier
	if World.Map.xz(flying.position).distance_to(delivery.point) > 12.0:
		return
	if not progress.set_air_mail(3):
		return
	if navigation.target == "ocean_drive_pier":
		navigation.target = ""
	_update_route(World.Map.xz(player.position))
	var inventory := SpaceInventory.new(profile_path)
	var earned := progress.grant_credits(200)
	if inventory.award_once("harbor_air_mail", {SpaceInventory.LAMP: 1}):
		_message("海岸邮递完成 · 获得%s，可放入我的空间%s" % [SpaceInventory.ITEMS[SpaceInventory.LAMP].title, " · 港币 +200" if earned else ""])
	else:
		_message("海岸邮递完成 · 急件已送达海滨大道%s" % (" · 港币 +200" if earned else ""))

func _advance_freight_delivery() -> void:
	if progress.freight_delivery != 1 or swimming or boating or (flying and flying.airborne):
		return
	var destination: Dictionary = World.Map.LANDMARKS.port_azure_west_pier
	if World.Map.xz(player.position).distance_to(destination.point) > 8.0:
		return
	if not progress.set_freight_delivery(2):
		return
	if navigation.target == "port_azure_west_pier":
		navigation.target = ""
	_update_route(World.Map.xz(player.position))
	var earned := progress.grant_credits(180)
	_message("碧湾港货运单已交付%s" % (" · 港币 +180" if earned else ""))

func _coastal_patrol_status() -> String:
	match progress.coastal_patrol:
		0:
			return "港口巡查 · 与码头广场的小唐交谈"
		1:
			return "港口巡查 · 前往碧湾货运港"
		2:
			return "港口巡查 · 前往听潮灯塔"
	return ""

func _mission_status() -> String:
	var status := ""
	if progress.freight_delivery == 1:
		status = "碧湾港货运 · 将货运单送到西栈桥"
	elif progress.air_mail == 1:
		status = "海岸邮递 · 驾驶水上飞机爬升至 80 米"
	elif progress.air_mail == 2:
		status = "海岸邮递 · 携急件飞往海滨大道"
	elif progress.streetcar_errand == 1:
		status = "旧电车站委托 · 前往霓光站查看新站棚"
	elif progress.lighthouse_visit == 1:
		status = "莫妮卡的托付 · 前往听潮灯塔查看信标"
	elif progress.mountain_outlook == 1:
		status = "山脊远眺 · 沿木岭步道前往观景台"
	elif progress.coastal_patrol < 3:
		status = _coastal_patrol_status()
	elif progress.streetcar_errand == 0:
		status = "霓光站委托 · 与维多利亚交谈"
	elif progress.lighthouse_visit == 0:
		status = "灯塔巡查 · 与莫妮卡交谈"

	var site := navigation.destination()
	if site.is_empty():
		return status
	var delta: Vector2 = site.point - World.Map.xz(player.position)
	var bearing := roundi(rad_to_deg(atan2(delta.x, -delta.y))) % 360
	if bearing < 0:
		bearing += 360
	var guidance := "%s\n%.0f 米 · 方位 %03d°" % [site.title, delta.length(), bearing]
	return (status + "\n" if not status.is_empty() else "导航 · ") + guidance

func _interact() -> void:
	if _hotel_transition:
		return
	if room.mode in [Room.Mode.HOST, Room.Mode.GUEST]:
		var candidate := _ridden_vehicle()
		if not candidate:
			candidate = _available_plane()
		if not candidate:
			candidate = _available_boat()
		if not candidate and not swimming:
			candidate = _available_car()
		if candidate:
			room.interact(String(candidate.name))
		return
	if not _inside_room_id.is_empty():
		if _near_room_door():
			_leave_building_room()
		else:
			_message("走到入口按 E 离开室内")
		return
	var room_entry := _available_room_entry()
	if not room_entry.is_empty():
		_enter_building_room(room_entry)
		return
	if _inside_hotel:
		if _near_hotel_door():
			_leave_hotel()
		else:
			_message("走到酒店正门按 E 离开")
		return
	if _near_hotel_door():
		_enter_hotel()
		return
	if boating:
		_leave_boat()
		return
	if flying:
		_leave_plane()
		return
	if driving:
		if absf(driving.speed) > 2.0:
			_message("停车后再下车")
			return
		var landing := _exit_landing(driving)
		if not landing.is_finite():
			_message("车门旁空间不足，请换个位置停车")
			return
		player.position = landing
		player.velocity = Vector3.ZERO
		player.collision_layer = 1
		player.collision_mask = 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER
		character.rotation.y = driving.rotation.y + PI
		character.visible = not _first_person_view
		_save_claimed_vehicle_states()
		driving = null
		return
	var boat := _available_boat()
	var aircraft := _available_plane()
	if aircraft:
		_enter_plane(aircraft)
		return
	if boat:
		_enter_boat(boat)
		return
	if swimming:
		return
	var car := _available_car()
	if car and _route_clear(player.position + Vector3.UP * 0.85,
			car.position + Vector3.UP * 0.85, [player.get_rid(), car.get_rid()]):
		if String(car.name).begins_with("HarborTraffic"):
			if room.mode != Room.Mode.SOLO or not traffic.release_vehicle(car):
				return
			var id := String(car.name)
			var saved := progress.claim_vehicle(id, car.position, car.rotation.y)
			car.enable_damage_fx()
			cars.append(car)
			_fleet[id] = car
			car.integrity_changed.connect(_save_vehicle_condition.bind(id))
			progress.remember_vehicle_class(id, car.class_id)
			progress.remember_vehicle_condition(id, car.condition)
			_message("已接管红灯前停稳的车辆" if saved else "已接管车辆，但档案暂时无法保存")
		driving = car
		cosmetic_earned.emit("cargo")
		if SpaceInventory.new(profile_path).award_once("harbor_first_drive", {SpaceInventory.TOURING: 1}):
			_message("获得潮汐港旅行车 · 可在我的空间驾驶")
		player.velocity = Vector3.ZERO
		player.collision_layer = 0
		player.collision_mask = 0
		character.clear_combat_pose()
		character.hide()
		for mark in contact_marks:
			mark.hide()
		yaw = driving.rotation.y
		pitch = 0.30
		_camera_hold = 0.0
		return

func _request_vehicle_repair(id: String) -> void:
	if room.mode == Room.Mode.SOLO:
		_message(repair_vehicle(1, id))
	else:
		room.request_vehicle_repair(id)

func repair_vehicle(peer: int, id: String) -> String:
	var vehicle := vehicle_named(id)
	if not is_instance_valid(vehicle) or not vehicle.has_method("repair"):
		return "找不到需要维修的载具"
	if room.mode in [Room.Mode.HOST, Room.Mode.GUEST]:
		var assigned := room.assignment(peer)
		if not assigned.is_empty():
			return "请先下车，再靠近载具按 G 维修"
	var at := player.position
	var in_water := swimming
	if peer != 1:
		var state: Array = room.positions.get(peer, [])
		if state.is_empty():
			return "无法确认维修者位置"
		at = state[0]
		in_water = bool(state[2]) if state.size() > 2 else false
	if in_water:
		return "请先上岸再维修载具"
	if Vector2(at.x - vehicle.position.x, at.z - vehicle.position.z).length() > 4.8 or absf(at.y - vehicle.position.y) > 2.2:
		return "请下车并靠近需要维修的载具"
	if absf(vehicle.speed) > 1.5:
		return "停稳后才能维修"
	if float(vehicle.get("condition")) >= 99.9:
		return "载具状态良好，无需维修"
	var service_price := ceili((100.0 - clampf(float(vehicle.get("condition")), 0.0, 100.0)) * 1.25)
	if room.mode == Room.Mode.SOLO:
		if progress.credits < service_price:
			return "维修需要港币 %d · 当前余额 %d" % [service_price, progress.credits]
		if not progress.spend_credits(service_price):
			return "港币余额保存失败，载具未维修"
	vehicle.call("repair")
	return "载具维修完成 · 性能已恢复%s" % (" · 港币 -%d" % service_price if room.mode == Room.Mode.SOLO else "")

func _vehicle_condition(vehicle: CharacterBody3D) -> float:
	return float(vehicle.get("condition")) if vehicle and vehicle.get("condition") != null else 100.0

func _exit_landing(car: Car) -> Vector3:
	var space := harbor.get_world_3d().direct_space_state
	var excluded: Array[RID] = [player.get_rid(), car.get_rid()]
	var check := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.92
	check.shape = capsule
	check.exclude = excluded
	check.collision_mask = 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER
	for local in [Vector3(-1.70, 0, 0), Vector3(1.70, 0, 0), Vector3(0, 0, 3.25)]:
		var candidate: Vector3 = car.global_transform * local
		var ray := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 1.6, candidate - Vector3.UP * 1.2, 1, excluded)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.70 or hit.position.y < World.WATER_LEVEL - 0.35:
			continue
		var landing: Vector3 = hit.position + Vector3.UP * 0.06
		check.transform = Transform3D(Basis.IDENTITY, landing + Vector3.UP * 1.0)
		if space.intersect_shape(check, 1).is_empty() and _route_clear(car.position + Vector3.UP,
				landing + Vector3.UP, excluded):
			return landing
	return Vector3.INF

func _update_water_state() -> void:
	var depth := World.Map.depth(World.Map.xz(player.position))
	var afloat := player.position.y <= World.WATER_LEVEL + 0.12 and depth > SWIM_WALK_DEPTH - (0.19 if swimming else 0.0)
	if afloat == swimming:
		return
	swimming = afloat
	if swimming:
		cosmetic_earned.emit("oval_teal")
	player.floor_snap_length = 0.0 if swimming else 0.20
	if swimming:
		jump_buffer = 0.0
		edge_grace = 0.0
		windup_left = 0.0
		character.clear_combat_pose()
		for mark in contact_marks:
			mark.hide()

func _swim(delta: float) -> void:
	var direction := _movement_direction(_movement_axis(), delta)
	var ahead := World.Map.ground(World.Map.xz(player.position + direction * .72)) + .12
	var surface := clampf(ahead, World.WATER_LEVEL - 0.98, World.WATER_LEVEL - 0.19)
	var drift := Vector2(player.velocity.x, player.velocity.z).move_toward(Vector2(direction.x, direction.z) * 3.25, delta * 11.0)
	player.velocity = Vector3(drift.x, clampf((surface - player.position.y) * 9.0, -3.6, 4.2), drift.y)
	player.move_and_slide()
	if drift.length_squared() > 0.016:
		character.rotation.y = lerp_angle(character.rotation.y, atan2(drift.x, drift.y), 1.0 - exp(-12.0 * delta))
	character.animate_swim(delta, drift.length(), World.Map.depth(World.Map.xz(player.position)))
	stamina = minf(100, stamina + 14.0 * delta)
	stamina_bar.value = stamina
	_update_camera(delta)

func _fire_weapon() -> void:
	if _ridden_vehicle() or swimming or _dialogue_panel.visible or _firearm_reload_left > 0.0:
		return
	if _firearm_cooldown > 0.0:
		return
	if _firearm_rounds <= 0:
		_message("弹匣已空 · 按 R 换弹")
		return
	_firearm_rounds -= 1
	_firearm_cooldown = 0.13
	_firearm_flash_left = 0.075
	if is_instance_valid(_hand_firearm):
		_hand_firearm.set_flash(true)
		_hand_firearm.set_cycle(1.0)
	if is_instance_valid(_view_firearm):
		_view_firearm.set_flash(true)
		_view_firearm.set_cycle(1.0)
	FirstPersonArms.set_trigger_pressure(_view_arms, 1.0)
	_update_weapon_readout()
	var screen_center := get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(screen_center)
	var direction := camera.project_ray_normal(screen_center).normalized()
	var destination := origin + direction * GUN_RANGE
	var excluded: Array[RID] = [player.get_rid()]
	var mask := 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER
	var query := PhysicsRayQueryParameters3D.create(origin, destination, mask, excluded)
	var hit := harbor.get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = hit.position if not hit.is_empty() else destination
	_spawn_bullet_tracer(_muzzle_position(), point)
	var target: Rival = hit.get("collider") as Rival if not hit.is_empty() else null
	if target and target.take_hit(GUN_DAMAGE, direction):
		_safe_time = 4.0
		_show_impact(point, "−%d" % GUN_DAMAGE, GOLD)
		_message("命中 %s · %d / %d" % [target.display_name, target.health, Rival.MAX_HEALTH])

func _muzzle_position() -> Vector3:
	var weapon := _view_firearm if _first_person_view and is_instance_valid(_view_firearm) else _hand_firearm
	if not is_instance_valid(weapon):
		return camera.global_position
	var muzzle := weapon.get_node_or_null("Muzzle") as Node3D
	return muzzle.global_position if muzzle else weapon.global_position

func _spawn_bullet_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.08:
		return
	if _tracer_material == null:
		_tracer_material = StandardMaterial3D.new()
		_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_material.albedo_color = Color("ffd596")
		_tracer_material.emission_enabled = true
		_tracer_material.emission = Color("ffad48")
		_tracer_material.emission_energy_multiplier = 2.2
	var beam := CylinderMesh.new()
	beam.top_radius = 0.003
	beam.bottom_radius = 0.012
	beam.height = 1.0
	beam.radial_segments = 6
	var tracer := MeshInstance3D.new()
	tracer.name = "HarborBulletTracer"
	tracer.mesh = beam
	tracer.material_override = _tracer_material
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	harbor.add_child(tracer)
	var direction := (to - from).normalized()
	tracer.global_transform = Transform3D(Basis(Vector3.UP, direction), from.lerp(to, 0.5)).scaled_local(Vector3(1.0, length, 1.0))
	get_tree().create_timer(0.055).timeout.connect(tracer.queue_free)

func _reload_firearm() -> void:
	if _ridden_vehicle() or swimming or _firearm_reload_left > 0.0:
		return
	if _firearm_rounds >= GUN_MAGAZINE_SIZE or _firearm_reserve <= 0:
		_message("弹药充足" if _firearm_rounds >= GUN_MAGAZINE_SIZE else "备用弹药已用完")
		return
	_firearm_reload_left = GUN_RELOAD_SECONDS
	_aiming = false
	_update_weapon_readout()
	_message("正在更换弹匣")

func _tick_firearm(delta: float) -> void:
	_firearm_cooldown = maxf(0.0, _firearm_cooldown - delta)
	if _firearm_flash_left > 0.0:
		_firearm_flash_left = maxf(0.0, _firearm_flash_left - delta)
	for weapon: WeaponModel in [_hand_firearm, _view_firearm]:
		if is_instance_valid(weapon):
			weapon.set_flash(_firearm_flash_left > 0.0)
			weapon.set_cycle(_firearm_flash_left / 0.075)
	if _firearm_reload_left <= 0.0:
		return
	_firearm_reload_left = maxf(0.0, _firearm_reload_left - delta)
	if _firearm_reload_left == 0.0:
		var needed := GUN_MAGAZINE_SIZE - _firearm_rounds
		var loaded := mini(needed, _firearm_reserve)
		_firearm_rounds += loaded
		_firearm_reserve -= loaded
		_update_weapon_readout()
		_message("换弹完成 · %d / %d" % [_firearm_rounds, _firearm_reserve])

func _update_weapon_readout() -> void:
	if not is_instance_valid(_weapon_readout):
		return
	var state := " · 换弹中" if _firearm_reload_left > 0.0 else ""
	_weapon_readout.text = "卡宾枪  %02d / %03d%s" % [_firearm_rounds, _firearm_reserve, state]
	_weapon_readout.visible = not _ridden_vehicle() and not swimming

func _process_fight(delta: float) -> void:
	if _dialogue_panel.visible:
		return
	for rival in rivals:
		if rival.tick(delta, player, not _ridden_vehicle() and not swimming):
			_apply_player_injury(15.0, 4.0)
			if health <= 0.0:
				break

func _fire_pulse() -> void:
	if _ridden_vehicle() or swimming:
		_message("请先下车并站在岸上使用脉冲器")
		return
	if _pulse_cooldown > 0.0:
		return
	if _pulse_charge <= 0:
		_message("脉冲能量耗尽 · 正在自动恢复")
		return
	_pulse_charge -= 1
	_pulse_cooldown = 0.24
	if _pulse_recharge_left <= 0.0:
		_pulse_recharge_left = 2.6
	var screen_center := get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(screen_center)
	var direction := camera.project_ray_normal(screen_center).normalized()
	var assisted := _pulse_assist_target(origin, direction)
	if assisted:
		var aim_point := assisted.global_position + Vector3.UP * 1.04
		var target_velocity := assisted.velocity
		target_velocity.y = 0.0
		aim_point += target_velocity * minf(origin.distance_to(aim_point) / PULSE_SPEED, 0.42)
		direction = (aim_point - origin).normalized()
	var projectile := Pulse.new()
	projectile.rival_hit.connect(_on_pulse_rival_hit)
	harbor.add_child(projectile)
	projectile.launch(player, origin, direction)

func _pulse_assist_target(origin: Vector3, direction: Vector3) -> Rival:
	var best: Rival
	var best_alignment := 0.975
	for rival in rivals:
		if rival.health <= 0:
			continue
		var target_point := rival.global_position + Vector3.UP * 1.04
		var offset := target_point - origin
		var distance := offset.length()
		if distance > 38.0:
			continue
		var alignment := direction.dot(offset.normalized())
		if alignment <= best_alignment:
			continue
		if not _route_clear(origin, target_point, [player.get_rid(), rival.get_rid()]):
			continue
		best_alignment = alignment
		best = rival
	return best

func _on_pulse_rival_hit(target: Rival, point: Vector3) -> void:
	if is_instance_valid(target):
		_show_impact(point, "脉冲命中", MINT)

func _honk() -> void:
	if not driving:
		return
	_horn_audio.global_position = driving.global_position + Vector3.UP * 0.62
	_horn_audio.play()
	var startled := 0
	for person in citizens:
		if Vector2(person.position.x - driving.position.x, person.position.z - driving.position.z).length() <= 17.0:
			person.react_to_horn(driving.position)
			startled += 1
	_message("车辆鸣笛 · 附近 %d 位居民受惊" % startled if startled > 0 else "车辆鸣笛")

func _route_clear(from: Vector3, to: Vector3, excluded: Array[RID]) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | Car.BODY_LAYER | Aircraft.BODY_LAYER, excluded)
	return harbor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _setup_room() -> void:
	room = Room.new()
	room.name = "TideharborRoom"
	add_child(room)
	room.setup(self, profile_path, character_data)
	_lan_panel = RoomPanel.new()
	add_child(_lan_panel)
	_lan_panel.setup(self, room)
	room.changed.connect(_update_room)
	room.disembarked.connect(_room_landing)
	room.driver_stopped.connect(func(peer: int): activities.stop(self, peer))
	room.activity_received.connect(func(kind: String, values: Dictionary): activities.read(self, kind, values))
	room.notice.connect(func(caption: String):
		_lan_panel.show_status(caption)
		_message(caption))

func show_room(open: bool) -> void:
	_lan_panel.visible = open
	_sync_pointer()

func receive_room_activity(peer: int, kind: String, id: String) -> void:
	activities.receive(self, peer, kind, id)

func vehicle_named(id: String) -> CharacterBody3D:
	return _fleet.get(id)

func vehicle_landing(vehicle: CharacterBody3D) -> Vector3:
	if absf(vehicle.speed) > 1.5:
		return Vector3.INF
	if vehicle is Aircraft:
		return vehicle.exit_position() if vehicle.can_exit() else Vector3.INF
	return _dock_for(vehicle) if vehicle is Boat else _exit_landing(vehicle)

func _room_landing(at: Vector3) -> void:
	boating = null
	driving = null
	flying = null
	_passenger = null
	swimming = false
	character.position = Vector3.ZERO
	character.visible = not _first_person_view
	player.position = at
	player.velocity = Vector3.ZERO
	player.floor_snap_length = .2
	player.collision_layer = 1
	player.collision_mask = 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER

func _update_room() -> void:
	_lan_panel.refresh(room)
	for car in cars:
		car.show_occupants(room.seats.has(String(car.name)))
	for id: int in _visitors.keys():
		if not room.members.has(id):
			_visitors[id].queue_free()
			_visitors.erase(id)
	if room.mode not in [Room.Mode.HOST, Room.Mode.GUEST]:
		if room.mode == Room.Mode.SOLO:
			activities.local_run.clear()
			activities.running.clear()
		return
	var occupied := room.assignment(room.local_peer())
	if occupied.is_empty():
		if _ridden_vehicle():
			_room_landing(World.Map.safe_position(World.Map.nearest_safe(player.position, _ridden_vehicle() is Boat)))
		return
	var vehicle := vehicle_named(occupied.vehicle)
	character.visible = not _first_person_view
	if _ridden_vehicle() == vehicle and is_instance_valid(_passenger) == (not occupied.driver):
		return
	driving = vehicle if occupied.driver and vehicle is Car else null
	boating = vehicle if occupied.driver and vehicle is Boat else null
	flying = vehicle if occupied.driver and vehicle is Aircraft else null
	_passenger = vehicle if not occupied.driver else null
	player.position = vehicle.position
	player.velocity = Vector3.ZERO
	player.collision_layer = 0
	player.collision_mask = 0
	swimming = false
	character.clear_combat_pose()
	for mark in contact_marks:
		mark.hide()
	yaw = vehicle.rotation.y
	if _passenger:
		_message("已坐入副座")
	elif boating:
		_message("已接掌船舵")
	elif flying:
		_message("已坐入飞行座舱")
	elif driving:
		cosmetic_earned.emit("cargo")
		if SpaceInventory.new(profile_path).award_once("harbor_first_drive", {SpaceInventory.TOURING: 1}):
			_message("获得潮汐港旅行车 · 可在我的空间驾驶")

func _update_presence(delta: float) -> void:
	if room.mode not in [Room.Mode.HOST, Room.Mode.GUEST]:
		return
	_presence_left -= delta
	if _presence_left <= 0.0:
		_presence_left = .066
		var snapshot := {}
		if room.mode == Room.Mode.HOST:
			for id: String in _fleet:
				var vehicle: CharacterBody3D = _fleet[id]
				if vehicle is Aircraft:
					snapshot[id] = [vehicle.position, vehicle.rotation.y, vehicle.speed, vehicle.airborne,
						vehicle.flight_pitch, vehicle.bank, vehicle.vertical_speed, vehicle.condition]
				else:
					snapshot[id] = [vehicle.position, vehicle.rotation.y, vehicle.speed, float(vehicle.get("condition"))]
		room.presence(player.position, character.rotation.y, swimming, snapshot)
	for id: int in room.members:
		if id == room.local_peer():
			continue
		var state: Array = room.positions.get(id, [])
		if state.is_empty():
			continue
		var occupied := room.assignment(id)
		var vehicle := vehicle_named(occupied.get("vehicle", ""))
		if not _visitors.has(id):
			var guest := _spawn_avatar(harbor, room.members[id].appearance, 0.0)
			guest.position = state[0]
			var tag := Label3D.new()
			tag.text = room.members[id].appearance.name
			tag.position.y = 2.27
			tag.pixel_size = .0035
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.visibility_range_end = 36
			guest.add_child(tag)
			_visitors[id] = guest
		var avatar := _visitors[id]
		if vehicle is Boat:
			_pose_boat_rider(avatar, vehicle, occupied.driver, delta)
		elif vehicle is Aircraft:
			_pose_plane_rider(avatar, vehicle, occupied.driver, delta)
		elif vehicle is Car:
			_pose_car_rider(avatar, vehicle, occupied.driver, delta)
		elif not vehicle:
			var at: Vector3 = state[0]
			var gap := avatar.position.distance_to(at)
			var factor := 1.0 if gap > 10 else 1.0 - exp(-delta * 14)
			avatar.position = avatar.position.lerp(at, factor)
			avatar.rotation.y = lerp_angle(avatar.rotation.y, float(state[1]), factor)
			if state[2]:
				avatar.animate_swim(delta, minf(gap * 8, 3.25), World.Map.depth(World.Map.xz(at)))
			else:
				avatar.animate(delta, minf(gap * 8, 7), true)

func _recover_player() -> void:
	progress.set_player_health(100.0)
	health = progress.player_health
	stamina = 100.0
	sprint_exhausted = false
	player.position = World.SPAWN + Vector3.UP * 0.2
	player.velocity = Vector3.ZERO
	character.clear_combat_pose()
	_message("你已在海滨街道休整")

func _recover_from_stuck() -> void:
	if room.mode != Room.Mode.SOLO:
		_message("脱困功能目前仅在单人模式可用")
		return
	if _passenger:
		_message("请先离开副座，再使用脱困")
		return
	if flying:
		_message("飞行器失控时会自动返回安全跑道")
		return
	if driving:
		_recover_car(driving)
		return
	if boating:
		_recover_boat(boating)
		return
	if _inside_hotel:
		_inside_hotel = false
		harbor.set_hotel_door_open(false)
	var safe := World.Map.safe_position(World.Map.nearest_safe(player.position))
	_room_landing(safe)
	_message("已返回最近安全地点")

func _recover_car(car: Car) -> void:
	var candidate := _nearest_clear_road(car)
	if candidate.is_empty():
		_message("附近没有安全路段，无法脱困")
		return
	car.position = candidate.position
	car.rotation.y = candidate.yaw
	car.velocity = Vector3.ZERO
	car.speed = 0.0
	car.restart_after_recovery()
	yaw = car.rotation.y
	_save_claimed_vehicle_states()
	_message("车辆已移至最近可行驶路段")

func _nearest_clear_road(car: Car) -> Dictionary:
	var source := World.Map.xz(car.global_position)
	var best := {}
	var best_score := INF
	var space := harbor.get_world_3d().direct_space_state
	var collision := car.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or collision.shape == null:
		return best
	for edge: Array in World.Map.ROADS:
		var a: Vector2 = World.Map.JUNCTIONS[edge[0]]
		var b: Vector2 = World.Map.JUNCTIONS[edge[1]]
		var segment := b - a
		if segment.length_squared() < 0.01:
			continue
		var direction := segment.normalized()
		var center := Geometry2D.get_closest_point_to_segment(source, a, b)
		var shoulder := minf(1.65, maxf(0.0, float(edge[2]) * 0.5 - 2.25))
		var side := Vector2(-direction.y, direction.x)
		var forward_yaw := atan2(-direction.x, -direction.y)
		var reverse_yaw := wrapf(forward_yaw + PI, -PI, PI)
		var heading := forward_yaw if absf(wrapf(forward_yaw - car.rotation.y, -PI, PI)) \
			<= absf(wrapf(reverse_yaw - car.rotation.y, -PI, PI)) else reverse_yaw
		var offsets: Array[float] = [0.0, shoulder, -shoulder]
		for offset in offsets:
			var point := center + side * offset
			var distance := source.distance_to(point)
			if distance > 72.0:
				continue
			var ground_height := World.Map.road_height(point)
			if absf(car.position.y - ground_height) > 16.0:
				continue
			var score := distance + absf(car.position.y - ground_height) * 0.12 + absf(offset) * 0.16
			if score >= best_score:
				continue
			var root := Vector3(point.x, ground_height + 0.025, point.y)
			var check := PhysicsShapeQueryParameters3D.new()
			check.shape = collision.shape
			check.transform = Transform3D(Basis(Vector3.UP, heading), root + Vector3.UP * 0.77)
			check.exclude = [car.get_rid(), player.get_rid()]
			check.collision_mask = 1 | Car.BODY_LAYER | World.DRIVING_LIMIT
			check.margin = 0.04
			if not space.intersect_shape(check, 1).is_empty():
				continue
			best_score = score
			best = {"position":root, "yaw":heading}
	return best

func _recover_boat(boat: Boat) -> void:
	var picked: Dictionary = World.Map.DOCKS.harbor
	var best_distance := INF
	for id: String in World.Map.DOCKS:
		var dock: Dictionary = World.Map.DOCKS[id]
		var distance: float = World.Map.xz(boat.position).distance_squared_to(dock.berth)
		if distance < best_distance:
			best_distance = distance
			picked = dock
	boat.position = Vector3(picked.berth.x, World.WATER_LEVEL + Boat.WATERLINE, picked.berth.y)
	boat.rotation.y = picked.heading
	boat.velocity = Vector3.ZERO
	boat.speed = 0.0
	yaw = boat.rotation.y
	_message("快艇已返回最近泊位")

func _near_hotel_door() -> bool:
	if _inside_hotel:
		return Vector2(player.position.x - 27.0, player.position.z + 109.0).length() <= 6.0
	if room.mode != Room.Mode.SOLO or _ridden_vehicle() or swimming:
		return false
	return Vector2(player.position.x - 27.0, player.position.z + 105.0).length() <= 4.0

func _available_room_entry() -> Dictionary:
	if room.mode != Room.Mode.SOLO or not _inside_room_id.is_empty() or _ridden_vehicle() or swimming:
		return {}
	var best: Dictionary = {}
	var distance := 4.6
	for entry: Dictionary in harbor.room_entries:
		var outside: Vector3 = entry.outside
		var gap := Vector2(player.position.x - outside.x, player.position.z - outside.z).length()
		if gap < distance and absf(player.position.y - outside.y) < 2.3:
			distance = gap
			best = entry
	return best

func _room_entry_by_id(id: String) -> Dictionary:
	for entry: Dictionary in harbor.room_entries:
		if entry.id == id:
			return entry
	return {}

func _near_room_door() -> bool:
	var entry := _room_entry_by_id(_inside_room_id) if not _inside_room_id.is_empty() else _available_room_entry()
	if entry.is_empty():
		return false
	var point: Vector3 = entry.inside if not _inside_room_id.is_empty() else entry.outside
	return Vector2(player.position.x - point.x, player.position.z - point.z).length() <= 4.6

func _enter_building_room(entry: Dictionary) -> void:
	if _hotel_transition or entry.is_empty():
		return
	_hotel_transition = true
	var id := String(entry.id)
	harbor.set_room_door_open(id, true)
	await get_tree().create_timer(.34).timeout
	if not is_inside_tree():
		return
	_inside_room_id = id
	_room_landing(entry.inside)
	yaw = PI
	character.rotation.y = yaw
	_message("已进入%s · E 返回街区" % String(entry.title))
	await get_tree().create_timer(.48).timeout
	if is_instance_valid(harbor):
		harbor.set_room_door_open(id, false)
	_hotel_transition = false

func _leave_building_room() -> void:
	if _hotel_transition:
		return
	var entry := _room_entry_by_id(_inside_room_id)
	if entry.is_empty():
		_inside_room_id = ""
		_room_landing(World.Map.safe_position(World.Map.nearest_safe(player.position)))
		return
	_hotel_transition = true
	var id := _inside_room_id
	harbor.set_room_door_open(id, true)
	await get_tree().create_timer(.34).timeout
	if not is_inside_tree():
		return
	_inside_room_id = ""
	_room_landing(entry.exit)
	yaw = 0.0
	character.rotation.y = yaw
	_message("已离开%s" % String(entry.title))
	await get_tree().create_timer(.48).timeout
	if is_instance_valid(harbor):
		harbor.set_room_door_open(id, false)
	_hotel_transition = false

func _enter_hotel() -> void:
	if _hotel_transition or _ridden_vehicle() or swimming:
		return
	_hotel_transition = true
	harbor.set_hotel_door_open(true)
	await get_tree().create_timer(.34).timeout
	if not is_inside_tree():
		return
	_inside_hotel = true
	var ground := World.Map.ground(Vector2(27.0, -115.0))
	_room_landing(Vector3(27.0, ground + .29, -111.0))
	yaw = 0.0
	character.rotation.y = yaw
	_message("已进入潮汐大酒店 · E 返回港城")
	await get_tree().create_timer(.55).timeout
	if is_instance_valid(harbor):
		harbor.set_hotel_door_open(false)
	_hotel_transition = false

func _leave_hotel() -> void:
	if _hotel_transition:
		return
	_hotel_transition = true
	harbor.set_hotel_door_open(true)
	await get_tree().create_timer(.34).timeout
	if not is_inside_tree():
		return
	_inside_hotel = false
	var outside := Vector2(27.0, -101.5)
	_room_landing(Vector3(outside.x, World.Map.road_height(outside) + .085, outside.y))
	yaw = PI
	character.rotation.y = yaw
	_message("已离开潮汐大酒店")
	await get_tree().create_timer(.55).timeout
	if is_instance_valid(harbor):
		harbor.set_hotel_door_open(false)
	_hotel_transition = false

func _update_camera(delta: float) -> void:
	var vehicle := _ridden_vehicle()
	var wanted_fov := (52.0 if _aiming else 72.0) if _first_person_view else (40.0 if _aiming else 55.0)
	camera.fov = lerpf(camera.fov, wanted_fov, 1.0 - exp(-delta * 12.0))
	if _first_person_view:
		if vehicle:
			var forward := -vehicle.global_basis.z
			var height := 1.70 if vehicle is Aircraft else (1.32 if vehicle is Car else 1.48)
			var cockpit := vehicle.global_position + Vector3.UP * height + forward * 0.20
			camera.global_position = camera.global_position.lerp(cockpit, 1.0 - exp(-12.0 * delta))
		else:
			var eye_height := character.eye_y * character.model.scale.y * character.scale.y
			camera.global_position = player.global_position + Vector3.UP * eye_height
		camera.global_rotation = Vector3(pitch, yaw, 0.0)
		return
	if not vehicle:
		super._update_camera(delta)
		if swimming and camera.position.y < World.WATER_LEVEL + 0.38:
			camera.position.y = World.WATER_LEVEL + 0.38
			camera.look_at(player.position + Vector3.UP * 1.40)
		return
	var target := vehicle.position + Vector3.UP * (1.55 if vehicle is Aircraft else (1.04 if vehicle is Boat else .94))
	var orbit := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var speed: float = vehicle.speed
	var desired := target + orbit * (distance + 1.9 + absf(speed) * 0.042)
	var ray := PhysicsRayQueryParameters3D.create(target, desired, 1 | Car.BODY_LAYER | Boat.BODY_LAYER | Aircraft.BODY_LAYER, [vehicle.get_rid(), player.get_rid()])
	var hit := harbor.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		desired = hit.position + hit.normal * 0.32
	camera.position = camera.position.lerp(desired, 1.0 - exp(-8.0 * delta))
	camera.look_at(target)

func _build_feedback() -> void:
	var ripple := TorusMesh.new()
	ripple.inner_radius = 0.37
	ripple.outer_radius = 0.41
	ripple.rings = 24
	ripple.ring_segments = 6
	_splash_material = StandardMaterial3D.new()
	_splash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_splash = MeshInstance3D.new()
	_splash.mesh = ripple
	_splash.material_override = _splash_material
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_splash.hide()
	harbor.add_child(_splash)
	_horn_audio = AudioStreamPlayer3D.new()
	_horn_audio.name = "OriginalHarborHorn"
	_horn_audio.stream = _make_horn_stream()
	_horn_audio.volume_db = -3.0
	_horn_audio.unit_size = 2.6
	_horn_audio.max_distance = 52.0
	harbor.add_child(_horn_audio)
	_engine_streams = {
		"car":_make_engine_stream(54.0, 0.22, 0.11),
		"boat":_make_engine_stream(72.0, 0.30, 0.08),
		"plane":_make_engine_stream(66.0, 0.13, 0.18),
	}
	_engine_audio = AudioStreamPlayer3D.new()
	_engine_audio.name = "OriginalVehicleEngine"
	_engine_audio.volume_db = -48.0
	_engine_audio.unit_size = 3.4
	_engine_audio.max_distance = 66.0
	harbor.add_child(_engine_audio)
	_impact = Label3D.new()
	_impact.font = preload("res://assets/ui_font.ttc")
	_impact.font_size = 54
	_impact.pixel_size = 0.006
	_impact.outline_size = 10
	_impact.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_impact.hide()
	harbor.add_child(_impact)

func _make_horn_stream() -> AudioStreamWAV:
	const RATE := 24000
	const DURATION := 0.44
	var frames := roundi(RATE * DURATION)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for i in frames:
		var seconds := float(i) / RATE
		var envelope := minf(1.0, seconds * 24.0) * clampf((DURATION - seconds) * 7.0, 0.0, 1.0)
		var tone := (sin(TAU * 370.0 * seconds) + sin(TAU * 465.0 * seconds) * 0.58) * 0.18 * envelope
		samples.encode_s16(i * 2, roundi(clampf(tone, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = samples
	return stream

func _make_engine_stream(fundamental: float, second_harmonic: float, third_harmonic: float) -> AudioStreamWAV:
	const RATE := 22050
	const DURATION := 1.0
	var frames := roundi(RATE * DURATION)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for i in frames:
		var seconds := float(i) / RATE
		var wave := sin(TAU * fundamental * seconds) * 0.44
		wave += sin(TAU * fundamental * 2.0 * seconds) * second_harmonic
		wave += sin(TAU * fundamental * 3.0 * seconds) * third_harmonic
		wave += sin(TAU * fundamental * 0.5 * seconds) * 0.12
		samples.encode_s16(i * 2, roundi(clampf(wave, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	stream.data = samples
	return stream

func _update_engine_audio(delta: float) -> void:
	var vehicle := _ridden_vehicle()
	var kind := "plane" if vehicle is Aircraft else ("boat" if vehicle is Boat else ("car" if vehicle is Car else ""))
	if not kind.is_empty():
		if kind != _engine_kind:
			_engine_audio.stop()
			_engine_audio.stream = _engine_streams[kind]
			_engine_audio.volume_db = -42.0
			_engine_kind = kind
			_engine_audio.play()
		_engine_audio.global_position = vehicle.global_position
		var speed := absf(float(vehicle.get("speed")))
		_engine_audio.pitch_scale = clampf(0.84 + speed * (0.027 if kind == "plane" else 0.046), 0.82, 1.7)
		_engine_audio.volume_db = move_toward(_engine_audio.volume_db, -11.0, delta * 27.0)
	elif _engine_audio.playing:
		_engine_audio.volume_db = move_toward(_engine_audio.volume_db, -48.0, delta * 20.0)
		if _engine_audio.volume_db <= -47.5:
			_engine_audio.stop()
			_engine_kind = ""

func _show_impact(point: Vector3, caption: String, color: Color) -> void:
	_impact.position = point + Vector3.UP * 1.86
	_impact.modulate = color
	_impact.text = caption
	_impact_time = 0.68
	_impact.show()

func _apply_player_injury(amount: float, protection_time := 2.0) -> void:
	if amount <= 0.0 or _safe_time > 0.0:
		return
	var next_health := maxf(0.0, health - amount)
	if not progress.set_player_health(next_health):
		return
	health = progress.player_health
	_safe_time = protection_time
	character.play_combat_pose("flinch")
	_show_impact(player.position, "−%d" % roundi(amount), Color("#ff9d88"))
	if health <= 0.0:
		_recover_player()

func _near_first_aid_station() -> bool:
	var site: Dictionary = World.Map.LANDMARKS.first_aid_station
	return World.Map.xz(player.position).distance_to(site.point) <= 8.0

func _buy_health_kit() -> void:
	if health >= 100.0:
		_message("生命值已满，无需急救")
		return
	if progress.credits < HEALTH_KIT_PRICE:
		_message("急救包需要港币 %d · 当前余额 %d" % [HEALTH_KIT_PRICE, progress.credits])
		return
	if not progress.purchase_health_kit(HEALTH_KIT_PRICE):
		_message("急救包购买失败，余额未扣除")
		return
	health = progress.player_health
	_safe_time = 2.0
	_message("急救完成 · 生命恢复至 100 · 港币 -%d" % HEALTH_KIT_PRICE)

func _update_feedback(delta: float) -> void:
	_splash.visible = swimming
	if swimming:
		_wake_phase = fposmod(_wake_phase + delta * 1.35, 1.0)
		_splash.position = Vector3(player.position.x, World.WATER_LEVEL + 0.018, player.position.z)
		_splash.scale = Vector3.ONE * lerpf(0.78, 2.55, _wake_phase)
		_splash_material.albedo_color = Color(0.70, 0.97, 0.92, 0.67 * (1.0 - _wake_phase))
	if _impact_time > 0.0:
		_impact_time -= delta
		_impact.position.y += delta * 0.77
		_impact.modulate.a = clampf(_impact_time * 3.4, 0.0, 1.0)
		_impact.visible = _impact_time > 0.0

func _message(caption: String) -> void:
	_notice.text = caption
	_notice_time = 2.4

func _refresh_readout() -> void:
	var point := player.position
	var zone := World.Map.region(World.Map.xz(point))
	if Rect2(-35, -7, 24, 14).has_point(World.Map.xz(point)):
		zone = "码头广场"
	elif World.Map.on_bridge(World.Map.xz(point)) and point.y > World.WATER_LEVEL + .6:
		zone = "潮湾跨海桥"
	_district.text = zone
	_time_weather.text = "%s · %s" % [harbor.time_label(), harbor.weather_label()]
	_credits_label.text = "港币 %s" % str(progress.credits)
	_activity_label.text = activities.status(self)
	_activity_label.visible = not _activity_label.text.is_empty()
	_update_weapon_readout()
	if _passenger:
		var condition_label := "船体" if _passenger is Boat else ("机体" if _passenger is Aircraft else "车况")
		_status.text = "同乘 · 副座 · %s %d%%" % [condition_label, roundi(_vehicle_condition(_passenger))]
	elif flying:
		var heading := roundi(rad_to_deg(atan2(-sin(flying.rotation.y), cos(flying.rotation.y)))) % 360
		if heading < 0:
			heading += 360
		_status.text = "%d km/h · 高度 %d m · 航向 %03d° · 机体 %d%%" % [
			roundi(absf(flying.speed) * 3.6), roundi(flying.altitude()), heading, roundi(flying.condition)]
	elif boating:
		_status.text = "%.1f 节 · 船体 %d%%" % [absf(boating.speed) * 1.944, roundi(boating.condition)]
	elif driving:
		_status.text = "%d km/h · %s · 车况 %d%%" % [roundi(absf(driving.speed) * 3.6), driving.class_title(), roundi(driving.condition)]
	elif swimming:
		_status.text = "游泳"
	else:
		var ground_speed := Vector2(player.velocity.x, player.velocity.z).length()
		_status.text = "奔跑" if ground_speed > _movement_speed(false) + 0.1 else "步行"
	_health_bar.value = health
	_meters.visible = not _ridden_vehicle()
	var control_help := "鼠标 转动视角  ·  E 安全下车或离艇"
	if _dialogue_panel.visible:
		control_help = "F 继续阅读对话  ·  Esc 结束交谈"
	elif flying:
		control_help = "W 加速  ·  S 制动  ·  A / D 转向\n空格 起飞 / 爬升  ·  X 下降  ·  T 脱困提示"
	elif boating:
		control_help = "W / S 油门和倒车  ·  A / D 转向\n空格 减速  ·  E 靠泊离艇  ·  T 脱困  ·  Alt 显示鼠标"
	elif driving:
		control_help = "W / S 加速和倒车  ·  A / D 转向\n空格 手刹  ·  E 下车  ·  H 鸣笛  ·  T 脱困\nAlt 显示鼠标"
	elif swimming:
		control_help = "WASD 游泳  ·  鼠标 转视角  ·  T 返回安全点\n朝浅水区游即可上岸"
	elif not _passenger:
		control_help = "WASD 移动  ·  Shift 奔跑  ·  空格 跳跃\n左键射击  ·  按住右键瞄准  ·  R 换弹\nE 上下载具  ·  F 与居民交谈  ·  T 脱困\nQ 脉冲 %d/%d（自动恢复）· Alt 显示鼠标" % [_pulse_charge, PULSE_CHARGE_MAX]
		if _available_damaged_vehicle():
			var damaged := _available_damaged_vehicle()
			var service_price := ceili((100.0 - clampf(_vehicle_condition(damaged), 0.0, 100.0)) * 1.25)
			if room.mode == Room.Mode.SOLO:
				control_help += "\nG 靠近损坏载具维修 · 港币 %d" % service_price
			else:
				control_help += "\nG 靠近损坏载具维修"
		if health < 100.0 and _near_first_aid_station():
			control_help += "\nH 急救包 · 港币 %d" % HEALTH_KIT_PRICE
	if room.mode == Room.Mode.SOLO:
		if driving:
			control_help += "\nC 切换车型 · 当前 %s" % driving.class_title()
		elif not _ridden_vehicle() and not swimming:
			var nearby_car := _available_car()
			if nearby_car:
				control_help += "\nC 切换车型 · 当前 %s" % nearby_car.class_title()
	_controls.text = control_help + "\nV 切换第一 / 第三人称"
	_mission_label.text = _mission_status()
	_mission_label.visible = not _mission_label.text.is_empty()
	var key := ""
	var prompt := ""
	if _passenger:
		key = "E"
		prompt = "离艇" if _passenger is Boat else "下车"
	elif flying:
		if flying.can_exit():
			key = "E"
			prompt = "离开飞行器"
		elif flying.airborne:
			key = "X"
			prompt = "下降并寻找跑道"
		elif flying.speed > 1.8:
			key = "S"
			prompt = "制动停稳后离机"
		else:
			key = "空格"
			prompt = "滑跑起飞"
	elif boating:
		key = "E" if absf(boating.speed) <= 1.65 and _dock_for(boating).is_finite() else "空格"
		prompt = "离艇" if key == "E" else "减速靠泊"
	elif driving:
		var parked := absf(driving.speed) <= 2.0
		key = "E" if parked else "空格"
		prompt = "下车" if parked else "手刹"
	else:
		var nearby: CharacterBody3D = _available_plane()
		if nearby == null:
			nearby = _available_boat()
		if nearby == null and not swimming:
			nearby = _available_car()
		var person := _available_citizen()
		if nearby:
			key = "E"
			if room.driver_of(String(nearby.name)) != 0:
				prompt = "坐入副座"
			elif nearby is Car and String(nearby.name).begins_with("HarborTraffic") \
					and not progress.is_claimed_vehicle(String(nearby.name)):
				prompt = "接管停靠车辆"
			else:
				prompt = "驾驶水上飞机" if nearby is Aircraft else ("驾驶快艇" if nearby is Boat else "驾驶车辆")
		elif person:
			key = "F"
			prompt = "与%s交谈" % person.display_name
		elif zone == "码头广场":
			key = "左键"
			prompt = "与对手切磋"
	if room.mode == Room.Mode.SOLO and _inside_hotel:
		key = "E" if _near_hotel_door() else ""
		prompt = "离开潮汐大酒店" if not key.is_empty() else ""
	elif _near_hotel_door():
		key = "E"
		prompt = "进入潮汐大酒店"
	elif room.mode == Room.Mode.SOLO and not _inside_room_id.is_empty():
		key = "E" if _near_room_door() else ""
		var entry := _room_entry_by_id(_inside_room_id)
		prompt = "离开%s" % String(entry.get("title", "室内")) if not key.is_empty() else ""
	elif room.mode == Room.Mode.SOLO:
		var entry := _available_room_entry()
		if not entry.is_empty():
			key = "E"
			prompt = "进入%s" % String(entry.title)
	_action_key.text = key
	_hint.text = prompt
	_prompt_panel.visible = not prompt.is_empty() and not _dialogue_panel.visible
	_notice.visible = _notice_time > 0.0
	aim_reticle.visible = _captured and not _first_person_view and not _ridden_vehicle() and not swimming and zone == "码头广场"
	_radar.point = Vector2(point.x, point.z)
	var vehicle := _ridden_vehicle()
	var heading := vehicle.rotation.y if vehicle else yaw
	_radar.forward = Vector2(-sin(heading), -cos(heading))
	_radar.driving = vehicle != null
	_radar.boats.clear()
	_radar.party.clear()
	for peer: int in room.positions:
		if peer != room.local_peer():
			_radar.party.append(World.Map.xz(room.positions[peer][0]))
	for boat in boats:
		if boat != boating:
			_radar.boats.append(World.Map.xz(boat.position))
	_radar.planes.clear()
	if plane != flying:
		_radar.planes.append(World.Map.xz(plane.position))
	_radar.cars.clear()
	_radar.rivals.clear()
	_radar.citizens.clear()
	for car in cars:
		if car != driving:
			_radar.cars.append(Vector2(car.position.x, car.position.z))
	for car in traffic.vehicles:
		_radar.cars.append(Vector2(car.position.x, car.position.z))
	for rival in rivals:
		if rival.health > 0:
			_radar.rivals.append(Vector2(rival.position.x, rival.position.z))
	for person in citizens:
		_radar.citizens.append(Vector2(person.position.x, person.position.z))
	_radar.queue_redraw()
	_radar.discovered = progress.landmarks
	_chart.discovered = progress.landmarks
	_update_route(_radar.point)
	if _map_screen.visible:
		_chart.point = _radar.point
		_chart.forward = _radar.forward
		_chart.driving = _radar.driving
		_chart.cars = _radar.cars
		_chart.boats = _radar.boats
		_chart.planes = _radar.planes
		_chart.rivals = _radar.rivals
		_chart.citizens = _radar.citizens
		_chart.party = _radar.party
		_chart.queue_redraw()

func _update_route(point: Vector2) -> void:
	var water := _ridden_vehicle() is Boat
	var air := _ridden_vehicle() is Aircraft
	if water == _route_is_sea and air == _route_is_air and navigation.target == _route_target \
		and point.distance_squared_to(_route_origin) < 32.0:
		return
	_route_origin = point
	_route_is_sea = water
	_route_is_air = air
	_route_target = navigation.target
	var line := navigation.path(point, water, air)
	var site := navigation.destination()
	for chart: Radar in [_radar, _chart]:
		chart.route = line
		chart.sea_route = water
		chart.air_route = air
		chart.destination = line[-1] if not line.is_empty() else site.get("point", Vector2.INF)
		chart.queue_redraw()
	if site.is_empty():
		_route_label.text = "点击地标或计时起点设置路线"
	elif line.is_empty():
		if water and site.get("open_world", false):
			_route_label.text = "%s · 当前水域与目标岸点不连通 · 上岸后沿岛上公路前往" % site.title
		else:
			_route_label.text = "%s · 请先前往附近可通行的%s" % [site.title, "水域" if water else "道路"]
	else:
		var length := 0.0
		for i in range(1, line.size()):
			length += line[i - 1].distance_to(line[i])
		var route_kind := "航"
		if water:
			route_kind = "快艇靠岸" if site.get("open_world", false) else "快艇"
		elif site.get("open_world", false):
			route_kind = "岛上公路"
		else:
			route_kind = "公路"
		_route_label.text = "%s · %s路线 · 约 %d 米" % [site.title, route_kind, roundi(length)]
		if water and site.get("open_world", false):
			_route_label.text += " · 抵达岸边快艇点后下船"
		if progress.best.has(navigation.target):
			_route_label.text += " · 最佳 %.2f 秒" % (float(progress.best[navigation.target]) / 1000.0)

func _show_map(show_chart: bool) -> void:
	_map_screen.visible = show_chart
	_sync_pointer()
	if show_chart:
		_update_route(World.Map.xz(player.position))

func _build_chart() -> void:
	_map_screen = ColorRect.new()
	_map_screen.name = "HarborMap"
	_map_screen.color = Color("0b1c25c9")
	_map_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_map_screen)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 12)
	panel.add_child(label("潮汐港地图", 26, IVORY))
	_chart = Radar.new()
	_chart.expanded = true
	_chart.custom_minimum_size = Vector2(655, 428)
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.location_chosen.connect(func(point: Vector2):
		navigation.choose(point)
		_update_route(World.Map.xz(player.position)))
	panel.add_child(_chart)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	_route_label = label("点击地标或计时起点设置路线", 14, MINT)
	_route_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_route_label)
	bar.add_child(button("清除路线", "", func():
		navigation.target = ""
		_update_route(World.Map.xz(player.position))))
	bar.add_child(button("返回游戏 · M", "", _show_map.bind(false), true))
	panel.add_child(bar)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_screen.add_child(center)
	center.add_child(_card(panel))
	_map_screen.hide()

func _hud() -> void:
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 5)
	info.add_child(label(world_title, 29, IVORY))
	_district = label("", 14, MINT)
	info.add_child(_district)
	_time_weather = label("", 12, FADED)
	info.add_child(_time_weather)
	_credits_label = label("港币 0", 12, GOLD)
	info.add_child(_credits_label)
	_mission_label = label("", 13, GOLD)
	info.add_child(_mission_label)
	_activity_label = label("", 13, GOLD)
	info.add_child(_activity_label)
	_place(_card(info), Control.PRESET_TOP_LEFT, Vector2(24, 23), Vector2(175, 0))

	var map_panel := VBoxContainer.new()
	map_panel.add_theme_constant_override("separation", 7)
	_radar = Radar.new()
	map_panel.add_child(_radar)
	map_panel.add_child(button("打开地图 · M", "", _show_map.bind(true)))
	_place(_card(map_panel), Control.PRESET_TOP_RIGHT, Vector2(-222, 23), Vector2(198, 0))

	var keys := VBoxContainer.new()
	keys.add_theme_constant_override("separation", 5)
	_controls = label("", 14, IVORY)
	_controls.add_theme_constant_override("line_spacing", 6)
	keys.add_child(_controls)
	keys.add_child(label("左键射击   右键瞄准   R 换弹   Q 脉冲", 12, FADED))
	keys.add_child(label("M 地图   E 载具   F 对话   G 活动   H 鸣笛", 12, FADED))
	keys.add_child(label("V 视角   F6 同游   Esc 菜单", 12, FADED))
	_place(_card(keys), Control.PRESET_BOTTOM_LEFT, Vector2(24, -120), Vector2(338, 0))

	var player_panel := VBoxContainer.new()
	player_panel.add_theme_constant_override("separation", 8)
	var nickname := label(str(character_data.get("name", "旅人")), 14, FADED)
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	player_panel.add_child(nickname)
	_weapon_readout = label("", 13, GOLD)
	_weapon_readout.name = "HarborWeaponAmmunition"
	player_panel.add_child(_weapon_readout)
	_status = label("", 25, IVORY)
	player_panel.add_child(_status)
	_meters = VBoxContainer.new()
	_meters.add_theme_constant_override("separation", 5)
	_health_bar = _meter(Color("#eaa999"))
	stamina_bar = _meter(MINT)
	_meters.add_child(_meter_row("生命", _health_bar))
	_meters.add_child(_meter_row("体力", stamina_bar))
	player_panel.add_child(_meters)
	_place(_card(player_panel), Control.PRESET_BOTTOM_RIGHT, Vector2(-225, -159), Vector2(201, 0))

	var action := HBoxContainer.new()
	action.add_theme_constant_override("separation", 10)
	action.alignment = BoxContainer.ALIGNMENT_CENTER
	var keycap := PanelContainer.new()
	var key_style := box(MINT, 5)
	key_style.set_content_margin_all(2.0)
	keycap.add_theme_stylebox_override("panel", key_style)
	keycap.custom_minimum_size.x = 38
	_action_key = label("", 16, CARD_COLOR)
	_action_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keycap.add_child(_action_key)
	action.add_child(keycap)
	_hint = label("", 17, IVORY)
	action.add_child(_hint)
	_prompt_panel = _card(action)
	_place(_prompt_panel, Control.PRESET_CENTER_BOTTOM, Vector2(-91, -92), Vector2(182, 0))
	_notice = label("", 16, GOLD)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_outline_color", CARD_COLOR)
	_notice.add_theme_constant_override("outline_size", 7)
	_place(_notice, Control.PRESET_CENTER_BOTTOM, Vector2(-235, -157), Vector2(470, 0))
	var dialogue_content := VBoxContainer.new()
	dialogue_content.add_theme_constant_override("separation", 7)
	_dialogue_title = label("", 16, MINT)
	dialogue_content.add_child(_dialogue_title)
	_dialogue_text = label("", 19, IVORY)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.custom_minimum_size.y = 68
	dialogue_content.add_child(_dialogue_text)
	_dialogue_hint = label("F 继续对话    Esc 结束交谈", 12, FADED)
	dialogue_content.add_child(_dialogue_hint)
	_dialogue_panel = _card(dialogue_content)
	_dialogue_panel.custom_minimum_size = Vector2(570, 166)
	_dialogue_panel.hide()
	_place(_dialogue_panel, Control.PRESET_CENTER_BOTTOM, Vector2(-285, -298), Vector2(570, 166))
	var crosshair := CenterContainer.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_reticle = Cursor.aim_reticle()
	add_child(crosshair)
	crosshair.add_child(aim_reticle)

	var dim := ColorRect.new()
	dim.color = Color("#0a1418b8")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_menu = dim
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 265
	actions.add_theme_constant_override("separation", 13)
	actions.add_child(label(world_title, 25, IVORY))
	_resume = button("继续游玩", "", _set_menu.bind(false), true)
	actions.add_child(_resume)
	var leave := button(exit_text, "chevron", _exit)
	leave.name = "HarborExitButton"
	actions.add_child(leave)
	center.add_child(_card(actions))
	dim.hide()
	_build_chart()

func _place(control: Control, preset: int, offset: Vector2, dimensions: Vector2) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(preset)
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + dimensions.x
	control.offset_bottom = offset.y + dimensions.y
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _card(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := box(CARD_COLOR, 10, Color("#48616a"))
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	return panel

func _meter_row(title: String, bar: ProgressBar) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(label(title, 14, FADED))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var value := label(str(ceili(bar.value)), 14, IVORY)
	value.custom_minimum_size.x = 26
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	bar.value_changed.connect(func(amount: float): value.text = str(ceili(amount)))
	return row

func _meter(tint: Color) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.show_percentage = false
	meter.custom_minimum_size.y = 7
	var track := box(Color("#3e535b"), 4)
	var fill := box(tint, 4)
	track.set_content_margin_all(0)
	fill.set_content_margin_all(0)
	meter.add_theme_stylebox_override("background", track)
	meter.add_theme_stylebox_override("fill", fill)
	return meter

func _exit_tree() -> void:
	if _captured:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _exit() -> void:
	if is_instance_valid(player) and progress:
		if _ridden_vehicle() is Aircraft:
			progress.remember("airfield")
		else:
			progress.remember(World.Map.nearest_safe(player.position, swimming or _ridden_vehicle() is Boat))
	super._exit()
