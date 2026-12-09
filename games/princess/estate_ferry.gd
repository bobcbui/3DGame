extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Vessel := preload("res://games/princess/assets/atlas_lake_ferry.glb")
const TOP_SPEED := 18.5
var route := Curve3D.new()
var elapsed := 0.0
var duration := 0.0
var departure := -1
var hull: Node3D
var wake: MeshInstance3D
var previous_yaw := 0.0

func active() -> bool:
	return departure>=0

func begin(game,bank: int) -> bool:
	if active() or bank not in [0,1] or game.mounted or game.activities.car or game.indoors or game.building:
		return false
	var at := Plan.board(bank)
	if game.player.global_position.distance_squared_to(Vector3(at.x,Plan.DECK_Y,at.y))>3.05*3.05: return false
	if not game._set_crouched(false): return false
	if route.point_count==0: _plot_route()
	departure = bank
	elapsed = 0.0
	duration = route.get_baked_length()/TOP_SPEED+3.1
	game.combat.clear()
	game._clear_weapon_input()
	game.outings.put_away()
	game.outings.school.calling = false
	game.weapon_hand.hide()
	for mark: Node3D in game.contact_marks: mark.hide()
	game.player.velocity = Vector3.ZERO
	hull = Vessel.instantiate()
	hull.name = "PassengerFerry"
	game.estate.outside.add_child(hull)
	var plane := PlaneMesh.new()
	plane.size = Vector2(13.0,22.0)
	var water := ShaderMaterial.new()
	water.shader = preload("res://games/princess/assets/estate_ferry_wake.gdshader")
	wake = MeshInstance3D.new()
	wake.mesh = plane
	wake.material_override = water
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(wake)
	wake.position.z = 14.4
	for model in game.estate.port_town.moored: model.hide()
	_update_pose(game,0.0)
	game.yaw = previous_yaw
	game.pitch = .18
	game._note("已上船 · 可转动镜头欣赏湖景")
	return true

func step(game,delta: float) -> void:
	elapsed = minf(elapsed+delta,duration)
	var t := elapsed/duration
	# Short acceleration and braking keep departure and docking speeds low.
	var fraction := t*t/.24 if t<.12 else (t-.06 if t<.88 else .88-(1.0-t)*(1.0-t)/.24)
	_update_pose(game,fraction/.88)
	if elapsed<duration: return
	var bank := 1-departure
	departure = -1
	hull.queue_free()
	hull = null
	wake = null
	for model in game.estate.port_town.moored: model.show()
	var berth := Plan.board(bank)
	var land := Vector3(berth.x,Plan.DECK_Y+.053,berth.y)
	game._walk_to(land,PI*.5 if bank==0 else -PI*.5)
	game._last_safe = land
	game.weapon_hand.visible = not game.holstered
	game._note("已抵达"+(Plan.PORT_NAME if bank==0 else Plan.ISLAND_NAME))

func status() -> String:
	return "驶向%s · 约 %d 秒到岸" % [Plan.ISLAND_NAME if departure==0 else Plan.PORT_NAME,ceili(duration-elapsed)]

func _plot_route() -> void:
	var points := Plan.channel
	for i in points.size():
		var at := points[i]
		var before := points[maxi(0,i-1)]
		var after := points[mini(points.size()-1,i+1)]
		var direction := (after-before)*.16
		var handle := Vector3(direction.x,0,direction.y)
		route.add_point(Vector3(at.x,Plan.WATER_Y,at.y),-handle,handle)

func _update_pose(game,t: float) -> void:
	var length := route.get_baked_length()
	var amount := t if departure==0 else 1.0-t
	var position := route.sample_baked(amount*length,true)
	var entrance := route.sample_baked(clampf(amount*length-1.4,0.0,length),true)
	var exit := route.sample_baked(clampf(amount*length+1.4,0.0,length),true)
	var aim := entrance.direction_to(exit)*(1.0 if departure==0 else -1.0)
	previous_yaw = atan2(-aim.x,-aim.z)
	position.y += sin(elapsed*2.84)*.047
	hull.global_position = position
	hull.rotation.y = previous_yaw
	wake.position.y = Plan.WATER_Y+.025-position.y
	var surface := wake.material_override as ShaderMaterial
	surface.set_shader_parameter("motion",smoothstep(.002,.07,t)*(1.0-smoothstep(.87,1.0,t)))
	surface.set_shader_parameter("daylight",1.0-game.estate.lighting.lamp_strength*.72)
	game.player.global_position = position+Vector3.UP*Plan.PASSENGER_Y
	game.character.position = Vector3.ZERO
	game.character.rotation.y = previous_yaw+PI
	game.character.animate(.016,0.0,true)
