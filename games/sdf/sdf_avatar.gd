extends Node3D
## Shared, model-file-free character recipe. All surfaces are sampled SDFs.
## Coordinates use metres, with the soles at zero and the face toward -Z.

const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const TOON := preload("res://games/sdf/sdf_avatar_toon.gdshader")
const CACHE_LIMIT := 192
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}

var settings: Dictionary
var _body: Node3D
var _head: Node3D
var _hips: Node3D
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _soles: Array[MeshInstance3D] = []
var _phase := 0.0
var _stride := 0.0
var _breath := 0.0
var _build_width := 1.0
var _hip_width := 1.0
var _male := false
var _skin: Color
var _hair: Color
var _cloth: Color
var _trim: Color
var _pants: Color
var _shoes: Color

func build(appearance: Dictionary) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_legs.clear()
	_knees.clear()
	_arms.clear()
	_elbows.clear()
	_soles.clear()
	settings = Profile.validate(appearance)
	_male = settings.gender == "male"
	_skin = Color(settings.skin_color)
	_hair = Color(settings.hair_color)
	_cloth = Color(settings.outfit_color)
	_pants = Color("343e55") if not _male else Color("30333c")
	_shoes = Color("554740")
	_trim = Color("c4b6a1")
	_build_width = lerpf(0.89, 1.13, float(settings.body_build) / 100.0)
	_hip_width = lerpf(0.94, 1.08, float(settings.hip_size) / 100.0)
	var wardrobe: Dictionary = settings.wardrobe
	for slot: String in ["top", "pants", "shoes"]:
		var item := Wardrobe.item(slot, str(wardrobe.get(slot, "")), Profile.fit_style(settings))
		if item.is_empty(): continue
		match slot:
			"top": _cloth = item[2]; _trim = item[3]
			"pants": _pants = item[2]
			"shoes": _shoes = item[2]
	scale = Vector3.ONE * Profile.height_factor(settings)
	_phase = 0.0
	_stride = 0.0
	_breath = 0.0
	_hips = _pivot(self, "Hips", Vector3(0, 0.94, 0))
	_body = _pivot(self, "Torso", Vector3.ZERO)
	_build_torso(wardrobe)
	_build_head(wardrobe)
	for side in [-1.0, 1.0]:
		_build_leg(side)
		_build_arm(side)
	_build_accessories(wardrobe)

func _build_torso(wardrobe: Dictionary) -> void:
	var w := _build_width
	var shoulder := (0.210 if _male else 0.185) * w
	var waist_width := 0.144 if _male else 0.123
	var hip_width := 0.167 if _male else 0.157
	var chest_width := 0.192 if _male else 0.177
	var chest := lerpf(0.132, 0.157, float(settings.chest_size) / 100.0) if not _male else 0.142
	var torso := _loft([
		Vector4(0.91, hip_width * w * _hip_width, 0.125, 0),
		Vector4(1.00, (hip_width - 0.010) * w * _hip_width, 0.120, 0),
		Vector4(1.13, waist_width * w, 0.111, 0),
		Vector4(1.29, chest_width * w, chest * w, -0.008),
		Vector4(1.39, shoulder, 0.126 * w, 0),
		Vector4(1.45, shoulder * 0.86, 0.104 * w, 0.008),
		Vector4(1.49, 0.075, 0.074, 0.008),
	])
	torso.fold_strength = 0.0035
	torso.garment_trim = _trim.darkened(0.14)
	if str(wardrobe.get("top", "")) == "mint_jacket":
		torso.palette = "jacket"
		torso.accent_color = _trim
	_part(_body, "TailoredTop", torso, AABB(Vector3(-0.30, 0.88, -0.21), Vector3(0.60, 0.64, 0.42)), 0.028, _cloth, "cloth")
	_part(_body, "Neck", _ellipsoid(Vector3(0, 1.51, 0.008), Vector3(0.063, 0.09, 0.063)),
		AABB(Vector3(-0.09, 1.40, -0.08), Vector3(0.18, 0.22, 0.18)), 0.016, _skin, "skin")
	var collar := {"op": "torus", "offset": Vector3(0, 1.475, 0.008), "major_radius": 0.079, "minor_radius": 0.016, "scale": Vector3(1, 1, 0.9)}
	_part(_body, "Collar", collar, AABB(Vector3(-0.11, 1.45, -0.09), Vector3(0.22, 0.05, 0.20)), 0.009, _trim, "cloth")
	# Follow the changing front surface instead of laying a floating straight zipper.
	var seam: Array = []
	var line := [Vector3(0, 0.97, -0.132), Vector3(0, 1.13, -0.119), Vector3(0, 1.29, -chest * w - 0.011), Vector3(0, 1.39, -0.130 * w), Vector3(0, 1.46, -0.087)]
	for i in range(line.size() - 1): seam.append(_segment(line[i], line[i+1], 0.005))
	_part(_body, "FrontFastening", _union(seam), AABB(Vector3(-0.02, 0.955, -0.20), Vector3(0.04, 0.52, 0.14)), 0.007, _trim, "metal")
	var pockets: Array = []
	for side in [-1.0, 1.0]:
		for section in 3:
			var t0 := float(section) / 3.0
			var t1 := float(section + 1) / 3.0
			var a := _front_of_torso(torso.sections, side * lerpf(0.06, waist_width * 0.83, t0), lerpf(1.015, 1.095, t0))
			var b := _front_of_torso(torso.sections, side * lerpf(0.06, waist_width * 0.83, t1), lerpf(1.015, 1.095, t1))
			pockets.append(_segment(a, b, 0.0055))
	_part(_body, "PocketWelts", _union(pockets), AABB(Vector3(-0.16, 1.0, -0.15), Vector3(0.32, 0.11, 0.13)), 0.007, _trim.darkened(0.1), "cloth")
	var hip := _ellipsoid(Vector3(0, 0.005, 0), Vector3((hip_width + 0.001) * w * _hip_width, 0.13, 0.124))
	hip = {"op":"intersection", "children":[hip, {"op":"plane", "height":-0.025}]}
	_part(_hips, "TrousersHip", hip, AABB(Vector3(-0.27, -0.15, -0.17), Vector3(0.54, 0.31, 0.34)), 0.025, _pants, "cloth")

func _build_head(wardrobe: Dictionary) -> void:
	_head = _pivot(_body, "Head", Vector3(0, 1.60, 0.005))
	# Match the lobby's anime head/body ratio, measured at equal standing height.
	_head.scale = Vector3(0.86 * lerpf(0.93, 1.07, float(settings.face_width) / 100.0), 0.70 * lerpf(0.94, 1.06, float(settings.face_length) / 100.0), 0.82)
	var jaw := lerpf(0.075, 0.095, float(settings.jaw) / 100.0)
	var chin := lerpf(0.047, 0.060, float(settings.chin) / 100.0)
	var cheek := lerpf(0.130, 0.143, float(settings.cheek_fullness) / 100.0)
	var head_shape := _loft([
		Vector4(-0.064, 0.025, 0.035, -0.012), Vector4(-0.040, chin, 0.066, -0.008),
		Vector4(0.005, jaw, 0.093, 0), Vector4(0.08, cheek, 0.121, 0),
		Vector4(0.16, 0.143, 0.132, 0), Vector4(0.24, 0.141, 0.13, 0.007),
		Vector4(0.305, 0.107, 0.105, 0.010), Vector4(0.345, 0.025, 0.035, 0.012),
	])
	var ears: Array = [head_shape]
	for side in [-1.0, 1.0]: ears.append(_ellipsoid(Vector3(side * 0.139, 0.112, 0.0), Vector3(0.020, 0.037, 0.018)))
	var face_field := {"op": "smooth_union", "smoothness": 0.020, "children": ears, "palette":"portrait_skin", "blush":float(settings.blush) / 100.0, "freckles":float(settings.freckles) / 100.0}
	_part(_head, "FaceAndEars", face_field, AABB(Vector3(-0.18, -0.08, -0.155), Vector3(0.36, 0.45, 0.32)), 0.010, _skin, "skin")
	var eye_space := lerpf(0.055, 0.069, float(settings.eye_space) / 100.0)
	var eye_size := 1.12 * lerpf(0.89, 1.10, float(settings.eye_size) / 100.0)
	var eye_height := 0.130 + (float(settings.eye_height) - 50.0) * 0.00018
	var eye_open := (0.026 if _male else 0.029) * lerpf(0.88, 1.12, float(settings.eyelid_open) / 100.0)
	for side in [-1.0, 1.0]:
		var eye := _pivot(_head, "EyeLeft" if side < 0 else "EyeRight", Vector3(side * eye_space, eye_height, -0.121))
		eye.scale = Vector3.ONE * eye_size
		eye.rotation.z = -side * (float(settings.eye_tilt) - 50.0) * 0.0011
		_part(eye, "Sclera", _ellipsoid(Vector3.ZERO, Vector3(0.041, eye_open, 0.014)), AABB(Vector3(-0.048, -0.037, -0.020), Vector3(0.096, 0.074, 0.04)), 0.006, Color("fff4eb"), "eye")
		var iris := _ellipsoid(Vector3(0, 0, -0.013), Vector3(0.018, eye_open * 0.88, 0.006))
		iris.palette = "iris"
		iris.eye_open = eye_open
		_part(eye, "Iris", iris, AABB(Vector3(-0.024, -0.032, -0.024), Vector3(0.048, 0.064, 0.020)), 0.004, Color(settings.eye_color), "eye")
		var pupil_scale := lerpf(0.8, 1.16, float(settings.pupil_size) / 100.0)
		_part(eye, "Pupil", _ellipsoid(Vector3(0, 0.001, -0.019), Vector3(0.007 * pupil_scale, eye_open * 0.66 * pupil_scale, 0.004)), AABB(Vector3(-0.012, -0.030, -0.025), Vector3(0.024, 0.060, 0.012)), 0.004, Color("172433"), "eye")
		_part(eye, "Catchlight", _ellipsoid(Vector3(-0.006, 0.009, -0.023), Vector3(0.005, 0.006, 0.003)), AABB(Vector3(-0.015, -0.002, -0.030), Vector3(0.022, 0.022, 0.016)), 0.004, Color("fffdf8"), "eye")
		var lid: Array = []
		for segment in 8:
			var a := PI - float(segment) * PI / 8.0
			var b := PI - float(segment + 1) * PI / 8.0
			lid.append(_segment(Vector3(cos(a) * 0.039, sin(a) * eye_open * 0.98 + 0.001, -0.006), Vector3(cos(b) * 0.039, sin(b) * eye_open * 0.98 + 0.001, -0.006), 0.0025))
		_part(eye, "UpperLid", _union(lid), AABB(Vector3(-0.047, -0.003, -0.016), Vector3(0.094, 0.045, 0.026)), 0.002, _hair.darkened(0.45), "hair")
		var brow_height := eye_height + 0.055 + (float(settings.brow) - 50.0) * 0.0002
		var arch := lerpf(0.001, 0.012, float(settings.brow_arch) / 100.0)
		var thickness := 0.003 + float(settings.brow_density) * 0.000030
		var brow := [_segment(Vector3(side * 0.034, brow_height, -0.123), Vector3(side * 0.068, brow_height + arch, -0.120), thickness, thickness * 0.8), _segment(Vector3(side * 0.068, brow_height + arch, -0.120), Vector3(side * 0.098, brow_height + 0.002, -0.105), thickness * 0.8, 0.0018)]
		_part(_head, "Brow", _union(brow), AABB(Vector3(-0.115, brow_height - 0.012, -0.14), Vector3(0.23, 0.04, 0.055)), 0.004, _hair.darkened(0.32), "hair")
	var nose_y := lerpf(0.064, 0.082, float(settings.nose_height) / 100.0)
	var nose_depth := lerpf(0.010, 0.015, float(settings.nose_size) / 100.0)
	var nose := _ellipsoid(Vector3(0, nose_y, -0.118), Vector3(0.009 + float(settings.nose_width) * 0.00004, 0.017, nose_depth))
	_part(_head, "Nose", nose, AABB(Vector3(-0.023, 0.040, -0.142), Vector3(0.046, 0.065, 0.050)), 0.005, _skin, "skin")
	var smile := lerpf(0.001, 0.006, clampf((float(settings.smile) - 35.0) / 50.0, 0, 1))
	var mouth_width := lerpf(0.021, 0.030, float(settings.mouth_width) / 100.0)
	var lip_width := lerpf(0.0024, 0.0030, float(settings.lip_fullness) / 100.0)
	var mouth := [_segment(Vector3(-mouth_width, 0.018 + smile, -0.103), Vector3(0, 0.018, -0.108), lip_width), _segment(Vector3(0, 0.018, -0.108), Vector3(mouth_width, 0.018 + smile, -0.103), lip_width)]
	var lip_color := _skin.lerp(Color(settings.lip_color).darkened(0.15), lerpf(0.55, 0.95, float(settings.lip_tint) / 100.0))
	_part(_head, "SoftSmile", _union(mouth), AABB(Vector3(-0.045, 0.009, -0.12), Vector3(0.09, 0.026, 0.035)), 0.002, lip_color, "skin")
	_build_hair(wardrobe)

func _build_hair(wardrobe: Dictionary) -> void:
	var hatted := wardrobe.has("hat")
	var cut := int(settings.bangs)
	var volume := lerpf(0.95, 1.06, float(settings.hair_volume) / 100.0)
	var crown := _ellipsoid(Vector3(0, 0.235, 0.025), Vector3(0.151 * volume, 0.133, 0.145))
	var cap := {"op": "difference", "children": [crown, _ellipsoid(Vector3(0, 0.205, -0.054), Vector3(0.139, 0.115, 0.131))]}
	if hatted: cap = {"op": "intersection", "children": [cap, {"op": "plane", "height": 0.29}]}
	_part(_head, "HairCrown", cap, AABB(Vector3(-0.18, 0.095, -0.145), Vector3(0.36, 0.29, 0.34)), 0.015, _hair, "hair")
	var locks: Array = []
	# Individual swept, narrowing locks instead of a single scalloped fringe.
	for i in 5:
		var x := (float(i) - 2.0) * 0.048
		var sweep := -0.30 if cut == 0 else 0.18 if cut == 1 else sin(float(i) * 1.7) * 0.18
		var length := 0.085 + 0.020 * sin(float(i) * 1.6 + float(cut))
		var lock := _loft([Vector4(-length, 0.002, 0.004, -0.005), Vector4(-length * 0.55, 0.024, 0.021, 0), Vector4(0, 0.035, 0.031, 0.01), Vector4(0.06, 0.015, 0.023, 0.027)])
		lock.offset = Vector3(x, 0.29, -0.115)
		lock.rotation_z = sweep
		locks.append(lock)
	for i in 3:
		locks.append(_ellipsoid(Vector3(-0.080 + float(i) * 0.08, 0.334 + sin(float(i)) * 0.011, 0.016), Vector3(0.073, 0.038, 0.091)))
	for side in [-1.0, 1.0]:
		locks.append(_segment(Vector3(side * 0.125, 0.245, 0.018), Vector3(side * 0.151, 0.080 if _male else 0.016, -0.010), 0.033, 0.005))
	var back_length := lerpf(0.12, 0.53, float(settings.hair_length) / 100.0) if not _male else lerpf(0.06, 0.21, float(settings.hair_length) / 100.0)
	if cut == 2 and not _male: back_length = 0.16
	var clear_pack := wardrobe.has("backpack") and back_length > 0.34
	for i in 6:
		var x := (float(i) - 2.5) * 0.046
		var root := Vector3(x, 0.24, 0.11 - absf(x) * 0.15)
		var tip := Vector3(x * 1.08, 0.20 - back_length - 0.02 * cos(float(i)), (0.38 if clear_pack else 0.26) + 0.02 * sin(float(i)))
		if clear_pack:
			var bend := Vector3(x * 1.04, 0.025, 0.275)
			locks.append(_segment(root, bend, 0.042, 0.030))
			locks.append(_segment(bend, tip, 0.030, 0.008))
		else:
			locks.append(_segment(root, tip, 0.042, 0.008))
	var lock_field := _union(locks)
	if hatted: lock_field = {"op":"intersection", "children":[lock_field, {"op":"plane", "height":0.291}]}
	_part(_head, "LayeredHairLocks", lock_field, AABB(Vector3(-0.20, -0.40, -0.18), Vector3(0.40, 0.82, 0.64 if clear_pack else 0.50)), 0.014, _hair, "hair")

func _build_leg(side: float) -> void:
	var width := _build_width * lerpf(0.96, 1.05, float(settings.hip_size) / 100.0)
	var hip := _pivot(_hips, "LeftHip" if side < 0 else "RightHip", Vector3(side * (0.086 if _male else 0.082) * _hip_width, 0, 0))
	var thigh_width := 0.086 if _male else 0.080
	var thigh := _loft([Vector4(-0.405, 0.061 * width, 0.067, -0.013), Vector4(-0.30, 0.068 * width, 0.075, -0.009), Vector4(-0.12, thigh_width * width, 0.095, 0), Vector4(0.045, (thigh_width - 0.003) * width, 0.100, 0)])
	thigh = {"op":"intersection", "children":[thigh, {"op":"plane", "height":-0.025}]}
	_part(hip, "ThighCloth", thigh, AABB(Vector3(-0.13, -0.43, -0.13), Vector3(0.26, 0.51, 0.27)), 0.024, _pants, "cloth")
	var trouser_style := str(settings.wardrobe.get("pants", ""))
	if trouser_style == "cargo":
		_part(hip, "CargoSidePocket", _box(Vector3(side * 0.083 * width, -0.185, 0), Vector3(0.028, 0.128, 0.118), 0.012),
			AABB(Vector3(-0.135, -0.27, -0.08), Vector3(0.27, 0.17, 0.16)), 0.014, _pants.lightened(0.06), "cloth")
	var knee := _pivot(hip, "Knee", Vector3(0, -0.39, -0.01))
	var shin := _loft([Vector4(-0.40, 0.049 * width, 0.057, 0.009), Vector4(-0.30, 0.057 * width, 0.064, 0.02), Vector4(-0.18, 0.066 * width, 0.076, 0.026), Vector4(-0.06, 0.061 * width, 0.068, 0.007), Vector4(0.04, 0.065 * width, 0.068, 0)])
	shin = {"op":"smooth_union", "smoothness":0.012, "children":[shin, _ellipsoid(Vector3.ZERO, Vector3(0.065 * width, 0.070, 0.069))]}
	_part(knee, "CalfCloth", shin, AABB(Vector3(-0.10, -0.42, -0.09), Vector3(0.20, 0.51, 0.22)), 0.021, _pants, "cloth")
	if trouser_style == "jogger":
		_part(knee, "TrouserCuff", _box(Vector3(0, -0.383, 0.01), Vector3(0.106 * width, 0.042, 0.122), 0.016),
			AABB(Vector3(-0.08, -0.42, -0.07), Vector3(0.16, 0.08, 0.16)), 0.012, _pants.darkened(0.12), "cloth")
	var low_shoe := not str(settings.wardrobe.get("shoes", "")).is_empty()
	if low_shoe:
		_part(knee, "Ankle", _ellipsoid(Vector3(0, -0.398, 0.004), Vector3(0.044, 0.055, 0.047)),
			AABB(Vector3(-0.06, -0.47, -0.06), Vector3(0.12, 0.14, 0.13)), 0.015, _skin, "skin")
	var boot := _loft([Vector4(-0.51, 0.055, 0.115, -0.033), Vector4(-0.47, 0.060, 0.119, -0.037), Vector4(-0.44 if low_shoe else -0.42, 0.053, 0.087, -0.008), Vector4(-0.425 if low_shoe else -0.34, 0.053, 0.063, 0.006)])
	_part(knee, "ShoeUpper", boot, AABB(Vector3(-0.075, -0.53, -0.175), Vector3(0.15, 0.22, 0.27)), 0.016, _shoes, "leather")
	if low_shoe:
		var shoe_rim := {"op":"torus", "offset":Vector3(0, -0.423, 0.006), "major_radius":0.052, "minor_radius":0.004, "scale":Vector3(1, 1, 1.18)}
		_part(knee, "ShoeOpeningTrim", shoe_rim, AABB(Vector3(-0.065, -0.435, -0.065), Vector3(0.13, 0.025, 0.145)), 0.005, _shoes.darkened(0.25), "leather")
	var sole := _part(knee, "Sole", _box(Vector3(0, -0.518, -0.035), Vector3(0.124, 0.026, 0.25), 0.012), AABB(Vector3(-0.08, -0.54, -0.18), Vector3(0.16, 0.05, 0.29)), 0.010, _shoes.darkened(0.36), "leather")
	_soles.append(sole)
	_legs.append(hip)
	_knees.append(knee)

func _build_arm(side: float) -> void:
	var shoulder := _pivot(_body, "LeftShoulder" if side < 0 else "RightShoulder", Vector3(side * (0.207 if _male else 0.183) * _build_width, 1.405, 0))
	shoulder.rotation.z = side * 0.075
	var upper := _loft([Vector4(-0.29, 0.059, 0.063, 0), Vector4(-0.17, 0.067 * _build_width, 0.070, 0), Vector4(-0.04, 0.074 * _build_width, 0.078, 0), Vector4(0.030, 0.066, 0.067, 0), Vector4(0.063, 0.027, 0.038, 0)])
	_part(shoulder, "UpperSleeve", upper, AABB(Vector3(-0.105, -0.32, -0.10), Vector3(0.21, 0.40, 0.20)), 0.022, _cloth, "cloth")
	var elbow := _pivot(shoulder, "Elbow", Vector3(0, -0.285, 0))
	var lower := _loft([Vector4(-0.25, 0.042, 0.047, 0), Vector4(-0.18, 0.052, 0.058, 0), Vector4(-0.07, 0.062, 0.064, -0.003), Vector4(0.035, 0.061, 0.062, 0)])
	lower = {"op":"smooth_union", "smoothness":0.010, "children":[lower, _ellipsoid(Vector3.ZERO, Vector3(0.061, 0.063, 0.063))]}
	_part(elbow, "ForearmSleeve", lower, AABB(Vector3(-0.08, -0.28, -0.09), Vector3(0.16, 0.37, 0.18)), 0.019, _cloth, "cloth")
	_part(elbow, "Cuff", _box(Vector3(0, -0.246, 0), Vector3(0.090, 0.040, 0.10), 0.018), AABB(Vector3(-0.06, -0.275, -0.065), Vector3(0.12, 0.06, 0.13)), 0.011, _trim, "cloth")
	var hand := _pivot(elbow, "Hand", Vector3(0, -0.27, 0))
	var fingers: Array = [_ellipsoid(Vector3(0, -0.042, 0), Vector3(0.039, 0.048, 0.024))]
	for i in 4:
		var x := (float(i) - 1.5) * 0.016
		fingers.append(_segment(Vector3(x, -0.071, -0.001), Vector3(x, -0.12 + absf(float(i) - 1.3) * 0.009, -0.009), 0.008, 0.006))
	fingers.append(_segment(Vector3(-side * 0.034, -0.029, -0.001), Vector3(-side * 0.052, -0.071, -0.012), 0.012, 0.008))
	_part(hand, "PalmAndFingers", {"op": "smooth_union", "smoothness": 0.007, "children": fingers}, AABB(Vector3(-0.07, -0.14, -0.042), Vector3(0.14, 0.15, 0.084)), 0.008, _skin, "skin")
	_arms.append(shoulder)
	_elbows.append(elbow)

func _build_accessories(wardrobe: Dictionary) -> void:
	var hat := Wardrobe.item("hat", str(wardrobe.get("hat", "")))
	if not hat.is_empty():
		var hat_id := str(hat[0])
		var crown := _ellipsoid(Vector3(0, 0.326, 0.022), Vector3(0.17, 0.095, 0.16))
		if hat_id.begins_with("pine_"):
			crown = _loft([Vector4(0.286, 0.245, 0.225, 0.015), Vector4(0.31, 0.22, 0.202, 0.015), Vector4(0.39, 0.10, 0.092, 0.015), Vector4(0.435, 0.008, 0.008, 0.015)])
		_part(_head, "HatCrown", crown, AABB(Vector3(-0.27, 0.22, -0.24), Vector3(0.54, 0.24, 0.51)), 0.018, hat[2], "cloth")
		if hat_id == "navy_cap":
			var bill := _box(Vector3(0, 0.29, -0.16), Vector3(0.28, 0.022, 0.19), 0.010)
			_part(_head, "CapBill", bill, AABB(Vector3(-0.16, 0.27, -0.27), Vector3(0.32, 0.045, 0.23)), 0.012, hat[3], "cloth")
		elif hat_id == "field_hat":
			_part(_head, "HatBrim", {"op": "cylinder", "offset": Vector3(0, 0.292, 0.01), "radius": 0.22, "half_height": 0.012}, AABB(Vector3(-0.24, 0.271, -0.23), Vector3(0.48, 0.042, 0.48)), 0.012, hat[3], "cloth")
	var glasses := Wardrobe.item("glasses", str(wardrobe.get("glasses", "")))
	if not glasses.is_empty():
		var shapes: Array = []
		var spacing := lerpf(0.055, 0.069, float(settings.eye_space) / 100.0)
		var eye_height := 0.130 + (float(settings.eye_height) - 50.0) * 0.00018
		var eye_size := 1.12 * lerpf(0.89, 1.10, float(settings.eye_size) / 100.0)
		var eye_open := (0.026 if _male else 0.029) * lerpf(0.88, 1.12, float(settings.eyelid_open) / 100.0)
		for side in [-1.0, 1.0]:
			var eye: Node3D = _head.get_node("EyeLeft" if side < 0 else "EyeRight")
			var frame := {"op": "torus", "offset": Vector3(0, 0, -0.031), "major_radius": 0.045, "minor_radius": 0.004, "rotation_x": PI * 0.5, "scale": Vector3(1.1, 1, maxf(0.80, eye_open / 0.039))}
			_part(eye, "GlassesRim", frame, AABB(Vector3(-0.06, -0.06, -0.045), Vector3(0.12, 0.12, 0.03)), 0.005, glasses[2], "metal")
			shapes.append(_segment(Vector3(side * (spacing + 0.048 * eye_size), eye_height + 0.008, -0.150), Vector3(side * 0.149, eye_height + 0.013, 0), 0.0035))
		var bridge_half := maxf(0.004, spacing - 0.047 * eye_size)
		shapes.append(_segment(Vector3(-bridge_half, eye_height + 0.004, -0.155), Vector3(bridge_half, eye_height + 0.004, -0.155), 0.004))
		_part(_head, "GlassesFrame", _union(shapes), AABB(Vector3(-0.17, 0.10, -0.18), Vector3(0.34, 0.07, 0.20)), 0.005, glasses[2], "metal")
	var pack := Wardrobe.item("backpack", str(wardrobe.get("backpack", "")))
	if not pack.is_empty():
		_part(_body, "Backpack", _box(Vector3(0, 1.21, 0.185), Vector3(0.27, 0.35, 0.16), 0.048), AABB(Vector3(-0.16, 1.0, 0.07), Vector3(0.32, 0.43, 0.24)), 0.024, pack[2], "cloth")
		var straps: Array = []
		for side in [-1.0, 1.0]: straps.append(_segment(Vector3(side * 0.145, 1.435, 0.04), Vector3(side * 0.145, 1.10, -0.10), 0.017))
		_part(_body, "BackpackStraps", _union(straps), AABB(Vector3(-0.18, 1.07, -0.13), Vector3(0.36, 0.40, 0.20)), 0.014, pack[3], "leather")

func animate(delta: float, speed := 0.0, grounded := true, vertical_speed := 0.0) -> void:
	if not is_instance_valid(_body): return
	_breath += delta
	var moving := speed > 0.1 and grounded
	_stride = lerpf(_stride, clampf(speed / 6.0, 0.0, 1.0) if moving else 0.0, 1.0 - exp(-10.0 * delta))
	if moving: _phase += delta * lerpf(5.5, 10.5, clampf(speed / 7.0, 0, 1))
	var stride := lerpf(0.32, 0.64, clampf(speed / 7.0, 0, 1)) * _stride
	for i in 2:
		var phase := _phase + float(i) * PI
		_legs[i].rotation.x = sin(phase) * stride
		_knees[i].rotation.x = maxf(0.0, -sin(phase)) * stride * 1.1
		_arms[i].rotation.x = -sin(phase) * stride * 0.68
		_elbows[i].rotation.x = -0.12 - stride * 0.30 - maxf(0.0, sin(phase)) * stride * 0.35
		if not grounded:
			_legs[i].rotation.x = -0.14 if i == 0 else 0.19
			_knees[i].rotation.x = 0.30
	var hip_height := 0.94
	if grounded:
		# Follow the lowest supporting sole. The idle pose and running pose now
		# share a ground contact instead of lifting both shoes on every stride.
		hip_height = clampf(0.020 - _lowest_sole(), 0.80, 0.97)
	_body.position.y = hip_height - 0.94 + sin(_breath * 1.8) * 0.002 * (1.0 - _stride)
	_hips.position.y = hip_height
	_body.rotation.x = -0.035 * _stride + clampf(vertical_speed * 0.0015, -0.025, 0.025)

func _lowest_sole() -> float:
	var lowest := INF
	for i in _soles.size():
		var bounds := _soles[i].mesh.get_aabb()
		var limb := _legs[i].transform * _knees[i].transform
		for corner in 8:
			lowest = minf(lowest, (limb * bounds.get_endpoint(corner)).y)
	return lowest

func _part(parent: Node3D, part_name: String, field: Dictionary, bounds: AABB, step: float, color: Color, material_kind: String) -> MeshInstance3D:
	# Only palettes that mix authored colours need colour baked into vertices.
	# Other parts can share their geometry across all colour choices.
	var panel := str(field.get("palette", "")) == "jacket"
	var panel_tint: Color = field.get("accent_color", Color.WHITE)
	var garment := field.has("garment_trim")
	var hem_tint: Color = field.get("garment_trim", Color.WHITE)
	field.erase("garment_trim")
	if panel:
		field.erase("palette")
		field.erase("accent_color")
	var bake_color: bool = str(field.get("palette", "")) == "portrait_skin"
	field.color = color if bake_color else Color.WHITE
	var signature := hash([field, bounds, step])
	if not _meshes.has(signature):
		if _meshes.size() >= CACHE_LIMIT: _meshes.clear()
		_meshes[signature] = Mesher.build_mesh(field, bounds, step)
	var instance := MeshInstance3D.new()
	instance.name = part_name
	instance.mesh = _meshes[signature]
	var sheen := float(settings.hair_sheen) if material_kind == "hair" else float(settings.iris_gloss) if material_kind == "eye" else 50.0
	instance.material_override = _material(material_kind, sheen, Color.WHITE if bake_color else color, panel, panel_tint, garment, hem_tint)
	parent.add_child(instance)
	return instance

static func _material(kind: String, sheen := 50.0, tint := Color.WHITE, panel := false, panel_tint := Color.WHITE, garment := false, hem_tint := Color.WHITE) -> ShaderMaterial:
	var key := "%s:%d:%s:%s:%s:%s:%s" % [kind, roundi(sheen), tint.to_html(), str(panel), panel_tint.to_html(), str(garment), hem_tint.to_html()]
	if _materials.has(key): return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("jacket_panel", panel)
	material.set_shader_parameter("panel_tint", panel_tint)
	material.set_shader_parameter("garment_hem", garment)
	material.set_shader_parameter("hem_tint", hem_tint)
	material.set_shader_parameter("face_softness", 1.0 if kind == "skin" else 0.0)
	material.set_shader_parameter("shadow_tint", Color("d6b7c2") if kind == "skin" else Color("a7a3ca"))
	material.set_shader_parameter("graphic_highlight", lerpf(0.02, 0.08, sheen / 100.0) if kind in ["hair", "eye", "metal"] else 0.0)
	_materials[key] = material
	return material

static func _pivot(parent: Node3D, title: String, origin: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = title
	pivot.position = origin
	parent.add_child(pivot)
	return pivot

static func _front_of_torso(sections: Array, x: float, y: float) -> Vector3:
	var section := Mesher._loft_section(sections, y)
	var z := section.w - section.z * sqrt(maxf(0.0, 1.0 - pow(x / section.y, 2.0))) - 0.004
	return Vector3(x, y, z)

static func _ellipsoid(origin: Vector3, radii: Vector3) -> Dictionary:
	return {"op":"ellipsoid", "offset":origin, "radii":radii}

static func _box(origin: Vector3, extent: Vector3, rounding: float) -> Dictionary:
	return {"op":"rounded_box", "offset":origin, "size":extent, "rounding":rounding}

static func _segment(a: Vector3, b: Vector3, radius: float, tip := -1.0) -> Dictionary:
	return {"op":"segment", "start":a, "end":b, "radius":radius, "tip_radius":radius if tip < 0.0 else tip}

static func _loft(sections: Array) -> Dictionary:
	return {"op":"loft", "sections":sections}

static func _union(children: Array) -> Dictionary:
	return {"op":"union", "children":children}
