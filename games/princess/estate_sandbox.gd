extends RefCounted

const Hand := preload("res://games/princess/estate_hand.gd")
const Layer := preload("res://games/princess/estate_voxel_mesh.gd")
const Vox := Layer.Voxels
const Geo := Vox.Geo
const REACH := 5.5
var game
var home := preload("res://games/princess/estate_homestead.gd").new()
var craft: Hand.Craft
var hand := Hand.new()
var timber := preload("res://games/princess/estate_timber.gd").new()
var vox := Vox.new()
var patch := Layer.new(vox)
var drops := []
var visuals := Node3D.new()
var cleared := Vector2.INF
var mask: ImageTexture
var active := false
var index := 0
var held := false
var delay := 0.
var was_stowed := false

func prepare(session) -> void:
	game = session
	craft = Hand.Craft.new(game.inventory)
	home.setup(game)
	var saved := craft.world()
	timber.setup(game,saved.get("trees",{}))
	game.estate.outside.add_child(visuals)
	# Wait for the lighting pool and terrain stream before restoring structures.

func attach() -> void:
	game.estate.stream.terrain_ready.connect(patch.rebuild)
	restore(craft.world())

func restore(saved: Dictionary) -> void:
	home.restore(saved.get("home",{}))
	vox.restore(Geo.world_plan.world_seed,saved.get("cells",{}))
	timber.restore(saved.get("trees",{}))
	drops = saved.get("drops",[]).duplicate(true)
	if game.estate.stream: patch.refresh(game.estate.stream)
	show_drops()

func data() -> Dictionary:
	return {"home":home.data(),"trees":timber.data(),"cells":vox.data(),"drops":drops}

func commit(cost := {}) -> bool:
	if game.room.mode not in [game.Room.Mode.SOLO,game.Room.Mode.HOST]: return false
	if not craft.apply(cost,data()):
		restore(craft.world())
		game._note("无法保存，已撤回本次操作")
		return false
	patch.refresh(game.estate.stream)
	game.room.publish_sandbox()
	show_drops()
	refresh()
	return true

# The patch follows the player. Only edits and crossings of its inner margin
# upload an R8 texture. No terrain resampling is required for individual blades.
func clear_grass() -> void:
	var meadow = game.estate.stream.meadow
	if not meadow: return
	var point := Vector2(game.player.position.x,game.player.position.z)
	if cleared.distance_squared_to(point)<14.*14.: return
	cleared = point.floor()
	if home.rows.is_empty() and vox.cells.is_empty():
		meadow._paint.set_shader_parameter("has_edits",false)
		game.estate.stream.cover.set_shader_parameter("has_edits",false)
		return
	var img := Image.create(96,96,false,Image.FORMAT_R8)
	var corner := Vector2i(cleared)-Vector2i(48,48)
	var rect := Rect2i(corner,Vector2i(96,96))
	for cell: Vector3i in vox.cells:
		var column := Vox.column(cell)
		if rect.has_point(column) and cell.y>=vox.top(column):
			img.set_pixelv(column-corner,Color.WHITE)
	for row in home.rows.values():
		if row.id not in ["floor","garden","coop","entrance"]: continue
		var footprint := Rect2i(Vector2i(row.x,row.z)-Vector2i(2,2),Vector2i(4,4)).intersection(rect)
		if footprint.has_area(): img.fill_rect(Rect2i(footprint.position-corner,footprint.size),Color.WHITE)
	if not mask: mask = ImageTexture.create_from_image(img)
	else: mask.update(img)
	for material: ShaderMaterial in [meadow._paint,game.estate.stream.cover]:
		material.set_shader_parameter("edits",mask)
		material.set_shader_parameter("edit_origin",Vector2(corner))
		material.set_shader_parameter("has_edits",true)

func show_drops() -> void:
	cleared = Vector2.INF
	for child in visuals.get_children(): child.free()
	for row in drops:
		var model := Hand.model_for(row.item)
		if model is GeometryInstance3D: model.visibility_range_end = 54.
		model.position = Vector3(row.x,row.y,row.z)
		model.scale *= 1.45
		visuals.add_child(model)

func item() -> String:
	return craft.hotbar()[index]

func refresh() -> void:
	var id := item()
	hand.equip(game,id if active and craft.count(id)>0 else "")
	game.hud.update_hotbar(index,active)
	if game._page in ["bag","craft"]: game._show(game._page)

func select(slot: int) -> void:
	if slot < 0 or slot >= 9: return
	index = slot
	held = false
	refresh()

func assign(slot: int, id: String) -> void:
	if craft.set_slot(slot,id): select(slot)

func make(id: String) -> void:
	if craft.craft(id):
		game._note("制成 · "+Hand.Craft.NAMES[id])
		refresh()

func available() -> bool:
	return not (game.swim.active or game.mounted or game.activities.car or game._private_scene() or game.underground or game.building or game.outings.tool_active() or game._in_transit())

func toggle() -> void:
	held = false
	active = not active
	game._sync_lock()
	if active:
		was_stowed = game.holstered
		game._clear_weapon_input()
		game._set_holstered(true)
	else:
		hand.equip(game,"")
		if not was_stowed: game._set_holstered(false)
	refresh()
	game._refresh()

func input(event: InputEvent) -> bool:
	if home.handle(event): return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_T and game._locked and in_mine() and not game.underground:
			game._rescue()
			game._note("已离开矿坑")
			return true
		if key == KEY_N and game._locked and available():
			toggle()
			return true
		if key >= KEY_1 and key <= KEY_9 and (game._page=="bag" or (active and game._locked)):
			select(key-KEY_1)
			return true
		if active and key in [KEY_Z]: return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed: held = false
	if not active or not event is InputEventMouseButton or not game._locked: return false
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed: select(posmod(index+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),9))
		MOUSE_BUTTON_LEFT: held = event.pressed
		MOUSE_BUTTON_RIGHT:
			if event.pressed: use(true)
		_: return false
	return true

func tick(delta: float) -> void:
	if active and (not available() or not game.holstered): toggle()
	if not game._locked: held = false
	delay = maxf(0.,delay-delta)
	if active and held and delay<=0.:
		use(false)
		delay = .5
	clear_grass()
	home.tick(delta)
	timber.step(delta)
	if game.room.mode in [game.Room.Mode.SOLO,game.Room.Mode.HOST] and vox.settle(delta,blocked):
		commit()

func in_mine() -> bool:
	return vox.excavated(game.player.position+Vector3.UP*.25)

func blocked(cell: Vector3i) -> bool:
	var bounds := AABB(Vector3(cell)-Vector3(.4,1.8,.4),Vector3(1.8,2.8,1.8))
	if bounds.has_point(game.player.position): return true
	for row in game.room.positions.values():
		if bounds.has_point(row[0]): return true
	return false

func target() -> Dictionary:
	var camera: Camera3D = game.camera
	var from := camera.global_position
	var dir := -camera.global_basis.z
	var length := from.distance_to(game.player.position)+REACH
	var query := PhysicsRayQueryParameters3D.create(from,from+dir*length,1,[game.player.get_rid()])
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	var tree := timber.target(from,dir,from.distance_to(hit.position) if hit else length)
	if tree and game.player.position.distance_to(tree.position)<=REACH: return tree
	if not hit or game.player.position.distance_to(hit.position)>REACH: return {}
	var body: Node = hit.collider
	if body.name not in [&"Floor",&"EstateBlocks"] or body.get_parent().get_parent()!=game.estate.stream: return {}
	var cell := vox.terrain_cell(hit.position) if body.name==&"Floor" else Vector3i((hit.position-hit.normal*.02).floor())
	return {"cell":cell,"position":hit.position,"side":Vector3i.UP if body.name==&"Floor" else Vector3i(hit.normal.round())}

func allowed(p: Vector2, radius := .72) -> bool:
	return Geo.playable(p) and Geo.wading_depth(p)<=0 and game.estate.room_at(p).is_empty() and game.estate.protection_at(p,radius).is_empty() and game.construction.nearest(p,radius+1.).is_empty()

func eat(id: String) -> bool:
	if id not in Hand.Craft.FOOD_HEAL: return false
	if game.health>=100 and game.combat.endurance>=100.: return false
	if not craft.consume(id): return false
	game.health=mini(100,game.health+int(Hand.Craft.FOOD_HEAL[id]))
	game.combat.endurance=minf(100.,game.combat.endurance+30.)
	return true

func use(place: bool) -> void:
	if game.indoors or not available(): return
	var id := item()
	if id!="" and craft.count(id)==0:
		game._note("背包中没有"+Hand.Craft.NAMES[id])
		return
	if place and id in Hand.Craft.QUICK_ITEMS:
		if eat(id): refresh()
		return
	var hit := target()
	if not hit:
		game._note("请对准近处的树干或地面")
		return
	if not game.room.mode in [game.Room.Mode.SOLO,game.Room.Mode.HOST]:
		game._note("地形与林木由房主管理")
		return
	act(hit,id,place)

func act(hit: Dictionary,id: String,place: bool) -> void:
	var loot := {}
	var cost := {}
	var at: Vector3 = hit.position
	if hit.has("id"):
		if place or id!="axe":
			game._note("选择斧头砍树")
			return
		loot = timber.fell(hit.id)
		if loot.is_empty(): return
	else:
		var cell: Vector3i = hit.cell
		if place: cell += hit.side
		var point := Vector2(cell.x+.5,cell.z+.5)
		if not allowed(point) or timber.rooted(point) or home.occupied(point):
			game._note("请避开道路、树根、水域与建筑")
			return
		if place:
			if blocked(cell): return
			if id=="sapling":
				if cell.y!=vox.top(Vox.column(cell))+1 or not timber.plant(at): return
			elif not vox.place(cell,id):
				game._note("请选择建材并贴着地面或已有方块放置")
				return
			cost[id] = -1
		else:
			if id not in ["pickaxe","shovel","spade",""] or (id!="pickaxe" and vox.at(cell)!="soil"):
				game._note("请用木镐挖掘")
				return
			var mined := vox.dig(cell)
			if mined.is_empty(): return
			loot[mined] = 1
			at = Vector3(cell)+Vector3(.5,.05,.5)
	for material: String in loot:
		if loot[material]<=0: continue
		drops.append({"item":material,"amount":loot[material],"x":at.x,"y":at.y+.12,"z":at.z})
		at.x += .32
	if commit(cost):
		hand.swing(game)
		if loot: game._note("靠近掉落物按 F 拾取")

func pickup() -> bool:
	if not game.room.can_build() or game.room.mode==game.Room.Mode.GUEST: return false
	var loot := {}
	for i in range(drops.size()-1,-1,-1):
		var row: Dictionary = drops[i]
		if game.player.position.distance_to(Vector3(row.x,row.y,row.z))>3.2: continue
		loot[row.item] = loot.get(row.item,0)+int(row.amount)
		drops.remove_at(i)
	if not loot: return false
	if commit(loot):
		var lines := PackedStringArray()
		for id in loot: lines.append("%s × %d" % [Hand.Craft.NAMES[id],loot[id]])
		game._note("拾取 · "+"  ".join(lines))
	return true
