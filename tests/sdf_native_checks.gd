extends SceneTree
## ABI and geometry parity guard for the analytic SDF accelerator.
const Mesher := preload("res://engine/geometry/sdf_mesher.gd")
const Native := preload("res://engine/native/sdf_native_mesher.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("Native SDF available=", Native.available())
	if not Native.available():
		push_error("The installed extension lacks sdf_surface")
		quit(1)
		return
	var rejected: Array = ClassDB.class_call_static(&"MorphClothKernel", &"sdf_surface", PackedInt32Array([11,0,1]), PackedFloat32Array([1,0,0,0,0,1,0,0,0,0,1,0,255]), PackedFloat32Array([0,0,0,1,1,1,0.01]))
	if not rejected.is_empty():
		failures+=1
		push_error("Truncated curve data must be rejected at the native boundary")
	var truncated: Array = ClassDB.class_call_static(&"MorphClothKernel", &"sdf_surface",
		PackedInt32Array([14,0,1]), PackedFloat32Array([1,0,0,0,0,1,0,0,0,0,1,0,3,2,.25,.07,.09]),
		PackedFloat32Array([0,0,0,1,1,1,.1]))
	if not truncated.is_empty():
		failures += 1
		push_error("Truncated terrain samples must be rejected at the native boundary")
	var fine := Native.generate({"op":"ellipsoid","radii":Vector3(0.0015,0.001,0.001)},AABB(Vector3.ONE*-0.003,Vector3.ONE*0.006),0.0008)
	if fine.size()!=3 or fine[0].is_empty():
		failures+=1
		push_error("Facial detail sampling must return native geometry below one millimetre")
	var terrain := Mesher.Terrain.field(PackedFloat32Array([.067, .044, .137, .116, .153, .091]),
		Vector2i(3, 2), .25, Vector3(-.25, 0, -.125))
	var fields: Array = [
		{"op":"difference", "children":[terrain, {"op":"segment","radius":.051,
			"start":Vector3(-.26,-.05,.01), "end":Vector3(.26,-.012,.036)}]},
		{"op":"ellipsoid", "radii":Vector3(0.10,0.16,0.07)},
		{"op":"rounded_box", "size":Vector3(0.2,0.3,0.14), "rounding":0.02, "rotation_y":0.3, "rotation_x":0.2, "scale":Vector3(1,0.9,1.1)},
		{"op":"loft", "sections":[Vector4(-0.15,0.08,0.04,0),Vector4(0,0.12,0.08,0.01),Vector4(0.15,0.06,0.03,0)]},
		{"op":"difference", "children":[{"op":"sphere","radius":0.13},{"op":"torus","major_radius":0.10,"minor_radius":0.04}]},
		{"op":"intersection", "children":[{"op":"smooth_union", "smoothness":0.03, "children":[{"op":"segment","start":Vector3(-0.06,-0.10,0),"end":Vector3(0.06,0.10,0),"radius":0.055,"tip_radius":0.025},{"op":"ellipsoid","radii":Vector3(0.09,0.08,0.07)}]},{"op":"plane","height":0.08}]},
		{"op":"eye_lens","radii":Vector3(0.14,0.08,0.035),"lower_ratio":0.66,"rotation_z":0.2,"offset":Vector3(0,0.01,0)},
	]
	var bounds := AABB(Vector3(-0.25,-0.25,-0.25),Vector3.ONE*0.5)
	var curve := {"op":"sweep", "spine":PackedVector3Array([Vector3(-0.05,-0.10,0),Vector3(-0.025,0,-0.03),Vector3(0.04,0.12,0)]),
		"width_axes":PackedVector3Array([Vector3.RIGHT,Vector3.RIGHT,Vector3.RIGHT]),"depth_axes":PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK]),
		"radii":PackedVector2Array([Vector2(0.03,0.016),Vector2(0.026,0.015),Vector2(0.004,0.003)]),"offset":Vector3(0.02,0,0),"rotation_y":0.3}
	fields.append(curve)
	fields.append({"op":"intersection","rotation_z":0.1,"children":[curve,{"op":"plane","height":0.055}]})
	for i in fields.size():
		var output := Native.generate(fields[i],bounds,0.022)
		if output.size()!=3 or output[0].is_empty():
			failures+=1
			push_error("Native ABI returned no geometry for field %d" % i)
			continue
		var transverse_extent := 0.0
		for coord: Vector2 in output[2]:
			transverse_extent = maxf(transverse_extent, absf(coord.x))
			if not coord.is_finite() or absf(coord.x) > 1.00001 or coord.y < -0.00001 or coord.y > 1.00001:
				failures+=1
				push_error("Generated curve coordinates must be finite and bounded")
				break
		if i >= fields.size() - 2 and transverse_extent < 0.30:
			failures += 1
			push_error("The hair shader needs transverse coordinates on both free and clipped locks")
		var started := Time.get_ticks_usec()
		var native := Mesher.build_mesh(fields[i],bounds,0.022)
		var native_us := Time.get_ticks_usec()-started
		started = Time.get_ticks_usec()
		var reference := Mesher.build_mesh(fields[i],bounds,0.022,false)
		var reference_us := Time.get_ticks_usec()-started
		var a: PackedVector3Array = native.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var b: PackedVector3Array = reference.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var error := 0.0
		if a.size() == b.size():
			for vertex in a.size(): error=maxf(error,a[vertex].distance_to(b[vertex]))
		else: error=INF
		if error > 0.0001:
			failures+=1
			push_error("Native/reference geometry mismatch %d: %.6f (%d/%d)" % [i,error,a.size(),b.size()])
		print("SDF parity ", i, " native_us=",native_us," reference_us=",reference_us," error=",error)
	print("SDF native checks: ",failures," failures")
	quit(0 if failures==0 else 1)
