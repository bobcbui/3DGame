extends SceneTree
## Isolated host and guest field controllers, no world generation or sockets.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const Room:=Activities.Room
const DT:=1./60.
const HERE:=Vector3(-62,4,-590)
var guest:=Activities.new()
var host:=Activities.new()
var game:Dictionary

class Party:
	var mode:=Room.Mode.GUEST
	var packet:Dictionary
	func player_id() -> String: return "visitor"
	func broadcast_activity(event:String,values:Dictionary) -> void:
		assert(event=="hunt")
		packet=values.duplicate(true)

func _initialize() -> void:
	create_timer(20,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func hunt(frame:Array) -> void:
	var wolves:={12:frame} if not frame.is_empty() else {}
	guest._receive_snapshot(game,"hunt",{"wolves":wolves,"active":not wolves.is_empty(),
		"origin":Vector2(HERE.x,HERE.z),"region":2,"left":wolves.size()})

func run() -> void:
	var outside:=Node3D.new()
	root.add_child(outside)
	var party:=Party.new()
	game={"estate":{"outside":outside},"room":party,"inventory":party,"combat":{"target":null},"_wildlings":[]}
	guest._track_mark=Label3D.new()
	outside.add_child(guest._track_mark)
	# A guest joining a hunt gets the first host pose immediately.
	hunt([HERE,3.1,165,5,0.,0.,"",8])
	var wolf:=guest.animal(12)
	assert(wolf.position==HERE and is_equal_approx(wolf.rotation.y,3.1))
	for i in 11: guest.step(game,DT)
	var point:=HERE+Vector3.RIGHT*.825
	hunt([point,-3.1,165,5,0.,0.,"",8])
	assert(wolf.position==HERE and absf(wolf.echo_speed-4.5)<.01)
	var leg:=wolf.visual.get_node("LFront") as Node3D
	var stance:=leg.basis
	var farthest:=0.
	for i in 11:
		var at:=wolf.position
		guest.step(game,DT)
		var dist:=wolf.position.distance_to(at)
		farthest=maxf(farthest,dist)
		assert(dist>.07 and dist<.08 and absf(wolf.rotation.y)>3.)
	assert(wolf.position.distance_to(point)<.001 and not leg.basis.is_equal_approx(stance))
	# A fresh packet can begin a warning before the last stride has settled.
	var strike:=point+Vector3.RIGHT*.3
	var alarms:=[]
	wolf.bite_warning.connect(func(b): alarms.append(b))
	hunt([strike,.3,140,5,.44,0.,"",8,{"burn":1.3,"pace":0.}])
	var resident:=[HERE,.3,140,5,8,HERE,0.,0.]
	guest._receive_snapshot(game,"residents",{-8:resident+[{"windup":.44}]})
	var other:=guest.animal(-8)
	other.bite_warning.connect(func(b): alarms.append(b))
	wolf.react_to_hit(Vector3.FORWARD,1.)
	for i in 15:
		guest.step(game,DT)
		wolf._process(DT)
		assert(wolf.telegraph.visible and other.telegraph.visible)
		assert(wolf.telegraph.global_position.distance_to(strike+Vector3.UP*.16)<.001)
		assert(is_equal_approx(wolf.warmup,other.warmup))
	assert(alarms.size()==2 and wolf.visual.position.z<-.05 and wolf.burn_left<1.1)
	assert(wolf.health==140 and wolf.recovery==0.)
	for i in 12: guest.step(game,DT)
	assert(not wolf.telegraph.visible and wolf.visual.position.z>.2)
	hunt([strike,.3,140,5,.2,0.,"",8])
	guest.step(game,DT)
	assert(alarms.size()==2 and wolf.burn_left==0.)
	# A long move should neither sweep the whole island nor retain a warning.
	var away:=HERE+Vector3.RIGHT*580.
	hunt([away,1.5,165,5,0.,0.,"",8])
	assert(wolf.position==away and not wolf.telegraph.visible)
	guest.step(game,DT)
	assert(wolf.position==away)
	wolf.health=0
	var remnant:=wolf.visual
	remnant.reparent(outside,true)
	var before:=remnant.global_transform
	guest.step(game,DT)
	assert(remnant.global_transform==before)
	game.combat.target=wolf
	hunt([])
	assert(game.combat.target==null and wolf.is_queued_for_deletion() and guest.animal(12)==null)
	guest._receive_snapshot(game,"residents",{})
	assert(guest._field_pack.is_empty())
	await physics_frame
	# Legacy hunts may have just the original five fields. Keep observation
	# blending separate from the serpent's own basking animation.
	hunt([HERE,0.,48,0,0.])
	hunt([HERE,0.,48,0,0.,.95,"drink",{"burn":1.}])
	for i in 20: guest.step(game,DT)
	assert(guest.animal(12).drink_pose>.8 and guest.animal(12).burn_left>.5)
	hunt([HERE,0.,50,2,0.,0.,"bask"])
	for i in 20: guest.step(game,DT)
	var snake:=guest.animal(12)
	assert(snake.bask_pose>.65 and snake.visual.position.y<.3)
	hunt([])
	# Exercise actual host output, including overrides added to the tail.
	var sender:=Party.new()
	sender.mode=Room.Mode.HOST
	var live:={"estate":{"outside":outside},"room":sender,"combat":{"target":null},"_wildlings":[]}
	var runner:=host._spawn_wolf(live,4,HERE,5,8)
	runner.velocity=Vector3(4.,-1.,0.)
	runner.burn_left=1.5
	var fox:=host._spawn_wolf(live,7,HERE,11,8)
	fox.prey="visitor"
	fox.warmup=.38
	fox.attack.cast(HERE,HERE+Vector3.BACK*4.,false,true,false)
	var tiger:=host._spawn_wolf(live,8,HERE,7,18)
	tiger.tiger_move=Beast.TigerMove.WARN
	tiger.pounces=1
	tiger.tiger_time=.62
	tiger.tiger_speed=23.
	host.hunt_active=true
	host.hunt_left=3
	host._share_hunt(live)
	assert(sender.packet.wolves[4].slice(0,8)==[HERE,0.,runner.health,5,0.,0.,"",8])
	guest._receive_snapshot(game,"hunt",sender.packet)
	var mirror:=guest.animal(7)
	assert(mirror.prey=="visitor")
	var clock:=mirror.attack.material_override as ShaderMaterial
	assert(is_equal_approx(clock.get_shader_parameter("progress"),1.-.38/fox.attack.windup))
	# A resident can cast the same move at a different time in the same pack.
	var other_cast:=[HERE,0.,fox.health,11,8,HERE,0.,0.,.26,HERE,fox.attack.target,false,false]
	guest._receive_snapshot(game,"residents",{-7:other_cast})
	var second:=guest.animal(-7).attack.material_override as ShaderMaterial
	assert(second!=clock and is_equal_approx(second.get_shader_parameter("progress"),1.-.26/fox.attack.windup))
	guest.step(game,DT)
	assert(guest.animal(4).echo_speed==4. and guest.animal(4).burn_left>1.4)
	assert(is_equal_approx(clock.get_shader_parameter("progress"),1.-(.38-DT)/fox.attack.windup))
	assert(is_equal_approx(second.get_shader_parameter("progress"),1.-(.26-DT)/fox.attack.windup))
	guest._receive_snapshot(game,"residents",{})
	assert(mirror.attack.visible and mirror.attack.surge and mirror.attack.target==fox.attack.target)
	assert(guest.animal(8).pounces==1 and guest.animal(8).telegraph.visible)
	# The next packet advances the same geometry and clock in place.
	fox.warmup=.14
	host._share_hunt(live)
	guest._receive_snapshot(game,"hunt",sender.packet)
	assert(mirror.attack.material_override==clock)
	assert(is_equal_approx(clock.get_shader_parameter("progress"),1.-.14/fox.attack.windup))
	fox.warmup=0.
	host._share_hunt(live)
	guest._receive_snapshot(game,"hunt",sender.packet)
	assert(mirror.prey.is_empty())
	guest.step(game,DT)
	assert(not mirror.attack.visible)
	hunt([])
	for id in host._field_pack.keys(): host._remove_wolf(live,id)
	# Old resident tiger frames can end in a burn map rather than a count.
	var boss:=[HERE,.8,564,7,18,HERE,Beast.TigerMove.WARN,.62,20.,0.,0.]
	guest._receive_snapshot(game,"residents",{-9:boss+[{"burn":1.4}]})
	guest.step(game,DT)
	var cat:=guest.animal(-9)
	assert(cat.pounces==0 and cat.burn_left>1.)
	boss[0]=HERE+Vector3.RIGHT*3.
	boss[1]=-1.2
	guest._receive_snapshot(game,"residents",{-9:boss+[1]})
	guest.step(game,DT)
	assert(cat.pounces==1 and cat.position.distance_to(boss[0])>1.)
	assert(cat.telegraph.global_position.is_equal_approx(boss[0]))
	assert(cat.telegraph.global_basis.z.is_equal_approx(Vector3.BACK.rotated(Vector3.UP,-1.2)))
	guest._receive_snapshot(game,"residents",{})
	assert(guest._field_pack.is_empty() and game._wildlings.is_empty())
	await physics_frame
	print("ESTATE_HUNT_ECHO_OK max_step=",farthest," alerts=",alarms.size())
	quit()
