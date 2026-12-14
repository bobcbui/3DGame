extends Node3D
## Companion visuals only. The owner steers the root (+Z forward) and
## supplies a resolved hit point, even when the target has already vanished.

const Rig := preload("res://games/princess/estate_fauna_rig.gd")
const Fx := preload("res://games/princess/estate_skill_fx.gd")
const Pets := preload("res://games/princess/estate_pet_data.gd")
const MOTH := "star_moth"
const BIRD := "river_kingfisher"
const RANGE := 58.
const AFTERGLOW := .32
const GOLD := Color("ffdb78")
static var _shapes := {}
static var _paint: StandardMaterial3D

var _id := ""
var _body: Node3D
var _rig: Rig
var _stars: MeshInstance3D
var _shots: Node3D
var _phase := 0.
var _time := 0.
var _kick := 0.
var _tint: Color
var _climb := 0.
var _height := 0.
var _check_at := 0.

func setup(id: String) -> void:
	if id == _id: return
	if _body:
		_body.free()
		_shots.free()
		_rig = null
	_id = ""
	if not Pets.PETS.has(id): return
	_id = id
	_kick = 0.
	_tint = Pets.PETS[id].tint
	_body = Node3D.new()
	_body.name = "Companion"
	add_child(_body)
	_shots = Node3D.new()
	_shots.name = "Magic"
	add_child(_shots)
	var kind: int = Pets.PETS[id].kind
	var model := Rig.Catalog.SPECIES[kind][1].instantiate() as Node3D
	_body.add_child(model)
	_rig = Rig.new(model, kind)
	# The exported origins are on the ground. Recenter at the wing roots,
	# keeping the sculpted wing and head pivots in their authored frames.
	var wing := _rig.right as MeshInstance3D
	var span := 2. * (wing.position.x + wing.get_aabb().end.x)
	model.scale = Vector3.ONE * (.76 / span)
	model.position.y = -wing.position.y * model.scale.y
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_begin = .55
		part.visibility_range_end = RANGE
	if not _shapes.has(id): _bake_lights()
	_stars = _light(_body, "Bond", Vector3.DOWN * (.204 if id == MOTH else .165))
	_stars.visibility_range_begin = .55
	_stars.visibility_range_end = RANGE
	step(0., 0.)

# Give the animals' heads and warning poses room when the pack closes in.
# Local and visiting companions use the same curve without extra packets.
func above_pack(feet: Vector3, pack: Dictionary, delta: float, snap: bool) -> float:
	if snap or _time >= _check_at:
		_check_at = _time + .1
		var nearest := 4.6 * 4.6
		for id in pack:
			var enemy: Node3D = pack[id]
			if not is_instance_valid(enemy) or not enemy.is_inside_tree(): continue
			nearest = minf(nearest, enemy.global_position.distance_squared_to(feet))
			if nearest <= 2.5 * 2.5: break
		_height = 1.13 * (1. - smoothstep(2.5, 4.6, sqrt(nearest)))
	var rate := 13. if _height > _climb else 4.
	_climb = _height if snap else lerpf(_climb, _height, 1. - exp(-rate * delta))
	return _climb

func step(delta: float, speed: float) -> void:
	if not _rig: return
	if _shots.get_child_count() > 0:
		for flight: Node3D in _shots.get_children():
			# Match the owner's eight-metre teleport threshold.
			if not is_visible_in_tree() or global_position.distance_squared_to(flight.global_position) > 64.:
				flight.free()
				_kick = 0.
	var pace := smoothstep(.2, 7., speed)
	_time += delta
	_kick = maxf(0., _kick - delta / .34)
	var beat := (3.3 if _id == MOTH else 2.25) + .82 * pace + .85 * _kick
	_phase += delta * TAU * beat
	# Keep the fauna rig's paired strokes, tail and head motion. An aerial
	# stride has no footfall. Sweep the wings back on the return stroke.
	_rig.pose(_phase / .86, 0., false)
	var sweep := .09 * cos(_phase)
	_rig.left.rotation.z += (.08 if _id == MOTH else .24) - .22 * _kick
	_rig.right.rotation.z = -_rig.left.rotation.z
	_rig.left.rotation.y = sweep
	_rig.right.rotation.y = -sweep
	_body.rotation.x = .11 * pace - .14 * _kick + .034 * sin(_phase)
	_body.rotation.z = .055 * sin(_time * 1.76)
	_body.position.y = .041 * sin(_time * 2.63) - .012 * cos(_phase)
	_body.position.z = -.093 * sin(PI * _kick * _kick)
	_stars.rotation = Vector3(.26, _time * 1.83, .13 * sin(_time * 2.1))
	_stars.scale = Vector3.ONE * (1. + .09 * sin(_time * 3.) + .36 * _kick)

func strike(point: Vector3) -> void:
	if not _rig or not is_inside_tree() or not is_visible_in_tree() or not point.is_finite(): return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(global_position) > RANGE * RANGE: return
	_kick = 1.
	var start := _body.global_position
	var distance := start.distance_to(point)
	var axis := start.direction_to(point) if distance > .01 else Vector3.BACK
	start += axis * minf(distance * .25, .16 if _id == MOTH else .31)
	var flight := Node3D.new()
	flight.name = "CompanionStrike"
	flight.top_level = true
	_shots.add_child(flight)
	flight.global_position = start
	var duration := clampf(distance / 44., .11, .32)
	_flash(flight, start, axis, .18, .32)
	if distance > .08:
		var core := _light(flight, "Spark", Vector3.ZERO)
		var wake := _light(flight, "Wake", Vector3.ZERO)
		var path := Fx.Projectile.new(point, null)
		path.launch(core, wake, duration, .018, _id == BIRD, _tint)
		core.create_tween().tween_callback(core.queue_free).set_delay(duration)
		wake.create_tween().tween_property(wake, "scale", Vector3.ONE * .02, Fx.Projectile.TRAIL_SECONDS).set_delay(duration)
	var sequence := flight.create_tween()
	sequence.tween_callback(_flash.bind(flight, point, axis, AFTERGLOW, .68)).set_delay(duration)
	sequence.tween_callback(flight.queue_free).set_delay(AFTERGLOW)

func _flash(parent: Node3D, at: Vector3, axis: Vector3, life: float, radius: float) -> void:
	var flare := _light(parent, "Bloom", parent.to_local(at))
	# Turn the burst partway toward the camera so a strike seen from the
	# side still shows the star. Keep the contact at the exact world point.
	var camera := get_viewport().get_camera_3d()
	if camera:
		var facing := camera.global_basis.z.normalized()
		axis = axis.slerp(facing if axis.dot(facing) >= 0. else -facing, .65)
	flare.basis = Basis(Quaternion(Vector3.BACK, axis))
	flare.scale = Vector3.ONE * radius * .17
	# Material alpha also fades in the Compatibility renderer.
	var paint := _paint.duplicate() as StandardMaterial3D
	flare.material_override = paint
	var fade := flare.create_tween().set_parallel()
	fade.tween_property(flare, "scale", Vector3.ONE * radius, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_property(paint, "albedo_color:a", 0., life * .74).set_delay(life * .26)
	fade.chain().tween_callback(flare.queue_free)

func _light(parent: Node3D, shape: String, at: Vector3) -> MeshInstance3D:
	var light := MeshInstance3D.new()
	light.name = shape
	light.mesh = _shapes[_id][shape]
	light.material_override = _paint
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.position = at
	parent.add_child(light)
	return light

# Vertex colours keep the violet starlight and the jade plumes on one
# material. Only the short world-space flight ribbon needs dynamic vertices.
func _bake_lights() -> void:
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.vertex_color_use_as_albedo = true
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bond := Fx._tool()
	var spark := Fx._tool()
	var wake := Fx._tool()
	var bloom := Fx._tool()
	var accent := Color("77eeff") if _id == MOTH else GOLD
	for side: float in [-1., 1.]:
		var p := Vector3.RIGHT * .19 * side
		Fx._shard(bond, p, Vector3.UP * .046, .019, GOLD)
		for i in 9:
			var a := p.rotated(Vector3.UP, -i * .16)
			var b := p.rotated(Vector3.UP, -(i + 1) * .16)
			var w := Vector3.UP * .015 * (1. - float(i) / 9.)
			Fx._tri(bond, a, a + w, b, Color(accent, .81), _tint)
			Fx._tri(bond, a + w, b, b + w * .86, _tint, Color(accent, .6))
	Fx._shard(spark, Vector3.ZERO, Vector3.FORWARD * .19, .098, _tint)
	for i in 4:
		var side := Vector3.UP.rotated(Vector3.BACK, PI * .5 * i)
		var sweep := Vector3.BACK * (.22 if _id == BIRD else .045)
		Fx._shard(spark, side * .052, side * .098 + sweep, .024, accent)
		Fx._shard(wake, side * .076 + Vector3.BACK * i * .068, Vector3.FORWARD * .093, .022, _tint)
	for i in 12:
		var ray := Vector3.UP.rotated(Vector3.BACK, TAU * i / 12. + .22)
		var length := .86 if i % 3 == 0 else .4 + .17 * cos(i * 3.5)
		Fx._shard(bloom, ray * .19, ray * length - Vector3.BACK * .18, .046, accent if i % 3 == 0 else _tint)
		Fx._shard(bloom, ray * (.78 + .2 * sin(i)), ray * .095, .025, _tint)
	_shapes[_id] = {"Bond": bond.commit(), "Spark": spark.commit(), "Wake": wake.commit(), "Bloom": bloom.commit()}
