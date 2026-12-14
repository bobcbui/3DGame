extends "res://tests/estate_sandbox_checks.gd"
## Input replay in the real estate scene. With -- <output> live,
## read a line of frame counts, key names, +press/-release, x,y and @capture
## from the private output folder's next.txt, pausing the scene between moves.
const FIELD:=Vector2(-62,-590)
const ID:=82716
var folder:String
var active_id:=ID
var pack_size:=1
var frame:=0
var cursor:=Vector2(.5,.45)
var _hand:TextureRect
var history:=PackedStringArray()
var _previous_yaw:=0.
var _tracking:=false
var _turn_peak:=0.
var _error_peak:=0.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	folder=args[0] if args.size() else "res://build/estate-playtest"
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	var profile:=Game.Profile.defaults("male" if "male" in args else "female")
	assert(Game.Profile.write(profile,file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	for species:String in game.pet.Data.PETS:
		if species in args: assert(game.pet.select(game,species))
	if "shoulder" in args: game._option_changed("shoulder",1.35)
	game.estate.clock.follow_host(21.25 if "night" in args else 16.7)
	game.pitch=.275
	if "high" in args: game.pitch=.52
	if "wetland" in args:
		var herds=game.activities.herds
		var site:Vector2=herds.habitats[Game.Wildling.CRANE]
		var offset:=Vector2(3.,18.)
		game._walk_to(game.estate.ground(site+offset)+Vector3.UP*.09,atan2(offset.x,offset.y))
		game._update_camera(1.)
		herds.scan_left=0.
		for i in 10: await physics_frame
		for id:int in herds.live:
			var unit:Game.Wildling=herds.live[id]
			if unit.kind==(Game.Wildling.Fauna.STAR_MOTH if "moth" in args else Game.Wildling.CRANE): active_id=id
			print("WETLAND ",id," ",unit.SPECIES[unit.kind][0]," ",unit.position-game.player.position)
		assert(active_id<0)
	elif "summit" in args:
		game._walk_to(game.estate.ground(Game.Estate.Geo.CAMPS[3])+Vector3.UP*.1)
		for i in 12: await physics_frame
		game.activities.request(game,"hunt_begin")
		var giant:Game.Wildling
		for animal in game._wildlings:
			if animal.kind==6 and not animal.resident: giant=animal
		assert(giant)
		active_id=int(giant.get_meta("space_wolf"))
		var side:=Vector2(1.9,5.4)
		game._walk_to(game.estate.ground(Vector2(giant.position.x,giant.position.z)+side)+Vector3.UP*.09)
		game.pitch=.24
		game._update_camera(1.)
		for i in 5: await physics_frame
	elif "crag" in args:
		var site:=Game.Estate.Geo.WHITE_CRAG
		game._walk_to(game.estate.ground(site+Vector2(32,11))+Vector3.UP*.08)
		for i in 52: await physics_frame
		active_id=game.activities.herds.TIGER_ID
		var boss:=game.activities.animal(active_id)
		assert(is_instance_valid(boss))
		var side:=Vector2(3.,12.) if not "flank" in args else Vector2(10.,4.)
		game._walk_to(game.estate.ground(Vector2(boss.position.x,boss.position.z)+side)+Vector3.UP*.05)
		game.yaw=atan2(side.x,side.y)
		game._update_camera(1.)
		for i in 3: await physics_frame
	else:
		var base:=FIELD
		var facing:=0.
		if "ridge" in args: base=Vector2(-14.,-872.)
		if "downhill" in args:
			base=Vector2(-14.,-888.)
			facing=PI
		game._walk_to(game.estate.ground(base)+Vector3.UP*.08,facing)
		if "ridge" in args: game.pitch=-.04
		if "downhill" in args: game.pitch=.56
		if "mid" in args: game.pitch=.30
		game._update_camera(1.)
		for i in 20: await physics_frame
		await before_encounter()
		var group:=[5]
		if "fox" in args: group=[11]
		if "giant" in args: group=[6]
		if "young" in args: group=[3]
		if "crane" in args: group=[9]
		if "owl" in args: group=[22]
		if "nocturne" in args: group=[22,21]
		if "moth" in args: group=[Game.Wildling.Fauna.STAR_MOTH]
		if "turtle" in args: group=[Game.Wildling.Fauna.POND_TURTLE]
		if "parasol" in args: group=[Game.Wildling.Fauna.PARASOL]
		if "flock" in args: group=[9,9,9]
		if "column" in args: group=[9,9,9]
		if "pack" in args: group=[5,5,5]
		if "groveboss" in args: group=[7]
		if "mixed" in args: group=[5,4,3,5]
		if "fieldcasts" in args: group=[11,20,15,22]
		if "fieldcasts" in args: active_id=ID+1
		if "shore" in args: group=[43,39]
		if "wolves" in args: group=[5,1,5,1]
		var offsets:=[Vector2(2.6,-11.),Vector2(0.,-11.5),Vector2(-2.6,-10.9),Vector2(-4.6,-10.)]
		if "groveboss" in args: offsets[0]=Vector2(5.1,-11.)
		if "stag" in args:
			group=[4]
			offsets[0]=Vector2(0.,-11.5)
		if "duel" in args: offsets[0]=Vector2(2.2,-2.45)
		if "fox" in args: offsets[0]=Vector2(2.75,-4.43)
		if "turtle" in args: offsets[0]=Vector2(1.81,-3.43)
		if "parasol" in args: offsets[0]=Vector2(-2.32,-4.14)
		if "pocket" in args: offsets[0]=Vector2(1.32,-1.66)
		if "approach" in args: offsets[0]=Vector2(4.65,-5.32)
		if "swoop" in args: offsets[0]=Vector2(1.72,-5.58)
		if "nocturne" in args: offsets=[Vector2(1.65,-6.18),Vector2(-2.6,-8.95)]
		if "fieldcasts" in args: offsets=[Vector2(3.,-4.2),Vector2(-2.2,-3.4),Vector2(-4.4,-5.3),Vector2(.1,-5.6)]
		if "shore" in args: offsets=[Vector2(1.,-4.1),Vector2(-3.,-5.3)]
		if "flock" in args: offsets=[Vector2(2.3,-12.),Vector2(-3.2,-15.),Vector2(.3,-20.)]
		if "column" in args: offsets=[Vector2(.55,-4.9),Vector2(.45,-11.),Vector2(-.15,-19.)]
		spawn_pack(base,facing,group,offsets)
	await replay_inputs(args)

func before_encounter() -> void:
	pass

func spawn_pack(base:Vector2,facing:float,group:Array,offsets:Array) -> void:
	game.activities._origin=base
	game.activities.encounter=Game.Inventory.make_id()
	game.activities.hunt_region=0
	game.activities.hunt_active=true
	pack_size=group.size()
	game.activities.hunt_left=pack_size
	for i in pack_size:
		var pos:=game.estate.ground(base+offsets[i].rotated(-facing))
		var wolf:=game.activities._spawn_wolf(game,ID+i,pos,group[i],18 if group[i]==7 else 8)
		wolf.rotation.y=facing-atan2(offsets[i].x,-offsets[i].y)

func replay_inputs(args:PackedStringArray) -> void:
	var live:=args.size()>1 and args[1]=="live"
	var measure:="track" in args
	if "pointer" in args:
		# Movie frames omit the native pointer. Mirror the very same hand
		# and hotspot at the replayed input position, without receiving input.
		var art:=preload("res://scripts/game_cursor_art.gd")
		_hand=TextureRect.new()
		_hand.texture=ImageTexture.create_from_image(art.make_image(Input.CURSOR_POINTING_HAND))
		_hand.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_hand.hide()
		game.hud.add_child(_hand)
	var recording:="frames" in args and not live
	if recording:
		assert(DirAccess.make_dir_recursive_absolute(folder.path_join("frames"))==OK)
		RenderingServer.frame_post_draw.connect(record_frame)
	var line:=args[1] if args.size()>1 and not live else "02 @start"
	if args.size()<2: line+=" F3 Tab 03 E 09 @shot 35 F2 05 1 22 F1 18 E 32 @contact 80 @finish"
	while not line.is_empty():
		# Hidden playtest windows lose focus while inspecting a paused frame.
		if not game._focused:
			game._focused=true
			game._sync_lock()
		history.append(line)
		for token in line.split(" ",false):
			if token.is_valid_int() and token.length()>1 and not token.left(1) in ["+","-"]:
				for i in int(token):
					await physics_frame
					frame+=1
					if measure: _track_aim()
			elif token.begins_with("@"):
				await shot(token.substr(1).validate_filename())
			elif token.begins_with("~"):
				aim_at(token.substr(1))
			elif token.contains(","):
				var xy:=token.split_floats(",")
				point_at(Vector2(xy[0],xy[1]))
			else:
				if not token.begins_with("-"): press(token.trim_prefix("+"),true)
				if not token.begins_with("+"): press(token.trim_prefix("-"),false)
		if not live: break
		paused=true
		var started:=Time.get_ticks_msec()
		var path:=folder.path_join("next.txt")
		print("WAIT ",frame)
		while not FileAccess.file_exists(path) and Time.get_ticks_msec()-started<240000:
			OS.delay_msec(75)
			await process_frame
		line=FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		if line=="quit": break
		paused=false
	if recording:
		await RenderingServer.frame_post_draw
		RenderingServer.frame_post_draw.disconnect(record_frame)
	var replay:=FileAccess.open(folder.path_join("actions.txt"),FileAccess.WRITE)
	replay.store_line(" ".join(history))
	if measure: print("AUTO_FACING peak %.2f deg/frame max error %.2f deg"%[_turn_peak,_error_peak])
	game.free()
	print("ESTATE_PLAYTEST_END ",frame)
	quit()

func _track_aim() -> void:
	var target:=game.combat.target
	if not game.combat.automatic or not is_instance_valid(target) or game.combat.motion_left>0.:
		_tracking=false
		return
	var offset:=target.global_position-game.player.global_position
	var facing:=game.character.rotation.y
	var desired:=atan2(offset.x,offset.z)
	if _tracking:
		var turn:=absf(rad_to_deg(angle_difference(_previous_yaw,facing)))
		var error:=absf(rad_to_deg(angle_difference(facing,desired)))
		_turn_peak=maxf(_turn_peak,turn)
		_error_peak=maxf(_error_peak,error)
		if turn>25.:
			print("TURN ",frame," jump %.2f offset %.2f"%[turn,error])
	_previous_yaw=facing
	_tracking=true

func record_frame() -> void:
	assert(root.get_texture().get_image().save_jpg(folder.path_join("frames/%04d.jpg"%frame),.96)==OK)

func aim_at(which:String) -> void:
	var aim:=Vector3.ZERO
	var count:=0
	var chest:=which.begins_with("unit")
	if chest: which=which.trim_prefix("unit")
	var start:=ID if which=="pack" else (ID+int(which) if which.is_valid_int() else active_id)
	for i in (pack_size if which=="pack" else 1):
		var foe:=game.activities.animal(start+i)
		if foe:
			aim+=game.combat.aim_point(foe) if chest else foe.global_position
			count+=1
	if count: point_at(game.camera.unproject_position(aim/count)/Vector2(game.viewport.size))

func point_at(position:Vector2) -> void:
	cursor=position
	var m:=InputEventMouseMotion.new()
	m.position=cursor*root.get_visible_rect().size
	m.global_position=m.position
	if _hand:
		_hand.position=m.position-preload("res://scripts/game_cursor_art.gd").hotspot(Input.CURSOR_POINTING_HAND)
		_hand.show()
	root.push_input(m,true)

func press(token:String,down:bool) -> void:
	if token in ["LMB","RMB"]:
		var b:=InputEventMouseButton.new()
		b.position=cursor*root.get_visible_rect().size
		b.global_position=b.position
		b.button_index=MOUSE_BUTTON_LEFT if token=="LMB" else MOUSE_BUTTON_RIGHT
		b.pressed=down
		root.push_input(b,true)
		return
	var e:=InputEventKey.new()
	e.keycode=OS.find_keycode_from_string(token)
	assert(e.keycode!=KEY_NONE,token)
	e.physical_keycode=e.keycode
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func shot(label:String) -> void:
	var wolf:=game.activities.animal(active_id)
	var state:="defeated"
	if wolf:
		var spot:=game.camera.unproject_position(wolf.global_position)/Vector2(game.viewport.size)
		if wolf.kind==6:
			print("GIANT ",label," hero ",game.player.position," giant ",wolf.position," rune ",game.outings.runes.state)
		if wolf.kind==Game.Wildling.Fauna.POND_TURTLE and not wolf.attack.impacts.is_empty():
			var area:=wolf.attack.impacts[0]
			var from:=Vector2(game.player.position.x-area.x,game.player.position.z-area.y)
			print("TIDE ",label," radii %.2f..%.2f distance %.2f strikes %d"%[area.w,area.z,from.length(),wolf.animated_cast.count])
		if wolf.kind==22 and wolf.attack:
			var toward:=wolf.attack.target-wolf.position
			print("OWL ",label," target gap %.2f turn %.1f chest %.2f"%[toward.slide(Vector3.UP).length(),
				rad_to_deg(angle_difference(wolf.rotation.y,atan2(toward.x,toward.z))),wolf.impact_center().y-wolf.global_position.y])
		state="hp %d distance %.2f ground %s warm %.2f rec %.2f"%[wolf.health,wolf.position.distance_to(game.player.position),spot,wolf.warmup,wolf.recovery]
		if wolf.kind==Game.Wildling.TIGER:
			var offset:=game.player.global_position-wolf.global_position
			var side:=offset.dot(wolf.tiger_dir.cross(Vector3.UP))
			var along:=offset.dot(wolf.tiger_dir)
			print("TIGER ",label," ",Game.Wildling.TigerMove.keys()[wolf.tiger_move]," left %.3f run %.2f across %.2f ahead %.2f"%( [wolf.tiger_time,wolf.tiger_speed*Game.Wildling.POUNCE_SECONDS,side,along] ))
	if game._zone:
		var zone:=game._zone
		print("ZONE ",label," allowed ",zone.allowed," targets ",zone.hit_count," bounds ",zone.mesh.get_aabb()," point ",zone.point)
	var cues:=PackedStringArray()
	for item in game.cues._fly: cues.append(item.caption)
	print("DANGER ",label," ",game.cues._danger.visible_arcs," endurance ",game.combat.endurance," reward ",game.combat.evade.rewarded)
	print("FX ",label," active ",game.character.motion.combat.kind," cues ",cues)
	if "feet" in OS.get_cmdline_user_args():
		var gait:Game.Combat.Fx.Pose=game.character.motion.combat
		var difference:=angle_difference(game.character.rotation.y,game.combat._turn_to)
		var feet:=PackedVector3Array()
		for limb in game.character.motion.limbs:
			var rig:Skeleton3D=game.character.skeleton
			var pad:=Vector3(0.,-limb.rest_ankle.y,-limb.toe_length if limb.side<0. else 0.)
			feet.append(rig.to_global(rig.get_bone_global_pose(limb.foot)*pad)-game.player.global_position)
		print("FEET ",label," stowed=",game.holstered," phase=",gait.progress()," error_deg=",rad_to_deg(difference),
			" pivot_deg=",rad_to_deg(game.character.motion._cast_pivot)," contacts=",feet)
	var light:=game.estate.outside.get_node_or_null("StarRise") as Game.Combat.Fx.StarRise
	if light and is_instance_valid(light._lamp):
		var lamp:=light._lamp.to_global(light.LAMP)
		print("STAR ",label," at ",light._age," tilt ",game.character.motion.combat.star_lift(),
			" rise ",light.global_position-game.player.global_position," offset ",light.global_position.distance_to(lamp))
	if not wolf:
		print("RESULT ",label," label ",game.hud.target_name.text," level ",game.hud.growth.text," notice ",game.hud.notice.text if game.hud.notice.visible else "")
	print("SHOT ",label," t %.2f  hero %d "%[frame/60.,game.health],game._gear_id()," target ",game.combat.caption()," ",state)
	if game.pet.equipped:
		var focus_id:int=game.pet.focus.get_meta("space_wolf",0) if is_instance_valid(game.pet.focus) else 0
		print("PET ",label," ",game.pet.equipped," focus ",focus_id," player ",game.player.position," facing ",rad_to_deg(game.character.rotation.y))
	if pack_size>1:
		for fx in game.estate.outside.get_children():
			if fx.name=="FlyingLight": print("MISSILE ",label," ",fx.global_position-game.player.global_position)
		var distances:=PackedStringArray()
		for i in pack_size:
			var unit:=game.activities.animal(ID+i)
			if not unit: continue
			var p:=unit.position-game.player.position
			distances.append("%s %.2f,%.2f hp%d"%[unit.kind,p.x,p.z,unit.health])
		print("PACK ",label," "," / ".join(distances))
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.94)==OK)
