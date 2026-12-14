extends RefCounted
## Fixed territories, including populations away from the trail. Only nearby residents need live actors.
const Geo := preload("res://games/princess/estate_survey.gd")
const Wildling := preload("res://games/princess/princess_wildling.gd")
const GRID := 204
const ENTER := 130.0
const LEAVE := 161.0
const TIGER_ID := -900000
# New colonies have dedicated IDs so old hunt packs and their saved
# respawn timers keep pointing at the same creatures.
const COLONIES := {
	101: [Vector2(85,-711),Wildling.Fauna.DEW_SLIME],
	102: [Vector2(-353,-1410),Wildling.Fauna.TIDE_SLIME],
	103: [Vector2(520,-2945),Wildling.Fauna.EMBER_SLIME],
}
const FRONTIER := {
	111: [Vector2(-65,-675),Wildling.Fauna.MAPLE_PANDA],
	112: [Vector2(135,-945),Wildling.Fauna.ORCHID_MANTIS],
	113: [Vector2(-229,-1455),Wildling.Fauna.CORAL_NEWT],
	114: [Vector2(-79,-1828),Wildling.Fauna.RIVER_KINGFISHER],
	115: [Vector2(236,-3454),Wildling.Fauna.DUSK_SAIL],
	116: [Vector2(389,-3070),Wildling.Fauna.SOLAR_SCARAB],
	117: [Vector2(90,-4250),Wildling.Fauna.FROST_IBEX],
	118: [Vector2(36,-4602),Wildling.Fauna.STAR_PEAFOWL],
}
const GUARDIANS := {
	TIGER_ID: [Geo.WHITE_CRAG,Wildling.TIGER,18],
	-900001: [Vector2(-400,-1668),Wildling.Fauna.TORTOISE,10],
	-900002: [Vector2(602,-3030),Wildling.Fauna.PHOENIX,15],
	-900003: [Vector2(232,-4740),Wildling.Fauna.DRAGON,20],
}
# Every species has a guaranteed slot in the first three members of a
# roadside group. Extra members require clearance at the edge of the site.
const HERDS := [
	[[0,0,0,10],[10,11,16,1],[12,13,36],[14,15,4],[1,0,11]],
	[[2,8,17],[18,19,20],[21,22,9],[23,37,38]],
	[[3,26,25],[24,39,27],[28,29,5]],
	[[30,31,32],[33,34,35],[40,41,5]]]
var route_packs: Dictionary[int,Array]={}
var habitats: Dictionary[int,Vector2]={}
var live: Dictionary[int,Wildling]={}
var route_sites: Dictionary[int,Vector2]={}
var shelved: Dictionary={}
var respawns: Dictionary={}
var scan_left:=0.0
var sync_left:=0.0
var published:=false

func setup(store) -> void:
	respawns=store.preference("herd_respawns",{}).duplicate()
	route_sites.clear()
	route_packs.clear()
	habitats.clear()
	route_sites[1]=Vector2(24,-657)
	var distance:=0.0
	var next_stop:=260.0
	for i in range(1,Geo.HUNT_ROAD.size()):
		var a: Vector2=Geo.HUNT_ROAD[i-1]
		var b: Vector2=Geo.HUNT_ROAD[i]
		var length:=a.distance_to(b)
		while next_stop<distance+length:
			var id:=route_sites.size()+1
			var point:=a.lerp(b,(next_stop-distance)/length)+a.direction_to(b).orthogonal()*(28 if id%2 else -31)
			if valid_site(point): route_sites[id]=point
			next_stop+=185.0
		distance+=length
	# Keep existing roadside IDs stable for saved respawn timers.
	route_sites[20]=Vector2(-459,-1431)
	var cursor:=[0,0,0,0]
	for key: int in route_sites:
		var at:=route_sites[key]
		var zone:=Geo.biome(at)
		var pack: Array=HERDS[zone][cursor[zone]%HERDS[zone].size()]
		route_packs[key]=pack
		cursor[zone]+=1
		for kind: int in pack.slice(0,3):
			if not habitats.has(kind): habitats[kind]=at
	var colonies := COLONIES.merged(FRONTIER)
	for key: int in colonies:
		var site: Vector2 = colonies[key][0]
		var kind: int = colonies[key][1]
		route_sites[key] = site
		route_packs[key] = [kind] if Wildling.Fauna.tier(kind)==Wildling.Fauna.Tier.ELITE else [kind,kind]
		habitats[kind] = site
	for row: Array in GUARDIANS.values():
		habitats[row[1]]=row[0]

static func valid_site(p: Vector2) -> bool:
	if not Geo.hunt_contains(p) or Geo.camp_at(p,43)>=0: return false
	if Geo.world_plan.occupied(p, 9.0): return false
	for row: Array in GUARDIANS.values():
		if p.distance_squared_to(row[0])<49*49: return false
	if p.distance_to(Geo.BRIDGE)<43 or p.distance_to(Geo.FORD)<32: return false
	if Geo.river_surface_contains(p,8.0) or not Geo.playable(p): return false
	# The atlas shoreline can cut across the older reserve. Leave dry ground
	# around the herd for patrols and approaching players.
	if Geo.Atlas.terrain_weight(p)>.65:
		for side in 8:
			if not Geo.playable(p+Vector2.from_angle(side*PI/4)*14): return false
	return Geo.floor_normal(p).y>.82

func clue_at(p: Vector2) -> int:
	for index in Geo.TIGER_TRAIL.size()-1:
		if p.distance_squared_to(Geo.TIGER_TRAIL[index])<16: return index
	return -1

func inspect_track(game,index: int) -> void:
	if index<0 or index>=Geo.TIGER_TRAIL.size()-1: return
	game.hud._waypoints[0]=Geo.TIGER_TRAIL[index+1]
	game.inventory.set_preference("white_crag_track",maxi(index+1,int(game.inventory.preference("white_crag_track",0))))
	game._note(["宽大的梅花印朝西北延伸 · 下一处踪迹已标记","树皮上挂着白毛 · 沿石坡继续追踪","泥土还很新鲜 · 白石崖领地 Lv.18 已标记"][index])

func _near_sites(p: Vector2) -> Dictionary:
	var sites: Dictionary={}
	for key: int in route_sites:
		if p.distance_squared_to(route_sites[key])<LEAVE*LEAVE: sites[key]=route_sites[key]
	var cell:=Vector2i((p/GRID).floor())
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			var key:=1000+(x+15)*40+(z+30)
			var rng:=RandomNumberGenerator.new()
			rng.seed=Geo.SEED+key*1291
			var point:=Vector2(x+.5,z+.5)*GRID+Vector2(rng.randf_range(-33,33),rng.randf_range(-33,33))
			if p.distance_squared_to(point)>LEAVE*LEAVE or not valid_site(point): continue
			var close:=false
			for route: Vector2 in route_sites.values():
				if route.distance_squared_to(point)<86*86:
					close=true
					break
			if not close: sites[key]=point
	return sites

func refresh(game,visitors: Array,delta: float) -> bool:
	scan_left-=delta
	if scan_left>0: return false
	scan_left=.65
	var desired: Dictionary={}
	var now:=Time.get_unix_time_from_system()
	for visitor: Dictionary in visitors:
		var p: Vector2=visitor.point
		if not Geo.hunt_contains(p): continue
		for guardian: int in GUARDIANS:
			var info: Array=GUARDIANS[guardian]
			_want(desired,guardian,info[0],info[1],info[2],p,now,visitors)
		var sites:=_near_sites(p)
		var sorted:=sites.keys()
		sorted.sort_custom(func(a,b): return p.distance_squared_to(sites[a])<p.distance_squared_to(sites[b]))
		for key: int in sorted.slice(0,3):
			var at: Vector2=sites[key]
			var region:=Geo.biome(at)
			var group: Array=route_packs.get(key,HERDS[region][posmod(key*7,HERDS[region].size())])
			for slot in group.size():
				var id:=-(key*8+slot)
				var position:=at+Vector2.from_angle(.93*key+2.35*slot)*(3.0+slot*1.3)
				if slot>=3 and (not valid_site(position) or Geo.biome(position)!=region): continue
				var level:=Geo.beast_level(region,key+slot,int(visitor.rank))
				_want(desired,id,position,int(group[slot]),level,p,now,visitors)
	var changed:=false
	for id: int in live.keys():
		if desired.has(id): continue
		var beast:=live[id]
		if beast.health<beast.maximum:
			shelved[id]={"hp":beast.health,"level":beast.level,"until":now+100.0,"crew":beast.participants,"roles":beast.roles,"reward":beast.reward_key}
		game.activities._remove_wolf(game,id)
		changed=true
	for id: int in shelved.keys():
		if float(shelved[id].until)<=now: shelved.erase(id)
	for id: int in desired:
		if live.has(id): continue
		var row: Array=desired[id]
		var memory: Dictionary=shelved.get(id,{})
		var beast=game.activities._spawn_wolf(game,id,game.estate.ground(row[0])+Vector3.UP*.03,row[1],int(memory.get("level",row[2])))
		beast.reward_key=str(memory.get("reward",game.Inventory.make_id()))
		beast.health=mini(beast.maximum,int(memory.get("hp",beast.maximum)))
		beast.participants=memory.get("crew",{})
		beast.roles=memory.get("roles",{})
		shelved.erase(id)
		changed=true
	return changed

func _want(desired: Dictionary,id: int,point: Vector2,kind: int,level: int,viewer: Vector2,now: float,visitors: Array) -> void:
	var d:=viewer.distance_squared_to(point)
	if d>pow(LEAVE if live.has(id) else ENTER,2): return
	var key:=str(id)
	if respawns.has(key):
		if float(respawns[key])>now: return
		for visitor: Dictionary in visitors:
			var nearby: Vector2=visitor.point
			if nearby.distance_squared_to(point)<32*32: return
		respawns.erase(key)
	if not desired.has(id) or level>int(desired[id][2]): desired[id]=[point,kind,level]

func reset(game) -> void:
	for id: int in live.keys(): game.activities._remove_wolf(game,id)
	shelved.clear()
	respawns=game.inventory.preference("herd_respawns",{}).duplicate()
	scan_left=0
	sync_left=0
	published=false
