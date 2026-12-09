extends SubViewportContainer

const WeaponModel := preload("res://games/shooter/shooter_weapon_model.gd")
const FirstPersonArms := preload("res://games/shooter/shooter_first_person_arms.gd")
const VIEW_FOV := 62.0
const MIN_FRAME_ASPECT := 1.42
const HIP_POSITION := Vector3(0.27, -0.196, -0.73)
const AIM_POSITION := Vector3(0.0, -WeaponModel.SIGHT_HEIGHT, -0.74)
const HIP_ROTATION := Vector3(0.016, 0.225, -0.076)
const MAGAZINE_PULLED := Vector3(-0.043, -0.124, 0.025)
const MAGAZINE_RETURN := Vector3(-0.019, -0.113, 0.008)
const MAGAZINE_STOWED := Vector3(-0.131, -0.175, 0.057)
const MAGAZINE_PULL_TURN := Vector3(-0.09, 0.12, -0.17)
const MAGAZINE_STOW_TURN := Vector3(-0.18, 0.24, -0.34)

var stage: SubViewport
var view_camera: Camera3D
var pivot: Node3D
var weapon: WeaponModel
var arms: Node3D
var aim_weight := 0.0

var _hip_position := HIP_POSITION
var _stride := 0.0
var _step_weight := 0.0
var _air_weight := 0.0
var _idle_phase := 0.0
var _run_weight := 0.0
var _lower_weight := 0.0
var _sway := Vector2.ZERO
var _sway_target := Vector2.ZERO
var _recoil := 0.0
var _cycle_left := 0.0
var _flash_left := 0.0
var _reload_active := false
var _wearer: FirstPersonArms.Avatar
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _fixed := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	stage = SubViewport.new()
	stage.name = "FirstPersonViewport"
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.gui_disable_input = true
	stage.msaa_3d = Viewport.MSAA_2X
	stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(stage)
	view_camera = Camera3D.new()
	view_camera.name = "FirstPersonCamera"
	view_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	view_camera.near = 0.025
	view_camera.far = 8.0
	view_camera.fov = VIEW_FOV
	view_camera.current = true
	stage.add_child(view_camera)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d5e8ed")
	environment.ambient_light_energy = 0.66
	view_camera.environment = environment
	_key_light = _add_light(Vector3(-31, -27, -12), Color("fff0de"), 1.14)
	_fill_light = _add_light(Vector3(22, 139, 0), Color("91d3e5"), 0.43)
	pivot = Node3D.new()
	pivot.name = "WeaponRig"
	pivot.position = HIP_POSITION
	pivot.rotation = HIP_ROTATION
	view_camera.add_child(pivot)
	stage.size_changed.connect(_fit_frame)
	_fit_frame()

func equip(avatar: FirstPersonArms.Avatar, id := WeaponModel.Arsenal.CARBINE) -> void:
	if is_instance_valid(weapon):
		pivot.remove_child(weapon)
		weapon.queue_free()
	_recoil = 0.0
	_cycle_left = 0.0
	_flash_left = 0.0
	_reload_active = false
	weapon = WeaponModel.make(id) as WeaponModel
	_fixed=id==WeaponModel.Arsenal.EMPLACEMENT
	pivot.add_child(weapon)
	if avatar != _wearer:
		if is_instance_valid(_wearer):
			_wearer.clothing_fit_changed.disconnect(_refresh_arms)
		_wearer = avatar
		_wearer.clothing_fit_changed.connect(_refresh_arms)
		_refresh_arms()
	else:
		FirstPersonArms.set_support_pose(arms,weapon.support,0.0)
		FirstPersonArms.set_trigger_pressure(arms,0.0)
	aim_weight=0.0

func _refresh_arms() -> void:
	if is_instance_valid(arms):
		pivot.remove_child(arms)
		arms.queue_free()
	arms = FirstPersonArms.build(_wearer, Vector3.ZERO, weapon.support)
	pivot.add_child(arms)

func match_outdoor_light(camera: Camera3D, environment: Environment, sun: DirectionalLight3D, moon: DirectionalLight3D) -> void:
	view_camera.environment.ambient_light_color = environment.ambient_light_color
	view_camera.environment.ambient_light_energy = environment.ambient_light_energy
	var camera_space := camera.global_basis.inverse()
	_copy_light(_key_light, sun, camera_space)
	_copy_light(_fill_light, moon, camera_space)

func _copy_light(light: DirectionalLight3D, source: DirectionalLight3D, camera_space: Basis) -> void:
	light.basis = camera_space * source.global_basis
	light.light_color = source.light_color
	light.light_energy = source.light_energy
	light.visible = source.visible

func look_moved(relative: Vector2) -> void:
	_sway_target = (_sway_target + relative * 0.00050).limit_length(0.065)

func fire() -> void:
	if not is_instance_valid(weapon):
		return
	_recoil = minf(_recoil + 0.055, 0.105)
	_cycle_left = 1.0
	_flash_left = 0.055
	weapon.set_cycle(1.0)
	weapon.set_flash(true)
	FirstPersonArms.set_trigger_pressure(arms, 1.0)

func animate(delta: float, speed: float, grounded: bool, running: bool, aiming: bool,
		reload_progress: float, obstruction: float, down_pitch := 0.0, spin := 0.0) -> void:
	if not is_instance_valid(weapon):
		return
	var progress := clampf(reload_progress, 0.0, 1.0)
	var reloading := progress > 0.0 and progress < 1.0
	var settle := 1.0 - exp(-delta * 15.0)
	_lower_weight = lerpf(_lower_weight, obstruction, 1.0 - exp(-delta * 22.0))
	var clear_sight := 1.0 - smoothstep(0.05, 0.65, obstruction)
	aim_weight = lerpf(aim_weight, float(aiming and not reloading) * clear_sight, settle)
	_run_weight = lerpf(_run_weight, float(running and not aiming and not reloading), settle)
	_step_weight = lerpf(_step_weight, clampf(speed / 5.8, 0.0, 1.0), settle)
	_air_weight = lerpf(_air_weight, float(not grounded), settle)
	_sway = _sway.lerp(_sway_target, settle)
	_sway_target *= exp(-delta * 24.0)
	_idle_phase = fposmod(_idle_phase + delta * 2.0, TAU)
	_stride = fposmod(_stride + speed * delta * lerpf(2.25, 0.5, _air_weight), TAU)
	var reload_weight := smoothstep(0.0, 0.22, progress) * (1.0 - smoothstep(0.76, 1.0, progress))
	var loose := 1.0 - aim_weight
	var step := _step_weight * lerpf(0.04, 1.0, loose) * lerpf(1.0, 0.25, _air_weight)
	var bob := Vector3(sin(_stride), -cos(_stride * 2.0), cos(_stride)) * step * lerpf(0.012, 0.016, _run_weight)
	var breathe := sin(_idle_phase) * 0.0022 * loose * (1.0 - _step_weight)
	var sway := _sway * lerpf(1.0, 0.12, aim_weight)
	var kick := _recoil * lerpf(1.0, 0.49, aim_weight)
	var low_ready := _lower_weight * (1.0 - aim_weight) * (1.0 - reload_weight)
	var run_pose := _run_weight * (1.0 - low_ready)
	var floor_pose := smoothstep(0.72, 1.35, down_pitch) * loose * (1.0 - reload_weight)
	var sight:=Vector3(AIM_POSITION.x,-weapon.sight_height,AIM_POSITION.z)
	var hip:=Vector3(.105,-.225,-.69) if _fixed else _hip_position
	pivot.position = hip.lerp(sight, aim_weight) + bob + Vector3(0.055, -0.12, 0.0) * floor_pose + Vector3(
		-sway.x * 0.40 - reload_weight * 0.058,
		sway.y * 0.38 + breathe - run_pose * 0.024 - _air_weight * loose * 0.009 + reload_weight * 0.092 - low_ready * 0.042,
		kick * 0.36 - reload_weight * 0.020 + low_ready * 0.092)
	var carry:=Vector3(.01,.045,-.021) if _fixed else HIP_ROTATION
	pivot.rotation = carry * loose + Vector3(
		kick * 0.88 + sway.y - run_pose * 0.118 - reload_weight * 0.14 - low_ready * 0.23 - floor_pose * 0.09,
		-sway.x + run_pose * 0.080 + reload_weight * 0.155,
		sway.x * 0.52 - run_pose * 0.11 - reload_weight * 0.29 - low_ready * 0.065)
	if progress > 0.0 or _reload_active:
		_set_reload_pose(progress)
	_reload_active = reloading
	_advance_shot(delta)
	weapon.advance_barrels(delta,spin)

func _fit_frame() -> void:
	var aspect := float(stage.size.x) / maxf(1.0, float(stage.size.y))
	if aspect <= 0.0:
		return
	# Preserve room for both grips on tall viewports without shifting the centered sight.
	var half_height := tan(deg_to_rad(VIEW_FOV) * 0.5)
	var framing := maxf(1.0, MIN_FRAME_ASPECT / maxf(0.70, aspect))
	view_camera.fov = rad_to_deg(2.0 * atan(half_height * framing))
	_hip_position.x = HIP_POSITION.x + clampf(aspect - 1.52, 0.0, 0.72) * 0.075

func _advance_shot(delta: float) -> void:
	_recoil *= exp(-delta * 19.0)
	if _cycle_left > 0.0:
		_cycle_left = move_toward(_cycle_left, 0.0, delta / 0.11)
		weapon.set_cycle(smoothstep(0.0, 1.0, _cycle_left))
		FirstPersonArms.set_trigger_pressure(arms, smoothstep(0.18, 1.0, _cycle_left))
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left == 0.0:
			weapon.set_flash(false)

func _set_reload_pose(progress: float) -> void:
	var clear_well := smoothstep(0.17, 0.34, progress) * (1.0 - smoothstep(0.69, 0.84, progress))
	var exchange := smoothstep(0.34, 0.48, progress) * (1.0 - smoothstep(0.55, 0.69, progress))
	var carrying_return := smoothstep(0.48, 0.69, progress)
	var clear_position := MAGAZINE_PULLED.lerp(MAGAZINE_RETURN, carrying_return)
	var clear_turn := MAGAZINE_PULL_TURN.lerp(Vector3.ZERO, carrying_return)
	var offset := clear_position.lerp(MAGAZINE_STOWED, exchange) * clear_well
	var turn := clear_turn.lerp(MAGAZINE_STOW_TURN, exchange) * clear_well
	var magazine_grip := weapon.set_magazine_pose(offset, turn, progress < 0.48 or progress >= 0.55)
	var reach_weight := smoothstep(0.02, 0.17, progress) * (1.0 - smoothstep(0.84, 0.99, progress))
	var hand := weapon.support.lerp(magazine_grip, reach_weight)
	hand += Vector3(-0.012, -0.026, 0.0) * sin(PI * reach_weight)
	FirstPersonArms.set_support_pose(arms, hand, reach_weight, Basis.from_euler(turn))

func _add_light(angles: Vector3, tint: Color, energy: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = tint
	light.light_energy = energy
	stage.add_child(light)
	return light
