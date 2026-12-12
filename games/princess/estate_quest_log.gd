extends RefCounted
## Tasks track actual journal events even before a player pins a destination.
## Reward receipts and progress live with the same character as the XP.
const Store := preload("res://scripts/space_inventory.gd")
const Geo := preload("res://games/princess/estate_survey.gd")
const Journal := preload("res://games/princess/princess_progress.gd")

# Permanent key -> title, objective, required count, experience, training credits.
const JOBS := {
	"feed":["新伙伴","在马厩给栗子喂草料",1,120,1],
	"ride":["乘风出游","在马场骑上栗子",1,180,2],
	"practice":["靶场试炼","命中三个不同的靶盘",3,270,3],
	"guest":["初来乍到","推门拜访不同住处",2,250,2],
	"friends":["街坊来信","与不同住户交谈",4,500,3],
	"courier":["港城见闻","拜访港城街头的居民",3,410,3],
	"first":["林间巡查","在猎场击败野怪",3,360,3],
	"camp":["四方营火","发现四处猎场营地",4,760,4],
	"track":["雪爪印记","沿白石崖山路调查三处踪迹",3,520,3],
	"herds":["守护林道","累计击败猎场野怪",12,820,5],
	"collector":["战利品展","在装备收藏馆陈列标本",1,580,4],
	"chief":["领主挑战","击败白虎或古岩巨像",1,980,6],
	"patrol":["荒野守望","累计击败猎场野怪",25,860,6],
}

static func progress(id: String, store: Store, journal: Journal) -> int:
	match id:
		"feed": return int(journal.fed)
		"ride": return int(journal.ridden)
		"practice": return journal.target_count()
		"guest": return store.preference("addresses_visited",{}).size()
		"friends": return store.preference("residents_met",{}).size()
		"courier": return store.preference("town_contacts",{}).size()
		"camp": return journal.camps.size()
		"track": return int(store.preference("white_crag_track",0))
		"first","herds","patrol": return int(store.preference("hunt_count",0))
		"collector": return int(journal.displayed)
		"chief": return maxi(int(store.preference("boss_count",0)),int(not store.data.last_boss.is_empty() and store.data.last_boss.get("players",{}).has(store.player_id())))
	return 0

static func paid(id: String,store: Store) -> bool:
	return store.data.awards.has("commission/"+id)

static func claim(id: String,store: Store,journal: Journal) -> bool:
	if not JOBS.has(id) or paid(id,store): return false
	var row: Array=JOBS[id]
	if progress(id,store,journal)<row[2]: return false
	var next:=store.snapshot()
	Store.add_experience(next.settings,row[3])
	next.settings.practice_credits=mini(99999,int(next.settings.get("practice_credits",4))+int(row[4]))
	next.awards["commission/"+id]=true
	if next.settings.get("tracking","")==id: next.settings.erase("tracking")
	return store.commit(next)==OK

static func destination(game,id: String) -> Vector2:
	match id:
		"ride","feed": return game.Estate.STABLE_SITE
		"practice": return game.Estate.RANGE_SITE
		"guest","friends":
			var seen: Dictionary=game.inventory.preference("residents_met" if id=="friends" else "addresses_visited",{})
			var nearest:=Vector2.INF
			var outside: Vector3=game.map_position()
			var here:=Vector2(outside.x,outside.z)
			for entry in game.get_tree().get_nodes_in_group(game.visits.Sill.GROUP):
				if seen.has(entry.address()) or not game.estate.is_ancestor_of(entry): continue
				var at: Vector3=entry.global_position+entry.global_basis.z.normalized()*1.5
				var point:=Vector2(at.x,at.z)
				if here.distance_squared_to(point)<here.distance_squared_to(nearest): nearest=point
			return nearest if nearest.is_finite() else Geo.Harbor.town
		"courier":
			var contacts: Dictionary=game.inventory.preference("town_contacts",{})
			for key: String in game.estate.port_town.speakers:
				if contacts.has(key): continue
				var actor: Node3D=game.estate.port_town.speakers[key][0]
				return Vector2(actor.global_position.x,actor.global_position.z)
			return Geo.Harbor.town
		"collector": return game.Estate.STAND
		"camp":
			for i in Geo.CAMPS.size():
				if not game.journal.camps.has(str(i)): return Geo.CAMPS[i]
		"chief": return Geo.WHITE_CRAG
		"track": return Geo.TIGER_TRAIL[clampi(progress(id,game.inventory,game.journal),0,2)]
	return Geo.CAMPS[0]

static func hint(store: Store,journal: Journal) -> String:
	var id:=str(store.preference("tracking",""))
	if JOBS.has(id) and not paid(id,store):
		var job: Array=JOBS[id]
		var n:=progress(id,store,journal)
		if n<job[2]: return "%s  %d/%d"%[job[1],n,job[2]]
	for key: String in JOBS:
		if not paid(key,store) and progress(key,store,journal)>=JOBS[key][2]:
			return "L  领取委托 · "+JOBS[key][0]
	if store.hunter_level()==Store.LEVEL_CAP: return "L  挑战副本 · 星晶精炼"
	return ""

static func render(hud,store: Store,journal: Journal) -> void:
	var body: VBoxContainer=hud._page_body
	var tracked:=str(store.preference("tracking",""))
	var groups: Array=[[],[],[]]
	for id: String in JOBS:
		var idx:=2 if paid(id,store) else (0 if progress(id,store,journal)>=JOBS[id][2] else 1)
		groups[idx].append(id)
	body.add_child(hud._heading("冒险委托　%d / %d　·　Lv.%d　%s"%[groups[2].size(),JOBS.size(),store.hunter_level(),store.experience_caption()],"journal",16))
	body.add_child(hud._paragraph("自动记录进度，点击追踪可标记目的地。20 级后可挑战副本，获得星晶。",13))
	for group in 3:
		for id: String in groups[group]:
			var job: Array=JOBS[id]
			if group==2:
				body.add_child(hud._paragraph("已领取　"+job[0]+" · "+job[1],13))
				continue
			var action: String=["领取","追踪"][group]
			if group==1 and tracked==id: action="重新定位"
			var count:=mini(progress(id,store,journal),job[2])
			var caption:="%s　%s　·　%s  %d/%d"%[action,job[0],job[1],count,job[2]]
			var reward:="训练点 +%d"%job[4]
			if store.hunter_level()<Store.LEVEL_CAP: reward="经验 +%d　"%job[3]+reward
			var button: Button=hud._shortcut(caption,"","journal" if group==0 else "map",hud.commission_requested.emit.bind(id),group==0)
			body.add_child(button)
			body.add_child(hud._paragraph("　　"+reward,13))
