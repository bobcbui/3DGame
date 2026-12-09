extends RefCounted
## A specimen keeps its identity and field notes in a bag, on a plinth and in a refund.
const ANTLERS := "estate_antler_trophy"
const SHED := "estate_serpent_shed"
const QUARTZ := "estate_red_quartz"
const CORE := "estate_peak_crystal"
const ITEMS := [ANTLERS,SHED,QUARTZ,CORE]
const TARGETS := [0,2,3,6]
const REGIONS := ["风铃草原","深林河谷","赤岩峡谷","群峰巢穴"]
const PATTERNS := ["本色","潮纹","金纹"]

static func for_kill(region: int, species: int) -> String:
	return ITEMS[region] if region>=0 and region<ITEMS.size() and species==TARGETS[region] else ""

static func earned(key: String,item: String,crew: Array,first: bool) -> Dictionary:
	var serial := key.sha256_text()
	return {"id":serial.left(32),"item":item,"region":REGIONS[ITEMS.find(item)],"crew":crew.duplicate(),
		"pattern":0 if first else serial.left(7).hex_to_int()%2+1}

static func clean(raw: Dictionary,item: String) -> Dictionary:
	if item not in ITEMS: return {}
	var id := str(raw.get("id",""))
	if id.length()!=32 or not id.is_valid_hex_number(false): return {}
	var crew: Array[String] = []
	var names: Variant=raw.get("crew",[])
	if names is Array:
		for entry in names.slice(0,6): crew.append(str(entry).strip_edges().left(24))
	var region := str(raw.get("region",""))
	return {"id":id,"item":item,"region":region if region in REGIONS else "旧庄园收藏",
		"crew":crew,"pattern":clampi(int(raw.get("pattern",0)),0,2),
		"plaque":inscription(raw.get("plaque","")),"yaw":wrapf(float(raw.get("yaw",0)),-PI,PI) if is_finite(float(raw.get("yaw",0))) else 0.0}

static func describe(piece: Dictionary) -> String:
	var crew: Array = piece.get("crew",[])
	var caption := "%s · %s" % [piece.get("region","旧庄园收藏"),PATTERNS[clampi(int(piece.get("pattern",0)),0,2)]]
	return caption if crew.is_empty() else caption+" · "+"、".join(crew)

static func inscription(value: Variant) -> String:
	return str(value).strip_edges().replace("\n"," ").replace("\r"," ").replace("\t"," ").left(48)
