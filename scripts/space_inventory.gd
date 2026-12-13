extends RefCounted
## One durable inventory and construction journal per character.

const Profile := preload("res://scripts/character_profile.gd")
const Specimens := preload("res://scripts/space_specimens.gd")
const FORMAT := "morph-space"
const AID_KIT := "ruin_aid_kit"
const LAMP := "rosewatch_stone_lamp"
const PAVILION := "rosewatch_pavilion"
const LIGHT_GUN := "ruin_light_gun"
const ROTARY_GUN := "ruin_rotary_gun"
const TOURING := "harbor_touring_car"
const SPRINT := "racing_sprint_kart"
const LEGACY_BOW := "estate_bow"
const PERSONAL_SWORD := "estate_sword"
const CRYSTAL_CARBINE := "estate_crystal_carbine"
const TIGER_CLOTH := "estate_white_crag_saddlecloth"
const TROPHY := "estate_antler_trophy"
const CRYSTAL := Specimens.CORE
const SHED := Specimens.SHED
const QUARTZ := Specimens.QUARTZ
const SETTEE := "estate_sage_settee"
const DESK := "estate_writing_desk"
const ITEMS := {
	PERSONAL_SWORD: {"title":"蔷薇长剑","use":"equip"},
	CRYSTAL_CARBINE: {"title":"晶纹卡宾枪","use":"equip"},
	SHED: {"title":"溪蛇蜕鳞","use":"place"},
	QUARTZ: {"title":"赤岩晶簇","use":"place"},
	TIGER_CLOTH: {"title":"白虎纹马毯","use":"mount"},
	TROPHY: {"title": "草原角鹿双角", "use": "place"},
	CRYSTAL: {"title": "古岩核心", "use": "place"},
	SETTEE: {"title": "鼠尾草布沙发", "use": "place"},
	DESK: {"title": "胡桃木书桌", "use": "place"},
	AID_KIT: {"title": "废墟急救包", "use": "consume"},
	LAMP: {"title": "六角庭灯", "use": "place"},
	PAVILION: {"title": "观景亭", "use": "place"},
	LIGHT_GUN: {"title": "轻机枪携行证", "use": "equip"},
	ROTARY_GUN: {"title": "便携加特林携行证", "use": "equip"},
	TOURING: {"title": "潮汐港旅行车", "use": "drive"},
	SPRINT: {"title": "海岬竞速卡丁车", "use": "drive"},
}

var character_path := ""
var path := ""
var storage_error := OK
var data := {
	"format": FORMAT, "version": 3, "player_id": "", "items": {PAVILION: 1, SETTEE: 1, DESK: 1, PERSONAL_SWORD: 1},
	"awards": {}, "placements": {}, "outbox": {}, "outcomes": {}, "refunds": {}, "received": {},
	"identity_token": "", "visitors": {}, "settings": {}, "hunting_rewards": {}, "specimens": {}, "undo_edits": {}, "last_boss": {},
}

func _init(profile_path := "") -> void:
	character_path = profile_path
	if not profile_path.is_empty():
		path = profile_path.get_basename() + ".space.json"
		if FileAccess.file_exists(path):
			var saved := Profile.read_record(path)
			var version: Variant = saved.get("version")
			if saved.get("format") != FORMAT or (version != 1 and version != 2 and version != 3) or not valid_id(str(saved.get("player_id", ""))):
				storage_error = ERR_FILE_CORRUPT
				return
			for key: String in ["items", "awards", "placements", "outbox", "outcomes", "refunds", "received"]:
				if not saved.get(key) is Dictionary:
					storage_error = ERR_FILE_CORRUPT
					return
			data = saved
			for field in ["specimens","undo_edits","last_boss","settings","hunting_rewards"]:
				if not data.get(field) is Dictionary: data[field]={}
			if not valid_id(str(data.get("identity_token", ""))):
				data.identity_token = make_id()
			if not data.get("visitors") is Dictionary:
				data.visitors = {}
			if data.version == 1:
				storage_error = _move_estate()
			elif version==2:
				var next:=snapshot()
				_replace_legacy_bows(next)
				storage_error=commit(next)
			return
	data.player_id = make_id()
	data.identity_token = make_id()

func _move_estate() -> Error:
	var archive := character_path.get_basename()+".space.v1.json"
	if not path.is_empty() and not FileAccess.file_exists(archive):
		var saved:=Profile.write_record(data,archive)
		if saved!=OK: return saved
	var next := snapshot()
	_replace_legacy_bows(next)
	for id: String in next.placements:
		var row: Dictionary = next.placements[id]
		if not valid_id(str(row.get("owner",""))) or not ITEMS.has(row.get("item","")):
			return ERR_FILE_CORRUPT
		if row.owner == next.player_id:
			if not adjust(next,row.item,1): return ERR_OUT_OF_MEMORY
		else:
			next.refunds[id] = {"owner": row.owner, "item": row.item}
	next.placements = {}
	next.settings = {}
	next.hunting_rewards = {}
	adjust(next,SETTEE,1)
	adjust(next,DESK,1)
	adjust(next,PERSONAL_SWORD,1)
	return commit(next)

# Preserve original owners and operation IDs, including transactions awaiting a LAN receipt.
static func _replace_legacy_bows(next: Dictionary) -> void:
	if next.items.has(LEGACY_BOW):
		next.items[PERSONAL_SWORD]=int(next.items.get(PERSONAL_SWORD,0))+int(next.items[LEGACY_BOW])
		next.items.erase(LEGACY_BOW)
	for ledger in [next.placements,next.refunds,next.outbox]:
		for row: Dictionary in ledger.values():
			if row.get("item")==LEGACY_BOW: row.item=PERSONAL_SWORD
	for edit: Dictionary in next.undo_edits.values():
		var before: Dictionary=edit.get("before",{})
		if before.get("item")==LEGACY_BOW: before.item=PERSONAL_SWORD
	next.version=3

func preference(key: String, fallback: Variant) -> Variant:
	return data.get("settings",{}).get(key,fallback)

func set_preference(key: String, value: Variant) -> bool:
	var next := snapshot()
	next.settings[key] = value
	return commit(next) == OK

static func make_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func valid_id(id: String) -> bool:
	return id.length() == 32 and id.is_valid_hex_number(false)

func player_id() -> String:
	return data.player_id

func snapshot() -> Dictionary:
	return data.duplicate(true)

func commit(next: Dictionary) -> Error:
	if storage_error != OK:
		return storage_error
	if not path.is_empty():
		var result := Profile.write_record(next, path)
		if result != OK:
			return result
	data = next
	return OK

func ensure_saved() -> Error:
	if path.is_empty() or FileAccess.file_exists(path):
		return storage_error
	return commit(snapshot())

func count(id: String) -> int:
	return maxi(0, int(data.items.get(id, 0)))

static func adjust(next: Dictionary, id: String, change: int) -> bool:
	if not ITEMS.has(id):
		return false
	var count_after := int(next.items.get(id, 0)) + change
	if count_after < 0 or count_after > 1000000:
		return false
	if count_after == 0:
		next.items.erase(id)
	else:
		next.items[id] = count_after
	return true

func consume(id: String) -> bool:
	var next := snapshot()
	return ITEMS.get(id, {}).get("use") == "consume" and adjust(next, id, -1) and commit(next) == OK

func award_once(key: String, rewards: Dictionary) -> bool:
	if data.awards.has(key):
		return false
	var next := snapshot()
	for id: String in rewards:
		if int(rewards[id]) <= 0 or not adjust(next, id, int(rewards[id])):
			return false
	next.awards[key] = true
	return commit(next) == OK

func pieces(item: String) -> Array:
	var list: Array=[]
	for piece: Dictionary in data.specimens.values():
		if piece.item==item: list.append(piece)
	if item in Specimens.ITEMS and count(item)>list.size():
		list.append({"item":item,"id":"","region":"旧庄园收藏","crew":[],"pattern":0})
	return list

func choose_piece(item: String, id := "") -> Dictionary:
	if item not in Specimens.ITEMS: return {}
	if not id.is_empty():
		var piece: Dictionary=data.specimens.get(id,{})
		return piece.duplicate(true) if piece.get("item")==item else {}
	var options:=pieces(item)
	if options.is_empty(): return {}
	var piece: Dictionary=options.back().duplicate(true)
	if str(piece.id).is_empty(): piece.id=make_id()
	return piece

static func take_item(next: Dictionary,item: String,piece: Dictionary) -> bool:
	if item in Specimens.ITEMS:
		if piece.is_empty(): return false
		if next.specimens.has(piece.id):
			if next.specimens[piece.id].item!=item: return false
			next.specimens.erase(piece.id)
		else:
			var retained:=0
			for kept: Dictionary in next.specimens.values():
				if kept.item==item: retained+=1
			if int(next.items.get(item,0))<=retained: return false
	return adjust(next,item,-1)

static func return_item(next: Dictionary,item: String,piece: Dictionary) -> bool:
	if not piece.is_empty() and next.specimens.has(piece.id): return false
	if not adjust(next,item,1): return false
	if not piece.is_empty(): next.specimens[piece.id]=piece
	return true

func reserve(host: String, operation: String, edit: Dictionary) -> bool:
	var next := snapshot()
	if edit.kind == "place" and not take_item(next, edit.item,edit.get("details",{}).get("piece",{})):
		return false
	next.outbox[operation] = edit.merged({"host": host})
	return commit(next) == OK

func settle(host: String, operation: String, accepted: bool) -> bool:
	var request: Dictionary = data.outbox.get(operation, {})
	if request.is_empty() or request.host != host:
		return false
	var next := snapshot()
	if not accepted and request.kind == "place" and not return_item(next,request.item,request.get("details",{}).get("piece",{})):
		return false
	next.outbox.erase(operation)
	return commit(next) == OK

func receive_refund(host: String, id: String, item: String, piece := {}) -> bool:
	if item==LEGACY_BOW: item=PERSONAL_SWORD
	var key := host + "/" + id
	if data.received.has(key):
		return true
	var next := snapshot()
	if not return_item(next,item,Specimens.clean(piece,item)):
		return false
	next.received[key] = true
	return commit(next) == OK

# Keep the original hunting curve and save key for returning characters.
const LEVEL_CAP := 20

static func xp_for(rank: int) -> int:
	var step := clampi(rank,1,LEVEL_CAP)-1
	return 16*step*step

static func add_experience(settings: Dictionary, amount: int) -> void:
	var current := maxi(0,int(settings.get("hunter_xp",0)))
	if current < xp_for(LEVEL_CAP):
		settings.hunter_xp = mini(xp_for(LEVEL_CAP),current+maxi(0,amount))

func hunter_level() -> int:
	return clampi(1+floori(sqrt(maxf(0.0,float(preference("hunter_xp",0)))/16.0)),1,LEVEL_CAP)

func experience_caption() -> String:
	var rank := hunter_level()
	if rank == LEVEL_CAP: return "满级"
	return "%d/%d" % [int(preference("hunter_xp",0))-xp_for(rank),xp_for(rank+1)-xp_for(rank)]

func record_hunt(encounter: String, participants: Dictionary, boss: bool, region := -1, species := -1, roles: Dictionary={}, level := 1, resident_id := 0, returns_at := 0.0) -> bool:
	var next := snapshot()
	if resident_id<0:
		var deadlines: Dictionary=next.settings.get("herd_respawns",{})
		var now:=Time.get_unix_time_from_system()
		for old: String in deadlines.keys():
			if float(deadlines[old])<=now: deadlines.erase(old)
		deadlines[str(resident_id)]=returns_at
		next.settings.herd_respawns=deadlines
	var crew: Array=[]
	var recipients: Dictionary={}
	for owner: String in participants:
		crew.append(str(participants[owner]).left(24))
	for owner: String in participants:
		if not valid_id(owner): return false
		var key := encounter + "/" + owner
		next.hunting_rewards[key] = {"owner":owner,"boss":boss,"region":region,"species":species,"level":level,"crew":crew}
		var role: Dictionary=roles.get(owner,{})
		var actions:=PackedStringArray()
		if int(role.get("hits",0))>0: actions.append("命中首领")
		if int(role.get("runes",0))>0: actions.append("激活 %d 枚符石" % int(role.runes))
		recipients[owner]={"name":str(participants[owner]).left(24),"items":[],"status":"待领取","actions":"、".join(actions)}
	if boss: next.last_boss={"encounter":encounter,"players":recipients,"species":species}
	return commit(next) == OK

static func record_beast(settings: Dictionary, species: int) -> void:
	if species<0: return
	var counts: Dictionary=settings.get("beast_counts",{})
	var key:=str(species)
	counts[key]=int(counts.get(key,0))+1
	settings.beast_counts=counts

func claim_hunt(key: String, slip: Dictionary) -> bool:
	var boss: bool = slip.get("boss",false)
	var award := "hunt/" + key
	if data.awards.has(award): return true
	var hat_result:=ERR_ALREADY_EXISTS
	if not character_path.is_empty():
		hat_result=Profile.Collection.grant(character_path,"pine_water_hat")
		if hat_result not in [OK,ERR_ALREADY_EXISTS]: return false
	var next := snapshot()
	var xp:=maxi(1,int(slip.get("level",1)))*3+(60 if boss else 12)
	add_experience(next.settings,xp)
	next.settings.hunt_count=int(next.settings.get("hunt_count",0))+1
	if boss: next.settings.boss_count=int(next.settings.get("boss_count",0))+1
	if not adjust(next,AID_KIT,1): return false
	var items: Array=["废墟急救包"]
	if hat_result==OK: items.append("水纹松枝斗笠")
	var region:=int(slip.get("region",-1))
	var species:=int(slip.get("species",-1))
	record_beast(next.settings,species)
	var item:=Specimens.for_kill(region,species)
	if region<0: item=CRYSTAL if boss else TROPHY
	if not item.is_empty():
		var first: bool=not next.awards.has("specimen/"+item)
		var specimen:=Specimens.earned(key,item,slip.get("crew",[]),first)
		if not return_item(next,item,specimen): return false
		next.awards["specimen/"+item]=true
		items.append(ITEMS[item].title+" · "+Specimens.PATTERNS[specimen.pattern])
	if boss and species==7:
		if int(next.items.get(TIGER_CLOTH,0))==0 and not adjust(next,TIGER_CLOTH,1): return false
		items.append(ITEMS[TIGER_CLOTH].title)
	elif boss and species in [43,44,45]:
		var bonus:=3+region
		next.settings.practice_credits=mini(99999,int(next.settings.get("practice_credits",4))+bonus)
		items.append("训练点 +%d"%bonus)
	elif boss:
		if not next.awards.has("estate_crystal_carbine_unlocked"):
			if not adjust(next,CRYSTAL_CARBINE,1): return false
			next.awards["estate_crystal_carbine_unlocked"] = true
			items.append(ITEMS[CRYSTAL_CARBINE].title)
	next.awards[award] = items if boss else true
	return commit(next) == OK
