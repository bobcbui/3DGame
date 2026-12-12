extends "res://games/shooter/shooter_session.gd"

const District := preload("res://games/shooter/ruin_map.gd")
const Chart := preload("res://games/shooter/ruin_chart.gd")
const Enemy := preload("res://games/shooter/ruin_enemy.gd")
const Emplacement := preload("res://games/shooter/shooter_emplacement.gd")
const SpaceInventory := preload("res://scripts/space_inventory.gd")
const WAVE_COUNTS := [7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 15, 16, 17, 18, 19, 20, 21, 22, 23, 1]
const BOSS_STAGES := {10: "sentinel", 20: "titan"}
const REST := 6.0
const BEST_ROUND_SAVE := "user://giant_ruins.cfg"
const HEALTH_REGEN_DELAY := 5.0
const HEALTH_REGEN_RATE := 25.0
const CLIP_LIMIT := 192
const STARTING_POINTS := 500
const SUPPLY_PRICE := 250
const WEAPON_UPGRADE_PRICE := 5000
const WEAPON_BOX_PRICE := 950
const WEAPON_BOX_ROLL_TIME := 3.0
const WEAPON_BOX_OFFER_TIME := 10.0
const PERK_NAMES := ["疾行饮剂", "快速装填", "双发药剂"]
const PERK_PRICES := [1500, 1500, 1500]
enum Round { RESTING, FIGHTING, WON, LOST }
enum BoxState { READY, ROLLING, OFFER }
var district: District
var enemies: Array[Enemy] = []
var boss: Enemy
var wave := 0
var best_round := 0
var health := 100
var space_inventory: SpaceInventory
var _aid_stock: Label
var _health_regen_wait := 0.0
var _health_regen_fraction := 0.0
var kills := 0
var phase := Round.RESTING
var until := REST
var points := STARTING_POINTS
var spawned := 0
var next_spawn := 0.0
var _weapon_box_left := 0.0
var _weapon_box_state := BoxState.READY
var _weapon_box_offer := ""
var max_health := 100
var _perks_owned: Array[bool] = [false, false, false]
var mounted := false
var _selected_portable := 0
var _loaded_mags: Array[int] = []
var _weapon_upgrade_levels: Array[int] = []
var _slot_labels: Array[Label] = []
var _danger := 0.0
var _banner_left := 0.0
var _banner_text := ""
var _wave_text: Label
var _health_text: Label
var _health_bar: ProgressBar
var _points_text: Label
var _record_text: Label
var _boss_panel: PanelContainer
var _boss_bar: ProgressBar
var _boss_title: Label
var _boss_phase := 1
var _boss_summon_count := 0
var _boss_summon_timer := 0.0
var _repairing_entry_gate := -1
var _entry_gate_repair_progress := 0.0
var _prompt: Label
var _damage_flash: ColorRect
var _result: PanelContainer
var _result_title: Label
var _result_details: Label
var _display_left := 0.0
var _wading := false

func _create_world() -> Node3D:
	district=District.new()
	district.name="GiantRuins"
	return district

func _spawn_position() -> Vector3: return district.spawn()
func _movement_limit() -> float: return 36
func _menu_title() -> String: return "巨人废墟"
func _hit_caption() -> String: return "击倒 %d" % kills

func _controls() -> Array:
	return super._controls()+[["1 / 2 / 3","切换随身武器"],["F","修屏障 / 开通道 / 补给 / 操控固定加特林"],["U","强化当前武器"],["P","购买局内增益"],["G","提前开启下一关"],["5","使用共享急救包"]]

func _prepare_session() -> void:
	space_inventory = SpaceInventory.new(profile_path)

func _make_chart() -> Control:
	var chart:=Chart.new()
	chart.district=district
	chart.game=self
	return chart

func _hud() -> void:
	super()
	best_round = _load_best_round()
	var group:=_card()
	var contents:=VBoxContainer.new()
	contents.add_child(label("巨人废墟  ·  单人 PVE",20,HUD_GOLD))
	_wave_text=label("",16,HUD_TEAL)
	contents.add_child(_wave_text)
	_record_text = label("最高纪录  %d 关" % best_round, 13, HUD_GOLD)
	contents.add_child(_record_text)
	_points_text=label("战区积分  %d" % points,15,HUD_GOLD)
	_points_text.name="RuinPoints"
	contents.add_child(_points_text)
	group.add_child(contents)
	_place(group,Vector2(.5,0),Vector2(-152,20),Vector2(304,0))
	var vitals:=_card()
	var readings:=VBoxContainer.new()
	_health_text=label("",17,HUD_GOLD)
	readings.add_child(_health_text)
	_health_bar=_meter("RuinHealth",Color("94edd0"))
	_health_bar.custom_minimum_size.y=7
	readings.add_child(_health_bar)
	_aid_stock = label("", 13, HUD_TEAL)
	_aid_stock.name = "SharedAidStock"
	readings.add_child(_aid_stock)
	vitals.add_child(readings)
	_place(vitals,Vector2.ONE,Vector2(-274,-20),Vector2(252,0))
	vitals.grow_vertical=Control.GROW_DIRECTION_BEGIN
	var gear:=_card()
	var slots:=HBoxContainer.new()
	slots.add_theme_constant_override("separation",19)
	slots.alignment=BoxContainer.ALIGNMENT_CENTER
	gear.add_child(slots)
	for i in Arsenal.PORTABLE.size():
		var title: String=Arsenal.PROFILES[Arsenal.PORTABLE[i]].title
		var item:=label("%d  %s" % [i+1,title],15,HUD_TEAL)
		item.visible=Arsenal.PORTABLE[i]!=Arsenal.CRYSTAL or space_inventory.count(SpaceInventory.CRYSTAL_CARBINE)>0
		slots.add_child(item)
		_slot_labels.append(item)
	_place(gear,Vector2(.5,1),Vector2(-193,-58),Vector2(386,38))
	_prompt=label("",17,Color("fff1d1"))
	_prompt.add_theme_color_override("font_outline_color",Color("1c2a2f"))
	_prompt.add_theme_constant_override("outline_size",6)
	_prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_place(_prompt,Vector2(.5,1),Vector2(-282,-102),Vector2(564,44))
	_boss_panel=_card()
	var row:=VBoxContainer.new()
	_boss_title=label("",17,HUD_GOLD)
	row.add_child(_boss_title)
	_boss_bar=_meter("RuinBossHealth",Color("ee805e"))
	_boss_bar.custom_minimum_size.y=7
	row.add_child(_boss_bar)
	_boss_panel.add_child(row)
	_place(_boss_panel,Vector2(.5,0),Vector2(-152,88),Vector2(304,0))
	_boss_panel.hide()
	_damage_flash=ColorRect.new()
	_damage_flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_damage_flash.color=Color.TRANSPARENT
	add_child(_damage_flash)
	_damage_flash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_result()
	_refresh_round()

func _build_result() -> void:
	_result=_card()
	_result.name="RuinResult"
	_result.mouse_filter=Control.MOUSE_FILTER_STOP
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	_result_title=label("",29,HUD_GOLD)
	_result_details=label("",16,HUD_TEAL)
	stack.add_child(_result_title)
	stack.add_child(_result_details)
	stack.add_child(button("重新迎战","",_reset_round,true))
	stack.add_child(button("返回大厅","",_exit))
	_result.add_child(stack)
	_place(_result,Vector2(.5,.5),Vector2(-170,-101),Vector2(340,202))
	_result.hide()

func _first_person_input(event: InputEvent) -> void:
	if pointer_captured and event is InputEventKey and event.pressed and not event.echo:
		var key: Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if key in [KEY_F,KEY_G,KEY_P,KEY_U,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5] or (key==KEY_SPACE and mounted):
			match key:
				KEY_F: _interact_field()
				KEY_P: _buy_perk()
				KEY_U: _upgrade_weapon()
				KEY_G:
					if phase==Round.RESTING: _begin_wave()
				KEY_1, KEY_2, KEY_3, KEY_4: _select_weapon(key-KEY_1)
				KEY_5: _use_aid_kit()
			get_viewport().set_input_as_handled()
			return
	super._first_person_input(event)

func _interact_field() -> void:
	var locked_gate_index := district.gate_near(player.position)
	var entry_gate_index := district.entry_gate_near(player.position)
	if mounted:
		_leave_emplacement()
	elif player.position.distance_to(district.weapon_box_point)<=3.0:
		_use_weapon_box()
	elif district.emplacement.near_operator(player.position):
		_mount_emplacement()
	elif entry_gate_index >= 0:
		_start_entry_gate_repair(entry_gate_index)
	elif locked_gate_index >= 0:
		_buy_locked_gate(locked_gate_index)
	else:
		_use_supply()

func _buy_locked_gate(index: int) -> void:
	if phase in [Round.WON, Round.LOST] or mounted or index < 0 or index >= district.locked_gates.size():
		return
	var gate: Dictionary = district.locked_gates[index]
	if gate.opened:
		return
	var price := int(gate.price)
	if not _spend_points(price):
		_message("开放%s需要 %d 积分 · 当前 %d" % [gate.label, price, points])
		return
	if not district.unlock_gate(index):
		_award_points(price)
		return
	_message("%s已开放 · 积分 -%d" % [gate.label, price])
	_refresh_round()

func _start_entry_gate_repair(index: int) -> void:
	var state := district.entry_gate_state(index)
	if state.is_empty() or int(state.health) >= int(state.maximum):
		_message("裂隙屏障完整 · 正在阻挡怪物")
		return
	_repairing_entry_gate = index
	_entry_gate_repair_progress = 0.0
	_message("按住 F 修复裂隙屏障")

func _step_entry_gate_repair(delta: float) -> void:
	if _repairing_entry_gate < 0:
		return
	if not Input.is_physical_key_pressed(KEY_F) or district.entry_gate_near(player.position) != _repairing_entry_gate:
		_repairing_entry_gate = -1
		_entry_gate_repair_progress = 0.0
		return
	var state := district.entry_gate_state(_repairing_entry_gate)
	if state.is_empty() or int(state.health) >= int(state.maximum):
		_repairing_entry_gate = -1
		_entry_gate_repair_progress = 0.0
		return
	_entry_gate_repair_progress += delta
	if _entry_gate_repair_progress >= .75:
		_entry_gate_repair_progress = 0.0
		if district.repair_entry_gate(_repairing_entry_gate):
			_award_points(10)
			var repaired := district.entry_gate_state(_repairing_entry_gate)
			_message("裂隙屏障修复 %d / %d  ·  +10积分" % [repaired.health, repaired.maximum])
			if int(repaired.health) >= int(repaired.maximum):
				_repairing_entry_gate = -1
			_refresh_round()

func _mount_emplacement() -> void:
	_loaded_mags[_selected_portable]=rounds
	mounted=true
	district.emplacement.occupy(true)
	player.position=district.emplacement.operator_position()
	player.velocity=Vector3.ZERO
	jump_buffer=0.0
	windup_left=0.0
	jump_held=false
	yaw=Emplacement.CENTER_YAW
	pitch=-.21
	character.rotation.y=yaw+PI
	_equip_weapon(Arsenal.EMPLACEMENT,0)
	_update_camera(1.0)
	_refresh_round()

func _leave_emplacement() -> void:
	mounted=false
	district.emplacement.occupy(false)
	_equip_weapon(Arsenal.PORTABLE[_selected_portable],_loaded_mags[_selected_portable])
	_refresh_round()

func _select_weapon(slot: int) -> void:
	if slot<0 or slot>=Arsenal.PORTABLE.size(): return
	if Arsenal.PORTABLE[slot]==Arsenal.CRYSTAL and space_inventory.count(SpaceInventory.CRYSTAL_CARBINE)==0:
		_message("在湖畔庄园击败古岩巨像可获得晶纹卡宾枪")
		return
	if mounted: _leave_emplacement()
	if slot==_selected_portable: return
	_loaded_mags[_selected_portable]=rounds
	_selected_portable=slot
	_equip_weapon(Arsenal.PORTABLE[slot],_loaded_mags[slot])
	_refresh_round()

func _apply_mouse_look(motion: Vector2) -> void:
	if not mounted:
		super(motion)
		return
	var sensitivity:=HIP_SENSITIVITY*tan(deg_to_rad(camera.fov*.5))/HIP_PROJECTION
	var traversal:=yaw-Emplacement.CENTER_YAW-motion.x*sensitivity
	yaw=Emplacement.CENTER_YAW+clampf(traversal,-Emplacement.TRAVERSE,Emplacement.TRAVERSE)
	pitch=clampf(pitch-motion.y*sensitivity,Emplacement.MIN_PITCH,Emplacement.MAX_PITCH)
	_update_look()

func _movement_direction(axis: Vector2, delta: float) -> Vector3:
	return Vector3.ZERO if mounted else super(axis,delta)

func _can_sprint() -> bool: return not mounted and not _wading and super()

func _movement_speed(running: bool) -> float:
	return super(running)*(.62 if _wading else 1.0)*(1.35 if _perks_owned[0] else 1.0)

func _sight_exclusions() -> Array[RID]:
	var excluded:=super()
	if mounted: excluded.append(district.emplacement.pedestal.get_rid())
	return excluded

func _set_pointer_capture(captured: bool) -> void:
	if captured and phase in [Round.WON,Round.LOST]: return
	super._set_pointer_capture(captured)
	if is_instance_valid(_result) and _result.visible:
		_pointer_actions.hide()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	if mounted:
		player.position.x=district.emplacement.operator_position().x
		player.position.z=district.emplacement.operator_position().z
	super._physics_process(delta)
	if is_loading() or not pointer_captured or phase in [Round.WON,Round.LOST]: return
	var entered:=district.structure.is_wading(player.position)
	if entered and not _wading:
		_splash(player.position)
		_message("落入中央水池  ·  从两侧坡道上岸")
	_wading=entered
	_step_round(delta)

func _splash(point: Vector3) -> void:
	var ripples:=MeshInstance3D.new()
	var ring:=TorusMesh.new()
	ring.inner_radius=.50
	ring.outer_radius=.59
	ring.rings=28
	ring.ring_segments=5
	ripples.mesh=ring
	ripples.position=Vector3(point.x,district.structure.water_height+.06,point.z)
	ripples.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint:=StandardMaterial3D.new()
	tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color=Color("c2fff1cc")
	ripples.material_override=tint
	district.add_child(ripples)
	ripples.scale=Vector3(.65,.4,.65)
	var spread:=ripples.create_tween().set_parallel()
	spread.tween_property(ripples,"scale",Vector3(2.85,.2,2.85),.54)
	spread.tween_property(tint,"albedo_color:a",0.0,.54)
	spread.chain().tween_callback(ripples.queue_free)

func _step_round(delta: float) -> void:
	_step_entry_gate_repair(delta)
	if _weapon_box_state == BoxState.ROLLING:
		_weapon_box_left = maxf(0.0, _weapon_box_left - delta)
		if _weapon_box_left == 0.0:
			_weapon_box_state = BoxState.OFFER
			_weapon_box_left = WEAPON_BOX_OFFER_TIME
			_message("军械箱抽到：%s · 按 F 领取" % Arsenal.PROFILES[_weapon_box_offer].title)
	elif _weapon_box_state == BoxState.OFFER:
		_weapon_box_left = maxf(0.0, _weapon_box_left - delta)
		if _weapon_box_left == 0.0:
			_weapon_box_state = BoxState.READY
			_weapon_box_offer = ""
			_message("军械箱武器已收回")
	_danger=maxf(0.0,_danger-delta*1.8)
	_banner_left=maxf(0.0,_banner_left-delta)
	_health_regen_wait = maxf(0.0, _health_regen_wait - delta)
	_damage_flash.color=Color(.73,.11,.08,_danger*.33)
	if phase==Round.RESTING:
		until=maxf(0.0,until-delta)
		if until==0.0: _begin_wave()
	elif phase==Round.FIGHTING:
		next_spawn-=delta
		if spawned < WAVE_COUNTS[wave-1] and next_spawn <= 0.0 and enemies.size() < 6 + floori(wave / 5.0):
			_spawn_next()
		if _boss_summon_count > 0:
			_boss_summon_timer -= delta
			if _boss_summon_timer <= 0.0:
				if is_instance_valid(boss) and enemies.size() < 6 + floori(wave / 5.0):
					_spawn_boss_minion()
					_boss_summon_count -= 1
					_boss_summon_timer = 1.0
				else:
					_boss_summon_timer = 0.25 if is_instance_valid(boss) else 0.0
		for enemy in enemies:
			var entry_gate := enemy.entry_gate
			var gate_was_blocked := district.entry_gate_blocked(entry_gate)
			if enemy == boss and _boss_summon_count > 0:
				enemy.pause_for_summon(delta)
				continue
			var damage:=enemy.step(delta,player,district)
			if gate_was_blocked and not district.entry_gate_blocked(entry_gate):
				_message("裂隙屏障被击破 · 怪物进入甲板")
			if damage>0:
				var taken := maxi(1, roundi(damage))
				health=maxi(0,health-taken)
				_health_regen_wait = HEALTH_REGEN_DELAY
				_health_regen_fraction = 0.0
				_danger=.72
		if health==0: _finish(false)
		elif spawned==WAVE_COUNTS[wave-1] and enemies.is_empty(): _clear_wave()
	if health < max_health and _health_regen_wait <= 0.0:
		_health_regen_fraction += HEALTH_REGEN_RATE * delta
		var restored := floori(_health_regen_fraction)
		if restored > 0:
			health = mini(max_health, health + restored)
			_health_regen_fraction -= restored
	elif health >= max_health:
		_health_regen_fraction = 0.0
	_display_left-=delta
	if _display_left<=0:
		_display_left=.11
		_refresh_round()

func _begin_wave() -> void:
	if phase!=Round.RESTING: return
	wave+=1
	phase=Round.FIGHTING
	spawned=0
	next_spawn=.20
	_message("第 %d 关  ·  %s" % [wave, _stage_caption(wave)])
	_refresh_round()

func _spawn_next() -> void:
	var lane: int=(spawned+wave-1)%district.gate_points.size()
	var kind: String = BOSS_STAGES.get(wave, "") if spawned == 0 else ""
	if kind.is_empty():
		var stone_interval := maxi(3, 6 - floori(wave / 6.0))
		kind = "stone" if wave > 1 and (spawned + wave) % stone_interval == 0 else "runner"
		if wave >= 5 and randf() < .10:
			kind = "brute"
		elif wave >= 3 and randf() < .20:
			kind = "shaman"
	var enemy:=Enemy.new()
	enemy.position=district.entry_gate_spawn_position(lane,float((spawned%3)-1)*.58)
	enemy.setup(kind,wave)
	enemy.assign_entry_gate(lane)
	district.add_child(enemy)
	enemies.append(enemy)
	if enemy.is_boss():
		boss = enemy
		_boss_phase = 1
		_boss_summon_count = 0
		_boss_summon_timer = 0.0
		_message("%s出现" % enemy.title)
	spawned += 1
	next_spawn = maxf(.74, 1.14 - wave * .021)

func _spawn_boss_minion() -> void:
	if not is_instance_valid(boss):
		return
	var angle := randf() * TAU
	var point := boss.position + Vector3(cos(angle) * 2.5, 0.10, sin(angle) * 2.5)
	var minion := Enemy.new()
	minion.position = point
	minion.setup("runner", wave)
	if boss.entry_gate >= 0:
		minion.assign_entry_gate(boss.entry_gate)
	district.add_child(minion)
	enemies.append(minion)
	_message("首领召唤了裂兽")

func _stage_caption(stage: int) -> String:
	match BOSS_STAGES.get(stage, ""):
		"sentinel": return "小首领"
		"titan": return "最终首领"
		_: return "怪物来袭"

func gate_hot(lane: int) -> bool:
	if phase==Round.RESTING: return until<=4.0
	if phase!=Round.FIGHTING: return false
	if is_instance_valid(boss) and boss.entry_gate == lane and district.entry_gate_blocked(lane): return true
	for offset in mini(district.gate_points.size(),WAVE_COUNTS[wave-1]-spawned):
		if (wave-1+spawned+offset)%district.gate_points.size()==lane: return true
	return false

func _on_shot(hit: Dictionary) -> bool:
	var enemy:=hit.get("collider") as Enemy
	if enemy==null or enemy.is_queued_for_deletion(): return false
	if enemy == boss and _boss_summon_count > 0: return true
	var strike: Vector3=hit.position
	var weakpoint:=strike.y-enemy.position.y>enemy.eye
	enemy.health-=int(weapon_stats.critical if weakpoint else weapon_stats.damage)
	_check_boss_phase(enemy)
	target_hits+=1
	_award_points(10)
	if enemy.health<=0:
		kills+=1
		var kill_reward := 60
		match enemy.kind:
			"stone": kill_reward = 90
			"shaman": kill_reward = 90
			"brute": kill_reward = 120
			"sentinel": kill_reward = 300
			"titan": kill_reward = 600
		_award_points(kill_reward)
		reserve_rounds = mini(CLIP_LIMIT, reserve_rounds + (36 if enemy.is_boss() else 12 if enemy.kind == "stone" else 5))
		enemies.erase(enemy)
		if boss==enemy:
			boss=null
			_boss_summon_count=0
		enemy.collision_layer=0
		enemy.queue_free()
		if kills==1: cosmetic_earned.emit("navy_cap")
		if kills==Profile.Collection.TARGET_GOLD: cosmetic_earned.emit("night_jacket")
	return true

func _check_boss_phase(enemy: Enemy) -> void:
	if enemy != boss or enemy.health <= 0:
		return
	var ratio := float(enemy.health) / float(enemy.maximum)
	if _boss_phase == 1 and ratio <= 0.75:
		_boss_phase = 2
		_boss_summon_count += 3
		_message("%s进入第二阶段 · 召唤裂兽" % enemy.title)
	elif _boss_phase == 2 and ratio <= 0.50:
		_boss_phase = 3
		_boss_summon_count += 3
		_message("%s进入第三阶段 · 召唤裂兽" % enemy.title)
	elif _boss_phase == 3 and ratio <= 0.25:
		_boss_phase = 4
		_boss_summon_count += 5
		enemy.speed *= 1.5
		enemy.harm = roundi(enemy.harm * 1.3)
		_message("%s狂暴了 · 速度与攻击提升" % enemy.title)
	if _boss_summon_count > 0 and _boss_summon_timer <= 0.0:
		_boss_summon_timer = 0.25

func _award_points(amount: int) -> void:
	if amount <= 0:
		return
	points += amount
	if is_instance_valid(_points_text):
		_points_text.text = "战区积分  %d" % points

func _spend_points(amount: int) -> bool:
	if amount <= 0 or points < amount:
		return false
	points -= amount
	if is_instance_valid(_points_text):
		_points_text.text = "战区积分  %d" % points
	return true

func _clear_wave() -> void:
	if wave>=WAVE_COUNTS.size():
		_finish(true)
		return
	phase=Round.RESTING
	until=REST
	health=mini(max_health,health+20)
	reserve_rounds=mini(CLIP_LIMIT,reserve_rounds+40)
	_update_ammo()
	var earned := wave in [1, 5, 10, 15] and space_inventory.award_once(
		"ruin_wave_%d" % wave, {SpaceInventory.AID_KIT: 3, SpaceInventory.LAMP: 1})
	if wave in [5, 10]:
		var permit := SpaceInventory.LIGHT_GUN if wave == 5 else SpaceInventory.ROTARY_GUN
		if space_inventory.award_once("ruin_permit_%d" % wave, {permit: 1}):
			_message("获得%s · 可在我的空间装备" % SpaceInventory.ITEMS[permit].title)
			return
	_message("通过第 %d 关 · 获得急救包 ×3、%s ×1" % [wave, SpaceInventory.ITEMS[SpaceInventory.LAMP].title] if earned else "通过第 %d 关  ·  备弹 +40 / 生命 +20" % wave)

func _use_aid_kit() -> void:
	if phase in [Round.WON, Round.LOST]:
		return
	if health >= max_health:
		_message("生命已满")
		return
	if not space_inventory.consume(SpaceInventory.AID_KIT):
		_message("背包里没有可用的急救包")
		return
	health = mini(max_health, health + 45)
	_health_regen_wait = HEALTH_REGEN_DELAY
	_message("已使用共享急救包")
	_refresh_round()

func _nearest_supply() -> int:
	for i in district.supply_points.size():
		if district.supply_points[i].distance_to(player.position)<=2.8: return i
	return -1

func _use_supply() -> void:
	if _nearest_supply() < 0:
		return
	if rounds == int(weapon_stats.capacity) and reserve_rounds == CLIP_LIMIT:
		_message("弹匣与备用弹药已满")
		return
	if not _spend_points(SUPPLY_PRICE):
		_message("弹药补给需要 %d 积分 · 当前 %d" % [SUPPLY_PRICE, points])
		return
	rounds = int(weapon_stats.capacity)
	_loaded_mags[_selected_portable] = rounds
	reserve_rounds = CLIP_LIMIT
	_update_ammo()
	_message("已补满当前武器弹药 · 积分 -%d" % SUPPLY_PRICE)

func _upgrade_weapon() -> void:
	if phase in [Round.WON, Round.LOST] or mounted:
		return
	if _nearest_supply() < 0:
		_message("请前往补给站强化武器")
		return
	var level := _weapon_upgrade_levels[_selected_portable]
	if level > 0:
		_message("当前武器已经完成强化")
		return
	if not _spend_points(WEAPON_UPGRADE_PRICE):
		_message("强化需要 %d 积分 · 当前 %d" % [WEAPON_UPGRADE_PRICE, points])
		return
	_weapon_upgrade_levels[_selected_portable] = 1
	var base_capacity := int(Arsenal.PROFILES[weapon_id].capacity)
	rounds = roundi(float(base_capacity) * 1.5)
	_loaded_mags[_selected_portable] = rounds
	reserve_rounds = CLIP_LIMIT
	_equip_weapon(weapon_id, rounds)
	_refresh_round()
	_message("%s强化完成 · 伤害翻倍、弹匣扩容 50%%" % weapon_stats.title)

func _buy_perk() -> void:
	if phase in [Round.WON, Round.LOST] or mounted:
		return
	var index := _nearest_supply()
	if index < 0:
		_message("请前往补给站购买局内增益")
		return
	if _perks_owned[index]:
		_message("已拥有：%s" % PERK_NAMES[index])
		return
	var price: int = PERK_PRICES[index]
	if not _spend_points(price):
		_message("购买%s需要 %d 积分 · 当前 %d" % [PERK_NAMES[index], price, points])
		return
	_perks_owned[index] = true
	if index in [1, 2]:
		_equip_weapon(weapon_id, rounds)
	_refresh_round()
	_message("获得局内增益：%s" % PERK_NAMES[index])

func _use_weapon_box() -> void:
	if phase in [Round.WON, Round.LOST] or mounted:
		return
	if player.position.distance_to(district.weapon_box_point) > 3.0:
		_message("请靠近高层平台的军械箱")
		return
	if _weapon_box_state == BoxState.ROLLING:
		_message("军械箱正在抽取武器")
		return
	if _weapon_box_state == BoxState.OFFER:
		var weapon := _weapon_box_offer
		var slot := Arsenal.PORTABLE.find(weapon)
		if slot < 0:
			_weapon_box_state = BoxState.READY
			_weapon_box_offer = ""
			return
		_loaded_mags[_selected_portable] = rounds
		_selected_portable = slot
		var base_capacity := int(Arsenal.PROFILES[weapon].capacity)
		var capacity := roundi(float(base_capacity) * (1.5 if _weapon_upgrade_levels[slot] > 0 else 1.0))
		_loaded_mags[slot] = capacity
		reserve_rounds = mini(CLIP_LIMIT, reserve_rounds + capacity * 2)
		_weapon_box_state = BoxState.READY
		_weapon_box_left = 0.0
		_weapon_box_offer = ""
		_equip_weapon(weapon, capacity)
		_refresh_round()
		_message("军械箱领取：%s · 弹药已补满" % weapon_stats.title)
		return
	if not _spend_points(WEAPON_BOX_PRICE):
		_message("开启军械箱需要 %d 积分 · 当前 %d" % [WEAPON_BOX_PRICE, points])
		return
	var choices: Array[String] = [Arsenal.CARBINE, Arsenal.MACHINE_GUN, Arsenal.ROTARY]
	choices.erase(Arsenal.PORTABLE[_selected_portable])
	if choices.is_empty():
		choices = [Arsenal.CARBINE, Arsenal.MACHINE_GUN, Arsenal.ROTARY]
	_weapon_box_offer = choices[randi_range(0, choices.size() - 1)]
	_weapon_box_state = BoxState.ROLLING
	_weapon_box_left = WEAPON_BOX_ROLL_TIME
	_message("军械箱已启动 · 正在抽取武器")
	_refresh_round()

func _finish(won: bool) -> void:
	phase=Round.WON if won else Round.LOST
	var new_record := wave > best_round
	if new_record:
		best_round = wave
		_save_best_round()
	if mounted: _leave_emplacement()
	_result_title.text="巨人废墟通关" if won else "防线失守"
	_result_details.text="关卡 %d / %d    击倒 %d\n%s · 最高纪录 %d 关\n战区积分 %d" % [wave, WAVE_COUNTS.size(), kills, "新纪录" if new_record else "本局结束", best_round, points]
	if won:
		var collection:=preload("res://scripts/cosmetic_collection.gd")
		if collection.grant(profile_path,"weapon_skin_ruins")==OK:
			cosmetic_earned.emit("weapon_skin_ruins")
			_result_details.text += "\n获得武器涂装：暮紫守望"
	_result.show()
	_set_pointer_capture(false)
	_damage_flash.color=Color.TRANSPARENT
	_refresh_round()

func _load_best_round() -> int:
	var save := ConfigFile.new()
	if save.load(BEST_ROUND_SAVE) != OK:
		return 0
	return maxi(0, int(save.get_value("ruins", "best_round", 0)))

func _save_best_round() -> void:
	var save := ConfigFile.new()
	save.set_value("ruins", "best_round", best_round)
	var error := save.save(BEST_ROUND_SAVE)
	if error != OK:
		push_warning("Could not save Giant Ruins record: %s" % error_string(error))

func _reset_round() -> void:
	for enemy in enemies: enemy.queue_free()
	enemies.clear()
	district.reset_gates()
	district.reset_entry_gates()
	_repairing_entry_gate=-1
	_entry_gate_repair_progress=0.0
	boss=null
	_boss_phase=1
	_boss_summon_count=0
	_boss_summon_timer=0.0
	phase=Round.RESTING
	wave=0
	until=REST
	max_health=100
	_perks_owned.fill(false)
	health=100
	_health_regen_wait=0.0
	_health_regen_fraction=0.0
	spawned=0
	next_spawn=0.0
	_banner_left=0.0
	kills=0
	points=STARTING_POINTS
	_points_text.text = "战区积分  %d" % points
	target_hits=0
	reserve_rounds=144
	_reset_loadout()
	_danger=0
	stamina=100
	sprint_exhausted=false
	_weapon_box_left = 0.0
	_weapon_box_state = BoxState.READY
	_weapon_box_offer = ""
	player.position=_spawn_position()
	_wading=false
	player.velocity=Vector3.ZERO
	yaw=0.0
	pitch=0.0
	_result.hide()
	_update_ammo()
	_refresh_round()
	_set_pointer_capture(true)

func _finish_session_setup() -> void:
	player.collision_mask|=Target.COLLISION_LAYER | District.Structure.RAIL_LAYER
	camera.far=160
	reserve_rounds=144
	_reset_loadout()
	_update_ammo()

func _reset_loadout() -> void:
	mounted=false
	district.emplacement.occupy(false)
	_selected_portable=0
	_loaded_mags.clear()
	_weapon_upgrade_levels.clear()
	for id: String in Arsenal.PORTABLE:
		_loaded_mags.append(Arsenal.PROFILES[id].capacity)
		_weapon_upgrade_levels.append(0)
	_equip_weapon(Arsenal.CARBINE,_loaded_mags[0])

func _equip_weapon(id: String, loaded: int) -> void:
	super(id, loaded)
	var upgrade_level := 0 if mounted or _weapon_upgrade_levels.is_empty() else _weapon_upgrade_levels[_selected_portable]
	if upgrade_level > 0 or _perks_owned[1] or _perks_owned[2]:
		weapon_stats = weapon_stats.duplicate()
		if upgrade_level > 0:
			weapon_stats["damage"] = float(weapon_stats.damage) * 2.0
			weapon_stats["critical"] = float(weapon_stats.critical) * 2.0
			weapon_stats["capacity"] = roundi(float(weapon_stats.capacity) * 1.5)
			weapon_stats["interval"] = float(weapon_stats.interval) / 1.15
			weapon_stats["title"] = str(weapon_stats.title) + " +"
			rounds = clampi(loaded, 0, int(weapon_stats.capacity))
		if _perks_owned[1]:
			weapon_stats["reload"] = float(weapon_stats.reload) * .5
		if _perks_owned[2]:
			weapon_stats["interval"] = float(weapon_stats.interval) / 1.5
		_update_ammo()

func _update_ammo() -> void:
	super()

func _message(caption: String) -> void:
	_banner_left=2.15
	_banner_text=caption

func _refresh_round() -> void:
	match phase:
		Round.RESTING: _wave_text.text = "第 %d / %d 关  ·  %s  %02d 秒" % [wave+1,WAVE_COUNTS.size(),_stage_caption(wave+1),ceili(until)]
		Round.FIGHTING: _wave_text.text = "第 %d / %d 关  ·  剩余 %d" % [wave,WAVE_COUNTS.size(),WAVE_COUNTS[wave-1]-spawned+enemies.size()]
		Round.WON: _wave_text.text="全部 20 关已通过"
		Round.LOST: _wave_text.text="战斗结束"
	_record_text.text = "最高纪录  %d 关" % best_round
	_health_text.text="生命   %d / %d" % [health, max_health]
	_health_bar.max_value=max_health
	_health_bar.value=health
	_aid_stock.text = "共享急救包 × %d   [5]" % space_inventory.count(SpaceInventory.AID_KIT)
	_boss_panel.visible=is_instance_valid(boss) and phase==Round.FIGHTING
	if _boss_panel.visible:
		_boss_title.text=boss.title
		_boss_bar.max_value=boss.maximum
		_boss_bar.value=boss.health
	for lane in district.gate_points.size(): district.light_gate(lane,gate_hot(lane))
	_chart.queue_redraw()
	for i in _slot_labels.size():
		_slot_labels[i].add_theme_color_override("font_color",HUD_GOLD if i==_selected_portable and not mounted else HUD_TEAL)
	var supply_index:=_nearest_supply()
	var entry_gate_index := district.entry_gate_near(player.position)
	var locked_gate_index := district.gate_near(player.position)
	var prompt: String=""
	if mounted:
		prompt="固定加特林   无限弹药  ·  F 离开机位"
	elif district.emplacement.near_operator(player.position):
		prompt="F   操控固定加特林"
	elif _wading:
		prompt="中央水池   ·   东、西两侧坡道可上岸"
	elif entry_gate_index >= 0:
		var state := district.entry_gate_state(entry_gate_index)
		if _repairing_entry_gate == entry_gate_index:
			prompt="正在修复屏障  ·  %d%%" % roundi(_entry_gate_repair_progress / .75 * 100.0)
		elif int(state.health) < int(state.maximum):
			prompt="按住 F 修复裂隙屏障  %d / %d  ·  每段 +10 积分" % [state.health, state.maximum]
		else:
			prompt="裂隙屏障完整  %d / %d  ·  防止怪物进入" % [state.health, state.maximum]
	elif locked_gate_index >= 0:
		var gate: Dictionary = district.locked_gates[locked_gate_index]
		prompt="F %s  ·  %d 积分" % [gate.label, int(gate.price)]
	elif player.position.distance_to(district.structure.jump_tip())<4.8:
		prompt="三层跳水台   ·   朝水池方向跳下"
	elif player.position.distance_to(district.weapon_box_point) <= 3.0:
		match _weapon_box_state:
			BoxState.ROLLING: prompt="军械箱抽取武器中  %d 秒" % ceili(_weapon_box_left)
			BoxState.OFFER: prompt="F 领取 %s  ·  %d 秒" % [Arsenal.PROFILES[_weapon_box_offer].title, ceili(_weapon_box_left)]
			_: prompt="F 开启随机军械箱  ·  %d 积分" % WEAPON_BOX_PRICE
	elif supply_index>=0:
		var upgrade_level := _weapon_upgrade_levels[_selected_portable]
		var upgrade_hint := "枪械已强化" if upgrade_level > 0 else "U 强化 %d 积分" % WEAPON_UPGRADE_PRICE
		var perk_hint := "P 已拥有%s" % PERK_NAMES[supply_index] if _perks_owned[supply_index] else "P %s %d积分" % [PERK_NAMES[supply_index], PERK_PRICES[supply_index]]
		prompt="F 弹药补给 %d积分 · %s · %s" % [SUPPLY_PRICE, upgrade_hint, perk_hint]
	elif phase==Round.RESTING: prompt="G   开启下一关   ·   F   补给站购买物资"
	_prompt.text=_banner_text if _banner_left>0 else prompt
	_prompt.visible=phase in [Round.RESTING,Round.FIGHTING]
