extends RefCounted
## Shared landmarks keep the skin, sockets, eyelids and cosmetics aligned.
## All returned shapes are analytic distance fields.

const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const EYE_HEIGHT := 0.130

static func lower_face_height(height: float, male := false) -> float:
	# Keep eye-to-mouth spacing while shortening the oversized lower jaw.
	var lift := 0.008*smoothstep(EYE_HEIGHT,0.080,height) + 0.014*smoothstep(0.018,-0.072,height)
	return height + lift * (0.60 if male else 1.0)

static func eye_lens(opening: float, width := 0.041, depth := 0.007, lower_ratio := 0.66) -> Dictionary:
	return {"op":"eye_lens", "radii":Vector3(width,opening,depth), "lower_ratio":lower_ratio}

static func lid_path(lens: Dictionary, upper: bool, radius: float, depth := -0.006) -> Array:
	var result: Array = []
	var width: float = lens.radii.x
	for i in 16:
		var x0 := lerpf(-width,width,float(i)/16.0)
		var x1 := lerpf(-width,width,float(i+1)/16.0)
		var edge0 := Mesher.eye_profile(lens,x0)
		var edge1 := Mesher.eye_profile(lens,x1)
		var taper := lerpf(0.36,1.0,sin((float(i)+0.5)*PI/16.0))
		result.append({"op":"segment", "start":Vector3(x0,edge0.x if upper else edge0.y,depth),
			"end":Vector3(x1,edge1.x if upper else edge1.y,depth),"radius":radius*taper})
	return result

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
