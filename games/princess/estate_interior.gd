extends Node3D
## Only the occupied address has a furnished instance. All positions are in metres.
const Joinery := preload("res://games/sdf/sdf_island.gd").Joinery
const Sill := preload("res://games/princess/estate_threshold.gd")
const Door := preload("res://games/princess/princess_door.gd")
const Profile := preload("res://scripts/character_profile.gd")
const LEAF := preload("res://games/princess/assets/royal_room_door.glb")
const DESK := preload("res://games/princess/assets/lakeside_desk.glb")
const SOFA := preload("res://games/princess/assets/lakeside_settee.glb")
const FLOWERS := preload("res://games/princess/assets/outing_flowers.glb")
const CHINA := preload("res://games/princess/assets/outing_porcelain.glb")
const MIRROR := preload("res://games/princess/assets/lakeside_mirror.glb")
const LANTERN := preload("res://games/princess/assets/atlas_market_hanging_lantern.glb")
const TRIM := Color("674538")
const GOLD := Color("d1a25c")
const PLASTER := Color("eedab6")
const TINT := [Color("458284"),Color("7f9456"),Color("a64e3e"),Color("375783"),Color("896448")]
const HOSTS := [
	["园丁","我总把最早开的花放在窗边。附近几家人也都喜欢访客，去敲敲他们的门吧。"],
	["店主","货船把各地的特产送到石廊。沿街四间店铺各有自己的主人。"],
	["掌柜","一路辛苦了。隔壁是客房，在这里歇歇脚吧。"],
	["学者","白石崖的白虎会连续飞扑。等它落地喘息，再把握机会。"],
	["工匠","达到 20 级后，在手记里挑战副本。拿到星晶，去背包的武器库精炼常用装备。"]
]
const NAMES := ["青禾","庭秋","米娅","伊森","云溪","阿澈","星野","迟安","夏梨","明远","铃兰","洛川","柳芽","绫子","沐风","阿宁"]
var front: Door
var partition: Door
var host: MorphAvatar
var speaker: String
var dialogue: String
var address: String
var title: String
var back_room: String
var trim := Joinery.new()
var walls := Joinery.new()

static func hinged(parent: Node3D, at: Vector3) -> Door:
	var door:=Door.new()
	door.position=at
	parent.add_child(door)
	door.add_leaf(LEAF,Vector3(-1.04,0,0),0,Vector3(2.08,2.82,.20),1.0)
	return door

static func light(parent: Node3D, at: Vector3, color: Color, strength: float, radius: float) -> void:
	var glow:=OmniLight3D.new()
	glow.position=at
	glow.light_color=color
	glow.light_energy=strength
	glow.omni_range=radius
	glow.omni_attenuation=.75
	parent.add_child(glow)

static func prop(parent: Node3D, asset: PackedScene, at: Vector3, turn:=0.0, size:=1.0) -> Node3D:
	var item:=asset.instantiate() as Node3D
	item.position=at
	item.rotation.y=turn
	item.scale=Vector3.ONE*size
	parent.add_child(item)
	return item

func build(game, entrance: Sill) -> void:
	address=entrance.address()
	title=entrance.title
	var kind:=entrance.purpose
	back_room=["卧室","库房","客房","藏书室","工料间"][kind]
	var accent: Color=TINT[kind]
	var world=game.estate
	# Full collision shell and a central hinged door to the second room.
	world.solid(self,Vector3(0,-.18,0),Vector3(10,.36,14))
	world.solid(self,Vector3(0,4.35,0),Vector3(10,.3,14))
	for i in 24:
		var shade:=Color("b58258").lerp(Color("9f6950"),fmod(i*.39,1))
		trim.beam(Vector3((i-11.5)*.42,-.068,0),Vector3(.42,.136,14.2),shade)
	trim.beam(Vector3(0,4.36,0),Vector3(10.6,.30,14.5),Color("c59768"))
	for side in [-1,1]:
		var wall:=Vector3(5.16*side,2.1,0)
		world.solid(self,wall,Vector3(.32,4.3,14.6))
		walls.beam(wall,Vector3(.34,4.35,14.6),PLASTER)
		world.solid(self,Vector3(0,2.1,7.16*side),Vector3(10.4,4.4,.32))
		walls.beam(Vector3(0,2.1,7.16*side),Vector3(10.4,4.4,.32),PLASTER)
		for height: float in [.18,1.0,3.85]:
			trim.beam(Vector3(4.98*side,height,0),Vector3(.16,.18,14.15),TRIM)
			trim.beam(Vector3(0,height,6.98*side),Vector3(10,.18,.18),TRIM)
		var pier:=Vector3(side*3.08,2.08,-1.35)
		world.solid(self,pier,Vector3(3.88,4.24,.31))
		walls.beam(pier,Vector3(3.88,4.24,.31),PLASTER)
		for z: float in [-6.86,-1.35,3.2,6.86]:
			trim.beam(Vector3(side*4.86,2.1,z),Vector3(.28,4.2,.28),TRIM)
		for z: float in [-1.35,6.85]:
			trim.beam(Vector3(side*1.15,1.48,z),Vector3(.22,3.1,.42),TRIM)
			trim.beam(Vector3(side*1.15,2.69,z),Vector3(.25,.09,.44),GOLD)
		_window(side,-4.49)
		_window(side,1.15)
	for z: float in [-1.35,6.85]:
		walls.beam(Vector3(0,3.59,z),Vector3(2.39,1.35,.34),PLASTER)
		trim.beam(Vector3(0,2.96,z),Vector3(2.72,.27,.45),TRIM)
		trim.beam(Vector3(0,3.09,z),Vector3(2.78,.072,.49),GOLD)
	world.solid(self,Vector3(0,3.56,-1.35),Vector3(2.35,1.45,.4))
	front=hinged(self,Vector3(0,0,6.73))
	partition=hinged(self,Vector3(0,0,-1.35))
	for z: float in [-4.45,2.74]:
		trim.beam(Vector3(0,4.02,z),Vector3(10.12,.33,.28),TRIM)
		prop(self,LANTERN,Vector3(0,3.35,z),0,.74)
		light(self,Vector3(0,2.94,z),Color("ffdda9"),2.2,7.8)
	trim.beam(Vector3(0,.008,2.7),Vector3(3.16,.022,5.64),accent)
	for side in [-1,1]:
		trim.beam(Vector3(1.44*side,.022,2.7),Vector3(.045,.009,5.4),GOLD)
		trim.beam(Vector3(0,.022,2.7+2.63*side),Vector3(2.93,.009,.048),GOLD)
	_furnish(world,kind,accent)
	trim.finish(self,0,game.models)
	walls.finish(self,0,game.models)
	var plaster:=StandardMaterial3D.new()
	plaster.albedo_color=PLASTER
	plaster.roughness=.95
	(get_child(-1) as MultiMeshInstance3D).material_override=plaster
	var index:=posmod(address.hash(),NAMES.size())
	speaker=HOSTS[kind][0]+" · "+NAMES[index]
	dialogue="欢迎来到"+title+"。"+HOSTS[kind][1]
	var outfit:=["mint_jacket","cream_knit","night_jacket"][index%3] as String
	var dna:=Profile.seeded_character(address,{"name":NAMES[index],"gender":"female" if index%2==0 else "male","wardrobe":{"top":outfit,"pants":"cargo","shoes":"ink_shoes"}})
	host=MorphAvatar.spawn_in_world(self,dna,-.66,1)
	host.position=Vector3(2.0,.02,1.45)
	host.animate(.1,0,true)
	var label: Label3D=world._placard(self,speaker,host.position+Vector3.UP*2.55,Color("ffecbe"),11.0)
	label.pixel_size=.0044

func _window(side: int,z: float) -> void:
	var pane:=BoxMesh.new()
	pane.size=Vector3(.07,1.96,2.21)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("a0ceda")
	mat.emission_enabled=true
	mat.emission=Color("94beda")
	mat.emission_energy_multiplier=.57
	pane.material=mat
	var glass:=MeshInstance3D.new()
	glass.mesh=pane
	glass.position=Vector3(4.95*side,2.32,z)
	add_child(glass)
	for i in range(-2,3):
		trim.beam(Vector3(4.88*side,2.32,z+.54*i),Vector3(.12,2.05,.12 if absi(i)==2 else .048),TRIM)
	for h: float in [1.31,2.39,3.31]:
		trim.beam(Vector3(4.86*side,h,z),Vector3(.16,.095,2.42),TRIM)

func _furnish(world,kind: int,accent: Color) -> void:
	var counter:=Vector3(-3.16,0,.21)
	prop(self,DESK,counter)
	world.solid(self,counter+Vector3.UP*.42,Vector3(2.1,.84,1))
	prop(self,SOFA,Vector3(3.98,0,4.58),-PI*.5)
	world.solid(self,Vector3(3.98,.46,4.58),Vector3(1,.92,2.13))
	prop(self,CHINA,counter+Vector3(-.54,.88,0),0,.78)
	prop(self,FLOWERS,Vector3(3.66,0,-.54),0,.91)
	_shelf(-3.13,-.96,kind)
	if kind in [Sill.Use.HOME,Sill.Use.INN]:
		for x: float in ([-2.85,2.85] if kind==Sill.Use.INN else [-2.85]):
			trim.beam(Vector3(x,.29,-5.17),Vector3(2.10,.53,3.01),TRIM)
			trim.beam(Vector3(x,.62,-5.17),Vector3(1.96,.26,2.95),accent)
			trim.beam(Vector3(x,.84,-6.14),Vector3(1.57,.24,.58),PLASTER)
			trim.beam(Vector3(x,.72,-6.74),Vector3(2.19,1.4,.21),TRIM)
			world.solid(self,Vector3(x,.38,-5.17),Vector3(2.08,.76,3))
		if kind==Sill.Use.HOME: prop(self,MIRROR,Vector3(2.96,0,-6.52))
	else:
		for x: float in [-3.14,0,3.14]:
			_shelf(x,-6.66,kind)
			world.solid(self,Vector3(x,1.32,-6.60),Vector3(2.82,2.64,.66))
		prop(self,DESK,Vector3(2.26,0,-3.62))
		world.solid(self,Vector3(2.26,.42,-3.62),Vector3(2.1,.84,1))

func _shelf(x: float, z: float, kind: int) -> void:
	for side in [-1,1]:
		trim.beam(Vector3(x+side*1.34,1.34,z),Vector3(.16,2.68,.54),TRIM)
	for row in 5:
		var y:=.16+row*.61
		trim.beam(Vector3(x,y,z),Vector3(2.78,.12,.61),TRIM)
		if row==4: break
		for i in 12:
			var h:=.27+.053*posmod(i*7+row,4)
			var paint: Color=TINT[posmod(i*3+kind+row,TINT.size())]
			var at:=Vector3(x+(i-5.5)*.205,y+.06,z)
			trim.beam(at+Vector3.UP*h*.5,Vector3(.185,h,.37),paint)
			trim.beam(at+Vector3(0,.10,.19),Vector3(.17,.023,.02),GOLD)
