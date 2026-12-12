extends Node3D
## Shared, model-file-free character recipe. All surfaces are sampled SDFs.
## Coordinates use metres, with the soles at zero and the face toward -Z.

const Mesher := preload("res://engine/geometry/sdf_mesher.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const TOON := preload("res://engine/rendering/sdf_avatar_toon.gdshader")
const HairRecipe := preload("res://engine/character/sdf_hair_recipe.gd")
const FaceRecipe := preload("res://engine/character/sdf_face_recipe.gd")
const GarmentSkin := preload("res://engine/character/sdf_garment_skin.gd")
const CACHE_LIMIT := 192
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}

var settings: Dictionary
var _body: Node3D
var _head: Node3D
var _portrait: ShaderMaterial
var _closure := 0.0
var _blink_interval := 4.0
var _hips: Node3D
var _top: MeshInstance3D
var _top_rig: GarmentSkin
var _pants_rig: GarmentSkin
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _soles: Array[MeshInstance3D] = []
var _support_outline := PackedVector2Array()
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
	_hands.clear()
	_soles.clear()
	_support_outline.clear()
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
	_closure = 0.0
	_hips = _pivot(self, "Hips", Vector3(0, 0.94, 0))
	_body = _pivot(self, "Torso", Vector3.ZERO)
	_build_torso(wardrobe)
	_build_head(wardrobe)
	for side in [-1.0, 1.0]:
		_build_leg(side)
		_build_arm(side)
	_top_rig = GarmentSkin.new()
	_top_rig.name = "TopSkeleton"
	_body.add_child(_top_rig)
	_top_rig.attach(_top, _arms, _elbows)
	_build_trousers()
	_build_accessories(wardrobe)

func _build_torso(wardrobe: Dictionary) -> void:
	var w := _build_width
	var shoulder := (0.201 if _male else 0.181) * w
	var waist_width := 0.144 if _male else 0.123
	var hip_width := 0.167 if _male else 0.157
	var chest_width := 0.192 if _male else 0.177
	var chest := lerpf(0.132, 0.157, float(settings.chest_size) / 100.0) if not _male else 0.142
	var top_id := str(wardrobe.get("top", ""))
	var jacket := top_id == "mint_jacket"
	var hips := (hip_width + 0.011) * w * _hip_width
	var torso := _loft([
		Vector4(0.927, hips * 0.98, 0.122, 0),
		Vector4(0.947, hips, 0.128, 0),
		Vector4(0.964, hips * 0.98, 0.126, 0),
		Vector4(0.987, hips * 1.015, 0.134, 0.002),
		Vector4(1.013, hips * 0.96, 0.127, 0.001),
		Vector4(1.112, (waist_width + 0.006) * w, 0.110, 0),
		Vector4(1.194, (chest_width - 0.030) * w, chest * w * 0.88, -0.004),
		Vector4(1.29, chest_width * w, chest * w, -0.008),
		Vector4(1.37, shoulder, 0.126 * w, 0),
		Vector4(1.42, shoulder * 0.97, 0.112 * w, 0.006),
		Vector4(1.46, shoulder * 0.78, 0.092 * w, 0.008),
		Vector4(1.49, 0.069, 0.069, 0.008),
	])
	torso.fold_strength = 0.007
	var top_fields: Array = [torso]
	for side in [-1.0, 1.0]:
		var sleeve := _sleeve_field(top_id)
		sleeve.offset = _shoulder_origin(side)
		sleeve.rotation_z = side * GarmentSkin.SPLAY
		top_fields.append(sleeve)
	var top_field := {"op":"smooth_union", "smoothness":0.052, "children":top_fields,
		"garment_trim":_cloth.darkened(0.24)}
	if jacket:
		top_field.colourway = 2 if Profile.fit_style(settings) == 1 else 1
		top_field.accent_color = _trim if top_field.colourway == 2 else _trim.lerp(Color("f8ffeb"), 0.57)
	_top = _part(_body, "TailoredTop", top_field, AABB(Vector3(-0.44, 0.82, -0.20), Vector3(0.88, 0.70, 0.40)), 0.010, _cloth, "top")
	_part(_body, "Neck", _loft([
		Vector4(1.456, 0.067, 0.064, 0.009), Vector4(1.507, 0.044, 0.045, 0.009),
		Vector4(1.553, 0.041, 0.044, 0.009), Vector4(1.613, 0.050, 0.052, 0.006)]),
		AABB(Vector3(-0.08, 1.44, -0.07), Vector3(0.16, 0.19, 0.16)), 0.009, _skin, "neck")
	var collar := {"op":"torus", "offset":Vector3(0, 1.475, 0.008), "major_radius":0.069, "minor_radius":0.012, "scale":Vector3(1,1,0.9)}
	if jacket:
		var outer := _loft([
			Vector4(1.463,0.083,0.080,0.006), Vector4(1.48,0.078,0.074,0.007),
			Vector4(1.517,0.069,0.068,0.007), Vector4(1.524,0.066,0.065,0.007)])
		var inner := {"op":"cylinder", "offset":Vector3(0,1.49,0.007), "radius":0.057,"half_height":0.052}
		var notch := _box(Vector3(0,1.498,-0.067),Vector3(0.011,0.082,0.046),0.003)
		collar = {"op":"difference", "children":[outer,inner,notch]}
	_part(_body, "Collar", collar, AABB(Vector3(-0.11,1.445,-0.094),Vector3(0.22,0.092,0.21)),0.0042,
		_cloth.darkened(0.23) if jacket else _trim, "rib_collar" if jacket else "cloth")
	if top_id == "cream_knit": return
	# Follow the changing front surface instead of laying a floating straight zipper.
	var seam: Array = []
	var last := _front_of_torso(torso.sections, 0.0, 0.93)
	for i in 20:
		var next := _front_of_torso(torso.sections, 0.0, lerpf(0.93, 1.481, float(i + 1) / 20.0))
		seam.append(_segment(last, next, 0.0042))
		last = next
	if jacket: seam.append(_segment(last,Vector3(0,1.522,-0.059),0.0042))
	_part(_body, "FrontFastening", _union(seam), AABB(Vector3(-0.012,0.91,-0.21),Vector3(0.024,0.624,0.17)),
		0.0034, Color("b38755"), "zipper")
	var pull_position := _front_of_torso(torso.sections, 0.0, 1.458) + Vector3(0,0,-0.004)
	var pull := _union([
		{"op":"torus", "major_radius":0.007,"minor_radius":0.0023,"rotation_x":PI*0.5},
		_box(Vector3(0,-0.012,-0.008),Vector3(0.013,0.028,0.005),0.002).merged({"rotation_x":0.53})])
	pull.offset = pull_position
	_part(_body,"ZipperPull",pull,AABB(pull_position-Vector3(0.013,0.032,0.021),Vector3(0.026,0.046,0.028)),
		0.0016,Color("e6b965"),"metal")
	var pockets: Array = []
	for side in [-1.0, 1.0]:
		for section in 3:
			var t0 := float(section) / 3.0
			var t1 := float(section + 1) / 3.0
			var a := _front_of_torso(torso.sections, side * w * lerpf(0.048, waist_width * 0.83, t0), lerpf(1.031, 1.094, t0))
			var b := _front_of_torso(torso.sections, side * w * lerpf(0.048, waist_width * 0.83, t1), lerpf(1.031, 1.094, t1))
			pockets.append(_segment(a, b, 0.0055))
	_part(_body, "PocketWelts", _union(pockets), AABB(Vector3(-0.16, 1.0, -0.15), Vector3(0.32, 0.11, 0.13)), 0.003, _cloth.darkened(0.18) if jacket else _trim.darkened(0.1), "cloth")

func _shoulder_origin(side: float) -> Vector3:
	return Vector3(side * (0.202 if _male else 0.184) * _build_width, 1.404, 0)

func _sleeve_field(top_id: String) -> Dictionary:
	var sleeve_width := lerpf(0.94, 1.08, float(settings.body_build) / 100.0)
	if top_id == "cream_knit": sleeve_width *= 0.87
	if top_id == "night_jacket": sleeve_width *= 1.06
	var sleeve := _loft([
		Vector4(GarmentSkin.CLOSED_WRIST, 0.037, 0.039, -0.002),
		Vector4(-0.525, 0.039, 0.043, -0.002),
		Vector4(-0.494, 0.058, 0.059, 0.005),
		Vector4(-0.466, 0.060, 0.065, 0.008),
		Vector4(-0.433, 0.053, 0.056, 0.000),
		Vector4(-0.381, 0.065, 0.069, 0.005),
		Vector4(-0.333, 0.054, 0.060, 0.001),
		Vector4(-0.287, 0.059, 0.063, -0.002),
		Vector4(-0.242, 0.064, 0.068, 0.003),
		Vector4(-0.178, 0.065, 0.071, 0.003),
		Vector4(-0.092, 0.070, 0.075, 0.003),
		Vector4(-0.023, 0.067, 0.072, 0.001),
		Vector4(0.025, 0.051, 0.059, 0),
		Vector4(0.049, 0.011, 0.019, 0),
	])
	for i in sleeve.sections.size():
		var section: Vector4 = sleeve.sections[i]
		section.y *= sleeve_width
		section.z *= sleeve_width
		sleeve.sections[i] = section
	return sleeve

func _build_head(wardrobe: Dictionary) -> void:
	_head = _pivot(_body, "Head", Vector3(0, 1.574 if _male else 1.567, 0.005))
	_head.scale = Vector3(0.785 * lerpf(0.93, 1.07, settings.face_width * 0.01),
		0.70 * lerpf(0.94, 1.06, settings.face_length * 0.01), 0.82)
	var features := FaceRecipe.landmarks(settings)
	var face := _part(_head, "FaceAndEars", FaceRecipe.head_field(settings, features),
		AABB(Vector3(-0.15,-0.056,-0.16),Vector3(0.30,0.415,0.32)), 0.0055, _skin, "skin")
	# Each face owns its expression. Sharing it would synchronise all NPC blinks.
	_portrait = face.material_override.duplicate() as ShaderMaterial
	face.material_override = _portrait
	FaceRecipe.paint(_portrait, settings, features)
	_blink_interval = 3.2 + float(absi(hash(settings.name)) % 170) * 0.01
	var eyes: Vector4 = features.eyes
	for side in [-1.0, 1.0]:
		var y := FaceRecipe.EAR_HEIGHT
		var ear_bounds := AABB(Vector3(side*0.139-0.023,y-0.035,-0.022),Vector3(0.046,0.070,0.044))
		_part(_head,"EarPinna",FaceRecipe.ear(side,y),ear_bounds,0.0018,_skin,"skin")
		_part(_head,"EarInnerRidge",FaceRecipe.ear_ridge(side,y),ear_bounds,0.0018,_skin.lerp(Color(settings.lip_color),0.25),"skin")
		var eye := _pivot(_head, "EyeLeft" if side < 0 else "EyeRight", Vector3(side * eyes.x, eyes.y, -0.117))
		eye.rotation.z = side * features.lashes.x
		eye.scale = Vector3.ONE * lerpf(0.96, 1.13, settings.eye_size * 0.01)
	_build_hair(wardrobe)

func _build_hair(wardrobe: Dictionary) -> void:
	var hatted := wardrobe.has("hat")
	var volume := lerpf(0.95, 1.06, float(settings.hair_volume) / 100.0)
	var crown := _ellipsoid(Vector3(0, 0.217, 0.022), Vector3(0.151 * volume, 0.146, 0.151))
	var cap := {"op": "difference", "children": [crown, _ellipsoid(Vector3(0, 0.209, 0.022), Vector3(0.141 * volume, 0.139, 0.141)), _ellipsoid(Vector3(0, 0.102, -0.12), Vector3(0.165, 0.149, 0.14))]}
	if hatted: cap = {"op": "intersection", "children": [cap, {"op": "plane", "height": 0.29}]}
	_part(_head, "HairCrown", cap, AABB(Vector3(-0.18, 0.06, -0.145), Vector3(0.36, 0.32, 0.34)), 0.007, _hair.darkened(0.12), "hair")
	var locks := {"op":"strand_group", "children":HairRecipe.create(_male, settings, wardrobe)}
	if hatted: locks.clip = 0.291
	_part(_head, "LayeredHairLocks", locks, AABB(), 0.0025, _hair, "strand")

func _build_trousers() -> void:
	var width := _build_width * lerpf(0.96, 1.05, settings.hip_size * 0.01)
	var waist := (0.164 if _male else 0.153) * _hip_width * _build_width
	var thigh := 0.084 if _male else 0.079
	var pelvis := _loft([
		Vector4(-0.134, waist * 0.22, 0.038, 0.008),
		Vector4(-0.109, waist * 0.77, 0.088, 0.008),
		Vector4(-0.057, waist, 0.117, 0.004),
		Vector4(0.008, waist * 0.95, 0.114, 0.002),
		Vector4(0.045, waist * 0.82, 0.100, 0.0)])
	var panels: Array = [pelvis]
	for i in 2:
		var leg := _loft([
			Vector4(-0.792, 0.046 * width, 0.052, -0.002),
			Vector4(-0.766, 0.047 * width, 0.053, -0.002),
			Vector4(-0.706, 0.048 * width, 0.055, 0.004),
			Vector4(-0.568, 0.061 * width, 0.070, 0.014),
			Vector4(-0.505, 0.060 * width, 0.066, 0.009),
			Vector4(-0.447, 0.055 * width, 0.055, -0.004),
			Vector4(-0.387, 0.058 * width, 0.061, -0.012),
			Vector4(-0.326, 0.058 * width, 0.065, -0.009),
			Vector4(-0.214, 0.073 * width, 0.083, -0.003),
			Vector4(-0.124, thigh * width, 0.096, 0.003),
			Vector4(-0.066, (thigh - 0.006) * width, 0.092, 0.006),
			Vector4(-0.015, 0.051 * width, 0.071, 0.006),
			Vector4(0.018, 0.030 * width, 0.049, 0.005)])
		leg.offset = _legs[i].position
		leg.rotation_z = GarmentSkin.LEG_SPLAY * (-1.0 if i == 0 else 1.0)
		panels.append(leg)
	var trouser_field := {"op":"smooth_union", "smoothness":0.023, "children":panels}
	var style := "denim" if settings.wardrobe.get("pants", "") == "denim" else "trousers"
	var trousers := _part(_hips, "TailoredTrousers", trouser_field,
		AABB(Vector3(-0.25,-0.82,-0.15), Vector3(0.50,0.90,0.30)), 0.011, _pants, style)
	_pants_rig = GarmentSkin.new()
	_pants_rig.name = "TrouserSkeleton"
	_hips.add_child(_pants_rig)
	_pants_rig.attach(trousers, _legs, _knees, true)

func _build_leg(side: float) -> void:
	var width := _build_width * lerpf(0.96, 1.05, settings.hip_size * 0.01)
	var hip := _pivot(_hips, "LeftHip" if side < 0 else "RightHip", Vector3(side * (0.086 if _male else 0.082) * _hip_width, 0, 0))
	var trouser_style := str(settings.wardrobe.get("pants", ""))
	if trouser_style == "cargo":
		_part(hip, "CargoSidePocket", _box(Vector3(side * 0.083 * width, -0.185, 0), Vector3(0.028, 0.128, 0.118), 0.012),
			AABB(Vector3(-0.135, -0.27, -0.08), Vector3(0.27, 0.17, 0.16)), 0.014, _pants.lightened(0.06), "cloth")
	var knee := _pivot(hip, "Knee", GarmentSkin.KNEE)
	if trouser_style == "jogger":
		_part(knee, "TrouserCuff", _box(Vector3(0, -0.383, 0.01), Vector3(0.106 * width, 0.042, 0.122), 0.016),
			AABB(Vector3(-0.08, -0.42, -0.07), Vector3(0.16, 0.08, 0.16)), 0.012, _pants.darkened(0.12), "cloth")
	var low_shoe := not str(settings.wardrobe.get("shoes", "")).is_empty()
	var ankle := _pivot(knee, "FootJoint", Vector3(0, -0.405, 0.004))
	var foot := _pivot(ankle, "Foot", -ankle.position)
	if low_shoe:
		_part(knee, "Ankle", _ellipsoid(Vector3(0, -0.398, 0.004), Vector3(0.044, 0.055, 0.047)),
			AABB(Vector3(-0.06, -0.47, -0.06), Vector3(0.12, 0.14, 0.13)), 0.015, _skin, "skin")
	var boot := _loft([
		Vector4(-0.507, 0.055, 0.111, -0.036),
		Vector4(-0.494, 0.058, 0.119, -0.039),
		Vector4(-0.478, 0.057, 0.117, -0.039),
		Vector4(-0.467, 0.056, 0.105, -0.029),
		Vector4(-0.448, 0.051, 0.084, -0.012),
		Vector4(-0.422, 0.051, 0.065, 0.005)])
	if not low_shoe:
		boot.sections.append(Vector4(-0.370, 0.054, 0.061, 0.007))
		boot.sections.append(Vector4(-0.349, 0.057, 0.068, 0.008))
	_part(foot, "ShoeUpper", boot, AABB(Vector3(-0.075,-0.53,-0.175),Vector3(0.15,0.22,0.27)),0.007,_shoes,"shoe")
	if low_shoe:
		var laces: Array = []
		for i in 4:
			var y := -0.429 - float(i) * 0.009
			for diagonal in [-1.0,1.0]:
				for segment in 4:
					var t0 := float(segment)/4.0
					var t1 := float(segment+1)/4.0
					var a := _front_of_torso(boot.sections,lerpf(-0.034,0.034,t0)*diagonal,y-t0*0.006)
					var b := _front_of_torso(boot.sections,lerpf(-0.034,0.034,t1)*diagonal,y-t1*0.006)
					laces.append(_segment(a,b,0.0028))
		_part(foot,"CrossedLaces",_union(laces),AABB(Vector3(-0.04,-0.48,-0.16),Vector3(0.08,0.055,0.14)),0.0026,_shoes.darkened(0.32) if _male else _shoes.darkened(0.19),"cloth")
		var shoe_rim := {"op":"torus", "offset":Vector3(0, -0.423, 0.006), "major_radius":0.052, "minor_radius":0.004, "scale":Vector3(1, 1, 1.18)}
		_part(foot, "ShoeOpeningTrim", shoe_rim, AABB(Vector3(-0.065, -0.435, -0.065), Vector3(0.13, 0.025, 0.145)), 0.005, _shoes.darkened(0.25), "leather")
	var outsole := _loft([
		Vector4(-0.531, 0.053, 0.108, -0.034),
		Vector4(-0.527, 0.059, 0.116, -0.036),
		Vector4(-0.514, 0.061, 0.122, -0.038),
		Vector4(-0.502, 0.061, 0.123, -0.038),
		Vector4(-0.497, 0.058, 0.119, -0.038)])
	var sole := _part(foot, "Sole", outsole, AABB(Vector3(-0.08,-0.54,-0.18),Vector3(0.16,0.06,0.29)),0.0065,
		_shoes.darkened(0.32),"sole")
	if _support_outline.is_empty():
		# Both soles share a profile. All three leg pivots bend around X, so
		# only the convex outline in the sagittal plane can touch the ground.
		var outline := PackedVector2Array()
		var points: PackedVector3Array = sole.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p: Vector3 in points: outline.append(Vector2(p.z,p.y))
		_support_outline = Geometry2D.convex_hull(outline)
	_soles.append(sole)
	_legs.append(hip)
	_knees.append(knee)
	_ankles.append(ankle)

func _build_arm(side: float) -> void:
	var shoulder := _pivot(_body, "LeftShoulder" if side < 0 else "RightShoulder", _shoulder_origin(side))
	shoulder.rotation.z = side * 0.088
	var elbow := _pivot(shoulder, "Elbow", GarmentSkin.ELBOW)
	var hand := _pivot(elbow, "Hand", Vector3(0, -0.27, 0))
	hand.rotation.y = -side * 1.18
	# Palm faces the thigh. Each finger bends gradually toward the palm,
	# with the little finger shorter and more curled than the index.
	var palm := _loft([
		Vector4(-0.082, 0.024, 0.010, 0.004),
		Vector4(-0.069, 0.036, 0.015, 0.001),
		Vector4(-0.043, 0.037, 0.019, 0.001),
		Vector4(-0.009, 0.027, 0.020, 0.000),
		Vector4(0.019, 0.024, 0.018, 0.000)])
	var fingers: Array = []
	for i in 4:
		var x := side * (i - 1.5) * 0.0173
		var length: float = [0.064, 0.071, 0.066, 0.052][i]
		var curl := 0.015 + 0.004 * i
		var a := Vector3(x, -0.066 + 0.002 * i, 0)
		var b := a + Vector3(x * 0.08, -length * 0.48, curl * 0.12)
		var c := b + Vector3(-x * 0.035, -length * 0.30, curl * 0.45)
		var d := c + Vector3(-x * 0.06, -length * 0.14, curl * 0.43)
		fingers.append({"op":"smooth_union", "smoothness":0.002,
			"children":[_segment(a,b,0.0086,0.0076), _segment(b,c,0.0077,0.0067), _segment(c,d,0.0068,0.0057)]})
	var joint := Vector3(-side * 0.043, -0.052, 0.018)
	var thumb := {"op":"smooth_union", "smoothness":0.007, "children":[
		_segment(Vector3(-side * 0.018,-0.021,0.006),joint,0.016,0.011),
		_segment(joint,Vector3(-side * 0.044,-0.078,0.035),0.011,0.0075)]}
	var field := {"op":"smooth_union", "smoothness":0.005, "children":[palm, _union(fingers), thumb]}
	_part(hand, "PalmAndFingers", field, AABB(Vector3(-0.063,-0.147,-0.029), Vector3(0.126,0.18,0.082)), 0.0034, _skin, "skin")
	_hands.append(hand)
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
		var eyes: Vector4 = FaceRecipe.landmarks(settings).eyes
		var spacing := eyes.x
		var eye_height := eyes.y
		var eye_size := (_head.get_node("EyeLeft") as Node3D).scale.x
		var eye_open := eyes.w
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
	var blink := fposmod(_breath + 0.5, _blink_interval)
	var closure := smoothstep(0.0, 0.071, blink) * (1.0 - smoothstep(0.082, 0.205, blink))
	if _closure != closure:
		_portrait.set_shader_parameter("blink", closure)
		_closure = closure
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
		# Offset the arm swing slightly from the footfall. The shoulders use
		# opposite phases even while both thighs pass under the body.
		var swing := -cos(phase + 0.43)
		var side := -1.0 if i == 0 else 1.0
		_arms[i].rotation.x = lerpf(-0.10 - sin(phase) * stride * 0.88, -0.24 + swing * 0.78, running)
		_arms[i].rotation.z = side * (0.088 + running * 0.039)
		_elbows[i].rotation.x = lerpf(0.26 + stride * 0.45, 1.42 + swing * 0.14, running)
		_elbows[i].rotation.z = -side * (0.081 + 0.15 * running)
		_hands[i].rotation = Vector3(0.05 - 0.11 * running, -side * (1.18 + running * 0.27), -side * 0.11)
		if not grounded:
			_legs[i].rotation.x = -0.14 if i == 0 else 0.19
			_knees[i].rotation.x = -0.30
			_ankles[i].rotation.x = -0.07
	if is_instance_valid(_top_rig): _top_rig.sync_pose()
	if is_instance_valid(_pants_rig): _pants_rig.sync_pose()
	var hip_height := 0.94
	if grounded:
		# Follow the lowest supporting sole. The idle pose and running pose now
		# share a ground contact instead of lifting both shoes on every stride.
		hip_height = clampf(0.020 - _lowest_sole(), 0.80, 0.97)
	_hips.position.y = hip_height
	var twist := lerpf(sin(_phase), cos(_phase + 0.43), running) * _stride
	_body.rotation.y = -0.095 * twist
	_head.rotation.y = 0.069 * twist
	_body.rotation.x = -0.035 * _stride - 0.126 * running + clampf(vertical_speed * 0.0015, -0.025, 0.025)
	_head.rotation.x = -_body.rotation.x * 0.65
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
	var hip := lerpf(BACK_HIP, CONTACT_HIP, smoothstep(0.0, 0.78, swing))
	hip += 0.27 * pow(sin(swing * PI), 2.0)
	var knee := CONTACT_KNEE - 1.31 * pow(sin(swing * PI), 0.84) * (1.0 - 0.25 * swing)
	var ankle := lerpf(-0.32, clampf(-hip - knee, -0.38, 0.32), smoothstep(0.08, 0.82, swing))
	return Vector3(hip, knee, ankle)

func _lowest_sole() -> float:
	var lowest := INF
	for i in _soles.size():
		var limb := _legs[i].transform * _knees[i].transform * _ankles[i].transform * (_soles[i].get_parent() as Node3D).transform
		for point: Vector2 in _support_outline:
			lowest = minf(lowest, limb.origin.y + limb.basis.y.y * point.y + limb.basis.z.y * point.x)
	return lowest

func _part(parent: Node3D, part_name: String, field: Dictionary, bounds: AABB, step: float, color: Color, material_kind: String) -> MeshInstance3D:
	# All colours, including the facial features, are independent of the mesh.
	var colourway := int(field.get("colourway", 0))
	var panel_tint: Color = field.get("accent_color", Color.WHITE)
	var hem_tint: Color = field.get("garment_trim", Color.WHITE)
	field.erase("garment_trim")
	if colourway != 0:
		field.erase("accent_color")
		field.erase("colourway")
	field.color = Color.WHITE
	var signature := hash([field, bounds, step])
	if not _meshes.has(signature):
		if _meshes.size() >= CACHE_LIMIT: _meshes.clear()
		_meshes[signature] = Mesher.build_mesh(field, bounds, step)
	var instance := MeshInstance3D.new()
	instance.name = part_name
	instance.mesh = _meshes[signature]
	var sheen := float(settings.hair_sheen) if material_kind in ["hair", "strand"] else 50.0
	instance.material_override = _material(material_kind, sheen, color, colourway, panel_tint, hem_tint)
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
	material.set_shader_parameter("face_softness", 1.0 if kind in ["skin", "neck"] else 0.0)
	material.set_shader_parameter("neck", kind == "neck")
	material.set_shader_parameter("strand_material", kind == "strand")
	material.set_shader_parameter("continuous_top", kind == "top")
	material.set_shader_parameter("sole", kind == "sole")
	material.set_shader_parameter("shoe", kind == "shoe")
	material.set_shader_parameter("rib_collar", kind == "rib_collar")
	material.set_shader_parameter("zipper", kind == "zipper")
	material.set_shader_parameter("trousers", kind in ["trousers", "denim"])
	material.set_shader_parameter("denim", kind == "denim")
	material.set_shader_parameter("shadow_tint", Color("d6b7c2") if kind == "skin" else Color("a7a3ca"))
	material.set_shader_parameter("graphic_highlight", lerpf(0.02, 0.08, sheen / 100.0) if kind in ["hair", "strand", "metal"] else 0.0)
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
