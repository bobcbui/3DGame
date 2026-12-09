extends RefCounted

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := preload("res://games/princess/assets/estate_frontier_plan.json")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Cabin := preload("res://games/princess/assets/atlas_frontier_gondola.glb")
const Gantry := preload("res://games/princess/assets/atlas_frontier_cable_gantry.glb")
const RIDE := 4
const DECK_RISE := 1.55
const HANGER := 5.14
const NAMES := ["群岛高索道", "晚晴礁岛"]
static var _stations := _read_stations()
var departure := -1
var elapsed := 0.0
var duration := 0.0
var cabin: Node3D


static func _read_stations() -> PackedVector3Array:
	var result := PackedVector3Array()
	for anchor: Array in Plan.data.stations:
		var at := Atlas.to_world(Vector2(anchor[0],anchor[1]))
		result.append(Vector3(at.x,anchor[2],at.y))
	return result

static func station(bank: int) -> Vector3:
	return _stations[bank]

static func board(bank: int) -> Vector3:
	return station(bank)+Vector3.UP*DECK_RISE

static func forward(bank: int) -> Vector3:
	var axis := station(1-bank)-station(bank)
	axis.y = .0
	return axis.normalized()

static func heading(bank: int) -> float:
	var along := forward(bank)
	return atan2(-along.x,-along.z)

static func cabin_point(amount: float) -> Vector3:
	var at := board(0).lerp(board(1),amount)
	at.y -= 4.0*float(Plan.data.cable_sag)*amount*(1.0-amount)
	return at

static func valid_passenger(at: Vector3) -> bool:
	if not at.is_finite(): return false
	var start := Vector2(board(0).x,board(0).z)
	var span := Vector2(board(1).x,board(1).z)-start
	var point := Vector2(at.x,at.z)
	var t := (point-start).dot(span)/span.length_squared()
	if t<-.003 or t>1.003: return false
	var expected := cabin_point(clampf(t,.0,1.0))
	return expected.distance_squared_to(at)<1.38*1.38

static func nearby(at: Vector3) -> int:
	for bank in 2:
		if at.distance_squared_to(board(bank))<2.64*2.64: return bank
	return -1

static func map_stations() -> PackedVector2Array:
	return PackedVector2Array([Vector2(station(0).x,station(0).z),Vector2(station(1).x,station(1).z)])

func active() -> bool:
	return departure>=0

func begin(game,bank: int) -> bool:
	if active() or not bank in [0,1] or game.ferry.active() or game.indoors or game.underground or game.building or game.mounted or game.activities.car:
		return false
	if nearby(game.player.global_position)!=bank or not game._set_crouched(false): return false
	departure = bank
	elapsed = .0
	duration = board(0).distance_to(board(1))/14.2+1.8
	game.combat.clear()
	game._clear_weapon_input()
	game.outings.put_away()
	game.outings.school.calling = false
	game.weapon_hand.hide()
	for mark: Node3D in game.contact_marks: mark.hide()
	game.player.velocity = Vector3.ZERO
	cabin = Cabin.instantiate()
	cabin.name = "PassengerGondola"
	game.estate.outside.add_child(cabin)
	cabin.rotation.y = heading(bank)
	game.yaw = cabin.rotation.y
	game.pitch = .16
	_pose(game,.0,.0)
	game._note("已登上缆车 · 可以转动镜头欣赏海景")
	return true

func step(game,delta: float) -> void:
	elapsed = minf(elapsed+delta,duration)
	var t := elapsed/duration
	var distance := t*t/.20 if t<.10 else (t-.05 if t<.90 else .90-(1.0-t)*(1.0-t)/.20)
	_pose(game,distance/.90,delta)
	if elapsed<duration: return
	var bank := 1-departure
	departure = -1
	cabin.queue_free()
	cabin = null
	var landing := board(bank)-forward(bank)*1.49+Vector3.UP*.075
	game._walk_to(landing,heading(1-bank))
	game._last_safe = landing
	game.weapon_hand.visible = not game.holstered
	game._note("已抵达"+NAMES[bank])

func status() -> String:
	return "缆车前往%s · 约 %d 秒抵达" % [NAMES[1-departure],ceili(duration-elapsed)]

func _pose(game,amount: float,delta: float) -> void:
	var at := cabin_point(amount if departure==0 else 1.0-amount)
	cabin.global_position = at
	game.player.global_position = at+Vector3.UP*.079
	game.character.position = Vector3.ZERO
	game.character.rotation.y = cabin.rotation.y+PI
	game.character.animate(delta,.0,true)

static func build(world,root: Node3D) -> void:
	var cable := CylinderMesh.new()
	cable.top_radius = .043
	cable.bottom_radius = .043
	cable.height = 1.0
	cable.radial_segments = 7
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("4e5559")
	steel.metallic = .51
	steel.roughness = .54
	var cables: Array[Transform3D] = []
	var cross := forward(0).cross(Vector3.UP)*.29
	for side: float in [-1.0,1.0]:
		for i in 73:
			var first := cabin_point(float(i)/73.0)+Vector3.UP*HANGER+cross*side
			var last := cabin_point(float(i+1)/73.0)+Vector3.UP*HANGER+cross*side
			var lift := Basis(Quaternion(Vector3.UP,first.direction_to(last)))
			cables.append(Transform3D(lift*Basis.from_scale(Vector3(1.0,first.distance_to(last)+.026,1.0)),(first+last)*.5))
	world.Field.batch_mesh(root,"TwinGondolaCables",cable,cables,750.0,steel)
	for bank in 2: _station(world,root,bank)

static func _station(world,root: Node3D,bank: int) -> void:
	var at := station(bank)
	var along := forward(bank)
	var cross := along.cross(Vector3.UP)
	var frame: Node3D = world.Landmark.place(root,Gantry,at,heading(bank))
	frame.name = "GondolaStation%d" % bank
	for x: float in [-3.22,3.22]:
		for z: float in [-1.76,1.76]: world.solid(frame,Vector3(x,.91,z),Vector3(.47,1.84,.47))
	var approach := at-along*10.0
	var entrance: Vector3 = world.ground(Vector2(approach.x,approach.z))+Vector3.UP*.05
	var turn := board(bank)-along*3.4
	var edge := board(bank)+along*2.7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := station(bank)
	for pair: Array in [[entrance,turn],[turn,edge]]:
		var a: Vector3 = pair[0]-origin
		var b: Vector3 = pair[1]-origin
		Kit._quad(tool,a-cross*1.58,a+cross*1.58,b-cross*1.58,b+cross*1.58,0.0,a.distance_to(b),3.16)
	tool.generate_normals()
	var platform := MeshInstance3D.new()
	platform.name = "BoardingRamp%d" % bank
	platform.mesh = tool.commit()
	platform.material_override = Kit._deck_paint(false)
	platform.position = origin
	root.add_child(platform)
	var deck := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := platform.mesh.create_trimesh_shape()
	shape.backface_collision = true
	collider.shape = shape
	deck.add_child(collider)
	platform.add_child(deck)
	var lamp := board(bank)-along*1.6+cross*1.72
	world._place_lantern(Vector2(lamp.x,lamp.z),false,lamp.y)
	var label_at := board(bank)+cross*2.0
	world._placard(root,NAMES[bank],label_at+Vector3.UP*2.6,Color("ffedc8"),60.0)
