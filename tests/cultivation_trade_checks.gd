extends SceneTree
## Optional loopback mode runs -- host|guest <directory> <port> in separate processes.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WildArena := preload("res://games/cultivation/cultivation_wild_arena.gd")
const HELD := "bamboo_flight"
const DROP := "abyss_moon"
const ODD_DROP := "sun_dial"
const PINE_MEDICINE := "pine_balm"
const ORIGIN := Vector2(0, 25)
const TIDE_BAR := ["tide_echo", "barrier", "gust", "spark", "restore", "seal", "fan"]
const EMPTY_HAND_BAR := ["dash", "restore", "barrier", "gust", "spark", "seal", "fan"]

var profile_path := "user://cultivation_trade_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session
var role := ""
var rendezvous := ""
var room_port := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] in ["host", "guest"]:
		role = args[0]
		rendezvous = args[1]
		room_port = args[2].to_int()
	create_timer(45).timeout.connect(func():
		_remove_save()
		push_error("Cultivation trade checks did not complete")
		quit(1)
	)
	call_deferred("_check" if role.is_empty() else "_check_party")

func _check() -> void:
	assert(_seed())
	_open_session()
	assert(_check_all_stock())
	assert(_check_new_stock())
	assert(_check_trade_help())
	assert(_check_invalid_sales())
	assert(_check_ground_combat())
	assert(_check_realm_trade_denial())
	assert(_check_duplicate_resale())
	assert(_check_supplies_and_clear())
	assert(await _check_reload())
	assert(_check_pine_locality())
	if DisplayServer.get_name() != "headless":
		assert(await _check_native_selection())
	_remove_save()
	print("MORPH_CULTIVATION_TRADE_OK")
	quit()

func _check_trade_help() -> bool:
	_press(KEY_F1)
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null and search.has_focus())
	for entry: Array in [["出售法器 半价", "法器买卖与属性对比"], ["清栏 预计回复", "背包与装备"]]:
		search.text = entry[0]
		search.text_changed.emit(search.text)
		var labels := game.journal.page_content.find_children("*", "Label", true, false)
		assert(labels.any(func(label: Label): return entry[1] in label.text), entry[1])
	_close()
	return true

func _check_party() -> void:
	assert(_seed())
	_open_session()
	if role == "guest":
		_press(KEY_K)
		var search := game.journal.find_child("SkillSearch", true, false) as LineEdit
		search.text = Data.SKILLS.mountain_quake.name
		search.text_changed.emit(search.text)
		_click("Slot_mountain_quake_0")
		_close()
	game.set_physics_process(true)
	_press(KEY_P)
	if role == "host":
		_party_field("PartyPort", str(room_port))
		_click("PartyHostButton")
		assert(game.party.mode == "host")
		_mark("host_ready")
	else:
		assert(await _wait_mark("host_ready"))
		_party_field("PartyAddress", "127.0.0.1:%d" % room_port)
		_click("PartyJoinButton")
	assert(await _wait(func(): return game.party.members.size() == 2 and game.wild.attached \
		and _ground_actor().get("prepared", []) == [HELD, "", DROP], "room did not register both owners"))
	_close()
	if role == "host":
		var before := _trade_state()
		assert(await _check_room_medicine_host())
		assert(await _wait_mark("guest_sold"))
		assert(_trade_state() == before)
		_press(KEY_P)
		_click("PartyLeaveButton")
	else:
		assert(await _check_room_sale())
		assert(await _check_room_medicine_guest())
		_mark("guest_sold")
		assert(await _wait(func(): return game.party.mode == "offline", "guest did not return offline"))
	_remove_save()
	print("MORPH_CULTIVATION_TRADE_PARTY_%s_OK" % role.to_upper())
	quit()

func _check_room_sale() -> bool:
	_shop("forge", true)
	_sell(DROP)
	assert(game.progress.count(DROP) == 1 and game.progress.spirit_stones == 900)
	assert(game._pending_weapon_sale.is_empty())
	var before := _trade_state()
	var saved := Profile.read_record(save_path)
	_close()
	assert(not bool(_ground_actor().get("weapon_preparation_locked", true)))
	# The damage cast and sale are sent in order before the guest receives the combat frame.
	_press(KEY_Q)
	_shop("forge", true)
	_sell(DROP)
	assert(game._pending_weapon_sale == DROP and game.journal.shop_sale_pending)
	assert(_trade_state() == before and Profile.read_record(save_path) == saved)
	assert(await _wait(func(): return game._pending_weapon_sale.is_empty(), "authority did not reject locked sale"))
	assert(_trade_state() == before and Profile.read_record(save_path) == saved)
	assert(await _wait(func(): return bool(_ground_actor().get("weapon_preparation_locked", false)),
		"ordered damage action did not lock authority preparation"))
	assert(await _wait(func(): return not bool(_ground_actor().get("weapon_preparation_locked", true)),
		"shared ground combat lock did not expire"))
	_sell(DROP)
	assert(game._pending_weapon_sale == DROP and game.journal.shop_sale_pending)
	assert(_trade_state() == before and Profile.read_record(save_path) == saved)
	_assert_rejected(func(): game.journal.sale_requested.emit("forge", DROP))
	assert(await _wait(func(): return game.progress.count(DROP) == 0 and game._pending_weapon_sale.is_empty(),
		"unlocked authoritative sale did not settle"))
	assert(game.progress.spirit_stones == 1050 and game.progress.weapon_slots == [HELD, "", ""])
	assert(not game.progress.weapon_runes.has(DROP) and not game.progress.weapon_art_loadouts.has(DROP))
	assert(await _wait(func(): return _ground_actor().get("prepared", []) == [HELD, "", ""],
		"authoritative preparation retained sold weapon"))
	_assert_rejected(func(): game.journal.sale_requested.emit("forge", DROP))
	var reloaded := Progress.new(save_path)
	assert(reloaded.count(DROP) == 0 and reloaded.spirit_stones == 1050 and reloaded.weapon_slots == [HELD, "", ""])
	assert(not reloaded.weapon_runes.has(DROP) and not reloaded.weapon_art_loadouts.has(DROP))
	return true

func _check_room_medicine_host() -> bool:
	assert(await _wait_mark("guest_at_merchant"))
	var member := 0
	for id: int in game.wild._arena.actors:
		if id != 1:
			member = id
	assert(member > 1)
	var actor: WildArena.Hunter = game.wild._arena.actors[member]
	var wounded := float(actor.max_health()) - 76.0
	actor.health = wounded
	actor.recovery_left = 6.0
	_mark("merchant_ready")
	assert(await _wait(func(): return int(actor.medicines.get(PINE_MEDICINE, 0)) == 1,
		"purchased medicine did not reach host stock"))
	_mark("medicine_stocked")
	assert(await _wait_mark("medicine_used"))
	assert(int(actor.medicines.get(PINE_MEDICINE, 0)) == 0 and actor.medicine_cooldown > 0.0)
	return is_equal_approx(actor.health, wounded + 58.0)

func _check_room_medicine_guest() -> bool:
	_close()
	game.progress.pine_results |= Data.PINE_CARGO
	var landing := _pine_merchant_landing()
	game._ground_teleport(landing, 0.0)
	assert(await _wait(func(): return (game._location().distance_to(landing) < 0.05
		and Vector2(_ground_actor().get("point", Vector3.ZERO).x, _ground_actor().get("point", Vector3.ZERO).z).distance_to(landing) < 0.10),
		"host did not accept arrival at Pine Town"))
	_mark("guest_at_merchant")
	assert(await _wait_mark("merchant_ready"))
	var wounded := float(game.progress.max_health()) - 76.0
	assert(await _wait(func(): return is_equal_approx(game.health, wounded), "wound did not replicate before medicine use"))
	var coins := game.progress.spirit_stones
	_press(KEY_H)
	_select(PINE_MEDICINE)
	_buy(PINE_MEDICINE)
	assert(game.progress.count(PINE_MEDICINE) == 1 and game.progress.spirit_stones == coins - 18)
	assert(await _wait_mark("medicine_stocked"))
	_close()
	_press(KEY_B)
	_click("BagFilter_supply")
	_click("BagItem_" + PINE_MEDICINE)
	_click("Use_" + PINE_MEDICINE)
	assert(await _wait(func(): return (game.progress.count(PINE_MEDICINE) == 0 and is_equal_approx(game.health, wounded + 58.0)),
		"host medicine receipt did not update health and bag"))
	assert(game.medicine_cooldown > 0.0 and game.progress.spirit_stones == coins - 18)
	var saved := Progress.new(save_path)
	assert(saved.count(PINE_MEDICINE) == 0 and saved.spirit_stones == coins - 18)
	_mark("medicine_used")
	_close()
	return true

func _ground_actor() -> Dictionary:
	return game.wild.frame.get("actor", {})

func _party_field(name: String, value: String) -> void:
	var field := game.journal.page_content.find_child(name, true, false) as LineEdit
	assert(field != null)
	field.text = value
	field.text_changed.emit(value)

func _mark(name: String) -> void:
	assert(Profile.write_record({}, rendezvous.path_join(name + ".json")) == OK)

func _wait_mark(name: String) -> bool:
	var path := rendezvous.path_join(name + ".json")
	return await _wait(func(): return FileAccess.file_exists(path), "missing " + name)

func _wait(check: Callable, message: String) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while not check.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(check.call(), "%s: %s" % [role, message])
	return true

func _seed() -> bool:
	return Profile.write_record({"format": Progress.FORMAT, "version": 18, "xp": 86, "spirit_stones": 750,
		"items": {"blade": 1, HELD: 1, DROP: 2, ODD_DROP: 1, "pill": 2, "herb": 1},
		"weapon_slots": [HELD, "", DROP], "medicine_slots": ["pill", "herb", ""], "active_weapon_slot": 0,
		"weapon_runes": {DROP: "returning"}, "weapon_art_loadouts": {DROP: TIDE_BAR, "": EMPTY_HAND_BAR}}, save_path) == OK

func _check_all_stock() -> bool:
	var before := _trade_state()
	_press(KEY_H)
	assert(game.journal.active_page == "shop" and game.journal.shop_site == "all" and not game.journal.shop_owned)
	assert(_button("ShopTab_all") != null and game.journal.shop_item == HELD)
	assert(_check_comparison(HELD, HELD))
	for id: String in [HELD, DROP, "ridge_saber", "pill"]:
		assert(_button("ShopSelect_" + id) != null, id)
	assert(_unavailable("Sell_" + HELD))
	_select(DROP)
	assert(not _unavailable("Sell_" + DROP) and not _unavailable("ShopEquip_" + DROP))
	assert(_unavailable("Buy_" + DROP) and _check_comparison(DROP, HELD))
	_click("ShopTab_marsh")
	assert(game.journal.shop_site == "marsh" and _button("ShopSelect_" + DROP) == null)
	_click("ShopTab_all")
	assert(game.journal.shop_item == HELD and _trade_state() == before)
	_close()
	return true

func _check_new_stock() -> bool:
	_press(KEY_H)
	assert(game.journal.active_page == "shop" and game.journal.shop_site == "all")
	assert(_button("Buy_ink_abacus") != null and _button("Buy_reed_rapier") != null)
	assert(game.progress.held_weapon() == HELD)
	var stones := game.progress.spirit_stones
	var ink_price := Data.Equipment.price("ink_abacus")
	var reed_price := Data.Equipment.price("reed_rapier")
	assert(ink_price == 118 and reed_price == 170)
	_select("ink_abacus")
	assert(_check_comparison("ink_abacus", HELD))
	_buy("ink_abacus")
	assert(game.progress.count("ink_abacus") == 1 and game.progress.spirit_stones == stones - ink_price)
	assert(game.progress.weapon_slots == [HELD, "ink_abacus", DROP] and game.progress.held_weapon() == HELD)
	_assert_rejected(func(): game.journal.purchase_requested.emit("forge", "ink_abacus"))
	_click("ShopTab_forge")
	_buy("reed_rapier")
	assert(game.progress.count("reed_rapier") == 1 and game.progress.spirit_stones == stones - ink_price - reed_price)
	assert(game.progress.weapon_slots == [HELD, "ink_abacus", DROP] and game.progress.held_weapon() == HELD)
	_close()
	_press(KEY_X)
	assert(game.progress.held_weapon() == "ink_abacus")
	_press(KEY_C)
	assert(game.progress.held_weapon() == DROP and game.progress.slots == TIDE_BAR and game._tide_rune() == "returning")
	_press(KEY_Z)
	assert(game.progress.held_weapon() == HELD)
	_press(KEY_B)
	_click("BagItem_" + DROP)
	assert(_check_comparison(DROP, HELD))
	_click("Clear_weapon_1")
	assert(game.progress.weapon_slots == [HELD, "", DROP] and game.progress.count("ink_abacus") == 1)
	_close()
	return true

func _check_invalid_sales() -> bool:
	_shop("forge", true)
	for id: String in [HELD, "blade"]:
		_select(id)
		assert(_unavailable("Sell_" + id))
	for rejected: Array in [["forge", HELD], ["forge", "blade"], ["forge", "pill"],
		["forge", "mirror_tide"], ["forge", "missing_weapon"], ["forest", ODD_DROP]]:
		_assert_rejected(func(): game.journal.sale_requested.emit(rejected[0], rejected[1]))
	_close()
	return true

func _check_ground_combat() -> bool:
	var place := game.player.position + Vector3(1.0, 0, 0)
	var target := game._spawn_foe({"offset": Vector3.ZERO, "guardian": false,
		"display_name": "交易校验木靶", "health": 240, "behavior": "practice"}, place)
	_press(KEY_J)
	assert(target.health < 240 and game.weapon_combat_left > 0.0)
	_press(KEY_B)
	assert(_unavailable("Clear_weapon_2"))
	_assert_rejected(func(): _emit_clear("weapon", 2))
	_close()
	_shop("forge", true)
	_select(DROP)
	assert(_unavailable("Sell_" + DROP))
	_assert_rejected(func(): game.journal.sale_requested.emit("forge", DROP))
	var stones := game.progress.spirit_stones
	assert(Data.Equipment.price(ODD_DROP) == 51)
	_sell(ODD_DROP)
	assert(game.progress.count(ODD_DROP) == 0 and game.progress.spirit_stones == stones + 25)
	assert(game.progress.weapon_slots == [HELD, "", DROP])
	_shop("forge")
	_buy("sigil_sword")
	assert(game.progress.count("sigil_sword") == 1 and game.progress.spirit_stones == stones + 25 - 16)
	assert(game.progress.weapon_slots == [HELD, "", DROP] and game.progress.held_weapon() == HELD)
	_close()
	game.enemies.erase(target)
	target.queue_free()
	return true

func _check_realm_trade_denial() -> bool:
	_press(KEY_G)
	_click("RealmSelect_sand")
	_click("RealmMode_sand_normal")
	assert(game.in_trial and game.active_realm == "sand")
	_press(KEY_H)
	_assert_rejected(func():
		game.journal.purchase_requested.emit("marsh", "pill")
		game.journal.purchase_requested.emit("forge", "ridge_saber")
		game.journal.sale_requested.emit("forge", "reed_rapier")
		game.journal.sale_requested.emit("forge", DROP)
		_emit_clear("weapon", 2))
	game.journal.travel_requested.emit("home")
	game._ground_teleport(ORIGIN, 0.0)
	assert(not game.in_trial and not game._weapon_preparation_locked())
	return true

func _check_duplicate_resale() -> bool:
	_shop("forge", true)
	var stones := game.progress.spirit_stones
	assert(Data.Equipment.price(DROP) == 300)
	_sell(DROP)
	assert(game.progress.count(DROP) == 1 and game.progress.spirit_stones == stones + 150)
	assert(game.progress.weapon_slots == [HELD, "", DROP] and game.progress.held_weapon() == HELD)
	assert(game.progress.weapon_rune(DROP) == "returning" and game.progress.weapon_art_loadouts.get(DROP) == TIDE_BAR)
	var after_one := Progress.new(save_path)
	assert(after_one.count(DROP) == 1 and after_one.spirit_stones == stones + 150)
	assert(after_one.weapon_slots == [HELD, "", DROP] and after_one.weapon_rune(DROP) == "returning")
	assert(after_one.weapon_art_loadouts.get(DROP) == TIDE_BAR)
	_sell(DROP)
	assert(game.progress.count(DROP) == 0 and game.progress.spirit_stones == stones + 300)
	assert(game.progress.weapon_slots == [HELD, "", ""] and game.progress.held_weapon() == HELD)
	assert(not game.progress.weapon_runes.has(DROP) and not game.progress.weapon_art_loadouts.has(DROP))
	_assert_rejected(func(): game.journal.sale_requested.emit("forge", DROP))
	_close()
	return true

func _check_supplies_and_clear() -> bool:
	_shop("marsh")
	var pills := game.progress.count("pill")
	var stones := game.progress.spirit_stones
	_buy("pill")
	assert(game.progress.count("pill") == pills + 1 and game.progress.spirit_stones == stones - 8)
	assert(game.progress.medicine_slots == ["pill", "herb", ""])
	_assert_rejected(func(): game.journal.purchase_requested.emit("marsh", "ridge_saber"))
	_shop("pine_town")
	assert(_unavailable("Buy_pine_dew") and _unavailable("Buy_ember_elixir"))
	_assert_rejected(func(): game.journal.purchase_requested.emit("pine_town", "pine_dew"))
	_close()
	game._ground_teleport(_pine_merchant_landing(), 0.0)
	_shop("pine_town")
	assert(_unavailable("Buy_" + PINE_MEDICINE))
	_assert_rejected(func(): game.journal.purchase_requested.emit("pine_town", PINE_MEDICINE))
	game._ground_teleport(ORIGIN, 0.0)
	game.progress.pine_results |= Data.PINE_CARGO
	game.journal.refresh_page()
	assert(_button("Buy_pine_dew") != null and _button("Buy_ember_elixir") != null)
	_buy("pine_dew")
	assert(game.progress.count("pine_dew") == 1 and game.progress.spirit_stones == stones - 8 - 12)
	_close()
	_press(KEY_B)
	assert(_check_medicine_preview())
	_click("Clear_medicine_1")
	assert(game.progress.medicine_slots == ["pill", "", ""] and game.progress.count("herb") == 1)
	assert(_unavailable("Clear_weapon_0"))
	_assert_rejected(func(): _emit_clear("weapon", 0))
	_click("BagItem_" + HELD)
	_click("Use_" + HELD)
	_click("Clear_weapon_0")
	assert(game.progress.weapon_slots == ["", "", ""] and game.progress.held_weapon().is_empty())
	assert(game.progress.slots == EMPTY_HAND_BAR and game.progress.count(HELD) == 1)
	_close()
	return true

func _check_pine_locality() -> bool:
	var medicine := Data.Equipment.medicine(PINE_MEDICINE)
	assert(medicine.price == 18 and medicine.heal == 58 and medicine.cooldown == 8.0)
	assert(game.progress.count(PINE_MEDICINE) == 0)
	var stones := game.progress.spirit_stones
	_shop("pine_town")
	assert(_unavailable("Buy_" + PINE_MEDICINE))
	_assert_rejected(func(): game.journal.purchase_requested.emit("pine_town", PINE_MEDICINE))
	assert(_button("Buy_pine_dew") != null and _button("Buy_ember_elixir") != null)
	_close()
	game._ground_teleport(_pine_merchant_landing(), 0.0)
	assert(game.landscape.nearest_actor(game._location()) == "pine_town")
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue")
	var options := game.journal.page_content.find_children("*", "Button", true, false)
	var browsed := false
	for option: Button in options:
		if option.text == "查看松岫药铺货单":
			option.pressed.emit()
			browsed = true
			break
	assert(browsed and game.journal.active_page == "shop" and game.journal.shop_site == "pine_town")
	_select(PINE_MEDICINE)
	var vendor := game.journal.page_content.find_child("ShopVendor_" + PINE_MEDICINE, true, false) as Label
	assert(vendor != null and "松岫" in vendor.text)
	_click("ShopTab_all")
	_select(PINE_MEDICINE)
	assert(not _unavailable("Buy_" + PINE_MEDICINE))
	_assert_rejected(func(): game.journal.purchase_requested.emit("marsh", PINE_MEDICINE))
	_buy(PINE_MEDICINE)
	assert(game.progress.count(PINE_MEDICINE) == 1 and game.progress.spirit_stones == stones - 18)
	var purchased := Progress.new(save_path)
	assert(purchased.count(PINE_MEDICINE) == 1 and purchased.spirit_stones == stones - 18)
	_close()
	game._ground_teleport(ORIGIN, 0.0)
	var wounded := float(game.progress.max_health()) - 76.0
	game.health = wounded
	game.medicine_cooldown = 0.0
	_press(KEY_B)
	_click("BagFilter_supply")
	_click("BagItem_" + PINE_MEDICINE)
	var preview := game.journal.page_content.find_child("BagMedicinePreview", true, false) as Label
	assert(preview != null and "回复 58" in preview.text)
	_click("Use_" + PINE_MEDICINE)
	assert(game.health == wounded + 58.0 and game.medicine_cooldown == 8.0)
	var consumed := Progress.new(save_path)
	assert(consumed.count(PINE_MEDICINE) == 0 and consumed.spirit_stones == purchased.spirit_stones)
	_close()
	return true

func _pine_merchant_landing() -> Vector2:
	return Data.Regions.PINE_TOWN_POINT + Vector2.DOWN * 2.1

func _check_medicine_preview() -> bool:
	var before := _trade_state()
	game.health = game.progress.max_health() - 28.0
	game.medicine_cooldown = 0.0
	game._refresh_hud()
	_click("BagItem_pill")
	var label := game.journal.page_content.find_child("BagMedicinePreview", true, false) as Label
	assert(label != null and "回复 28" in label.text and "8.0 秒共享冷却" in label.text)
	game.medicine_cooldown = 2.4
	game._refresh_hud()
	assert("共享冷却 2.4 秒" in label.text and "冷却结束后可服用" in label.text)
	assert(_trade_state() == before and game.health == game.progress.max_health() - 28.0)
	game.medicine_cooldown = 0.0
	game.health = game.progress.max_health()
	game._refresh_hud()
	return true

func _check_reload() -> bool:
	var final_stones := game.progress.spirit_stones
	var final_items := game.progress.items.duplicate(true)
	var previous := game
	previous.queue_free()
	await previous.tree_exited
	_open_session()
	assert(game.progress.spirit_stones == final_stones and game.progress.items == final_items and game.progress.xp == 86)
	assert(game.progress.weapon_slots == ["", "", ""] and game.progress.medicine_slots == ["pill", "", ""])
	assert(game.progress.held_weapon().is_empty() and game.progress.slots == EMPTY_HAND_BAR)
	assert(not game.progress.weapon_art_loadouts.has(DROP) and not game.progress.weapon_runes.has(DROP))
	assert((game.progress.pine_results & Data.PINE_CARGO) != 0)
	_shop("forge")
	game.progress.spirit_stones = 1
	_assert_rejected(func(): game.journal.purchase_requested.emit("forge", "ridge_saber"))
	game.progress.spirit_stones = final_stones
	_close()
	return true

func _check_native_selection() -> bool:
	_shop("forge")
	await process_frame
	var offer := _button("ShopSelect_ridge_saber")
	assert(offer != null and offer.is_visible_in_tree() and not offer.disabled)
	game.journal.shop_catalog_scroll.ensure_control_visible(offer)
	game.journal.scroll.ensure_control_visible(offer)
	await process_frame
	var center := offer.get_global_rect().get_center()
	assert(game.journal.scroll.get_global_rect().has_point(center))
	assert(game.journal.shop_catalog_scroll.get_global_rect().has_point(center))
	var move := InputEventMouseMotion.new()
	move.position = center
	move.global_position = center
	root.push_input(move, true)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = center
		click.global_position = center
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click, true)
	await process_frame
	assert(_check_comparison("ridge_saber", ""))
	_close()
	return true

func _check_comparison(selected: String, held: String) -> bool:
	var comparison := game.journal.page_content.find_child("WeaponComparison_" + selected, true, false) as Control
	assert(comparison != null and comparison.is_visible_in_tree())
	var baseline := Data.Equipment.weapon(held)
	var offer := Data.Equipment.weapon(selected)
	for stat: String in ["damage", "reach", "interval", "skill_scale"]:
		var current := comparison.find_child("WeaponCurrent_" + stat, true, false) as Label
		var candidate := comparison.find_child("WeaponSelected_" + stat, true, false) as Label
		var change := comparison.find_child("WeaponDelta_" + stat, true, false) as Label
		assert(current != null and candidate != null and change != null)
		assert(current.is_visible_in_tree() and candidate.is_visible_in_tree() and change.is_visible_in_tree())
		assert(is_equal_approx(_comparison_number(current.text), float(baseline[stat])))
		assert(is_equal_approx(_comparison_number(candidate.text), float(offer[stat])))
		var delta := float(offer[stat]) - float(baseline[stat])
		assert(is_equal_approx(_comparison_number(change.text), delta))
		assert(delta <= 0 or change.text.begins_with("+"))
	return true

func _comparison_number(text: String) -> float:
	return text.replace("−", "-").get_slice(" ", 0).trim_suffix("×").to_float()

func _buy(id: String) -> void:
	_click("Buy_" + id)

func _sell(id: String) -> void:
	_select(id)
	_click("Sell_" + id)

func _select(id: String) -> void:
	_click("ShopSelect_" + id)

func _emit_clear(category: String, slot: int) -> void:
	game.journal.loadout_requested.emit(category, "", slot)

func _shop(site: String, selling := false) -> void:
	if game.journal.active_page != "shop":
		_press(KEY_H)
	assert(game.journal.active_page == "shop")
	var tab := "owned" if selling else site
	if game.journal.shop_owned != selling or (not selling and game.journal.shop_site != site):
		_click("ShopTab_" + tab)

func _assert_rejected(action: Callable) -> void:
	var before := _trade_state()
	action.call()
	assert(_trade_state() == before, "Rejected shop/loadout action mutated progress")

func _trade_state() -> Dictionary:
	return {"items": game.progress.items.duplicate(true), "stones": game.progress.spirit_stones,
		"slots": game.progress.weapon_slots.duplicate(), "medicines": game.progress.medicine_slots.duplicate(),
		"weapon": game.progress.held_weapon(), "arts": game.progress.slots.duplicate(),
		"runes": game.progress.weapon_runes.duplicate(), "bars": game.progress.weapon_art_loadouts.duplicate(true),
		"purchases": game.progress.commission_facts().buy.duplicate()}

func _open_session() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "交易试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)
	game._ground_teleport(ORIGIN, 0.0)
	game._refresh_hud()

func _button(name: String) -> Button:
	return game.journal.page_content.find_child(name, true, false) as Button

func _unavailable(name: String) -> bool:
	var button := _button(name)
	return button == null or button.disabled or not button.is_visible_in_tree()

func _click(name: String) -> void:
	var button := _button(name)
	assert(button != null and not button.disabled and button.is_visible_in_tree(), "Cannot click " + name)
	button.pressed.emit()

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)

func _close() -> void:
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _remove_save() -> void:
	for path: String in [save_path, profile_path.get_basename() + ".party.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
