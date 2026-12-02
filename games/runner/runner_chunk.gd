extends Node3D

const Course := preload("res://games/runner/runner_course.gd")
const FIELD := [Color("#806985"), Color("#5c777d"), Color("#9a7775")]
const DECK := [Color("#ab8b8a"), Color("#7b9b9b"), Color("#b49385")]
const EDGE := [Color("#e1b79e"), Color("#a6d0bd"), Color("#e9b59b")]
const QUILT := Color("#594d6a")
const GOLD := Color("#ffb64e")
const ARCH := Color("#bc5263")
const JADE := Color("#83d9c5")

var start := 0.0
var coins: Array[Dictionary] = []
var coin_mesh: Mesh
var _rows: Array[PackedInt32Array] = []
var _batches: Dictionary[Color, Array] = {}
var _origin_x := 0.0
var _body_tint: Color
var _deck_tint: Color
var _edge_tint: Color
var _coin_gold: Material
var _coin_core: Material

func build(index: int, disc: Mesh, gold: Material, core: Material) -> void:
	name = "Bridge_%d" % index
	start = index * Course.CHUNK_LENGTH
	_origin_x = Course.curve(start)
	coin_mesh = disc
	_coin_gold = gold
	_coin_core = core
	var region := posmod(floori(index / 5.0), FIELD.size())
	_body_tint = FIELD[region]
	_deck_tint = DECK[region]
	_edge_tint = EDGE[region]
	for row_slot in Course.CHUNK_ROWS:
		var row := index * Course.CHUNK_ROWS + row_slot
		var position_on_track := Course.row_location(row)
		var hazards := Course.layout(row)
		_rows.append(hazards)
		for lane in Course.LANES:
			var center := Course.lane_center(lane)
			match hazards[lane]:
				Course.Hazard.GAP:
					_walkway(center, position_on_track - 5.0, position_on_track - Course.GAP_HALF, lane)
					_walkway(center, position_on_track + Course.GAP_HALF, position_on_track + 5.0, lane)
					_gap(center, position_on_track)
				_:
					_walkway(center, position_on_track - 5.0, position_on_track + 5.0, lane)
					if hazards[lane] == Course.Hazard.HURDLE:
						_hurdle(center, position_on_track)
					elif hazards[lane] == Course.Hazard.ARCH:
						_arch(center, position_on_track)
		if row >= 0:
			_coin_trail(row, position_on_track, hazards)
		_border(position_on_track)
	_landmarks(index)
	_flush()

func crossed_hazard(previous: float, current: float, lateral: float, feet: float, sliding: bool) -> int:
	for row_slot in _rows.size():
		var center := start + float(row_slot) * Course.ROW_LENGTH + 5.0
		if previous > center + Course.GAP_HALF or current < center - Course.GAP_HALF:
			continue
		for lane in Course.LANES:
			if absf(lateral - Course.lane_center(lane)) > 1.22:
				continue
			var hazard := _rows[row_slot][lane]
			match hazard:
				Course.Hazard.GAP:
					if previous <= center + Course.GAP_HALF - 0.14 and current >= center - Course.GAP_HALF + 0.14 and feet < 0.10:
						return hazard
				Course.Hazard.HURDLE:
					if previous <= center + 0.43 and current >= center - 0.43 and feet < Course.HURDLE_CLEARANCE:
						return hazard
				Course.Hazard.ARCH:
					if previous <= center + 0.49 and current >= center - 0.49 and (not sliding or feet > 0.14):
						return hazard
	return Course.Hazard.CLEAR

func collect(previous: float, current: float, lateral: float, altitude: float) -> int:
	var gained := 0
	for coin in coins:
		if not coin.taken and previous <= coin.at + 0.52 and current >= coin.at - 0.52 \
				and absf(lateral - float(coin.lateral)) < 0.79 and absf(altitude + 0.69 - float(coin.y)) < 0.74:
			coin.taken = true
			(coin.node as Node3D).hide()
			gained += 1
	return gained

func spin(time: float) -> void:
	for coin in coins:
		var node: Node3D = coin.node
		if node.visible:
			node.rotation.y = time * 3.0 + float(coin.at) * 0.27
			node.position.y = float(coin.y) + sin(time * 3.7 + float(coin.at)) * 0.09

func _walkway(center: float, begin: float, finish: float, lane: int) -> void:
	var tiles := maxi(1, ceili((finish - begin) / 2.52))
	for j in tiles:
		var step := (finish - begin) / tiles
		var at := begin + (j + 0.5) * step
		var tint := _deck_tint.darkened(0.10 if posmod(roundi(at * 2.0) + lane, 4) == 0 else 0.015)
		_piece(center, -0.32, at, Vector3(Course.STRIDE - 0.045, 0.62, step - 0.027), _body_tint)
		_piece(center, -0.021, at, Vector3(Course.STRIDE - 0.058, 0.04, step - 0.052), tint)
		for side in [-1.0, 1.0]:
			_piece(center + side * 1.22, 0.006, at, Vector3(0.033, 0.012, maxf(0.22, step - 0.17)), _edge_tint)

func _hurdle(center: float, at: float) -> void:
	_piece(center, 0.29, at, Vector3(2.08, 0.55, 0.55), QUILT)
	_piece(center, 0.54, at, Vector3(2.15, 0.086, 0.62), GOLD)
	for side in [-1.0, 1.0]:
		_piece(center + side * 0.92, 0.23, at, Vector3(0.16, 0.49, 0.67), GOLD)
	for i in 3:
		var dx := (float(i) - 1.0) * 0.48
		_piece(center + dx - 0.08, 0.31, at - 0.295, Vector3(0.09, 0.25, 0.052), GOLD, -0.61)
		_piece(center + dx + 0.08, 0.31, at - 0.295, Vector3(0.09, 0.25, 0.052), GOLD, 0.61)

func _arch(center: float, at: float) -> void:
	for side: float in [-1.0, 1.0]:
		var post := center + side * 1.09
		_piece(post, 0.53, at, Vector3(0.29, 1.07, 0.72), QUILT)
		_piece(post, 0.19, at, Vector3(0.34, 0.12, 0.80), _edge_tint)
		_piece(post, 1.91, at, Vector3(0.32, 0.65, 0.77), QUILT)
	_piece(center, 1.39, at, Vector3(2.49, 0.68, 0.81), ARCH)
	_piece(center, 2.12, at + 0.03, Vector3(2.63, 0.18, 1.03), QUILT)
	_piece(center, 2.28, at + 0.06, Vector3(2.31, 0.16, 0.79), _edge_tint)
	_piece(center, Course.ARCH_CLEARANCE + 0.03, at, Vector3(2.53, 0.07, 0.83), _edge_tint)
	for i in 3:
		var dx := (float(i) - 1.0) * 0.51
		_piece(center + dx - 0.073, 1.45, at - 0.434, Vector3(0.09, 0.26, 0.043), Color("#ffe0c6"), 0.59)
		_piece(center + dx + 0.073, 1.45, at - 0.434, Vector3(0.09, 0.26, 0.043), Color("#ffe0c6"), -0.59)

func _gap(center: float, at: float) -> void:
	for side: float in [-1.0, 1.0]:
		var edge_at := at + side * Course.GAP_HALF
		_piece(center, -0.10, edge_at + side * 0.11, Vector3(2.57, 0.19, 0.18), GOLD)
		for i in 3:
			var height := 0.42 + float(posmod(roundi(at) + i, 4)) * 0.18
			_piece(center + (i - 1) * 0.73, -height * 0.5 - 0.24, edge_at + side * 0.16,
				Vector3(0.48, height, 0.39), _body_tint.darkened(0.18))

func _coin_trail(row: int, at: float, hazards: PackedInt32Array) -> void:
	var lane := Course.coin_lane(row, hazards)
	var center := Course.lane_center(lane)
	var altitude := 1.74 if hazards[lane] == Course.Hazard.HURDLE else (0.61 if hazards[lane] == Course.Hazard.ARCH else 0.79)
	var offsets := [-1.33, 0.0, 1.33] if hazards[lane] == Course.Hazard.CLEAR else [0.0]
	for shift: float in offsets:
		var distance := at + shift
		var coin := Node3D.new()
		coin.position = _point(center, altitude, distance)
		add_child(coin)
		var metal := MeshInstance3D.new()
		metal.mesh = coin_mesh
		metal.material_override = _coin_gold
		metal.rotation.x = PI * 0.5
		metal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		coin.add_child(metal)
		var face := MeshInstance3D.new()
		face.mesh = coin_mesh
		face.material_override = _coin_core
		face.rotation.x = PI * 0.5
		face.scale = Vector3(0.67, 1.15, 0.67)
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		coin.add_child(face)
		coins.append({"node": coin, "at": distance, "lateral": center, "y": altitude, "taken": false})

func _border(at: float) -> void:
	for side: float in [-1.0, 1.0]:
		var edge := side * 4.08
		for j in 4:
			var slot := at - 3.75 + j * 2.5
			_piece(edge, -0.45, slot, Vector3(0.30, 0.91, 2.49), QUILT)
			_piece(edge, -0.30, slot, Vector3(0.41, 0.12, 2.49), _edge_tint)
		for shift in [-3.8, 3.8]:
			_piece(edge, 0.22, at + shift, Vector3(0.34, 0.59, 0.36), _body_tint)
			_piece(edge, 0.53, at + shift, Vector3(0.34, 0.08, 0.36), _edge_tint)

func _landmarks(index: int) -> void:
	var at := start + 2.2
	for side: float in [-1.0, 1.0]:
		var side_x := side * 5.18
		_piece(side_x, -1.1, at, Vector3(1.53, 2.2, 1.70), _body_tint)
		_piece(side_x, 0.14, at, Vector3(1.35, 0.29, 1.30), _edge_tint)
		_piece(side_x, 1.08, at, Vector3(0.83, 1.9, 0.91), _body_tint)
		_piece(side_x, 2.01, at, Vector3(0.67, 0.38, 0.68), JADE)
		_piece(side_x, 2.25, at, Vector3(0.92, 0.14, 0.94), QUILT)
		_piece(side_x, -3.3, at - 0.5, Vector3(0.72, 3.2, 0.82), QUILT)
	if posmod(index, 3) == 1:
		for side: float in [-1.0, 1.0]:
			var distant_at := start + 18.0
			var side_x := side * 10.6
			_piece(side_x, -2.7, distant_at, Vector3(2.1, 6.2, 2.48), _body_tint)
			_piece(side_x, 0.54, distant_at, Vector3(2.40, 0.30, 2.62), QUILT)
			_piece(side_x, 1.02, distant_at, Vector3(2.02, 0.70, 2.13), _edge_tint)
			_piece(side_x, 1.66, distant_at, Vector3(1.55, 0.42, 1.81), QUILT)

func _point(lateral: float, height: float, at: float) -> Vector3:
	return Vector3(Course.curve(at) - _origin_x + lateral, height, start - at)

func _piece(lateral: float, height: float, at: float, size: Vector3, tint: Color, roll := 0.0) -> void:
	if not _batches.has(tint):
		_batches[tint] = []
	var basis := Basis.from_euler(Vector3(0, -Course.facing(at), roll))
	_batches[tint].append(Transform3D(basis.scaled_local(size), _point(lateral, height, at)))

func _flush() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	for tint: Color in _batches:
		var poses: Array = _batches[tint]
		var pieces := MultiMesh.new()
		pieces.transform_format = MultiMesh.TRANSFORM_3D
		pieces.mesh = cube
		pieces.instance_count = poses.size()
		for i in poses.size():
			pieces.set_instance_transform(i, poses[i])
		var surface := StandardMaterial3D.new()
		surface.albedo_color = tint
		surface.roughness = 0.76
		if tint == JADE:
			surface.emission_enabled = true
			surface.emission = tint
			surface.emission_energy_multiplier = 0.32
		var view := MultiMeshInstance3D.new()
		view.multimesh = pieces
		view.material_override = surface
		add_child(view)
	_batches.clear()
