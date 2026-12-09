extends RefCounted
## Auto-targeted attacks, firearm aiming, stamina and weapon cooldowns.

const SparringPost := preload("res://games/princess/estate_sparring_post.gd")
const Target := preload("res://games/shooter/shooter_target.gd")
const Wildling := preload("res://games/princess/princess_wildling.gd")
enum Weapon { GUN, SWORD }
# Keep previously published hunt message IDs stable.
const WIRE_WEAPONS := [2, 1]
enum Skill { NORMAL, TECHNIQUE, BURST, CHARGED }
const TITLES := ["训练枪械","玫瑰长剑"]
const SWORD_SKILLS := [
	["迎锋",.53,2.72,34],
	["追身刺",4.4,4.25,49],
	["断风圆斩",9.2,4.2,66],
	["回锋双斩",.79,3.15,53],
]
const GUN_SKILLS := [
	["点射", .23, 37.0, 24],
	["双发", 4.4, 37.0, 48],
	["集中火力", 9.2, 37.0, 66],
	["稳准一击", .71, 49.0, 37],
]
const LOADOUTS := [GUN_SKILLS, SWORD_SKILLS]
const DASH_COST := 18.0
const CHARGED_COST := 22.0

var equipped := Weapon.GUN
var melee_id := "sword"
var active_skill := Skill.NORMAL
var cooldowns := [[0.0,0.0,0.0,0.0],[0.0,0.0,0.0,0.0]]
var endurance := 100.0
var energy := 100.0
var motion_left := 0.0
var evasive := false
var motion := Vector3.ZERO
var motion_speed := 0.0
var target: Node3D
var _swing := 0.0

func loadout() -> Array:
	return melee_skills(melee_id) if equipped==Weapon.SWORD else GUN_SKILLS

static func melee_skills(id: String) -> Array:
	if id=="sword": return SWORD_SKILLS
	var blade: Dictionary=preload("res://games/princess/estate_armory.gd").BLADES[id]
	var skills:=SWORD_SKILLS.duplicate(true)
	for entry: Array in skills:
		entry[1]=float(entry[1])*float(blade.interval)/.53
		entry[2]=float(entry[2])*float(blade.reach)/2.72
		entry[3]=roundi(float(entry[3])*float(blade.damage)/34.0)
	return skills

func tick(game, delta: float) -> void:
	for weapon in cooldowns.size():
		for n in cooldowns[weapon].size():
			cooldowns[weapon][n] = maxf(0.0,cooldowns[weapon][n]-delta)
	_swing = maxf(0.0,_swing-delta)
	motion_left = maxf(0.0,motion_left-delta)
	var drain: bool = motion_left > 0.0 and evasive
	endurance = clampf(endurance+(-12.0 if drain else 20.0)*delta,0.0,100.0)
	if is_instance_valid(target) and game.player.global_position.distance_to(target.global_position) > 44.0:
		target = null

func clear() -> void:
	target = null
	motion_left = 0.0

func defend(damage: int) -> int:
	return 0 if motion_left > 0.0 and evasive else damage

func dash(game, heading: Vector3) -> void:
	if game.mounted or not game.player.is_on_floor() or motion_left > 0.0 or endurance < DASH_COST:
		return
	endurance -= DASH_COST
	_move(heading,12.8,.27,true)
	game._burst(game.player.global_position+Vector3.UP*.09,Color("bfe6dc"),.95)

func _move(heading: Vector3,speed: float,duration: float,dodging: bool) -> void:
	motion = heading
	motion_speed = speed
	motion_left = duration
	evasive = dodging

func caption() -> String:
	if not is_instance_valid(target): return ""
	if target is SparringPost: return "庄园练剑木桩"
	if target is Target: return "训练靶盘 %d" % (int(target.get_meta("target_id"))+1)
	if target is Wildling: return "%s  Lv.%d   %d / %d%s" % [Wildling.SPECIES[target.kind][0],target.level,maxi(0,target.health),target.maximum,target.combat_hint()]
	return ""

func aim_point(node: Node3D) -> Vector3:
	if node is SparringPost: return node.global_position+Vector3.UP*1.14
	return node.global_position + Vector3.UP*(.55*float(Wildling.SPECIES[node.kind][3])) if node is Wildling else node.global_position

func cast(game, index: int, manual_aim := false) -> void:
	if game.holstered or not game.weapon_available(equipped) or game.indoors or game.mounted or game.activities.car or game.building or _swing > 0.0 or cooldowns[equipped][index] > 0.0 or (motion_left > 0.0 and evasive):
		return
	active_skill = index
	if index == Skill.BURST and energy < 100.0:
		game._note("爆发能量尚未充满")
		return
	if index == Skill.CHARGED and endurance < CHARGED_COST:
		game._note("耐力不足")
		return
	if equipped == Weapon.GUN:
		if game.firearm.shoot(game, index, manual_aim):
			cooldowns[equipped][index] = game.firearm.Arsenal.PROFILES[game.firearm.id].interval if index == Skill.NORMAL else GUN_SKILLS[index][1]
			if index == Skill.BURST: energy = 0.0
			if index == Skill.CHARGED: endurance -= CHARGED_COST
		return
	var entry: Array = loadout()[index]
	var damage: int=game.Armory.boosted(entry[3],game.armory.level(melee_id))
	var range_m: float = entry[2]
	var at: Vector3 = game.player.global_position
	var heading := Vector3(-sin(game.yaw),0,-cos(game.yaw))
	var facing: Vector3 = game.character.global_basis.z if not game.character.global_basis.z.is_zero_approx() else heading
	var forward := facing.slide(Vector3.UP).normalized()
	var source := at+Vector3.UP*(1.0 if game._crouched else 1.35)
	var spot := source+forward*range_m
	target = _autotarget(game,at,forward,range_m)
	if is_instance_valid(target): spot=aim_point(target)
	var gap := (spot-at).slide(Vector3.UP)
	if not gap.is_zero_approx():
		forward = gap.normalized()
	game.character.rotation.y = atan2(forward.x,forward.z)
	cooldowns[equipped][index] = entry[1]
	_swing = .18
	var reward := index != Skill.BURST
	if index == Skill.BURST: energy = 0.0
	if index == Skill.CHARGED: endurance -= CHARGED_COST
	var sweep := index == Skill.BURST or index == Skill.CHARGED
	game.character.play_combat_pose("thrust" if index == Skill.TECHNIQUE else ("heavy" if sweep else "slash"))
	if index == Skill.TECHNIQUE and is_instance_valid(target) and gap.length() > 2.35:
		_move(forward,9.4,.19,false)
	game._sword_sweep(forward,range_m,sweep)
	if sweep:
		for unit in _nearby(game,at,range_m):
			if _line_open(game,aim_point(unit)): game._hit({"position":aim_point(unit),"collider":unit},damage,reward)
	elif is_instance_valid(target):
		game._hit({"position":spot,"collider":target},damage,reward)

func _autotarget(game, at: Vector3, facing: Vector3, radius: float) -> Node3D:
	var best: Node3D
	var cost := INF
	for unit in _nearby(game,at,radius):
		var gap := (aim_point(unit)-at).slide(Vector3.UP)
		var alignment := gap.normalized().dot(facing)
		if alignment < (.12 if equipped == Weapon.SWORD else .32):
			continue
		var score := gap.length()+radius*(1.0-alignment)*.63
		if score < cost and _line_open(game,aim_point(unit)):
			best = unit
			cost = score
	return best

func _line_open(game,to: Vector3) -> bool:
	var player_at: Vector3 = game.player.global_position
	var ray := PhysicsRayQueryParameters3D.create(player_at+Vector3.UP*1.35,to,1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _nearby(game,point: Vector3,radius: float) -> Array[Node3D]:
	var units: Array[Node3D] = []
	if game.indoors or game.mounted:
		return units
	var groups := [game._wildlings,game.estate.targets]
	if equipped==Weapon.SWORD and game.estate.sparring_post: groups.append([game.estate.sparring_post])
	for group: Array in groups:
		for unit: Node3D in group:
			if unit.is_queued_for_deletion():
				continue
			var gap := aim_point(unit)-point
			if absf(gap.y) < minf(14.0,radius) and Vector2(gap.x,gap.z).length() <= radius:
				units.append(unit)
	return units
