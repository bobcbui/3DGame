extends SceneTree
const Game := preload("res://games/princess/princess_session.gd")
const Trials := preload("res://games/princess/estate_dungeons.gd")
const Beast := Game.Wildling
var file:="user://vault-%s.json"%OS.get_process_id()
var game: Game

func _initialize() -> void:
	create_timer(110,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func frames(n:int) -> void:
	for i in n: await physics_frame

func picture(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/vault-"+label+".png")

func enter(index: int) -> void:
	game._show("quest")
	game.hud.dungeon_requested.emit(index)

func button(index: MouseButton,down: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=index
	event.pressed=down
	game._input(event)

# Run one complete fight with normal attack timing, skill cooldowns and enemy AI.
func play_encounter() -> void:
	game._focused=true
	game._sync_lock()
	game._equip(Game.Weapon.BOW)
	for tick in 2900:
		if not game.dungeons.active() or game.dungeons.cleared: break
		if not game.dungeons.roster.is_empty():
			var nearest:=game.dungeons.roster[0]
			for other in game.dungeons.roster:
				if other.position.distance_to(game.player.position)<nearest.position.distance_to(game.player.position):
					nearest=other
			var dir:=game.camera.global_position.direction_to(game.combat.aim_point(nearest))
			game.yaw=atan2(-dir.x,-dir.z)
			game.pitch=-asin(dir.y)
			game._update_camera(.02)
			game.combat.target=nearest
			game.combat.automatic=true
			for slot in [5,7,9,4,3,1]:
				if game.combat.remaining(slot)<=0: game._skill(slot)
		await physics_frame
	game.combat.clear()

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=file
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await frames(16)
	var run:=game.dungeons
	var start:=game.player.position
	var initial:=game._wildlings.size()
	enter(0)
	assert(not run.active())
	assert(game.inventory.set_preference("hunter_xp",5776))
	game.health=0
	enter(0)
	assert(not run.active())
	game.health=100
	var bells=game.outings.bells
	bells.command("bell_start",{},game.inventory.player_id(),bells.SITE)
	assert(bells.busy())
	game._show("quest")
	await frames(2)
	await picture("panel")
	for i in Trials.RUNS.size():
		enter(i)
		assert(run.active() and not game.indoors and game._page=="")
		assert(not bells.busy() and run._pack.is_empty())
		await frames(90)
		assert(game.player.is_on_floor() and run.roster.size()>0 and run.wave==1)
		assert(run._pack.size()==run.roster.size())
		if i==0:
			await picture("arena")
		if i==1:
			var enemy:=run.roster[1]
			var before:=enemy.health
			var point:=enemy.global_position
			var fire:=game.combat.aim_point(enemy)
			var from:=game.player.global_position+Vector3.UP*1.37
			var hit:=game._trace(from,fire)
			assert(hit.get("collider")==enemy)
			game._hit(hit,24)
			assert(enemy.health==before-game.armory.pve_damage(game._gear_id(),24))
			await frames(12)
			assert(enemy.global_position.distance_to(point)>.1)
		var balance:=game.armory.crystals()
		if i==0:
			await play_encounter()
			assert(run.active() and run.cleared)
			print("VAULT_REGULAR_COMBAT_OK")
		for wave in (0 if i==0 else 3):
			assert(run.wave==wave+1 and not run.roster.is_empty())
			if i==2 and wave==2:
				# The final burn must complete the wave and settle the reward once.
				var chief:=run.roster[0]
				var guard:=run.roster[1]
				game._hit({"position":guard.global_position,"collider":guard},10000)
				game._equip(Game.Weapon.BOW)
				game.combat.target=chief
				game.combat.cast(game,12,true)
				assert(chief.burn_left==3. and run.arena.has_node("FireBloom"))
				chief.health=1
				run.step(game,1.)
				assert(run.cleared and run.roster.is_empty() and game.combat.target==null)
			else:
				for enemy: Game.Wildling in run.roster.duplicate():
					game._hit({"position":enemy.global_position,"collider":enemy},10000)
			if wave<2:
				assert(game.armory.crystals()==balance)
				run.step(game,3)
				await frames(2)
		assert(run.cleared and run.settled and run.roster.is_empty())
		assert(run._settle(game) and game.armory.crystals()==balance+Trials.RUNS[i].reward)
		var chief: int=Trials.RUNS[i].waves[-1][0]
		assert(chief==[Beast.Fauna.ELDER,Beast.Fauna.NINE_TAILS,Beast.Fauna.WYRM][i])
		assert(game.inventory.preference("beast_counts",{}).get(str(chief))==1)
		assert(not run.can_exit(game.player.position))
		await frames(52)
		assert(run.can_exit(game.player.position) and "O 从属性页打开武器库" in game.hud.notice.text)
		game._interact()
		await frames(4)
		assert(not run.active() and game.player.position.distance_to(start)<.24)
		assert(game._wildlings.size()==initial)
		print("CLEARED ",Trials.RUNS[i].name)
	var id:=game._gear_id()
	var power:=game.armory.power(id)
	game._show("armory")
	await frames(3)
	await picture("refine")
	game.hud.armory_action.emit("refine",id,"")
	assert(game.armory.power(id)>power)
	var gear:=Game.Armory.new(Game.Inventory.new(file))
	assert(gear.refinement(id)==1 and gear.crystals()==14)
	enter(0)
	run.step(game,2)
	game._show("quest")
	game.hud.dungeon_requested.emit(-1)
	await frames(5)
	assert(game.armory.crystals()==14 and not run.active() and game._wildlings.size()==initial)
	enter(1)
	run.step(game,2)
	game.health=1
	run.roster[0].position=game.player.position+Vector3.FORWARD
	run.roster[0].warmup=.001
	await frames(4)
	assert(not run.active() and game.health>0 and game.armory.crystals()==14)
	assert(game.player.position.distance_to(start)<.24 and game._wildlings.size()==initial)
	game.free()
	for path in [file,file.get_basename()+".space.json",file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_DUNGEONS_OK")
	quit()
