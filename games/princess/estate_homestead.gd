extends RefCounted
const Kit := preload("res://games/princess/estate_modules.gd")
const Room := preload("res://games/princess/space_room.gd")
const MAX_PARTS := 512
var game
var rows := {}
var models := {}
var reserve := 0
var editing := false
var selected := 0
var turn := 0
var ghost: MeshInstance3D
var elapsed := 0.
var update_left := 0.
var hint := ""
var revision := 0

func setup(session) -> void:
	game = session
	ghost = Kit.display(game.estate.outside,"floor")
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(.3,.97,.87,.46)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.hide()

func data() -> Dictionary:
	return {"parts":rows,"reserve":reserve,"revision":revision}

func restore(state: Dictionary) -> void:
	rows = state.get("parts",{}).duplicate(true)
	reserve = int(state.get("reserve",0))
	revision = int(state.get("revision",0))
	sync()

func sync() -> void:
	for key in models.keys():
		if not rows.has(key) or models[key].get_meta("row")!=rows[key]:
			models[key].free()
			models.erase(key)
	for key in rows:
		if models.has(key): continue
		var node := Kit.build(game.estate,rows[key])
		node.set_meta("row",rows[key].duplicate())
		models[key] = node
	update_left = 0.

func occupied(point: Vector2) -> bool:
	return rows.has(address(point.snapped(Vector2.ONE*3),"base"))

static func address(point: Vector2,kind: String) -> String:
	return "%s/%d/%d" % [kind,roundi(point.x*2),roundi(point.y*2)]

func destination() -> Vector2:
	return (Vector2(game.player.position.x,game.player.position.z)+Vector2(-sin(game.yaw),-cos(game.yaw))*3.).snapped(Vector2.ONE*3)

func proposal(p: Vector2,i: int,r: int) -> Dictionary:
	var base := address(p,"base")
	var y: float = game.estate.ground(p).y+.08
	if rows.has(base):
		y = rows[base].y
	elif i in [0,5,6]:
		for x in [-1.5,0.,1.5]:
			for z in [-1.5,0.,1.5]:
				y = maxf(y,game.estate.ground(p+Vector2(x,z)).y+.06)
		if i==0:
			for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				var next: Dictionary = rows.get(address(p+d*3,"base"),{})
				if next.get("id")=="floor":
					y = next.y
					break
	var center := p
	var key := base
	if i in [1,2,3]:
		center += Vector2(0,1.5).rotated(-r*PI*.5)
		key = address(center,"edge")
	elif i==4: key = address(center,"roof")
	return {"id":Kit.PARTS[i],"base":base,"key":key,"x":center.x,"z":center.y,"y":y,"turn":r}

func save(cost: Dictionary) -> bool:
	revision += 1
	if not game.sandbox.commit(cost): return false
	sync()
	return true

func edit(actor: String,p: Vector2,i: int,r: int,remove: bool,version: int) -> String:
	var room: Room = game.room
	if room.mode not in [Room.Mode.SOLO,Room.Mode.HOST]: return "请等待房主确认"
	var guest: bool = actor!=game.inventory.player_id()
	if guest and (room.mode!=Room.Mode.HOST or not room.members.get(actor,{}).get("build",false)): return "尚未取得共建权限"
	if i<0 or i>=Kit.PARTS.size() or r<0 or r>=4 or not p.is_finite() or p!=p.snapped(Vector2.ONE*3): return "位置无效"
	if version!=revision: return "地块已变动，请重新确认"
	var origin: Vector3 = game.player.position
	if guest:
		var state: Array = room.positions.get(actor,[])
		if state.is_empty() or state[2]!=0: return "请下车或下马"
		origin = state[0]
	if Vector2(origin.x,origin.z).distance_to(p)>5.5 or not game.Estate.Geo.BOUNDS.has_point(p): return "距离过远"
	var row := proposal(p,i,r)
	if absf(origin.y-row.y)>3.: return "高度不合适"
	var cost := {}
	if remove:
		if not rows.has(row.key) or rows[row.key].id!=row.id: return "请选中对应构件"
		var old: Dictionary = rows[row.key]
		if guest and old.owner!=actor: return "只能拆除自己建造的构件"
		if i in [1,2,3] and rows.has(old.base.replace("base/","roof/")):
			var supports := 0
			for part in rows.values():
				if part.base==old.base and part.id in ["wall","window","entrance"]: supports += 1
			if supports<=1: return "请先拆除屋顶"
		if i==0:
			for piece in rows.values():
				if piece.base==row.base and piece.key!=row.key: return "请先拆除墙体与屋顶"
		if old.get("hen",false) or old.get("ready",0)>0: return "请先收获或安置母鸡"
		if old.shared: reserve += Kit.PRICE[i]
		else: cost["plank"] = Kit.PRICE[i]
		rows.erase(row.key)
	else:
		if rows.size()>=MAX_PARTS or rows.has(row.key): return "该位置已占用或达到构件上限"
		if i in [1,2,3,4]:
			if rows.get(row.base,{}).get("id")!="floor": return "先铺设木地板"
			if i==4:
				var support := false
				for piece in rows.values():
					if piece.base==row.base and piece.id in ["wall","window","entrance"]: support = true
				if not support: return "屋顶需要墙体支撑"
		else:
			if not game.sandbox.allowed(p,2.12) or game.sandbox.timber.rooted(p,2.2): return "请选择平整空地"
			for x in range(-2,2):
				for z in range(-2,2):
					var q := p+Vector2(x+.5,z+.5)
					var gap: float = row.y-game.estate.ground(q).y
					if gap<.005 or gap>.63 or game.sandbox.vox.exposed(Vector2i(q.floor())): return "请避开坡地与矿坑"
					var cell: Vector3i = game.sandbox.vox.terrain_cell(Vector3(q.x,0,q.y))
					for h in range(1,5):
						if not game.sandbox.vox.at(cell+Vector3i.UP*h).is_empty(): return "请移开方块"
			if i==0:
				for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					var next: Dictionary = rows.get(address(p+d*3,"base"),{})
					if next.get("id")=="floor" and not is_equal_approx(next.y,row.y): return "相邻地板高度不同"
		if i in [1,2,3,6]:
			var occupants := [game.player.position]
			for state in room.positions.values(): occupants.append(state[0])
			for at: Vector3 in occupants:
				var local := (Vector2(at.x,at.z)-Vector2(row.x,row.z)).rotated(r*PI*.5)
				if absf(local.x)<1.88 and absf(local.y)<(.52 if i!=6 else 1.8): return "请让开施工位置"
		if guest:
			if reserve<Kit.PRICE[i]: return "共建木板不足，请房主按 F8 划拨"
			reserve -= Kit.PRICE[i]
		else:
			if game.sandbox.craft.count("plank")<Kit.PRICE[i]: return "请按 U 制作木板"
			cost["plank"] = -Kit.PRICE[i]
		row["owner"] = actor
		row["shared"] = guest
		rows[row.key] = row
	return "" if save(cost) else "存档写入失败"

func choose(slot: int) -> void:
	if editing and slot>=0 and slot<Kit.PARTS.size():
		selected = slot
		update_left = 0.
		update_panel()

func update_panel() -> void:
	if not editing:
		game.hud.update_modules(false,selected,0)
		return
	var available: int = reserve if game.room.mode==Room.Mode.GUEST else game.sandbox.craft.count("plank")
	game.hud.update_modules(editing,selected,available)
	game.hud.controls_tip.text = "滚轮或 1–7 选件 · R 旋转\n右键建造 · 左键拆除\n房主 F8 划拨 · Shift + F8 收回\nF7 退出建房"

func handle(event: InputEvent) -> bool:
	if not game._locked: return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_F7 and game.sandbox.available() and not game.indoors:
			if not game.room.can_build():
				game._note("请先向房主申请共建权限")
				return true
			if not game.sandbox.active: game.sandbox.toggle()
			set_editing(not editing)
			return true
		if not editing: return false
		if key in [KEY_N,KEY_ESCAPE]:
			set_editing(false)
		elif key>=KEY_1 and key<=KEY_7: choose(key-KEY_1)
		elif key==KEY_R: turn = (turn+1)%4
		elif key==KEY_F8 and game.room.mode in [Room.Mode.HOST,Room.Mode.SOLO]:
			var amount := -reserve if event.shift_pressed else 4
			if amount!=0 and (amount<0 or game.sandbox.craft.count("plank")>=amount):
				reserve += amount
				save({"plank":-amount})
			else: game._note("请检查木板数量")
		else: return key in [KEY_F,KEY_8,KEY_9]
		update_left = 0.
		return true
	if editing and event is InputEventMouseButton:
		if event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				choose(posmod(selected+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),7))
				update_left = 0.
			elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				game.room.request_module(destination(),selected,turn,event.button_index==MOUSE_BUTTON_LEFT,revision)
		return true
	return false

func set_editing(value: bool) -> void:
	editing = value
	game.sandbox.held = false
	ghost.visible = value
	update_left = 0.
	game._refresh()

func nearby() -> Dictionary:
	if not is_instance_valid(game.room) or editing or game.indoors or not game.sandbox.available() or game.room.mode not in [Room.Mode.SOLO,Room.Mode.HOST]: return {}
	var best := 2.8
	var result := {}
	for key in rows:
		if rows[key].id not in ["garden","coop"]: continue
		var distance: float = game.player.position.distance_to(models[key].position)
		if distance<best:
			best = distance
			result = rows[key]
	return result

func prompt(row: Dictionary) -> String:
	var field: bool = row.id=="garden"
	if row.get("ready",0)>0:
		var seconds := ceili(float(row.ready)-Time.get_unix_time_from_system())
		if seconds>0: return ("小麦生长" if field else "母鸡产蛋")+" · %d 秒" % seconds
		return "F  收割小麦" if field else "F  收取鸡蛋"
	if field: return "F  播种 · 麦种 × 1"
	return "F  喂麦 · 蹲下按 F 收回母鸡" if row.get("hen",false) else "F  放养母鸡"

func tend(row: Dictionary) -> bool:
	var now := Time.get_unix_time_from_system()
	var changes := {}
	if row.get("ready",0)>0:
		if now<row.ready:
			game._note(prompt(row))
			return true
		changes = {"grain":5,"seed":1} if row.id=="garden" else {"egg":2}
		row["ready"] = 0
	else:
		var item := "seed"
		if row.id=="coop": item = "grain" if row.get("hen",false) else "hen"
		if item=="grain" and game._crouched:
			changes["hen"] = 1
			row["hen"] = false
		else:
			if game.sandbox.craft.count(item)<1:
				game._note("需要"+game.sandbox.Hand.Craft.NAMES[item]+" · 可前往城堡水果店")
				return true
			changes[item] = -1
			if item=="hen": row["hen"] = true
			else: row["ready"] = now+(60. if item=="seed" else 45.)
	if save(changes): game._note("已收获" if changes.has("egg") or changes.has("seed") and changes.seed>0 else "农场已更新")
	return true

func tick(delta: float) -> void:
	elapsed += delta
	update_left -= delta
	if update_left>0: return
	update_left = .07 if editing else .25
	if editing and (not game.sandbox.active or not game.room.can_build() or game.indoors): set_editing(false)
	if editing:
		var row := proposal(destination(),selected,turn)
		ghost.mesh = Kit.mesh(row.id)
		ghost.position = Vector3(row.x,row.y,row.z)
		ghost.rotation.y = turn*PI*.5
		hint = "%d · %s　木板 × %d　共建库存 %d\n滚轮选件 · R 旋转 · 右键建造 · 左键拆除 · F7 退出" % [selected+1,Kit.TITLES[selected],Kit.PRICE[selected],reserve]
		game.hud.task.text = hint
		update_panel()
	for key in models:
		var node: Node3D = models[key]
		if node.position.distance_squared_to(game.player.position)>3600: continue
		var row: Dictionary = rows[key]
		if row.id=="garden" and node.has_node("Wheat"):
			node.get_node("Wheat").scale.y = clampf(1.-(row.ready-Time.get_unix_time_from_system())/60.,.16,1.)
		if row.id=="coop" and node.has_node("Hen"):
			var hen := node.get_node("Hen") as Node3D
			hen.position.x = sin(elapsed)*.64
			hen.rotation.y = cos(elapsed)*1.5
			hen.rotation.x = maxf(0.,sin(elapsed*3.))*.45
