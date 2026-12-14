extends RefCounted
## Character-owned gathering supplies and terrain edits share one inventory commit.

const Inventory := preload("res://scripts/space_inventory.gd")
const SAVE_KEY := "estate_crafting"
const FRUIT_HEAL := 20
const QUICK_ITEMS := ["fruit", "bread", "pie"]
const FOOD_HEAL := {"fruit": FRUIT_HEAL, "bread": 36, "pie": 65}
const MAX_STACK := 1000000
const STARTING_ITEMS := {"pickaxe": 1, "axe": 1, "wood": 8}
const DEFAULT_BAR := ["", "pickaxe", "axe", "shovel", "spade", "soil", "wood", "torch", "fruit"]
const NAMES := {
	"": "徒手", "soil": "泥土", "stone": "石块", "coal": "煤块", "iron_ore": "铁矿石",
	"wood": "木材", "fruit": "野果", "sapling": "树苗", "plank": "木板", "brick": "石砖",
	"glass": "琉璃", "bow": "星弓", "arrow": "光矢", "knife": "短刀", "spade": "园艺铲",
	"shovel": "铁锹", "pickaxe": "木镐", "axe": "斧头", "torch": "火把",
	"coin":"港币", "seed":"麦种", "grain":"小麦", "hen":"母鸡", "egg":"鸡蛋",
	"flour":"面粉", "bread":"麦香面包", "pie":"野果蛋派",
}
const RECIPES := {
	"flour":{"grain":2},
	"bread":{"flour":1,"wood":1},
	"pie":{"flour":1,"egg":1,"fruit":1,"wood":1},
	"plank": {"wood": 1},
	"brick": {"stone": 2, "soil": 1},
	"glass": {"stone": 1, "coal": 1},
	"torch": {"wood": 1, "coal": 1},
	"spade": {"plank": 2, "stone": 1},
	"shovel": {"plank": 2, "iron_ore": 1},
	"pickaxe": {"plank": 3},
	"axe": {"plank": 2, "stone": 2},
	"bow": {"glass": 2, "sapling": 1},
	"arrow": {"glass": 1, "fruit": 1},
	"knife": {"brick": 1, "iron_ore": 2},
}
const YIELDS := {"plank": 4, "brick": 2, "torch": 4, "arrow": 12}

var _store: Inventory

func _init(inventory: Inventory) -> void:
	_store = inventory

func _record() -> Dictionary:
	var saved: Variant = _store.preference(SAVE_KEY, {})
	return saved if saved is Dictionary else {}

func _stock() -> Dictionary:
	# An explicitly empty bag stays empty on reload. Only new profiles lack this key.
	var saved: Variant = _record().get("items", STARTING_ITEMS)
	return saved if saved is Dictionary else {}

func count(id: String) -> int:
	if id.is_empty() or not NAMES.has(id):
		return 0
	var amount: Variant = _stock().get(id, 0)
	if (amount is float or amount is int) and amount >= 1 and amount <= MAX_STACK and amount == int(amount):
		return int(amount)
	return 0

func items() -> Dictionary:
	var result := {}
	for id: String in NAMES:
		var amount := count(id)
		if amount > 0:
			result[id] = amount
	return result

func hotbar() -> Array:
	var saved: Variant = _record().get("hotbar")
	var slots := DEFAULT_BAR.duplicate()
	if saved is Array and saved.size() == slots.size():
		for index in slots.size():
			if saved[index] is String and NAMES.has(saved[index]):
				slots[index] = saved[index]
	return slots

func set_slot(index: int, id: String) -> bool:
	if index < 0 or index >= DEFAULT_BAR.size() or not NAMES.has(id):
		return false
	var slots := hotbar()
	if slots[index] == id:
		return true
	slots[index] = id
	var next := _record().duplicate()
	next.hotbar = slots
	return _store.set_preference(SAVE_KEY, next)

func quick_items() -> Array:
	var saved: Variant = _record().get("quick_items")
	if saved is Array and saved.size() == 2 and saved[0] in QUICK_ITEMS and saved[1] in QUICK_ITEMS and saved[0] != saved[1]:
		return saved.duplicate()
	# Old profiles can use pie immediately. A manual assignment stays put
	# even after the last serving has been eaten.
	var slots := ["fruit", "bread"]
	if count("pie") > 0:
		if count("fruit") == 0:
			slots[0] = "pie"
		elif count("bread") == 0:
			slots[1] = "pie"
	return slots

func set_quick_item(index: int, id: String) -> bool:
	if index < 0 or index >= 2 or id not in QUICK_ITEMS:
		return false
	var slots := quick_items()
	if slots[1-index] == id:
		slots[1-index] = slots[index]
	slots[index] = id
	var next := _record().duplicate()
	next.quick_items = slots
	return _store.set_preference(SAVE_KEY, next)

func world() -> Dictionary:
	var saved: Variant = _record().get("world")
	return saved.duplicate(true) if saved is Dictionary else {}

# Reject transient engine objects and non-string keys rather than silently saving
# a changed type to JSON after the player has paid for an edit.
static func _can_save(value: Variant, depth := 0) -> bool:
	if depth > 32:
		return false
	if value is Dictionary:
		for key: Variant in value:
			if not key is String or not _can_save(value[key], depth + 1):
				return false
	elif value is Array:
		for entry: Variant in value:
			if not _can_save(entry, depth + 1):
				return false
	elif value is float:
		return is_finite(value)
	else:
		return value == null or value is bool or value is int or value is String
	return true

func apply(changes: Dictionary, scene: Variant = null, keep_food_slots := false) -> bool:
	if _store.storage_error != OK or (changes.is_empty() and scene == null):
		return false
	var stock := items()
	for id: Variant in changes:
		var delta: Variant = changes[id]
		if not id is String or id.is_empty() or not NAMES.has(id):
			return false
		if not delta is int or delta < -MAX_STACK or delta > MAX_STACK or delta == 0:
			return false
		var amount := int(stock.get(id, 0)) + int(delta)
		if amount < 0 or amount > MAX_STACK:
			return false
		if amount == 0:
			stock.erase(id)
		else:
			stock[id] = amount
	var next := _record().duplicate()
	if scene != null:
		if not scene is Dictionary or not _can_save(scene):
			return false
		next.world = scene.duplicate(true)
	# Lock in the displayed choices before consuming food, so a second key
	# press cannot silently use a different dish when a stack runs out.
	if keep_food_slots: next.quick_items = quick_items()
	next.items = stock
	return _store.set_preference(SAVE_KEY, next)

func can_craft(id: String) -> bool:
	if not RECIPES.has(id) or _store.storage_error != OK or count(id) + int(YIELDS.get(id, 1)) > MAX_STACK:
		return false
	var recipe: Dictionary = RECIPES[id]
	for material: String in recipe:
		if count(material) < recipe[material]:
			return false
	return true

func craft(id: String) -> bool:
	if not can_craft(id):
		return false
	var changes := {id: YIELDS.get(id, 1)}
	var recipe: Dictionary = RECIPES[id]
	for material: String in recipe:
		changes[material] = -recipe[material]
	return apply(changes)

func consume(id: String) -> bool:
	if id in QUICK_ITEMS: return apply({id: -1}, null, true)
	if id == "arrow" and count("bow") > 0:
		return apply({id: -1})
	return false
