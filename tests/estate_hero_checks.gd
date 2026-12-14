extends "res://tests/estate_skillbar_checks.gd"
## Exercise the real menu signals, profile saves, hit resolution and weapon sockets.
const ORIGIN:=Vector2(-62,-590)
const FOE:=82716

func select_piece(slot:String,index:int) -> void:
	var menu:=game.hud._page_body.find_child("Gear_"+slot,true,false) as OptionButton
	assert(menu and menu.item_count==3 and game._page=="attributes")
	menu.item_selected.emit(index)
	var id:String="" if index==0 else Game.Combat.Gear.OPTIONS[slot][index-1]
	assert(game.combat.gear.equipped(slot)==id)
	assert(game._page=="attributes")

func verify_socket(stowed:bool) -> void:
	assert(game.holstered==stowed and game.weapon_hand.visible)
	assert(game.weapon_hand.bone_name==("J_Bip_C_Chest" if stowed else "J_Bip_R_Hand"))

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game._walk_to(game.estate.ground(ORIGIN)+Vector3.UP*.08)
	game.pitch=.275
	game._update_camera(1.)
	for i in 22: await physics_frame
	verify_socket(true)
	await capture("sword-back")
	var wardrobe:Dictionary=game.character_data.wardrobe.duplicate(true)
	var body:=game.character
	var weapon:=game.weapon_hand
	var combat:=game.combat
	game.hud.quick_menu.get_node("QuickGrid/AttributesQuickButton").pressed.emit()
	assert(game._page=="attributes" and combat.gear.stats()==Game.Combat.Gear.BASE)
	await capture("empty")
	select_piece("ring",2)
	select_piece("top",2)
	select_piece("pants",2)
	assert(combat.stamina_regen==13. and combat.dodge_cost==50.)
	game.health=20
	assert(Game.Combat.restore(game,20)==26 and game.health==46)
	select_piece("ring",1)
	select_piece("top",1)
	select_piece("pants",1)
	assert(combat.dodge_cost==45. and combat.stamina_regen==10.)
	game.health=100
	combat.receive_hit(game,30)
	assert(game.health==73 and combat.guard==0.)
	for i in 3: await physics_frame
	assert(game.hud.hero_health_value.text=="73 / 100")
	await capture("attributes")
	assert(game.character_data.wardrobe==wardrobe and game.character==body and game.weapon_hand==weapon)
	verify_socket(true)
	var saved:=Game.Combat.Gear.new(Game.Inventory.new(file))
	assert(saved.equipped("ring")=="dawn_ring" and saved.taken(30)==27 and saved.damage(30)==32)
	game.hud._page_body.find_child("OpenArmory",true,false).pressed.emit()
	assert(game._page=="armory")
	await capture("armory")
	key(KEY_ESCAPE)
	game.hud.quick_menu.get_node("QuickGrid/SkillsQuickButton").pressed.emit()
	assert(game._page=="skills" and game.hud.browse_slot==0)
	await capture("skills")
	game.hud._page_body.find_child("SkillTab2",true,false).pressed.emit()
	assert(game._page=="skills" and game.hud.browse_slot==2 and combat.equipped==0)
	await capture("bow-skills")
	key(KEY_H)
	assert(game._page=="")
	game.health=100
	tap_skill(KEY_E)
	verify_socket(false)
	await capture("draw")
	for i in 250: await physics_frame
	verify_socket(false)
	for i in 60: await physics_frame
	verify_socket(true)
	await capture("after-combat")
	for kind in ["staff","bow"]:
		key(KEY_Q)
		verify_socket(false)
		assert(game._gear_id()==kind)
		game._tick_combat(4.9)
		verify_socket(false)
		game._tick_combat(.2)
		verify_socket(true)
		await capture(kind+"-back")
	key(KEY_R)
	assert(game._zone)
	game._tick_combat(.51)
	assert(not game._zone and combat.remaining(11)>0.)
	game._tick_combat(5.2)
	assert(combat.held_slot==11 and combat.remaining(11)>0.)
	verify_socket(false)
	click(MOUSE_BUTTON_RIGHT)
	release_skill(KEY_R)
	assert(not game._zone)
	game._tick_combat(.2)
	verify_socket(true)
	key(KEY_V)
	assert(combat.endurance==55.)
	for i in 30: await physics_frame
	var at:=game.estate.ground(ORIGIN+Vector2(2.6,-11.))
	var wolf:=game.activities._spawn_wolf(game,FOE,at,5,8)
	var before:=wolf.health
	key(KEY_TAB)
	tap_skill(KEY_E)
	assert(combat.automatic and combat.target==wolf and wolf.health==before-32)
	verify_socket(false)
	await capture("combat")
	# A selected enemy beyond sword reach is not enough to keep the weapon out.
	key(KEY_F1)
	combat.target=wolf
	combat.automatic=true
	game._tick_combat(5.1)
	verify_socket(true)
	assert(not combat.automatic)
	key(KEY_ESCAPE)
	key(KEY_O)
	for slot:String in Game.Combat.Gear.SLOTS: select_piece(slot,0)
	assert(combat.gear.stats()==Game.Combat.Gear.BASE and combat.dodge_cost==50.)
	assert(game.character_data.wardrobe==wardrobe)
	var store:=game.inventory.path
	game.free()
	for path in [store,file,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_HERO_OK back, draw, attributes, gear effects, menus, save, real hunt")
	quit()
