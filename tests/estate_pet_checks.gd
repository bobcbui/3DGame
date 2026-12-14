extends "res://tests/estate_skillbar_checks.gd"
const Data:=preload("res://games/princess/estate_pet_data.gd")
const FIELD:=Vector2(-62,-590)
const FOE:=82716
const MOTH:="star_moth"
const BIRD:="river_kingfisher"

func frames(n:int) -> void:
	for tick in n: await physics_frame

func pets() -> void:
	game.hud.quick_menu.find_child("PetQuickButton",true,false).pressed.emit()
	assert(game._page=="pets")

func click_pet(button:String) -> void:
	var node:=game.hud._page_body.find_child(button,true,false) as Button
	assert(node and node.visible)
	node.pressed.emit()

func close_panel() -> void:
	key(KEY_ESCAPE)
	assert(game._page=="")

func dungeon_check() -> void:
	game.combat.clear()
	game.health=100
	assert(game.inventory.set_preference("hunter_xp",5776))
	game._show("quest")
	game.hud.dungeon_requested.emit(0)
	assert(game.dungeons.active())
	await frames(90)
	assert(game.pet.view.visible and game.dungeons.wave==1 and not game.pet.focus)
	key(KEY_F3)
	key(KEY_TAB)
	var enemy:Game.Wildling=game.combat.target
	assert(enemy in game.dungeons.roster)
	var full:=enemy.health
	tap_skill(KEY_E)
	tap_skill(KEY_E)
	var hp:=enemy.health
	assert(hp>0 and hp<full and not game.combat.automatic)
	await frames(25)
	assert(is_instance_valid(enemy) and enemy.health==hp-Data.damage(BIRD,20))
	print("PET_VAULT ",full," -> ",hp," -> ",enemy.health)
	await capture("vault")
	game.dungeons.leave(game)
	await frames(12)
	assert(not is_instance_valid(game.pet.focus) and game.pet.view.visible)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	var pet:=game.pet
	var combat:=game.combat
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08)
	game.pitch=.275
	game._update_camera(1.)
	await frames(20)
	assert(pet.equipped=="" and not pet.view and pet.automatic)
	assert(not pet.select(game,"invalid"))
	pets()
	await capture("choices")
	click_pet("PetPick_"+MOTH)
	assert(pet.equipped==MOTH and pet.view)
	assert(Data.selected(Game.Inventory.new(file))==MOTH)
	await capture("selected")
	close_panel()
	await frames(15)
	assert(pet.view.is_visible_in_tree() and pet.view.find_children("*","CollisionObject3D",true,false).is_empty())
	await capture("moth")
	var old:=pet.view.global_position
	game._walk_to(game.estate.ground(FIELD+Vector2.RIGHT*2.)+Vector3.UP*.08)
	await frames(30)
	assert(pet.view.global_position.distance_to(old)>1.)
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08)
	game.pitch=.275
	game._update_camera(1.)
	await frames(30)
	key(KEY_N)
	await frames(3)
	assert(game.sandbox.active and not pet.view.visible)
	key(KEY_N)
	await frames(3)
	assert(pet.view.visible)
	var at:=game.estate.ground(FIELD+Vector2(2.6,-11.))
	var wolf:=game.activities._spawn_wolf(game,FOE,at,5,8)
	var hp:=wolf.health
	key(KEY_F3)
	key(KEY_TAB)
	await frames(40)
	assert(combat.target==wolf and wolf.health==hp and not pet.focus)
	assert(not game.activities.pet_attack(game,wolf,MOTH))
	tap_skill(KEY_E)
	tap_skill(KEY_E)
	assert(not combat.automatic and wolf.health==hp-30)
	await frames(24)
	assert(pet.focus==wolf and wolf.health==hp-30-22)
	await capture("moth-attack")
	await frames(18)
	await capture("moth-hit")
	assert(wolf.health==hp-52)
	pets()
	click_pet("PetPick_"+BIRD)
	close_panel()
	assert(pet.equipped==BIRD)
	await frames(20)
	assert(wolf.health==hp-52)
	await capture("bird")
	for tick in 132:
		await physics_frame
		if wolf.health<hp-52: break
	assert(wolf.health==hp-64 and not combat.automatic)
	await capture("bird-attack")
	await frames(20)
	await capture("bird-hit")
	pets()
	click_pet("PetFollow")
	assert(not pet.automatic and "仅跟随" in game.hud._pet_button.tooltip_text)
	var saved:=Game.Inventory.new(file)
	assert(Data.selected(saved)==BIRD and saved.preference(pet.AUTO_KEY,true)==false)
	close_panel()
	tap_skill(KEY_E)
	tap_skill(KEY_E)
	assert(wolf.health==hp-94)
	await frames(95)
	assert(wolf.health==hp-94 and pet.view.visible and not pet.focus)
	key(KEY_ESCAPE)
	game.activities._remove_wolf(game,FOE)
	key(KEY_O)
	game.hud._page_body.find_child("OpenPets",true,false).pressed.emit()
	assert(game._page=="pets")
	click_pet("PetAssist")
	assert(pet.automatic and "自动协战" in game.hud._pet_button.tooltip_text)
	assert(Game.Inventory.new(file).preference(pet.AUTO_KEY,false)==true)
	close_panel()
	await frames(6)
	# Retaliation does not require the owner to select or attack an enemy.
	var close:=game.estate.ground(FIELD+Vector2(0,-1.7))
	var attacker:=game.activities._spawn_wolf(game,FOE+1,close,5,8)
	var initial:=attacker.health
	game.activities._origin=FIELD
	game.activities.hunt_active=true
	game.activities.hunt_left=1
	for tick in 170:
		await physics_frame
		if attacker.health<initial: break
	assert(game.health<100 and attacker.health==initial-12 and not combat.automatic)
	print("PET_RETALIATION ",game.health," ",attacker.health)
	assert(pet.view.global_position.y-game.player.global_position.y>2.25)
	await capture("counter")
	game.activities.hunt_active=false
	game.activities._remove_wolf(game,FOE+1)
	await frames(11)
	assert(not is_instance_valid(pet.focus))
	await dungeon_check()
	pets()
	click_pet("PetPick_"+BIRD)
	assert(not pet.view and pet.equipped.is_empty() and Data.selected(Game.Inventory.new(file)).is_empty())
	close_panel()
	var store:=game.inventory.path
	game.free()
	for path in [store,file,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_PET_OK selection, flight, combat, swap, retaliation, passive, vault, recall")
	quit()
