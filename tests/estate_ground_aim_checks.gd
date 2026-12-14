extends SceneTree
## Standalone physics fixture for the vault's default camera, rear wall and
## Elder capsule. It does not instantiate the world, player model or inventory.
const Area:=preload("res://games/princess/estate_skill_area.gd")
const BASE:=Vector3(0,-360,0)
const Vault:={"BASE":BASE}
const CHEST:=1.65*.78

class Wildling extends CharacterBody3D:
	const LAYER:=1<<4
	var health:=500

var player:=CharacterBody3D.new()
var camera:=Camera3D.new()
var _wildlings:Array[Wildling]=[]
var combat
var estate
var dungeons
var outside:Node
var arena:Node
var viewport:Rect2
var yaw:=0.
var equipped:=1

func _initialize() -> void:
	_run.call_deferred()

func get_viewport() -> Viewport: return root
func active() -> bool: return true
func skill(_slot:int) -> Array: return ["",0.,25. if equipped==1 else 28.]
func valid_target(_game,body:Wildling) -> bool:
	return body.health>0 and body.is_inside_tree() and not body.is_queued_for_deletion()

func aim_point(body:Wildling) -> Vector3:
	return body.global_position+Vector3.UP*CHEST

func zone_units(_game,area:Area) -> Array[Node3D]:
	var nodes:Array[Node3D]=[]
	for body in _wildlings:
		if area.allowed and valid_target(self,body) and area.covers(aim_point(body)): nodes.append(body)
	return nodes

func _wall(center:Vector3,size:Vector3) -> StaticBody3D:
	var wall:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	col.shape=box
	wall.add_child(col)
	wall.position=BASE+center
	root.add_child(wall)
	return wall

func _actor(z:float) -> Wildling:
	var unit:=Wildling.new()
	unit.collision_layer=Wildling.LAYER
	unit.position=BASE+Vector3(0,.06,z)
	var col:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.47*1.65
	capsule.height=CHEST+.31*1.65
	col.position.y=capsule.height*.5
	col.shape=capsule
	unit.add_child(col)
	root.add_child(unit)
	return unit

func _run() -> void:
	create_timer(4.).timeout.connect(func():quit(1))
	viewport=root.get_visible_rect()
	outside=root
	arena=root
	combat=self
	estate=self
	dungeons=self
	root.add_child(player)
	player.position=BASE+Vector3(0,0,8.5)
	root.add_child(camera)
	camera.fov=68.
	var pivot:=player.position+Vector3(.55,1.45,0.)
	camera.position=pivot+Vector3(0,sin(.15),cos(.15))*3.75
	camera.look_at(pivot)
	_wall(Vector3(0,-.32,0),Vector3(34,.64,34))
	var rear:=_wall(Vector3(0,5,-14.8),Vector3(32,11,.7))
	var foe:=_actor(-8.5)
	_wildlings.append(foe)
	var ally:=_actor(-4.) # An unlisted actor in front must never steal the circle.
	await physics_frame
	await physics_frame
	var cursor:=camera.unproject_position(aim_point(foe))
	var start:=camera.project_ray_origin(cursor)
	var end:=start+camera.project_ray_normal(cursor)*120.
	assert(Area._ray(self,start,end).collider==rear)
	var q:=PhysicsRayQueryParameters3D.create(start,end,1|Wildling.LAYER)
	assert(player.get_world_3d().direct_space_state.intersect_ray(q).collider==ally)
	for weapon in [1,2]:
		equipped=weapon
		var zone:=Area.new()
		zone.setup(self,3,KEY_3,cursor)
		assert(zone.allowed and zone.hit_count==1)
		assert(zone.point.distance_to(BASE+Vector3(0,.12,-8.5))<.002)
		var selected:=zone.point
		zone.reach=8.
		zone.refresh(self)
		assert(zone.allowed and absf((zone.point-player.position).slide(Vector3.UP).length()-8.)<.002)
		zone.reach=skill(3)[2]
		zone.refresh(self)
		foe.position.x=4.
		await physics_frame
		assert(zone.confirm_point(self) and zone.point==selected and not zone.covers(foe.position))
		zone.cursor=camera.unproject_position(aim_point(foe))
		zone.refresh(self)
		assert(zone.allowed and absf(zone.point.x-4.)<.002)
		foe.position.x=0.
		await physics_frame
		zone.free()
	var area:=Area.new()
	area.setup(self,3,KEY_3,cursor)
	for pattern in [Area.Shape.LINE,Area.Shape.FAN]:
		area.shape=pattern
		assert(area._cursor_hit(self,start,end).collider==rear)
	area.shape=Area.Shape.GROUND
	foe.health=0
	area.refresh(self)
	assert(not area.allowed and area.hit_count==0)
	foe.health=500
	foe.hide()
	area.refresh(self)
	assert(not area.allowed)
	foe.show()
	area.refresh(self)
	assert(area.allowed)
	var low:=_wall(Vector3(0,.5,0),Vector3(5,1,.3))
	await physics_frame
	await physics_frame
	assert(not area.confirm_point(self))
	area.refresh(self)
	assert(not area.allowed and area.covers(foe.position))
	low.free()
	_wall(Vector3(0,3,0),Vector3(5,6,.3))
	await physics_frame
	await physics_frame
	area.refresh(self)
	assert(not area.allowed and not area.covers(foe.position))
	area.cursor=camera.unproject_position(BASE+Vector3(2,0,4))
	area.refresh(self)
	assert(area.allowed and area.point.distance_to(BASE+Vector3(2,.12,4))<.002)
	print("ESTATE_GROUND_AIM_OK staff, bow, actor filtering, range, fixed release, walls, free placement")
	quit()
