extends RefCounted

const Profile := preload("res://scripts/character_profile.gd")
const Header := preload("res://engine/storage/save_header.gd")
const SAVE_VERSION := 1
var storage_error: Error = OK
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
	if not FileAccess.file_exists(path): return
	var data := Profile.read_record(path)
	storage_error = _check_record(data)
	if storage_error != OK: return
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

static func _check_record(data: Dictionary) -> Error:
	var status := Header.check(data, KIND, SAVE_VERSION)
	if status != OK: return status
	for key in ["ridden", "rested", "displayed", "fed"]:
		if not data.get(key, false) is bool: return ERR_FILE_CORRUPT
	for key in ["targets", "jumps", "sword_hits"]:
		if not Header.is_integer(data.get(key, 0)): return ERR_FILE_CORRUPT
	if not data.get("camps", {}) is Dictionary or not data.get("tracks", {}) is Dictionary:
		return ERR_FILE_CORRUPT
	for stage in data.get("tracks", {}).values():
		if not Header.is_integer(stage): return ERR_FILE_CORRUPT
	return OK


func save() -> Error:
	if path.is_empty(): return OK
	if storage_error != OK: return storage_error
	if FileAccess.file_exists(path):
		var status := _check_record(Profile.read_record(path))
		if status != OK: return status
	return Profile.write_record({"format":KIND,"version":SAVE_VERSION,"ridden":ridden,"targets":targets,"rested":rested,
		"displayed":displayed,"fed":fed,"jumps":jumps,"camps":camps,"tracks":tracks,"sword_hits":sword_hits},path)
