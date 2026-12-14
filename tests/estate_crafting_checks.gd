extends SceneTree

const Craft := preload("res://games/princess/estate_crafting.gd")
const Inventory := Craft.Inventory
const Sandbox := preload("res://games/princess/estate_sandbox.gd")

class Gathering:
	extends Sandbox
	var refreshes := 0
	func available() -> bool: return true
	func refresh() -> void: refreshes += 1

func _initialize() -> void:
	create_timer(8.0).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	_check_recipes()
	_check_transactions()
	_check_legacy_save()
	_check_quick_items()
	_check_food()
	print("ESTATE_CRAFTING_OK")
	quit()

func _check_recipes() -> void:
	var bag := Craft.new(Inventory.new())
	assert(bag.items() == {"wood": 8, "pickaxe": 1, "axe": 1})
	assert(bag.hotbar().size() == 9 and bag.hotbar()[0].is_empty())
	assert(not bag.can_craft("torch") and not bag.craft("torch"))
	assert(not bag.consume("fruit") and not bag.craft("unknown"))
	assert(bag.craft("plank"))
	assert(bag.count("wood") == 7 and bag.count("plank") == 4)
	assert(bag.apply({"arrow": 1, "fruit": 2}))
	assert(not bag.consume("arrow") and bag.count("arrow") == 1)
	assert(bag.consume("fruit") and bag.count("fruit") == 1)
	for output: String in Craft.RECIPES:
		var recipe: Dictionary = Craft.RECIPES[output]
		assert(bag.apply(recipe))
		var before := bag.items()
		assert(bag.can_craft(output) and bag.craft(output))
		assert(bag.count(output) == before.get(output, 0) + Craft.YIELDS.get(output, 1))
		for material: String in recipe:
			assert(bag.count(material) == before[material] - recipe[material])
	assert(bag.consume("arrow") and bag.count("arrow") == Craft.YIELDS.arrow)
	assert(not bag.consume("wood"))

func _check_transactions() -> void:
	var store := Inventory.new()
	var bag := Craft.new(store)
	var scene := {"blocks": {"42": ["wood", 1, 2, 3]}}
	assert(bag.apply({"wood": -1}, scene))
	scene.blocks.clear()
	bag.world().blocks.clear()
	bag.items().clear()
	assert(bag.world().blocks.has("42") and bag.count("wood") == 7)
	var snapshot := store.snapshot()
	for changes in [{"wood": -8}, {"stone": 1, "wood": -8}, {"": 2}, {"apple": 1}, {"wood": true},
			{"coal": 1.5}, {"wood": Craft.MAX_STACK}, {42: 1}]:
		assert(not bag.apply(changes, {}))
	for invalid in [{"prop": Vector3.ONE}, {"a": [NAN]}, {1: "wood"}, "bad", []]:
		assert(not bag.apply({"wood": -1}, invalid))
	assert(store.data == snapshot)
	assert(not bag.set_slot(-1, "wood") and not bag.set_slot(9, "wood") and not bag.set_slot(2, "bad"))
	store.path = "user://%s/missing.json" % Inventory.make_id()
	assert(not bag.apply({"wood": -2}, {}))
	assert(not bag.craft("plank") and not bag.set_slot(5, "wood"))
	assert(not bag.set_quick_item(1, "pie"))
	assert(store.data == snapshot)

func _check_legacy_save() -> void:
	var file := "user://craft_check_%s.json" % Inventory.make_id()
	var store := Inventory.new(file)
	assert(store.award_once("old", {Inventory.AID_KIT: 2}))
	assert(store.set_preference("world_seed", 1001))
	var bag := Craft.new(Inventory.new(file))
	assert(bag.set_slot(5, "brick"))
	assert(bag.apply({"wood": -8, "axe": -1, "pickaxe": -1}, {"placed": [{"x": 4, "z": 9}]}))
	var restored := Inventory.new(file)
	var again := Craft.new(restored)
	assert(again.items().is_empty() and again.hotbar()[5] == "brick")
	assert(again.world().placed[0].z == 9)
	assert(restored.preference("world_seed", null) == 1001)
	assert(restored.count(Inventory.AID_KIT) == 2 and restored.consume(Inventory.AID_KIT))
	assert(again.quick_items() == ["fruit", "bread"])
	assert(again.apply({"pie": 1}))
	assert(again.quick_items() == ["pie", "bread"])
	assert(again.set_quick_item(1, "pie"))
	var saved := Craft.new(Inventory.new(file))
	assert(saved.quick_items() == ["bread", "pie"] and saved.items() == {"pie": 1})
	assert(saved.hotbar()[5] == "brick" and saved.world().placed[0].z == 9)
	assert(again.apply({}, {}))
	assert(Craft.new(Inventory.new(file)).world().is_empty())
	assert(DirAccess.remove_absolute(store.path) == OK)

func _check_quick_items() -> void:
	var store := Inventory.new()
	var bag := Craft.new(store)
	for bad in [null, "fruit", [], [1, "bread"], ["pie", "pie"], ["axe", "bread"], Craft.QUICK_ITEMS]:
		assert(store.set_preference(Craft.SAVE_KEY, {"quick_items": bad}))
		assert(bag.quick_items() == ["fruit", "bread"])
	assert(bag.apply({"fruit": 1, "pie": 1}))
	assert(bag.quick_items() == ["fruit", "pie"])
	assert(bag.apply({"bread": 1}))
	assert(bag.quick_items() == ["fruit", "bread"])
	var snapshot := store.snapshot()
	for i in [-1, 2]:
		assert(not bag.set_quick_item(i, "fruit"))
	for id in ["", "arrow", "wood", "bad"]:
		assert(not bag.set_quick_item(0, id))
	assert(store.data == snapshot)
	var stock := bag.items()
	assert(bag.set_quick_item(0, "pie") and bag.set_quick_item(1, "pie"))
	bag.quick_items().clear()
	assert(bag.quick_items() == ["bread", "pie"])
	assert(bag.items() == stock and bag.hotbar() == Craft.DEFAULT_BAR)
	assert(bag.consume("pie") and bag.count("pie") == 0)
	assert(bag.quick_items() == ["bread", "pie"])
	assert(bag.set_slot(8, "bread") and bag.quick_items() == ["bread", "pie"])

func _check_food() -> void:
	var store := Inventory.new()
	var bag := Craft.new(store)
	var field := Gathering.new()
	field.game = {"health": 100, "combat": {"endurance": 100.}, "indoors": false}
	field.craft = bag
	field.index = 8
	assert(bag.apply({"fruit": 3, "bread": 2, "pie": 1, "bow": 1, "arrow": 1}))
	assert(not field.eat("fruit") and bag.count("fruit") == 3)
	for id: String in Craft.QUICK_ITEMS:
		var count := bag.count(id)
		field.game.health = 20
		field.game.combat.endurance = 53.5
		assert(field.eat(id) and bag.count(id) == count - 1)
		assert(field.game.health == 20 + int(Craft.FOOD_HEAL[id]))
		assert(field.game.combat.endurance == 83.5)
		assert(not field.active and field.index == 8 and field.refreshes == 0)
	assert(not field.eat("pie") and not field.eat("arrow") and bag.count("arrow") == 1)
	assert(field.game.health == 85 and field.game.combat.endurance == 83.5)
	field.game.health = 100
	assert(field.eat("bread") and field.game.combat.endurance == 100.)
	field.active = true
	field.game.health = 94
	field.use(true)
	assert(field.game.health == 100 and field.game.combat.endurance == 100.)
	assert(field.active and field.index == 8 and field.refreshes == 1 and bag.count("fruit") == 1)
	field.use(true)
	assert(field.refreshes == 1 and bag.count("fruit") == 1)
	field.game.health = 55
	store.path = "user://%s/missing.json" % Inventory.make_id()
	assert(not field.eat("fruit") and bag.count("fruit") == 1 and field.game.health == 55)
	field.visuals.free()
