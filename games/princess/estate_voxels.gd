extends RefCounted
## Sparse edits over the continuous estate. A missing key means the seeded
## original, an empty string means excavated air. One cell is one metre.
const Geo := preload("res://games/princess/estate_survey.gd")
const BLOCKS := ["soil","stone","coal","iron_ore","wood","plank","brick","glass","torch"]
const LIMIT := 32
const FALL_DELAY := 2.4
const TILE := 128
const SIDES := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]
var cells: Dictionary[Vector3i,String] = {}
var chunks: Dictionary[Vector2i,Dictionary] = {}
var dirty: Dictionary[Vector2i,bool] = {}
var settling: Dictionary[Vector3i,float] = {}
var _tops: Dictionary[Vector2i,int] = {}
var _veins := FastNoiseLite.new()


static func column(cell: Vector3i) -> Vector2i:
	return Vector2i(cell.x,cell.z)


static func tile_key(cell: Vector3i) -> Vector2i:
	return Vector2i(floori(float(cell.x)/TILE),floori(float(cell.z)/TILE))


static func key(cell: Vector3i) -> String:
	return "%d,%d,%d" % [cell.x,cell.y,cell.z]


func restore(value: int, data: Dictionary) -> void:
	for k: Vector2i in chunks: dirty[k] = true
	cells.clear()
	chunks.clear()
	settling.clear()
	_tops.clear()
	_veins.seed = value ^ 0x4dd6d
	_veins.frequency = .138
	_veins.fractal_octaves = 2
	for address in data:
		if not address is String: continue
		var parts := String(address).split(",")
		if parts.size() != 3: continue
		var cell := Vector3i(int(parts[0]),int(parts[1]),int(parts[2]))
		var id: Variant = data[address]
		if not id is String or (id != "" and id not in BLOCKS): continue
		if not Geo.BOUNDS.has_point(Vector2(cell.x,cell.z)) or absi(cell.y - top(column(cell))) > LIMIT: continue
		_write(cell,id)
	for cell: Vector3i in cells:
		_check(cell)
		_check(cell + Vector3i.UP)


func data() -> Dictionary:
	var result := {}
	for cell: Vector3i in cells: result[key(cell)] = cells[cell]
	return result


func top(xz: Vector2i) -> int:
	if not _tops.has(xz):
		if _tops.size() >= 16384: _tops.clear()
		_tops[xz] = floori(Geo.floor_at(Vector2(xz) + Vector2(.5,.5)) - .45)
	return _tops[xz]


func terrain_cell(point: Vector3) -> Vector3i:
	var xz := Vector2i(floori(point.x),floori(point.z))
	return Vector3i(xz.x,top(xz),xz.y)


func original(cell: Vector3i) -> String:
	var depth := top(column(cell)) - cell.y
	if depth < 0: return ""
	if depth < 2: return "soil"
	if depth == 2: return "stone"
	# Three-dimensional mineral seams cross tile boundaries and continue
	# horizontally through a tunnel, independent of the order of excavation.
	var vein := _veins.get_noise_3dv(Vector3(cell))
	if depth >= 5 and vein > .12: return "iron_ore"
	if vein < -.12: return "coal"
	return "stone"


func at(cell: Vector3i) -> String:
	return cells[cell] if cells.has(cell) else original(cell)


func exposed(xz: Vector2i) -> bool:
	return cells.has(Vector3i(xz.x,top(xz),xz.y))


func _write(cell: Vector3i, id: String) -> void:
	var k := tile_key(cell)
	if id == original(cell) and cell.y != top(column(cell)):
		cells.erase(cell)
		if chunks.has(k):
			chunks[k].erase(cell)
			if chunks[k].is_empty(): chunks.erase(k)
	else:
		cells[cell] = id
		if not chunks.has(k): chunks[k] = {}
		chunks[k][cell] = true
	dirty[k] = true
	for side: Vector3i in SIDES:
		var other := tile_key(cell+side)
		if other != k and chunks.has(other): dirty[other] = true


func _check(cell: Vector3i) -> void:
	if at(cell) == "soil" and at(cell + Vector3i.DOWN).is_empty():
		if not settling.has(cell): settling[cell] = FALL_DELAY
	else: settling.erase(cell)


func dig(cell: Vector3i) -> String:
	var id := at(cell)
	if id.is_empty() or top(column(cell))-cell.y >= LIMIT: return ""
	_write(cell, "")
	_check(cell)
	_check(cell + Vector3i.UP)
	return id


func place(cell: Vector3i, id: String) -> bool:
	if id not in BLOCKS or not at(cell).is_empty(): return false
	if absi(cell.y-top(column(cell))) > LIMIT: return false
	var connected := false
	for d: Vector3i in [Vector3i.UP,Vector3i.DOWN,Vector3i.RIGHT,Vector3i.LEFT,Vector3i.FORWARD,Vector3i.BACK]:
		if not at(cell+d).is_empty():
			connected = true
			break
	if not connected: return false
	_write(cell,id)
	_check(cell)
	_check(cell + Vector3i.UP)
	return true


func settle(delta: float, blocked := Callable()) -> bool:
	var changed := false
	for cell: Vector3i in settling.keys():
		if not settling.has(cell): continue
		settling[cell] -= delta
		if settling[cell] > 0.: continue
		settling.erase(cell)
		if at(cell) != "soil": continue
		var destination := cell
		while at(destination + Vector3i.DOWN).is_empty():
			destination += Vector3i.DOWN
			if blocked.is_valid() and blocked.call(destination):
				settling[cell] = .45
				destination = cell
				break
		if destination == cell: continue
		_write(cell,"")
		_write(destination,"soil")
		_check(cell + Vector3i.UP)
		changed = true
	return changed


func excavated(point: Vector3) -> bool:
	var cell := Vector3i(point.floor())
	return cells.has(cell) and cells[cell] == ""
