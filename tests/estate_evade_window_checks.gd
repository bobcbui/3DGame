extends "res://tests/estate_combat_playtest.gd"
## Use actual input and the gameplay clock. Also force simultaneous contacts
## that cannot be reliably aligned by spawning a randomly spaced herd.
const Evade:=Game.Combat.Evade
const STEP:=1./60.

func frames(n:int) -> void:
	for i in n: await physics_frame

func tap(token:String) -> void:
	press(token,true)
	press(token,false)

func spawn(index:int,kind:int,offset:Vector2) -> Game.Wildling:
	var point:=game.estate.ground(FIELD+offset)
	return game.activities._spawn_wolf(game,ID+index,point,kind,8)

func reset_dodge() -> void:
	game.combat.clear()
	game.combat.endurance=100.
	game.cues._evade_time=0.
	game.cues._fly.clear()

func run() -> void:
	create_timer(80,true,false,true).timeout.connect(func(): quit(1))
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	var here:=game.estate.ground(FIELD)+Vector3.UP*.08
	game._walk_to(here)
	await frames(24)
	var c:=game.combat
	var ui:=game.cues._danger
	game._refresh()
	assert(game.hud._endurance_meter.is_visible_in_tree() and "×2" in game.hud.weapon.text)
	assert(game.hud._endurance_value.text=="100 / 100")
	var outside:=game.estate.outside
	game.activities._origin=FIELD
	game.activities.encounter=Game.Inventory.make_id()
	game.activities.hunt_region=0
	game.activities.hunt_active=true
	game.activities.hunt_left=2
	var wolf:=spawn(0,5,Vector2(0.,-2.12))
	var deer:=spawn(1,4,Vector2(2.3,.15))
	wolf.warmup=.14
	deer.warmup=.14
	assert(ui.update(game) and ui.visible_arcs.size()==2)
	assert(absf(angle_difference(ui.visible_arcs[0].x,ui.visible_arcs[1].x))>1.)
	press("S",true)
	tap("V")
	assert(c.motion_left>0. and c.endurance==50. and not c.evade.rewarded)
	await frames(6)
	assert(c.endurance==50. and not outside.has_node("PerfectEvade"))
	await frames(5)
	press("S",false)
	assert(wolf.recovery>0. and deer.recovery>0.)
	assert(c.endurance==65. and game.health==100 and c.evade.rewarded)
	game._refresh()
	assert(game.hud._endurance_meter.value==65. and "×1" in game.hud.weapon.text)
	assert(outside.has_node("PerfectEvade") and game.combat_audio._cache.has(&"perfect"))
	assert(game.cues._fly.size()==1 and game.cues._fly[0].caption=="精准闪避  +15 耐力")
	assert(not ui.update(game))
	game.activities._remove_wolf(game,ID)
	game.activities._remove_wolf(game,1+ID)
	await frames(38)
	assert(not outside.has_node("PerfectEvade") and not c.evade.origin.is_finite())
	print("EVADE simultaneous melee contacts, one refund, wind cleared")
	# A menu cannot suspend the timers while outdoor enemies still advance.
	game._walk_to(here)
	await frames(20)
	reset_dodge()
	c.guard=.35
	c.cooldowns[c.equipped][2]=.38
	tap("V")
	tap("H")
	assert(game._page=="skills")
	await frames(28)
	assert(c.motion_left==0. and c.guard==0. and c.remaining(2)==0.)
	assert(c.defend(27)==27 and not c.evade.origin.is_finite())
	tap("H")
	await frames(2)
	assert(game._locked and game.player.is_on_floor())
	# Keep the body planted while exercising exact boundaries, packet
	# consumers and cancellation with the actual loaded actors.
	game.set_physics_process(false)
	var foot:=game.player.position
	wolf=spawn(2,5,Vector2(0.,-2.))
	wolf.position=foot+Vector3.FORWARD*2.
	var turtle:=spawn(3,20,Vector2(-3.,-2.))
	turtle.position=foot+Vector3.LEFT*3.4
	turtle.attack.cast(turtle.position,foot,false,false,false)
	turtle.warmup=.12
	assert(turtle.attack.covers(foot) and not turtle.attack.covers(turtle.position))
	assert(Evade.remaining(turtle,turtle.position)==INF)
	assert(Evade.remaining(turtle,foot+Vector3.UP*4.)==INF)
	assert(Evade.remaining(turtle,foot)==.12)
	reset_dodge()
	turtle.prey="somebody_else"
	assert(not ui.update(game))
	tap("V")
	assert(c.evade._incoming.is_empty())
	c.missed_strike(game,turtle)
	assert(not c.evade.rewarded and c.endurance==50.)
	turtle.prey=""
	reset_dodge()
	tap("V")
	# A canceled cast never pays for a dodge, even as its clock expires.
	turtle.attack.step(turtle,foot,false,STEP)
	c.advance_timers(.3)
	assert(not c.evade.rewarded and c.endurance<51. and game.cues._fly.is_empty())
	reset_dodge()
	wolf.warmup=Evade.PRECISE+.001
	tap("V")
	c.receive_hit(game,27,wolf)
	assert(c.endurance==50. and game.cues._fly.back().caption=="闪避" and game.health==100)
	reset_dodge()
	wolf.warmup=Evade.PRECISE
	tap("V")
	var packet:={"id":2+ID,"actor":game.inventory.player_id(),"amount":0,"miss":true}
	game.activities._receive_snapshot(game,"hunt_damage",packet)
	assert(c.evade.rewarded and c.endurance==65.)
	game.activities._receive_snapshot(game,"hunt_damage",packet)
	assert(c.endurance==65. and game.cues._fly.size()==1)
	c.advance_timers(.4)
	game.activities._receive_snapshot(game,"hunt_damage",packet)
	assert(game.health==100 and c.endurance<70.)
	reset_dodge()
	# A charge that grants invulnerability is not a second manual dodge.
	c._move(Vector3.RIGHT,8.,.25,true)
	c.receive_hit(game,27,wolf)
	assert(game.health==100 and c.endurance==100. and not c.evade.rewarded)
	# 40 ms late, from the actual remote foe seen at dodge start.
	reset_dodge()
	wolf.echo_position=wolf.position
	tap("V")
	c.advance_timers(.31)
	assert(c.motion_left==0. and c.defend(27)==27 and c.evade.awaiting_echo(wolf))
	assert(not c.evade.awaiting_echo(turtle))
	var delayed:={"id":ID+2,"actor":game.inventory.player_id(),"amount":27}
	game.activities._receive_snapshot(game,"hunt_damage",delayed)
	assert(c.evade.rewarded and game.health==100 and not c.evade.awaiting_echo(wolf))
	# The same contact cannot block a new hit, and old packets expire.
	reset_dodge()
	tap("V")
	c.advance_timers(.41)
	assert(not c.evade.awaiting_echo(wolf))
	game.activities._receive_snapshot(game,"hunt_damage",delayed)
	assert(game.health==73)
	wolf.warmup=0.
	var tiger:=spawn(4,7,Vector2(0,-6.))
	tiger.position=foot+Vector3.FORWARD*6.
	tiger.tiger_dir=Vector3.BACK
	tiger.tiger_move=tiger.TigerMove.POUNCE
	tiger.tiger_time=.4
	tiger.tiger_speed=26.
	assert(is_equal_approx(Evade.remaining(tiger,foot),.15))
	assert(Evade.remaining(tiger,foot+Vector3.RIGHT*2.2)==INF)
	tiger.struck=true
	assert(Evade.remaining(tiger,foot)==INF)
	game.free()
	print("ESTATE_EVADE_WINDOW_OK timing, geometry, cancellation, packet replay, menu and skill invulnerability")
	quit()
