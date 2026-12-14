extends "res://tests/estate_combat_playtest.gd"
## -- <private output directory> live|replay|"<inputs>" <0|1|2> [male] [night] [shoulder] [boss]
## Use a level-20 test profile, L and the actual journal button. ~0 aims at the
## first living enemy's feet, ~pack at the centre of the wave. "boss" isolates
## wave 3 for visual captures only. The default plays all three waves.
const Trials:=preload("res://games/princess/estate_dungeons.gd")
var _index:int
var _verify:=false
var _origin:Vector3
# Recorded keyboard routes at --fixed-fps 60. Mouse picks use the current
# camera so stretching the viewport cannot change the intended ground point.
const ROUTES:=[
	"02 F2 191 +T ~pack 05 -T 24 +3 ~0 04 -3 280 +4 ~pack 04 -4 24 Tab E 285 "+
	"Tab E 81 +D V 23 -D 14 +3 ~0 02 -3 27 +5 ~0 03 -5 35 +1 ~0 03 -1 89 "+
	"R 15 F3 Tab E 40 +T ~0 04 -T 40 1 58 E 140",
	"02 F2 200 +T ~pack 03 -T 22 R 232 +4 ~pack 06 -4 54 +3 ~pack 04 -3 273 "+
	"+W V 18 -W 08 F3 03 +T ~pack 04 -T 36 +4 ~0 04 -4 48 Tab 1 26 E 22 "+
	"+S V 18 -S 12 X 25 +T ~0 03 -T 32 E 32 F2 04 +T ~0 06 -T 29 "+
	"+1 ~0 03 -1 28 Tab E 42 2 35 +5 ~0 06 -5 65 +A V 25 -A 16 +9 44 -9 161 "+
	"+3 ~0 04 -3 21 E 21 +S V 21 -S 140",
	"02 F2 181 +T ~pack 08 -T 23 +5 ~pack 02 -5 02 +A V 19 -A 11 "+
	"+3 ~pack 02 -3 35 +4 ~pack 05 -4 36 C 185 F3 04 +4 ~pack 03 -4 26 +T ~pack 03 -T "+
	"24 3 27 ~pack 5 209 Tab 1 23 E 145 +A V 16 -A 66 F2 03 +T ~pack 05 -T 27 "+
	"+5 ~pack 05 -5 32 +3 ~pack 04 -3 30 +D V 19 -D 31 Tab 2 32 F3 02 Tab 1 25 E 39 "+
	"X 85 R 15 +4 ~0 06 -4 33 +T ~0 02 -T 23 +A V 17 -A 32 1 66 E 120",
]

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	folder=args[0]
	_index=int(args[2])
	_verify=args[1]=="replay"
	if _verify:
		assert(not "boss" in args)
		args[1]=ROUTES[_index]+" @victory F 12 @home"
		args.append("shoulder")
		if _index>0: args.append("high")
		if _index==2: args.append_array(["night","male"])
	if args[1]!="live":
		create_timer(130,true,false,true).timeout.connect(func(): quit(1))
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	var profile:=Game.Profile.defaults("male" if "male" in args else "female")
	assert(Game.Profile.write(profile,file)==OK)
	var inventory:=Game.Inventory.new(file)
	assert(inventory.set_preference(Game.WorldSeed.KEY,2013534544))
	assert(inventory.set_preference("hunter_xp",5776))
	await start()
	if _verify:
		# Each route uses eight real slots. Bring food to the longer trials.
		if _index==0: game._assign_skill(1,7)
		if _index==2: game._assign_skill(1,9)
		if _index>0:
			assert(game.sandbox.craft.apply({"pie":1,"bread":1}))
			assert(game.sandbox.craft.set_quick_item(0,"pie"))
	while game.is_loading() or not game.player.is_on_floor(): await physics_frame
	_origin=game.player.position
	game._focused=true
	game._sync_lock()
	game.estate.clock.follow_host(21.25 if "night" in args else 14.)
	if "shoulder" in args: game._option_changed("shoulder",1.35)
	press("L",true)
	press("L",false)
	for i in 5: await physics_frame
	assert(game._page=="quest")
	var choice:Button
	for child in game.hud._page_body.get_children():
		if not child is Button: continue
		var caption:=child.find_child("Caption",true,false) as Label
		if caption and caption.text.begins_with(Trials.RUNS[_index].name): choice=child
	assert(choice and choice.is_visible_in_tree())
	var scroll:=game.hud._page_body.get_parent() as ScrollContainer
	if scroll: scroll.ensure_control_visible(choice)
	for i in 3: await physics_frame
	point_at(choice.get_global_rect().get_center()/root.get_visible_rect().size)
	press("LMB",true)
	press("LMB",false)
	for i in 3: await physics_frame
	assert(game.dungeons.active() and game.dungeons.index==_index)
	if "boss" in args:
		game.dungeons.wave=2
		game.dungeons.wait=.15
		print("BOSS_ISOLATED ",_index)
	if "high" in args: game.pitch=.48
	if "mid" in args: game.pitch=.31
	print("VAULT_ENTER ",_index," power=",game.armory.power(game._gear_id())," hp=",game.health)
	await replay_inputs(args)

func aim_at(which:String) -> void:
	var roster:=game.dungeons.roster
	if roster.is_empty(): return
	var at:=Vector3.ZERO
	if which=="chest":
		at=game.combat.aim_point(roster[0])
	elif which=="pack":
		for unit in roster: at+=unit.global_position
		at/=roster.size()
	else:
		at=roster[clampi(int(which),0,roster.size()-1)].global_position
	point_at(game.camera.unproject_position(at)/Vector2(game.viewport.size))

func shot(label:String) -> void:
	var run:=game.dungeons
	var hero:=game.player.global_position-Trials.Vault.BASE
	print("HERO ",label," #",frame," hp ",game.health," at ",Vector2(hero.x,hero.z)," gear ",game._gear_id(),
		" target ",game.combat.caption()," wave ",run.wave," active ",run.active()," cleared ",run.cleared," reward ",game.armory.crystals())
	for unit in run.roster:
		var p:=unit.global_position-Trials.Vault.BASE
		var screen:=game.camera.unproject_position(unit.global_position)/Vector2(game.viewport.size)
		print("  ",unit.kind," ",unit.health,"/",unit.maximum," xz ",Vector2(p.x,p.z)," uv ",screen,
			" wind %.2f rec %.2f danger "%[unit.warmup,unit.recovery],unit.attack.covers(game.player.position) if unit.attack and unit.warmup>0. else false)
	if _verify and label=="victory":
		assert(run.active() and run.wave==3 and run.cleared and run.settled)
		assert(game.armory.crystals()==Trials.RUNS[_index].reward and run.can_exit(game.player.position))
		assert(game.combat_audio._cache.has(&"omen"))
		assert(game.combat_audio._cache.has([&"roots",&"moon",&"magma"][_index]))
	if _verify and label=="home":
		assert(not run.active() and game.player.position.distance_to(_origin)<.24 and game.health==100)
		assert(game.armory.crystals()==Trials.RUNS[_index].reward)
		print("ESTATE_VAULT_INPUT_OK ",_index)
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.95)==OK)
