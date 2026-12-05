extends "res://scripts/exploration.gd"

const Hill := preload("res://games/cultivation/hill_farm/hill_map.gd")
const Farm := preload("res://games/cultivation/hill_farm/farm_record.gd")
const Combat := preload("res://games/cultivation/hill_farm/farm_combat.gd")
const FarmHUD := preload("res://games/cultivation/hill_farm/farm_hud.gd")
const Chart := preload("res://games/cultivation/hill_farm/farm_chart.gd")
const Effects := preload("res://games/cultivation/cultivation_spell_vfx.gd")
const Planning := preload("res://games/cultivation/hill_farm/defense_planning.gd")
const Weapon := preload("res://games/cultivation/cultivation_weapon_view.gd")
const Audio := preload("res://games/cultivation/cultivation_audio.gd")
const OldProgress := preload("res://games/cultivation/cultivation_progress.gd")
const Dresser := preload("res://games/cultivation/cultivation_wardrobe_dresser.gd")
const KIT := ["tower","factory"]
const KIT_TITLE := ["防御塔","小兵工厂"]
const CREAM := Color("fff2d0")
const GATE_WARNING_SECONDS := 15.0
var farm: Farm
var home: Hill
var map: Hill
var combat := Combat.new()
var foes: Array:
	get: return combat.foes
var realm := -1
var hp := 100
var selected := 0
var held: BoneAttachment3D
var wardrobe := Dresser.new()
var audio := Audio.new()
var settings := preload("res://games/cultivation/cultivation_settings.gd").new()
var cooldown := 0.0
var _held_fire := false
var _alt := false
var _changing := false
var _saving := 0.0
var _redraw := 0.0
var _notice_left := 0.0
var _notice := ""
var hud: FarmHUD
var field_guide: PanelContainer
var wave_caption: Label
var wave_value: Label
var chart: Chart
var menu: PanelContainer
var command: PanelContainer
var planning: Planning

func _prepare_session() -> void:
	farm=Farm.new(profile_path)
	if not profile_path.is_empty(): settings.settings_path=profile_path.get_basename()+".cultivation.settings.cfg"
	add_child(settings)
	yaw=.28
	pitch=.27
	distance=6.7

func _create_world() -> Node3D:
	home=Hill.new()
	home.name="SectMountain"
	home.build(-1)
	map=home
	home.open_pads(farm.pad_count())
	for i in farm.plots.size(): home.crop(i,farm.crop_stage(i))
	for i in farm.pad_count():
		if farm.pads[i]!="": home.install(i,farm.pads[i])
	for lane in farm.barricades.size(): home.show_barricade(lane,farm.barricades[lane])
	return home

func _finish_session_setup() -> void:
	add_child(audio)
	camera.far=570.0
	settings.apply_viewport(viewport)
	var legacy:=OldProgress.new(OldProgress.path_for_profile(profile_path)) if not profile_path.is_empty() else null
	if legacy:
		wardrobe.bind(character,character_data)
		wardrobe.present(legacy.wardrobe_outfit(),legacy.wardrobe_muted)
	equip(farm.weapon)
	if not farm.expedition.is_empty():
		_enter(int(farm.expedition.kind),farm.expedition.duplicate(true))
	else:
		_restore_foes(farm.hostiles)
		_restore_defenses()
	_refresh()
	_loading_visibility_changed()

func _spawn_position() -> Vector3:
	return map.at(Hill.SPAWN if realm<0 else Hill.RETURN-Vector2(0,2),.4)

func _uses_sprint_stamina() -> bool: return false
func _movement_limit() -> float: return Hill.SIZE.y*.5+3.0
func _movement_speed(running: bool) -> float: return 8.0 if running else 4.4

func _loading_visibility_changed() -> void:
	if not is_instance_valid(field_guide): return
	hud.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED if _alt else Control.MOUSE_BEHAVIOR_DISABLED
	_set_pointer_capture(not is_loading() and not _changing and not _alt and not _has_panel() and (DisplayServer.get_name()=="headless" or get_window().has_focus()))

func _has_panel() -> bool:
	return is_instance_valid(field_guide) and (menu.visible or command.visible or field_guide.visible)

func _notification(what: int) -> void:
	super(what)
	if is_instance_valid(menu):
		if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
			_alt=false
			_held_fire=false
			_set_pointer_capture(false)
		elif what==NOTIFICATION_APPLICATION_FOCUS_IN: _loading_visibility_changed()

func _apply_mouse_look(motion: Vector2) -> void:
	var speed: float=.0032*settings.values.sensitivity/100.0
	yaw=wrapf(yaw-motion.x*speed,-PI,PI)
	pitch=clampf(pitch+motion.y*speed*(-1 if settings.values.invert_y else 1),-.12,1.13)

func _world_camera_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and not _alt and not _has_panel():
		super(event)

func _input(event: InputEvent) -> void:
	if not initial_content_built or is_loading() or _changing: return
	if event is InputEventKey:
		var key: Key=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if event.echo: return
		if key==KEY_ESCAPE and event.pressed:
			if field_guide.visible: _toggle_help()
			elif command.visible: _toggle_command()
			else: _toggle_menu()
			get_viewport().set_input_as_handled()
			return
		if key==KEY_ALT:
			_alt=event.pressed
			_held_fire=false
			_loading_visibility_changed()
			return
		if key==KEY_F1 and event.pressed and not menu.visible and not command.visible:
			_toggle_help()
			get_viewport().set_input_as_handled()
			return
		if key==KEY_K and event.pressed and not menu.visible and not field_guide.visible:
			_toggle_command()
			get_viewport().set_input_as_handled()
			return
		if _has_panel(): return
		if event.pressed:
			match key:
				KEY_F: interact()
				KEY_1: equip("staff")
				KEY_2: equip("bow")
				KEY_Q: selected=1-selected
				KEY_E: cast_skill("pulse")
				KEY_R: cast_skill("mend")
				KEY_3: cast_skill("stars")
				KEY_M: hud.toggle_chart()
			_refresh()
		super(event)
	elif not _has_panel() and not _alt:
		if event is InputEventMouseMotion and Input.mouse_mode==_pointer_capture_mode():
			_apply_mouse_look(_mouse_look.motion_from_event(event))
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			_held_fire=event.pressed
			if _held_fire:
				_loading_visibility_changed()
				fire()

func equip(kind: String) -> void:
	if kind not in Farm.RANGED_WEAPONS: return
	if is_instance_valid(held):
		if farm.weapon==kind: return
		character.motion.combat.clear()
		held.free()
	farm.weapon=kind
	if kind=="staff":
		held=Weapon.equip(character,{"family":"staff","design":"firefly_lantern"})
	else:
		var bow: Node3D=load(Hill.ART+"reed_bow.glb").instantiate()
		var shape:=bow.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		held=Weapon._mount_mesh(character.skeleton,"bow",shape.mesh,character.render_layer)
		character.motion.set_right_weapon(held,Vector3.UP,Vector3(.37,-.25,-.52),Vector3(.17,.98,-.05))
		bow.free()

func building_price() -> String:
	var cost: Vector2i=Farm.COST[KIT[selected]]
	return "%d 灵谷 / %d 灵石" % [cost.x,cost.y]

func _toggle_command() -> void:
	_toggle_panel(command)
	if command.visible: planning.refresh()

func _toggle_help() -> void:
	_toggle_panel(field_guide)

func _toggle_menu() -> void:
	_toggle_panel(menu)

func _toggle_panel(panel: PanelContainer) -> void:
	panel.visible=not panel.visible
	hud.visible=not _has_panel()
	_held_fire=false
	_loading_visibility_changed()

func expand_sect() -> void:
	if realm>=0 or not farm.expand_sect(): return
	home.open_pads(farm.pad_count())
	audio.play_cue("road_bell")
	notice("外山防线已扩建，两处新营建坪可供布防。")
	persist()
	_refresh()

func learn_skill(id: String) -> void:
	if not farm.learn(id): return
	audio.play_cue("discover")
	notice("已习得%s，按 %s 施放。" % [Farm.SKILLS[id].title,Farm.SKILLS[id].key])
	persist()
	_refresh()

func cast_skill(id: String) -> void:
	if farm.core<=0: return
	if not farm.skills.has(id):
		notice("按 K 可用灵石解锁"+Farm.SKILLS[id].title+"。")
		return
	if farm.skills[id]>0:
		notice("%s 还需 %d 秒。" % [Farm.SKILLS[id].title,ceili(farm.skills[id])])
		return
	match id:
		"pulse":
			Effects.impact(map,player.position,10.0,Color("e5ad69"))
			for foe in foes.duplicate():
				if player.position.distance_to(foe.position)<=12: combat.damage(foe,44)
			audio.play_cue("quake")
		"mend":
			if realm>=0 or farm.core>=farm.core_capacity():
				notice("回到山门且阵心受损时可施放固元阵。")
				return
			farm.core=mini(farm.core_capacity(),farm.core+35)
			var center:=map.at(Vector2.ZERO)
			Effects.flight(map,player.position+Vector3.UP,center+Vector3.UP,0.16,Color("85f3bf"),"orb")
			Effects.impact(map,center,3.8,Color("85f3bf"))
			audio.play_cue("springwell")
		"stars":
			var nearby_foes:=foes.filter(func(foe): return player.position.distance_to(foe.position)<=30)
			if nearby_foes.is_empty():
				notice("引星雷范围内没有怪物。")
				return
			nearby_foes.sort_custom(func(a,b): return player.position.distance_squared_to(a.position)<player.position.distance_squared_to(b.position))
			for foe in nearby_foes.slice(0,3):
				var hit: Vector3=foe.position+Vector3.UP*.65
				Effects.flight(map,hit+Vector3(1.25,7,.8),hit,.18,Color("bcb6ff"),"lightning")
				Effects.impact(map,foe.position,1.1,Color("bcb6ff"))
				combat.damage(foe,52)
			audio.play_cue("thunder")
	character.motion.combat.play("cast",.3,0)
	farm.skills[id]=Farm.SKILLS[id].cooldown
	persist()
	_refresh()

func fire() -> void:
	if cooldown>0 or farm.core<=0: return
	var staff:=farm.weapon=="staff"
	var reach:=32.0 if staff else 48.0
	var facing:=Vector3(-sin(yaw),0,-cos(yaw))
	var start:=player.position+Vector3.UP*1.25
	var target:=combat.nearest(start,reach,facing)
	var end:=target.position+Vector3.UP*.64 if target else start+(-camera.global_basis.z)*reach
	var dir:=end-start
	character.rotation.y=atan2(dir.x,dir.z)
	if held:
		start=Weapon.release_point(held,"firefly_lantern",held.global_position) if staff else (held.get_node("WeaponModel") as MeshInstance3D).global_position
	combat.fire(map,start,target,end,staff,30 if staff else 18)
	character.motion.combat.play("lantern" if staff else "bow_release",-1.0,0)
	audio.play_cue("staff_orb" if staff else "gust")
	cooldown=.73 if staff else .34

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or _changing or _has_panel(): return
	super(delta)
	if is_loading() or not initial_content_built: return
	var edge:=Hill.SIZE*.5 if realm<0 else Vector2(24,24)
	player.position.x=clampf(player.position.x,1-edge.x,edge.x-1)
	player.position.z=clampf(player.position.z,1-edge.y,edge.y-1)
	if farm.core>0: tick(delta)
	_saving+=delta
	if _saving>=5: persist()
	_redraw+=delta
	_notice_left=maxf(0,_notice_left-delta)
	if _redraw>=.13:
		_redraw=0
		_refresh()

func tick(delta: float) -> void:
	cooldown=maxf(0,cooldown-delta)
	for id in farm.skills:
		farm.skills[id]=maxf(0,farm.skills[id]-delta)
	if _held_fire: fire()
	combat.tick_shots(delta)
	if realm>=0:
		hp=maxi(0,hp-9*combat.tick_foes(delta,map,player.position,1.4))
		if hp<=0:
			_transition(-1)
			notice("守灵击退了你，已回山休整。")
		return
	for i in 4:
		if farm.crop_stage(i)!=1: continue
		farm.plots[i]=minf(Farm.GROW_TIME,farm.plots[i]+delta)
		if farm.crop_stage(i)==2: home.crop(i,2)
	if not farm.active:
		farm.clock=maxf(0,farm.clock-delta)
		if farm.clock==0: start_wave()
		return
	if farm.pending>0:
		farm.spawn_clock-=delta
		if farm.spawn_clock<=0:
			var lane := spawn_lane(wave_size()-farm.pending)
			combat.spawn(map,lane,Hill.GATES[lane],29+mini(14,farm.wave)*6)
			farm.pending-=1
			farm.spawn_clock=1.15
	combat.defenses(delta,map,farm)
	farm.core=maxi(0,farm.core-(4+mini(farm.wave,8))*combat.tick_foes(delta,map,map.at(Vector2.ZERO),1.7,farm))
	if farm.core<=0:
		farm.active=false
		farm.pending=0
		combat.clear()
		audio.play_cue("hurt")
		notice("阵心失守。到阵心按 F 重整，再守这一波。")
		persist()
	elif farm.pending==0 and foes.is_empty():
		farm.active=false
		farm.clock=Farm.REST_TIME
		farm.grain+=2
		var reward := 6 + mini(farm.wave,12)*2
		farm.stones+=reward
		farm.supply_masks.fill(0)
		cosmetic_earned.emit("square_ink")
		notice("守住第 %d 波！灵石 +%d，灵谷 +2，山中补给已刷新。" % [farm.wave,reward])
		audio.play_cue("treasure")
		persist()

func wave_size() -> int: return 4*clampi(1+floori(float(farm.wave)/2),1,6)

func spawn_lane(sequence: int) -> int:
	return posmod(sequence, Hill.GATES.size())

func incoming_gates() -> int:
	if realm >= 0 or farm.core <= 0: return 0
	if not farm.active:
		return (1 << Hill.GATES.size()) - 1 if farm.clock <= GATE_WARNING_SECONDS else 0
	var mask := 0
	var next := wave_size() - farm.pending
	for offset in mini(farm.pending, Hill.GATES.size()):
		mask |= 1 << spawn_lane(next + offset)
	for foe in foes:
		mask |= 1 << foe.gate
	return mask

func start_wave() -> void:
	if realm>=0 or farm.active or farm.core<=0: return
	farm.wave+=1
	farm.active=true
	farm.pending=wave_size()
	farm.spawn_clock=0
	notice("四门开启！第 %d 波兽潮正在上山。" % farm.wave)
	audio.play_cue("road_bell")
	persist()
	_refresh()

func nearby() -> Vector2i:
	var point:=Vector2(player.position.x,player.position.z)
	var best:=Vector2i(-1,0)
	var limit:=3.6
	var groups: Array=[Hill.PLOTS,Hill.PADS,Hill.SHRINES,[Vector2.ZERO],home.pass_sites] if realm<0 else [Hill.RELICS,[Hill.RETURN]]
	for g in groups.size():
		for i in groups[g].size():
			if realm>=0 and g==0 and (farm.supply_masks[realm] & (1<<i)): continue
			if realm<0 and g==1 and i>=farm.pad_count(): continue
			var dist:=point.distance_to(groups[g][i])
			if dist<limit:
				limit=dist
				best=Vector2i(g,i)
	return best

func interact() -> void:
	var item:=nearby()
	if item.x<0: return
	if realm>=0:
		if item.x==0:
			if not farm.gather(realm,item.y): return
			notice(("灵谷" if realm==0 else "灵石")+" +%d，已存入宗门。" % Farm.SUPPLY_AMOUNT[realm])
			map.relics[item.y].hide()
			audio.play_cue("discover")
			persist()
		else: _transition(-1)
		return
	if farm.core==0 and item.x!=3: return
	match item.x:
		0:
			if not farm.tend(item.y): return
			home.crop(item.y,farm.crop_stage(item.y))
			if farm.crop_stage(item.y)==0:
				notice("收获 4 份灵谷，可用于营建或修复阵心。")
				cosmetic_earned.emit("herb_lilac" if farm.harvests==1 else "herb_mugwort")
			audio.play_cue("discover")
		1:
			if farm.build(item.y,KIT[selected]):
				home.install(item.y,KIT[selected])
				cosmetic_earned.emit("pine_water_hat" if selected==0 else "pine_bamboo_hat")
				notice(KIT_TITLE[selected]+"已就位。")
				audio.play_cue("treasure")
			elif farm.pads[item.y]=="":
				notice("物资不足。"+building_price())
		2:
			if not farm.active: _transition(item.y)
			else: notice("兽潮中须留山守阵。")
		3:
			if farm.core==0:
				farm.core=farm.core_capacity()
				farm.wave=maxi(0,farm.wave-1)
				farm.clock=50
				notice("防线已重整，田地和设施可继续使用。")
			elif farm.core<farm.core_capacity() and farm.grain>=2:
				farm.grain-=2
				farm.core=mini(farm.core_capacity(),farm.core+45)
				notice("已用灵谷修复阵心。")
			elif farm.core==farm.core_capacity(): _toggle_command()
			else: notice("修复阵心需要 2 份灵谷。")
		4:
			var durability: int=farm.barricades[item.y]
			if durability==0:
				var position_on_map:=Vector2(player.position.x,player.position.z)
				var local:=position_on_map-Hill.pass_point(item.y)
				if absf(local.dot(Hill.trail_forward(item.y,Hill.PASS_RADIUS)))<.95:
					notice("退到隘口前后，再按 F 架设路障。")
					_refresh()
					return
			if farm.fortify_pass(item.y):
				notice(Hill.PASS_NAMES[item.y]+("的路障已架设。" if durability==0 else "的路障已修复。"))
				audio.play_cue("treasure")
			elif durability<Farm.BARRICADE_MAX: notice("物资不足。"+_barricade_prompt(item.y))
	persist()
	_refresh()

func _barricade_prompt(lane: int) -> String:
	var durability: int=farm.barricades[lane]
	if durability==0:
		return "F 架设路障   ·   %d 灵谷 / %d 灵石" % [Farm.BARRICADE_COST.x,Farm.BARRICADE_COST.y]
	if durability<Farm.BARRICADE_MAX:
		return "路障 %d/%d   ·   F 修复（%d 灵谷）" % [durability,Farm.BARRICADE_MAX,Farm.BARRICADE_REPAIR]
	return "路障完好   ·   %d/%d 耐久" % [durability,Farm.BARRICADE_MAX]

func _transition(destination: int) -> void:
	if _changing: return
	_changing=true
	_held_fire=false
	var cover:=LoadingScreen.new()
	add_child(cover)
	cover.build("返回宗门" if destination<0 else Hill.SHRINE_NAMES[destination],preload("res://games/cultivation/hill_farm/art/mountain_farm.webp"))
	await cover.stage(25,"正在开启传送阵")
	if destination<0: _leave()
	else: _enter(destination,{})
	persist()
	await cover.stage(85,"正在准备落点")
	for i in 2: await get_tree().physics_frame
	_update_camera(1)
	await cover.stage(100,"抵达")
	cover.queue_free()
	_changing=false
	_loading_visibility_changed()
	persist()
	_refresh()

func _switch(next: Hill, landing: Vector2) -> void:
	combat.clear()
	var previous:=map
	viewport.add_child(next)
	for node in [player,camera]+contact_marks:
		node.reparent(next,false)
	viewport.remove_child(previous)
	if previous!=home: previous.free()
	map=next
	player.position=map.at(landing,.25)
	player.velocity=Vector3.ZERO
	camera.current=true
	_update_camera(1)

func _enter(kind: int, restore: Dictionary) -> void:
	if restore.is_empty(): _remember_defenses()
	var trial:=Hill.new()
	trial.name="SupplyGarden" if kind==0 else "SpiritMine"
	trial.build(kind)
	realm=kind
	hp=clampi(int(restore.get("hp",100)),1,100)
	var spot:=Hill.RETURN+Vector2(3.9,-3.4)
	if restore.has("x"): spot=Vector2(float(restore.x),float(restore.z)).clamp(Vector2(-22,-22),Vector2(22,22))
	_switch(trial,spot)
	for i in 3:
		map.relics[i].visible=(farm.supply_masks[kind] & (1<<i))==0
	if restore.has("foes"): _restore_foes(restore.foes)
	else:
		for i in range(1 if kind==0 else 3):
			combat.spawn(map,(kind+i)%4,Hill.RELICS[i]+Vector2(0,-2),36+8*kind)
	notice("按 F 采集守山补给，物资立即入库，可随时回山。")

func _leave() -> void:
	var source_realm:=realm
	realm=-1
	_switch(home,Hill.SHRINES[source_realm]+Vector2(0,2))
	_restore_defenses()
	farm.expedition={}
	notice("已回到宗门，山门守备计时继续。")
	hp=100

func _remember_defenses() -> void:
	farm.guards.clear()
	for guard in combat.soldiers:
		farm.guards.append({"station":guard.station,"x":guard.position.x,"z":guard.position.z})
	farm.devices=combat.build_clock.duplicate()

func _restore_defenses() -> void:
	combat.build_clock=farm.devices.duplicate()
	for guard in farm.guards:
		if farm.pads[int(guard.station)]=="factory":
			combat.soldier(home,int(guard.station),home.at(Vector2(guard.x,guard.z)))

func _restore_foes(units: Array) -> void:
	for u in units:
		if not u is Dictionary or not u.has_all(["gate","x","z","hp"]): continue
		var lane:=clampi(int(u.gate),0,3)
		var point:=Vector2(float(u.x),float(u.z))
		if map.realm<0 and not u.has("trail"):
			var gate: Vector2=Hill.GATES[lane]
			point=Hill.trail(lane,clampf(point.dot(gate.normalized()),0.0,gate.length()))
		var foe:=combat.spawn(map,lane,point,maxi(1,int(u.hp)))
		foe.next_trail_step=clampi(int(u.get("trail",foe.next_trail_step)),0,combat.trails[lane].size()-1)

func persist() -> void:
	if not farm or not is_instance_valid(player): return
	var units: Array=[]
	for foe in foes:
		units.append({"gate":foe.gate,"hp":foe.hp,"x":foe.position.x,"z":foe.position.z,"trail":foe.next_trail_step})
	if realm<0:
		_remember_defenses()
		farm.hostiles=units
		farm.expedition={}
	else:
		farm.expedition={"kind":realm,"hp":hp,"x":player.position.x,"z":player.position.z,"foes":units}
	_saving=0
	if farm.save()!=OK: notice("山门进度保存失败，将稍后重试。")

func _exit() -> void:
	persist()
	_set_pointer_capture(false)
	super()

func _exit_tree() -> void:
	if initial_content_built and not is_queued_for_deletion() and is_instance_valid(player): persist()
	if is_instance_valid(home) and home.get_parent()==null: home.free()
	_mouse_look.set_released(true)
	super()

func notice(text: String) -> void:
	_notice=text
	_notice_left=4.0

func _card(anchor: Vector2, offsets: Vector4, parent: Control=self) -> PanelContainer:
	var panel:=PanelContainer.new()
	parent.add_child(panel)
	panel.anchor_left=anchor.x
	panel.anchor_right=anchor.x
	panel.anchor_top=anchor.y
	panel.anchor_bottom=anchor.y
	panel.offset_left=offsets.x
	panel.offset_top=offsets.y
	panel.offset_right=offsets.z
	panel.offset_bottom=offsets.w
	var style:=box(Color("183e38ed"),12,Color("bfa675"))
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel",style)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return panel

func _hud() -> void:
	hud=FarmHUD.new()
	add_child(hud)
	hud.build(self)
	chart=hud.chart
	wave_caption=hud.wave_caption
	wave_value=hud.wave_value
	menu=_card(Vector2(.5,.5),Vector4(-218,-184,218,184))
	menu.name="FarmMenu"
	menu.mouse_filter=Control.MOUSE_FILTER_STOP
	var options:=VBoxContainer.new()
	menu.add_child(options)
	options.add_child(label("小妹种田传",24,CREAM))
	options.add_child(label("四门怪潮沿山道来袭。以灵谷和灵石布防，\n守住每波可获得灵石并刷新山中补给。",15,CREAM))
	_option_row(options,"画面比例","render_scale",settings.SCALES)
	_option_row(options,"帧率上限","fps_limit",settings.FPS_LIMITS)
	var sound_row:=HBoxContainer.new()
	options.add_child(sound_row)
	sound_row.add_child(label("音量",15,CREAM))
	var slider:=HSlider.new()
	slider.name="FarmVolume"
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.value=settings.values.volume
	slider.value_changed.connect(func(v: float): settings.set_option("volume",roundi(v)))
	sound_row.add_child(slider)
	options.add_child(button("继续游戏","play",_toggle_menu))
	options.add_child(button("保存并返回大厅","chevron",_exit))
	menu.hide()
	command=_card(Vector2(.5,.5),Vector4(-266,-212,266,212))
	command.name="DefenseCommand"
	command.mouse_filter=Control.MOUSE_FILTER_STOP
	planning=Planning.new()
	command.add_child(planning)
	planning.build(self)
	command.hide()
	field_guide=_card(Vector2(.5,.5),Vector4(-247,-191,247,191))
	field_guide.name="FarmFieldGuide"
	field_guide.mouse_filter=Control.MOUSE_FILTER_STOP
	field_guide.add_theme_stylebox_override("panel",FarmHUD.Style.hud_panel(Vector2(20,15)))
	var guide:=VBoxContainer.new()
	guide.add_theme_constant_override("separation",8)
	field_guide.add_child(guide)
	guide.add_child(label("游戏帮助",24,CREAM))
	for entry in [
		["移动与交互","WASD 移动，Shift 奔跑，空格跳跃。F 采集、建造或修复。"],
		["武器与术法","1 法杖、2 弓箭，左键普攻。E 震山印、R 固元阵、3 引星雷。"],
		["宗门布防","Q 切换营建图样。隘口按 F 架设或修复路障。K 扩建宗门、解锁术法。"],
		["兽潮与地图","M 展开山域图。来袭前 15 秒，对应兽门亮红。守住一波可获灵石并刷新补给。"],
	]:
		guide.add_child(label(entry[0],16,FarmHUD.Style.GOLD))
		var detail:=label(entry[1],15,FarmHUD.Style.PAPER)
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		guide.add_child(detail)
	var back:=button("返回游戏   F1 / Esc","",_toggle_help)
	FarmHUD.Style.hud_button_skin(back,true)
	guide.add_child(back)
	field_guide.hide()

func _option_row(parent: Control, title: String, key: String, choices: Array) -> void:
	var row:=HBoxContainer.new()
	parent.add_child(row)
	row.add_child(label(title,15,CREAM))
	var pick:=OptionButton.new()
	pick.name=key
	for value: int in choices: pick.add_item(str(value),value)
	pick.select(pick.get_item_index(settings.values[key]))
	pick.item_selected.connect(func(i: int): settings.set_option(key,pick.get_item_id(i)))
	row.add_child(pick)


func _refresh() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(wave_value): return
	home.set_gate_alerts(incoming_gates())
	for lane in farm.barricades.size(): home.show_barricade(lane,farm.barricades[lane])
	_refresh_wave_readout()
	var item:=nearby()
	var prompt: String
	if realm>=0:
		if item.x==0: prompt="F   采集"+("灵谷" if realm==0 else "灵石")
		if item.x==1: prompt="F   返回宗门"
	else:
		match item.x:
			0:
				match farm.crop_stage(item.y):
					0: prompt="F   播下灵谷"
					1: prompt="灵谷生长中   %d 秒后收获" % ceili(Farm.GROW_TIME-farm.plots[item.y])
					2: prompt="F   收获 4 份灵谷"
			1:
				prompt="F   建造"+KIT_TITLE[selected]+"   ·   "+building_price() if farm.pads[item.y]=="" else "防御塔已布置" if farm.pads[item.y]=="tower" else "小兵工厂 · 兽潮期间每 10 秒造兵"
			2: prompt=("兽潮中 · 留山守阵" if farm.active else "F   前往%s采集%s" % [Hill.SHRINE_NAMES[item.y],("灵谷" if item.y==0 else "灵石")])
			3: prompt="F   重整防线" if farm.core==0 else ("F   修复阵心 · 消耗 2 灵谷" if farm.core<farm.core_capacity() else "F   查看宗门布防")
			4: prompt=_barricade_prompt(item.y)
	hud.refresh(_notice if _notice_left>0 else prompt)
	if command.visible: planning.refresh()

func _refresh_wave_readout() -> void:
	var ink := CREAM
	if farm.core <= 0:
		wave_caption.text = "怪潮已停"
		wave_value.text = "待重整"
	elif farm.active:
		wave_caption.text = "第 %d 波怪物来袭" % farm.wave
		wave_value.text = "余敌 %d" % (farm.pending + foes.size())
		ink = Color("ffaca0")
	else:
		var seconds := ceili(farm.clock)
		wave_caption.text = "距怪物来袭" if realm < 0 else "怪潮计时暂停"
		wave_value.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
		if realm < 0 and farm.clock <= GATE_WARNING_SECONDS: ink = Color("ffaca0")
	wave_caption.add_theme_color_override("font_color", ink)
	wave_value.add_theme_color_override("font_color", ink)

