extends Node3D

const Landmark := preload("res://scripts/landmark.gd")
const MAX_LOCAL_LIGHTS := 6
const LIGHT_REACH := 40.0
const UPDATE_INTERVAL := 0.20
const MOON_ORBIT_HEADING := TAU * 32.92 / 360.0
const MOON_ORBIT_LEAD := TAU * 35.0 / (24.0 * 60.0)
const WINDOW_GLOW := .82
const MOONBRIDGE_WINDOW_GLOW := .84
const MOONBRIDGE_GLASS := "Moonbridge amber glass"
const MOONBRIDGE_LANTERN_GLASS := "Moonbridge lantern glass"

class Lantern extends Marker3D:
	var low := false
	var moonbridge := false

var environment: Environment
var sun: DirectionalLight3D
var moon := DirectionalLight3D.new()
var sky_material := ShaderMaterial.new()
var water_materials: Array[ShaderMaterial]
var lanterns: Array[Lantern] = []
var lights: Array[OmniLight3D] = []
var _glass := {}
var _windows := {}
var _garden_glass := ShaderMaterial.new()
var _moon_lantern_glass := ShaderMaterial.new()
var _facade_lights: Dictionary[Light3D,float] = {}
var lamp_strength := 0.0
var _update_left := 0.0
var paving: ShaderMaterial
var _sky_daylight := -1.0
var _sky_twilight := -1.0
var _sky_direction := Vector3.ZERO

func setup(outdoors: Environment, sunlight: DirectionalLight3D, surfaces: Array[ShaderMaterial]) -> void:
	environment = outdoors
	sun = sunlight
	water_materials = surfaces
	_garden_glass.shader = preload("res://games/princess/assets/estate_garden_glass.gdshader")
	_moon_lantern_glass.shader = preload("res://games/princess/assets/estate_moon_lantern.gdshader")
	_moon_lantern_glass.set_shader_parameter("flame_strength",lamp_strength)
	sky_material.shader = preload("res://games/princess/assets/estate_sky.gdshader")
	sky_material.set_shader_parameter("painted_horizon", preload("res://games/cultivation/assets/yunling_horizon.png"))
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = 0.0
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = .085
	sun.shadow_normal_bias = 1.35
	moon.name = "Moonlight"
	moon.light_color = Color("adcbff")
	moon.shadow_opacity = .84
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 65.0
	moon.directional_shadow_split_1 = .225
	moon.directional_shadow_blend_splits = true
	add_child(moon)
	for i in MAX_LOCAL_LIGHTS:
		var light := OmniLight3D.new()
		light.name = "LanternLight%d" % i
		light.light_color = Color("ffb66c")
		light.omni_attenuation = 1.15
		light.shadow_enabled = false
		light.hide()
		add_child(light)
		lights.append(light)

func step(delta: float, hour: float, observer: Vector3) -> bool:
	_update_left -= delta
	if _update_left > 0.0: return false
	_update_left = UPDATE_INTERVAL
	apply(hour, observer)
	return true

func _orbit_direction(angle: float) -> Vector3:
	return (Vector3(.82,0,.572) * cos(angle) + Vector3(-.405,.71,.58) * sin(angle)).normalized()

func apply(hour: float, observer: Vector3) -> void:
	var angle := (hour - 6.0) * TAU / 24.0
	var altitude := sin(angle)
	var daylight := smoothstep(-.29, .28, altitude)
	var twilight := 1.0 - smoothstep(.025, .42, absf(altitude))
	var direction := _orbit_direction(angle)
	var moon_direction := (-_orbit_direction(angle + MOON_ORBIT_LEAD)).rotated(Vector3.UP, MOON_ORBIT_HEADING)
	var strength := 1.0 - smoothstep(-.14, .25, altitude)
	sun.basis = Basis.looking_at(-direction, Vector3.UP)
	moon.basis = Basis.looking_at(-moon_direction, Vector3.UP)
	sun.light_energy = .71 * smoothstep(-.32, .42, altitude)
	sun.light_color = Color("ffbb8d").lerp(Color("fff0d3"), smoothstep(.0, .6, altitude))
	moon.light_energy = .25 * (1.0 - smoothstep(-.43, -.03, altitude))
	sun.visible = sun.light_energy > .001
	moon.visible = moon.light_energy > .001
	sun.shadow_enabled = altitude > .025
	moon.shadow_enabled = altitude < -.12
	environment.ambient_light_color = Color("8baff2").lerp(Color("ded8cc"), daylight).lerp(Color("ead3c8"), twilight * .72)
	environment.ambient_light_energy = lerpf(.28, .48, daylight) + .34 * twilight
	environment.fog_light_color = Color("5789c5").lerp(Color("a5c4dc"), daylight).lerp(Color("d39f99"), twilight * .60)
	environment.fog_density = lerpf(.00068, .00032, daylight)
	if not is_equal_approx(daylight, _sky_daylight):
		_sky_daylight = daylight
		sky_material.set_shader_parameter("daylight", daylight)
		for water in water_materials: water.set_shader_parameter("daylight", daylight)
	if not is_equal_approx(twilight, _sky_twilight):
		_sky_twilight = twilight
		sky_material.set_shader_parameter("twilight", twilight)
	if (daylight < .9999 or twilight > .0001) and direction.distance_squared_to(_sky_direction) > .000009:
		_sky_direction = direction
		sky_material.set_shader_parameter("sun_direction", direction)
		sky_material.set_shader_parameter("moon_direction", moon_direction)
	for water in water_materials:
		water.set_shader_parameter("sun_direction", direction)
		water.set_shader_parameter("moon_direction", moon_direction)
	if not is_equal_approx(strength, lamp_strength):
		lamp_strength = strength
		_garden_glass.set_shader_parameter("flame_strength",strength)
		_moon_lantern_glass.set_shader_parameter("flame_strength",strength)
		for mat: StandardMaterial3D in _glass.values():
			mat.emission_energy_multiplier = strength * 1.55
		for original: StandardMaterial3D in _windows:
			_windows[original].emission_energy_multiplier = _window_energy(original)
		for light: Light3D in _facade_lights:
			light.light_energy = strength * _facade_lights[light]
			light.visible = light.light_energy > .001
	_light_nearby(observer)

func register_lantern(model: Node3D, low := false, moonbridge := false) -> void:
	_bind_glass(model, false)
	var socket := Lantern.new()
	socket.name = "LanternSocket"
	socket.low = low
	socket.moonbridge = moonbridge
	socket.position.y = Landmark.LANTERN_CENTER if low else 2.34
	model.add_child(socket)
	lanterns.append(socket)
	socket.tree_exiting.connect(func(): lanterns.erase(socket), CONNECT_ONE_SHOT)
	_update_left = 0.0

func bind_windows(model: Node3D) -> void:
	_bind_glass(model, true)

func register_facade_light(light: Light3D,energy: float) -> void:
	_facade_lights[light] = energy
	light.light_energy = energy * lamp_strength
	light.visible = light.light_energy > .001
	light.tree_exiting.connect(func(): _facade_lights.erase(light),CONNECT_ONE_SHOT)

func add_moonbridge_spot(parent: Node3D,title: String,source: Vector3,target: Vector3,
	reach: float,spread: float,energy: float,cast_shadow := false) -> void:
	var light := SpotLight3D.new()
	light.name = title
	light.light_color = Color("ffbd82")
	light.spot_range = reach
	light.spot_angle = spread
	light.spot_angle_attenuation = 1.32
	light.spot_attenuation = 1.02
	light.shadow_enabled = cast_shadow
	light.shadow_opacity = .77
	light.shadow_bias = .043
	light.shadow_normal_bias = .21
	light.distance_fade_enabled = true
	light.distance_fade_begin = 58.0
	light.distance_fade_shadow = 36.0
	light.distance_fade_length = 14.0
	parent.add_child(light)
	light.global_position = source
	light.look_at(target)
	register_facade_light(light,energy)

func register_water_material(paint: ShaderMaterial) -> void:
	water_materials.append(paint)
	paint.set_shader_parameter("daylight",_sky_daylight if _sky_daylight >= 0.0 else 1.0)
	paint.set_shader_parameter("sun_direction",sun.basis.z)
	paint.set_shader_parameter("moon_direction",moon.basis.z)

func _bind_glass(model: Node3D, windows: bool) -> void:
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D: meshes.append(model)
	var cache := _windows if windows else _glass
	for mesh: MeshInstance3D in meshes:
		if not mesh.mesh: continue
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i) as StandardMaterial3D
			if not original: continue
			if not windows and original.resource_name == "Landmark_garden_glass":
				mesh.set_surface_override_material(i, _garden_glass)
				continue
			if not windows and original.resource_name==MOONBRIDGE_LANTERN_GLASS:
				mesh.set_surface_override_material(i,_moon_lantern_glass)
				continue
			if windows and original.resource_name not in ["Lake glass", "Honeyed cased glass", "Lead glass blue", MOONBRIDGE_GLASS]: continue
			if not windows and original.resource_name not in ["Honey lantern glass", "Landmark_lamp"]: continue
			if not cache.has(original):
				var mat := original.duplicate() as StandardMaterial3D
				mat.emission_enabled = true
				mat.emission = Color("ff913e") if windows else Color("ffab4d")
				if original.resource_name==MOONBRIDGE_GLASS: mat.emission = Color("ffa052")
				mat.emission_energy_multiplier = _window_energy(original) if windows else lamp_strength * 1.55
				cache[original] = mat
			mesh.set_surface_override_material(i, cache[original])

func _window_energy(original: StandardMaterial3D) -> float:
	if original.resource_name == "Honeyed cased glass":
		# Paper screens diffuse some warm interior light even under a deep eave at noon.
		return lerpf(.25, WINDOW_GLOW, lamp_strength)
	return lamp_strength * (MOONBRIDGE_WINDOW_GLOW if original.resource_name == MOONBRIDGE_GLASS else WINDOW_GLOW)

func _light_nearby(observer: Vector3) -> void:
	var nearby: Array[Lantern] = []
	var pools := PackedVector4Array()
	if lamp_strength > .001:
		for socket in lanterns:
			if socket.global_position.distance_squared_to(observer) < LIGHT_REACH * LIGHT_REACH:
				nearby.append(socket)
		nearby.sort_custom(func(a: Lantern, b: Lantern):
			return a.global_position.distance_squared_to(observer) < b.global_position.distance_squared_to(observer))
	var cutoff := LIGHT_REACH
	if nearby.size() > lights.size():
		cutoff = clampf(observer.distance_to(nearby[lights.size()].global_position), 18.0, LIGHT_REACH)
	for i in lights.size():
		var light := lights[i]
		if i >= nearby.size():
			light.hide()
			continue
		var socket := nearby[i]
		var distance_to_observer := observer.distance_to(socket.global_position)
		var fade := 1.0 - smoothstep(cutoff - minf(8.0, cutoff * .18), cutoff, distance_to_observer)
		light.global_position = socket.global_position
		light.light_color = Color("ffc391") if socket.moonbridge else Color("ffb66c")
		light.omni_range = (9.3 if socket.low else 11.3) if socket.moonbridge else (7.5 if socket.low else 10.5)
		var energy := 1.60 if socket.low else 2.44
		if socket.moonbridge: energy *= 1.22
		light.light_energy = energy * fade * lamp_strength
		light.show()
		var point := socket.global_position
		pools.append(Vector4(point.x,point.y,point.z,fade*lamp_strength))
	if paving:
		paving.set_shader_parameter("lamp_count",pools.size())
		pools.resize(MAX_LOCAL_LIGHTS)
		paving.set_shader_parameter("lamp_pools",pools)
