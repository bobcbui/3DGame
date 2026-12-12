extends Node3D
## Validates the same ground and footprints for local edits and room requests.

const Inventory := preload("res://scripts/space_inventory.gd")
const Estate := preload("res://games/princess/princess_world.gd")
const PROPS := {
	Inventory.PERSONAL_SWORD: {"asset": preload("res://games/princess/assets/royal_sword.glb"), "radius": .39, "height": 1.16},
	Inventory.CRYSTAL_CARBINE: {"asset": preload("res://games/shooter/assets/models/carbine.scn"), "radius": .4, "height": .52},
	Inventory.SETTEE: {"asset": preload("res://games/princess/assets/lakeside_settee.glb"), "radius": .95, "height": 1.1},
	Inventory.DESK: {"asset": preload("res://games/princess/assets/lakeside_desk.glb"), "radius": .84, "height": .9},
	Inventory.TROPHY: {"asset": preload("res://games/princess/assets/lakeside_trophy.glb"), "radius": .38, "height": .8},
	Inventory.CRYSTAL: {"asset": preload("res://games/princess/assets/lakeside_core.glb"), "radius": .45, "height": 1.1},
	Inventory.SHED: {"asset":preload("res://games/princess/assets/field_serpent_shed.glb"),"radius":.40,"height":.55},
	Inventory.QUARTZ: {"asset":preload("res://games/princess/assets/field_red_quartz.glb"),"radius":.44,"height":.72},
	Inventory.LAMP: {"asset": Estate.STONE_LAMP, "radius": .25, "height": Estate.GARDEN_LAMP_HEIGHT},
	Inventory.PAVILION: {"asset": preload("res://games/cultivation/assets/models/yunling_pavilion.glb"), "radius": 2.85, "height": 2.75},
}
const MAX_PLACEMENTS := 200
const WRITE_FAILED := "存档写入失败，稍后重试"

var estate: Estate
var inventory: Inventory
var rows := {}
var models: Dictionary[String, Node3D] = {}
var preview: Node3D
var preview_item := ""
var preview_tint := StandardMaterial3D.new()
static var specimen_paints := {}

static func placement_reach(item: String) -> float:
	return 1.9 + float(PROPS[item].radius)

func setup(world: Estate, store: Inventory) -> void:
	estate = world
	inventory = store
	apply_snapshot(store.data.placements)

func make_row(item_id: String, owner: String, point: Vector2, facing: float, details := {}) -> Dictionary:
	var stand := ""
	if details.get("upper",false) != true:
		if point.distance_to(Estate.STAND)<.6: stand="trophy"
		elif point.distance_to(Estate.GUN_STAND)<.6: stand="firearm"
		elif point.distance_to(Estate.BLADE_STAND)<.6: stand="arms"
	var row := {"item": item_id, "owner": owner, "room": estate.room_at(point), "stand": stand, "exhibit": not stand.is_empty(), "x": point.x, "z": point.y, "yaw": wrapf(facing, -PI, PI)}

	if details.get("upper",false) == true:
		row.upper = true
		row.room = Estate.Villa.room_name(Estate.castle_local(point),Estate.Villa.level_y)
	if item_id in Inventory.Specimens.ITEMS:
		row.piece=Inventory.Specimens.clean(details.get("piece",{}),item_id)
		row.plaque=Inventory.Specimens.inscription(details.get("plaque",row.piece.get("plaque","")))
		if not row.piece.is_empty():
			row.piece.plaque=row.plaque
			row.piece.yaw=row.yaw
	return row

static func placement_id(actor: String, operation: String) -> String:
	return (actor + operation).sha256_text().left(32)

func position_of(row: Dictionary) -> Vector2:
	var stored := Vector2(float(row.get("x", INF)),float(row.get("z", INF)))
	return Estate.CASTLE_SITE-stored if _old_castle_placement(row,stored) else stored

func _old_castle_placement(row: Dictionary, stored: Vector2) -> bool:
	# Earlier saves stored interior furniture at the mainland castle coordinates.
	if row.get("upper",false) == true:
		return Estate.Villa.upstairs(stored,Estate.Villa.level_y)
	var former_room := Estate.castle_ground_room(stored)
	return not former_room.is_empty() and row.get("room","") == former_room

func error_at(item: String, point: Vector2, ignore := "", upper := false) -> String:
	if not PROPS.has(item) or not point.is_finite():
		return "无法识别这个摆件或落点"
	var radius: float = PROPS[item].radius
	var inset := -radius-.3
	var inside_build_area := (
		Estate.Geo.GROUNDS.grow(inset).has_point(point)
		or Estate.Geo.ISLAND_GROUNDS.grow(inset).has_point(point)
		or Estate.Geo.LAKE_HEADLAND.grow(inset).has_point(point)
	)
	if not inside_build_area or Estate.Geo.on_road(point,Estate.Geo.LAKE_BRIDGE_PATH,Estate.Geo.BRIDGE_HALF_WIDTH+radius):
		return "这个位置已超出庄园范围"
	var ground_height := estate.ground(point).y
	if ground_height < 1.2 or Estate.Geo.floor_normal(point).y < .89:
		return "请找一块干燥且较平整的地面"
	for i in 8:
		var sample := point + Vector2.from_angle(i * TAU / 8.0) * radius
		if absf(estate.ground(sample).y - ground_height) > .35:
			return "摆件占地超出平整地面"
	var protected := estate.protection_at(point, radius, upper)
	var exhibit := not upper and point.distance_to(Estate.STAND)<.6 and item in Inventory.Specimens.ITEMS
	if item in [Inventory.PERSONAL_SWORD,Inventory.CRYSTAL_CARBINE]:
		var stand := Estate.GUN_STAND if item==Inventory.CRYSTAL_CARBINE else Estate.BLADE_STAND
		if upper or point.distance_to(stand)>.35: return "请到一楼对应的武器展台陈列"
		exhibit=true
	if not protected.is_empty() and not exhibit:
		return protected
	for id: String in rows:
		if id == ignore:
			continue
		var existing: Dictionary = rows[id]
		if bool(existing.get("upper",false)) != upper: continue
		if point.distance_to(position_of(existing)) < radius + float(PROPS[existing.item].radius) + .30:
			return "这个位置已有摆件"
	return ""

func apply_snapshot(saved: Dictionary) -> void:
	var next := {}
	for id: String in saved:
		if Inventory.valid_id(id) and saved[id] is Dictionary:
			var row: Dictionary = saved[id]
			var angle: Variant = row.get("yaw")
			if PROPS.has(row.get("item")) and (angle is float or angle is int) and is_finite(float(angle)) \
				and Inventory.valid_id(str(row.get("owner", ""))) and Estate.BOUNDS.has_point(position_of(row)):
				next[id] = row.duplicate()
	for id: String in models.keys():
		if not next.has(id):
			remove_child(models[id])
			models[id].queue_free()
			models.erase(id)
	for id: String in next:
		var row: Dictionary = next[id]
		if not models.has(id):
			var model := Node3D.new()
			model.name = "Placement_" + id
			var prop: Dictionary = PROPS[row.item]
			if row.item==Inventory.CRYSTAL_CARBINE:
				var rifle:=preload("res://games/shooter/shooter_weapon_model.gd").make("crystal_carbine")
				rifle.rotation=Vector3(.18,PI*.5,0)
				rifle.position.y=1.14
				model.add_child(rifle)
			else:
				var asset:=Estate.Landmark.place(model,prop.asset,Vector3.ZERO)
				if row.item==Inventory.PERSONAL_SWORD:
					asset.position.y=1.40
					asset.rotation.z=.36
			style_specimen(model,int(row.get("piece",{}).get("pattern",0)))

			var width := float(prop.radius) * 1.22
			if row.item == Inventory.PAVILION:
				for x: float in [-1.6, 1.6]:
					for z: float in [-1.6, 1.6]:
						estate.solid(model, Vector3(x, .95, z), Vector3(.35, 1.9, .35))
			else:
				estate.solid(model, Vector3(0, float(prop.height) * .5, 0), Vector3(width, prop.height, width))
			add_child(model)
			if row.item == Inventory.LAMP and estate.lighting:
				estate.lighting.register_lantern(model, true)
			models[id] = model
		models[id].position = estate.furnishing_base(position_of(row),row.get("upper",false) == true) + Vector3.UP * (1.0 if row.item in Inventory.Specimens.ITEMS and row.get("exhibit",false) else .04)
		var stored := Vector2(float(row.x),float(row.z))
		models[id].rotation.y = float(row.yaw)+(PI if _old_castle_placement(row,stored) else 0.0)
		var label := models[id].get_node_or_null("SpecimenName") as Label3D
		if row.item in Inventory.Specimens.ITEMS and row.get("stand","")=="trophy":
			if not label:
				label=estate._placard(models[id],"",Vector3(0,-.20,0),Color("ffe4ae"),5)
				label.name="SpecimenName"
			label.text=str(row.get("plaque","")) if not str(row.get("plaque","")).is_empty() else Inventory.ITEMS[row.item].title
		elif label: label.queue_free()
	rows = next

func edit(kind: String, actor: String, operation: String, item: String, point: Vector2, facing: float, local: bool, details := {}) -> String:
	var key := actor+"/"+operation
	if inventory.data.outcomes.has(key): return str(inventory.data.outcomes[key])
	if not Inventory.valid_id(actor) or not Inventory.valid_id(operation): return "无效的建造操作"
	var next := inventory.snapshot()
	var reason := _apply_edit(next,kind,actor,operation,item,point,facing,local,details)
	if not reason.is_empty():
		if local: return reason
		next=inventory.snapshot()
	next.outcomes[key]=reason
	if inventory.commit(next)!=OK: return WRITE_FAILED
	if reason.is_empty(): apply_snapshot(next.placements)
	return reason

func _refund(next: Dictionary,row: Dictionary,key: String) -> bool:
	var piece: Dictionary=row.get("piece",{}).duplicate(true)
	if row.item in Inventory.Specimens.ITEMS:
		if piece.is_empty(): piece={"id":key,"item":row.item,"region":"旧庄园收藏"}
		piece.plaque=row.get("plaque",piece.get("plaque",""))
		piece.yaw=row.yaw
		piece=Inventory.Specimens.clean(piece,row.item)
	if row.owner==inventory.player_id():
		return Inventory.return_item(next,row.item,piece)
	next.refunds[key]={"owner":row.owner,"item":row.item,"piece":piece}
	return true

func _finish(next: Dictionary,actor: String) -> bool:
	var previous: Dictionary=next.undo_edits.get(actor,{})
	if previous.get("kind")=="remove" and not _refund(next,previous.before,previous.receipt): return false
	next.undo_edits.erase(actor)
	return true

func finish_edits(actor: String="") -> bool:
	var next := inventory.snapshot()
	if next.undo_edits.is_empty() or (not actor.is_empty() and not next.undo_edits.has(actor)): return true
	for id: String in next.undo_edits.keys():
		if (actor.is_empty() or id==actor) and not _finish(next,id): return false
	return inventory.commit(next)==OK

func _undo(next: Dictionary,actor: String,operation: String) -> String:
	var previous: Dictionary=next.undo_edits.get(actor,{})
	if previous.is_empty(): return "没有可以撤销的操作"
	var id: String=previous.id
	var current: Dictionary=next.placements.get(id,{})
	if previous.kind=="remove":
		if not current.is_empty() or rows.size()>=MAX_PLACEMENTS: return "原展位已被占用"
	else:
		if current.get("revision","")!=previous.after: return "摆件已被其他人编辑"
	if previous.kind=="place":
		if not _refund(next,current,operation): return "原放置者的库存已满"
		next.placements.erase(id)
	else:
		var before: Dictionary=previous.before.duplicate(true)
		var blocked:=error_at(before.item,position_of(before),id,before.get("upper",false) == true)
		if not blocked.is_empty(): return blocked
		before.revision=operation
		next.placements[id]=before
	next.undo_edits.erase(actor)
	return ""

func _apply_edit(next: Dictionary,kind: String,actor: String,operation: String,item: String,point: Vector2,facing: float,local: bool,details: Dictionary) -> String:
	if kind=="undo": return _undo(next,actor,operation)
	if not _finish(next,actor): return "原放置者的库存已满"
	if kind=="finish": return ""
	var id:=placement_id(actor,operation) if kind=="place" else item
	var before: Dictionary=next.placements.get(id,{})
	if kind!="place" and before.is_empty(): return "这个摆件已经移除"
	if details.has("expected") and kind in ["move","remove"] and str(before.get("revision",""))!=str(details.expected): return "摆件已更改，请重新选择"
	var undoable: bool=details.get("undoable",false)==true
	if kind in ["place","move"]:
		if not is_finite(facing): return "摆件朝向无效"
		var replaced:=str(details.get("replace",""))
		if not replaced.is_empty():
			if kind!="place" or undoable or details.get("upper",false) == true or point.distance_to(Estate.STAND)>.35 or item not in Inventory.Specimens.ITEMS: return "仅能更换标本展位"
			var current: Dictionary=next.placements.get(replaced,{})
			if current.get("stand","")!="trophy" or str(current.get("revision",""))!=str(details.get("expected","")): return "展品已更改，请重新选择"
		if kind=="place" and replaced.is_empty() and rows.size()>=MAX_PLACEMENTS: return "摆件数量已达到庄园上限"
		var prop: String=item if kind=="place" else before.item
		var blocked:=error_at(prop,point,replaced if kind=="place" else id,details.get("upper",false) == true)
		if not blocked.is_empty(): return blocked
		var attrs:=details.duplicate()
		if kind=="move":
			attrs.piece=before.get("piece",{})
			if not attrs.has("plaque"): attrs.plaque=before.get("plaque","")
		elif prop in Inventory.Specimens.ITEMS:
			var selected: Dictionary=attrs.get("piece",{})
			if local and (selected.is_empty() or inventory.data.specimens.has(selected.get("id"))):
				selected=inventory.choose_piece(prop,str(selected.get("id","")))
			attrs.piece=Inventory.Specimens.clean(selected,prop)
			if attrs.piece.is_empty(): return "请选择背包里的标本"
		if local and kind=="place" and not Inventory.take_item(next,prop,attrs.get("piece",{})): return "背包里没有这个摆件"
		if not replaced.is_empty():
			if not _refund(next,next.placements[replaced],replaced): return "原放置者的库存已满"
			next.placements.erase(replaced)
		var row:=make_row(prop,actor if kind=="place" else str(before.owner),point,facing,attrs)
		row.revision=operation
		next.placements[id]=row
	elif kind=="remove":
		if not undoable and not _refund(next,before,id): return "原放置者的库存已满"
		next.placements.erase(id)
	else: return "未知的建造操作"
	if undoable:
		next.undo_edits[actor]={"kind":kind,"id":id,"before":before,"after":operation,"receipt":operation}
	return ""

static func style_specimen(model: Node3D,pattern: int) -> void:
	if pattern<=0: return
	if not specimen_paints.has(pattern):
		var paint:=ShaderMaterial.new()
		paint.shader=preload("res://games/princess/specimen_pattern.gdshader")
		paint.set_shader_parameter("ink",Color("83ecd9") if pattern==1 else Color("fac56b"))
		specimen_paints[pattern]=paint
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		mesh.material_overlay=specimen_paints[pattern]

func hide_preview() -> void:
	if is_instance_valid(preview):
		preview.hide()
		preview.queue_free()
	preview=null
	preview_item=""

func preview_at(item: String,point: Vector2,angle: float,ignore: String="",upper := false) -> String:
	if item not in PROPS:
		hide_preview()
		return ""
	if preview_item!=item:
		hide_preview()
		preview_item=item
		preview=Node3D.new()
		preview.name="PlacementPreview"
		add_child(preview)
		var asset: Node3D=PROPS[item].asset.instantiate()
		preview.add_child(asset)
		for shape: CollisionObject3D in preview.find_children("*","CollisionObject3D",true,false):
			shape.collision_layer=0
			shape.collision_mask=0
		var radius:=float(PROPS[item].radius)
		var ring:=TorusMesh.new()
		ring.inner_radius=radius
		ring.outer_radius=radius+.046
		ring.rings=40
		ring.ring_segments=6
		var rim:=MeshInstance3D.new()
		rim.mesh=ring
		rim.position.y=.07
		preview.add_child(rim)
		var tip:=MeshInstance3D.new()
		var arrow:=PrismMesh.new()
		arrow.size=Vector3(.34,.38,.055)
		tip.mesh=arrow
		tip.rotation.x=-PI*.5
		tip.position=Vector3(0,.09,-radius-.20)
		preview.add_child(tip)
		preview_tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		preview_tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		for mesh: MeshInstance3D in preview.find_children("*","MeshInstance3D",true,false):
			mesh.material_override=preview_tint
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reason:=error_at(item,point,ignore,upper)
	preview.position=estate.furnishing_base(point,upper)+Vector3.UP*.045
	preview.rotation.y=angle
	preview_tint.albedo_color=Color(.39,.89,.72,.53) if reason.is_empty() else Color(1,.33,.29,.55)
	return reason

func nearest(anchor: Vector2, reach: float, upper := false) -> String:
	var best := ""
	for id: String in rows:
		if bool(rows[id].get("upper",false)) != upper: continue
		var distance := anchor.distance_to(position_of(rows[id]))
		if distance < reach:
			reach = distance
			best = id
	return best
