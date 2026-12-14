extends RefCounted
## IDs denote project assets, including individual meshes packed inside a MeshLibrary.

const Registry := preload("res://scripts/game_registry.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const CURRENT := "avatar://current"
const SHARED := "公共角色与装扮"
const SHARED_GROUPS := {
	"res://assets/vehicles": "公共载具",
	"res://assets/landscape": "公共地景",
	"res://assets/creatures": "公共生物",
	"res://assets/props": "公共道具",
}
const TITLES := {
	"market_roof":"星渡街市歇山顶",
	"Victoria_Rubin": "维多利亚", "Rosewatch_Adventurer": "王城男性角色", "Sendagaya_Shino": "千驮谷筱",
	"yunling_ancient_ginkgo": "云岭古银杏", "yunling_chain_bridge": "云岭锁链桥",
	"yunling_lotus": "云岭荷花", "yunling_pavilion": "云岭亭", "sect_main_hall": "萝莉宗主殿",
	"relic_ginkgo_sword": "银杏灵剑", "relic_firefly_staff": "流萤法杖", "relic_ember_finch": "烬羽灵铳",
	"lateen_boat": "三角帆船", "carbine": "卡宾枪", "deck_lattice_crane": "甲板起重机",
	"wolf": "狼", "serpent": "灵蛇", "stag": "灵鹿", "golem": "石灵", "crane": "仙鹤",
	"kart": "卡丁车", "car": "轿车", "bike0": "单车 Ⅰ", "bike1": "单车 Ⅱ", "bike2": "单车 Ⅲ",
	"staff": "法杖", "spear": "长枪", "saber": "战刀", "firearm": "灵铳", "talisman": "符箓",
	"flying": "飞剑", "tide": "潮刃",
	"crest_stag": "灵鹿纹章", "crest_serpent": "灵蛇纹章", "crest_crane": "仙鹤纹章", "crest_wolf": "山狼纹章",
	"yunling_summit_shrine": "云岭山顶祠", "yunling_stone_lamp": "六角庭灯", "yunling_stele": "云岭石碑",
	"yunling_spring_herb": "凝露穗", "yunling_spring_rocks": "山泉叠石", "yunling_hydrangea": "云岭绣球",
	"yunling_garden_walks": "云岭园径", "yunling_festival_gate": "云岭节庆牌楼", "yunling_crags": "云岭峭壁",
	"yunling_cherry": "云岭樱树", "sect_silk_rack": "织衣阁绸架", "sect_garden_wall": "宗门花墙",
	"sect_bell_frame": "开山钟亭", "sect_bronze_bell": "开山铜钟", "north_trestle": "北麓木栈道", "north_trestle_landing": "北麓桥头踏板", "summit_schist": "北麓层岩",
	"sect_gallery": "宗门长廊", "qinglan_gate": "青岚山门", "meadow_elm": "草甸榆树", "yunling_cliff_pine": "云岭迎风松", "yunling_snow_pine": "凌霄雪松", "yunling_snow_cairn": "雪脊指路石堆", "yunling_bracken": "山道青蕨", "path_daisies": "路边雏菊",
	"timber_freight_case": "货运木箱", "northline_bridge": "北线船桥", "sunstone_hurdle": "日石跨栏",
	"ruined_columns": "残垣石柱", "processional_arch": "仪道拱门", "jade_slide_gate": "玉石矮门",
	"hanging_arcade": "悬空拱廊", "market_crates": "集市木箱", "market_citrus": "集市柑橘",
	"awning_mint": "薄荷绿遮棚", "awning_coral": "珊瑚色遮棚", "relay_setting": "中继石座",
	"relay_jewel": "中继宝石", "maple": "枫树", "glazed_watchtower": "琉璃瞭望塔", "compass_socket": "罗盘底座",
	"astral_bastion": "星辉堡垒", "arrival_gate": "入口拱门", "villages_cliff": "崖边村落",
	"beacon_headland": "灯塔海岬", "aurora_start_gantry": "极光起跑架", "promenade_lamp": "海滨步道灯",
	"flower_balustrade": "花簇栏杆", "disc": "星纹金币", "rock": "山石", "roof": "屋顶", "mist": "雾团",
}
var entries: Dictionary[String, Dictionary] = {}
var _last_resource: Resource
var _moved: Dictionary[String, String] = {}
var _titles := TITLES.duplicate()

func _init() -> void:
	for slot: String in Wardrobe.SLOTS:
		for item: Array in Wardrobe.ITEMS[slot]:
			_titles[item[0]] = item[1]
	_titles["res://assets/characters/equipment/shino.res#" + Wardrobe.SHINO_JACKET[0]] = Wardrobe.SHINO_JACKET[1]
	entries[CURRENT] = {"id": CURRENT, "title": "我的角色", "group": SHARED, "kind": "当前角色", "path": ""}
	_scan("res://assets", SHARED)
	for entry in Registry.discover(true):
		var base := entry.resource_path.get_base_dir()
		var group := entry.title
		for former: String in entry.moved_models:
			_moved[base.path_join(former)] = entry.moved_models[former]
		if ResourceLoader.list_directory(base).has("assets/"):
			_scan(base.path_join("assets"), group)
		var provider := base.path_join("model_assets.gd")
		if ResourceLoader.exists(provider):
			load(provider).include_models(entries, group)

func _scan(folder: String, group: String) -> void:
	var files := ResourceLoader.list_directory(folder)
	files.sort()
	for filename in files:
		var path := folder.path_join(filename.trim_suffix("/"))
		if filename.ends_with("/"):
			_scan(path, SHARED_GROUPS.get(path, group))
			continue
		var ext := path.get_extension().to_lower()
		if ext in ["glb", "gltf", "fbx", "dae", "obj", "mesh", "blend", "tscn", "scn"]:
			_record(path, path, path.get_file().get_basename(), group, "独立模型")
			continue
		if ext not in ["res", "tres"]:
			continue
		var resource := ResourceLoader.load(path)
		if resource is MeshLibrary:
			var library := resource as MeshLibrary
			for index in library.get_item_list():
				if library.get_item_mesh(index):
					var part := library.get_item_name(index)
					var fragment := part.uri_encode() if not part.is_empty() and library.find_item_by_name(part) == index else "@%d" % index
					_record(path + "#" + fragment, path, part, group, "模型库部件", index)
		elif resource is Mesh or resource is PackedScene:
			_record(path, path, path.get_file().get_basename(), group, "独立模型")

func _record(id: String, path: String, stem: String, group: String, kind: String, item := -1) -> void:
	var title := str(_titles.get(id, _titles.get(stem, stem.capitalize())))
	if item < 0 and stem == "cargo":
		title = "货物"
	var library := path.get_file().get_basename()
	if item >= 0 and (library.ends_with("shino") or library.ends_with("victoria")):
		title += " · " + ("筱" if library.ends_with("shino") else "维多利亚")
	entries[id] = {"id": id, "title": title, "group": group, "kind": kind, "path": path, "item": item}

## Resolve a previously copied ID, including a part in a moved MeshLibrary.
## Keep a single searchable row and always copy the up-to-date ID.
func canonical_id(id: String) -> String:
	var base := id.get_slice("#", 0)
	if not _moved.has(base): return id
	return _moved[base] + id.substr(base.length())


func release_preview_resource() -> void:
	_last_resource = null

func instantiate_model(id: String, profile: Dictionary, parent: Node3D) -> Node3D:
	id = canonical_id(id)
	if not entries.has(id):
		return null
	if id == CURRENT:
		var avatar := MorphAvatar.new()
		parent.add_child(avatar)
		avatar.build(MorphAvatar.Profile.validate(profile))
		return avatar
	var entry := entries[id]
	if entry.has("build"):
		var part: Node3D = entry.build.call()
		parent.add_child(part)
		return part
	if not _last_resource or _last_resource.resource_path != entry.path:
		_last_resource = ResourceLoader.load(entry.path)
	var asset := _last_resource
	if asset is PackedScene:
		var instance: Node = asset.instantiate()
		if instance is Node3D:
			if entry.path.begins_with("res://assets/characters/"):
				instance.rotation.y += PI
			parent.add_child(instance)
			return instance
		instance.free()
	elif asset is MeshLibrary or asset is Mesh:
		var surface := MeshInstance3D.new()
		if asset is MeshLibrary:
			surface.mesh = asset.get_item_mesh(entry.item)
			surface.transform = asset.get_item_mesh_transform(entry.item)
			# Wearable meshes use the imported skeleton's -Z forward direction.
			if entry.path.begins_with("res://assets/characters/equipment/") or entry.path.get_file().begins_with("wardrobe_"):
				surface.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * surface.transform
		else:
			surface.mesh = asset
		parent.add_child(surface)
		return surface
	return null
