extends SceneTree

const Game:=preload("res://games/princess/princess_session.gd")
const World:=Game.Estate
const Bag:=Game.Inventory
var game:Game
var fixture:="user://pastimes-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(110).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),fixture)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=fixture
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 6: await physics_frame
	key(KEY_J)
	assert(game._page=="pastimes" and game.hud._page_panel.visible)
	for page: String in game.outings.PAGES:
		game._show(page)
		assert(game.hud._page_body.get_child_count()>0)
	game._show("")
	await riding()
	courses()
	courier()
	fishing()
	bells()
	runes()
	var saved:=Bag.new(fixture)
	assert(saved.preference("courses",{}).routes.size()==2 and saved.preference("riding_lessons",{}).size()==2)
	assert(saved.preference("fishing_log",{}).size()==2 and int(saved.preference("bell_best",0))==5)
	assert(saved.preference("courier_records",{}).size()==2)
	game.free()
	for path in [fixture,saved.path,fixture.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_PASTIMES_OK versioned routes, riding recall and scent, flowers and porcelain, two fishing grounds and aquarium, bell retry and role rules")
	quit()

func goto(p: Vector2) -> void:
	game._walk_to(game.estate.ground(p)+Vector3.UP*.08)
	game._update_location()

func key(code: Key) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	game._input(event)

func riding() -> void:
	var school:=game.outings.school
	goto(school.SCHOOL)
	game._interact()
	assert(game._page=="riding")
	school.begin("recall")
	var initial:=game.horse.position
	goto(World.HORSE_SITE+Vector2(9,5))
	key(KEY_F6)
	assert(school.calling)
	await physics_frame
	assert(initial.distance_to(game.horse.position)<1)
	for frame in 300:
		if not school.calling: break
		await physics_frame
	assert(school.skills.get("recall",false) and initial.distance_to(game.horse.position)>5)
	goto(school.SCHOOL)
	school.begin("scent")
	game._mount()
	for p: Vector2 in school.PRACTICE:
		goto(p+Vector2(.5,.8))
		school.step(.12)
		assert(school.slowed and game._movement_speed(true)<7)
	assert(school.skills.get("scent",false) and game.horse.ears.size()==2)
	game._dismount(true)

func courses() -> void:
	var course:=game.outings.courses
	var a:=World.HORSE_SITE+Vector2(0,4)
	var b:=a+Vector2(0,9)
	var c:=b+Vector2(8,1)
	goto(a)
	key(KEY_F5)
	assert(game.building and game.hud.course_button.visible)
	game.hud.course_button.pressed.emit()
	assert(game._page=="routes" and course.editing)
	course.begin("栗子的三面旗",1,"")
	var id:=str(course.draft.id)
	assert(not course.book.routes.has(id))
	game._mount()
	goto(b)
	key(KEY_F9)
	goto(c)
	course.add_gate(true)
	assert(course.draft.sealed and not course.book.routes.has(id))
	var me:=game.inventory.player_id()
	course.request_start(id,1,true)
	assert(not course.runs.has(me))
	goto(a)
	course.request_start(id,1,true)
	assert(course.runs.has(me) and course.marker.visible)
	goto(c)
	course.step()
	assert(int(course.runs[me].next)==1)
	goto(b)
	course.step()
	goto(c)
	course.step()
	assert(course.draft.is_empty() and course.revision(id,1).name=="栗子的三面旗")
	game._dismount(true)
	goto(World.GARAGE+Vector2(0,8))
	key(KEY_F5)
	game.hud.course_button.pressed.emit()
	course.begin("滨水车道",2,id)
	game.activities.kart.position=game.estate.ground(course.point(course.draft.gates[0]))
	game.activities.enter_car(game)
	var checkpoint:=Vector2(-46,12)
	var finish:=Vector2(-45,23)
	goto(checkpoint)
	key(KEY_F9)
	goto(finish)
	course.add_gate(true)
	goto(World.GARAGE+Vector2(0,8))
	course.request_start(id,2,true)
	goto(checkpoint)
	course.step()
	goto(finish)
	course.step()
	assert(course.book.routes[id].size()==2 and int(course.revision(id,2).mode)==2)
	assert(course.book.records.has(id+"/1/1") and course.book.records.has(id+"/2/2"))
	game.activities.leave_car(game)

func courier() -> void:
	var courier:=game.outings.cargo
	var balance:=game.inventory.count(Bag.AID_KIT)
	goto(courier.STEWARD)
	game._interact()
	assert(game._page=="courier")
	courier.accept("flowers")
	goto(courier.pickup())
	courier.load_cargo()
	assert(courier.order.stage=="pickup")
	game._mount()
	goto(courier.pickup())
	game._interact()
	assert(courier.order.stage=="loaded" and is_instance_valid(courier.freight))
	var start:=courier.here()
	var dest:=courier.destination()
	var count:=ceili(start.distance_to(dest)/25)
	for i in range(1,count+1):
		goto(start.lerp(dest,float(i)/count))
		courier.step(.5)
	game._interact()
	assert(courier.order.is_empty() and game.inventory.count(Bag.AID_KIT)==balance+3)
	game._dismount(true)
	goto(courier.STEWARD)
	courier.accept("china")
	goto(courier.pickup())
	game._interact()
	assert(courier.order.stage=="loaded" and game.activities.car and game.activities.selected_vehicle=="touring" and courier.order.loan)
	for p:Vector2 in World.CART_SHORTCUT:
		goto(p)
		game.activities.speed=24
		courier.step(1.1)
	game.activities.speed=1
	courier.step(.12)
	assert(courier.condition<70 and courier.cracks.visible)
	game._interact()
	assert(courier.order.is_empty() and not game.activities.car and game.activities.selected_vehicle=="rose")
	assert(game.inventory.count(Bag.AID_KIT)>balance+3 and game.inventory.count(Bag.TOURING)==0)

func fishing() -> void:
	var fish:=game.outings.fish
	for site in 2:
		goto(fish.BANKS[site])
		game._interact()
		assert(game._page=="fishing")
		fish.cast(site*2+1)
		assert(fish.active() and fish.rod.visible and not game.weapon_hand.visible)
		for i in 1600:
			if fish.stage=="bite": fish.press(true)
			elif fish.stage=="reeling":
				if fish.holding and fish.tension>.77: fish.press(false)
				elif not fish.holding and fish.tension<.34: fish.press(true)
			fish.step(.025)
			if not fish.active(): break
		assert(game.inventory.preference("fishing_log",{}).has(str(site)))
		var row:Dictionary=game.inventory.preference("fishing_log",{})[str(site)].best
		assert(float(row.length)>15 and row.catcher==game.character_data.name)
		fish.choose(row)
		assert(is_instance_valid(fish.resident) and fish.shown.site==["游艇码头","河谷石桥"][site])
	goto(fish.TANK+Vector2(0,1.1))
	assert(game._near()=="aquarium")
	game._interact()
	assert(game._page=="fishing")
	game._show("")

func runes() -> void:
	goto(World.Geo.CAMPS[3])
	game.activities.request(game,"hunt_begin")
	var boss=game._wildlings.filter(func(n): return n.kind==6)[0]
	var ward:=game.outings.runes
	var id:=int(boss.get_meta("space_wolf"))
	goto(Vector2(boss.position.x,boss.position.z)+Vector2(0,2))
	game.combat.target=boss
	game.combat.hold(0,KEY_E)
	game.combat.automatic=true
	boss.warmup=.05
	boss.show_windup()
	ward.raise_shield(boss,id)
	game.combat.tick(game,.1)
	assert(boss.shielded and not boss.telegraph.visible and boss.warmup==0.)
	assert(not game.combat.automatic and game.combat.held_slot<0)
	assert(ward.shell.visible and "岩盾" in game.combat.caption())
	var encounter:=str(ward.state.encounter)
	var stones:Array=ward.state.points.duplicate(true)
	var me:=game.inventory.player_id()
	var hp:int=boss.health
	game._hit({"position":boss.position,"collider":boss},47)
	assert(boss.health==hp and not boss.participants.has(me))
	goto(ward.point(stones[1]))
	ward.ask("rune_activate",{"index":1,"encounter":encounter})
	assert(not boss.participants.has(me))
	goto(ward.point(stones[0]))
	game._interact()
	assert(ward.state.next==1 and boss.roles[me].runes==1)
	ward.step(ward.WINDOW+.2)
	assert(ward.state.next==0 and boss.shielded)
	game._interact()
	assert(boss.roles[me].runes==1)
	var start:=ward.point(stones[0])
	var end:=ward.point(stones[1])
	var seconds:=start.distance_to(end)/3.65
	for i in range(1,41):
		goto(start.lerp(end,float(i)/40))
		ward.step(seconds/40)
	game._interact()
	assert(not ward.blocked(id) and not ward.shell.visible and boss.roles[me].runes==2 and not boss.roles[me].has("hits"))
	assert(not boss.shielded and boss.stagger_left==3. and "破盾" in game.combat.caption())
	assert(boss.step(.1,boss.position)==0 and boss.warmup==0. and boss.stagger_left<3.)

func bells() -> void:
	var bell:=game.outings.bells
	goto(bell.SITE+Vector2(0,1))
	game._equip(Game.Weapon.BOW)
	game._interact()
	assert(game._page=="bells")
	bell.ask("bell_start",{"duo":false})
	game._show("")
	for round_no in 2:
		game._hit({"position":bell.bells[0].global_position,"collider":bell.bells[0].get_parent()},10)
		assert(bell.state.phase=="shoot" and bell.state.seq.has(0) and bell.state.seq.has(1) and bell.state.seq.has(2))
		for i in 3:
			var index:=int(bell.state.seq[i])
			if round_no==0 and i==1:
				var miss=game.estate.targets[(index+1)%3]
				game._hit({"position":miss.global_position,"collider":miss},10)
				assert(bell.state.phase=="failed" and bell.state.failed==1)
				bell.ask("bell_retry")
			var plate=game.estate.targets[index]
			assert(bell.halos[index].visible)
			game._hit({"position":plate.global_position,"collider":plate},10)
	assert(bell.state.phase=="done" and bell.state.best==5)
