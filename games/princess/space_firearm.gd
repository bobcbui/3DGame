extends RefCounted

const Arsenal := preload("res://games/shooter/shooter_arsenal.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Model := preload("res://games/shooter/shooter_weapon_model.gd")
const View := preload("res://games/shooter/shooter_viewmodel.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const FIELD_DAMAGE := Armory.FIELD_DAMAGE
var view: View
var view_id := ""
var view_finish := ""
var id := Arsenal.CARBINE
var rounds := 24
var reload_left := 0.0
var magazines: Dictionary[String,int]={}

func setup(game) -> void:
	view = View.new()
	view.name = "FirstPersonFirearm"
	game.add_child(view)
	game.move_child(view, game.hud.get_index())
	view.hide()

func allowed(_inventory: Inventory, gun: String) -> bool:
	return FIELD_DAMAGE.has(gun)

func select(game, gun: String) -> bool:
	if not allowed(game.inventory,gun):
		return false
	if gun != id:
		magazines[id]=rounds
		id = gun
		rounds = magazines.get(id,int(Arsenal.PROFILES[id].capacity))
		reload_left = 0.0
	return true

func ensure_view(game) -> void:
	var finish: String=game.armory.finish(id)
	if id!=view_id or finish!=view_finish:
		view.equip(game.character,id)
		Armory.apply_finish(view.weapon,finish)
		view_id=id
		view_finish=finish

func request_reload(game) -> void:
	if not game.indoors and not game.mounted and not game.activities.car \
		and rounds < int(Arsenal.PROFILES[id].capacity) and reload_left == 0.0:
		reload_left = float(Arsenal.PROFILES[id].reload)
		game._note("正在换弹")

func tick(game, delta: float, active: bool) -> void:
	view.visible = active and game._first_person_view()
	if not active:
		return
	if reload_left > 0.0:
		reload_left = maxf(0.0, reload_left - delta)
		if reload_left == 0.0:
			rounds = int(Arsenal.PROFILES[id].capacity)
	if view.visible:
		var lighting = game.estate.lighting
		view.match_outdoor_light(game.camera, lighting.environment, lighting.sun, lighting.moon)
		var velocity: Vector3 = game.player.get_real_velocity()
		var load_progress := 1.0 - reload_left / float(Arsenal.PROFILES[id].reload) if reload_left > 0.0 else -1.0
		view.animate(delta, Vector2(velocity.x, velocity.z).length(), game.player.is_on_floor(),
			game._sprinting(), game._ranged_aiming(), load_progress, 0.0, game.pitch)

func shoot(game, skill: int, manual: bool) -> bool:
	if game.indoors or game.mounted or game.activities.car or reload_left > 0.0:
		return false
	if rounds <= 0:
		request_reload(game)
		return false
	var count := mini(rounds, [1, 2, 4, 1][skill])
	rounds -= count
	var source: Vector3 = game.player.global_position + Vector3.UP * (1.02 if game._crouched else 1.37)
	var heading := Vector3(-sin(game.yaw), 0, -cos(game.yaw))
	var range_m := float(Armory.REACH[id]) * (49.0/37.0 if skill==3 else 1.0)
	var finish := source + heading * range_m
	if manual:
		var eye: Vector3 = game.camera.global_position
		var end: Vector3 = eye - game.camera.global_basis.z * range_m
		finish = game._trace(eye, end).get("position", end)
	else:
		var target: Node3D = game.combat._autotarget(game, game.player.global_position, heading, range_m)
		if is_instance_valid(target):
			finish = game.combat.aim_point(target)
	var hit: Dictionary = game._trace(source, finish + source.direction_to(finish) * .18)
	var point: Vector3 = hit.get("position", finish)
	game._temporary(game._line(source, point, Color("f5ca75"), .021 + count * .005), .115)
	game._spark(source + heading * .47, Color("ffd18b"), .13)
	var damage := int(FIELD_DAMAGE[id]) * count
	if skill == 3:
		damage = roundi(damage * 1.55)
	game._hit(hit, Armory.boosted(mini(66,damage),game.armory.level(id)))
	game.character.rotation.y = game.yaw + PI
	if not game._first_person_view() and game.weapon_view.has_method("set_flash"):
		game.weapon_view.set_flash(true)
		var muzzle: Node3D=game.weapon_view
		game.get_tree().create_timer(.045).timeout.connect(func():
			if is_instance_valid(muzzle): muzzle.set_flash(false))
	if view.visible:
		view.fire()
	return true

func caption() -> String:
	return "%s   %d / %d" % [Arsenal.PROFILES[id].title, rounds, Arsenal.PROFILES[id].capacity]
