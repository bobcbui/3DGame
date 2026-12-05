extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
const Recovery := preload("res://games/cultivation/cultivation_recovery.gd")
const PINE_MASTER_ALIASES := "顾燧 顾燧传讯 顾燧的传讯 松岫镇顾燧 符师顾燧 松岫符师 松岫镇符师 替命符 pine_master"

static func search(query: String) -> Array[Dictionary]:
	var terms := _words(query)
	var matches: Array[Dictionary] = []
	for topic in _topics():
		if _matches(terms, "%s %s %s %s" % [topic.title, topic.keys, topic.description, topic.aliases]):
			matches.append(topic)
	if not terms.is_empty():
		for id in find_arts(query):
			var art: Dictionary = Data.SKILLS[id]
			var binding := "K · 装入快捷栏"
			if art.effect == "passive":
				binding = "K · 常驻被动"
			elif art.has("trigger"):
				binding = "K · 自动"
			matches.append({
				"title": art.name, "keys": binding,
				"description": art_summary(art),
			})
		for id in find_sites(query):
			if not atlas_person_hint(id, query).is_empty():
				continue
			var station := id in Data.Stations.STATIONS
			var rubbing := id in Data.Stations.RUBBINGS
			if not station and not rubbing and id not in Data.Waypoints.SITES and id not in Data.Yunling.SITES:
				continue
			var site := Data.site(id)
			var actor: String = Data.GUIDE_APPEARANCE.name if id == "home" else site.get("actor", "当地人物")
			var description := "%s。按 M 可直达，找%s按 F。" % [site_details(id, site), actor]
			if Data.Yunling.SITES.has(id):
				description = "%s。按 M 可直达，靠近山碑按 F。" % site_details(id, site)
			if station:
				description += "可接取驿路传书或揭下巡猎悬赏。"
			if rubbing:
				description += "可拓印并收入山河志，收录后可重读题记。"
			matches.append({
				"title": site.title, "keys": "M · F",
				"description": description + str(site.get("description", "")),
			})
		var sites := Data.atlas_sites()
		for chapter: Dictionary in Data.Chapters.CHAPTERS.values():
			var opening: String = sites[chapter.steps[0].site].title
			if _matches(terms, "%s %s %s %s 九章主线" % [Data.Chapters.TITLE, chapter.title, chapter.region, opening]):
				matches.append({
					"title": chapter.title, "keys": "L · F",
					"description": "《%s》· %s。按 L 选择本章，第一项目标在%s。" % [Data.Chapters.TITLE, chapter.region, opening],
				})
		for id: String in Data.Commissions.JOBS:
			var job: Dictionary = Data.Commissions.JOBS[id]
			if _matches(terms, "%s %s %s 独立委托" % [job.title, job.category, id]):
				matches.append({
					"title": job.title, "keys": "L · F",
					"description": "%s · 独立委托。%s 按 L 打开独立委托查看目标。" % [job.category, job.description],
				})
		for realm: String in Data.Wishes.TOKEN_NAMES:
			var title: String = sites[realm].title
			var token: String = Data.Wishes.TOKEN_NAMES[realm]
			var names := PackedStringArray()
			for id: String in Data.Wishes.choices(realm):
				names.append(Data.ITEMS[id][0])
			var rewards := "、".join(names)
			if _matches(terms, "%s %s %s" % [title, token, rewards]):
				matches.append({
					"title": "%s · 宝匣祈愿" % title, "keys": "G · F",
					"description": "按 G 进入本境祈愿，开匣可得 1 枚%s。奖励池包括%s。可祈愿并用本境印记兑换尚未拥有的物品。" % [token, rewards],
				})
		for id: String in Data.Wardrobe.ITEMS:
			var item: Dictionary = Data.Wardrobe.ITEMS[id]
			if _matches(terms, "%s %s" % [item.title, id]):
				var description: String = item.description
				var source: String = item.get("source", "")
				if not source.is_empty():
					description += " 获取条件 · " + source
				matches.append({"title": item.title, "keys": "Y", "description": description})
	return matches

static func find_sites(query: String) -> Array[String]:
	var terms := _words(query)
	var matches: Array[String] = []
	var sites := Data.atlas_sites()
	for id: String in sites:
		var site: Dictionary = sites[id]
		var source: Variant = Data.Waypoints.ALIASES.find_key(id)
		var searchable := "%s %s %s %s %s" % [site.title, site_details(id, site), site.get("role", ""),
			"" if source == null else str(source), id]
		if Data.Cities.SITES.has(id):
			searchable += " 主城 阵台"
		if id == "pine_town":
			searchable += " " + PINE_MASTER_ALIASES
		if id in Data.Stations.STATIONS:
			searchable += " 驿路传书 驿站巡猎 巡猎悬赏"
		if id in Data.Stations.RUBBINGS:
			searchable += " 山河志 野外拓印 重读题记 rubbing inscription"
		if _matches(terms, searchable):
			matches.append(id)
	return matches

static func atlas_person_hint(id: String, query: String) -> String:
	if id != "pine_town":
		return ""
	var aliases := _words(PINE_MASTER_ALIASES)
	for term: String in _words(query):
		if term in aliases:
			return "顾燧在药铺东北侧"
	return ""

static func site_details(id: String, site: Dictionary) -> String:
	var fallback: Dictionary = Data.Waypoints.ESTABLISHED.get(id, {})
	var region: String = site.get("region", fallback.get("region", ""))
	var kind: String = Data.Waypoints.KIND_NAMES.get(site.get("kind", fallback.get("kind", "")), "地面地点")
	var actor: String = site.get("actor", "")
	if id == "trial" or id in Data.REALM_REWARD_ORDER:
		kind = "秘境"
	elif id == "practice":
		kind = "练功场"
	if region.is_empty():
		var point: Vector2 = site.point
		if id == "trial":
			point = Data.GATE
		elif id == "frost":
			point = Data.Commissions.DEN_POINT
		region = Data.world_region_at(point)
	if id == "home":
		actor = Data.GUIDE_APPEARANCE.name
	var parts := PackedStringArray()
	for value: String in [region, kind, actor]:
		if not value.is_empty():
			parts.append(value)
	if id in Data.Stations.STATIONS:
		parts.append("驿站")
	if id in Data.Stations.RUBBINGS:
		parts.append("可拓印")
	return " · ".join(parts)

static func art_types(art: Dictionary) -> PackedStringArray:
	var categories := PackedStringArray([art.type])
	if art.effect == "passive":
		categories.append("被动")
	if art.has("trigger"):
		categories.append("自动")
	if art.get("awakening", false):
		categories.append("觉醒")
	return categories

static func art_summary(art: Dictionary, show_stat_details := true) -> String:
	var tags := art_types(art)
	var family: String = Data.Equipment.FAMILY_NAMES.get(art.get("family", ""), "")
	if not family.is_empty():
		tags.append(family)
	var detail := "%s · %s" % [" / ".join(tags), art.description]
	if art.effect != "passive":
		if show_stat_details:
			detail += " 消耗 %d 灵力，冷却 %.1f 秒。" % [art.cost, art.cooldown]
		if not family.is_empty():
			detail += " 持%s时术法效果提高 %d%%。" % [family, roundi(100 * Data.SKILL_FAMILY_BONUS)]
	elif show_stat_details and not family.is_empty():
		detail += " 持%s时生效。" % family
	return detail

static func find_arts(query: String, category := "") -> Array[String]:
	var terms := _words(query)
	var title := query.strip_edges().to_lower()
	var matches: Array[String] = []
	for id: String in Data.SKILLS:
		var art: Dictionary = Data.SKILLS[id]
		var types := art_types(art)
		if not category.is_empty() and category not in types:
			continue
		if str(art.name).to_lower() == title:
			return [id]
		var family: String = Data.Equipment.FAMILY_NAMES.get(art.get("family", ""), "")
		var trigger := "受击 触发" if art.has("trigger") else ""
		var searchable := "%s %s %s %s %s %s %s" % [art.name, id, " ".join(types), family, art.description, trigger, art.get("aliases", "")]
		if _matches(terms, searchable):
			matches.append(id)
	return matches

static func _matches(terms: PackedStringArray, searchable: String) -> bool:
	var words := _words(searchable)
	var passage := " ".join(words)
	for term in terms:
		if not (term in words if term.length() == 1 and term.unicode_at(0) < 128 else passage.contains(term)):
			return false
	return true

static func _topics() -> Array[Dictionary]:
	var skill_keys := PackedStringArray()
	for slot in Data.SKILL_KEYS.size():
		skill_keys.append(Data.slot_label(slot))
	var interact := OS.get_keycode_string(Data.INTERACT_KEY)
	var topics: Array[Dictionary] = [
		{
			"title": "移动与视角", "keys": "W / A / S / D · 鼠标 · Alt",
			"description": "W、A、S、D 以镜头为基准移动，移动鼠标即可转动镜头，滚轮调整远近。按住 Alt 显示游戏光标，可点击战斗栏和小地图，松开 Alt 恢复镜头操作。舆图等面板打开时会保留鼠标光标。Windows 远程桌面下，把鼠标推到画面边缘可持续转动，往回移一点即可停止续转。",
			"aliases": "走路 镜头 方向 旋转 缩放 光标 鼠标指针 准星 远程桌面 RDP wasd movement camera cursor",
		},
		{
			"title": "跳跃与疾跃", "keys": "空格 · Alt + 点击疾跃",
			"description": "按空格跳跃，跳跃时仍可用 WASD 调整方向。按住 Alt 点击操作栏的「疾跃」，可朝镜头方向跃出约 4.3 米。遇到障碍会缩短距离，操作栏会显示 5 秒冷却的剩余时间。",
			"aliases": "跳 跳跃 定距跳 定向跳 位移 身法 空格 跃起 落地 受阻 跳跃冷却 jump space leap",
		},
		{
			"title": "掠风诀 · 定向冲刺", "keys": "Q（默认）· K",
			"description": "把镜头转向要去的方向，按掠风诀的快捷键即可闪身。按住 Alt 点击已装好的快捷槽也可施展。闪身可躲避伤害，遇到障碍或场地边界会提前停下。按 K 可重新装配。",
			"aliases": "掠风诀 踏云遁 冲刺 瞄准 光标 闪避 躲避 方向 位移 身法 躲技能 风迹 dash dodge cursor movement aim direction",
		},
		{
			"title": "冲刺与奔跑", "keys": "Shift",
			"description": "脱战后点按 Shift 朝移动方向冲刺。站定时朝镜头正前方冲刺。按住 Shift 并用 WASD 移动可持续奔跑。进入战斗时疾跑暂停，仍可移动、跳跃或使用掠风诀闪避。脱离怪物追击且战斗计时结束后恢复疾跑，不耗体力或灵力。",
			"aliases": "步行 跑步 加速 体力 冲刺 shift sprint",
		},
		{
			"title": "交互与对话", "keys": interact,
			"description": "走到人物、灵草或入口旁，看到交互提示后按 F，或直接点击提示按钮。对话中按 F 继续。",
			"aliases": "NPC 许照 说话 提示 采集 采药 开门 interact",
		},
		{
			"title": "药雾坡 · 采集青露草", "keys": "M · F",
			"description": "按 M 搜索药雾坡并点击前往。开局就可以到雾中的石座旁按 F 采青露草，集齐三株后到萝莉宗找许照，推进《青岚山记》。",
			"aliases": "药雾坡 青露草 灵草 药草 采药 herbs",
		},
		{
			"title": "地图与传送", "keys": "M",
			"description": "打开青岚舆图。青点标出当前位置，金环标出任务目标，空心菱形标出正在进行的驿站委托。左键点击地点可直达，右键点击地点或空地可设为路标。也可按地名、地区、人物或类别查找。",
			"aliases": "青岚舆图 导航 路线 位置 路标 目标 快速旅行 区域 青篁村 霜阶关 镜汀渡 芦灯驿 赤砂坊 叠碑坡 听雨坪 风纛原 松岫镇 map travel",
		},
		{
			"title": "地点详情与相连驿路", "keys": "M · 地点详情",
			"description": "在青岚舆图点「地点详情」，再选择图钉或搜索结果，可查看距离、地区、秘境入口、附近地点和相连驿路。贴得很近的图钉可在同处连续点击切换。点详情里的地点可继续查看，选「设为路标」或「前往」执行对应操作。点空地可查看距离并设为自定路标。",
			"aliases": "地点详情 图钉 重叠 切换 附近地点 相连驿路 道路 入口 洞口 接引人 距离 看地图 地图预览 地点列表 inspect atlas routes",
		},
		{
			"title": "行旅小地图", "keys": "M · 点击小地图",
			"description": "右上角小地图随角色移动，标出附近的道路、地点和同游队友。金色标记指向任务、自定路标或航行目的地。目标超出范围时，边缘箭头显示方向和距离。点击小地图可打开舆图，进入秘境或试法台后小地图自动收起。",
			"aliases": "行旅小地图 小地图 雷达 队友位置 朝向 方向 距离 途标 航行 minimap radar map navigation",
		},
		{
			"title": "九城传送", "keys": "M · F",
			"description": "走到任一主城阵台按 F，选另一座主城免费传送。房间内由房主确认出发阵台，确认后全队同步看到落点。九座主城的阵台开局可用。舆图也可查看城镇、附近地点和相连驿路，并直接前往阵台。",
			"aliases": "九城传送 城际传送 主城 城镇 阵台 传送阵 阵门 附近地点 驿路 房主确认 免费 gate city portal",
		},
		{
			"title": "回最近主城与路标", "keys": "T · M",
			"description": "在地面按 T 回最近主城的阵台，落地后立即打开九城传送列表。在房间内，房主按队员在房间中的位置决定最近的主城。乘船时先靠岸，在秘境时先离开。舆图右键点击地点，或在搜索结果及九城传送的相连驿路里选设为路标。淡蓝靶标会记入存档，再右键点击原标记可取消。走到附近时也会自动清除。",
			"aliases": "回城 回最近主城 回主城 回城传送 回城同步 房主确认 目的地 九城传送列表 导航 路标 设为路标 地图 野外 取消路标 recall destination list pin marker",
		},
		{
			"title": "自定路标与抵达", "keys": "M · 鼠标右键",
			"description": "在舆图空地按右键直接设为路标。也可左键先选位置，再点「设为路标」。路标记录在存档里，右上角会显示相对视角的方向和距离。走到约一米内会自动清除，也可右键原标记或点「清除路标」。",
			"aliases": "自定路标 自定义路标 自由路标 任意标点 坐标 标记空地 清除路标 抵达 到达 罗盘 方向 距离 waypoint custom pin navigation",
		},
		{
			"title": "地面路线与行旅见闻", "keys": "M · F",
			"description": "舆图连线标出地面地点之间的行旅路线。到新地点找当地人物按 F 可查看邻近地点。各地提供休息、拓印或采集等服务，开局即可前往。",
			"aliases": "道路 地面 驿站 渡口 关隘 古迹 寺庙 林地 向导 路线 拓印 采药 见闻 road waypoint",
		},
		{
			"title": "九地地界与所在区域", "keys": "M · 地点详情",
			"description": "九个区域开局都可行走。沿地面路线进入另一地区时会显示地区名和风土短句，附近有具名地点时小地图显示地点名。打开舆图的「地点详情」，点击空地可查看该处所属区域。",
			"aliases": "九地地界 州界 区域提示 风土 野外地点 空地归属 霜岭 雁原 松海 青峡 青岚 潮浦 赤岩 竹潇 烟茶 region border",
		},
		{
			"title": "驿路传书", "keys": "M · F · L",
			"description": "地图搜索「驿站」可找到全部 %d 处接取地点。到任一驿站找当地人物，选择「接取驿路传书」。任务页显示收信驿站和前往按钮，到站按 F 选择「送达驿路传书」。送信无时限，交付后可接下一封。" % Data.Stations.STATIONS.size(),
			"aliases": "驿站委托 动态送信 驿信 送信 收信 交信 信件 邮差 跑腿 courier delivery letter",
		},
		{
			"title": "驿站巡猎", "keys": "M · F · L",
			"description": "到任一驿站找当地人物，选择「揭下巡猎悬赏」。从任务页可前往标记的巡猎营地，击退两名营地守卫后回发榜驿站，选择「结算驿站巡猎」。巡猎与送信可同时接取，结算后可再次揭榜。",
			"aliases": "驿站委托 巡猎悬赏 营地守卫 地面营地 发榜 结算 委托 巡猎 contract bounty camp",
		},
		{
			"title": "联机巡猎与助攻", "keys": "P · M · F · L",
			"description": "同房队员可一起攻击巡猎营地的守卫，共享敌人的气血与倒地状态。近期打中过该守卫、击败时仍在附近的存活队员可获得助攻。击败与助攻可同时计入匹配的个人悬赏和正在追踪的章节巡猎。悬赏完成后回各自的发榜驿站领赏，章节进度在 L 查看。",
			"aliases": "联机巡猎 联机野外 营地共战 野外营地 巡猎悬赏 章节巡猎 章节助攻 营地守卫 共享守卫 助攻 发榜 个人悬赏 房间 patrol assist bounty",
		},
		{
			"title": "巡猎守卫的扇形预警", "keys": "W / A / S / D · Q · M",
			"description": "靠近营地守卫后，它会追过来。地上亮起扇形时，出招方向已固定。走到侧后方或用掠风诀闪出亮区即可避开。离开营地防区后，守卫会返回自己的位置并逐步回血。",
			"aliases": "普通野怪 营地守卫 扇形预警 方向 闪避 脱战 归位 回血 巡猎 cone warning retreat heal",
		},
		{
			"title": "山河志 · 野外拓印", "keys": "M · F · L",
			"description": "开局即可前往 %d 处野外拓印地点。按 L 展开山河志的地点清单，点击地点可直达。在旧道找当地人物按 F 交谈，在云岭靠近山碑按 F 查看。首次拓印可获灵石与修为。已收录的地点可在山河志点「重读题记」，也可回到当地人物或山碑处重读。" % Data.Stations.RUBBINGS.size(),
			"aliases": "山河志 野外拓印 收录 拓本 题记 铭文 石碑 碑文 拓印 重读 回看 重读题记 rubbing inscription reread re-read read historical tablet monument discovery",
		},
		{
			"title": "回钟渡 · 灯船", "keys": "M · F · L · P",
			"description": "开局即可从舆图前往回钟渡。到南岸或北岸的灯下站稳，脱战后按 F 上船，约 %.1f 秒抵达对岸。跳跃、冲刺和战后回气期间需稍候。单人和联机均可乘船，同房队员可分别登船，也能看到队友乘坐的灯船。乘船时可打开舆图。找温澄听船灯故事可登记在任务页。" % Data.Journey.FERRY_SECONDS,
			"aliases": "回钟渡 灯船 夜航 夜渡 渡船 乘船 过河 南岸 北岸 对岸 码头 船灯 温澄 舟 渡口 沉钟渡 联机渡船 多人过河 队友船只 脱战登船 无法登船 ferry boat",
		},
		{
			"title": "涉水与游泳", "keys": "WASD",
			"description": "浅水区可以涉水走过，进入河道、云汀湖或海岸的深水区时会自动游泳。用 WASD 游向浅滩即可上岸。远处的岛屿可从海上望见，外海的急流会阻止继续远游。",
			"aliases": "游泳 涉水 水深 河流 湖泊 云汀湖 大海 青岚外海 海岛 swim",
		},
		{
			"title": "陆桥过河", "keys": "M · 左键",
			"description": "舆图和小地图用金线标记九座陆桥，开局都能通过。按 M 查找最近的陆桥，用 WASD 沿桥过河。也可在回钟渡按 F 乘灯船。",
			"aliases": "多桥 寻路 择桥 过河 河道 走河 对岸 河岸 桥面 暮岭桥 雾峡桥 叠石桥 青篁桥 西桥 回声桥 风汀桥 镜潮桥 东湾桥 bridge river crossing",
		},
		{
			"title": "西桥急铃", "keys": "M · F · L",
			"description": "开局可到回钟渡西桥。事件尚未开始时，走近药车会听到铃声。药车旁按 F 开始护送，跟紧药车，在拦路后的 %d 秒内击退两只妖狼，再随车过桥。也可在草间拖痕旁按 F 绕行调查，击退守符妖狼后到引妖符旁按 F。开房可接续自己的单人路线。联机时各自选择路线、迎战自己的妖狼，由房主判定完成。首次完成任一路线时各自获 %d 枚灵石和 %d 点修为。超时、走出事件范围、传送、进秘境、加入房间或离队会结束未完成的尝试，可以重试，已得奖励保留。" % [roundi(Data.Journey.ROAD_SECONDS), Data.Journey.ROAD_STONES, Data.Journey.ROAD_XP],
			"aliases": "西桥急铃 桥边急铃 急铃 铃声 铜铃 铃铛 驿道 药商 药车 跟车 护送 伏击 拦路 拖痕 绕行 调查 追查 引妖符 守符 妖狼 霜狼 超时 奖励 联机西桥 个人事件 分支 escort tracks ambush bell",
		},
		{
			"title": "主线任务", "keys": "L",
			"description": "在云岭主峰的萝莉宗找接引弟子桃枝报到，按 M 查看舆图、按 B 查看背包，然后回去复命。可在对话或 L 任务页跳过或继续。技能任务找传法师许照，装扮任务找织衣师绮罗，两者均可直接接取。",
			"aliases": "剧情 新手 跳过 强化 淬灵矿 开局 许照 入门 进度 指引 萝莉宗 青岚山记 quest",
		},
		{
			"title": "%s · 九章主线" % Data.Chapters.TITLE, "keys": "L · M · F",
			"description": "按 L 打开任务页，选择《%s》。开局即可选择、查看或追踪任一章。任务页可直达当前目标，舆图金环也会显示追踪位置。完成本章五项目标后，回章节页领取灵石与修为。" % Data.Chapters.TITLE,
			"aliases": "四野回声 九章主线 章节 章末奖励 结卷奖励 追踪 前往目标 剧情 领取 九日还天 story chapter",
		},
		{
			"title": "章节秘笈", "keys": "L · B · K",
			"description": "《四野回声》第三至第六章结卷时各附一本秘笈。按 B 打开秘笈分类，翻阅可学会分晷砂印、空钟回响、双岸镜裁或还薪炉心，再按 K 选择装配键位。",
			"aliases": "主线秘笈 结卷秘笈 章节书籍 四野回声 分晷砂印 空钟回响 双岸镜裁 还薪炉心 chapter manual",
		},
		{
			"title": "章节线索与营地", "keys": "L · F",
			"description": "到当前地点按 F 与人物交谈，并选择对话中的章节目标。符印和线索逐一靠近按 F 查看。章节巡猎可从 L 直达舆图标记的营地，击退或助攻守卫时自动登记，按 F 可查看当前进度。秘境目标要求开启对应的首领宝匣。",
			"aliases": "四野回声 主线任务 章节目标 章节巡猎 章节营地 剧情 对话 调查 符印 线索 收集 营地 追踪 战斗 宝匣 宝箱 秘境 结卷 story clue",
		},
		{
			"title": "独立委托", "keys": "L · M · F",
			"description": "按 L 打开独立委托，开局可查看并接取全部 %d 项。接取后可追踪，地图金环显示当前有地点的目标。委托页可前往该目标并查看进度，全部完成后回委托页领取奖励。" % Data.Commissions.JOBS.size(),
			"aliases": "独立委托 支线任务 接取委托 追踪 前往目标 待领取 委托奖励 悬赏 行旅 秘境 commission job side quest",
		},
		{
			"title": "查看待领奖励", "keys": "L",
			"description": "右下角任务按钮会显示可领奖励的数量，包括已完成目标的章目和已接取的委托。按 L 打开任务总览，点「待领取」中对应任务的名称，再在详情页领取。",
			"aliases": "待领奖励 领赏 待领取 任务提醒 数字角标 任务快捷键 章目结卷 委托奖励 quest ready reward badge",
		},
		{
			"title": "委托秘笈与术法跳转", "keys": "L · B · K",
			"description": "在 L 领取冰窟巡夜、雷台换索、松根下的水声，分别收藏凝露疗诀、沧浪灵印和绕身钟风的秘笈。按 B 切到「秘笈」阅读，首次翻阅习得对应术法，再次翻阅可查看招式与装配。",
			"aliases": "具名秘笈 委托秘笈 阅读 翻阅秘笈 跳到术法 书卷 藏书 凝露疗诀 沧浪灵印 绕身钟风 冰窟巡夜 雷台换索 松根下的水声 manual scroll skill book",
		},
		{
			"title": "寻狼与线索调查", "keys": "L · F",
			"description": "在独立委托接取寻狼任务，按委托页的顺序拜访人物、查看遗留物和爪印。看到交互提示时按 F，靠近洞口时留意狼嚎。取得的线索会登记在委托页。",
			"aliases": "寒辙寻车 寻狼 狼踪 追狼 车轮 爪印 狼嚎 读线索 追查 冻轮 循迹 wolf trail clue",
		},
		{
			"title": "寒辙寻车 · 晒药架", "keys": "F · L",
			"description": "循线索在霁雪冰窟开匣找回药箱后，回钟渡东侧桑砚秋旁会摆出晒药架。走近按 F 查看，可得知找回的药材已送到药铺，新一批正在晾晒。委托待领时便可查看，领赏和读档后仍可回来。委托奖励从 L 的独立委托页领取。",
			"aliases": "寒辙寻车 桑砚秋 猎户 晒药架 查看晒药架 晾药 晒药 药材 药箱 药铺 萝莉宗 回钟渡以东 东坡 霁雪冰窟 开匣 待领 结算 读档 wolf trail medicine rack",
		},
		{
			"title": "背包与装备", "keys": "B",
			"description": "按法器、秘笈、补给或信物查看物品。选中法器可与手持武器比较。选中丹药可查看存量、预计恢复的气血和冷却状态。法器装入 Z、X、C，丹药装入 5、6、7。点栏位旁的清空按钮可取回法器或丹药，物品仍在背包里。手持法器需先换持或卸下再清栏。",
			"aliases": "包裹 物品 道具 法器 武器 青纹法剑 秘籍 秘笈 补给 信物 清空 清栏 装备对比 预计回复 灵石 修为 inventory bag",
		},
		{
			"title": "普通攻击", "keys": "鼠标左键 / J",
			"description": "左键或 J 出手，命中当前法器射程内最近的敌人。用 WASD 接近射程外的目标。剑类挥斩、重刀劈击、长枪突刺。向赤砂坊的炎知衡学火铳，向青篁村的唐栖学法杖，初学该门可获对应武器。在 B 装备后，普通攻击分别发射曳光弹或灵珠。同游时可看到房主确认的队友出手。留意敌人脚下的橙色预警圈，及时离开攻击范围。",
			"aliases": "战斗 平砍 攻击 普攻 出手动作 挥剑 劈刀 重斩 枪刺 动作同步 近战 闪避 石灵 敌人 attack combat animation swing thrust",
		},
		{
			"title": "术法装配与释放", "keys": "K · " + " / ".join(skill_keys),
			"description": "按 K 搜索术法或筛选类别。看向射程内的地面可指定术法落点。平视时，部分攻击术法会自动选取镜头前方射程内的可见敌人。按住 Alt 可点击术法栏施放，点击自动术法的栏位可打开 K 查看。常驻被动不占快捷栏。",
			"aliases": "法术 技能 招式 键位 快捷键 技能栏 冷却 灵力 瞄准 最近落点 鼠标点击 栏位 出招 参悟 自动 被动 觉醒 spell skills",
		},
		{
			"title": "法器术法谱", "keys": "K",
			"description": "按 K 后点「法器术法谱」，切换符剑、飞剑、玄刀、龙枪、潮剑、火铳或法杖。未习得的招式会标出传授地点。靠近师父按 F 选择「请教术法」，习得后即可装配和提升精通。常驻专精随手持法器生效。点「返回术法列表」可搜索所有术法。",
			"aliases": "术法谱 流派谱 术法树 技能树 五系 法器流派 法器专精 觉醒 符剑 飞剑 玄刀 龙枪 潮剑 school",
		},
		{
			"title": "自动术法 · 灵莲续命与返照灵纹", "keys": "K",
			"description": "从 K 选择「自动」并装入快捷栏。灵莲续命在存活且气血低于一半时发动，冷却结束后若气血仍低可再次回复。返照灵纹在承受攻击后反震身边的敌人，护盾吸收整次伤害时也会触发。两式各有冷却，发动时无需消耗灵力。",
			"aliases": "自动术法 灵莲续命 返照灵纹 半血 低气血 自动治疗 自动回血 受击反击 反震 无消耗 自动触发",
		},
		{
			"title": "七个基础技能与快速装配", "keys": "K · 鼠标左键 · " + " / ".join(skill_keys),
			"description": "入岛时 Q、E、R、1、2、3、4 已装满基础术法。按 K 预选键位再选择已学术法，或先选招式再按快捷键替换。将已装术法移到另一键时，两格互换。U 试法台也支持互换，离场后恢复实战配置。",
			"aliases": "基础术法 起始技能 入门 技能栏 快捷槽 预选 装入预选键 选中 快速装配 按键 交换 互换 换位 请教 师父 equip shortcut slot swap",
		},
		{
			"title": "术法落点 · 紫霄连雷与沧浪灵印", "keys": "K",
			"description": "习得后可在 K 装配。紫霄连雷从施法落点附近选首个目标，随后以每次命中的敌人为起点跳向下一名。看向自己留下的双潮归墟水阵施放，可引爆水阵。沧浪灵印在落点立即爆发一次，范围内的敌人同时受击。",
			"aliases": "基础术法 常用术法 紫霄连雷 沧浪灵印 连锁 首击 雷弧 锁敌 鼠标 水印 双潮归墟 水阵 引爆 fold wave",
		},
		{
			"title": "瞄准路线 · 流萤符刃与虚空遁", "keys": "K",
			"description": "习得后可在 K 装配。流萤符刃沿中央及左右各约 16° 的三条窄线同时贯穿，敌人站在交叠处也只受击一次。虚空遁须在落地后施放，起手和实际落点都会留下灵影，靠近河岸或秘境边缘时会缩短位移。",
			"aliases": "基础术法 常用术法 流萤符刃 虚空遁 三刃 三线 贯穿 交叠 瞬移 位移 落地 灵影 河岸 边界 fan shadowstep",
		},
		{
			"title": "术法位移与牵引", "keys": "K",
			"description": "虚空遁、万竹穿林和飞叶归身遇到墙柱、深水或场地边缘时，会提前停在可落脚处。赤龙摄魂牵引和回风罡击退的敌人也会被障碍拦住。万竹穿林按实际穿过的路径结算伤害。",
			"aliases": "术法位移 墙柱 穿墙 碰撞 阻挡 障碍 牵引 拉拽 击退 河岸 岸边 擂台 冰柱 虚空遁 万竹穿林 飞叶归身 赤龙摄魂 回风罡 displacement collision pull",
		},
		{
			"title": "地面阵法 · 玄冰梅阵与甘霖灵阵", "keys": "K",
			"description": "两式习得后可从 K 装入快捷栏，用鼠标选阵心。玄冰梅阵使敌人在 2 秒内无法移动，敌人仍可继续施法。甘霖灵阵持续 4 秒，每隔 1 秒脉动一次，布阵者只有在脉动时站在阵内才会回复气血。",
			"aliases": "基础术法 常用术法 玄冰梅阵 甘霖灵阵 瞄准 冰阵 冻结 定身 移动 蓄势 治疗阵 回血 自疗 脉动 frost springwell",
		},
		{
			"title": "归元护体 · 回复与减伤", "keys": "K",
			"description": "习得后可从 K 装入快捷栏，满气血时也可施放。回复气血后，2.8 秒内先把所受伤害降到四分之一，再由已有护盾吸收。护灯挑战中，被首领的伤害灵式命中仍会熄灯。",
			"aliases": "基础术法 常用术法 归元护体 减伤 承伤 回复 满血 护盾 护灯 首领 灵式 guard",
		},
		{
			"title": "持续护盾与护体", "keys": "气血栏",
			"description": "气血栏下方显示护盾剩余点数和时间。护盾用尽或到期后，脚下的金色护印和数值会消失。翠色内环与独立倒计时代表归元护体的减伤效果。两种效果可同时生效。",
			"aliases": "持续护盾 护盾持续 剩余盾值 护盾值 护体 归元护体 青岚护印 屏障 金环 翠环 防护 倒计时 shield guard protection",
		},
		{
			"title": "战斗飘字", "keys": "战斗中自动显示",
			"description": "命中敌人或木靶时出现淡金色伤害数字。玩家受伤显示红色减号，治疗显示绿色加号，护盾吸收显示青色数值。护印破裂、护符触发和护灯熄灭各有独立提示。同游时也能看到附近共战的结算反馈。",
			"aliases": "战斗飘字 伤害数字 跳字 伤害 治疗 回血 护盾吸收 护印破裂 护符触发 护灯 灵灯 熄灭 战斗反馈 combat text damage numbers heal shield absorb lantern",
		},
		{
			"title": "章节术法 · 分晷砂印与双岸镜裁", "keys": "K",
			"description": "习得后可在 K 装配。分晷砂印在施法落点的前、中、后各留一印，印心相隔约 1.4 米。落印后可继续移动，三印会在 0.65 秒后于原处同时爆发。双岸镜裁以施法落点为交点，两刃分别向左、右斜出 45°。目标即使位于交点也只受一次伤害。",
			"aliases": "四野回声 九日还天 逆晷砂坛 覆沙天衡 给水车留一条路 沙中第十三刻 映霁镜渊 倒影剑庐 两张都真的渡单 镜中第二岸 瞄准 延时 纵列 三枚砂印 镜刃 交叉 重叠 sandseal mirrorleaf",
		},
		{
			"title": "章节术法 · 空钟回响与还薪炉心", "keys": "K",
			"description": "两式习得后可从 K 装入快捷栏，以出手时的位置为中心。空钟回响可打断距你 0.72 至 3.15 米的敌人的蓄势。敌人贴身时，退开一点让目标进入钟环。还薪炉心在约 2.09 米内伤及所有敌人，每命中一名就为你回复 9 点气血，最多计三名。",
			"aliases": "四野回声 九日还天 落钟回廊 无声钟窟 不收契的钟 钟腹有书 赤壤烟窑 烬字火窑 窑门留火 一窑万姓 内圈 钟环 空心 打断 蓄力 炉火 近身 回血 hushbell hearth",
		},
		{
			"title": "法器术法的出招与瞄准", "keys": "K",
			"description": "习得后可把青篁三叠、八荒地锁和赤龙摄魂装入快捷栏，持相应法器可强化。青篁三叠锁定起手的瞄准方向，立即扫出一剑，再每隔 0.13 秒沿同一扇面出剑，共三次。八荒地锁在起手脚下留下地锁，0.55 秒后在原地爆发并打断阵内敌人的蓄力。赤龙摄魂向瞄准方向放出火索，命中窄线内最近的敌人。存活目标可被拉近最多 3.15 米，距离受地形限制。",
			"aliases": "武器术法 法器术法 青篁三叠 飞剑 三连 连击 扇面 八荒地锁 玄刀 地锁 延时 打断 蓄力 赤龙摄魂 龙枪 火索 拉拽 拉近 拉怪 willow flurry mountain quake spear hook",
		},
		{
			"title": "法器术法的穿刺与后撤", "keys": "K",
			"description": "这四种术法习得后可装入快捷栏，持相应法器可强化。飞叶归身沿瞄准方向贯穿敌人，随即向后退最多约 3.33 米，距离受地形限制。镇岳翻印横扫前方约 5.08 米内的宽扇面，每名目标承受 62 点基础伤害。离火贯虹沿约 11.73 米的窄线贯穿敌人，每名承受 41 点基础伤害。分海月轮沿约 10.85 米的宽线贯穿敌人，每名承受 42 点基础伤害。",
			"aliases": "法器术法 飞叶归身 飞剑 后撤 遁开 镇岳翻印 玄刀 扇面 横扫 离火贯虹 龙枪 窄线 贯穿 直刺 分海月轮 潮剑 水刃 宽线 willow retreat mountain cleave spear thrust tide blade",
		},
		{
			"title": "觉醒术法 · 雷坛、震环与月潮", "keys": "K",
			"description": "在 K 页按「觉醒」筛选，习得后可装入快捷栏。九霄雷坛在施法落点立即降雷，再每隔 0.42 秒降雷一次，共三次，半径约 3.22 米。三叩山门以起手脚下为圆心，三道震环每隔 0.4 秒由内向外迸发，最远 6.72 米，命中时打断蓄力。两海同月在落点左右各 2.52 米处起潮，每圈半径约 2.66 米，重叠处只命中一次。0.65 秒后，两潮在原落点汇合，半径扩大到约 4.03 米。",
			"aliases": "觉醒 九霄雷坛 符剑 降雷 雷台 雷阵 三叩山门 玄刀 震环 震波 打断 蓄力 两海同月 潮剑 双潮 月潮 合流 重叠 storm canon earth verdict moon confluence",
		},
		{
			"title": "觉醒术法 · 突进与枪尖", "keys": "K",
			"description": "万竹穿林从地面朝鼠标方向突进，最多 5.95 米，遇地形会提前停下。斩击只覆盖实际经过的路段，总宽 2.24 米。天门贯日沿鼠标方向贯穿前方 15.4 米，枪尖最后 40% 路段的命中伤害提高 50%。习得后可在 K 页装配。",
			"aliases": "觉醒 万竹穿林 飞剑 突进 位移 截断 路径 落地 天门贯日 龙枪 枪尖 贯穿 尖端 增伤 bamboo gale sun lance",
		},
		{
			"title": "星陨法阵形态", "keys": "K",
			"description": "习得星陨法阵后，可在 K 术法页的星陨法阵卡片选原式、聚星或星雨，再装入快捷栏。原式兼顾范围和伤害，聚星缩小范围、提高每轮伤害，星雨扩大范围、降低每轮伤害。看向要布阵的地面并按快捷键，预告 %.2f 秒后降下 %d 轮星陨，每轮间隔 %.2f 秒。练功场、野外和联机秘境均可施放。" % [Data.FieldArts.STARFALL.delay, Data.FieldArts.STARFALL.waves, Data.FieldArts.STARFALL.interval],
			"aliases": "坠星阵 星陨法阵 星阵 原式 聚星 星雨 形态 鼠标 地面 瞄准 starfall focus shower",
		},
		{
			"title": "双潮归墟与走雷符", "keys": "K",
			"description": "双潮归墟在施法落点引发两波潮汐。原式两波相隔 %.2f 秒，留下持续 %.0f 秒的水阵。看向自己留下的水阵并施放走雷符，可引爆水阵，对阵内敌人造成雷击。施法落点不在水阵时，走雷符从最近的敌人开始跳跃。练功场、野外和联机秘境均可使用。" % [Data.FieldArts.TIDE_ECHO.interval, Data.FieldArts.TIDE_ECHO.duration],
			"aliases": "双潮归墟 走雷符 连雷 连锁 水阵 水池 引爆 潮汐 鼠标 地面 瞄准 组合 tide echo spark detonate",
		},
		{
			"title": "潮剑铭纹", "keys": "B · K",
			"description": "按 B 可为每把已拥有的潮剑选择原式、回潮或叠浪。施放双潮归墟时，手中潮剑的铭纹会改变水阵。回潮将水阵延长至 %.0f 秒，两波间隔仍为 %.2f 秒。叠浪将水阵半径缩为原式的 %.0f%%，两波间隔缩为 %.2f 秒，水阵持续 %.0f 秒。" % [
				Data.FieldArts.TIDE_RUNES.returning.duration, Data.FieldArts.TIDE_RUNES.returning.interval,
				100.0 * Data.FieldArts.TIDE_RUNES.stacked.radius_scale, Data.FieldArts.TIDE_RUNES.stacked.interval,
				Data.FieldArts.TIDE_RUNES.stacked.duration,
			],
			"aliases": "铭纹 铭刻 符文 潮剑 回澜剑 原式 回潮 叠浪 双潮归墟 走雷符 水阵 半径 潮汐 tide rune returning stacked",
		},
		{
			"title": "练功场试用铭纹", "keys": "F · U · B",
			"description": "在九城试法台旁按 F，或从舆图前往风纛练功场并切换自由试招。按 U 借用或换持潮剑，选择「试演原式」「试演回潮」或「试演叠浪」，便会对木人演示双潮归墟。重新打开 U，可将正在试演的铭纹刻入自己拥有的潮剑。也可按 B 选择铭纹后自行施法。离场时会归还借剑并清除未确认的试用。",
			"aliases": "潮剑铭纹 回潮 叠浪 试用 试演 试招 确认铭纹 回澜剑 借剑 免费借用 归还 九城试法台 风纛练功场 风纛原 贺从野 practice loan preview",
		},
		{
			"title": "修为与境界加成", "keys": "左上角境界",
			"description": "点击左上角角色名下方的境界，查看本阶修为、距下次突破的差额、气血上限与伤害加成。境界伤害加成依次为 0%、5%、10%、16%、23% 和 30%，同时作用于普攻和伤害术法，可与法器精通叠加。自由试法使用最高境界的伤害加成，结算仍留在练习内。",
			"aliases": "境界 修为 进度 突破 经验 阶段 炼气 筑基 金丹 伤害加成 气血上限 普攻 修为圆满 练功 cultivation rank damage experience",
		},
		{
			"title": "术法精通与退点", "keys": "K",
			"description": "习得的术法初始为 1 级，最高 %d 级。会随精通成长的效果每级增加基础值的 %d%%。升一级消耗等同当前等级的点数。在地面脱战后可退回该级花费。开局有 %d 点，每提升一层境界增加 %d 点。同游中，房主确认精通调整后才会结算和保存。" % [
				Data.MAX_SKILL_LEVEL, roundi(100 * Data.SKILL_LEVEL_BONUS), Progress.STARTING_SKILL_POINTS, Progress.SKILL_POINTS_PER_RANK,
			],
			"aliases": "精通 退点 洗点 加点 技能点 境界 成长 proficiency mastery",
		},
		{
			"title": "术法成长", "keys": "K",
			"description": "术法卡在提升前显示当前数值和下一级数值，箭头右侧为提升后的效果。伤害随当前法器、境界、专精和适用的术法变式更新。治疗、护盾、位移和持续时间按对应规则显示。固定数值及满级术法只显示当前值。",
			"aliases": "术法成长 下一级 升级预览 精通预览 伤害预览 治疗 护盾 位移 持续时间 法器专精 mastery preview growth next level",
		},
		{
			"title": "常驻被动", "keys": "K · Z / X / C",
			"description": "厚息经和固元诀习得后可同时生效，1 级各增加 30 和 60 点气血上限。换持法器后，对应流派的专精自动生效。两类被动均不占快捷栏，可在 K 查看当前合计、适用法器和精通成长。",
			"aliases": "常驻被动 自动生效 无需装配 气血叠加 厚息经 固元诀 培元真经 金身真诀 流派 法器专精 passive mastery",
		},
		{
			"title": "丹药", "keys": "5 / 6 / 7",
			"description": "受伤后可使用 5、6、7 丹药快捷栏，也可从背包服用。各类丹药共用 8 秒冷却。",
			"aliases": "小还丹 回血 气血 治疗 恢复 嗑药 吃药 potion heal",
		},
		{
			"title": "脱战恢复气血", "keys": "战斗",
			"description": "攻击出手、延迟伤害命中或遭遇敌人的攻击后，等待 %.0f 秒便会每秒回复 %.1f 点气血，直到回满。护盾吸收的攻击也会重新计时。存活时可在单人、同游野外和共战秘境中恢复。" % [Recovery.COMBAT_REST, Recovery.HEAL_PER_SEC],
			"aliases": "脱战 回血 自动 自然恢复 受击 气血 等待 战斗 休息 休整 护盾 recover regeneration",
		},
		{
			"title": "行旅存档与续玩", "keys": "Esc",
			"description": "游玩中每 8 秒保存安全落脚点、气血和剩余冷却，返回大厅前也会保存。再次进入萝莉修仙传时从记录处继续。秘境和试法台记入地面返回点，灯船航行中记入登船岸，靠岸后记入抵达岸。联机访客保留加入房间前的个人落脚点。",
			"aliases": "续玩 继续 上次位置 存档 保存 落脚点 回到大厅 地面返回点 剩余冷却 离开房间 船 登船岸 出发岸 抵达岸 目的岸 checkpoint save resume",
		},
		{
			"title": "照脉秘境", "keys": interact,
			"description": "从舆图点击照脉秘境，或到照脉门交互，开局便可挑战。可靠近归山阵交互离开，也可从舆图直接去其他地区。",
			"aliases": "副本 地牢 石灵 试炼 照脉门 归山阵 realm dungeon",
		},
		{
			"title": "秘境挑战规则", "keys": "G / M",
			"description": "按 G 或点舆图下方的「挑战规则」，%d 处秘境的三种玩法从开局开放。面板记录秘境总通关次数与各挑战规则的达成次数。" % Data.REALM_REWARD_ORDER.size(),
			"aliases": "模式 变体 通关 地图 试炼 挑战 副本 challenge oath",
		},
		{
			"title": "延时术法与站位", "keys": "W / A / S / D · K",
			"description": "星陨法阵和分晷砂印留在瞄准落点，八荒地锁留在起手脚下。阵印会延时在原处爆发。敌方通常以红橙色圈、线或扇形预警。自己的阵印还未爆发时，也要先移出所有敌方预警，再从安全处把敌人引进阵里。想打断敌人，须在对方结束蓄势前命中。",
			"aliases": "延时 打断 预警 站位 走位 蓄势 同时出手 重叠 敌方 红橙 阵印 落点 地面预警 地面攻击 delayed telegraph positioning",
		},
		{
			"title": "首领灵式与地面预警", "keys": "G · K",
			"description": "首领气血降至一半或以下，接下来的灵式会进入第二阶段。走出地面预警标出的所有区域。预警与实际伤害范围一致，重叠处一轮只判定一次命中。两轮灵式之间，首领仍会普通攻击。需要快速闪开时，把镜头转向安全方向再用掠风诀，默认在 Q。",
			"aliases": "首领 守灵 灵式 术式 半血 二阶段 预警 伤害判定 重叠 走位 掠风诀 遁术 guardian rite telegraph phase",
		},
		{
			"title": "首领气血与蓄势", "keys": "G",
			"description": "进入实战秘境后，屏幕上方显示存活首领的气血、战斗阶段与蓄势进度。金色拖尾标出刚扣掉的气血，中线标记第二阶段。可查看寒魄扑击、破柱失衡和钟牢等状态。打断或施放结束后，蓄势条收起。同游时以房主同步的战况为准。",
			"aliases": "首领气血 首领血条 战况 读条 蓄势 施法条 伤害拖尾 半血分界 破柱 钟牢 boss health cast bar",
		},
		{
			"title": "首领宝匣与开匣返程", "keys": "F",
			"description": "首领倒下时，宝匣会落在它倒下的位置。蓝色封印表示场上还有余敌，清场后宝匣亮起金环。走到匣旁按 F 开匣，结算后返回出发处。共战时，一名队员开匣即可为同轮存活队员分别结算。",
			"aliases": "首领宝匣 首领宝箱 宝匣封印 封存 封印 锁住 余敌 清场 守灵倒下 找宝匣 落点 开匣 开箱 金环 一人开匣 联机返程 boss chest sealed guardian fall",
		},
		{
			"title": "秘境倒下与返程", "keys": "G",
			"description": "实战秘境中气血耗尽会回到本次出发处，恢复气血和灵力，并保留已经得到的击败奖励。联机由房主判定退场，存活队友可继续战斗和开匣。想再加入时，按 G 查看该轮是否仍可加入。",
			"aliases": "秘境倒下 秘境失败 战败返程 倒地 退场 出发处 小队减员 共战死亡 重新加入 defeat return",
		},
		{
			"title": "秘境祈愿与印记兑换", "keys": "G · F",
			"description": "按 G 选择本境的「宝匣祈愿」，在地面可选或取消未拥有的目标。%s固定占 20%%。未设祈愿时，本境奖励均分其余 80%%。设定后，目标占 60%%，其他本境奖励共占 20%%。清场后靠近首领宝匣按 F，获得 1 枚本境印记和一项掉落并返回出发处。攒够 3 枚印记可兑换法器，2 枚可兑换外观。" % Data.ITEMS[Data.Wishes.RELIC][0],
			"aliases": "祈愿 许愿 宝匣 宝箱 首领 掉落 概率 印记 信物 兑换 保底 奖池 战利品 开匣返程 自动返回 出发处 wish redeem loot token",
		},
		{
			"title": "秘境击败与通关奖励", "keys": "G · F",
			"description": "在实战秘境击败一名敌人，立即得到 %d 枚灵石与 %d 点修为。同游时，同轮存活队员分别获奖。十处可祈愿秘境每次开匣另结算本境通关灵石与修为，按 G 可预览。宝匣奖励卡会显示掉落品质、入包或折算结果、印记余额。试法木靶和火印演练无战利品。" % [Data.Realms.DEFEAT_STONES, Data.Realms.DEFEAT_XP],
			"aliases": "击败奖励 击杀奖励 复刷 重复通关 重复掉落 奖励卡 宝匣结算 灵石 修为 boss loot receipt realm rewards",
		},
		{
			"title": "背包里的秘境印记", "keys": "B · 信物",
			"description": "按 B 进入背包的「信物」，可查看十种秘境印记的持有数量、累计开匣次数、当前祈愿和每项奖励所差的数量。选中印记后可直接打开本境的宝匣祈愿。调整祈愿及兑换在地面进行。",
			"aliases": "信物 背包印记 开匣次数 兑换差额 查看库存 bag token marks " + " ".join(Data.Wishes.TOKEN_NAMES.values()),
		},
		{
			"title": "秘境外观穿戴", "keys": "B · G",
			"description": "秘境外观可通过首领宝匣掉落，也可在祈愿页兑换。获得后按 B 在背包穿戴或卸下。每个外观部位可穿戴一件。",
			"aliases": "外观 装扮 换装 穿戴 披风 头饰 发饰 面饰 衣袍 腰饰 背饰 奖励 wardrobe cosmetic outfit",
		},
		{
			"title": "衣橱与试穿", "keys": "Y · B",
			"description": "按 Y 或点背包里的衣橱，分六个部位试穿外观，包括尚未获得的外观。拖动角色可旋转，也可重置视角或近看部位。试穿的外观全部拥有后，可确认穿戴或保存搭配。还原试穿会回到当前穿戴，撤销可恢复刚才换下的外观。清空发型会采用捏脸时的发型。",
			"aliases": "衣橱 衣柜 试穿 预览 更衣 换装 确认穿戴 还原试穿 撤销 近看部位 旋转 重置 捏脸发型 外观 wardrobe fitting preview",
		},
		{
			"title": "衣橱搭配与特效", "keys": "Y",
			"description": "切到搭配页可试穿三套预设搭配，也可给自己的搭配命名、保存并再次试穿。选中已拥有且带特效的外观可以开关特效。特效开关会单独保存，确认穿戴后试穿才会应用到角色。",
			"aliases": "衣橱 衣柜 套装 搭配 保存搭配 预设 自定义 命名 试穿 特效 开关特效 踏雪无痕 wardrobe preset effect",
		},
		{
			"title": "霁雪冰窟 · 冲撞与冰柱", "keys": "G · M",
			"description": "寒魄守灵会沿蓝色预警线冲撞。预警约 1.25 秒，第二阶段缩短到 1.08 秒。看见预警后横移，或瞄准线外地面用掠风诀闪开。场中有四根冰柱，守灵撞碎冰柱后，接下来 3.2 秒内受到的伤害提高 50%。共战时全队看到同一条预警线和冰柱状态。",
			"aliases": "霁雪冰窟 寒魄守灵 首领 冰柱 冲撞 扑击 蓝线 闪身 躲避 撞柱 破冰 易伤 共战 队友 frost lunge pillar",
		},
		{
			"title": "踏雪无痕", "keys": "G · F · B",
			"description": "常规霁雪冰窟也可达成踏雪无痕。从开战到按 F 开启宝匣，避开寒魄守灵的每次冲撞。首次达成可获战绩披风「%s」，在背包穿戴。共战时按每位队员的冲撞命中记录分别判定。被冲撞命中后，开匣仍可领取常规通关奖励。" % Data.ITEMS[Data.FROST_TROPHY][0],
			"aliases": "踏雪无痕 霁雪冰窟 冲撞 躲避 披风 穿戴 霜雪 宝匣 宝箱 frost mantle",
		},
		{
			"title": "落钟回廊 · 钟牢与内震", "keys": "G · F",
			"description": "预警圈跟随你约 1.15 秒，落定后化为钟牢。沉钟回灵在预警和囚禁期间暂停进攻，受困时无法移动、冲刺或施法。按 F 释放两次内震，间隔至少 0.65 秒即可自行破钟。共战时第一次内震会把受困者看到的裂面标给队友，队友可走到裂面附近按 F 解围。钟牢也会在 11 秒后自行消散。",
			"aliases": "落钟回廊 沉钟回灵 钟牢 内震 金圈 钟罩 困住 破钟 按F 裂面 裂纹 钟壁 队友救援 共战 bell prison ring",
		},
		{
			"title": "落钟回廊 · 左键敲击钟壁", "keys": "鼠标左键 · F",
			"description": "共战时，外侧队友用 WASD 走到钟壁外侧，再按左键敲击。击中裂面即可救出队友，敲错的一侧会短暂发红。裂面公开前也可试敲，敲击间隔与手持法器的普攻间隔相同。已公开裂面时，走近按 F 也可敲击，受困者仍可按两次 F 自行破钟。",
			"aliases": "落钟回廊 钟牢 钟壁 钟面 左键 敲钟 试敲 裂纹 红光 标记 解围 共战 内震",
		},
		{
			"title": "%s · 落雷圆印" % Data.Realms.SITES.thunder.title, "keys": "G · M",
			"description": _rite_description("thunder", "紫宵雷仪在你起初站立的位置落下一枚圆形雷印。气血降至一半或以下后，雷印两侧会各多一枚。预警定下后，走到所有雷印都未覆盖的位置。"),
			"aliases": "紫宵雷仪 雷台 雷印 落雷 单圈 三圈 侧雷 引羽落雷 三羽惊雷 半血 地面预警 灵式 thunder lightning",
		},
		{
			"title": "照脉秘境 · 石灵震地", "keys": "G · M",
			"description": _rite_description("stone_guard", "石灵以自身为圆心震地。半血后外侧会再出现一圈震波，可退到两圈之间的空地或远离预警。"),
			"aliases": "照脉石灵 裂岩 震地 石阵 护灯 半血 地面预警 灵式 stone",
		},
		{
			"title": "%s · 扇形潮息" % Data.Realms.SITES.tide.title, "keys": "G · M",
			"description": _rite_description("tide", "皎月潮守朝起手瞄准的方向放出三道潮息，预警从它身前呈扇形展开。气血降至一半或以下后会增加到五道。离开有预警的水道，可从两侧绕到潮守身后。"),
			"aliases": "皎月潮守 潮息 水道 扇形 三道 五道 三分潮息 五叠归潮 半血 地面预警 灵式 tide fan",
		},
		{
			"title": "%s · 藤环空隙" % Data.Realms.SITES.grove.title, "keys": "G · M",
			"description": _rite_description("grove", "听松古根以自身为圆心激起一圈藤脉，近身或退到环外都能躲开这轮灵式。气血降至一半或以下后，外面会多一道藤环。两环之间仍留有空隙。"),
			"aliases": "听松古根 藤环 藤脉 双环 环隙 圈内 圈外 青木生环 森罗双环 半血 地面预警 灵式 grove annulus",
		},
		{
			"title": "%s · 交叉砂线" % Data.Realms.SITES.sand.title, "keys": "G · M",
			"description": _rite_description("sand", "逆针晷灵会让两条砂线穿过你起初站立的位置，形成四向交叉。气血降至一半或以下后，砂线增加为三条，形成六向交叉。离开交点，移进未着色的扇形空隙。"),
			"aliases": "逆针晷灵 砂线 砂针 十字 交叉 四向 六向 扇区 日影贯针 逆晷六针 金晷四正 金晷六辰 半血 地面预警 灵式 sand cross",
		},
		{
			"title": "%s · 双道钟波" % Data.Realms.SITES.bell.title, "keys": "G · M",
			"description": _rite_description("bell", "沉钟回灵会在你起初站立的位置两侧打出平行钟波。气血降至一半或以下后，两道钟波之间还会出现一枚圆形预警。预警结束时钟波造成伤害，走到未着色的位置可避开。"),
			"aliases": "沉钟回灵 钟波 平行 双道 窄道 圆形冲击 双翼缄声 无声回响 半血 地面预警 灵式 bell lanes",
		},
		{
			"title": "%s · 双镜与连线" % Data.Realms.SITES.mirror.title, "keys": "G · M",
			"description": _rite_description("mirror", "镜魄守泉会在你起初站立处和以首领为中心对称的位置各落一道圆形镜印。气血降至一半或以下后，两个圆心之间还会出现一条窄线。向连线外侧走，避开两个镜印。"),
			"aliases": "镜魄守泉 镜印 双镜 镜像 对称 连线 细刃 两岸照影 一线分江 半血 地面预警 灵式 mirror reflection",
		},
		{
			"title": "%s · 炉圈与喷火" % Data.Realms.SITES.kiln.title, "keys": "G · M",
			"description": _rite_description("kiln", "燃颅窑魂脚下和正前方会同时升起炉火。气血降至一半或以下后，背后也会多一道火带。保持在炉圈外，从窑魂两侧绕开前后的火带。"),
			"aliases": "燃颅窑魂 窑灵 炉火 炉圈 火带 喷火 前后 炉膛吐焰 炉门两开 半血 地面预警 灵式 kiln fire",
		},
		{
			"title": "%s · 井字星线" % Data.Realms.SITES.loom.title, "keys": "G · M",
			"description": _rite_description("loom", "悬经星魄用两对相交的星线围住你起初站立的位置，形如井字。气血降至一半或以下后，井字格心也会亮起圆形预警。沿未着色的空隙撤出。"),
			"aliases": "悬经星魄 井字 星线 星格 格心 四线 天机井字 九宫补漏 半血 地面预警 灵式 loom grid",
		},
		{
			"title": "%s · 燃纸火印" % Data.Realms.SITES.pine_camp.title, "keys": "G · M",
			"description": _rite_description("pine_fire", "焦纹狼王会在你起初站立处留下圆形火印。气血降至一半或以下后，还会从狼王身前沿瞄准方向打出一道火带。离开火印时也要让开火带。营救顾燧获得的替命符可挡一次火印。"),
			"aliases": "焦纹狼王 松岫镇 火印 圆印 火带 直线 燃纸火印 双重劫火 半血 地面预警 灵式 替命符 pine fire",
		},
		{
			"title": "封药试炼", "keys": "G · F · B",
			"description": "从秘境挑战选择封药。整场停用背包丹药和 5、6、7 丹药快捷栏。击败敌人后，靠近宝匣按 F 结算。首次完成可获得%s，在背包穿戴。" % Data.ITEMS[Data.OATHS.sealed.reward][0],
			"aliases": "封药 禁药 丹药 消耗品 开箱 宝箱 宝匣 披风 琥珀 sealed",
		},
		{
			"title": "护灯试炼", "keys": "G · F · B",
			"description": "从秘境挑战选择护灯。只有首领的伤害灵式命中才会熄灯，即使护盾挡下伤害也一样。普通攻击会照常伤及气血。击败敌人后，靠近宝匣按 F 结算。灵灯完好即可计入护灯，首次完成可获得%s，在背包穿戴。灵灯熄灭后仍可结算普通通关奖励。" % Data.ITEMS[Data.OATHS.lantern.reward][0],
			"aliases": "护灯 灵灯 熄灭 首领 灵式 普通攻击 护盾 开箱 宝箱 宝匣 披风 月白 lantern rite",
		},
		{
			"title": "松岫镇顾燧", "keys": "M · F",
			"description": "按 M 搜索「顾燧」前往松岫镇，到药铺东北侧按 F。开局可与顾燧的传讯交谈，营救结算后可见本人。两个阶段都能选择「带替命符演练」或「带替命符实战对练」，借来的符能在本场挡下一次火印。正式营救记录和战利品在松岫劫营开匣结算。",
			"aliases": PINE_MASTER_ALIASES,
		},
		{
			"title": "松岫劫营 · 营救顾燧", "keys": "M · G · F · L",
			"description": "从舆图、挑战页或营地外围的林雁回处进入松岫劫营。靠近北侧木笼按 F 营救顾燧，替命符可挡一次狼王火印并保住灵灯。共战队员各获一枚。击败敌人后按 F 开启首领宝匣，顾燧本人会回到松岫镇。每轮先选定的一条路线供全队完成。",
			"aliases": "山寨 营救 顾燧 林雁回 探路人 符师 替命符 北路 木笼 火印 山寨支线 黑松寨 黑松劫营 rescue",
		},
		{
			"title": "松岫劫营 · 追截劫货", "keys": "M · G · F · L",
			"description": "靠近南侧货车按 F 为全队开启追截路线，赶在驮钥角鹿进入东门前拦下它。夺回货钥并清敌后，每位符合条件的队员可在货车旁按 F，或随营地宝匣各领一份押运箱奖励。结算后松岫镇药铺会上架松露散和燧心露。角鹿逃走时仍可领取首领宝匣的普通奖励。",
			"aliases": "山寨 劫货 截货 追货 货车 货钥 劫银 押运 头目 东门 南路 宝箱 黑松寨 黑松劫营 cargo",
		},
		{
			"title": "松岫镇火印演练", "keys": "M · F · U · Q",
			"description": "开局即可前往松岫镇，找药铺东北侧的顾燧传讯借符演练，向药商选「开始火印演练」，或在松岫试法台按 U 选择火印演练。等符纸点燃，靠近符师约 2 米按 Q，用临时回风罡打断。火印会反复演示，U 面板可暂停、查看成功次数或重演。靠近出口按 F 返回。药商另提供火印实战对练。",
			"aliases": "符师 顾燧 松岫镇 松岫试法台 火印演练 火印实战对练 回风罡 燃符 燃纸 蓄力 点燃 打断 暂停 重演 药商 松岫劫营 替命符 fire drill interrupt",
		},
		{
			"title": "青篁村炼药", "keys": interact,
			"description": "到青篁村与当地人物交互，查看配方，用背包中收集到的材料炼药。",
			"aliases": "炼丹 配方 丹药 草药 药材 炼制 药师 brew medicine",
		},
		{
			"title": "霜阶关剿敌悬赏", "keys": interact,
			"description": "到霜阶关与当地人物交互，接取剿敌悬赏。击败任意秘境中的三个敌人后返回结算，在任务页可查看进度。",
			"aliases": "契约 悬赏 石兽 击败 委托 支线 关口 contract bounty",
		},
		{
			"title": "镜汀渡送信", "keys": interact,
			"description": "在镜汀渡领信，再到芦灯驿交付。进入目的地后，靠近交接人物并交互。",
			"aliases": "镜汀渡私信 信件 送信 跑腿 邮差 驿站 支线 镜汀渡 芦灯驿 courier letter",
		},
		{
			"title": "芦灯驿旅商", "keys": interact,
			"description": "到芦灯驿与旅商交谈，查看可购买的补给。买到的物品可在背包查看。",
			"aliases": "商店 交易 买 卖 货物 补给 灵石 驿站 merchant shop vendor",
		},
		{
			"title": "游戏设置与返回大厅", "keys": "Esc",
			"description": "游玩时按 Esc，或点左上角的「设置」，可打开游戏设置。面板打开时按 Esc 可关闭。设置页可打开游戏帮助或联机房间，点「返回大厅」即可离开萝莉修仙传。从设置进入联机房间时，关闭联机面板会返回设置。",
			"aliases": "退出 关闭面板 返回 帮助 大厅 菜单 设置 联机房间 escape close options settings",
		},
		{
			"title": "声音与显示设置", "keys": "Esc",
			"description": "在设置中把总音量调到 0–100%，点击「试听」检查效果。显示模式可选窗口或全屏，3D 渲染比例可选 70%、85% 或 100%，帧率上限可选 30、60 或 120 FPS。",
			"aliases": "声音 音量 静音 试听 显示 窗口 全屏 三维 渲染比例 画质 分辨率 帧率 FPS 30 60 120 volume sound fullscreen render graphics",
		},
		{
			"title": "联机房间", "keys": "P",
			"description": "按 P 创建或加入房间。房主选择端口（默认 29741），创建后可复制局域网地址发给同一网络的队友。加入时可输入 IP 地址、域名或 localhost。IPv6 地址附端口时用方括号，输入链路本地地址后可选择本机网络接口。连接途中可取消，断线后可回联机面板重新加入。",
			"aliases": "联机 局域网 联网 组队 多人 房间 创建房间 加入房间 地址 域名 端口 断线 重连 邀请 IPv6 方括号 本机接口 网卡 P LAN localhost multiplayer party",
		},
		{
			"title": "队友与房间成员", "keys": "P",
			"description": "联机面板会显示房主和队友的昵称。在普通地图可看到队友的角色、位置和乘坐的灯船，也可一起清理巡猎营地。西桥急铃可以同时走不同路线，各自迎战和结算奖励。悬赏、其他任务记录、照脉秘境和练功各自进行。离队、房主关房或断线时，访客返回自己的世界。",
			"aliases": "联机 组队 队友 房间 成员 昵称 同屏 普通地图 位置 灯船 退出房间 断线 party presence",
		},
		{
			"title": "联机秘境共战", "keys": "P · G · F",
			"description": "按 G 或到入口查看队友所在秘境、当前规则和人数。点「加入」进入同一轮。每处可祈愿秘境在同一房间只开一轮，队员可分别挑战不同秘境。首领倒下后，本轮停止加入，等队友离场即可重开。清场后，一人靠近宝匣按 F，本轮存活队员各自结算并返回各自的出发处。共战中打开面板，战斗继续进行。照脉秘境、练功场和火印演练各自进行。",
			"aliases": "联机秘境 组队秘境 共战 共同战斗 多人 副本 同一秘境 同一规则 队友规则 开场人数 首领 气血 同步 宝匣 一人开匣 全队返程 队友奖励 印记 掉落 练功 地图 面板 暂停 cooperative co-op multiplayer realm chest",
		},
	]
	topics.append_array([
		{
			"title": "法器与随身栏", "keys": "B · Z / X / C",
			"description": "在背包把法器装入 Z、X、C 三栏。战斗中和秘境里也可按这三个键切换已经装入的法器。调整随身栏或装备未装入的法器，须脱战并离开秘境。风纛练功场可直接调整。切换法器会改变普攻伤害、距离、间隔和术法倍率。法器可向赤砂坊购买，或在秘境首通和复挑战时取得。",
			"aliases": "装备 武器 法器 切换 快速切换 换持 随身栏 装配 脱战 战斗中 秘境 练功场 炼器 战利品 玄刀 飞剑 龙枪 符剑 潮剑",
		},
		{
			"title": "各法器的术法快捷栏", "keys": "K · Z / X / C",
			"description": "按 K 可编辑当前法器的七个术法快捷栏。每把法器记住其术法栏，首次换持沿用当前配置。切回这把法器时会恢复它上次的排布。",
			"aliases": "术法栏 技能栏 快捷栏 独立配置 记忆 保存 排布 法器 换持 切换 快捷键 weapon loadout skill bar",
		},
		{
			"title": "同游快速换持", "keys": "Z / X / C · 术法快捷键",
			"description": "同游野外或共战秘境按 Z、X、C 换持后，可立即按术法键或继续切换法器。等待房主确认期间会暂存最多六条操作，确认后按原顺序执行，并核对所持法器和术法。打开面板、传送、换场或换持失败会清空待执行操作，超过 1.8 秒的操作也会作废。",
			"aliases": "同游 联机 连续换持 快速换持 等待确认 房主确认 排队 队列 术法 法器 切武器 连按 超时 过期 quick switch",
		},
		{
			"title": "行旅商店", "keys": "H · F",
			"description": "按 H 打开「全部货品」，可一并查看在售法器、丹药和已持有的法器。手持法器会优先选中。也可切换到赤砂坊、芦灯驿或松岫镇的货单，或与当地商人按 F 交谈。买卖在地面完成。脱战时购入法器会优先填入空的随身栏。",
			"aliases": "购物 商人 补给 全部货品 总货单 丹药 药铺 赤砂坊 芦灯驿 松岫镇 药商 新货 market",
		},
		{
			"title": "法器买卖与属性对比", "keys": "H · B",
			"description": "在行旅商店或背包选中法器，可查看品质、来源、对应术法，以及相对手持法器的普攻伤害、距离、间隔和术法倍率。普攻间隔越短，出手越快。在「全部货品」或「持有法器 · 出售」选中持有法器即可出售，价格为原价的一半，向下取整。青纹法剑受保护，手持法器须先换持或卸下。随身栏里的法器须脱战后出售，同游时由房主确认清栏。",
			"aliases": "卖法器 出售法器 回收 半价 法器对比 装备比较 品质 来源 差值 伤害 距离 间隔 术法倍率 铜筹符剑 芦花雪刃 武器 shop compare sell",
		},
		{
			"title": "松脂回元散", "keys": "G · F · H",
			"description": "在松岫劫营追截劫货，追回货钥并开匣结算。回到松岫镇药商附近，可按 H 从「全部货品」或松岫镇货单购买松脂回元散，也可按 F 与药商交谈。服用回复 %d 点气血。" % int(Data.Equipment.CONSUMABLES.pine_balm.heal),
			"aliases": "松脂回元散 回元散 丹药 劫货 截回货物 货钥 松岫镇药铺 松岫劫营 买药 药商 特供 pine balm",
		},
		{
			"title": "叠碑坡拓印", "keys": "M · F",
			"description": "从舆图前往叠碑坡，与沈见微交谈可拓印古碑，获得拓本与修为。",
			"aliases": "题记 铭文 石碑 印记",
		},
		{
			"title": "听雨坪休息", "keys": "M · F",
			"description": "到听雨坪与茶博士云满枝交谈并休息，可回满气血、灵力和体力。",
			"aliases": "茶 恢复 补满 休整 休息 整顿",
		},
		{
			"title": "风纛练功场", "keys": "M · F · U",
			"description": "从舆图直接进入，或到风纛原找贺从野按 F。场内按 U 打开练功设置，切换限时挑战或自由试招。限时挑战在 60 秒内击破三靶，记录最佳用时。",
			"aliases": "训练 练功 风纛原 贺从野 木靶 靶子 木桩 计时 纪录 最佳 限时挑战 practice challenge",
		},
		{
			"title": "九城试法台", "keys": "M · F · U",
			"description": "九座城镇各有试法台。靠近后按 F 进入自由试招，进场按 U 可调整临时法器和七栏术法。同游时，脱战后在台旁按 F，由房主确认入场。队友可以继续游历。点 U 面板的「离开试法台」或走到出口按 F，即可回到出发处并恢复入场时的实战气血、灵力和冷却。",
			"aliases": "试法台 城镇 九城 城内 试法 自由试招 木人 离开试法台 出口 回城 城市 城镇训练 联机试法 同游试法 入场权限 房主确认 脱战 野外状态 恢复 冷却 practice court",
		},
		{
			"title": "自由试招与连段记录", "keys": "U · Z / X / C",
			"description": "从各城试法台进入，或在风纛练功场按 U 选择自由试招。可在 Z、X、C 三栏借用任意法器，并为当前法器设置七个术法快捷栏。出招后，右上角实时显示连段和最近几招的命中与伤害。间隔超过 3 秒，下一次出手另开连段。按 U 可看完整的本轮和连段记录，也可重开一轮、重置冷却、让木人回击或离开。离场后恢复实战配装。",
			"aliases": "沙盒 练功场 自由试招 试法 借用法器 临时术法 命中 伤害 逐招统计 术法统计 连段 连击 实时连段 冷却 回击 木人 sandbox training combo",
		},
		{
			"title": "练功场试演星陨法阵", "keys": "U",
			"description": "自由试招时，可在 U 面板选择试演原式、聚星或星雨。面板关闭后会向木人施放一次星陨法阵。再按 U，可以把试演的形态确认写入实战配置。",
			"aliases": "练功场 沙盒 星陨法阵 坠星阵 原式 聚星 星雨 试演 确认实战形态 星阵 修法 practice starfall",
		},
	])
	for site: Dictionary in Data.Realms.SITES.values():
		topics.append({
			"title": site.title, "keys": "M",
			"description": "从舆图直接前往。%s" % site.summary,
			"aliases": "秘境 首领 副本 宝物 奖励",
		})
	return topics

static func _rite_description(kind: String, advice: String) -> String:
	return "%s 起手术式为「%s」，第二阶段改用「%s」。" % [advice, Rites.spec(kind, 1).name, Rites.spec(kind, 2).name]

static func _words(text: String) -> PackedStringArray:
	var normalized := text.to_lower()
	for separator in ["\t", "\n", "\r", "　", "·", "/", "／", ",", "，", "、", "-", "–", "—", "＋", "+"]:
		normalized = normalized.replace(separator, " ")
	return normalized.split(" ", false)
