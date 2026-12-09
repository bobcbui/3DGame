extends Node3D
## Shared attachment points and animations for the first-person weapons.

const Arsenal := preload("res://games/shooter/shooter_arsenal.gd")
const MODEL_PATH := "res://games/shooter/assets/models/"
const SUPPORT_GRIP := Vector3(-0.028, -0.018, -0.29)
const MUZZLE := Vector3(0.0, 0.045, -0.58)
const SIGHT_HEIGHT := 0.118
const MAGAZINE_WELL := Vector3(0.0, -0.010, -0.147)

var _flash: Node3D
var _cycle: Node3D
var _magazine: Node3D
var _magazine_grip: Marker3D
var _rotor: Node3D
var support := SUPPORT_GRIP
var sight_height := SIGHT_HEIGHT

static func make(id: String) -> Node3D:
	var carbine: Node3D=(load(MODEL_PATH+"carbine.scn") as PackedScene).instantiate()
	if id in ["ak","m421","sniper","revolver","auto_pistol"]:
		var field: Node3D=(load("res://games/shooter/shooter_weapon_model.gd") as Script).new()
		field.name=id.to_pascal_case()
		var art: Node3D=load("res://games/princess/assets/estate_%s.glb"%id).instantiate()
		art.name="Carbine"
		field.add_child(art)
		var slide:=Node3D.new()
		slide.name="ActionShutter"
		art.add_child(slide)
		var compact:=id in ["revolver","auto_pistol"]
		field.support=Vector3(-.036,-.059,.025) if compact else SUPPORT_GRIP
		_marker(field,"SupportGrip",field.support)
		_marker(field,"TriggerGrip",Vector3.ZERO)
		_marker(field,"Sight",Vector3(0,SIGHT_HEIGHT,-.075))
		var reach: float={"ak":.61,"m421":.54,"sniper":.83,"revolver":.252,"auto_pistol":.207}[id]
		var muzzle:=_marker(field,"Muzzle",Vector3(0,.054,-reach))
		muzzle.add_child(carbine.get_node("Muzzle/MuzzleFlash").duplicate())
		carbine.free()
		return field
	if id in [Arsenal.CARBINE,Arsenal.CRYSTAL]:
		carbine.name="CrystalCarbine" if id==Arsenal.CRYSTAL else "TrainingCarbine"
		if id==Arsenal.CRYSTAL:
			for part: MeshInstance3D in carbine.find_children("*","MeshInstance3D",true,false):
				if part.mesh==null or part.name=="MuzzleFlash": continue
				for i in part.mesh.get_surface_count():
					var source:=part.get_active_material(i) as StandardMaterial3D
					if source==null or source.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: continue
					var stone:=source.duplicate() as StandardMaterial3D
					stone.albedo_color=stone.albedo_color.lerp(Color("528e92"),.46)
					part.set_surface_override_material(i,stone)
		return carbine
	var model: Node3D=(load("res://games/shooter/shooter_weapon_model.gd") as Script).new()
	var rotary:=id in [Arsenal.ROTARY,Arsenal.EMPLACEMENT]
	model.name="RotaryGun" if rotary else "LightMachineGun"
	model.support=Vector3(-.044,-.021,-.296) if rotary else Vector3(-.030,.001,-.313)
	model.sight_height=.135
	var body:=Node3D.new()
	body.name="Carbine"
	model.add_child(body)
	_mesh(body,"pve_rotary" if rotary else "pve_lmg")
	var shutter:=Node3D.new()
	shutter.name="ActionShutter"
	body.add_child(shutter)
	_marker(model,"TriggerGrip",Vector3.ZERO)
	_marker(model,"SupportGrip",model.support)
	_marker(model,"Sight",Vector3(0,model.sight_height,-.075))
	var nozzle:=_marker(model,"Muzzle",Vector3(0,.046,-.73) if rotary else Vector3(0,.056,-.678))
	nozzle.add_child(carbine.get_node("Muzzle/MuzzleFlash").duplicate())
	carbine.free()
	if rotary:
		var drum:=Node3D.new()
		drum.name="BarrelCluster"
		drum.position=Vector3(0,.046,-.327)
		model.add_child(drum)
		_mesh(drum,"pve_rotor")
	if id!=Arsenal.EMPLACEMENT:
		var magazine:=Node3D.new()
		magazine.name="Magazine"
		magazine.position=MAGAZINE_WELL
		body.add_child(magazine)
		_mesh(magazine,"pve_drum" if rotary else "pve_boxmag")
		_marker(magazine,"MagazineGrip",Vector3(-.058,-.072,-.015))
	return model

static func _mesh(parent: Node3D, asset: String) -> void:
	var part: Node3D=(load(MODEL_PATH+asset+".glb") as PackedScene).instantiate()
	parent.add_child(part)

static func _marker(parent: Node3D, title: String, point: Vector3) -> Marker3D:
	var node:=Marker3D.new()
	node.name=title
	node.position=point
	parent.add_child(node)
	return node

func _ready() -> void:
	_flash = get_node("Muzzle/MuzzleFlash")
	_cycle = get_node("Carbine/ActionShutter")
	_magazine = get_node_or_null("Carbine/Magazine")
	if _magazine: _magazine_grip = _magazine.get_node("MagazineGrip")
	_rotor = get_node_or_null("BarrelCluster")

func set_flash(active: bool) -> void:
	if is_instance_valid(_flash):
		_flash.visible = active

func set_cycle(weight: float) -> void:
	_cycle.position.z = clampf(weight, 0.0, 1.0) * 0.019

func advance_barrels(delta: float, spin: float) -> void:
	if _rotor and spin>0.0:
		_rotor.rotation.z = fposmod(_rotor.rotation.z + delta * spin * TAU * 5.4,TAU)

func set_magazine_pose(offset: Vector3, turn: Vector3, shown: bool = true) -> Vector3:
	if not _magazine: return support
	_magazine.position = MAGAZINE_WELL + offset
	_magazine.rotation = turn
	_magazine.visible = shown
	return _magazine.transform * _magazine_grip.position
