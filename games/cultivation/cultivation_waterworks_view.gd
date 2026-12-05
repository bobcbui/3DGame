extends Node3D
const W := preload("res://games/cultivation/cultivation_waterworks.gd")
const Ridge := preload("res://games/cultivation/cultivation_ridge_view.gd")
const Atlas := Ridge.Atlas
const Road := Ridge.Road
const Room := Ridge.Room
const Field := Ridge.Field
const POINTS := {"millworks":W.GATE,"linen":W.RACK,"waterdoor":W.DOOR,"pond":W.POND}
var origin:=Vector2.ZERO
var kind: String
var repairs: Node3D
var door_leaf: Node3D
var wheel: Node3D
var gate: Node3D
var knot: Node3D
var paper: Node3D
var channels: Array[MeshInstance3D]=[]
var gate_level:=0
var restored:=false
var elapsed:=0.0
static var water: ShaderMaterial

static func place(view,chunk: Node3D,start: Vector2) -> void:
	for id: String in POINTS:
		var p: Vector2=POINTS[id]
		if not Rect2(start,Atlas.CHUNK).has_point(p): continue
		var scene=new()
		scene.name="Waterworks_"+id
		scene.origin=p
		scene.kind=id
		scene.position=Vector3(p.x-start.x,Atlas.height(p),p.y-start.y)
		chunk.add_child(scene)
		scene.build()
		view.water_nodes[id]=scene
		scene.sync(view.water_gate,view.water_restored,view.water_door_open)

func loc(p: Vector2,offset:=0.0) -> Vector3:
	return Vector3(p.x-origin.x,Atlas.height(p)-Atlas.height(origin)+offset,p.y-origin.y)

static func wood(parent: Node3D,at: Vector3,size: Vector3,color: String) -> MeshInstance3D:
	return Road._block(parent,at,size,Room.material(color))

static func rod(parent: Node3D,a: Vector3,b: Vector3,r: float,color: String) -> void:
	Road._rod(parent,a,b,r,Room.material(color))

const Hook := preload("res://games/cultivation/cultivation_vine_hook.gd")

static func stream_material() -> ShaderMaterial:
	if water==null:
		water=ShaderMaterial.new()
		water.shader=preload("res://games/cultivation/assets/huawu_channel.gdshader")
	return water

func build() -> void:
	match kind:
		"millworks":
			var p:=loc(W.WHEEL,2.70)
			wheel=Node3D.new()
			wheel.name="RiverWheel"
			add_child(wheel)
			wheel.position=p
			for side: float in [-.5,.5]:
				for i in 14:
					var a:=Vector3(side,2.35*cos(i*TAU/14),2.35*sin(i*TAU/14))
					var b:=Vector3(side,2.35*cos((i+1)*TAU/14),2.35*sin((i+1)*TAU/14))
					rod(wheel,a,b,.093,"78543e")
					if i%2==0: rod(wheel,Vector3.RIGHT*side,a,.079,"a97c52")
				rod(self,p+Vector3(side*1.9,-2.7,-.8),p+Vector3.RIGHT*side*1.9,.15,"735742")
				rod(self,p+Vector3(side*1.9,-2.7,.8),p+Vector3.RIGHT*side*1.9,.15,"735742")
			repairs=Node3D.new()
			wheel.add_child(repairs)
			for i in 14:
				var patched:=i in [1,2,10]
				var blade:=wood(repairs if patched else wheel,Vector3(0,2.32*cos(i*TAU/14),2.32*sin(i*TAU/14)),Vector3(1.35,.15,.55),"608f89" if patched else "b18859")
				blade.rotation.x=i*TAU/14
			for x: float in [-1.16,1.16]:
				rod(repairs,Vector3.RIGHT*(x-.17),Vector3.RIGHT*(x+.17),.31,"548e89")
				rod(repairs,Vector3.RIGHT*(x-.05),Vector3.RIGHT*(x+.05),.35,"bd9e6e")
			rod(self,p+Vector3.LEFT*1.7,p+Vector3.RIGHT*1.7,.15,"645a4d")
			for side: float in [-.85,.85]:
				rod(self,Vector3(side,-.25,0),Vector3(side,2.9,0),.105,"715b43")
			wood(self,Vector3(0,2.85,0),Vector3(2.1,.22,.32),"aa8760")
			gate=Node3D.new()
			add_child(gate)
			for i in 5: wood(gate,Vector3(0,.26+i*.24,0),Vector3(1.56,.23,.16),"95714c")
			knot=Hook.mount(gate,Vector3(0,1.49,.19))
			# Each channel remains visible as a dry trough when its water is diverted.
			channel([W.GATE,Vector2(378,-94),Vector2(386,-96)],1.0)
			channel([W.GATE,Vector2(375,-88),Vector2(371,-86)],.78)
			channel([W.GATE,Vector2(375,-91.5),W.WHEEL+Vector2(0,1.8)],.95)
			channel([W.WHEEL,Vector2(378,-86),Vector2(359,-83),Vector2(338,-82),W.DITCH,Vector2(315,-92)],.74)
			var carpenter=Room.Avatar.spawn_in_world(self,Room.Profile.seeded_character("huawu_water_carpenter",{"name":"水车木匠"}))
			carpenter.enable_outdoor_fabric()
			carpenter.position=loc(W.WHEEL+Vector2(-2,2.1))
		"linen":
			paper=Node3D.new()
			add_child(paper)
			for i in 2: rod(paper,Vector3(i*3.5,-.2,0),Vector3(i*3.5,2.35,0),.10,"896848")
			rod(paper,Vector3(-.2,2.25,0),Vector3(3.7,2.25,0),.075,"997453")
			for i in 4:
				var cloth:=wood(paper,Vector3(.43+i*.83,1.58,.04),Vector3(.71,1.32,.035),["7aaea5","84abbc","8dabab","83b9b8"][i])
				cloth.rotation.z=.04*sin(i)
			var dyer=Room.Avatar.spawn_in_world(paper,Room.Profile.seeded_character("huawu_dyer",{"name":"绯蓼染娘"}))
			dyer.enable_outdoor_fabric()
			dyer.position=loc(W.RACK+Vector2(-1.3,1.4))
		"waterdoor":
			rotation.y=1.41
			for side: float in [-1.37,1.37]:
				wood(self,Vector3(side,1.75,0),Vector3(.55,3.6,1.1),"69857c")
			wood(self,Vector3(0,3.61,0),Vector3(3.45,.64,1.22),"80968a")
			door_leaf=wood(self,Vector3(0,1.55,-.40),Vector3(2.25,3.15,.14),"506b64")
			wood(self,Vector3(0,1.55,-1.55),Vector3(2.5,3.5,.2),"213c3d")
			for side: float in [-1.1,1.1]:
				wood(self,Vector3(side,1.55,-.88),Vector3(.23,3.18,1.55),"47635d")
			for i in 3:
				wood(door_leaf,Vector3(-.35+i*.28,.2+i*.2,.09),Vector3(.48,.048,.029),"accbc0")
			for i in 3: wood(self,Vector3(1.38,1.1+i*.37,.59),Vector3(.46,.042,.03),"a3d3c6")
		"pond":
			var surface:=MeshInstance3D.new()
			var pool:=CylinderMesh.new()
			pool.top_radius=1
			pool.bottom_radius=1
			pool.height=.025
			pool.radial_segments=64
			surface.mesh=pool
			surface.scale=Vector3(W.RADII.x*1.12,1,W.RADII.y*1.12)
			surface.position.y=W.WATER-Atlas.height(origin)
			surface.material_override=stream_material()
			add_child(surface)
			channel([Vector2(850,-78),Vector2(846,-76),W.POND+Vector2(6,0)],1.3)
			channels[0].show()

func channel(points: Array,width: float) -> void:
	var sheet:=SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	var distance:=0.0
	for j in range(1,points.size()):
		var a: Vector2=points[j-1]
		var b: Vector2=points[j]
		var steps:=maxi(1,ceili(a.distance_to(b)/1.65))
		var side:=a.direction_to(b).orthogonal()
		var edge:=Vector3(side.x,0,side.y)*width*.5
		for i in steps:
			var p:=loc(a.lerp(b,float(i)/steps),.18)
			var q:=loc(a.lerp(b,float(i+1)/steps),.18)
			var length:=p.distance_to(q)
			for signum: float in [-1,1]:
				rod(self,p+edge*signum,q+edge*signum,.09,"99876a")
			var bed:=wood(self,(p+q)*.5-Vector3.UP*.09,Vector3(width,.12,length+.05),"826d50")
			bed.basis=Basis.looking_at(q-p)
			var vs:=[p-edge,p+edge,q-edge,q+edge]
			for index in [0,1,2,2,1,3]:
				sheet.set_normal(Vector3.UP)
				sheet.set_uv(Vector2(index%2,distance+(length if index>=2 else 0.0)))
				sheet.add_vertex(vs[index])
			distance+=length
	var node:=MeshInstance3D.new()
	node.mesh=sheet.commit()
	node.material_override=stream_material()
	add_child(node)
	channels.append(node)

func sync(level: int,fixed: bool,door_open: bool) -> void:
	if door_leaf: door_leaf.position.x=-1.94 if door_open else 0.0
	gate_level=level
	restored=fixed
	if wheel:
		repairs.visible=fixed
		gate.position.y=level*.40
		for i in channels.size(): channels[i].visible=[level==0 or level==3,level==1 or level==3,level==2,fixed][i]
	if paper: paper.visible=fixed
	set_process(wheel!=null)

func _process(delta: float) -> void:
	elapsed+=delta
	if restored: wheel.rotation.x+=delta*.58
	elif gate_level==2: wheel.rotation.x+=delta*(.20+.24*cos(elapsed*4.2))
