extends SceneTree
## Sample actual collision triangles at rotated corners, inside rooms and
## across each doorstep. Checking elevation(center) alone misses edge slopes.

const Geo := preload("res://games/princess/estate_survey.gd")
const Pads := Geo.Foundations
const Atlas := Geo.Atlas

var worst := 0.0
var samples := 0
var errors := 0

func _initialize() -> void:
	var squares := {}
	for row: Array in Pads.SITES:
		var id := int(row[0])
		var plaza := Atlas.position_of(id)
		var center := plaza+(row[1] as Vector2)
		_check_plot(str(id),center,row[3],row[2])
		if id in [14,34,36,40,85,88]:
			squares[id] = true
			for step in 11:
				_compare("street %d" % id,plaza.lerp(center,step*.1),Geo.floor_at(plaza))
	_check_plot("highland",Atlas.to_world(Vector2(720,230)),Vector2(7,6),.24)
	_check_plot("canyon",Atlas.to_world(Vector2(943,350)),Vector2(4,3.5),.48)
	var mill: Array = Pads.River.data.mill
	_check_plot("river mill",Atlas.to_world(Vector2(mill[0],mill[1])),Vector2(5.4,6.2),0.0)
	var wheel := Atlas.position_of(76)+Pads.IRIS_MILL+Vector2(7.53,.4)
	if Atlas.water_kind(wheel)==Atlas.WATER_NONE or Geo.floor_at(wheel)>Atlas.water_level(wheel)-.5:
		errors += 1
	for bridge: Atlas.Crossing in Atlas.crossings():
		for edge: Vector3 in [bridge.grade[0],bridge.grade[-1]]:
			_compare(bridge.title,Vector2(edge.x,edge.z),edge.y,false)
	if errors:
		push_error("%d uneven or flooded points, worst deviation %.4f m" % [errors,worst])
		quit(1)
		return
	print("ESTATE_FOUNDATIONS_OK plots=%d streets=%d samples=%d worst_m=%.5f" %
		[Pads.SITES.size()+3,squares.size(),samples,worst])
	quit()

func _check_plot(label: String, center: Vector2, half: Vector2, yaw: float) -> void:
	var y := Geo.floor_at(center)
	for u: float in [-1.0,-.5,0.0,.5,1.0]:
		for v: float in [-1.0,-.5,0.0,.5,1.0]:
			_compare(label,center+Vector2(u*half.x,v*half.y).rotated(-yaw),y)
		_compare(label,center+Vector2(u,half.y+1.2).rotated(-yaw),y)

func _compare(label: String, p: Vector2, y: float, require_dry := true) -> void:
	var actual := Geo.floor_at(p)
	var delta := absf(y-actual)
	samples += 1
	worst = maxf(worst,delta)
	if delta>.02 or not Geo.playable(p) or (require_dry and Geo.wading_depth(p)>0.0):
		errors += 1
		if errors<10: print(label," at ",p," expected ",y," actual ",actual," water ",Geo.wading_depth(p))
