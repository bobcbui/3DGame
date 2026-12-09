extends RefCounted

const Arsenal := preload("res://games/shooter/shooter_arsenal.gd")
const Guns := preload("res://games/shooter/shooter_weapon_model.gd")
const RACK := preload("res://games/princess/assets/estate_practice_rack.glb")
const SWORD := preload("res://games/princess/assets/royal_sword.glb")
const Armory := preload("res://games/princess/estate_armory.gd")
const SLOTS := ["carbine","ak","m421","sniper","machine_gun","rotary","crystal_carbine",
	"auto_pistol","revolver","sword","knife","machete","greatsword"]
var stations: Dictionary[String,Vector3]={}
var center: Vector2

static func title(id: String) -> String:
	return Armory.title(id)

func build(world, site: Vector2) -> void:
	center=site
	for i in SLOTS.size():
		var id: String=SLOTS[i]
		var p: Vector3=world.ground(site+Vector2((i-(SLOTS.size()-1)*.5)*2.2,7.5))
		stations[id]=p
		world.Landmark.place(world.outside,RACK,p)
		world.solid(world.outside,p+Vector3.UP*.48,Vector3(1.55,.96,.59))
		var model: Node3D
		if id in Armory.MELEE:
			model=SWORD.instantiate() if id=="sword" else load("res://games/princess/assets/estate_%s.glb"%id).instantiate()
			model.rotation=Vector3(0,.10,PI*.5)
		else:
			model=Guns.make(id)
			model.rotation.y=PI*.5
		world.outside.add_child(model)
		model.position=p+Vector3(0,1.12,0)
		world._placard(world.outside,title(id),p+Vector3.UP*1.51,Color("ffebbd"),8.0)

func nearest(point: Vector3) -> String:
	if not contains(point): return ""
	var nearest_id:=""
	var best:=1.85*1.85
	for id in stations:
		var d:=point.distance_squared_to(stations[id])
		if d<best:
			best=d
			nearest_id=id
	return nearest_id

func contains(point: Vector3) -> bool:
	return Vector2(point.x,point.z).distance_to(center)<=18.0 and absf(point.y-3.0)<7.0
