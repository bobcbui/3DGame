extends RefCounted
## Crown and temples are authored separately in head space. Each row is
## half-width, thickness, then a series of (right, up, forward) knots in mm.
const PINS := preload("res://engine/character/portrait_pins.tres")
const CROWNS := {
	20: [
		[8,4, 10,134,22, 5,175,29, -22,176,51, -61,146,81, -78,98,99, -69,64,116],
		[29,12, 3,139,41, -41,128,79, -71,81,97, -98,51,86, -138,60,56],
		[28,11, 0,140,51, 47,125,74, 80,78,91, 105,49,80, 132,55,58],
		[20,9, 1,139,49, -25,108,106, -49,62,116, -79,31,101, -108,33,82],
		[21,8, 6,129,61, 33,103,103, 52,72,113, 44,32,121],
		[24,9, 4,135,66, -8,100,116, -5,56,132, 8,13,134, 19,-5,123],
		[12,5, 6,122,94, 20,89,125, 17,60,137, 11,20,138],
	],
	21: [
		[36,13, 40,127,24, -23,139,58, -76,102,74, -100,46,68, -113,-4,55],
		[32,12, 36,120,59, -3,106,105, -49,66,117, -86,39,102, -122,42,93],
		[17,8, 33,116,63, 5,86,113, -19,64,125, -53,43,123, -93,40,103],
		[11,6, 32,99,81, 11,64,121, -4,36,132, -22,-4,123],
		[14,7, 38,111,67, 24,81,104, 21,50,118, 15,26,122],
		[25,11, 34,119,47, 66,106,80, 80,57,102, 112,6,80, 141,-7,43],
		[15,7, 33,115,58, 55,86,102, 66,46,109, 92,17,92],
	],
	22: [
		[12,6, 25,120,51, 3,163,43, -45,169,41, -76,143,53],
		[12,5, 32,121,35, 53,152,47, 44,181,42],
		[31,12, 26,126,50, -28,138,66, -74,109,85, -106,83,66, -139,97,41],
		[30,12, 17,131,55, -34,110,100, -67,78,116, -98,46,92, -145,50,50],
		[20,9, 18,125,65, -16,90,119, -50,53,119, -55,5,111],
		[23,9, 13,133,64, -17,99,121, -15,56,138, 2,14,134, 22,-28,119],
		[11,5, 4,111,96, -15,67,130, -13,23,137, -12,-14,135, -25,-32,124],
		[28,10, 22,119,58, 68,116,84, 94,79,83, 131,67,59, 156,89,27],
		[16,8, 27,125,70, 34,103,107, 32,82,116, 26,53,121],
		[18,8, 24,113,70, 53,79,113, 61,46,117, 49,17,118],
	],
	23: [
		[17,7, 7,124,21, -7,167,45, -49,179,44, -75,169,39],
		[16,7, 12,124,26, 38,146,44, 53,175,37],
		[28,11, 13,131,42, -34,144,62, -68,128,68, -103,142,30],
		[29,12, 10,132,46, -46,115,90, -81,79,95, -116,62,62, -144,79,43],
		[26,11, 14,129,62, -22,104,109, -44,63,118, -63,44,112, -93,50,93],
		[23,9, 13,133,65, -12,95,121, -5,47,134, -4,4,132, -17,-24,124],
		[13,6, 10,112,94, 2,66,131, 9,22,138, 24,1,130],
		[18,9, 15,124,64, 19,102,104, 35,72,122, 47,54,116],
		[29,12, 18,128,59, 55,118,90, 88,83,89, 128,81,45],
		[23,9, 19,117,72, 42,89,114, 66,49,115, 98,28,100, 128,31,61],
	],
}

static func compose(shape, style: int, hat: bool, rim: float) -> void:
	if style == 21: shape._mane(17, true)
	if style in [20, 22]: shape._cheek_plait(1.0 if style == 22 else -1.0)
	for side: float in [-1., 1.]:
		var start := rim - 7 if hat else 96.0
		var phase := side * (8 if style == 22 else -5)
		var length := 108 if style == 20 else 63
		if style == 21:
			for layer in 3:
				var x := 103 + layer * 9
				var z := -71 + layer * 47
				shape._add([Vector3(side*72, start, z), Vector3(side*x, 19, z),
					Vector3(side*(x+24), -39+phase, z-8), Vector3(side*(x-4), -88, z-19),
					Vector3(side*(x+11), -143, z), Vector3(side*(x+39), -181-layer*23, z+6)], 21, 10)
		else:
			for layer in 3:
				var z := -68 + layer * 37
				var y := phase - 24 * layer + (6 if style==20 else 17)
				var flare := 152 - 13 * layer + (12 if style == 22 else 0)
				shape._add([Vector3(side*74, start, z+22), Vector3(side*98, y+42, z+6),
					Vector3(side*112, y+18, z-9), Vector3(side*128, y, z-6),
					Vector3(side*flare, y+10-layer*12, z+23)], 19+layer, 10, 2 if layer==2 else 1)
			shape._add([Vector3(side*82, start, 1), Vector3(side*100, 9, 14),
				Vector3(side*96, -43, 43), Vector3(side*75, -length, 76)], 25, 14)
			shape._add([Vector3(side*83, start, -12), Vector3(side*105, 4, -26),
				Vector3(side*102, -32, -13), Vector3(side*79, -length*.79, 27)], 21, 12, 2)
		shape._add([Vector3(side*76, start, -51), Vector3(side*91, 18, -81),
			Vector3(side*86, -19, -95), Vector3(side*59, -41+phase, -94)], 14, 7)
	if hat: return
	# Overlap the cropped scalp at the part, then fan out into the fringe.
	for side: float in [-1., 1.]:
		var part := -36 if style == 21 else -12
		shape._add([Vector3(part, 137, -19), Vector3(side*34, 161, -59),
			Vector3(side*73, 137, -90), Vector3(side*97, 86, -78),
			Vector3(side*112, 61, -60)], 27, 14)
	if style in [22, 23]:
		shape._add([Vector3(4, 144, 6), Vector3(-6, 173, -44),
			Vector3(-5, 159, -84), Vector3(9, 123, -115), Vector3(17, 87, -123)], 27, 13)
	# Carry the part around to the back so it also reads in profile.
	for side: float in [-1., 1.]:
		var back_tip := 139 if style in [22,23] else 116
		shape._add([Vector3(14,141,-58), Vector3(side*58,150,-47),
			Vector3(side*101,119,-35), Vector3(side*118,83,-12),
			Vector3(side*back_tip,65,43)], 24, 13, 2)
		if style == 21:
			shape._add([Vector3(side*69,108,-65), Vector3(side*103,37,-74),
				Vector3(side*126,-22,-65), Vector3(side*141,-66,-49),
				Vector3(side*130,-96,-53), Vector3(side*97,-118,-81)], 10, 6)
		else:
			var root := 92 if style == 20 else 83
			shape._add([Vector3(side*63,root,-82), Vector3(side*82,29,-76),
				Vector3(side*93,6,-97), Vector3(side*87,-11,-101),
				Vector3(side*68,-24,-112)], 10, 5, 2)
	# Cover the part above the ear with a wide curl and an inner vane.
		# The ends turn outward in the short cuts and in on the bob.
		var bob := style == 20
		var long := style == 21
		var tip := -108 if bob else -133 if long else -66
		var fall := 9 * side
		shape._add([Vector3(side*28,136,23), Vector3(side*93,105,19),
			Vector3(side*117,53,8), Vector3(side*122,0,-5),
			Vector3(side*(133 if bob else 117),-38+fall,-24),
			Vector3(side*(94 if bob else 138),tip+fall,-32)], 34, 16, 2)
		shape._add([Vector3(side*53,119,-27),Vector3(side*101,74,-51),
			Vector3(side*112,29,-56), Vector3(side*118,1,-66),
			Vector3(side*(94 if bob else 142),-48+fall,-57)], 25, 14, 2)
		if bob:
			shape._add([Vector3(side*95,67,65),Vector3(side*119,12,57),
				Vector3(side*126,-31,43),Vector3(side*108,-62,39),
				Vector3(side*94,-78,32),Vector3(side*71,-72,29)],31,18,2)
			shape._add([Vector3(side*85,49,15),Vector3(side*99,12,18),
				Vector3(side*94,-42,32),Vector3(side*77,-73,45),
				Vector3(side*56,-110,53)], 31,19,2)
	for row: Array in CROWNS[style]:
		var path := []
		for i in range(2, row.size(), 3):
			var lift := smoothstep(78., 142., row[i+1])
			path.append(Vector3(-row[i], row[i+1] + lift*20., -row[i+2] - lift*28.))
		shape._add(path, row[0], row[1])
	# Broad at the part and narrowing over a long arc instead of blunt bulbs.
	for lock: Dictionary in shape._locks:
		var radii: PackedVector2Array = lock.radii
		for i in radii.size():
			var t := float(i) / (radii.size() - 1)
			radii[i].x *= (1.14 - .5 * smoothstep(.46, .99, t))
			radii[i].y *= (.84 - .4 * smoothstep(.45, .95, t))

static func enamel(style: int, origin: Vector3, scale: Vector3, arrays: Array) -> void:
	if not PINS.has_meta("points%d" % style): return
	var vertices: PackedVector3Array = PINS.get_meta("points%d" % style)
	var colors: PackedColorArray = PINS.get_meta("colors%d" % style)
	var clasp_from: int = PINS.get_meta("clasp%d" % style, vertices.size())
	var start: int = arrays[Mesh.ARRAY_VERTEX].size()
	for i in range(0, vertices.size(), 3):
		var normal := ((vertices[i+2]-vertices[i])*scale).cross((vertices[i+1]-vertices[i])*scale).normalized()
		for j in range(i, i+3):
			var point := vertices[j]*scale
			var flex := 0.
			if j >= clasp_from:
				# Follow the plait's shoulder clearance and sweep motion.
				point.z -= .052 * smoothstep(.075, .195, -point.y)
				flex = .2 * smoothstep(.042, .407, -point.y)
			arrays[Mesh.ARRAY_VERTEX].append(origin + point)
			arrays[Mesh.ARRAY_NORMAL].append(normal)
			arrays[Mesh.ARRAY_COLOR].append(colors[j])
			arrays[Mesh.ARRAY_TEX_UV].append(Vector2.ZERO)
			arrays[Mesh.ARRAY_TEX_UV2].append(Vector2(flex, 2))
			arrays[Mesh.ARRAY_INDEX].append(start + j)
