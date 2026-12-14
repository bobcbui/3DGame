extends SceneTree
const Bars:=preload("res://games/princess/estate_enemy_bars.gd")
const Combat:=preload("res://games/princess/princess_combat.gd")
const Beast:=Bars.Beast
var camera:=Camera3D.new()
var player:=CharacterBody3D.new()
var combat:=Combat.new()

func _initialize() -> void:
	create_timer(10.).timeout.connect(func(): quit(1))
	run.call_deferred()

func spawn(kind:int,p:Vector3) -> Beast:
	var animal:=Beast.new()
	animal.setup(p,kind)
	root.add_child(animal)
	return animal

func run() -> void:
	root.add_child(player)
	root.add_child(camera)
	camera.position=Vector3(0,.8,3)
	var front:=spawn(5,Vector3.ZERO)
	var back:=spawn(4,Vector3(0,0,-4))
	var bars:=Bars.new()
	assert(Bars.crown(front)>1.6 and Bars.crown(back)>2.2)
	assert(bars.tick(front,0.))
	bars.contact(back,48,80)
	var second:=bars._list.back() as Bars.Entry
	await physics_frame
	await physics_frame
	bars.check_sight(self)
	assert(bars._selected.visible and not second.visible)
	# Switching to the occluded monster deliberately keeps its gold strip.
	bars.tick(back,.01)
	bars.check_sight(self)
	assert(bars._selected==second and second.visible and bars._list.size()==1)
	# Releasing Tab preserves the recent hit and rechecks the intervening body.
	bars.tick(null,.01)
	bars.check_sight(self)
	assert(not second.visible)
	front.position.x=4.
	await physics_frame
	bars.tick(null,.2)
	bars.check_sight(self)
	assert(second.visible and second.trailing>0.)
	assert(not bars.tick(null,Bars.HOLD))
	bars.tick(front,0.)
	for i in Bars.LIMIT+3:
		bars.contact(spawn(3,Vector3(i,0,-8)),10,40)
		bars.tick(front,.05)
	assert(bars._list.size()==Bars.LIMIT and bars._selected.unit==front)
	assert(bars.tick(front,Bars.HOLD) and bars._list.size()==1)
	front.free()
	assert(not bars.tick(null,.001))
	print("ESTATE_ENEMY_BARS_OK crown, occlusion, selection, expiry, capacity and teardown")
	quit()
