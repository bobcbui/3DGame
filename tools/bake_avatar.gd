extends SceneTree
## Rebuild all playable rigs and their modular clothing in Godot, offline.
## Run with --headless --script res://tools/bake_avatar.gd
const Lod := preload("res://tools/avatar_lod.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const DIR := "res://assets/characters/"
const NAMES := ["Meadow", "Academy", "Voyager"]
const GOLD := Color("efc580")
const IVORY := Color("fff0da")
const INK := Color("30243b")
const REST_FORMAT := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
var rig: Skeleton3D
var skin: Skin
var base: Node3D
var style: int
var rise: float
var eye: float
var joints := {}
var rests := {}
var failed := false

class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var triangles := PackedInt32Array()
	var changes: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var facial := false

	func add(p: Vector3, n: Vector3, tex: Vector2, dye: Color, joint: int, other := 0, mix := 0., blink := Vector3.ZERO, wide := Vector3.ZERO, arch := Vector3.ZERO) -> void:
		points.append(p)
		normals.append(n.normalized())
		uv.append(tex)
		colors.append(dye)
		bones.append_array(PackedInt32Array([joint, other, 0, 0]))
		weights.append_array(PackedFloat32Array([1.-mix, mix, 0., 0.]))
		if facial:
			changes[0].append(p + blink)
			changes[1].append(p + wide)
			changes[2].append(p + arch)
			changes[3].append(p - arch)

	# Godot uses clockwise front faces. Check the intended normal on each
	# quad so mirrored hands, lids and sleeves have the same winding.
	func quad(row: int) -> void:
		var a := points.size()-1
		var b := a-1
		var c := a-row
		var d := c-1
		if (points[b]-points[a]).cross(points[c]-points[a]).dot(normals[a]) > 0.:
			triangles.append_array(PackedInt32Array([a,c,b, b,c,d]))
		else:
			triangles.append_array(PackedInt32Array([a,b,c, b,d,c]))

	func emit(mesh: ArrayMesh, role: String, dye := Color.WHITE, fitted := false) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = triangles
		var shapes: Array[Array] = []
		if facial:
			for vertices in changes:
				var pose := []
				pose.resize(Mesh.ARRAY_MAX)
				pose[Mesh.ARRAY_VERTEX] = vertices
				pose[Mesh.ARRAY_NORMAL] = normals
				shapes.append(pose)
		if fitted: arrays[Mesh.ARRAY_CUSTOM0] = points.to_byte_array().to_float32_array()
		var cell := .012 if not facial else .008 if "_SKIN" in role else 0.
		var lods := Lod.levels(arrays,cell)
		var levels: Array = mesh.get_meta("character_lods",[])
		levels.append(lods)
		mesh.set_meta("character_lods",levels)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, lods, REST_FORMAT if fitted else 0)
		var paint := StandardMaterial3D.new()
		paint.resource_name = role
		paint.albedo_color = dye
		paint.vertex_color_use_as_albedo = true
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(mesh.get_surface_count()-1, paint)

func _initialize() -> void:
	for i in NAMES.size():
		style = i
		rise = .075 if i == 0 else 0.
		eye = 1.48 + rise
		base = Node3D.new()
		base.name = NAMES[i]
		_skeleton()
		_body()
		_face()
		for j in (3 if style == 2 else 1):
			_hair(j if style == 2 else style)
		var scene := PackedScene.new()
		if scene.pack(base) != OK: failed = true
		_save(scene, NAMES[i]+".scn")
		if style != 2: _wardrobe()
		base.free()
	quit(int(failed))

func _save(resource: Resource, path: String) -> void:
	if ResourceSaver.save(resource, DIR + path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error(path)
		failed = true
	else: print("Baked ", path)

func _mount(label: String, mesh: ArrayMesh) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.skin = skin
	part.skeleton = NodePath("..")
	rig.add_child(part)
	part.owner = base

func _bone(label: String, parent: String, p: Vector3) -> void:
	var id := rig.add_bone(label)
	joints[label] = id
	rests[label] = p
	if not parent.is_empty(): rig.set_bone_parent(id, joints[parent])
	rig.set_bone_rest(id, Transform3D(Basis.IDENTITY, p - Vector3(rests.get(parent, Vector3.ZERO))))

func _skeleton() -> void:
	rig = Skeleton3D.new()
	rig.name = "Skeleton3D"
	base.add_child(rig)
	rig.owner = base
	skin = Skin.new()
	var parent := "Root"
	_bone(parent,"",Vector3.ZERO)
	for row in [["Hips",.94],["Spine",.99],["Chest",1.10],["UpperChest",1.23],["Neck",1.34],["Head",1.43]]:
		var label := "J_Bip_C_" + str(row[0])
		_bone(label,parent,Vector3(0,row[1]+rise,0))
		parent = label
	for s: int in [-1,1]:
		var side := "L" if s < 0 else "R"
		var b := "J_Bip_"+side+"_"
		var sec := "J_Sec_"+side+"_"
		var socket := "J_Adj_"+side+"_EyeSocket"
		_bone(socket,parent,Vector3(.041*s,eye,-.078))
		_bone("J_Adj_"+side+"_FaceEye",socket,rests[socket])
		_bone(sec+"Bust1","J_Bip_C_Chest",Vector3(.055*s,1.18+rise,-.05))
		_bone(b+"Shoulder","J_Bip_C_UpperChest",Vector3(.043*s,1.31+rise,0))
		_bone(b+"UpperArm",b+"Shoulder",Vector3(.124*s,1.296+rise,0))
		_bone(b+"LowerArm",b+"UpperArm",Vector3(.334*s,1.288+rise,.006))
		_bone(b+"Hand",b+"LowerArm",Vector3(.54*s,1.282+rise,-.01))
		_bone(sec+"TipSleeve",b+"LowerArm",Vector3(.509*s,1.28+rise,-.01))
		for digit in ["Index","Middle","Ring","Little","Thumb"]:
			var last := b+"Hand"
			for k in 4:
				var name_ := b+str(digit)+(str(k+1) if k<3 else "3_end")
				_bone(name_,last,_finger(s,digit,k))
				last = name_
		_bone(b+"UpperLeg","J_Bip_C_Hips",Vector3(.073*s,.895+rise,0))
		_bone(b+"LowerLeg",b+"UpperLeg",Vector3(.059*s,.529+rise*.7,.005))
		_bone(b+"Foot",b+"LowerLeg",Vector3(.046*s,.105+rise*.47,.027))
		_bone(b+"ToeBase",b+"Foot",Vector3(.046*s,.04+rise*.43,-.084))
		for panel in ["Front","Side","Back"]:
			var last := "J_Bip_C_Hips"
			for k in 3:
				var name_ := sec+"Skirt"+str(panel)+str(k)
				var z := -.081 if panel=="Front" else .08 if panel=="Back" else 0.
				_bone(name_,last,Vector3((.135 if panel=="Side" else .062)*s,.945+rise-k*.108,z))
				last = name_
	rig.reset_bone_poses()
	for i in rig.get_bone_count():
		skin.add_named_bind(rig.get_bone_name(i),rig.get_bone_global_rest(i).affine_inverse())

func _finger(s: int, digit: String, k: int) -> Vector3:
	var i := ["Index","Middle","Ring","Little","Thumb"].find(digit)
	if i == 4: return Vector3(s*(.561+.018*k),1.276+rise-.004*k,-.033-.011*k)
	var length_: float = [.065,.071,.066,.052][i]
	return Vector3(s*(.614+length_*[0.,.44,.76,1.][k]),1.282+rise-.001*k*k,-.011+(i-1.5)*(.017+.0007*k))

# A row contains a centre, two cross-section radii, two joints, the second
# weight and the fabric colour. Radii are perpendicular to the loft axis.
func _loft(buf: Surface, rows: Array, segments := 24, horizontal := false, skirt := false) -> void:
	for i in rows.size():
		var row: Array = rows[i]
		var center: Vector3 = row[0]
		var a: Array = rows[maxi(i-1,0)]
		var b: Array = rows[mini(i+1,rows.size()-1)]
		for j in segments+1:
			var u := float(j)/segments
			var theta := TAU*u
			var x := sin(theta)
			var z := -cos(theta)
			var fold := 1. + .045*cos(18.*theta)*smoothstep(.01,.30,.95+rise-center.y) if skirt else 1.
			var off := Vector3(row[1]*x,0,row[2]*z)*fold
			var cross_axis := Vector3(-row[1]*z,0,row[2]*x)
			var along := Vector3(b[0])-Vector3(a[0])
			if horizontal: along = Vector3(along.y,along.x,along.z)
			along += Vector3((b[1]-a[1])*x,0,(b[2]-a[2])*z)
			var n := cross_axis.cross(along).normalized()
			if n.dot(off)<0.: n = -n
			if horizontal:
				n = Vector3(n.y,n.x,n.z)
				off = Vector3(off.y,off.x,off.z)
			var joint: int = joints[row[3]]
			var other: int = joints[row[4]]
			var weight: float = row[5]
			var color: Color = row[6]
			if skirt:
				var prefix := "J_Sec_"+("L" if x < 0. else "R")+"_Skirt"
				var section := "Side" if absf(x)>.78 else "Front" if z<0. else "Back"
				var level := clampf((.948+rise-center.y)*7.,0.,2.)
				joint = joints[prefix+section+str(int(level))]
				other = joints[prefix+section+str(mini(2,int(level)+1))]
				weight = fmod(level,1.)
				color = color.darkened(.22*smoothstep(.1,1.,-cos(18.*theta)))
			elif row[3]=="J_Bip_C_Chest" and style != 2 and z < -.25:
				other = joints["J_Sec_"+("R" if x>0. else "L")+"_Bust1"]
				weight = .47*smoothstep(.25,.8,-z)*smoothstep(1.08,1.16,center.y-rise)
			buf.add(center+off,n,Vector2(u,float(i)/(rows.size()-1)),color,joint,other,weight)
			if j and i: buf.quad(segments+1)

func _ring(p: Vector3, w: float, d: float, bone: String, color := Color.WHITE, other := "", blend := 0.) -> Array:
	return [p,w,d,bone,other if other else bone,blend,color]

func _body() -> void:
	var mesh := ArrayMesh.new()
	var body := Surface.new()
	var rows := []
	for row in [[1.29,.054],[1.335,.047],[1.374,.035],[1.422,.044],[1.455,.048]]:
		rows.append(_ring(Vector3(0,row[0]+rise,0),row[1],row[1],"J_Bip_C_Neck",Color.WHITE,"J_Bip_C_Head",smoothstep(1.36,1.45,row[0])))
	_loft(body,rows)
	for s: int in [-1,1]:
		var arm := "J_Bip_"+("L" if s<0 else "R")+"_"
		var hand := arm+"Hand"
		rows = []
		for row in [[.49,.023,.026],[.535,.017,.022],[.562,.017,.029],[.595,.014,.036],[.616,.010,.031],[.625,.002,.021]]:
			rows.append(_ring(Vector3(row[0]*s,1.282+rise,-.01),row[1],row[2],hand,Color.WHITE,arm+"LowerArm",1.-smoothstep(.513,.551,row[0])))
		_loft(body,rows,18,true)
		for digit in ["Index","Middle","Ring","Little","Thumb"]:
			rows = []
			for k in 8:
				var j := mini(k/2,2)
				var p := _finger(s,digit,j).lerp(_finger(s,digit,j+1),minf(k*.5-j,1.))
				var r := (.010 if digit=="Thumb" else .0082)*(1.-k*.04)
				if k==7:
					p.x += s*.004
					r = .001
				rows.append(_ring(p,r,r,arm+str(digit)+str(j+1),Color.WHITE,hand if j==0 else arm+str(digit)+str(j),.48 if k%2==0 and k<6 else 0.))
			_loft(body,rows,10,true)
	body.emit(mesh,"Body_00_SKIN")
	var dye: Color = [Color("324366"), Color("234a43"),Color("74313b")][style]
	var top := Surface.new()
	_top(top,dye,GOLD,-1)
	top.emit(mesh,"Voyager_Tops_CLOTH")
	var bottom := Surface.new()
	_legs(bottom,Color("302e44"),style!=2)
	if style!=2: _skirt(bottom,dye)
	bottom.emit(mesh,"Voyager_Bottoms_CLOTH")
	var boots := Surface.new()
	_shoes(boots,Color("493447"),GOLD)
	boots.emit(mesh,"Voyager_Shoes_CLOTH")
	_mount("Body",mesh)

func _top(buf: Surface, dye: Color, trim: Color, design: int) -> void:
	var vest := design<0
	var panel := IVORY if vest and style!=2 else dye
	var belt := Color("553642") if vest else dye.darkened(.18)
	var rows := []
	var ease := .01 if design==0 else 0.
	for row in [[.917,.135,.091,belt],[.926,.14,.094,trim],[.932,.141,.095,belt],[.969,.131,.088,belt],
			[.973,.13,.088,trim],[.978,.126,.085,dye],[1.052,.111,.081,dye],[1.108,.118,.091,dye],
			[1.168,.137,.106,dye],[1.20,.142,.11,dye],[1.221,.144,.106,trim if vest else dye],
			[1.225,.144,.105,panel],[1.275,.151,.087,panel],[1.306,.144,.077,panel],
			[1.327,.112,.065,panel],[1.338,.058,.051,trim],[1.344,.052,.05,dye],[1.366,.05,.048,dye],[1.371,.05,.048,trim],[1.372,.037,.037,trim]]:
		var y: float = row[0]
		var lower := y<1.075
		var first := "J_Bip_C_Spine" if lower else "J_Bip_C_Chest"
		var next := "J_Bip_C_Hips" if lower else "J_Bip_C_UpperChest"
		var t := 1.-smoothstep(.957,1.047,y) if lower else smoothstep(1.19,1.27,y)
		var z := -.014*exp(-pow((y-1.20)/.075,2.))
		rows.append(_ring(Vector3(0,y+rise,z),row[1]+ease,row[2]+ease,first,row[3],next,t))
	_loft(buf,rows,48)
	for s: int in [-1,1]:
		var b := "J_Bip_"+("L" if s<0 else "R")+"_"
		rows = []
		for row in [[.098,.042,panel],[.126,.057,panel],[.155,.06,panel],[.184,.058,trim],[.19,.057,panel],[.238,.05,panel],
				[.302,.045,panel],[.334,.044,panel],[.362,.045,panel],[.423,.043,panel],[.473,.041,panel],
				[.487,.037,trim],[.494,.029,belt],[.527,.027,belt],[.533,.027,trim],[.535,.018,trim]]:
			var x: float = row[0]
			var r: float = row[1]+ease
			var upper := x<.20
			var t := 1.-smoothstep(.09,.157,x) if upper else smoothstep(.285,.38,x)
			var pos := Vector3(x*s,1.296+rise-.033*(x-.12),.005-.015*smoothstep(.31,.53,x))
			rows.append(_ring(pos,r,r,b+"UpperArm",row[2],"J_Bip_C_UpperChest" if upper else b+"LowerArm",t))
		_loft(buf,rows,24,true)
	if vest:
		# Layered neck ribbons and a faceted clasp.
		for s: int in [-1,1]:
			rows = []
			for row in [[1.33,.03,-.071,.004],[1.302,.041,-.084,.021],[1.271,.031,-.096,.024],[1.258,.019,-.108,.007],[1.207,.037,-.135,.015],[1.16,.047,-.13,.001]]:
				rows.append(_ring(Vector3(row[1]*s,row[0]+rise,row[2]),row[3],.005,"J_Bip_C_UpperChest",trim if style==2 else dye.lightened(.19)))
			_loft(buf,rows,12)
		rows = []
		for row in [[1.242,.001],[1.266,.021],[1.29,.001]]:
			rows.append(_ring(Vector3(0,row[0]+rise,-.115),row[1],row[1]*.55,"J_Bip_C_UpperChest",GOLD))
		_loft(buf,rows,8)

func _legs(buf: Surface, dye: Color, tights: bool) -> void:
	for s: int in [-1,1]:
		var b := "J_Bip_"+("L" if s<0 else "R")+"_"
		var rows := []
		for row in [[.074,.033],[.118,.036],[.182,.042],[.304,.055],[.38,.06],[.458,.053],[.53,.05],[.598,.059],[.727,.07],[.817,.075],[.885,.078],[.941,.071],[.97,.063]]:
			var y: float = row[0]
			var t := smoothstep(.465,.597,y)
			var r: float = row[1]+(.0 if tights else .008)
			var p := Vector3(s*lerpf(.05,.071,smoothstep(.13,.92,y)),y+rise*smoothstep(.11,.94,y),.024*cos(y*6.5))
			if y>.8:
				rows.append(_ring(p,r,r*1.13,b+"UpperLeg",dye,"J_Bip_C_Hips",smoothstep(.805,.94,y)))
			else:
				rows.append(_ring(p,r,r*1.06,b+"LowerLeg",dye,b+"UpperLeg",t))
		_loft(buf,rows)

func _skirt(buf: Surface, dye: Color) -> void:
	var rows := []
	var hem := .545 if style==0 else .635
	for row in [[hem,.222,IVORY],[hem+.011,.222,GOLD],[hem+.018,.22,dye],[hem+.026,.217,dye],[hem+.03,.216,GOLD],[hem+.035,.214,dye],[.748,.182,dye],[.83,.161,dye],[.914,.145,dye],[.961,.13,dye]]:
		rows.append(_ring(Vector3(0,row[0]+rise,0),row[1],row[1]*.78,"J_Bip_C_Hips",row[2]))
	_loft(buf,rows,108,false,true)

func _shoes(buf: Surface, dye: Color, trim: Color) -> void:
	for s: int in [-1,1]:
		var b := "J_Bip_"+("L" if s<0 else "R")+"_"
		var rows := []
		for row in [[.001,.001,.001,-.045,INK],[.002,.05,.137,-.045,INK],[.019,.051,.138,-.045,INK],[.024,.051,.138,-.045,trim],
				[.03,.05,.137,-.045,dye],[.051,.049,.127,-.042,dye],[.066,.048,.101,-.025,dye],[.091,.046,.066,.009,dye],[.111,.046,.054,.019,dye],
				[.124,.048,.054,.019,trim],[.134,.049,.055,.019,dye],[.155,.052,.057,.017,dye],[.162,.052,.057,.017,trim],[.164,.039,.044,.017,dye]]:
			rows.append(_ring(Vector3(.05*s,row[0],row[3]),row[1],row[2],b+"Foot",row[4],b+"LowerLeg",smoothstep(.082,.163,row[0])))
		_loft(buf,rows,32)

func _wardrobe() -> void:
	var library := MeshLibrary.new()
	var index := 0
	for slot in ["top","pants","shoes"]:
		for raw in Wardrobe.ITEMS[slot]:
			var entry := Wardrobe.for_style(raw,style)
			var mesh := ArrayMesh.new()
			var buf := Surface.new()
			match slot:
				"top": _top(buf,entry[2],entry[3],index)
				"pants": _legs(buf,entry[2],false)
				"shoes": _shoes(buf,entry[2],entry[3])
			for i in buf.points.size():
				var p := buf.points[i]
				buf.uv[i] = Vector2(p.x,p.y)
			buf.emit(mesh,entry[0])
			var arrays := mesh.surface_get_arrays(0)
			var depth := PackedVector2Array()
			for p in buf.points: depth.append(Vector2(p.z,0))
			arrays[Mesh.ARRAY_TEX_UV2] = depth
			mesh.clear_surfaces()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],mesh.get_meta("character_lods")[0])
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://assets/wardrobe_fabric.gdshader")
			paint.set_shader_parameter("design",index)
			paint.set_shader_parameter("dye",entry[2])
			paint.set_shader_parameter("trim",entry[3])
			paint.set_shader_parameter("hip",.94+rise)
			paint.set_shader_parameter("neck",1.34+rise)
			paint.set_shader_parameter("foot",.105)
			paint.set_shader_parameter("sleeve",.535)
			if style == 1 and entry[0]=="mint_jacket": mesh.resource_name = "ShinoMintJacket"
			mesh.surface_set_material(0,paint)
			library.create_item(index)
			library.set_item_name(index,entry[0])
			library.set_item_mesh(index,mesh)
			index += 1
	_save(library,"equipment/"+("shino" if style else "victoria")+".res")

# The face, lids and brows sample a single continuous surface. Units are
# metres relative to the eye line. Only the lens is weighted to the eye.
func _width(h: float) -> float:
	var dome := sqrt(maxf(.0001,1.-pow((h-.025)/.122,2.)))
	return [.103,.10,.106][style]*dome*(.31+.69*sqrt(smoothstep(-.099,-.027,h)))

# Carry the tip of the chin forward with the whole jaw ring so it
# stays round in profile and the silhouette is continuous at the ears.
func _jaw_axis(h: float) -> float:
	return .004 - .032*pow(smoothstep(.048,.099,-h),3.)

func _depth(x: float,h: float) -> float:
	var d := sqrt(maxf(.0001,1.-pow((h-.025)/.122,2.)))
	var z := _jaw_axis(h)-(.110 if style==1 else .114)*d*sqrt(maxf(0.,1.-pow(x/_width(h),2.)))
	z -= .012*exp(-pow(x/.012,2.)-pow((h+.029)/.018,2.))
	z -= .008*exp(-pow(x/.036,2.)-pow((h+.06)/.024,2.))
	return z

func _face() -> void:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for label in ["Blink","EyesWide","BrowUp","BrowDown"]: mesh.add_blend_shape(label)
	var head: int = joints["J_Bip_C_Head"]
	var face := Surface.new()
	face.facial = true
	for i in 65:
		var a := PI*float(i)/64.
		var h := .025-.122*cos(a)
		for j in 97:
			var phi := (float(j)/96.-.5)*TAU
			var x := _width(h)*sin(phi)
			var z := _depth(x,h) if cos(phi)>0. else _jaw_axis(h)-.108*cos(phi)*sin(a)
			var n := Vector3(sin(phi)*sin(a),-cos(a),-cos(phi)*sin(a))
			if cos(phi)>.38:
				var dx := _depth(x+.0004,h)-_depth(x-.0004,h)
				var dy := _depth(x,h+.0004)-_depth(x,h-.0004)
				n = n.lerp(Vector3(dx,dy,-.0008).normalized(),.40)
			var u := .5+phi*(.25+.065*smoothstep(.20,.47,absf(phi)))
			var uv := Vector2(u,.57-3.25*h)
			face.add(Vector3(x,eye+h,z),n,uv,Color.WHITE,head)
			if i and j: face.quad(97)
	for side: int in [-1,1]: _ear(face, side, head)
	face.emit(mesh,"Face_00_SKIN")
	for layer in ["EyeIris","FaceEyeline","FaceBrow","FaceMouth"]:
		var part := Surface.new()
		part.facial = true
		if layer=="FaceMouth":
			for j in 33:
				var t := (j-16)/16.
				var x := .015*t
				for k in 2:
					var h := -.0566+.00135*t*t+.00155*(k-.5)*pow(1.-t*t,.38)*(.55+.62*absf(t))
					part.add(Vector3(x,eye+h,_depth(x,h)-.001),Vector3.FORWARD,Vector2.ZERO,Color.WHITE,head)
					if j and k: part.quad(2)
		else:
			for s: int in [-1,1]:
				_features(part,s,layer)
		part.emit(mesh,layer+"_00",Color("854044") if layer=="FaceMouth" else INK)
	_mount("Face",mesh)

# The helix, inner fold and lobe form one inset surface on each temple.
# Reuse the cheek material and head weights including all expression poses.
func _ear(part: Surface, s: int, head: int) -> void:
	var out := Vector3(.75*s,0,-.66)
	var axis := Vector3(.66*s,0,.75)
	for j in 33:
		var a := TAU*j/32.
		var v := sin(a)
		var u := cos(a)*(.89+.18*v)
		for ring in 9:
			var r: float = [.002,.27,.49,.61,.75,.86,.97,1.,.84][ring]
			var depth: float = [1,3,5,3,8,10,8,4,-9][ring]
			var col: float = [.58,.67,.84,.70,.89,1.,.95,.88,.73][ring]
			var radial := axis*u+Vector3.UP*v
			var p := Vector3(.093*s,eye-.014,-.025)+out*depth*.001
			p += r*(axis*(.016*u+.004*v)+Vector3.UP*(.024*v))
			var n := out.lerp(radial,smoothstep(5.,8.,ring))
			part.add(p,n,Vector2(.97,.63),Color(1,col,col),head)
			if j and ring: part.quad(9)

# One contour drives the lens, upper and lower ink, crease and lash roots.
# Return the corner height, open top/bottom and the closed pose.
func _lid(t: float) -> Vector4:
	var male := style==2
	var slope := (.0006 if male else .001)*t
	var ball := maxf(0.,1.-t*t)
	var top := (.014 if male else .017)*pow(ball,.76 if male else .68)
	var bottom := (.0105 if male else .0125)*pow(ball,.61)
	return Vector4(slope, slope+top*(1.+.065*t), slope-bottom-.001*ball*t, slope-.003*ball)

func _features(part: Surface,s: int,layer: String) -> void:
	var head: int = joints["J_Bip_C_Head"]
	var gaze: int = joints["J_Adj_"+("L" if s<0 else "R")+"_FaceEye"]
	var arch := layer=="FaceBrow"
	var iris := layer=="EyeIris"
	var male := style==2
	for edge in (3 if layer=="FaceEyeline" else 1):
		for j in 41:
			var t := (j-20)/20.
			var x := s*(.041+.025*t)
			var lid := _lid(t)
			var roundness := sqrt(maxf(0.,1.-t*t))
			var count := 8 if iris else 1
			for k in count+1:
				var v := float(k)/count
				var h := lerpf(lid.z,lid.y,v)
				var arch_move := Vector3.ZERO
				var closed := lid.w
				var paint := Color.WHITE
				if arch:
					var thick := (.005 if male else .0031)*pow(roundness,.66)*(1.-.39*t)
					h = .029+.006*roundness+(.004 if male else .001)*t+(v-.5)*thick
					arch_move.y = .009-.005*t
				elif not iris:
					if edge==2:
						# A warm, fine eyelid fold, partially closing with the lid.
						var crease := .001*roundness*(v-.5)
						h = lid.y*.68+.012+crease
						closed = lid.w+.005+crease*.32
						paint.a = .56*smoothstep(-1.,-.34,t)*(1.-smoothstep(.18,.92,t))
					else:
						var width := .0013 if edge else .0056
						var taper := .12+.86*roundness+.40*t
						var ink := (v-(.76 if edge else .24))*width*maxf(.1,taper)
						h = (lid.z if edge else lid.y)+ink
						closed += ink
						if edge: paint.a = .32+.68*smoothstep(-.95,-.18,t)
				var z := _depth(x,h)-(.0032 if not iris else .0017)
				var blink := Vector3(0,closed-h,_depth(x,closed)-_depth(x,h)) if not arch else Vector3.ZERO
				var wide := Vector3(0,(h-lid.x)*.42,0) if not arch else Vector3.ZERO
				var uv := Vector2(.5+s*(.20+t*.14),.34+.19*edge)
				if iris:
					var span := 2.07 if male else 1.68
					uv = Vector2((.75 if s>0 else .25)+s*.115*t*span,.50-(h-.002)*.26/(.0146 if male else .0165))
				part.add(Vector3(x,eye+h,z),Vector3(.42*s,0,-1),uv,paint,head,gaze,.38 if iris else 0.,blink,wide,arch_move)
				if j and k: part.quad(count+1)
	if layer=="FaceEyeline":
		_lash(part,s,head,.73,11.,4.,5.9)
		_lash(part,s,head,.92,11.,3.6,5.8)
		if not male: _lash(part,s,head,.54,4.8,6.2,3.4)
		_lash(part,s,head,.43,2.6,-3.,2.2)
		_lash(part,s,head,.71,4.2,-3.4,2.3)

func _lash(part: Surface, s: int, head: int, at: float, length: float, rise_mm: float, width: float) -> void:
	var lower := rise_mm < 0.
	var lid := _lid(at)
	var y := lid.z if lower else lid.y
	for j in 7:
		var t := j/6.
		for k in 2:
			var x := s*(.041+.025*at+.001*t*length+.001*(k-.5)*width*(1.-t)*(.97 if lower else .58))
			var h := y+.001*(rise_mm*t*t+width*(k-.28)*(1.-t))
			var closed := lid.w+(h-y)*(.17 if lower else .72)
			var offset := Vector3(0,closed-h,_depth(x,closed)-_depth(x,h))
			part.add(Vector3(x,eye+h,_depth(x,h)-.0035),Vector3.FORWARD,Vector2(.25,.55 if lower else .32),
				Color.WHITE,head,0,0.,offset,Vector3.UP*(y-lid.x)*.42)
			if j and k: part.quad(2)

func _hair(cut: int) -> void:
	var mesh := ArrayMesh.new()
	var scalp := Surface.new()
	var main := Surface.new()
	var head: int = joints["J_Bip_C_Head"]
	for j in 65:
		var a := TAU*j/64.
		var front := smoothstep(.21,.83,cos(a))
		for k in 25:
			var angle := lerpf(.002,lerpf(2.47,1.29,front),k/24.)
			var n := Vector3(sin(a)*sin(angle),cos(angle),-cos(a)*sin(angle))
			var p := Vector3(0,eye+.030,.001)+n*(Vector3(.121,.148,.131) if style!=1 else Vector3(.118,.146,.128))
			scalp.add(p,n,Vector2(j/64.,k/24.),Color.WHITE,head)
			if j and k: scalp.quad(25)
	scalp.emit(mesh,"HairBack_00_HAIR")
	for j in 32:
		var a := (j+.27)*TAU/32.
		var bang := cos(a)>.73
		var side := cos(a)>.13
		var length_ := .089+.024*sin(j*4.2)+.017*cut if style==2 else (.38 if cut==0 else .215)+.034*cos(j*2.4)
		if side and not bang: length_ *= .76
		var end := .044+.014*sin(j*1.55)-.019*exp(-pow(sin(a)*4.,2.)) if bang else -length_
		for k in 25:
			var t := k/24.
			var phi := a+.17*(1.-t)+.045*sin(t*6.+a)
			var across := Vector3(cos(phi),0,sin(phi))
			var outward := Vector3(sin(phi),0,-cos(phi))
			var angle := t*acos(clampf((end-.026)/.147,-.38,.94))
			var h := .026+.157*cos(angle)+minf(0.,end+.03)*smoothstep(.61,1.,t)
			var radius := .133*sin(angle)
			if not bang:
				radius += smoothstep(.63,1.,t)*(.028 if style==2 else .015*sin(t*12.+j)+.011)
			var center := Vector3(0,eye+h,.004)+outward*radius
			if not bang and style!=2: center.z += .096*smoothstep(.04,.30,-h)
			var w := .022*pow(maxf(.0001,sin(PI*pow(t,1.6))),.52)+.001
			for l in 7:
				var u := (l-3)/3.
				var n := outward*sin(angle)+Vector3.UP*cos(angle)
				main.add(center+across*w*u+n*.007*(1.-u*u),n+across*.48*u,Vector2(l/6.,t),Color.WHITE,head)
				if k and l: main.quad(7)
	main.emit(mesh,"Locks_00_HAIR")
	_mount("MasculineHair"+str(cut) if style==2 else "Hair001",mesh)
