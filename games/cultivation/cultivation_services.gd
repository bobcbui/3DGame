extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Equipment := preload("res://games/cultivation/cultivation_equipment.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const HARVEST_LIMIT := 4
const BREW_LEAVES := 2
const BREW_STONES := 3
const BOUNTY_DEFEATS := 3
const BOUNTY_XP := 24
const BOUNTY_STONES := 18
const LETTER_XP := 18
const LETTER_STONES := 10
const PILL_PRICE := Equipment.CONSUMABLES.pill.price
const MEDICINE_STOCK: Array[String] = ["pill", "herb", "salve", "jade_draught"]
const PINE_STOCK: Array[String] = ["pill", "herb", "salve"]
const RECOVERED_STOCK: Array[String] = ["pine_dew", "ember_elixir"]
const ALL_STOCK := "all"
const SHOP_VENDORS: Array[String] = ["forge", "marsh", "pine_town"]
const PINE_MERCHANT_ACCESS_RADIUS := 225.0 * 0.018
const SAND_PRICE := 5

static func stock(site: String, progress: Progress = null, near_pine := false) -> Array[String]:
	match site:
		ALL_STOCK:
			var catalog: Array[String] = []
			for vendor: String in SHOP_VENDORS:
				for item: String in stock(vendor, progress, near_pine):
					if item not in catalog:
						catalog.append(item)
			return catalog
		"forge":
			return Equipment.SHOP_WEAPONS.duplicate()
		"marsh":
			return MEDICINE_STOCK.duplicate()
		"pine_town":
			var supplies := PINE_STOCK.duplicate()
			if progress != null and (progress.pine_results & Data.PINE_CARGO) != 0:
				supplies.append_array(RECOVERED_STOCK)
				if near_pine:
					supplies.append("pine_balm")
			return supplies
	return []

static func vendor_for(item: String, progress: Progress = null, near_pine := false) -> String:
	for vendor: String in SHOP_VENDORS:
		if item in stock(vendor, progress, near_pine):
			return vendor
	return ""

static func near_pine_merchant(point: Vector2) -> bool:
	var merchant: Vector2 = Data.site("pine_town").point
	return point.distance_squared_to(merchant) <= PINE_MERCHANT_ACCESS_RADIUS * PINE_MERCHANT_ACCESS_RADIUS

static func describe(progress: Progress, site: String) -> String:
	match site:
		"forest":
			return ("这里可以采篁叶，请我炼成小还丹。每枚需要 %d 份篁叶和 %d 枚灵石。\n你有 %d 份篁叶、%d 枚灵石。" %
				[BREW_LEAVES, BREW_STONES, progress.count("sage"), progress.spirit_stones])
		"snow":
			if progress.bounty_start < 0:
				return "接下悬赏后，在秘境击败 %d 个敌人，再回霜阶关领赏。" % BOUNTY_DEFEATS
			return "本次悬赏已击败 %d / %d 个敌人。完成后可领取 %d 修为和 %d 枚灵石。" % [
				_bounty_count(progress), BOUNTY_DEFEATS, BOUNTY_XP, BOUNTY_STONES]
		"ferry":
			if progress.count("letter") > 0:
				return "驿信已在你背包里。到芦灯驿找岑一灯交信，舆图可以直接前往。"
			return "我有一封信给芦灯驿的岑一灯。可用舆图直达，送到后领取赏钱。"
		"marsh":
			return "我收照脉灵砂，也卖小还丹和其他疗伤药。镜汀渡送来的驿信可以交给我。\n你现有 %d 枚灵石。" % progress.spirit_stones
		"forge":
			return "炉里备着符剑、飞剑、玄刀、龙枪和潮剑。挑一件称手的法器，到背包里装备。\n你现有 %d 枚灵石。" % progress.spirit_stones
		"pine_town":
			var deliveries := "山货照常售卖。" if (progress.pine_results & Data.PINE_CARGO) == 0 else "找回的药箱已经拆封，铺里新添了松露散和燧心露。"
			return "%s想练燃符时机，可以从这里进火印演练。\n你现有 %d 枚灵石。" % [deliveries, progress.spirit_stones]
	return ""

static func actions(progress: Progress, site: String) -> Array[Dictionary]:
	match site:
		"forest":
			return [
				{"id": "harvest", "label": "采篁叶"},
				{"id": "brew", "label": "炼小还丹（%d 叶 · %d 灵石）" % [BREW_LEAVES, BREW_STONES]},
			]
		"snow":
			if progress.bounty_start < 0:
				return [{"id": "accept_bounty", "label": "接取剿敌悬赏"}]
			return [{"id": "claim_bounty", "label": "结算悬赏（%d / %d）" % [_bounty_count(progress), BOUNTY_DEFEATS]}]
		"ferry":
			if progress.count("letter") == 0:
				return [{"id": "accept_letter", "label": "接取驿信"}]
			return []
		"marsh":
			var offers: Array[Dictionary] = [
				{"id": "buy_pill", "label": "买小还丹（%d 灵石）" % PILL_PRICE},
				{"id": "sell_stone", "label": "出售照脉灵砂（%d 灵石）" % SAND_PRICE},
				{"id": "browse_stock", "label": "查看药铺货单"},
			]
			if progress.count("letter") > 0:
				offers.insert(0, {"id": "deliver_letter", "label": "交付驿信"})
			return offers
		"forge":
			return [{"id": "browse_stock", "label": "查看炼器坊货单"}]
		"pine_town":
			return [
				{"id": "pine_demo", "label": "开始火印演练"},
				{"id": "pine_practice", "label": "火印实战对练"},
				{"id": "browse_stock", "label": "查看松岫药铺货单"},
			]
	return []

static func perform(progress: Progress, site: String, id: String, near_pine := false) -> String:
	if id.begins_with("buy:"):
		return purchase(progress, site, id.trim_prefix("buy:"), near_pine)
	match [site, id]:
		["forest", "harvest"]:
			var amount := mini(BREW_LEAVES, HARVEST_LIMIT - progress.count("sage"))
			if amount <= 0:
				return "随身篁叶已够，炼丹后可再来采。"
			progress.adjust("sage", amount)
			return "采得 %d 份篁叶。" % amount
		["forest", "brew"]:
			if progress.count("sage") < BREW_LEAVES or progress.spirit_stones < BREW_STONES:
				return "炼丹需要 %d 份篁叶和 %d 枚灵石。" % [BREW_LEAVES, BREW_STONES]
			progress.adjust("sage", -BREW_LEAVES)
			progress.spirit_stones -= BREW_STONES
			progress.adjust("pill", 1)
			return "炼成一枚小还丹，已放入背包。"
		["snow", "accept_bounty"]:
			if progress.bounty_start >= 0:
				return "这份悬赏已接取。"
			progress.bounty_start = progress.defeated
			return "已接取霜阶关悬赏。前往任一秘境击败 %d 个敌人。" % BOUNTY_DEFEATS
		["snow", "claim_bounty"]:
			if progress.bounty_start < 0:
				return "请先接取悬赏。"
			if _bounty_count(progress) < BOUNTY_DEFEATS:
				return "悬赏尚差 %d 个敌人。" % (BOUNTY_DEFEATS - _bounty_count(progress))
			progress.bounty_start = -1
			progress.xp += BOUNTY_XP
			progress.spirit_stones += BOUNTY_STONES
			return "悬赏已结算，获得 %d 修为和 %d 枚灵石。" % [BOUNTY_XP, BOUNTY_STONES]
		["ferry", "accept_letter"]:
			if progress.count("letter") > 0:
				return "请把背包里的信送到芦灯驿。"
			progress.courier_pending = true
			progress.adjust("letter", 1)
			return "已接取驿信。请到芦灯驿交给岑一灯。"
		["marsh", "deliver_letter"]:
			if progress.count("letter") == 0:
				return "先到镜汀渡找叶孤舟接取驿信。"
			progress.adjust("letter", -1)
			progress.courier_pending = false
			progress.deliveries += 1
			progress.xp += LETTER_XP
			progress.spirit_stones += LETTER_STONES
			return "驿信已送达，获得 %d 修为和 %d 枚灵石。" % [LETTER_XP, LETTER_STONES]
		["marsh", "buy_pill"]:
			return purchase(progress, site, "pill", near_pine)
		["marsh", "sell_stone"]:
			if progress.count("stone") == 0:
				return "背包里没有照脉灵砂。"
			progress.adjust("stone", -1)
			progress.spirit_stones += SAND_PRICE
			return "售出一份照脉灵砂，获得 %d 枚灵石。" % SAND_PRICE
	return "这里没有这项服务。"

static func purchase(progress: Progress, site: String, item: String, near_pine: bool, quantity := 1) -> String:
	var vendor := vendor_for(item, progress, near_pine) if site == ALL_STOCK else site
	if item not in stock(vendor, progress, near_pine):
		return "这家商铺没有该物品。"
	var name: String = Equipment.ITEM_ROWS[item][0]
	if Equipment.WEAPONS.has(item) and progress.count(item) > 0:
		return "你已拥有%s。" % name
	var price := Equipment.price(item)
	if quantity < 1 or (Equipment.WEAPONS.has(item) and quantity != 1):
		return "购买数量无效。"
	if quantity > floori(float(progress.spirit_stones) / price):
		return "灵石不足，%s每份需要 %d 枚灵石。" % [name, price]
	progress.spirit_stones -= price * quantity
	progress.adjust(item, quantity)
	if Equipment.WEAPONS.has(item):
		progress.record_weapon_purchase(item)
		return "买到%s，已放入背包。" % name
	return "买到%s，背包内现有 %d 份。" % [name, progress.count(item)]

static func _bounty_count(progress: Progress) -> int:
	return clampi(progress.defeated - progress.bounty_start, 0, BOUNTY_DEFEATS)
