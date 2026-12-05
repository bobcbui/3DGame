extends Node3D
const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const Ridge := Atlas.Ridge
const Room := preload("res://games/cultivation/cultivation_market_room.gd")
const Road := Room.Road
const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Way := Atlas.Huawu
const RIVER_FALL := Vector2(389,-95)
const BANK := Vector2(377,-96)
const FLOWER_END := Vector2(316,-91)
const POINTS := {"outcrop":Ridge.OUTCROP,"marks":Ridge.FORK,"mill":Ridge.MILL,"cascade":Ridge.FALL,"suspension":Ridge.LOOKOUT,"barrier":Ridge.WALL,"tower":Ridge.LADDER,"cart":Ridge.CART,"brook":RIVER_FALL,"terrace":Room.Streets.INN,"walkway":BANK}
const VineHook := preload("res://games/cultivation/cultivation_vine_hook.gd")
var vine_knot: Node3D
var kind := ""
var anchor := Vector2.ZERO
var structure: Node3D
var revision := -1

static func place(view, chunk: Node3D, start: Vector2) -> void:
	var bounds:=Rect2(start,Atlas.CHUNK)
	for id: String in POINTS:
		var at: Vector2=POINTS[id]
		if not bounds.has_point(at): continue
		var node = new()
		node.kind=id
		node.anchor=at
		node.name="Pine_"+id
		node.position=Vector3(at.x-start.x,Atlas.height(at),at.y-start.y)
		chunk.add_child(node)
		view.ridge_nodes[id]=node
		node.refresh(view.ridge_flags)

func refresh(flags: Dictionary) -> void:
	var condition := str({"outcrop":"outcrop","barrier":"breached","tower":"lowered","terrace":"terrace","walkway":"walkway"}.get(kind,""))
	var state := int(flags.has(condition))
	if kind=="barrier" and flags.has("mined"): state=2
	if revision==state: return
	revision=state
	if is_instance_valid(structure):
		remove_child(structure)
		structure.queue_free()
	structure=Node3D.new()
	add_child(structure)
	match kind:
		"marks":
			for p: Vector2 in [Ridge.FORK,Vector2(906,-96),Vector2(892,-90),Vector2(858,-90)]:
				var at:=local(p+Vector2(0,2.6))
				Road._drum(structure,at+Vector3.UP*1.15,.36,.51,2.5,Room.material("70533d"),11)
				for i in 3:
					var cut:=Road._block(structure,at+Vector3(.31,.97+i*.19,-.18),Vector3(.13,.065,.35),Room.material("f0c389"))
					cut.rotation.z=.22
		"mill":
			var avatar=Room.Avatar.spawn_in_world(structure,Room.Profile.seeded_character("pine_forester",{"name":"守林人 · 青箬"}))
			avatar.enable_outdoor_fabric()
			avatar.position=Vector3(0,0,-.75)
			for i in 6:
				var at:=Vector3(-3,.26+floori(i/3.)*.47,(i%3)*.54)
				Road._rod(structure,at,at+Vector3.LEFT*3.7,.28,Room.material("986b43"))
				Road._rod(structure,at,at+Vector3.RIGHT*.025,.23,Room.material("debd86"))
			for x: float in [-3.8,1.8]:
				beam(Vector3(x,0,-2.4),Vector3(x,3.3,-2.4),.17,"805c43")
			var awning:=plank(Vector3(-1,3.3,-2.65),Vector3(6.4,.15,2.3),"5c8074")
			awning.rotation.x=-.18
		"suspension": bridge()
		"cascade","brook": waterfall(11.0 if kind=="cascade" else 12.0)
		"tower":
			tower(state==1)
			if state==0: vine_knot=VineHook.mount(structure,Vector3(0,2.65,.68))
		"outcrop":
			rock(Vector3.ZERO,Vector3(3.5,1.2,3),0)
			if state==0:
				for i in 7:
					var shard:=Road._drum(structure,Vector3(cos(i)*.58,1.05,sin(i)*.5),.065,.20,.85,Room.material("7bc7c9"),5)
					shard.rotation.z=.47*cos(i)
		"barrier":
			if state==0:
				var slab:=plank(Vector3(0,1.95,0),Vector3(1.55,4.5,6.9),"817e70",true)
				slab.name="WeatheredWall"
				slab.get_child(0).collision_layer=1|(1<<22)
				for i in 9:
					var stone:=Road._round(structure,Vector3(.25*sin(i),1.3+(i%3)*1.05,-2.4+floori(i/3.)*2.3),Vector3(2.25,2.6,2.8),Room.material(["8d9287","a19d89","888f80"][i%3]))
					stone.rotation.y=i*.44
				for i in 6:
					beam(Vector3(.80,3.9-i*.48,.3*sin(i)),Vector3(.80,3.45-i*.48,.3*sin(i+1)),.044,"ddbc82")
			elif state==1:
				for i in 7:
					var ore:=Road._drum(structure,Vector3(cos(i)*.72,.32,sin(i)*.66),.09,.26,.85,Room.material("78bdc1"),5)
					ore.rotation.z=.4*cos(i)
		"cart":
			vine_knot=VineHook.mount(structure,Vector3(0,1.1,1.05))
			Road._build_cart(structure,Room.material("7c513b"),Room.material("b28b60"),Room.material("53666a"),Room.material("bd9864"),Room.material("edce8c"),false)
			for i in 4:
				beam(Vector3((i%2-.5)*.45,.88+floori(i/2.)*.38,-1.1),Vector3((i%2-.5)*.45,.88+floori(i/2.)*.38,1.1),.22,"a17d54")
		"terrace":
			if state==1:
				plank(Vector3(1.35,3.33,5.55),Vector3(5,.2,3.5),"b68b60",true)
				for x: float in [-.99,3.69]:
					for z: float in [4.1,7.15]: beam(Vector3(x,-.8,z),Vector3(x,4.40,z),.11,"876949")
				beam(Vector3(-.99,4.4,7.15),Vector3(3.69,4.4,7.15),.075,"b89165")
				beam(Vector3(3.69,4.4,4.1),Vector3(3.69,4.4,7.15),.075,"b89165")
		"walkway":
			if state==1: boardwalk()

func local(p: Vector2) -> Vector3:
	return Vector3(p.x-anchor.x,Atlas.height(p)-Atlas.height(anchor),p.y-anchor.y)

func plank(at: Vector3, size: Vector3, tint: String, solid:=false) -> MeshInstance3D:
	var piece:=Road._block(structure,at,size,Room.material(tint))
	if solid:
		var body:=StaticBody3D.new()
		piece.add_child(body)
		var collider:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=size
		collider.shape=box
		body.add_child(collider)
	return piece

func beam(a: Vector3,b: Vector3,r: float,tint: String) -> void:
	Road._rod(structure,a,b,r,Room.material(tint))

func floor_between(a: Vector3,b: Vector3,width: float,tint: String,solid:=true) -> void:
	var mid:=(a+b)*.5-Vector3.UP*.10
	var length:=a.distance_to(b)+.035
	var piece:=plank(mid,Vector3(width,.20,length),tint)
	piece.basis=Basis.looking_at(b-a,Vector3.UP)
	if solid:
		walking_surface(piece,width,length)

static func walking_surface(piece: Node3D,width: float,length: float) -> void:
	# A lowered ladder can pass over the player. Only its upper face is walkable.
	var left:=Vector3(-width*.5,.10,-length*.5)
	var right:=Vector3.RIGHT*width
	var along:=Vector3.BACK*length
	var shape:=ConcavePolygonShape3D.new()
	shape.set_faces(PackedVector3Array([left,left+right,left+along,left+along,left+right,left+right+along]))
	var body:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	piece.add_child(body)
	body.add_child(collider)

func bridge() -> void:
	var east:=Atlas.height(Ridge.BRIDGE_A)+.09
	var west:=Atlas.height(Ridge.BRIDGE_B)+.09
	var base:=Atlas.height(anchor)
	for i in 40:
		var x:=Ridge.BRIDGE_B.x+i*.6
		var a:=Vector3(x-anchor.x,Ridge.bridge_top(x,east,west)-base,0)
		var b:=Vector3(x+.6-anchor.x,Ridge.bridge_top(x+.6,east,west)-base,0)
		floor_between(a,b,2.4,["ae885f","a17b54","bb936a"][i%3])
		for side: float in [-1,1]:
			var offset:=Vector3(0,.98,side*1.18)
			beam(a+offset,b+offset,.018,"495962")
			if i%4==0: beam(a+offset,a+Vector3.BACK*side*1.18,.038,"636d6a")
	var links:=MultiMesh.new()
	links.transform_format=MultiMesh.TRANSFORM_3D
	var ring:=TorusMesh.new()
	ring.inner_radius=.071
	ring.outer_radius=.113
	ring.rings=12
	ring.ring_segments=6
	ring.material=Room.material("4e5c60")
	links.mesh=ring
	links.instance_count=320
	for i in 160:
		var x:=Ridge.BRIDGE_B.x+i*.15
		var pose:=Basis(Vector3.RIGHT,1.21 if i%2==0 else .22).scaled_local(Vector3(1.16,1,.73))
		for j in 2:
			links.set_instance_transform(i*2+j,Transform3D(pose,Vector3(x-anchor.x,Ridge.bridge_top(x,east,west)-base+.98,(j*2-1)*1.18)))
	var chain:=MultiMeshInstance3D.new()
	chain.multimesh=links
	structure.add_child(chain)
	for end: Vector2 in [Ridge.BRIDGE_A,Ridge.BRIDGE_B]:
		for side: float in [-1,1]:
			var at:=local(end)+Vector3.BACK*1.28*side
			beam(at-Vector3.UP*.2,at+Vector3.UP*1.62,.12,"826345")

func tower(open: bool) -> void:
	var deck:=Vector3(0,4.1,-1.8)
	plank(deck-Vector3.UP*.10,Vector3(3.8,.20,3.8),"ab815a",true)
	for x: float in [-1.65,1.65]:
		for z: float in [-3.3,-.16]: beam(Vector3(x,-1,z),Vector3(x,4.85,z),.13,"805d42")
		beam(Vector3(x,4.85,-3.3),Vector3(x,4.85,-.16),.07,"a98056")
	var bottom:=local(anchor+Vector2(0,8))-Vector3.UP*.32 if open else Vector3(0,2.45,.68)
	var top:=Vector3(0,4.11,.13)
	for side: float in [-.78,.78]: beam(bottom+Vector3.RIGHT*side,top+Vector3.RIGHT*side,.08,"7f624b")
	for i in 15:
		var p:=bottom.lerp(top,i/14.0)
		beam(p+Vector3.LEFT*.8,p+Vector3.RIGHT*.8,.077,"b78e5e")
	if open:
		floor_between(bottom,top,1.53,"9d7957")

func boardwalk() -> void:
	var points: Array[Vector2]=[BANK,Vector2(359,-86),Vector2(335,-85),FLOWER_END]
	for j in range(1,points.size()):
		var a:=points[j-1]
		var b:=points[j]
		var steps:=ceili(a.distance_to(b)/1.1)
		var side:=a.direction_to(b).orthogonal()
		for i in steps:
			var u:=a.lerp(b,float(i)/steps)
			var v:=a.lerp(b,float(i+1)/steps)
			var p:=local(u)+Vector3.UP*(.08+minf(1,minf(u.distance_to(BANK),u.distance_to(FLOWER_END))/4)*.55)
			var q:=local(v)+Vector3.UP*(.08+minf(1,minf(v.distance_to(BANK),v.distance_to(FLOWER_END))/4)*.55)
			floor_between(p,q,2.15,"af8b64" if i%3 else "bc976c")
			if i%4==0:
				var post:=p+Vector3(side.x,0,side.y)
				beam(post-Vector3.UP*1.3,post+Vector3.UP*.74,.09,"795f4c")

func rock(foot: Vector3, dimensions: Vector3, variation: int) -> void:
	var node:=MeshInstance3D.new()
	node.mesh=Field.mesh(Field.Model.STONES,variation)
	var bounds:=node.mesh.get_aabb()
	node.scale=dimensions/bounds.size
	node.position=foot-(bounds.position+Vector3(bounds.size.x*.5,0,bounds.size.z*.5))*node.scale
	structure.add_child(node)

func curtain(upper: Vector3, lower: Vector3, width: float, paint: Material) -> void:
	var sheet:=SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 13:
		var t:=row/12.0
		var center:=upper.lerp(lower,t)
		center.y=lerpf(upper.y,lower.y,t*t)
		center.z+=.48*sin(PI*t)
		for i in 9:
			var u:=i/8.0
			var p:=center+Vector3((u-.5)*width*(.79+.21*t),.12*sin(7*u)*(1-t),.10*cos(u*11+t*4))
			sheet.set_uv(Vector2(u,1-t))
			sheet.set_normal(Vector3.BACK)
			sheet.add_vertex(p)
	for row in 12:
		for i in 8:
			var a:=row*9+i
			for index in [a,a+1,a+9,a+1,a+10,a+9]: sheet.add_index(index)
	var node:=MeshInstance3D.new()
	node.mesh=sheet.commit()
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	structure.add_child(node)

func waterfall(h: float) -> void:
	if kind=="brook": structure.rotation.y=-1.12
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://games/cultivation/assets/yunling_cascade.gdshader")
	rock(Vector3(0,-.7,-2.4),Vector3(11,h*.71,6.8),1)
	rock(Vector3(-.9,h*.39,-3.15),Vector3(8,h*.64,4.9),0)
	rock(Vector3(2.9,-.6,.15),Vector3(5,h*.46,4.1),2)
	rock(Vector3(-4.6,-.5,1.22),Vector3(3.7,h*.41,3.5),0)
	curtain(Vector3(-.6,h*.91,-1.91),Vector3(-.45,h*.41,.19),3.8,paint)
	curtain(Vector3(-.5,h*.43,.12),Vector3(.24,.15,1.88),4.9,paint)
	curtain(Vector3(2.25,h*.36,.66),Vector3(2.85,.12,2.23),1.12,paint)
	for i in 4:
		rock(Vector3((i-1.5)*2.6,-.4,3.2+.49*sin(i)),Vector3(1.45,.86,1.5),i%3)
	# Pool and foam trace the foot of the fall.
	Road._round(structure,Vector3(0,.05,1.35),Vector3(8.4,.33,5.3),Room.material("64aaab"))
	for i in 11: Road._round(structure,Vector3((i-5)*.55,.24,1+.36*sin(i)),Vector3(.93,.27,.8),Room.material("c2e8db"))
	var voice:=AudioStreamPlayer3D.new()
	voice.stream=preload("res://games/cultivation/assets/audio/pine_falls.wav")
	voice.max_distance=52
	voice.unit_size=8
	voice.volume_db=-10
	structure.add_child(voice)
	voice.play()
