extends RefCounted
## Shared landmarks keep the skin, sockets, eyelids and cosmetics aligned.
## All returned shapes are analytic distance fields.

const EYE_HEIGHT := 0.130
const EAR_HEIGHT := 0.112

static func landmarks(settings: Dictionary) -> Dictionary:
	var male: bool = settings.gender == "male"
	var size := lerpf(0.89, 1.10, settings.eye_size * 0.01)
	var width := (0.027 if male else 0.031) * size
	var opening := (0.017 if male else 0.027) * size * lerpf(0.86, 1.14, settings.eyelid_open * 0.01)
	var tilt: float = (0.075 if male else 0.025) + (settings.eye_tilt - 50.0) * 0.002
	return {
		"eyes": Vector4(lerpf(0.054, 0.070, settings.eye_space * 0.01),
			EYE_HEIGHT + (settings.eye_height - 50.0) * 0.00018, width, opening),
		"lashes": Vector4(tilt, 0.68 if male else 0.82, settings.pupil_size * 0.01, settings.iris_gloss * 0.01),
		"brows": Vector4((0.039 if male else 0.054) + (settings.brow - 50.0) * 0.0002,
			lerpf(0.003, 0.013, settings.brow_arch * 0.01), 0.0011 + settings.brow_density * 0.000020, 0.012 if male else 0.003),
		"mouth": Vector4(lerpf(0.021, 0.032, settings.mouth_width * 0.01), 0.023 if male else 0.034,
			lerpf(0.0006, 0.004, clampf((settings.smile - 35.0) / 50.0, 0, 1)), 0.00058 + settings.lip_fullness * 0.000007),
		"makeup": Vector4(settings.lip_tint * 0.01, settings.blush * 0.01, settings.freckles * 0.01,
			lerpf(0.070, 0.088, settings.nose_height * 0.01)),
	}

static func head_field(settings: Dictionary, features: Dictionary) -> Dictionary:
	var male: bool = settings.gender == "male"
	var chin := lerpf(0.032, 0.046, settings.chin * 0.01)
	var jaw := lerpf(0.069, 0.086, settings.jaw * 0.01)
	var cheek := lerpf(0.119, 0.132, settings.cheek_fullness * 0.01)
	var base := -0.041 if male else -0.022
	# Bring the chin forward under the lips and blend the jaw into the cheek.
	var skull := {"op":"loft", "sections":[
		Vector4(base, 0.005, 0.009, -0.075),
		Vector4(base + 0.005, chin * 0.53, 0.023, -0.070),
		Vector4(base + 0.016, chin, 0.043, -0.057),
		Vector4(base + 0.046, jaw, 0.083, -0.026),
		Vector4(0.047, cheek * (0.88 if male else 0.81), 0.103, -0.011),
		Vector4(0.085, cheek * 0.97, 0.119, -0.004),
		Vector4(0.13, 0.131, 0.127, 0),
		Vector4(0.18, 0.138, 0.132, 0.001),
		Vector4(0.24, 0.136, 0.128, 0.006),
		Vector4(0.305, 0.107, 0.105, 0.010),
		Vector4(0.345, 0.025, 0.035, 0.012),
	]}
	var y: float = features.makeup.w
	var depth: float = 0.008 + settings.nose_size * 0.00008
	var width: float = 0.004 + settings.nose_width * 0.00004
	var nose := {"op":"ellipsoid", "offset":Vector3(0, y + 0.002, -0.123), "radii":Vector3(width, 0.009, depth)}
	var bridge := {"op":"segment", "start":Vector3(0, y, -0.126), "end":Vector3(0, y + 0.046, -0.117),
		"radius":width, "tip_radius":width * 0.6}
	var lips := {"op":"ellipsoid", "offset":Vector3(0, features.mouth.y, -0.108),
		"radii":Vector3(features.mouth.x, 0.009, 0.006)}
	return {"op":"smooth_union", "smoothness":0.013, "children":[skull, bridge, nose, lips]}

static func paint(material: ShaderMaterial, settings: Dictionary, features: Dictionary) -> void:
	material.set_shader_parameter("portrait", true)
	material.set_shader_parameter("masculine", settings.gender == "male")
	material.set_shader_parameter("iris_tint", Color(settings.eye_color))
	material.set_shader_parameter("lip_tint", Color(settings.lip_color))
	material.set_shader_parameter("brow_tint", Color(settings.hair_color).darkened(0.38))
	for key: String in features:
		material.set_shader_parameter(key, features[key])

static func eye_lens(opening: float, width := 0.041, depth := 0.007, lower_ratio := 0.66) -> Dictionary:
	return {"op":"eye_lens", "radii":Vector3(width,opening,depth), "lower_ratio":lower_ratio}

static func ear(side: float, height: float) -> Dictionary:
	var outer := {"op":"ellipsoid","offset":Vector3(side*0.139,height,0),"radii":Vector3(0.020,0.031,0.018)}
	var bowl := {"op":"ellipsoid","offset":Vector3(side*0.157,height+0.003,-0.002),"radii":Vector3(0.015,0.020,0.012)}
	return {"op":"difference","children":[outer,bowl]}

static func ear_ridge(side: float, height: float) -> Dictionary:
	var curves: Array = []
	for i in 12:
		var a := lerpf(-PI*0.3,PI*1.1,float(i)/12.0)
		var b := lerpf(-PI*0.3,PI*1.1,float(i+1)/12.0)
		curves.append({"op":"segment","start":Vector3(side*0.151,height+sin(a)*0.014,cos(a)*0.006-0.002),
			"end":Vector3(side*0.151,height+sin(b)*0.014,cos(b)*0.006-0.002),"radius":0.002})
	return {"op":"union","children":curves}
