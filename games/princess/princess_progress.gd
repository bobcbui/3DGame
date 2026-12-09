extends RefCounted

const Profile := preload("res://scripts/character_profile.gd")
const KIND := "lakeside_journal"
var path := ""
var ridden := false
var targets := 0
var rested := false
var displayed := false
var camps := {}
var tracks := {}
var fed := false
var jumps := 0
var sword_hits := 0

func _init(profile_path := "") -> void:
	if profile_path.is_empty(): return
	path = profile_path.get_basename()+".estate.json"
	var data := Profile.read_record(path)
	if data.get("format") != KIND: return
	ridden = data.get("ridden",false)
	targets = clampi(int(data.get("targets",0)),0,7)
	rested = data.get("rested",false)
	displayed = data.get("displayed",false)
	fed = data.get("fed",false)
	jumps = int(data.get("jumps",0))
	sword_hits = maxi(0,int(data.get("sword_hits",0)))
	camps = data.get("camps",{})
	tracks = data.get("tracks",{})

func task(_inside: bool) -> String:
	if displayed: return "自由探索 · 前往未发现的营地"
	if ridden: return "沿马场北路去猎场，将战利品带回装备收藏馆"
	return "推门到庭院，沿湖畔步道前往马场"

func target_count() -> int:
	return int(bool(targets&1))+int(bool(targets&2))+int(bool(targets&4))

func save() -> Error:
	if path.is_empty(): return OK
	return Profile.write_record({"format":KIND,"version":1,"ridden":ridden,"targets":targets,"rested":rested,
		"displayed":displayed,"fed":fed,"jumps":jumps,"camps":camps,"tracks":tracks,"sword_hits":sword_hits},path)
