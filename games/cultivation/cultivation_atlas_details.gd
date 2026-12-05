extends VBoxContainer

var elevation_caption: Callable
var layer := ""
var marked_layer := ""
signal layer_requested(layer: String)
signal site_requested(site_id: String)
signal travel_requested(site_id: String)
signal site_marker_requested(site_id: String)
signal point_marker_requested(point: Vector2)
signal marker_clear_requested

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Help := preload("res://games/cultivation/cultivation_help.gd")
const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const NEARBY_RADIUS := 36.0
const NEARBY_LIMIT := 3

var _sites := Data.atlas_sites()

func _init() -> void:
	name = "AtlasDetails"
	custom_minimum_size.x = 278.0
	add_theme_constant_override("separation", 8)

func present(site_id: String, point: Vector2, viewer: Vector2, overlaps: Array[String],
		marked_site: String, marked_point: Vector2) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if _sites.has(site_id):
		_present_site(site_id, viewer, overlaps, marked_site, marked_point)
	elif point.is_finite():
		_present_point(point, viewer, marked_site.is_empty() and marked_point.is_equal_approx(point) and (marked_layer.is_empty() or marked_layer == layer))
	else:
		_text("地点详情", "AtlasDetailTitle", 22, UiStyle.PAPER)
		_text("点击地点查看入口、距离和相连驿路。也可选择空地设置路标。", "", 14, UiStyle.MUTED)

func _present_site(id: String, viewer: Vector2, overlaps: Array[String], marked_site: String, marked_point: Vector2) -> void:
	var site: Dictionary = _sites[id]
	var point := _navigation_point(id, site.point)
	_text(site.title, "AtlasDetailTitle", 22, UiStyle.PAPER)
	_text(Help.site_details(id, site), "AtlasDetailLocation", 13, UiStyle.JADE)
	_add_distance(viewer, point)
	var entrance := _entrance_text(id)
	if not entrance.is_empty():
		_text(entrance, "AtlasDetailEntrance", 14, UiStyle.GOLD)
	var description := _description(id, site)
	if not description.is_empty():
		_text(description, "AtlasDetailDescription", 14, UiStyle.MUTED)
	var mark_id := "gate" if id == "trial" else id
	var marked := marked_site == mark_id
	var mark_action := site_marker_requested.emit.bind(mark_id)
	if id == "frost":
		marked = marked_site.is_empty() and marked_point.is_equal_approx(point)
		mark_action = point_marker_requested.emit.bind(point)
	var actions := _new_row(self)
	var marker_caption := "取消路标" if marked else ("设入口路标" if not entrance.is_empty() else "设为路标")
	actions.add_child(_button("AtlasDetailMarker", marker_caption, marker_clear_requested.emit if marked else mark_action))
	var destination := "gate" if id == "trial" else id
	var travel_caption := "前往照脉门" if id == "trial" else "直接前往"
	actions.add_child(_button("AtlasDetailTravel", travel_caption, travel_requested.emit.bind(destination), true))
	var links := Data.waypoint_links(id)
	var other_pins := overlaps.filter(func(candidate: String) -> bool: return candidate != id and _sites.has(candidate))
	_add_related("相邻标记", "Overlap", other_pins, point)
	_add_related("相连驿路", "Route", links, point)
	var ignore := links.duplicate()
	ignore.append_array(other_pins)
	ignore.append(id)
	_add_related("附近地点", "Nearby", _nearby(point, ignore), point)

func _present_point(point: Vector2, viewer: Vector2, marked: bool) -> void:
	_text("野外路标", "AtlasDetailTitle", 22, UiStyle.PAPER)
	_text("坐标  %d，%d" % [roundi(point.x), roundi(point.y)], "AtlasDetailLocation", 13, UiStyle.JADE)
	var region := Data.world_region_at(point)
	if not region.is_empty():
		_text("%s · %s" % [region, Data.WORLD_REGIONS[region]], "AtlasPointRegion", 14, UiStyle.MUTED)
	_add_distance(viewer, point)
	if not layer.is_empty():
		var levels := _new_row(self)
		for id: String in ["deck","valley"]:
			var switch := _button("AtlasLayer_"+id,"桥面" if id == "deck" else "谷底",layer_requested.emit.bind(id),layer == id)
			switch.disabled = layer == id
			levels.add_child(switch)
	var actions := _new_row(self)
	var action := marker_clear_requested.emit if marked else point_marker_requested.emit.bind(point)
	actions.add_child(_button("AtlasDetailMarker", "取消路标" if marked else "设为路标", action, not marked))
	_add_related("附近地点", "Nearby", _nearby(point, []), point)

func _nearby(point: Vector2, ignored: Array[String]) -> Array[String]:
	var candidates: Array[String] = []
	for id: String in _sites:
		if id not in ignored and point.distance_squared_to(_sites[id].point) <= NEARBY_RADIUS * NEARBY_RADIUS:
			candidates.append(id)
	candidates.sort_custom(func(a: String, b: String) -> bool:
		var left := point.distance_squared_to(_sites[a].point)
		var right := point.distance_squared_to(_sites[b].point)
		return a < b if is_equal_approx(left, right) else left < right)
	candidates.resize(mini(candidates.size(), NEARBY_LIMIT))
	return candidates

func _add_related(title: String, prefix: String, ids: Array[String], center: Vector2) -> void:
	if ids.is_empty():
		return
	_text(title, "", 13, UiStyle.GOLD)
	var row := _new_row(self)
	for id in ids:
		var site: Dictionary = _sites[id]
		var caption: String = site.title
		var choice := _button("AtlasDetail%s_%s" % [prefix, id], caption, site_requested.emit.bind(id))
		choice.tooltip_text = "%s · %d 米" % [Help.site_details(id, site), roundi(center.distance_to(site.point))]
		row.add_child(choice)

func _add_distance(viewer: Vector2, point: Vector2) -> void:
	if elevation_caption.is_valid():
		_text(elevation_caption.call(point),"AtlasElevation",14,UiStyle.JADE)
	if viewer.is_finite():
		_text("直线距离  %d 米" % roundi(viewer.distance_to(point)), "AtlasDetailDistance", 14, UiStyle.PAPER)

static func _navigation_point(id: String, point: Vector2) -> Vector2:
	match id:
		"trial": return Data.GATE
		"frost": return Data.Commissions.DEN_POINT
	return point

static func _entrance_text(id: String) -> String:
	if Data.Yunling.SITES.has(id):
		return "山碑 · 靠近按 F 拓印，题记会记入山河志"
	match id:
		"trial": return "照脉门 · 靠近后按 F"
		"pine_camp": return "林雁回在营地外 · 靠近后按 F"
		"frost": return "冰窟洞口 · 靠近后按 F"
	if id in Data.REALM_REWARD_ORDER:
		return "入口位于图钉处，靠近后按 F"
	return ""

static func _description(id: String, site: Dictionary) -> String:
	if Data.Cities.SITES.has(id):
		return Data.Cities.SITES[id].summary
	var authored: String = site.get("description", site.get("summary", ""))
	if not authored.is_empty():
		return authored
	match id:
		"herbs": return "坡上长有青露草，走近可按 F 采集。"
		"gate": return "山门后的入口通往照脉秘境。"
		"trial": return "沿山路到照脉门，可进入石灵守护的试炼。"
		"practice": return "三座木靶用于限时练习，按 U 可切换到自由试招。"
	var actor: String = site.get("actor", "")
	var role: String = site.get("role", "")
	return "走近%s%s，按 F 交谈。" % [role, actor] if not actor.is_empty() else ""

func _text(caption: String, node_name: String, points: int, tint: Color) -> void:
	var line := Label.new()
	if not node_name.is_empty():
		line.name = node_name
	line.text = caption
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", points)
	line.add_theme_color_override("font_color", tint)
	add_child(line)

static func _new_row(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 5)
	parent.add_child(row)
	return row

static func _button(id: String, caption: String, action: Callable, emphasis := false) -> Button:
	var choice := Button.new()
	choice.name = id
	choice.text = caption
	choice.custom_minimum_size.y = 30
	choice.add_theme_font_size_override("font_size", 13)
	UiStyle.button_skin(choice, emphasis, Vector2(9, 4))
	choice.pressed.connect(action)
	return choice
