extends Node3D
## A sealed chamber beneath the surface and cave layers. Built only during a run.
const Decor := preload("res://games/princess/estate_interior.gd")
const Arch := preload("res://games/princess/assets/atlas_ruin_three_arches.glb")
const Pillar := preload("res://games/princess/assets/atlas_ruin_monolith.glb")
const Ivy := preload("res://games/princess/assets/atlas_ruin_ivy.glb")
const Crystal := preload("res://games/princess/assets/atlas_calcite_cluster.glb")
const Paint := preload("res://games/princess/assets/estate_court_paving.gdshader")
const Rock := preload("res://games/cultivation/assets/yunling_limestone.webp")
const TONES := [Color("7ce9bd"),Color("78ccff"),Color("ffae67")]
const BASE := Vector3(0,-360,0)
const START := BASE+Vector3(0,.08,8.5)
const PORTAL := BASE+Vector3(0,0,12)

func build(game, index: int) -> void:
	position=BASE
	var tint: Color=TONES[index]
	var world=game.estate
	var stone:=ShaderMaterial.new()
	stone.shader=Paint
	stone.set_shader_parameter("aggregate",Rock)
	stone.set_shader_parameter("stone_tint",Vector3(.58,.63,.74))
	stone.set_shader_parameter("weathering",.4)
	stone.set_shader_parameter("relief_strength",.024)
	var floor_tile:=MeshInstance3D.new()
	var floor_mesh:=PlaneMesh.new()
	floor_mesh.size=Vector2(34,34)
	floor_tile.mesh=floor_mesh
	floor_tile.material_override=stone
	add_child(floor_tile)
	world.solid(self,Vector3(0,-.32,0),Vector3(34,.64,34))
	# Rounded SDF masonry, grouped instancing, and reused ruin silhouettes.
	var walls:=Decor.Joinery.new()
	for side: float in [-1,1]:
		for level in 10:
			var h:=.58+1.16*level
			var offset:=1.7*(level%2)
			for k in range(-5,6):
				var x:=k*3.4+offset
				var stone_color:=Color("474962").lerp(Color("6c798e"),posmod(level*5+k*3,7)*.105)
				walls.beam(Vector3(x,h,side*16.27),Vector3(3.39,1.15,.9),stone_color)
				walls.beam(Vector3(side*16.27,h,x),Vector3(.9,1.15,3.39),stone_color)
		world.solid(self,Vector3(0,5,side*14.8),Vector3(32,11,.7))
		world.solid(self,Vector3(side*14.8,5,0),Vector3(.7,11,32))
		Decor.prop(self,Arch,Vector3(0,-.45,side*15.12),0 if side<0 else PI,.95)
		for k in range(-2,3):
			var at:=Vector3(14.95*side,0,k*6.58)
			Decor.prop(self,Pillar,at,side*1.4,.74+.13*posmod(k,2))
			Decor.prop(self,Ivy if index==0 else Crystal,at+Vector3(-side*.65,0,.83),k*.73,.84)
			Decor.prop(self,Decor.LANTERN,at+Vector3(-1.2*side,3.4,0),0,1.0)
			if k%2==0: Decor.light(self,at+Vector3(-side*2.2,3.24,0),tint,3.6,10.0)
	walls.beam(Vector3(0,11.62,0),Vector3(34,.5,34),Color("22283e"))
	var surface:=walls.finish(self,0,game.models)
	var masonry:=ShaderMaterial.new()
	masonry.shader=preload("res://games/princess/assets/estate_ruin_stone.gdshader")
	masonry.set_shader_parameter("limestone",Rock)
	masonry.set_shader_parameter("base_height",BASE.y)
	masonry.set_shader_parameter("pigment",[Color("73867c"),Color("7185a2"),Color("685457")][index])
	masonry.set_shader_parameter("moss",.68 if index==0 else .03)
	surface.material_override=masonry
	Decor.light(self,Vector3(0,6.1,-4.1),tint.lerp(Color.WHITE,.52),3.42,23)
	Decor.light(self,Vector3(0,4.7,8.1),Color("ffdbbc"),2.45,16)
	for radius: float in [5.8,6.1,11.55]:
		_ring(radius,Vector3(0,.012,0),tint.darkened(.35))
	_ring(1.54,PORTAL-BASE+Vector3.UP*1.56,tint,true)
	Decor.light(self,PORTAL-BASE+Vector3.UP*1.41,tint,2.1,5)
	world._placard(self,"返回地表",PORTAL-BASE+Vector3.UP*3.72,tint,11.0).visibility_range_begin=3.5

func _ring(radius: float,at: Vector3,tint: Color,upright:=false) -> void:
	var ring:=MeshInstance3D.new()
	var mesh:=TorusMesh.new()
	mesh.inner_radius=radius-(.09 if upright else .022)
	mesh.outer_radius=radius+(.09 if upright else .022)
	mesh.rings=84
	mesh.ring_segments=6
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=tint
	paint.emission_enabled=true
	paint.emission=tint
	paint.emission_energy_multiplier=1.6 if upright else .43
	if upright:
		# The default shoulder orbit starts inside the arch. Fade per pixel
		# so a nearby arc never fills the screen while crossing the portal.
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.distance_fade_mode=BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		paint.distance_fade_min_distance=2.7
		paint.distance_fade_max_distance=4.6
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material=paint
	ring.mesh=mesh
	ring.position=at
	if upright: ring.rotation.x=PI*.5
	add_child(ring)
