extends Node3D

const Book := preload("res://games/cultivation/cultivation_revival_book.gd")
const Road := preload("res://games/cultivation/cultivation_road_view.gd")
const Room := preload("res://games/cultivation/cultivation_market_room.gd")
const Houses := preload("res://games/cultivation/cultivation_houses.gd")
var plots := {}
var pads := {}
var people := {}
var altar: Node3D
var ward: Node3D

func foot(point: Vector2) -> Vector3:
	return Vector3(point.x,get_parent().road_height_at(point.x,point.y),point.y)

func anchor(label: String, point: Vector2) -> Node3D:
	return Road._anchor(self,label,foot(point))

func replace(old: Node3D) -> void:
	if not is_instance_valid(old): return
	old.get_parent().remove_child(old)
	old.queue_free()

func sync(book: Book) -> void:
	for id: String in Book.BUILDINGS:
		var stage := 2 if id in book.repaired else int(id in book.cleared)
		var old: Node3D = plots.get(id)
		if old == null or old.get_meta("stage") != stage:
			replace(old)
			var site: Dictionary = Book.BUILDINGS[id]
			var plot := anchor("Estate_"+id,site.point)
			plot.set_meta("stage",stage)
			plots[id] = plot
			if stage==2:
				Houses.place(plot,site.style,0,Vector3.ZERO,0)
			else:
				ruin(plot,stage,site.style)
			var front := Book.threshold(id)
			var signpost := Road._anchor(plot,"Sign",foot(front)-plot.position+Vector3(1.05,0,-.25))
			Road._block(signpost,Vector3.UP*.49,Vector3(.09,.98,.09),Room.material("846148"))
			Road._block(signpost,Vector3.UP*.9,Vector3(.75,.34,.08),Room.material("477368"))
			Road._caption(signpost,site.title+[" · 废址"," · 待修",""][stage],1.4,Color("ffe8bc"))
	if not book.sworn: return
	for id: String in Book.DISCIPLES:
		var row: Dictionary = Book.DISCIPLES[id]
		var joined := id in book.disciples
		var person: Node3D = people.get(id)
		if person != null and person.get_meta("joined") == joined: continue
		if person != null: replace(person.get_parent())
		person = get_parent()._spawn_actor("revival_"+id, row.home if joined else row.point,
			{"name":row.title+" · "+row.role,"outfit_color":row.color}, .4 if joined else -.65,Color("ffe6bc"))
		person.set_meta("joined",joined)
		people[id] = person
	if not is_instance_valid(altar):
		altar = anchor("SectFormation",Book.CORE)
		Road._drum(altar,Vector3.UP*.16,1.1,1.24,.36,Room.material("788c85"),8)
		Road._drum(altar,Vector3.UP*.48,.62,.74,.44,Room.material("476761"),8)
		Road._caption(altar,"护山阵眼",1.35,Color("ffe8b5"))
	if ward == null or ward.get_meta("mode") != book.mode:
		replace(ward)
		ward = anchor("NorthernWard",Book.BOUNDARY)
		ward.set_meta("mode",book.mode)
		if not book.mode.is_empty(): formation(book.mode)
	for pad: String in Book.PADS:
		var item: String = book.devices.get(pad,"")
		var previous: Node3D = pads.get(pad)
		if previous != null and previous.get_meta("device")==item: continue
		replace(previous)
		var node := anchor("Ward_"+pad,Book.PADS[pad])
		node.set_meta("device",item)
		pads[pad]=node
		device(node,item)
		Road._caption(node,Book.PAD_NAMES[pad]+(" · "+str(Book.DEVICES[item].title) if not item.is_empty() else ""),2.0,Color("ffefc6"))

func ruin(plot: Node3D,stage: int,style: String) -> void:
	var stone := Room.material("938e81")
	var wood := Room.material("886f58")
	var tile := Room.material("627973")
	var size := Houses.dimensions(style,0)
	Road._block(plot,Vector3.UP*.10,Vector3(size.x,.24,size.y),stone)
	for side: float in [-1,1]:
		for end: float in [-1,1]:
			var at:=Vector3(side*(size.x*.5-.32),.24,end*(size.y*.5-.32))
			Road._drum(plot,at+Vector3.UP*.13,.26,.34,.24,stone,8)
			var height:=1.1 if side==end else 1.9
			Road._rod(plot,at,at+Vector3(.13,height,0),.14,wood)
	if stage==0:
		Road._rod(plot,Vector3(-2,.35,1.1),Vector3(2.5,1.4,-.8),.22,wood)
		for i in 10:
			var shard:=Road._block(plot,Vector3(sin(i*2.3)*2.8,.30+(i%3)*.07,cos(i*1.7)*1.8),Vector3(.68,.14,.38),tile)
			shard.rotation.y=i*.59
	else:
		for i in 4: Road._block(plot,Vector3(-2.5,.37+i*.15,0),Vector3(.45,.14,2.8),wood)
		Road._rod(plot,Vector3(2,.30,-1),Vector3(2,2.25,-1),.08,wood)
		Road._block(plot,Vector3(2.32,1.92,-1),Vector3(.65,.49,.06),Room.material("c6a477"))

func device(node: Node3D,item: String) -> void:
	var jade:=Room.material("4d756f")
	var gold:=Room.material("ceaa69")
	Road._drum(node,Vector3.UP*.12,.68,.82,.26,jade,8)
	if item.is_empty(): return
	var light:=Road._material(Book.DEVICES[item].color,true)
	match item:
		"star":
			Road._drum(node,Vector3.UP*.72,.17,.38,.98,jade,6)
			Road._drum(node,Vector3.UP*1.30,.26,.01,.5,light,5)
			Road._drum(node,Vector3.UP*1.68,.01,.26,.27,light,5)
			for i in 4:
				var angle:=i*PI*.5
				Road._rod(node,Vector3.UP*.86,Vector3(cos(angle)*.42,1.45,sin(angle)*.42),.055,gold)
		"frost":
			for x: float in [-.47,.47]: Road._rod(node,Vector3(x,.24,0),Vector3(x,1.75,0),.075,jade)
			Road._rod(node,Vector3(-.67,1.77,0),Vector3(.67,1.77,0),.10,gold)
			for i in 3:
				var x:=(i-1)*.29
				Road._rod(node,Vector3(x,1.75,0),Vector3(x,1.40+i*.07,0),.024,gold)
				Road._drum(node,Vector3(x,1.27+i*.07,0),.07,.16,.23,light,8)
		"thunder":
			Road._drum(node,Vector3.UP*.69,.26,.40,.86,jade,8)
			Road._drum(node,Vector3.UP*1.1,.51,.24,.25,gold,8)
			for i in 3:
				var angle:=i*TAU/3
				Road._rod(node,Vector3(.40*cos(angle),1.12,.40*sin(angle)),Vector3(.21*cos(angle),1.62,.21*sin(angle)),.052,gold)
			Road._round(node,Vector3.UP*1.48,Vector3.ONE*.42,light)

func formation(mode: String) -> void:
	var tint:=Color("97e6d3") if mode=="shelter" else Color("edbd82")
	var paint:=Road._material(tint,true)
	for i in 13:
		var point:=Book.BOUNDARY+Vector2(i-6,0)
		var height:=sin(PI*i/12.0)*1.1
		var base:=foot(point)-ward.position
		Road._round(ward,base+Vector3.UP*(1.03+height),Vector3.ONE*(.12 if i%3 else .22),paint)
		if i in [0,6,12]: Road._rod(ward,base,base+Vector3.UP*(1.03+height),.042,paint)
	for i in 16:
		var a:=Vector3(cos(i*TAU/16),0,sin(i*TAU/16))*.82
		var b:=a.rotated(Vector3.UP,-TAU/16)
		Road._rod(ward,altar.position-ward.position+a+Vector3.UP*.38,altar.position-ward.position+b+Vector3.UP*.38,.032,paint)

func _process(delta: float) -> void:
	var camera:=get_viewport().get_camera_3d()
	if camera == null: return
	for person: Node3D in people.values():
		if not person.get_meta("walking",false) and camera.global_position.distance_squared_to(person.global_position)<625:
			get_parent()._animate_actor(person,delta)
