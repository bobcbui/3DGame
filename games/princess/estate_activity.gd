extends RefCounted

const World:=preload("res://games/princess/princess_world.gd")
const Bag:=preload("res://scripts/space_inventory.gd")
const Net:=preload("res://games/princess/space_room.gd")
var game

func setup(session) -> void:
	game=session

func here() -> Vector2:
	return Vector2(game.player.position.x,game.player.position.z)

func local_id() -> String:
	return game.inventory.player_id()

func name_of(id: String) -> String:
	if id==local_id(): return str(game.character_data.name)
	return str(game.room.members.get(id,{}).get("name","访客"))

func host_world() -> bool:
	return game.room.mode in [Net.Mode.SOLO,Net.Mode.HOST]

func ride() -> int:
	return 2 if game.activities.car else int(game.mounted)

func ground(p: Vector2) -> Vector3:
	return game.estate.ground(p)

func action(title: String,callback: Callable,enabled:=true) -> Button:
	var button: Button=game.hud._shortcut(title,"","",callback)
	button.disabled=not enabled
	game.hud._page_body.add_child(button)
	return button

func paragraph(line: String) -> void:
	game.hud._page_body.add_child(game.hud._paragraph(line,15))

func note(line: String) -> void:
	game._note(line)

func navigate(p: Vector2,title: String) -> void:
	game.hud._waypoints[0]=p
	game._show("")
	note("已标记"+title)

func ask(kind: String,values: Dictionary={}) -> void:
	game.activities.request(game,"manor_"+kind,values)

func share(kind: String,values: Dictionary) -> void:
	if game.room.mode==Net.Mode.HOST: game.room.broadcast_activity("manor_"+kind,values)

func refresh(page: String) -> void:
	if game._page==page: game._show(page)

func prop(asset: PackedScene,p: Vector2,yaw:=0.0,scale_factor:=1.0) -> Node3D:
	return World.Landmark.place(game.estate.outside,asset,ground(p),yaw,scale_factor)

func label_at(title: String,p: Vector2,height:=2.0,range_m:=20.0) -> Label3D:
	return game.estate._placard(game.estate.outside,title,ground(p)+Vector3.UP*height,Color("ffedba"),range_m)

static func point(row: Array) -> Vector2:
	return Vector2(float(row[0]),float(row[1]))

static func coords(p: Vector2) -> Array:
	return [snappedf(p.x,.05),snappedf(p.y,.05)]
