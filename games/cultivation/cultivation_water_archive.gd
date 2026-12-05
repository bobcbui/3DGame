extends "res://games/cultivation/cultivation_ridge_view.gd"
const W := preload("res://games/cultivation/cultivation_waterworks.gd")
const Mill := preload("res://games/cultivation/cultivation_waterworks_view.gd")
var dam: Node3D
var drawing: Node3D
var catch_ring: Node3D
var runoff: MeshInstance3D
var tailwater: MeshInstance3D
var stop_beam: Node3D

func build(open: bool,taken: bool) -> void:
	structure=Node3D.new()
	add_child(structure)
	plank(Vector3(0,-.25,0),Vector3(17,.50,15.6),"75877f",true)
	for z: float in [-7.65,7.65]:
		plank(Vector3(0,2.1,z),Vector3(17,4.4,.55),"435f5c",true)
	for x: float in [-8.3,8.3]:
		plank(Vector3(x,2.1,0),Vector3(.45,4.4,15.6),"415b59",true)
		for i in 6:
			rock(Vector3(x,-.08,i*2.6-6.5),Vector3(1.3,3.8+.83*sin(i),3.15),i%3)
	# The doorway remains visible from the far end of the gallery.
	for x: float in [-1.39,1.39]: plank(Vector3(x,1.58,7.25),Vector3(.43,3.22,.45),"90a195")
	plank(Vector3(0,3.2,7.25),Vector3(3.28,.46,.5),"93a799")
	plank(Vector3(0,1.49,7.31),Vector3(2.35,2.93,.11),"b2d4c3")
	for i in 4: plank(Vector3(-7.99,.83+i*.16,4.5-i*1.45),Vector3(.05,.048,1.48),"b1cdbe")
	# The sluice separates the gallery from the dry records chamber.
	plank(Vector3(-6,1.32,W.DAM.y),Vector3(2.40,2.64,.75),"576d66",true)
	for span: Vector2 in [Vector2(-7.8,1.25),Vector2(-2.46,4.7),Vector2(5.6,5.7)]:
		plank(Vector3(span.x,2,W.DAM.y),Vector3(span.y,4.05,.75),"576d66",true)
	dam=Node3D.new()
	var room:=structure
	structure.add_child(dam)
	structure=dam
	var plug:=plank(Vector3(W.DAM.x,1.40,W.DAM.y),Vector3(3.15,2.9,1.25),"6b7269",true)
	plug.get_child(0).collision_layer=1|(1<<22)
	for i in 5:
		rock(Vector3(W.DAM.x+(i%3-1)*.80,floori(i/3.)*.95,W.DAM.y+.25),Vector3(1.9,1.8,1.35),i%3)
	structure=room
	var bottom:=Vector3(-6,-.24,5.45)
	var top:=Vector3(-6,3.18,-.86)
	floor_between(bottom,top,2.12,"a1825f")
	for i in 14:
		var step:=bottom.lerp(top,i/13.0)
		beam(step+Vector3.LEFT*.99,step+Vector3.RIGHT*.99,.055,"bc9b71")
	floor_between(top,Vector3(-6,3.18,-4.35),2.12,"ac8c63")
	for z: float in [-1.15,-2.4,-4.0]:
		beam(Vector3(-6.92,-.08,z),Vector3(-6.92,3.93,z),.105,"715b48")
	beam(Vector3(-6.92,3.93,-4.0),Vector3(-6.92,3.93,-.95),.065,"bea074")
	# A tall opening above the maintenance gallery gives access to its rear stop.
	catch_ring=Mill.Hook.mount(self,Vector3(W.LEVER.x,4.12,W.LEVER.y))
	stop_beam=Node3D.new()
	room.add_child(stop_beam)
	stop_beam.position=Vector3(-5.95,3.72,-3.8)
	Mill.rod(stop_beam,Vector3.ZERO,Vector3(1.52,.17,0),.135,"917352")
	drawing=Node3D.new()
	room.add_child(drawing)
	drawing.position=Vector3(W.SCROLL.x,.75,W.SCROLL.y)
	plank(Vector3(W.SCROLL.x,.38,W.SCROLL.y),Vector3(1.72,.74,.82),"827564",true)
	Mill.wood(drawing,Vector3.UP*.05,Vector3(1.15,.055,.71),"eed9a0")
	for i in 6: Mill.wood(drawing,Vector3((i-2)*.14,.082,.05*sin(i)),Vector3(.02,.009,.37),"537b79")
	for i in 3:
		plank(Vector3(3+i*.9,.58+i*.25,-7.34),Vector3(2.7,.055,.05),"a8d2c3")
	tailwater=plank(Vector3(1,.19,-1.02),Vector3(3.6,.08,1.93),"598881")
	tailwater.material_override=Mill.stream_material()
	runoff=plank(Vector3(1,.052,-3.9),Vector3(1.85,.045,5.0),"66a39e")
	runoff.material_override=Mill.stream_material()
	for p: Vector3 in [Vector3(-6,3.8,-1.4),Vector3(2,1.5,-6.9),Vector3(2,1.6,5.8)]:
		var light:=OmniLight3D.new()
		room.add_child(light)
		light.position=p
		light.light_color=Color("ffda94")
		light.omni_range=6
		light.light_energy=1.1
		Road._drum(room,p,.18,.21,.39,Room.material("e0ad6a"),9)
	sync_state(open,taken)

func sync_state(open: bool,taken: bool) -> void:
	dam.visible=not open
	for body: StaticBody3D in dam.find_children("*","StaticBody3D",true,false):
		body.collision_layer=0 if open else 1|(1<<22)
	drawing.visible=not taken
	stop_beam.rotation.z=1.05 if open else 0.0
	tailwater.visible=not open
	runoff.visible=open
	catch_ring.visible=not open
