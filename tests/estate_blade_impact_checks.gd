extends SceneTree
## Real, depth-tested wolf and blade flash. Count newly lit pixels at contact
## and during the falling sparks, then check that the view is removed.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const Fx:=preload("res://games/princess/estate_skill_fx.gd")
var camera:=Camera3D.new()
var arena:=Node3D.new()
var dungeons
var view:=SubViewport.new()

func active() -> bool: return true
func _initialize() -> void: run.call_deferred()

func lit(before:Image,after:Image) -> int:
	var count:=0
	for y in range(85,265):
		for x in range(200,440):
			var p:=after.get_pixel(x,y)
			if p.r>.72 and p.r>before.get_pixel(x,y).r+.3 and p.g>.40: count+=1
	return count

func run() -> void:
	dungeons=self
	create_timer(5.,true,false,true).timeout.connect(func(): quit(1))
	view.size=Vector2i(640,360)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(arena)
	arena.add_child(camera)
	camera.current=true
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("173552")
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("91bdff")
	var wolf:=Beast.new()
	wolf.setup(Vector3.ZERO,5,8)
	arena.add_child(wolf)
	var aim:=Vector3.UP*Beast.Fauna.aim_height(5)
	var renderer:=DisplayServer.get_name()!="headless"
	var shared:Mesh
	var index:=0
	for move in ["slash","rising_slash","finishing_slash","heavy","thrust"]:
		camera.position=Vector3(0,2.,5.).rotated(Vector3.UP,[0.,.68,1.4,-1.26,-.45][index])
		camera.look_at(aim)
		var plain:Image
		if renderer:
			await RenderingServer.frame_post_draw
			plain=view.get_texture().get_image()
		Fx.blade_impact(self,wolf.visual,aim,aim-Vector3(0.,1.26,2.2),Fx.SUN,move,index==3)
		var flash:=arena.get_node("BladeImpact") as Fx.BladeImpact
		assert(flash and flash.mesh.get_surface_count()==1 and flash.global_position.distance_to(aim)<1.1)
		if shared: assert(shared==flash.mesh)
		shared=flash.mesh
		flash.set_process(false)
		flash._process(.062)
		if renderer:
			await RenderingServer.frame_post_draw
			var stroke:=lit(plain,view.get_texture().get_image())
			flash._process(.096)
			await RenderingServer.frame_post_draw
			var sparks:=lit(plain,view.get_texture().get_image())
			print("IMPACT ",move," stroke=",stroke," sparks=",sparks)
			assert(stroke>=26 and sparks>=5)
		flash._process(.4)
		await process_frame
		assert(not is_instance_valid(flash))
		index+=1
	print("ESTATE_BLADE_IMPACT_OK")
	quit()
