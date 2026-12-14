extends "res://tests/estate_combat_lan_checks.gd"
## Two real processes observe the same player cast, field attacks and rune puzzle.
const SporeCast:=preload("res://games/princess/estate_spore_cast.gd")
const TURTLE:=FOE+20
const BIRD:=FOE+9
const OWL:=FOE+22
var _gusts:=0
var _rakes:=0
var _touch:Array=[]
var _claw_cleared:=false

func check_stars() -> void:
	var field:=game.estate.outside
	var point:=game.estate.ground(FIELD+Vector2(1.,-10.))
	if owner:
		game._switch_slot(Game.Weapon.STAFF)
		game.combat.cast(game,4,true,point)
	await wait_until(func():return field.has_node("StarRise") and field.has_node("Skyfall"),"paired stars")
	if _failed: return
	var actor:=game.character if owner else visitor
	var rise:=field.get_node("StarRise") as Game.Combat.Fx.StarRise
	var rain:=field.get_node("Skyfall") as Game.Combat.Fx.Skyfall
	verify(rise.mesh.get_surface_count()==1 and rise._lamp and actor.is_ancestor_of(rise._lamp),"light bound to caster")
	verify(rain.global_position.distance_to(point)<.02 and actor.motion.combat.kind=="cast","shared impact position")
	verify((game.combat.remaining(4)>0.)==owner,"cooldown belongs to caster")
	await wait_until(func():return rise._age>=rise.Pose.STAR_PEAK+.035,"staff lift")
	if _failed: return
	var high:=rise.global_position
	var height:=high.y-actor.global_position.y
	verify(height>2.05 and actor.motion.combat.star_lift()>.95,"distinct raised pose")
	await wait_until(func():return rise._age>.425,"descending star")
	if _failed: return
	verify(rise.global_position.distance_to(high)<.001,"detached from returning hand")
	print("STAR_RELEASE ",role," height=",height," ground=",rain.global_position)
	var lift_id:=rise.get_instance_id()
	var fall_id:=rain.get_instance_id()
	await wait_until(func():return not is_instance_id_valid(lift_id) and not is_instance_id_valid(fall_id),"spell cleanup")
	await sync("starsGone")

func _record_claw(source:Node3D) -> void:
	var bird:=game.activities.animal(OWL)
	_rakes+=1
	var at:=Time.get_unix_time_from_system()
	verify(source==bird.get_node_or_null("MoonClaw") and source.mesh!=null,"real moon claw")
	var air:=source.get_child(0) as MeshInstance3D
	verify(air.mesh!=null and air.global_position.distance_to(bird.dive.target)<.01,"air strokes on target")
	var claws:PackedVector3Array=bird.dive.pose.claws()
	_touch=[at,bird.global_position,air.global_position,claws[0],claws[1]]
	# A slow observer can receive the departure packet after the .59 s
	# effect has expired. Check its last transform while it is still valid.
	var goal:=bird.dive.target
	air.tree_exiting.connect(func():
		verify(air.global_position.distance_to(goal)<.01,"claw stays behind at cleanup")
		_claw_cleared=true,CONNECT_ONE_SHOT)
	_mark(role+"touch",var_to_str(_touch))

func check_dive() -> void:
	var acts:=game.activities
	if owner:
		acts._origin=FIELD
		acts.encounter=Inventory.make_id()
		acts.hunt_active=true
		acts.hunt_left=1
		acts._spawn_wolf(game,OWL,game.estate.ground(FIELD+Vector2(-.72,-10.)),22,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(acts.animal(OWL)),"owl spawn")
	if _failed: return
	var bird:=acts.animal(OWL)
	bird.ground_strike.connect(_record_claw)
	await wait_until(func():return bird.warmup>0. and bird.dive.visible,"locked owl warning")
	if _failed: return
	var target:=bird.dive.target
	verify(_rakes==0 and bird.dive.count==0 and not bird.has_node("MoonClaw"),"no early rake")
	print("OWL_WARN ",role," left=",bird.warmup," target=",target)
	await wait_until(func():return _rakes>0,"physical owl strike")
	if _failed: return
	var effect:=bird.get_node("MoonClaw") as MeshInstance3D
	var air:=effect.get_child(0) as MeshInstance3D
	var landing:Vector3=_touch[1]
	var gap:float=(landing-target).slide(Vector3.UP).length()
	verify(absf(gap-bird.dive.BRAKE)<.18 and not bird.dive.visible,"owl brakes at warning")
	await wait_until(func():return bird.recovery>0. and bird.global_position.distance_to(landing)>.40,"owl departure")
	if _failed: return
	if is_instance_valid(air): verify(air.global_position.distance_to(target)<.01,"claw stays behind")
	await wait_until(func():return not bird.has_node("MoonClaw"),"claw cleanup")
	verify(_claw_cleared and _rakes==1 and bird.dive.count==1 and not is_instance_valid(effect) and not is_instance_valid(air),"one rake and cleanup")
	await sync("rake")
	if _failed: return
	# Compare at the signal itself, before either bird starts to bank.
	var peer:Array=str_to_var(_read(("guest" if owner else "host")+"touch"))
	var delay:=absf(float(_touch[0])-float(peer[0]))
	var error:=0.
	for i in range(1,5): error=maxf(error,Vector3(_touch[i]).distance_to(peer[i]))
	print("OWL_RELEASE ",role," signals=",_rakes," gap=",gap," peer drift=",error," seconds=",delay)
	verify(delay<.22 and error<.18,"owl contact time and positions")
	if owner:
		acts._remove_wolf(game,OWL)
		acts.hunt_active=false
		acts.hunt_left=0
		acts._share_hunt(game)
	await wait_until(func():return not is_instance_valid(acts.animal(OWL)),"remove owl")
	await sync("no_owl")

func check_fox() -> void:
	var acts:=game.activities
	var id:=FOE+Game.Wildling.Fauna.AMBER_FOX
	if owner:
		acts._origin=FIELD
		acts.encounter=Inventory.make_id()
		acts.hunt_active=true
		acts.hunt_left=1
		acts._spawn_wolf(game,id,game.estate.ground(FIELD+Vector2(-.72,-10.)),Game.Wildling.Fauna.AMBER_FOX,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(acts.animal(id)),"fox spawn")
	if _failed: return
	var fox:=acts.animal(id)
	var cast:=fox.animated_cast as Game.Wildling.FoxRush
	var impacts:Array=[]
	fox.ground_strike.connect(func(effect:Node3D):
		impacts.append([effect.global_position,fox.global_position,Time.get_unix_time_from_system()])
		_mark(role+"fox",var_to_str(impacts[0])))
	await wait_until(func():return cast.visible and fox.warmup>0.,"fox windup")
	if _failed: return
	var origin:=cast.origin
	var goal:=cast.target
	verify(impacts.is_empty() and cast.impacts.size()==5,"fox warning lane")
	await wait_until(func():return not impacts.is_empty(),"fox contact")
	if _failed: return
	await sync("foxHit")
	if _failed: return
	var here:Array=impacts[0]
	var peer:Array=str_to_var(_read(("guest" if owner else "host")+"fox"))
	var delay:=absf(float(here[2])-float(peer[2]))
	var drift:=Vector3(here[1]).distance_to(peer[1])
	verify(Vector3(here[0]).distance_to(origin)<.02 and Vector3(peer[0]).distance_to(origin)<.02,"same fox track")
	verify(cast.target==goal and drift<.15 and delay<.22,"fixed fox landing")
	await wait_until(func():return not fox.has_node("FoxPetals"),"fox petals cleanup")
	verify(impacts.size()==1 and cast.count==1 and game.combat_audio._cache.has(&"fox_rush"),"single audible rush")
	print("FOX_RELEASE ",role," signals=",impacts.size()," drift=",drift," seconds=",delay)
	await sync("foxGone")
	if owner:
		acts._remove_wolf(game,id)
		acts.hunt_active=false
		acts.hunt_left=0
		acts._share_hunt(game)
	await wait_until(func():return not is_instance_valid(acts.animal(id)),"remove fox")
	await sync("no_fox")

func check_pollen(kind:int,tag:String) -> void:
	var enemy:=FOE+kind
	var acts:=game.activities
	if owner:
		acts._origin=FIELD
		acts.encounter=Inventory.make_id()
		acts.hunt_active=true
		acts.hunt_left=1
		acts._spawn_wolf(game,enemy,game.estate.ground(FIELD+Vector2(.42,-12.)),kind,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(acts.animal(enemy)),"caster spawn")
	if _failed: return
	var caster:=acts.animal(enemy)
	var cast:=caster.animated_cast as SporeCast
	var contacts:Array=[]
	caster.ground_strike.connect(func(effect:Node3D):
		contacts.append(effect)
		_mark(role+tag,var_to_str([effect.global_position,Time.get_unix_time_from_system()])))
	await wait_until(func():return cast.visible and cast.seed and cast.seed.is_visible_in_tree(),"pollen warning")
	if _failed: return
	var soil:=cast.seed.global_position
	verify(cast.count==0 and contacts.is_empty(),"no early bloom")
	await wait_until(func():return contacts.size()>0,"spore landing")
	if _failed: return
	var bloom:Node3D=contacts[0]
	var bloom_id:=bloom.get_instance_id()
	verify(not cast.visible and bloom.global_position.distance_to(soil)<.01,"bloom on marked spot")
	await sync(tag+"blossom")
	if _failed: return
	var here:Array=str_to_var(_read(role+tag))
	var peer:Array=str_to_var(_read(("guest" if owner else "host")+tag))
	var drift:=Vector3(here[0]).distance_to(peer[0])
	var delay:=absf(float(here[1])-float(peer[1]))
	verify(drift<.035 and delay<.22,"pollen time and position")
	await wait_until(func():return not is_instance_id_valid(bloom_id),"bloom cleanup")
	verify(contacts.size()==1 and cast.count==1,"one confirmed spore impact")
	print(tag,"_RELEASE ",role," signals=",contacts.size()," drift=",drift," seconds=",delay)
	await sync(tag+"bloomGone")
	if owner:
		acts._remove_wolf(game,enemy)
		acts.hunt_active=false
		acts.hunt_left=0
		acts._share_hunt(game)
	await wait_until(func():return not is_instance_valid(acts.animal(enemy)),"remove caster")
	await sync(tag+"removed")

func check_tide() -> void:
	var acts:=game.activities
	var start:=game.player.position
	var before:=game.health
	var host_id:=game.inventory.player_id() if owner else other
	if owner:
		acts._origin=FIELD
		acts.encounter=Inventory.make_id()
		acts.hunt_active=true
		acts.hunt_left=1
		acts._spawn_wolf(game,TURTLE,game.estate.ground(FIELD+Vector2(-1.48,-6.55)),Game.Wildling.Fauna.POND_TURTLE,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(acts.animal(TURTLE)),"spawn turtle")
	if _failed: return
	var turtle:=acts.animal(TURTLE)
	var cast:=turtle.animated_cast as Game.Wildling.TurtleCast
	var contacts:Array=[]
	turtle.ground_strike.connect(func(effect:Node3D):
		contacts.append(effect.get_instance_id())
		_mark(role+"tide",var_to_str([effect.global_position,Time.get_unix_time_from_system()])))
	await wait_until(func():return cast.visible and cast.current and cast.current.is_visible_in_tree(),"watch shell gather")
	if _failed: return
	var center:=cast.origin
	verify(turtle.prey==host_id and is_equal_approx(cast.impacts[0].w,1.83),"outer ring targeting host")
	verify(cast.covers(game.player.position),"both start in the annulus")
	verify(Game.Combat.Evade.local_threat(turtle,false,game.inventory.player_id())==owner,"only original target has a dodge clock")
	if _failed: return
	if not owner:
		# Cross the outer band and become the nearer player after the
		# warning was already committed to the host.
		game._walk_to(game.estate.ground(Vector2(center.x+1.24,center.z))+Vector3.UP*.08)
		game._update_location()
		game._presence_left=0.
	else:
		await wait_until(func():return game.room.positions[other][0].distance_to(center)<1.8,"guest in quiet center")
		if _failed: return
		await frames(2)
		verify(turtle.warmup>0. and turtle.prey==host_id,"no retarget on crossing")
	await wait_until(func():return not contacts.is_empty(),"shell impact")
	if _failed: return
	await sync("tideHit")
	if _failed: return
	var here:Array=str_to_var(_read(role+"tide"))
	var peer:Array=str_to_var(_read(("guest" if owner else "host")+"tide"))
	var delay:=absf(float(here[1])-float(peer[1]))
	verify(Vector3(here[0]).distance_to(center)<.01 and Vector3(peer[0]).distance_to(center)<.02,"same wave center")
	verify(delay<.22 and not cast.visible and not cast.current.is_visible_in_tree(),"wave replaces warning")
	await wait_until(func():return not is_instance_id_valid(contacts[0]),"wave cleanup")
	verify(cast.count==1 and contacts.size()==1,"one wave")
	verify(before-game.health==(9 if owner else 0),"host took the committed hit")
	print("POND_RELEASE ",role," signals=",contacts.size()," damage=",before-game.health," seconds=",delay)
	await sync("tideGone")
	if owner:
		acts._remove_wolf(game,TURTLE)
		acts.hunt_active=false
		acts.hunt_left=0
		acts._share_hunt(game)
	else:
		game._walk_to(start+Vector3.UP*.08)
		game._update_location()
		game._presence_left=0.
	await wait_until(func():return not is_instance_valid(acts.animal(TURTLE)),"remove turtle")
	if owner: await wait_until(func():return game.room.positions[other][0].distance_to(center)>4.5,"guest back")
	await sync("no_turtle")

func check_gust() -> void:
	var acts:=game.activities
	if owner:
		acts._origin=FIELD
		acts.encounter=Inventory.make_id()
		acts.hunt_active=true
		acts.hunt_left=1
		acts._spawn_wolf(game,BIRD,game.estate.ground(FIELD+Vector2(.72,-7.5)),9,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(acts.animal(BIRD)),"crane spawn")
	if _failed: return
	var bird:=acts.animal(BIRD)
	bird.ground_strike.connect(func(source:Node3D):
		if source==bird: _gusts+=1)
	await wait_until(func():return bird.warmup>0. and bird.telegraph and bird.telegraph.visible,"crane windup")
	if _failed: return
	verify(bird.slams==0 and _gusts==0 and not bird.has_node("FrostGust"),"no premature gust")
	var at:Vector3=bird.telegraph.global_position
	var paint:=bird.telegraph.material_override as ShaderMaterial
	verify(is_equal_approx(paint.get_shader_parameter("radius"),bird.attack_range+bird.REACH_MARGIN),"crane reach")
	print("FROST_WARN ",role," left=",bird.warmup," center=",at)
	await wait_until(func():return _gusts>0 and bird.has_node("FrostGust"),"crane gust")
	if _failed: return
	var gust:=bird.get_node("FrostGust") as MeshInstance3D
	verify(gust.mesh!=null and gust.global_position.distance_to(at)<.08,"gust follows warning")
	verify(not bird.telegraph.visible and bird.warmup==0.,"warning cleared")
	await wait_until(func():return bird.recovery>0. and bird.global_position.distance_to(at)>.55,"circling after gust")
	verify(is_instance_valid(gust) and gust.global_position.distance_to(at)<.08,"gust stays on ground")
	# A guest may finish its own countdown before the next hunt snapshot.
	# Keep observing through cleanup and several authoritative updates.
	await wait_until(func():return not bird.has_node("FrostGust"),"gust cleanup")
	verify(_gusts==1 and bird.slams==1 and not is_instance_valid(gust),"no gust replay")
	print("FROST_RELEASE ",role," signals=",_gusts," slams=",bird.slams)
	await sync("gust")
	if owner:
		acts._remove_wolf(game,BIRD)
		acts.hunt_active=false
		acts.hunt_left=0
		acts._share_hunt(game)
	await wait_until(func():return not is_instance_valid(acts.animal(BIRD)),"remove crane")
	await sync("no_crane")

func run() -> void:
	await start_pair()
	if _failed: return
	var id:=game.inventory.player_id()
	var room:=game.room
	await sync("pair")
	print("PAIR ",role)
	await check_stars()
	if _failed: return
	await check_dive()
	if _failed: return
	await check_fox()
	if _failed: return
	await check_pollen(Game.Wildling.Fauna.STAR_MOTH,"MOTH")
	if _failed: return
	await check_pollen(Game.Wildling.Fauna.PARASOL,"PARASOL")
	if _failed: return
	await check_tide()
	if _failed: return
	await check_gust()
	if _failed: return
	var acts:=game.activities
	if owner:
		acts._origin=FIELD
		acts.encounter=Inventory.make_id()
		acts.hunt_active=true
		acts.hunt_left=1
		acts._spawn_wolf(game,FOE,game.estate.ground(FIELD+Vector2(.72,-5.5)),6,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(acts.animal(FOE)),"golem spawn")
	var b:=acts.animal(FOE)
	var ward:=game.outings.runes
	game.combat.target=b
	await wait_until(func():return b.warmup>0. and b.telegraph and b.telegraph.visible,"readable windup")
	await wait_until(func():return b.slams>=1,"actual contact")
	verify(b.slams==1,"one contact")
	print("CONTACT ",role," slams=",b.slams," hp=",game.health)
	await sync("contact")
	if owner:
		acts._apply_damage(game,FOE,b,b.maximum-1)
	await wait_until(func():return ward.blocked(FOE) and b.shielded and ward.shell.visible,"raised ward")
	verify(b.health*2==b.maximum,"threshold")
	print("BARRIER ",role," hp=",b.health)
	var i:=0 if owner else 1
	var place:Vector2=ward.point(ward.state.points[i])
	game._walk_to(game.estate.ground(place)+Vector3.UP*.08)
	game._update_location()
	await wait_until(func():return game.room.positions[other][0].distance_to(game.player.position)>16.,"opposite sides")
	await sync("arrived")
	if owner: game._interact()
	await wait_until(func():return ward.state.get("next",-1)==1,"west rune")
	print("WEST ",role," seconds=",ward.state.seconds)
	await sync("first")
	if not owner: game._interact()
	await wait_until(func():return ward.state.is_empty() and not b.shielded and b.stagger_left>0.,"shield down")
	verify(not ward.shell.visible and b.warmup==0. and b.slams==1,"no phantom slam")
	print("BROKEN ",role," ",b.stagger_left)
	if owner:
		verify(b.roles[id].runes==1 and b.roles[other].runes==1,"split credit")
	await sync("broken")
	await wait_until(func():return b.stagger_left<=0.,"recover")
	verify(b.slams==1,"no slam replay")
	await sync("recover")
	if owner: room.leave()
	else: await wait_until(func():return room.mode==Game.Room.Mode.SOLO,"host closed room")
	game.free()
	if not _failed: print("QUAKE_LAN_OK ",role)
	quit(int(_failed))
