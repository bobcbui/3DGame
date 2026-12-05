extends RefCounted

const Road := preload("res://games/cultivation/cultivation_road_view.gd")
const Room := preload("res://games/cultivation/cultivation_market_room.gd")
const Houses := preload("res://games/cultivation/cultivation_houses.gd")

static func dress(house: Node3D,plot: Dictionary) -> void:
	var size := Houses.dimensions(plot.style,plot.variant)
	var bay := Node3D.new()
	bay.position=Vector3(size.x*.31,0,size.y*.5+1.22)
	house.add_child(bay)
	var wood := Room.material("805d47")
	var gold := Room.material("bb9260")
	match plot.style:
		"inn":
			Road._block(bay,Vector3(0,2.55,.06),Vector3(2.86,.14,1.90),Room.material("93816d")).rotation.x=.11
			for x: float in [-1.28,1.28]:
				Road._block(bay,Vector3(x,1.23,.77),Vector3(.13,2.46,.13),wood)
			Road._block(bay,Vector3(0,.77,0),Vector3(2.16,.18,.76),wood)
			for i in 3: Road._drum(bay,Vector3((i-1)*.58,.99,0),.18,.14,.25,gold,9)
		"forge":
			for i in 5:
				Road._rod(bay,Vector3(-.77,.14+floori(i/3.)*.21,(i%3)*.29),Vector3(.77,.14+floori(i/3.)*.21,(i%3)*.29),.13,wood)
			var smoke := CPUParticles3D.new()
			smoke.position=Vector3(size.x*.32,8.70,-size.y*.17)
			smoke.amount=9
			smoke.lifetime=2.6
			smoke.direction=Vector3(.22,1,0)
			smoke.spread=8
			smoke.initial_velocity_min=1.05
			smoke.initial_velocity_max=1.35
			smoke.gravity=Vector3(.10,.12,0)
			smoke.scale_amount_min=.32
			smoke.scale_amount_max=.62
			var gradient:=Gradient.new()
			gradient.colors=PackedColorArray([Color(.49,.45,.41,.48),Color(.74,.72,.70,0)])
			smoke.color_ramp=gradient
			var puff:=SphereMesh.new()
			puff.radial_segments=7
			puff.rings=3
			var mat:=StandardMaterial3D.new()
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.vertex_color_use_as_albedo=true
			puff.material=mat
			smoke.mesh=puff
			house.add_child(smoke)
		"weaver","shop":
			for i in 3:
				Road._block(bay,Vector3((i-1)*.52,.34,0),Vector3(.49,.61,.68),gold)
				Road._block(bay,Vector3((i-1)*.52,.68,0),Vector3(.54,.11,.73),Room.material(["ad6c77","749388","d1ab70"][i]))
		_:
			bay.free()
