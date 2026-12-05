extends Node3D

const SIZE := Vector2(324, 428) * 2.2360679775
const GATES := [Vector2(0,-140), Vector2(132,0), Vector2(0,140), Vector2(-132,0)]
const GATE_NAMES := ["北门","东门","南门","西门"]
const TRAIL_STYLES := [Vector3(32,9,.25), Vector3(30,12,1.37), Vector3(35,11,2.43), Vector3(33,10,-.76)]
const TRAIL_STEP := 2.0
const PASS_RADIUS := 80.0
const PASS_NAMES := ["北岭隘口","东崖隘口","南谷隘口","西脊隘口"]
const ROAD_MASK_SPAN := 320.0
const BATTLE_RADII := [51.0, 112.0]
const BATTLE_WIDTH := 27.0
const PEAKS := [
	Vector3(-102,64,-107), Vector3(109,78,-94), Vector3(129,59,113), Vector3(-127,72,94),
	Vector3(-232,120,-208), Vector3(193,109,-233), Vector3(219,103,187), Vector3(-245,88,210),
	Vector3(35,94,-342), Vector3(-28,95,356),
]
const PLOTS := [Vector2(-6,5),Vector2(-11,5),Vector2(-6,10),Vector2(-11,10)]
const PADS := [Vector2(-9,-7),Vector2(10,-10),Vector2(12,12),Vector2(-17,0),
	Vector2(-53,-15),Vector2(5,54),Vector2(53,15),Vector2(-5,-54)]
const SHRINES := [Vector2(5,5),Vector2(10,5)]
const SHRINE_NAMES := ["青苗粮圃","山腹灵矿"]
const RELICS := [Vector2(-9,-4), Vector2(7,-10), Vector2(11,1)]
const RETURN := Vector2(0,8)
const SPAWN := Vector2(-3.4,8)
const MODELS := "res://games/cultivation/assets/models/"
const ART := "res://games/cultivation/hill_farm/art/"
const Props := preload("res://games/cultivation/cultivation_prop_models.gd")
const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Rules := preload("res://games/defense/defense_rules.gd")
const Units := preload("res://games/defense/assets/models/units.res")
const FONT := preload("res://assets/ui_font.ttc")
var realm := -1
var plants: Array[Node3D] = []
var buildings: Array[Node3D] = []
var relics: Array[Node3D] = []
var gate_nodes: Array[Node3D] = []
var gate_surfaces: Array[ShaderMaterial] = []
var gate_alert_mask := 0
var pass_sites: Array[Vector2] = []
var barricades: Array[Node3D] = [null,null,null,null]
var _heights := PackedFloat32Array()
var _grid := Vector2i.ZERO
var _cell := Vector2.ZERO
var _half := Vector2.ZERO
static var dimensions := {}
static var road_texture: ImageTexture

func ground(p: Vector2) -> float:
	if realm >= 0: return .16 * sin(p.x*.28)*sin(p.y*.24)
	var radius := p.length()
	var grade := _grade(radius)
	var swell := sin(p.x*.054 + p.y*.025)*sin(p.y*.065-p.x*.013)*3.7
	swell += sin(p.x*.018-p.y*.031)*2.6
	var peaks := 0.0
	for peak: Vector3 in PEAKS:
		var spread := 48.0 if peak.y<80.0 else 80.0
		var weight := p.distance_squared_to(Vector2(peak.x,peak.z))/(spread*spread)
		peaks=maxf(peaks,peak.y*exp(-weight))
	var rock_spurs := (4.0*sin(p.x*.095)+3.0*cos(p.y*.072))*smoothstep(80,200,radius)
	var wild := grade+swell+peaks+rock_spurs
	if radius>=174: return maxf(.8,wild)
	var section := _trail_section(p)
	var along := section.x
	var across := section.y
	var ravine := 1.0-smoothstep(11.0,22.0,absf(along-PASS_RADIUS))
	var exit_ramp := 1.0-smoothstep(142,171,along)
	var corridor := (1.0-smoothstep(lerpf(5.8,6.2,ravine),lerpf(17.5,12.5,ravine),across))*exit_ramp
	for terrace: float in BATTLE_RADII:
		var offset := Vector2(along-terrace,across).length()
		corridor=maxf(corridor,1.0-smoothstep(BATTLE_WIDTH*.5,21,offset))
	# Rock on both sides rises out of the same collision surface as the road.
	var banks := ravine*smoothstep(7.0,16.0,across)*(1.0-smoothstep(19.0,35.0,across))
	var roadbed := _grade(along)+swell*.11
	var height := maxf(.8,lerpf(wild,roadbed,corridor)+banks*(15.0+2.1*sin(p.x*.27+p.y*.34)))
	return lerpf(28.5,height,smoothstep(19,30,radius))

static func _grade(distance: float) -> float:
	return 28.5-8.5*smoothstep(22,46,distance)-8.0*smoothstep(56,100,distance)-9.5*smoothstep(105,139,distance)

static func trail(lane: int, radius: float) -> Vector2:
	var end: Vector2=GATES[lane]
	var axis:=end.normalized()
	var bend:=_bend(lane, radius/end.length(), radius)
	return axis*radius+Vector2(-axis.y,axis.x)*bend

static func _bend(lane: int, fraction: float, distance: float) -> float:
	var style: Vector3=TRAIL_STYLES[lane]
	var t:=clampf(fraction,0,1)
	var envelope:=sin(PI*t)*smoothstep(15,38,distance)
	return envelope*(style.x*sin(TAU*1.39*t+style.z)+style.y*sin(TAU*2.46*t+style.z*.55))

static func _trail_section(p: Vector2) -> Vector2:
	var ns := absf(p.y)
	var ew := absf(p.x)
	var cross_ns:=absf(p.x+signf(p.y)*_bend(2 if p.y>=0 else 0,ns/140.0,ns))
	var cross_ew:=absf(p.y-signf(p.x)*_bend(1 if p.x>=0 else 3,ew/132.0,ew))
	return Vector2(ns,cross_ns) if cross_ns<cross_ew else Vector2(ew,cross_ew)

static func trail_clearance(p: Vector2) -> float:
	return _trail_section(p).y

static func trail_forward(lane: int, distance: float) -> Vector2:
	return (trail(lane,distance+1.0)-trail(lane,distance-1.0)).normalized()

static func pass_point(lane: int) -> Vector2:
	return trail(lane,PASS_RADIUS)

static func _road_mask() -> ImageTexture:
	if road_texture: return road_texture
	# Stamp the distance field from the same centerline used by monsters and the map.
	var texture_size:=384
	var pixels_per_meter:=texture_size/ROAD_MASK_SPAN
	var margin:=ceili(5.3*pixels_per_meter)
	var mask:=Image.create_empty(texture_size,texture_size,false,Image.FORMAT_R8)
	for lane in GATES.size():
		var reach: float=GATES[lane].length()
		for i in range(ceili(reach*1.5)+1):
			var center:=trail(lane,minf(reach,i/1.5))*pixels_per_meter+Vector2.ONE*texture_size*.5
			for y in range(floori(center.y)-margin,floori(center.y)+margin+1):
				for x in range(floori(center.x)-margin,floori(center.x)+margin+1):
					var distance:=Vector2(x+.5,y+.5).distance_to(center)/pixels_per_meter
					var stamp:=1.0-smoothstep(2.15,4.7,distance)
					if stamp>mask.get_pixel(x,y).r: mask.set_pixel(x,y,Color(stamp,0,0))
	road_texture=ImageTexture.create_from_image(mask)
	return road_texture

func at(p: Vector2, lift := 0.0) -> Vector3:
	if _heights.is_empty(): return Vector3(p.x,ground(p)+lift,p.y)
	# Use the same diagonal as the collision triangles so feet and props meet the surface.
	var uv:=((p+_half)/_cell).clamp(Vector2.ZERO,Vector2(_grid))
	var x:=mini(floori(uv.x),_grid.x-1)
	var z:=mini(floori(uv.y),_grid.y-1)
	var q:=uv-Vector2(x,z)
	var a:=z*(_grid.x+1)+x
	var across:=_heights[a+1]
	var down:=_heights[a+_grid.x+1]
	var h: float
	if q.x+q.y<=1.0: h=_heights[a]*(1.0-q.x-q.y)+across*q.x+down*q.y
	else: h=_heights[a+_grid.x+2]*(q.x+q.y-1.0)+across*(1.0-q.y)+down*(1.0-q.x)
	return Vector3(p.x,h+lift,p.y)

func build(place: int) -> void:
	realm = place
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://assets/illustrated_clouds.gdshader")
	sky.set_shader_parameter("zenith", Color("478fd1") if realm < 0 else Color("776ba4"))
	sky.set_shader_parameter("horizon", Color("bed4d4") if realm < 0 else Color("ded3cf"))
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bfccdb")
	env.ambient_light_energy = .46
	env.fog_enabled = true
	env.fog_light_color = Color("b7cbcb")
	env.fog_sky_affect = .10
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_density = .00135 if realm < 0 else .009
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49,-32,0)
	sun.light_color = Color("fff1d3")
	sun.light_energy = .74
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80
	add_child(sun)
	_terrain()
	if realm >= 0:
		_realm()
		return
	asset(self, MODELS+"sect_main_hall.glb", at(Vector2(-8,-15)), 7.3, 0.0)
	asset(self, MODELS+"yunling_ancient_ginkgo.glb", at(Vector2(-14,-13)), 12)
	asset(self, MODELS+"sect_gallery.glb",at(Vector2(15,-4)),3.6,PI*.5)
	_wall(Vector2(-8,-15),Vector2(9.0,5.8),4)
	_wall(Vector2(15,-4),Vector2(2.4,5.2),2.7)
	for p: Vector2 in [Vector2(-16,6), Vector2(-15,12), Vector2(16,9), Vector2(8,-16)]:
		asset(self,MODELS+"yunling_hydrangea.glb",at(p),1.05)
	for p: Vector2 in [Vector2(-17,10),Vector2(17,14),Vector2(19,-14)]:
		asset(self,MODELS+"yunling_cherry.glb",at(p),5.5)
	for i in 5:
		var p:=Vector2(-14.5,1.8+i*2.4)
		asset(self,MODELS+"yunling_stone_lamp.glb",at(p),1.65 if i%2==0 else .95)
	var core := Props.place(self,"star_relic",at(Vector2.ZERO),2.2)
	tag(core,"宗门阵心",2.0)
	for i in 4:
		var p: Vector2 = GATES[i]
		var gate := asset(self,ART+"beast_rift.glb",at(p),5.8,atan2(p.x,p.y))
		var membrane := gate.find_child("RiftMembrane",true,false) as MeshInstance3D
		var vortex := ShaderMaterial.new()
		vortex.shader = preload("res://games/cultivation/hill_farm/beast_vortex.gdshader")
		vortex.set_shader_parameter("phase_offset", i*1.47)
		membrane.material_override = vortex
		membrane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate_surfaces.append(vortex)
		gate_nodes.append(gate)
		tag(gate,GATE_NAMES[i],6.4)
		_battlefield(i)
		pass_sites.append(pass_point(i))
		var pass_site:=Node3D.new()
		add_child(pass_site)
		pass_site.position=at(pass_point(i))
		tag(pass_site,PASS_NAMES[i]+" · 路障工事",2.7,24)
		asset(self,ART+"seedbed.glb",at(PLOTS[i]),.34)
		plants.append(null)
	open_pads(4)
	for i in 2:
		var shrine := Props.place(self,"star_relic",at(SHRINES[i]),1.35)
		tag(shrine,SHRINE_NAMES[i],1.65)
	for i in range(16):
		var p := Vector2(20 + 4*(i%3),0).rotated(i*2.399)
		if minf(absf(p.x),absf(p.y)) < 4: continue
		asset(self,MODELS+"yunling_stone_lamp.glb",at(p),1.55)
	_foliage()
	_meadow_details()

func _battlefield(lane: int) -> void:
	for radius: float in BATTLE_RADII:
		var center := trail(lane,radius)
		var side:=trail_forward(lane,radius).orthogonal()
		for sign_x: float in [-1.0,1.0]:
			var marker := center+side*sign_x*(BATTLE_WIDTH*.5+2.5)
			asset(self,MODELS+"yunling_stone_lamp.glb",at(marker),1.9)
			var border := marker+side*sign_x*4.0
			asset(self,MODELS+"summit_schist.glb",at(border,-.32),3.4+sign_x,lane*.9)
	var pass_center:=pass_point(lane)
	var pass_side:=trail_forward(lane,PASS_RADIUS).orthogonal()
	for sign_x: float in [-1.0,1.0]:
		asset(self,MODELS+"yunling_stone_lamp.glb",at(pass_center+pass_side*sign_x*4.7),1.6)

func show_barricade(lane: int, durability: int) -> void:
	if durability<=0:
		if is_instance_valid(barricades[lane]):
			barricades[lane].queue_free()
			barricades[lane]=null
		return
	if is_instance_valid(barricades[lane]): return
	var direction:=trail_forward(lane,PASS_RADIUS)
	var angle:=atan2(direction.x,direction.y)
	var body:=StaticBody3D.new()
	add_child(body)
	body.position=at(pass_point(lane),-.20)
	body.rotation.y=angle
	asset(body,ART+"pass_barricade.glb",Vector3.ZERO,1.9)
	var collision:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(6.0,1.65,1.0)
	collision.shape=shape
	collision.position.y=.82
	body.add_child(collision)
	barricades[lane]=body

func open_pads(count: int) -> void:
	for i in range(buildings.size(), count):
		var pad := MeshInstance3D.new()
		var disk := CylinderMesh.new()
		disk.top_radius = 1.65
		disk.bottom_radius = 1.85
		disk.height = .24
		disk.radial_segments = 16
		pad.mesh = disk
		pad.material_override = material(Color("949481"))
		pad.position = at(PADS[i],.07)
		add_child(pad)
		tag(pad,"营建坪" if i<4 else "外山营建坪",.8,23)
		buildings.append(null)
		if i>=4:
			var radial: Vector2=PADS[i].normalized()
			var along := radial.orthogonal()
			for side in [-1,1]:
				var pos: Vector2=PADS[i]+3.3*radial+along*4.2*side
				asset(self,MODELS+"sect_garden_wall.glb",at(pos,-.15),2.0,atan2(radial.x,radial.y))
			asset(self,MODELS+"yunling_stone_lamp.glb",at(PADS[i]+along*3.3),2.0)

func set_gate_alerts(mask: int) -> void:
	var changed := gate_alert_mask ^ mask
	if changed == 0: return
	gate_alert_mask = mask
	for lane in gate_surfaces.size():
		if changed & (1 << lane):
			gate_surfaces[lane].set_shader_parameter("alert", float((mask >> lane) & 1))

func _wall(p: Vector2, footprint: Vector2, height: float) -> void:
	var body:=StaticBody3D.new()
	var hit:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(footprint.x,height,footprint.y)
	hit.shape=shape
	body.add_child(hit)
	body.position=at(p,height*.5)
	add_child(body)

func _terrain() -> void:
	var extent := SIZE if realm < 0 else Vector2(48,48)
	var step := 3.7 if realm < 0 else 2.0
	var nx := roundi(extent.x/step)
	var nz := roundi(extent.y/step)
	_grid=Vector2i(nx,nz)
	_cell=extent/Vector2(_grid)
	_half=extent*.5
	var stride := nx+1
	_heights.resize(stride*(nz+1))
	for z in nz+1:
		for x in nx+1:
			_heights[z*stride+x]=ground(Vector2(x,z)*_cell-_half)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in nz+1:
		for x in nx+1:
			var p := Vector2(x,z)*_cell-_half
			var dx := _heights[z*stride+maxi(x-1,0)]-_heights[z*stride+mini(x+1,nx)]
			var dz := _heights[maxi(z-1,0)*stride+x]-_heights[mini(z+1,nz)*stride+x]
			st.set_normal(Vector3(dx/_cell.x,2,dz/_cell.y).normalized())
			st.add_vertex(Vector3(p.x,_heights[z*stride+x],p.y))
	for z in nz:
		for x in nx:
			var a := z*(nx+1)+x
			for index: int in [a,a+1,a+nx+1,a+1,a+nx+2,a+nx+1]: st.add_index(index)
	var land := MeshInstance3D.new()
	land.mesh = st.commit()
	var paint := ShaderMaterial.new()
	paint.shader=preload("res://games/cultivation/hill_farm/hillside.gdshader")
	paint.set_shader_parameter("turf",preload("res://games/cultivation/assets/meadow_turf.webp"))
	paint.set_shader_parameter("trail",preload("res://games/cultivation/assets/trail_earth.webp"))
	paint.set_shader_parameter("sanctuary",realm>=0)
	paint.set_shader_parameter("road_mask",_road_mask())
	paint.set_shader_parameter("road_mask_span",ROAD_MASK_SPAN)
	land.material_override = paint
	add_child(land)
	land.create_trimesh_collision()

func _foliage() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 108
	for i in 760:
		var p := Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))*(SIZE*.5-Vector2(8,8))
		if i<260: p*=.41
		if p.length()<28 or (trail_clearance(p)<19 and p.length()<154): continue
		var tree := i % 4 != 0
		var mesh := Field.mesh(Field.Model.BROADLEAF if tree else Field.Model.STONES,i)
		var view := MeshInstance3D.new()
		view.mesh=mesh
		view.position=at(p)
		view.scale=Vector3.ONE*rng.randf_range(.8,1.8)
		view.rotation.y=rng.randf()*TAU
		add_child(view)
	for i in 44:
		var p:=Vector2(rng.randf_range(-20,20),rng.randf_range(-20,20))
		if p.length()<14 or minf(absf(p.x),absf(p.y))<3: continue
		var flowers:=MeshInstance3D.new()
		flowers.mesh=Field.mesh(Field.Model.FLOWERS,i)
		flowers.position=at(p)
		add_child(flowers)

func _meadow_details() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=1907
	var batches: Array=[[],[],[],[],[],[]]
	for i in 2600:
		var angle:=rng.randf()*TAU
		var radius:=rng.randf_range(14,160)
		var p:=Vector2(cos(angle),sin(angle))*radius
		if trail_clearance(p)<4.5 and radius<146: continue
		if p.x<0 and p.y<0 and radius<21: continue
		var size:=rng.randf_range(.68,1.28)
		var frame:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
		batches[i%6].append(Transform3D(frame,at(p,-.025)))
	for i in 6:
		var cluster:=MultiMesh.new()
		cluster.transform_format=MultiMesh.TRANSFORM_3D
		cluster.mesh=Field.mesh(Field.Model.FLOWERS if i==5 else Field.Model.GRASS,i)
		cluster.instance_count=batches[i].size()
		for j in batches[i].size(): cluster.set_instance_transform(j,batches[i][j])
		var patch:=MultiMeshInstance3D.new()
		patch.multimesh=cluster
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)

func _realm() -> void:
	var gate := asset(self,ART+"spirit_gate.glb",at(RETURN),4)
	tag(gate,"返回山门",4.5)
	for i in 3:
		var relic:=Props.place(self,"dew" if realm==0 else "star_relic",at(RELICS[i]),2.1,i)
		tag(relic,"灵谷" if realm==0 else "灵石",1.5)
		relics.append(relic)
	for i in 13:
		var p:=Vector2(17+posmod(i*7,5),0).rotated(i*TAU/13)
		var tree:=i%3!=0
		var prop: String=("yunling_cherry.glb" if realm==0 else "yunling_cliff_pine.glb") if tree else "summit_schist.glb"
		asset(self,MODELS+prop,at(p,-.11),3.7+posmod(i*7,5) if tree else 1.4+posmod(i*5,3)*.56,i*.76)
	for i in 45:
		var p:=Vector2(4.5+posmod(i*7,15),0).rotated(i*2.399)
		var growth:=MeshInstance3D.new()
		growth.mesh=Field.mesh(Field.Model.FLOWERS if i%4==0 else Field.Model.GRASS,i)
		growth.position=at(p)
		add_child(growth)

func crop(index: int, stage: int) -> void:
	if is_instance_valid(plants[index]): plants[index].free()
	plants[index]=null
	if stage==0: return
	var row := Node3D.new()
	add_child(row)
	row.position=at(PLOTS[index],.28)
	plants[index]=row
	for x in [-1,0,1]:
		for z in [-1,1]:
			asset(row,ART+("rice_shoots.glb" if stage==1 else "golden_rice.glb"),Vector3(x*.92,0,z*.89),.39 if stage==1 else .85)

func install(index: int, kind: String) -> void:
	var object: Node3D
	if kind=="tower":
		object=unit("bolt_2_"+Rules.TRAPS.bolt.color.to_html())
		add_child(object)
		object.position=at(PADS[index],.19)
		object.scale=Vector3.ONE*2.1
	else:
		object=asset(self,"res://games/cultivation/assets/houses/house_forge_0.glb",at(PADS[index],.16),3.5)
	buildings[index]=object
	tag(object,"防御塔" if kind=="tower" else "小兵工厂",3.7)

static func unit(key: String) -> MeshInstance3D:
	var view:=MeshInstance3D.new()
	view.mesh=Units.get_item_mesh(Units.find_item_by_name(key))
	return view

static func material(color: Color, glow := false) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	if glow:
		mat.emission_enabled=true
		mat.emission=color
	return mat

# Normalize authored assets at their base, including nested GLB transforms.
static func bounds(node: Node3D, frame: Transform3D, parts: Array[AABB]) -> void:
	frame=frame*node.transform
	if node is MeshInstance3D and node.mesh: parts.append(frame*node.get_aabb())
	for child in node.get_children():
		if child is Node3D: bounds(child,frame,parts)

static func asset(parent: Node3D, path: String, point: Vector3, height: float, angle:=0.0) -> Node3D:
	var holder:=Node3D.new()
	var model: Node3D=(load(path) as PackedScene).instantiate()
	if not dimensions.has(path):
		var parts: Array[AABB]=[]
		bounds(model,Transform3D.IDENTITY,parts)
		var total:=parts[0]
		for box in parts: total=total.merge(box)
		dimensions[path]=total
	var box: AABB=dimensions[path]
	var factor:=height/maxf(.001,box.size.y)
	model.scale*=factor
	model.position=model.position*factor-Vector3(box.get_center().x,box.position.y,box.get_center().z)*factor
	holder.add_child(model)
	parent.add_child(holder)
	holder.position=point
	holder.rotation.y=angle
	return holder

static func tag(parent: Node3D, text: String, height: float, pts:=28) -> Label3D:
	var label:=Label3D.new()
	label.text=text
	label.font=FONT
	label.font_size=pts
	label.pixel_size=.009 / maxf(1,parent.scale.y)
	label.outline_size=7
	label.modulate=Color("fff2cd")
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end=32
	label.position.y=height/maxf(.01,parent.scale.y)
	parent.add_child(label)
	return label
