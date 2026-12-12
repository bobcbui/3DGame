extends Node3D
## Shared, model-file-free character recipe. All surfaces are sampled SDFs.
## Coordinates use metres, with the soles at zero and the face toward -Z.

const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const TOON := preload("res://games/sdf/sdf_avatar_toon.gdshader")
const HairRecipe := preload("res://games/sdf/sdf_hair_recipe.gd")
const FaceRecipe := preload("res://games/sdf/sdf_face_recipe.gd")
const TopSkin := preload("res://games/sdf/sdf_top_skin.gd")
const CACHE_LIMIT := 192
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}

var settings: Dictionary
var _body: Node3D
var _head: Node3D
var _hips: Node3D
var _top: MeshInstance3D
var _top_rig: TopSkin
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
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
	_ankles.clear()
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
	_top_rig = TopSkin.new()
	_top_rig.name = "TopSkeleton"
	_body.add_child(_top_rig)
	_top_rig.attach(_top, _arms, _elbows)
	_build_accessories(wardrobe)

func _build_torso(wardrobe: Dictionary) -> void:
	var w := _build_width
	var shoulder := (0.197 if _male else 0.176) * w
	var waist_width := 0.144 if _male else 0.123
	var hip_width := 0.167 if _male else 0.157
	var chest_width := 0.192 if _male else 0.177
	var chest := lerpf(0.132, 0.157, float(settings.chest_size) / 100.0) if not _male else 0.142
	var top_id := str(wardrobe.get("top", ""))
	var jacket := top_id == "mint_jacket"
	var hips := hip_width * w * _hip_width
	var torso := _loft([
		Vector4(0.904, hips * 0.95, 0.117, 0),
		Vector4(0.938, hips, 0.125, 0),
		Vector4(1.00, hips * 0.94, 0.120, 0),
		Vector4(1.13, waist_width * w, 0.111, 0),
		Vector4(1.29, chest_width * w, chest * w, -0.008),
		Vector4(1.37, shoulder, 0.126 * w, 0),
		Vector4(1.42, shoulder * 0.89, 0.112 * w, 0.006),
		Vector4(1.46, shoulder * 0.72, 0.092 * w, 0.008),
		Vector4(1.49, 0.069, 0.069, 0.008),
	])
	torso.fold_strength = 0.005
	var top_fields: Array = [torso]
	for side in [-1.0, 1.0]:
		var sleeve := _sleeve_field(top_id)
		sleeve.offset = _shoulder_origin(side)
		sleeve.rotation_z = side * TopSkin.SPLAY
		top_fields.append(sleeve)
	var top_field := {"op":"smooth_union", "smoothness":0.036, "children":top_fields,
		"garment_trim":_cloth.darkened(0.24)}
	if jacket:
		top_field.palette = "jacket"
		top_field.accent_color = _trim
		top_field.colourway = 2 if Profile.fit_style(settings) == 1 else 1
	_top = _part(_body, "TailoredTop", top_field, AABB(Vector3(-0.44, 0.82, -0.20), Vector3(0.88, 0.70, 0.40)), 0.006, _cloth, "top")
	_part(_body, "Neck", _ellipsoid(Vector3(0, 1.51, 0.012), Vector3(0.049, 0.075, 0.049)),
		AABB(Vector3(-0.07, 1.42, -0.06), Vector3(0.14, 0.17, 0.15)), 0.006, _skin, "skin")
	var collar := {"op": "torus", "offset": Vector3(0, 1.475, 0.008), "major_radius": 0.069, "minor_radius": 0.012, "scale": Vector3(1, 1, 0.9)}
	if jacket:
		collar = {"op":"difference", "children":[{"op":"cylinder", "offset":Vector3(0,1.49,0.008), "radius":0.073,"half_height":0.028}, {"op":"cylinder","offset":Vector3(0,1.49,0.008),"radius":0.058,"half_height":0.04}]}
	_part(_body, "Collar", collar, AABB(Vector3(-0.11, 1.45, -0.09), Vector3(0.22, 0.085, 0.20)), 0.003, _cloth.darkened(0.16) if jacket else _trim, "cloth")
	if jacket:
		var stripe := {"op":"torus", "offset":Vector3(0,1.498,0.008),"major_radius":0.073,"minor_radius":0.0025}
		_part(_body,"CollarStripe",stripe,AABB(Vector3(-0.08,1.493,-0.072),Vector3(0.16,0.012,0.16)),0.002,_trim,"cloth")
	# Follow the changing front surface instead of laying a floating straight zipper.
	var seam: Array = []
	var last := _front_of_torso(torso.sections, 0.0, 0.914)
	for i in 20:
		var next := _front_of_torso(torso.sections, 0.0, lerpf(0.914, 1.486, float(i + 1) / 20.0))
		seam.append(_segment(last, next, 0.003))
		last = next
	_part(_body, "FrontFastening", _union(seam), AABB(Vector3(-0.012, 0.906, -0.21), Vector3(0.024, 0.588, 0.16)), 0.0025, Color("967451"), "metal")
	var pull_position := _front_of_torso(torso.sections, 0.0, 1.455) + Vector3(0, 0, -0.004)
	var pull := {"op":"torus", "offset":pull_position,"major_radius":0.007,"minor_radius":0.002,"rotation_x":PI*0.5}
	_part(_body,"ZipperPull",pull,AABB(pull_position-Vector3(0.013,0.013,0.0065),Vector3(0.026,0.026,0.013)),0.0015,Color("b89558"),"metal")
	var pockets: Array = []
	for side in [-1.0, 1.0]:
		for section in 3:
			var t0 := float(section) / 3.0
			var t1 := float(section + 1) / 3.0
			var a := _front_of_torso(torso.sections, side * lerpf(0.06, waist_width * 0.83, t0), lerpf(1.015, 1.095, t0))
			var b := _front_of_torso(torso.sections, side * lerpf(0.06, waist_width * 0.83, t1), lerpf(1.015, 1.095, t1))
			pockets.append(_segment(a, b, 0.0055))
	_part(_body, "PocketWelts", _union(pockets), AABB(Vector3(-0.16, 1.0, -0.15), Vector3(0.32, 0.11, 0.13)), 0.003, _cloth.darkened(0.18) if jacket else _trim.darkened(0.1), "cloth")
	var hip := _ellipsoid(Vector3(0, 0.005, 0), Vector3((hip_width + 0.001) * w * _hip_width, 0.13, 0.124))
	hip = {"op":"intersection", "children":[hip, {"op":"plane", "height":-0.025}]}
	_part(_hips, "TrousersHip", hip, AABB(Vector3(-0.27, -0.15, -0.17), Vector3(0.54, 0.31, 0.34)), 0.025, _pants, "cloth")

func _shoulder_origin(side: float) -> Vector3:
	return Vector3(side * (0.213 if _male else 0.196) * _build_width, 1.391, 0)

func _sleeve_field(top_id: String) -> Dictionary:
	var sleeve_width := lerpf(0.94, 1.08, float(settings.body_build) / 100.0)
	if top_id == "cream_knit": sleeve_width *= 0.87
	if top_id == "night_jacket": sleeve_width *= 1.06
	var sleeve := _loft([
		Vector4(TopSkin.CLOSED_WRIST, 0.037, 0.039, -0.002),
		Vector4(-0.525, 0.039, 0.043, -0.002),
		Vector4(-0.494, 0.050, 0.054, 0.005),
		Vector4(-0.466, 0.054, 0.060, 0.008),
		Vector4(-0.433, 0.049, 0.053, 0.000),
		Vector4(-0.381, 0.061, 0.066, 0.005),
		Vector4(-0.333, 0.058, 0.062, 0.001),
		Vector4(-0.287, 0.059, 0.063, -0.002),
		Vector4(-0.242, 0.064, 0.068, 0.003),
		Vector4(-0.178, 0.065, 0.071, 0.003),
		Vector4(-0.092, 0.070, 0.075, 0.003),
		Vector4(-0.023, 0.067, 0.072, 0.001),
		Vector4(0.025, 0.047, 0.055, 0),
		Vector4(0.047, 0.011, 0.019, 0),
	])
	for i in sleeve.sections.size():
		var section: Vector4 = sleeve.sections[i]
		section.y *= sleeve_width
		section.z *= sleeve_width
		sleeve.sections[i] = section
	return sleeve

func _build_head(wardrobe: Dictionary) -> void:
	_head = _pivot(_body, "Head", Vector3(0, 1.574 if _male else 1.567, 0.005))
	# Match the lobby's anime head/body ratio, measured at equal standing height.
	_head.scale = Vector3(0.86 * lerpf(0.93, 1.07, float(settings.face_width) / 100.0), 0.70 * lerpf(0.94, 1.06, float(settings.face_length) / 100.0), 0.82)
	var jaw := lerpf(0.075, 0.095, float(settings.jaw) / 100.0)
	var chin := lerpf(0.047, 0.060, float(settings.chin) / 100.0)
	var cheek := lerpf(0.130, 0.143, float(settings.cheek_fullness) / 100.0)
	var head_shape := _loft([
		Vector4(-0.072, 0.012, 0.018, -0.041), Vector4(-0.058, chin * 0.76, 0.036, -0.025),
		Vector4(-0.032, chin * 1.24, 0.064, -0.010), Vector4(0.005, jaw * 1.05, 0.094, 0.006),
		Vector4(0.060, cheek * 0.95, 0.118, 0.002), Vector4(0.11, cheek, 0.128, 0),
		Vector4(0.16, 0.143, 0.132, 0), Vector4(0.24, 0.141, 0.13, 0.007),
		Vector4(0.305, 0.107, 0.105, 0.010), Vector4(0.345, 0.025, 0.035, 0.012),
	])
	for i in head_shape.sections.size():
		var section: Vector4 = head_shape.sections[i]
		section.y *= lerpf(1.0,0.90,smoothstep(0.13,-0.02,section.x))
		section.x = FaceRecipe.lower_face_height(section.x,_male)
		head_shape.sections[i] = section
	var ears: Array = [head_shape]
	var nose_y := lerpf(0.064, 0.082, float(settings.nose_height) / 100.0)
	var nose_depth := lerpf(0.007, 0.011, float(settings.nose_size) / 100.0)
	ears.append(_ellipsoid(Vector3(0, FaceRecipe.lower_face_height(nose_y + 0.007,_male), -0.120), Vector3(0.0055 + float(settings.nose_width) * 0.00003, 0.018, nose_depth + 0.002)))
	for side in [-1.0, 1.0]: ears.append(_ellipsoid(Vector3(side * 0.136, FaceRecipe.lower_face_height(0.112,_male), 0.0), Vector3(0.012, 0.026, 0.014)))
	var face_field := {"op": "smooth_union", "smoothness": 0.012, "children": ears, "palette":"portrait_skin", "blush":float(settings.blush) / 100.0, "freckles":float(settings.freckles) / 100.0}
	var eye_space := lerpf(0.055, 0.069, float(settings.eye_space) / 100.0)
	var eye_size := 1.12 * lerpf(0.89, 1.10, float(settings.eye_size) / 100.0)
	var eye_height := 0.130 + (float(settings.eye_height) - 50.0) * 0.00018
	var eye_open := (0.024 if _male else 0.0305) * lerpf(0.88, 1.12, float(settings.eyelid_open) / 100.0)
	var lower_ratio := 0.66 if _male else 0.88
	var lens := FaceRecipe.eye_lens(eye_open,0.041,0.007,lower_ratio)
	var sockets: Array = []
	for side in [-1.0,1.0]:
		var socket := FaceRecipe.eye_lens(eye_open*1.10*eye_size,0.043*eye_size,0.023*eye_size,lower_ratio)
		socket.offset = Vector3(side*eye_space,eye_height,-0.115)
		socket.rotation_z = side * (0.055 + (float(settings.eye_tilt)-50.0)*0.0011) if _male else -side * (float(settings.eye_tilt)-50.0)*0.0011
		sockets.append(socket)
	face_field = {"op":"difference","children":[face_field,_union(sockets)],"palette":"portrait_skin","blush":float(settings.blush)/100.0,"freckles":float(settings.freckles)/100.0,"cheek_height":FaceRecipe.lower_face_height(0.080,_male)}
	_part(_head,"FaceAndEars",face_field,AABB(Vector3(-0.18,-0.08,-0.155),Vector3(0.36,0.45,0.32)),0.004,_skin,"skin")
	for side in [-1.0,1.0]:
		var ear_height := FaceRecipe.lower_face_height(0.112,_male)
		var ear_bounds := AABB(Vector3(side*0.139-0.023,ear_height-0.035,-0.022),Vector3(0.046,0.070,0.044))
		_part(_head,"EarPinna",FaceRecipe.ear(side,ear_height),ear_bounds,0.001,_skin,"skin")
		_part(_head,"EarInnerRidge",FaceRecipe.ear_ridge(side,ear_height),ear_bounds,0.001,_skin.lerp(Color(settings.lip_color),0.08),"skin")
	for side in [-1.0, 1.0]:
		var eye := _pivot(_head, "EyeLeft" if side < 0 else "EyeRight", Vector3(side * eye_space, eye_height, -0.111))
		eye.scale = Vector3.ONE * eye_size
		eye.rotation.z = side * (0.055 + (float(settings.eye_tilt) - 50.0) * 0.0011) if _male else -side * (float(settings.eye_tilt) - 50.0) * 0.0011
		_part(eye, "Sclera", lens, AABB(Vector3(-0.048, -0.044, -0.012), Vector3(0.096, 0.088, 0.024)), 0.002, Color("fff4eb"), "eye")
		var iris_width := 0.015 if _male else 0.022
		var iris := _ellipsoid(Vector3(0, 0, -0.006), Vector3(iris_width, eye_open * 0.88, 0.003))
		iris = {"op":"intersection","children":[iris,FaceRecipe.eye_lens(eye_open,0.041,0.018,lower_ratio)]}
		iris.palette = "iris"
		iris.eye_open = eye_open
		iris.iris_width = iris_width
		_part(eye, "Iris", iris, AABB(Vector3(-0.026, -0.040, -0.014), Vector3(0.052, 0.080, 0.016)), 0.002, Color(settings.eye_color), "eye")
		var pupil_scale := lerpf(0.8, 1.16, float(settings.pupil_size) / 100.0)
		_part(eye, "Pupil", _ellipsoid(Vector3(0, 0.002, -0.010), Vector3(0.008 * pupil_scale, eye_open * 0.43 * pupil_scale, 0.002)), AABB(Vector3(-0.013, -0.022, -0.015), Vector3(0.026, 0.044, 0.012)), 0.0015, Color("172433"), "eye")
		_part(eye, "Catchlight", _ellipsoid(Vector3(-0.006, 0.009, -0.012), Vector3(0.005, 0.006, 0.0015)), AABB(Vector3(-0.015, -0.002, -0.018), Vector3(0.022, 0.022, 0.012)), 0.0015, Color("fffdf8"), "eye")
		_part(eye, "LowerIrisLight", _ellipsoid(Vector3(0.006, -eye_open * 0.35, -0.0095), Vector3(0.003, 0.003, 0.001)), AABB(Vector3(0, -eye_open * 0.35 - 0.005, -0.015), Vector3(0.012, 0.011, 0.008)), 0.0015, Color(settings.eye_color).lightened(0.55), "eye")
		var lid := FaceRecipe.lid_path(lens,true,0.0023)
		_part(eye, "UpperLid", _union(lid), AABB(Vector3(-0.047, -0.003, -0.016), Vector3(0.094, 0.045, 0.026)), 0.0008, _hair.darkened(0.55), "hair")
		var lower_lid := FaceRecipe.lid_path(lens,false,0.0014,-0.004)
		_part(eye,"LowerLid",_union(lower_lid),AABB(Vector3(-0.047,-0.043,-0.012),Vector3(0.094,0.05,0.022)),0.0008,_skin.lerp(Color(settings.lip_color),0.12),"skin")
		if not _male:
			var lashes: Array = []
			for i in 2:
				var x: float = side*(0.034-float(i)*0.004)
				var y := Mesher.eye_profile(lens,x).x
				lashes.append(_segment(Vector3(x,y,-0.006), Vector3(side * (0.047 - float(i) * 0.005),y+0.008,-0.009),0.0017,0.0006))
			_part(eye,"OuterLashes",_union(lashes),AABB(Vector3(-0.052,0.005,-0.015),Vector3(0.104,0.031,0.015)),0.0008,_hair.darkened(0.6),"hair")
		var brow_height := eye_height + 0.055 + (float(settings.brow) - 50.0) * 0.0002
		var arch := lerpf(0.001, 0.012, float(settings.brow_arch) / 100.0)
		var thickness := 0.0015 + float(settings.brow_density) * 0.000018
		var brow: Array = []
		for i in 4:
			var t0 := float(i)/4.0
			var t1 := float(i+1)/4.0
			var a := Vector3(side*lerpf(0.034,0.098,t0),brow_height+sin(t0*PI)*arch,-0.123+t0*t0*0.018)
			var b := Vector3(side*lerpf(0.034,0.098,t1),brow_height+sin(t1*PI)*arch,-0.123+t1*t1*0.018)
			brow.append(_segment(a,b,thickness*(1.0-0.75*t0),thickness*(1.0-0.75*t1)))
		var brow_min := minf(side*0.026,side*0.105)
		_part(_head, "Brow", _union(brow), AABB(Vector3(brow_min,brow_height-0.006,-0.130),Vector3(0.079,0.026,0.030)),0.0008,_hair.darkened(0.32),"hair")
	var smile := lerpf(0.001, 0.006, clampf((float(settings.smile) - 35.0) / 50.0, 0, 1))
	var mouth_width := lerpf(0.021, 0.030, float(settings.mouth_width) / 100.0)
	var lip_width := lerpf(0.0014, 0.0021, float(settings.lip_fullness) / 100.0)
	var mouth_y := FaceRecipe.lower_face_height(0.018,_male)
	var mouth: Array = []
	for i in 12:
		var t0 := float(i)/12.0
		var t1 := float(i+1)/12.0
		var x0 := lerpf(-mouth_width,mouth_width,t0)
		var x1 := lerpf(-mouth_width,mouth_width,t1)
		var a := Vector3(x0,mouth_y+pow(x0/mouth_width,2.0)*smile,-0.108+pow(x0/mouth_width,2.0)*0.005)
		var b := Vector3(x1,mouth_y+pow(x1/mouth_width,2.0)*smile,-0.108+pow(x1/mouth_width,2.0)*0.005)
		mouth.append(_segment(a,b,lip_width*0.62,lip_width*0.62))
	var lip_color := _skin.lerp(Color(settings.lip_color).darkened(0.15), lerpf(0.55, 0.95, float(settings.lip_tint) / 100.0))
	_part(_head, "SoftSmile", _union(mouth), AABB(Vector3(-mouth_width-0.004,mouth_y-0.003,-0.112),Vector3(mouth_width*2.0+0.008,smile+0.007,0.012)),0.0008,lip_color,"skin")
	var lower_lip := _ellipsoid(Vector3(0,mouth_y-0.003,-0.107),Vector3(mouth_width*0.75,0.0026,0.003))
	_part(_head,"LowerLip",lower_lip,AABB(Vector3(-mouth_width*0.75-0.002,mouth_y-0.007,-0.111),Vector3(mouth_width*1.5+0.004,0.008,0.008)),0.0008,_skin.lerp(Color(settings.lip_color),0.28),"skin")
	_build_hair(wardrobe)

func _build_hair(wardrobe: Dictionary) -> void:
	var hatted := wardrobe.has("hat")
	var volume := lerpf(0.95, 1.06, float(settings.hair_volume) / 100.0)
	var crown := _ellipsoid(Vector3(0, 0.217, 0.022), Vector3(0.151 * volume, 0.146, 0.151))
	var cap := {"op": "difference", "children": [crown, _ellipsoid(Vector3(0, 0.209, 0.022), Vector3(0.141 * volume, 0.139, 0.141)), _ellipsoid(Vector3(0, 0.102, -0.12), Vector3(0.165, 0.149, 0.14))]}
	if hatted: cap = {"op": "intersection", "children": [cap, {"op": "plane", "height": 0.29}]}
	_part(_head, "HairCrown", cap, AABB(Vector3(-0.18, 0.06, -0.145), Vector3(0.36, 0.32, 0.34)), 0.005, _hair.darkened(0.12), "hair")
	var locks := {"op":"strand_group", "children":HairRecipe.create(_male, settings, wardrobe)}
	_part(_head, "LayeredHairLocks", locks, AABB(), 0.0025, _hair, "strand")

func _build_leg(side: float) -> void:
	var width := _build_width * lerpf(0.96, 1.05, float(settings.hip_size) / 100.0)
	var hip := _pivot(_hips, "LeftHip" if side < 0 else "RightHip", Vector3(side * (0.086 if _male else 0.082) * _hip_width, 0, 0))
	var thigh_width := 0.086 if _male else 0.080
	var thigh := _loft([Vector4(-0.405, 0.061 * width, 0.067, -0.013), Vector4(-0.30, 0.068 * width, 0.075, -0.009),
		Vector4(-0.12, thigh_width * width, 0.095, 0), Vector4(-0.027, (thigh_width - 0.009) * width, 0.089, 0),
		Vector4(0.020, 0.052 * width, 0.061, 0.006), Vector4(0.057, 0.021 * width, 0.027, 0.010)])
	_part(hip, "ThighCloth", thigh, AABB(Vector3(-0.13, -0.43, -0.13), Vector3(0.26, 0.51, 0.27)), 0.009, _pants, "cloth")
	var trouser_style := str(settings.wardrobe.get("pants", ""))
	if trouser_style == "cargo":
		_part(hip, "CargoSidePocket", _box(Vector3(side * 0.083 * width, -0.185, 0), Vector3(0.028, 0.128, 0.118), 0.012),
			AABB(Vector3(-0.135, -0.27, -0.08), Vector3(0.27, 0.17, 0.16)), 0.014, _pants.lightened(0.06), "cloth")
	var knee := _pivot(hip, "Knee", Vector3(0, -0.39, -0.01))
	var shin := _loft([Vector4(-0.40, 0.049 * width, 0.057, 0.009), Vector4(-0.30, 0.057 * width, 0.064, 0.02), Vector4(-0.18, 0.066 * width, 0.076, 0.026), Vector4(-0.06, 0.061 * width, 0.068, 0.007), Vector4(0.04, 0.065 * width, 0.068, 0)])
	shin = {"op":"smooth_union", "smoothness":0.012, "children":[shin, _ellipsoid(Vector3.ZERO, Vector3(0.065 * width, 0.070, 0.069))]}
	_part(knee, "CalfCloth", shin, AABB(Vector3(-0.10, -0.42, -0.09), Vector3(0.20, 0.51, 0.22)), 0.008, _pants, "cloth")
	if trouser_style == "jogger":
		_part(knee, "TrouserCuff", _box(Vector3(0, -0.383, 0.01), Vector3(0.106 * width, 0.042, 0.122), 0.016),
			AABB(Vector3(-0.08, -0.42, -0.07), Vector3(0.16, 0.08, 0.16)), 0.012, _pants.darkened(0.12), "cloth")
	var low_shoe := not str(settings.wardrobe.get("shoes", "")).is_empty()
	var ankle := _pivot(knee, "FootJoint", Vector3(0, -0.405, 0.004))
	var foot := _pivot(ankle, "Foot", -ankle.position)
	if low_shoe:
		_part(knee, "Ankle", _ellipsoid(Vector3(0, -0.398, 0.004), Vector3(0.044, 0.055, 0.047)),
			AABB(Vector3(-0.06, -0.47, -0.06), Vector3(0.12, 0.14, 0.13)), 0.015, _skin, "skin")
	var boot := _loft([Vector4(-0.51, 0.055, 0.115, -0.033), Vector4(-0.47, 0.060, 0.119, -0.037), Vector4(-0.44 if low_shoe else -0.42, 0.053, 0.087, -0.008), Vector4(-0.425 if low_shoe else -0.34, 0.053, 0.063, 0.006)])
	_part(foot, "ShoeUpper", boot, AABB(Vector3(-0.075, -0.53, -0.175), Vector3(0.15, 0.22, 0.27)), 0.006, _shoes, "leather")
	if low_shoe:
		var laces: Array = []
		for i in 4:
			var y := -0.434 - float(i) * 0.010
			for diagonal in [-1.0,1.0]:
				for segment in 4:
					var t0 := float(segment)/4.0
					var t1 := float(segment+1)/4.0
					var a := _front_of_torso(boot.sections,lerpf(-0.034,0.034,t0)*diagonal,y-t0*0.006)
					var b := _front_of_torso(boot.sections,lerpf(-0.034,0.034,t1)*diagonal,y-t1*0.006)
					laces.append(_segment(a,b,0.002))
		_part(foot,"CrossedLaces",_union(laces),AABB(Vector3(-0.04,-0.48,-0.16),Vector3(0.08,0.055,0.14)),0.002,_shoes.lightened(0.25),"cloth")
	if low_shoe:
		var shoe_rim := {"op":"torus", "offset":Vector3(0, -0.423, 0.006), "major_radius":0.052, "minor_radius":0.004, "scale":Vector3(1, 1, 1.18)}
		_part(foot, "ShoeOpeningTrim", shoe_rim, AABB(Vector3(-0.065, -0.435, -0.065), Vector3(0.13, 0.025, 0.145)), 0.005, _shoes.darkened(0.25), "leather")
	var sole := _part(foot, "Sole", _box(Vector3(0, -0.518, -0.035), Vector3(0.124, 0.026, 0.25), 0.012), AABB(Vector3(-0.08, -0.54, -0.18), Vector3(0.16, 0.05, 0.29)), 0.010, _shoes.darkened(0.36), "leather")
	_soles.append(sole)
	_legs.append(hip)
	_knees.append(knee)
	_ankles.append(ankle)

func _build_arm(side: float) -> void:
	var shoulder := _pivot(_body, "LeftShoulder" if side < 0 else "RightShoulder", _shoulder_origin(side))
	shoulder.rotation.z = side * 0.13
	var elbow := _pivot(shoulder, "Elbow", TopSkin.ELBOW)
	var hand := _pivot(elbow, "Hand", Vector3(0, -0.27, 0))
	var fingers: Array = [_ellipsoid(Vector3(0, -0.042, 0), Vector3(0.033, 0.045, 0.021)),
		_ellipsoid(Vector3(0, -0.002, 0), Vector3(0.025, 0.027, 0.019))]
	for i in 4:
		var x := (float(i) - 1.5) * 0.016
		fingers.append(_segment(Vector3(x, -0.071, -0.001), Vector3(x, -0.12 + absf(float(i) - 1.3) * 0.009, -0.009), 0.008, 0.006))
	fingers.append(_segment(Vector3(-side * 0.034, -0.029, -0.001), Vector3(-side * 0.052, -0.071, -0.012), 0.012, 0.008))
	_part(hand, "PalmAndFingers", {"op": "smooth_union", "smoothness": 0.007, "children": fingers}, AABB(Vector3(-0.07, -0.14, -0.042), Vector3(0.14, 0.17, 0.084)), 0.003, _skin, "skin")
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
		var eye_open := (0.024 if _male else 0.0305) * lerpf(0.88, 1.12, float(settings.eyelid_open) / 100.0)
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
	var running := smoothstep(3.8,6.6,speed) * _stride
	for i in 2:
		var phase := _phase + float(i) * PI
		var step_position := fposmod(phase / TAU, 1.0)
		var run_pose := _run_leg(step_position)
		var hip := lerpf(sin(phase) * stride, run_pose.x, running)
		var knee := lerpf(-maxf(0.0, -sin(phase)) * stride * 1.1, run_pose.y, running)
		_legs[i].rotation.x = hip
		_knees[i].rotation.x = knee
		_ankles[i].rotation.x = lerpf(clampf(-hip - knee, -0.25, 0.25) * _stride, run_pose.z, running)
		_arms[i].rotation.x = lerpf(-sin(phase) * stride * 0.85, -run_pose.x * 0.78 - 0.03, running)
		_elbows[i].rotation.x = 0.10 + running * (0.91 - run_pose.x * 0.22) + stride * 0.18
		if not grounded:
			_legs[i].rotation.x = -0.14 if i == 0 else 0.19
			_knees[i].rotation.x = -0.30
			_ankles[i].rotation.x = -0.07
	if is_instance_valid(_top_rig): _top_rig.sync_pose()
	var hip_height := 0.94
	if grounded:
		# Follow the lowest supporting sole. The idle pose and running pose now
		# share a ground contact instead of lifting both shoes on every stride.
		hip_height = clampf(0.020 - _lowest_sole(), 0.80, 0.97)
	_hips.position.y = hip_height
	_body.rotation.x = -0.035 * _stride - 0.085 * running + clampf(vertical_speed * 0.0015, -0.025, 0.025)
	# The torso leans around the hips, so the jacket stays seated on the waist.
	var hip_anchor := Vector3(0, 0.94, 0)
	var breath := sin(_breath * 1.8) * 0.002 * (1.0 - _stride)
	_body.position = Vector3(0, hip_height + breath, 0) - _body.basis * hip_anchor

static func _run_leg(step_position: float) -> Vector3:
	# The stance leg sweeps back with a nearly extended knee. In swing the
	# heel lifts first, then the thigh advances and the foot opens for landing.
	const TOE_OFF := 0.48
	const CONTACT_HIP := 0.63
	const BACK_HIP := -0.51
	const CONTACT_KNEE := -0.17
	if step_position < TOE_OFF:
		var stance := step_position / TOE_OFF
		var hip := lerpf(CONTACT_HIP, BACK_HIP, smoothstep(0.0, 1.0, stance))
		var knee := CONTACT_KNEE - 0.26 * sin(stance * PI)
		var landing := clampf(-hip - knee, -0.38, 0.32)
		var ankle := lerpf(landing, -0.32, smoothstep(0.58, 1.0, stance))
		return Vector3(hip, knee, ankle)
	var swing := (step_position - TOE_OFF) / (1.0 - TOE_OFF)
	var hip := lerpf(BACK_HIP, CONTACT_HIP, smoothstep(0.0, 0.85, swing))
	var knee := CONTACT_KNEE - 1.31 * pow(sin(swing * PI), 0.84) * (1.0 - 0.25 * swing)
	var ankle := lerpf(-0.32, clampf(-hip - knee, -0.38, 0.32), smoothstep(0.08, 0.82, swing))
	return Vector3(hip, knee, ankle)

func _lowest_sole() -> float:
	var lowest := INF
	for i in _soles.size():
		var bounds := _soles[i].mesh.get_aabb()
		var limb := _legs[i].transform * _knees[i].transform * _ankles[i].transform * (_soles[i].get_parent() as Node3D).transform
		for corner in 8:
			lowest = minf(lowest, (limb * bounds.get_endpoint(corner)).y)
	return lowest

func _part(parent: Node3D, part_name: String, field: Dictionary, bounds: AABB, step: float, color: Color, material_kind: String) -> MeshInstance3D:
	# Only palettes that mix authored colours need colour baked into vertices.
	# Other parts can share their geometry across all colour choices.
	var colourway := int(field.get("colourway", 0))
	var panel_tint: Color = field.get("accent_color", Color.WHITE)
	var hem_tint: Color = field.get("garment_trim", Color.WHITE)
	field.erase("garment_trim")
	if colourway != 0:
		field.erase("palette")
		field.erase("accent_color")
		field.erase("colourway")
	var bake_color: bool = str(field.get("palette", "")) == "portrait_skin"
	field.color = color if bake_color else Color.WHITE
	var signature := hash([field, bounds, step])
	if not _meshes.has(signature):
		if _meshes.size() >= CACHE_LIMIT: _meshes.clear()
		_meshes[signature] = Mesher.build_mesh(field, bounds, step)
	var instance := MeshInstance3D.new()
	instance.name = part_name
	instance.mesh = _meshes[signature]
	var sheen := float(settings.hair_sheen) if material_kind in ["hair", "strand"] else float(settings.iris_gloss) if material_kind == "eye" else 50.0
	instance.material_override = _material(material_kind, sheen, Color.WHITE if bake_color else color, colourway, panel_tint, hem_tint)
	parent.add_child(instance)
	return instance

static func _material(kind: String, sheen: float, tint: Color, colourway: int, panel_tint: Color, hem_tint: Color) -> ShaderMaterial:
	var key := "%s:%d:%s:%d:%s:%s" % [kind, roundi(sheen), tint.to_html(), colourway, panel_tint.to_html(), hem_tint.to_html()]
	if _materials.has(key): return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("jacket_colourway", colourway)
	material.set_shader_parameter("panel_tint", panel_tint)
	material.set_shader_parameter("hem_tint", hem_tint)
	material.set_shader_parameter("face_softness", 1.0 if kind == "skin" else 0.0)
	material.set_shader_parameter("strand_material", kind == "strand")
	material.set_shader_parameter("continuous_top", kind == "top")
	material.set_shader_parameter("shadow_tint", Color("d6b7c2") if kind == "skin" else Color("a7a3ca"))
	material.set_shader_parameter("graphic_highlight", lerpf(0.02, 0.08, sheen / 100.0) if kind in ["hair", "strand", "eye", "metal"] else 0.0)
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
