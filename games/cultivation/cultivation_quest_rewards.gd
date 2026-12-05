extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const CATEGORIES := ["学术法","拿装扮","找强化材料"]

static func matches(p: Progress, category: String, player: Vector2, missing := 0) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if category=="拿装扮":
		if p.pouch_colors.size()<2:
			_row(rows,"outfit","","绮罗 · 采药腰囊","雪青 / 艾绿滚边",Data.Sect.TAILOR,p.pouch_colors.is_empty() or p.count("herb_dye")>0)
		if p.tailoring!=Data.Sect.Tailoring.REWARDED:
			_row(rows,"outfit","","初试霓裳","绯樱门佩",Data.Sect.TAILOR,p.tailoring==Data.Sect.Tailoring.FITTED)
	else:
		if p.stage < Data.Quest.COMPLETE:
			var early := p.stage <= Data.Quest.REPORT
			var art: String = Data.GUIDE_HERB_ART if early else Data.GUIDE_REALM_ART
			var qty := Data.GUIDE_HERB_ORE if early else Data.GUIDE_REALM_ORE
			_row(rows,"skill","","许照 · 山门传法",Data.SKILLS[art].name,Data.GUIDE,p.stage in [Data.Quest.REPORT,Data.Quest.RETURN],qty)
		if category=="找强化材料" and p.spring_herb!=Data.Sect.Herb.COMPLETE:
			var gathering := p.spring_herb==Data.Sect.Herb.SEARCH and not p.herb_paused
			_row(rows,"pharmacist","","溪畔凝露","凝露穗交给青蘅",Data.Sect.SPRING_HERB if gathering else Data.Sect.PHARMACIST,p.spring_herb==Data.Sect.Herb.GATHERED and not p.herb_paused,Data.Sect.HERB_ORE_REWARD)
		if category=="学术法" and not p.learned("hearth_draw"):
			_row(rows,"forge","","赤砂坊 · 炉边借卷","《暖炉引息》",Data.site("forge").point,false)
		var facts := p.commission_facts()
		for kind: String in ["chapter","commission"]:
			var chapter := kind=="chapter"
			var catalog := Data.Chapters.CHAPTERS if chapter else Data.Commissions.JOBS
			for id: String in catalog:
				if (p.chapter_book.is_claimed(id) if chapter else p.commission_book.status(id,facts)=="claimed"):
					continue
				var manual := Data.Chapters.manual_for_chapter(id) if chapter else Data.Commissions.manual_for_job(id)
				if category=="学术法" and (manual.is_empty() or p.learned(Data.READING_MANUALS[manual].skill)):
					continue
				var step := p.chapter_book.current(id) if chapter else p.commission_book.current(id,facts)
				var ready := step.is_empty()
				var point: Vector2 = player if ready else Data.site(step.get("site","")).get("point",Vector2.INF)
				if not chapter and not step.is_empty():
					point = p.commission_destination(id)
				var detail := "" if manual.is_empty() else str(Data.ITEMS[manual][0])
				if not chapter and ready and p.commission_book.status(id,facts)=="available":
					detail = "接取后即可结算　"+detail
				_row(rows,kind,id,catalog[id].title,detail,point,ready,Data.CHAPTER_ORE if chapter else Data.COMMISSION_ORE)
		if category=="找强化材料":
			var nearest: String = Data.Stations.STATIONS[0]
			for station_id: String in Data.Stations.STATIONS:
				if player.distance_squared_to(Data.site(station_id).point)<player.distance_squared_to(Data.site(nearest).point):
					nearest = station_id
			var destination := p.station_book.delivery_target
			var station := nearest if destination.is_empty() else destination
			_row(rows,"station",station,"驿路传书","在%s%s" % [Data.site(station).title,"接信" if destination.is_empty() else "交信"],Data.site(station).point,not destination.is_empty(),Data.STATION_ORE)
			var bounty := p.station_book.bounty_target()
			var place := nearest if bounty.is_empty() else bounty
			var point: Vector2 = Data.Stations.CAMPS[place].point if Data.Stations.CAMPS.has(place) else Data.site(place).point
			_row(rows,"station",place,"驿站巡猎","回发榜驿站领取矿石",point,not bounty.is_empty() and bounty==p.station_book.bounty_station,Data.STATION_ORE)
	if missing>0 and rows.any(func(row: Dictionary) -> bool: return row.ore>=missing):
		rows = rows.filter(func(row: Dictionary) -> bool: return row.ore>=missing)
	for row in rows:
		row["distance"] = player.distance_to(row.point)
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.ready!=b.ready: return a.ready
		if not is_equal_approx(a.distance,b.distance): return a.distance<b.distance
		return a.title<b.title)
	return rows

static func _row(rows: Array[Dictionary],kind: String,id: String,title: String,detail: String,point: Vector2,ready: bool,ore := 0) -> void:
	rows.append({"kind":kind,"id":id,"title":title,"detail":detail,"point":point,"ready":ready,"ore":ore})

