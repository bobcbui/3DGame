extends RefCounted
const View := preload("res://games/cultivation/cultivation_chapter_view.gd")
const Motion := preload("res://scripts/character_motion.gd")

static func mount(avatar: MorphAvatar, role: String) -> void:
	var hips := _bone(avatar,"J_Bip_C_Hips","HerbSatchel" if role=="sect_pharmacist" else "ForgeApron")
	var leather := View._paint(Color("854d38") if role=="kiln_apprentice" else Color("61745d"))
	var piping := View._paint(Color("d2a66b"))
	if role == "sect_pharmacist":
		var pack := View._anchor(hips,"DividedBag",Vector3(.183,-.025,-.145))
		pack.rotation = Vector3(0,-.46,-.12)
		var catalog := preload("res://assets/characters/equipment/accessories.res")
		var bag := MeshInstance3D.new()
		bag.mesh = catalog.get_item_mesh(catalog.find_item_by_name("herb_mugwort"))
		bag.scale = Vector3(1.32,1.16,1.18)
		pack.add_child(bag)
		for i in 3:
			var x := (i-1)*.052
			_padded(pack,Vector3(x,-.017,-.075),Vector3(.056,.08,.053),View._paint([Color("9a9e65"),Color("a58865"),Color("708876")][i]))
			View._drum(pack,Vector3(x,.046,-.068),.012,.014,.065,piping,8)
		var hand := _bone(avatar,"J_Bip_R_Hand","SortingHerbs")
		var bunch := View._anchor(hand,"Handful",Vector3.ZERO)
		bunch.transform = Motion.RIGHT_WEAPON_GRIP
		for i in 3:
			var tip := Vector3((i-1)*.047,.134+i*.012,.015*i)
			_rod(bunch,Vector3(0,-.045,0),tip,.0036,leather)
			var blade := View._drum(bunch,tip,.004,.019,.050,piping,7)
			blade.rotation.z = (i-1)*.36
		avatar.motion.set_right_weapon(hand)
		avatar.motion.gesture = Motion.Gesture.TURN_HERBS
	else:
		var surf := SurfaceTool.new()
		surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 7:
			var t := float(j)/6.0
			for i in 13:
				var angle := lerpf(-1.25,1.25,float(i)/12.0)
				var x := sin(angle)*lerpf(.159,.235,t)
				var z := -cos(angle)*(lerpf(.14,.25,t)+.009*cos(angle*12.0)*t) - .022
				surf.set_normal(Vector3(sin(angle),0,-cos(angle)))
				surf.add_vertex(Vector3(x,.089-t*.38+.018*absf(sin(angle))*t,z))
		for j in 6:
			for i in 12:
				var a := j*13+i
				for k: int in [a,a+1,a+14,a,a+14,a+13]:
					surf.add_index(k)
		leather.cull_mode = BaseMaterial3D.CULL_DISABLED
		View._mesh(hips,surf.commit(),Vector3.ZERO,leather)
		var edge := View._paint(Color("a9704d"))
		var pocket := View._anchor(hips,"StitchedPocket",Vector3(.040,-.058,-.219))
		pocket.rotation.x = .28
		View._box(pocket,Vector3.ZERO,Vector3(.093,.085,.012),edge)
		View._box(pocket,Vector3(0,.037,-.008),Vector3(.096,.011,.010),piping)
		for i in 10:
			var a := -.98 + i*.196
			var b := a+.196
			_rod(hips,Vector3(.16*sin(a),.074,-.15*cos(a)-.025),Vector3(.16*sin(b),.074,-.15*cos(b)-.025),.011,edge)
		for x: float in [-.038,.038]:
			_padded(pocket,Vector3(x,.026,-.012),Vector3(.009,.009,.007),piping)
		for side: String in ["L","R"]:
			var cuff := _bone(avatar,"J_Bip_%s_LowerArm"%side,"RolledCuff"+side)
			var cotton := View._paint(Color("bec2ae"))
			for i in 2:
				var direction := -1.0 if side=="L" else 1.0
				var roll := View._drum(cuff,Vector3(direction*(.045+i*.019),0,0),.057-i*.003,.055,.025,cotton,16)
				roll.rotation.z = PI*.5
		var hand := _bone(avatar,"J_Bip_R_Hand","FireTongs")
		var tools := View._anchor(hand,"Tongs",Vector3.ZERO)
		tools.transform = Motion.RIGHT_WEAPON_GRIP
		var iron := View._paint(Color("414849"))
		for side: float in [-1.,1.]:
			_rod(tools,Vector3(side*.020,-.091,0),Vector3(0,.078,0),.009,leather)
			_rod(tools,Vector3(0,.078,0),Vector3(-side*.032,.258,0),.007,iron)
			_rod(tools,Vector3(-side*.032,.258,0),Vector3(-side*.011,.302,0),.008,iron)
		avatar.motion.set_right_weapon(hand)
		avatar.motion.gesture = Motion.Gesture.RAKE_COALS
	for piece: MeshInstance3D in avatar.skeleton.find_children("*","MeshInstance3D",true,false):
		piece.layers = avatar.render_layer

static func _bone(avatar: MorphAvatar, bone: String, title: String) -> BoneAttachment3D:
	var holder := BoneAttachment3D.new()
	holder.name = title
	holder.bone_name = bone
	avatar.skeleton.add_child(holder)
	return holder

static func _padded(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = .5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 5
	View._mesh(parent,mesh,at,paint).scale = size * 1.38

static func _rod(parent: Node3D,a: Vector3,b: Vector3,radius: float,paint: Material) -> void:
	var rod := View._drum(parent,(a+b)*.5,radius,radius,a.distance_to(b),paint,8)
	rod.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
