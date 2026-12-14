extends SceneTree
## Run with a graphics driver: godot --path . --script res://tools/render_estate_fauna.gd
## Append -- portrait 11 to stage one species in build/estate-fauna/ without
## replacing other species' custom portraits or writing to the live atlas.
## All portraits use the actual runtime actors and a review light rig.
const Monster := preload("res://games/princess/princess_wildling.gd")
const Fauna := Monster.Fauna
const P := "res://build/estate-fauna/"
const PORTRAITS := "res://games/princess/assets/fauna/portraits.webp"
const VEC := Vector2i(960,660)
var NAMES := Monster.SPECIES.map(func(r):return r[0])
var ORDER := range(Monster.SPECIES.size())
var board: SubViewport
var scene: Node3D
var camera: Camera3D
var ground: MeshInstance3D
var key: DirectionalLight3D
var fill: DirectionalLight3D
var rim: DirectionalLight3D
var mat: ShaderMaterial
var previews: Array=[]
const BG := """shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
uniform vec3 horizon : source_color = vec3(.55,.68,.70);
uniform vec3 base : source_color = vec3(.77,.79,.69);
uniform vec3 top : source_color = vec3(.24,.50,.56);
uniform float footprint;
varying vec3 pt;
void vertex(){pt = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=SCREEN_UV;
	float y=p.y;
	vec3 c=mix(top,horizon,smoothstep(-.28,.66,y));
	c=mix(c,base,smoothstep(.49,1.03,y));
	c*=1.12-.85*dot(p-vec2(.51,.58),p-vec2(.51,.58));
	vec2 q=pt.xz/max(.01,footprint);
	float ao=.31*exp(-dot(q,q)*9.)+.15*exp(-dot(q,q)*2.9);
	ALBEDO=c*(1.-ao)*.95;
	ROUGHNESS=1.;
}
void light(){
	DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*clamp(dot(LIGHT,NORMAL)*.48+.055,0.,.65)*mix(vec3(.12),vec3(1.),ATTENUATION)/3.14159;
}"""
func _initialize() -> void:
	run.call_deferred()

func new_light(tint: String, energy: float, shadows: bool) -> DirectionalLight3D:
	var l:=DirectionalLight3D.new()
	l.light_color=Color(tint)
	l.light_energy=energy
	l.shadow_enabled=shadows
	l.shadow_bias=.02
	l.shadow_normal_bias=.5
	l.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	l.light_angular_distance=2.5
	scene.add_child(l)
	return l

func build_stage():
	board=SubViewport.new()
	board.size=VEC
	board.own_world_3d=true
	board.msaa_3d=Viewport.MSAA_4X
	board.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(board)
	scene=Node3D.new()
	board.add_child(scene)
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ecf5ff")
	env.ambient_light_energy=.49
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("c3dce0")
	var sky:=WorldEnvironment.new()
	sky.environment=env
	scene.add_child(sky)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	scene.add_child(camera)
	camera.current=true
	key=new_light("fff2db",1.04,true)
	fill=new_light("c4e1ff",.38,false)
	rim=new_light("fff0ca",1.12,false)
	ground=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(300,300)
	ground.mesh=plane
	mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=BG
	ground.material_override=mat
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(ground)

func frame(monster: Monster, i: int):
	var a:=deg_to_rad(float([35,-36,26,-28][i%4]))
	if i==Fauna.AMBER_FOX: a=deg_to_rad(-48.)
	if Fauna.is_slime(i): a = deg_to_rad(-22. if i==Fauna.TIDE_SLIME else 22.)
	var tilt:=deg_to_rad(float(11 if i not in [12,19,21,24,26,34,35,38,39] else 25))
	var orientation:=Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,-tilt)
	var xmin:=INF
	var xmax:=-INF
	var ymin:=INF
	var ymax:=-INF
	var min_foot:=INF
	var zmin:=INF
	var zmax:=-INF
	var pts:=0
	var nodes:=monster.visual.find_children("*","MeshInstance3D",true,false)
	if monster.visual is MeshInstance3D: nodes.append(monster.visual)
	for node: MeshInstance3D in nodes:
		if not node.is_visible_in_tree() or not node.mesh: continue
		var t:=node.global_transform
		for surface in node.mesh.get_surface_count():
			var vv:PackedVector3Array=node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v in vv:
				var w:=t*v
				min_foot=minf(min_foot,w.y)
				var p:=orientation.transposed()*w
				xmin=minf(p.x,xmin)
				xmax=maxf(p.x,xmax)
				ymin=minf(p.y,ymin)
				ymax=maxf(p.y,ymax)
				zmin=minf(p.z,zmin)
				zmax=maxf(p.z,zmax)
			pts+=vv.size()
	var ratio:=float(VEC.x)/VEC.y
	var span:=maxf((ymax-ymin)/.83,(xmax-xmin)/(.85*ratio))
	var white := i in [7,9,30,32,46]
	key.light_energy=.385 if white else .79
	fill.light_energy=.108 if white else .24
	rim.light_energy=.31 if white else .70
	if i==Fauna.AMBER_FOX:
		key.light_energy=.64
		rim.light_energy=.39
	(scene.get_child(0) as WorldEnvironment).environment.ambient_light_energy=.30 if white else .45
	var scheme:= [["577e7c","b7c999","d3c290"],["405f72","9bc1cb","97aea8"],["236068","8fc7b2","b4b484"],["465560","bdb398","dfb682"],["504a54","c6a272","d4c998"],["37406b","8abace","a0bdc8"],["2a3d4c","7aaf9c","aeb49c"],["2a4260","8ca8bf","8296b1"],["12545b","8ac2af","9db5ac"],["405c7a","a7bfc8","d4b28c"]]
	var palette: Array = scheme[i%10]
	if Fauna.is_slime(i):
		palette = [scheme[0],scheme[5],scheme[4]][i-Fauna.DEW_SLIME]
	for color: int in 3:
		mat.set_shader_parameter(["top","horizon","base"][color],Color(palette[color]))
	if i==3: span*=1.24
	camera.size=span
	var center:=orientation*Vector3((xmin+xmax)*.5, (ymin+ymax)*.5-(-.068 if i==3 else .006)*span,(zmin+zmax)*.5)
	camera.global_transform=Transform3D(orientation,center+orientation.z*span*1.82)
	camera.near=.01
	camera.far=span*16
	ground.position.y=minf(min_foot-.003,0.)
	mat.set_shader_parameter("footprint",span*.97)
	var pivot:=Basis(Vector3.UP,a)
	key.basis=pivot*Basis(Vector3.UP,deg_to_rad(-29.0))*Basis(Vector3.RIGHT,deg_to_rad(-42.))
	key.directional_shadow_max_distance=span*3.9
	fill.basis=pivot*Basis(Vector3.UP,deg_to_rad(30.0))*Basis(Vector3.RIGHT,deg_to_rad(-16.))
	rim.basis=pivot*Basis(Vector3.UP,deg_to_rad(154.0))*Basis(Vector3.RIGHT,deg_to_rad(-32.))
	print(i," ",NAMES[i]," pts=",pts, " span=",snappedf(span,.001), " foot=",snappedf(min_foot,.001)," max=",snappedf(ymax,.001))

func run():
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(P)!=OK:
		quit(1)
		return
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		if args.size()!=2 or args[0]!="portrait" or not args[1].is_valid_int() or args[1].to_int() not in ORDER:
			push_error("Expected -- portrait <species index>")
			quit(1)
			return
		ORDER=[args[1].to_int()]
	build_stage()
	for idx in ORDER.size():
		var i: int=ORDER[idx]
		var m:=Monster.new()
		m.setup(Vector3.ZERO,i,18 if i==7 else 1)
		scene.add_child(m)
		if i==7:
			m.in_vault=true
			m.phase=.58
			m.pose_tiger(.85)
		if i==0: m.pose_stag(.17)
		if i==Fauna.AMBER_FOX:
			# Open the brush away from the hind legs to show its petal markings.
			m.animated_cast.pose.pose(0.,9.,0.,0.,.60,Vector3.UP,false)
			m.visual.get_node("Wildling/Head").rotation.y=-.36
			m.visual.get_node("Wildling/Tail").rotation=Vector3(.36,.39,0.)
		frame(m,i)
		for j in 2: await RenderingServer.frame_post_draw
		var shot:=board.get_texture().get_image()
		var file: String=P+"%02d-"%(i+1)+NAMES[i]+".png"
		if shot.save_png(file)!=OK:
			quit(1)
			return
		m.free()
		if not args.is_empty():
			quit(stage_portrait(shot,i))
			return
		previews.append(ImageTexture.create_from_image(shot))
	board.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var error:=await atlas()
	quit(error)

func stage_portrait(shot:Image, kind:int) -> Error:
	var before:=Image.new()
	var err:=before.load_webp_from_buffer(FileAccess.get_file_as_bytes(PORTRAITS))
	if err!=OK: return err
	if before.get_size()!=Fauna.atlas_size(): return ERR_INVALID_DATA
	var cell:=Fauna.portrait_rect(kind)
	shot.convert(before.get_format())
	shot.resize(cell.size.x,cell.size.y,Image.INTERPOLATE_LANCZOS)
	var candidate:=before.duplicate() as Image
	candidate.blit_rect(shot,Rect2i(Vector2i.ZERO,cell.size),cell.position)
	err=candidate.save_webp(P+"portraits.webp",false)
	if err!=OK: return err
	var saved:=Image.new()
	err=saved.load_webp_from_buffer(FileAccess.get_file_as_bytes(P+"portraits.webp"))
	if err!=OK: return err
	if saved.get_size()!=before.get_size() or saved.get_region(cell).get_data()!=shot.get_data():
		return ERR_INVALID_DATA
	saved.blit_rect(before,cell,cell.position)
	if saved.get_data()!=before.get_data(): return ERR_INVALID_DATA
	print("ESTATE_PORTRAIT_OK ",kind," ",NAMES[kind]," ",cell," other pixels unchanged")
	return OK

const UI:=preload("res://assets/ui_font.ttc")
func box(view: Node, pos: Vector2, size: Vector2, tint: String):
	var node:=ColorRect.new()
	node.color=Color(tint)
	node.position=pos
	node.size=size
	view.add_child(node)
func caption(view: Node, word: String, pos: Vector2, extent: Vector2, px: int, col: String, right:=false):
	var lbl:=Label.new()
	lbl.add_theme_font_override("font",UI)
	lbl.add_theme_font_size_override("font_size",px)
	lbl.add_theme_color_override("font_color",Color(col))
	lbl.text=word
	lbl.size=extent
	lbl.position=pos
	lbl.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	view.add_child(lbl)

func atlas() -> Error:
	var page:=SubViewport.new()
	page.size=Vector2i(225*6,183*ceili(ORDER.size()/6.0))
	page.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(page)
	box(page,Vector2.ZERO,page.size,"102226")
	for k in ORDER.size():
		var tile:=TextureRect.new()
		tile.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		tile.texture=previews[k]
		tile.position=Vector2(k%6*225,k/6*183)
		tile.size=Vector2(224,154)
		tile.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		page.add_child(tile)
		var tier:=Monster.Fauna.tier(k)
		caption(page,"%02d  "%(k+1)+NAMES[k],tile.position+Vector2(10,154),Vector2(166,27),18,"ffedca")
		caption(page,Monster.Fauna.TITLES[tier],tile.position+Vector2(162,154),Vector2(51,27),15,["8bc4bc","bba1ff","f8b252"][tier],true)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result:=page.get_texture().get_image().save_png(P+"check.png")
	if result!=OK: return result
	# The game uses a single lightweight atlas without baked-in labels.
	page.size=Fauna.atlas_size()
	var index:=0
	for tile in page.get_children():
		if tile is Label: tile.hide()
		if not tile is TextureRect: continue
		var cell:=Fauna.portrait_rect(ORDER[index])
		tile.position=cell.position
		tile.size=cell.size
		index+=1
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return page.get_texture().get_image().save_webp(PORTRAITS,false,.93)
