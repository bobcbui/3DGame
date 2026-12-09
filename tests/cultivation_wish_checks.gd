extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Help := preload("res://games/cultivation/cultivation_help.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Wish := Data.Wishes

var profile_path := "user://cultivation_wish_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(60).timeout.connect(func():
		DirAccess.remove_absolute(save_path)
		push_error("Cultivation wish checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_check_drop_tables())
	assert(_check_legacy())
	_open_session()
	assert(_check_initial_bag_marks())
	assert(_check_setup_and_abandon())
	for realm: String in Wish.TOKEN_NAMES:
		assert(_check_first_clear(realm))
		await process_frame
	assert(_check_redeem_and_repeat())
	assert(_check_pledged_rewards())
	assert(_check_non_wish_realms())
	assert(await _check_outfit_reload())
	assert(DirAccess.remove_absolute(save_path) == OK)
	print("MORPH_CULTIVATION_WISHES_OK")
	quit()

func _check_drop_tables() -> bool:
	assert(Wish.TOKEN_NAMES.size() == 10)
	assert(Wish.roll("trial", "wolf_fang", 0).is_empty() and Wish.roll("frost", "wolf_fang", -1).is_empty())
	assert(Wish.roll("frost", "wolf_fang", 0) == "star_relic")
	assert(Wish.roll("frost", "wolf_fang", 7) == "wolf_fang")
	assert(Wish.roll("frost", "wolf_fang", 14) == "frost_crown")
	assert(Wish.roll("frost", "wolf_fang", 20) == "frost_mantle")
	assert(Wish.roll("frost", "", 2) == "wolf_fang" and Wish.roll("frost", "", 7) == "frost_crown")
	assert(Wish.cost("wolf_fang") == 3 and Wish.cost("crane_plume") == 2)
	assert(Wish.duplicate_stones("wolf_fang") == 75 and Wish.duplicate_stones("frost_crown") == 18)
	var wish_counts := {"wolf_fang": 0, "frost_crown": 0, "frost_mantle": 0, "star_relic": 0}
	var normal_counts := wish_counts.duplicate()
	for seeded in 10000:
		wish_counts[Wish.roll("frost", "wolf_fang", seeded)] += 1
		normal_counts[Wish.roll("frost", "", seeded)] += 1
	assert(absi(wish_counts.wolf_fang - 6000) <= 220 and absi(wish_counts.star_relic - 2000) <= 220)
	assert(absi(wish_counts.frost_crown - 1000) <= 160 and absi(wish_counts.frost_mantle - 1000) <= 160)
	assert(normal_counts.star_relic == wish_counts.star_relic)
	for item: String in Wish.choices("frost"):
		assert(absi(normal_counts[item] - 2667) <= 260)
	return true

func _check_legacy() -> bool:
	var former_weapon := Data.first_clear_weapon("frost")
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 13, "realm_clears": {"frost": 2},
		"items": {former_weapon: 1, Data.FROST_TROPHY: 1}, "equipped_mantle": Data.FROST_TROPHY}, save_path) == OK)
	var former := Progress.new(save_path)
	assert(former.realm_clears.frost == 2 and former.count(former_weapon) == 1)
	for realm: String in Wish.TOKEN_NAMES:
		assert(former.wish_book.balance(realm) == 0 and former.wish_book.opened(realm) == 0 and former.wish_book.target(realm).is_empty())
	assert(former.wish_outfits.is_empty() and former.equipped_mantle == Data.FROST_TROPHY)
	return DirAccess.remove_absolute(save_path) == OK

func _check_initial_bag_marks() -> bool:
	assert(Help.search("霜牙印 兑换差额").any(func(topic: Dictionary): return topic.title == "背包里的秘境印记"))
	_open_bag_mark("frost")
	for realm: String in Wish.TOKEN_NAMES:
		assert(_button("BagItem_RealmMark_" + realm).text == "%s  ×0" % Wish.TOKEN_NAMES[realm])
	assert(_has_label("累计开匣 0 次") and _has_label("当前祈愿 · 未设置"))
	assert(_has_label("雪痕牙剑 · 3 枚 · 还差 3 枚"))
	_click("BagRealmWish_frost")
	assert(game.journal.active_page == "realm_wishes" and game.journal.wish_realm == "frost")
	assert(not _button("WishTarget_wolf_fang").disabled)
	_close_page()
	return true

func _check_setup_and_abandon() -> bool:
	_press(KEY_G)
	assert(game.journal.active_page == "challenges" and _button("RealmWish_trial") == null)
	for realm: String in Wish.TOKEN_NAMES:
		assert(not _button("RealmWish_" + realm).disabled)
	_click("RealmWish_thunder")
	assert(_has_label(Wish.TOKEN_NAMES.thunder + " ×0"))
	_click("WishTarget_storm_plume")
	assert(game.progress.wish_book.target("thunder") == "storm_plume")
	assert(_button("WishTarget_wolf_fang") == null and _button("WishTarget_star_relic") == null)
	game.journal.realm_wish_requested.emit("thunder", "wolf_fang")
	assert(game.progress.wish_book.target("thunder") == "storm_plume")
	game.journal.realm_redeem_requested.emit("thunder")
	assert(game.progress.count("storm_plume") == 0 and game.progress.wish_book.balance("thunder") == 0)
	_click("WishTarget_crane_plume")
	_close_page()

	game._ground_teleport(Data.Commissions.DEN_POINT, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game.journal.active_page == "realm_wishes" and game.journal.wish_realm == "frost")
	assert(_has_label("霜牙印 ×0") and _has_label("雪痕牙剑 · 3 枚可兑换"))
	for mode: String in ["normal", "sealed", "lantern"]:
		assert(not _button("RealmMode_frost_" + mode).disabled)
	_click("WishTarget_wolf_fang")
	_click("WishTarget_frost_crown")
	assert(game.progress.wish_book.target("frost") == "frost_crown")
	_click("WishCancelButton")
	assert(game.progress.wish_book.target("frost").is_empty() and game.progress.wish_book.target("thunder") == "crane_plume")
	_click("WishTarget_wolf_fang")
	assert(_button("WishRedeemButton").disabled)
	_click("RealmMode_frost_normal")
	_defeat_all()
	assert(is_instance_valid(game.oath_chest) and game.realm_chest_seed >= 0)
	var rolled_seed := game.realm_chest_seed
	_open_wishes("frost")
	assert(_button("WishCancelButton").disabled and _button("WishTarget_frost_crown").disabled)
	game.journal.realm_wish_requested.emit("frost", "frost_crown")
	game.journal.realm_wish_requested.emit("thunder", "storm_plume")
	assert(game.progress.wish_book.target("frost") == "wolf_fang" and game.progress.wish_book.target("thunder") == "crane_plume")
	assert(is_instance_valid(game.oath_chest) and game.realm_chest_seed == rolled_seed)
	_close_page()
	_exit_trial()
	assert(game.oath_chest == null and game.progress.wish_book.opened("frost") == 0)
	assert(game.progress.wish_book.balance("frost") == 0 and not game.progress.realm_clears.has("frost"))
	assert(game.progress.count("wolf_fang") == 0 and game.progress.count("star_relic") == 0)
	return true

func _check_first_clear(realm: String) -> bool:
	var seed_choice := 0
	var expected_drop := "star_relic"
	match realm:
		"frost":
			seed_choice = 14
			expected_drop = "frost_crown"
		"thunder":
			seed_choice = 14
			expected_drop = "storm_plume"
		"grove":
			_open_wishes(realm)
			_click("WishTarget_jade_antler")
			_close_page()
			seed_choice = 7
			expected_drop = "jade_antler"
	var old_weapon := Data.first_clear_weapon(realm)
	if not old_weapon.is_empty():
		assert(game.progress.count(old_weapon) == 0)
	var before_stone := game.progress.count("stone")
	_open_supported_chest(realm, seed_choice, expected_drop)
	assert(game.progress.wish_book.balance(realm) == 1 and game.progress.wish_book.opened(realm) == 1)
	assert(game.progress.realm_clears[realm] == 1 and game.progress.count("stone") == before_stone + 1)
	if not old_weapon.is_empty():
		assert(game.progress.count(old_weapon) == 1)
	if realm == "grove":
		assert(game.progress.wish_book.target(realm).is_empty())
		_open_wishes(realm)
		assert(_button("WishTarget_jade_antler").disabled and _button("WishRedeemButton").disabled)
		_close_page()
	return true

func _check_redeem_and_repeat() -> bool:
	assert(game.progress.wish_book.target("frost") == "wolf_fang" and game.progress.wish_book.target("thunder") == "crane_plume")
	_open_supported_chest("frost", 20, "frost_mantle")
	_open_wishes("frost")
	assert(_button("WishRedeemButton").disabled and _has_label("2 / 3 枚"))
	_close_page()
	_open_supported_chest("frost", 0, "star_relic")
	_begin_realm("thunder")
	_open_bag_mark("frost")
	assert(_button("BagItem_RealmMark_frost").text.ends_with("×3"))
	assert(_has_label("累计开匣 3 次") and _has_label("当前祈愿 · 雪痕牙剑"))
	assert(_has_label("雪痕牙剑 · 3 枚 · 印记已齐") and _has_label("返回地面后可调整祈愿或兑换"))
	_click("BagRealmWish_frost")
	assert(game.journal.wish_realm == "frost" and _button("WishRedeemButton").disabled)
	game.journal.realm_redeem_requested.emit("frost")
	assert(game.progress.wish_book.balance("frost") == 3 and game.progress.count("wolf_fang") == 0)
	_close_page()
	_exit_trial()
	_redeem("frost", "wolf_fang", "雪痕牙剑", "霜牙印", 3)
	assert(game.progress.wish_book.balance("thunder") == 1 and game.progress.wish_book.target("thunder") == "crane_plume")
	var coins := game.progress.spirit_stones
	var frost_payout: int = Data.Realms.CLEAR_REWARDS.frost.stones + 3 * Data.Realms.DEFEAT_STONES
	_open_supported_chest("frost", 2, "wolf_fang")
	assert(game.progress.spirit_stones == coins + frost_payout + 75 and game.progress.count("wolf_fang") == 1)
	coins = game.progress.spirit_stones
	_open_supported_chest("frost", 7, "frost_crown")
	assert(game.progress.spirit_stones == coins + frost_payout + 18 and game.progress.count("frost_crown") == 1)
	_open_supported_chest("thunder", 0, "star_relic")
	_redeem("thunder", "crane_plume", "丹翎肩屏", "赤鸾翎印", 2)
	assert(game.progress.wish_book.balance("frost") == 2 and game.progress.wish_book.opened("frost") == 5)
	assert(game.progress.wish_book.balance("thunder") == 0 and game.progress.wish_book.opened("thunder") == 2)
	_open_bag_mark("thunder")
	assert(_button("BagItem_RealmMark_thunder").text.ends_with("×0"))
	assert(_has_label("累计开匣 2 次") and _has_label("当前祈愿 · 未设置"))
	assert(_has_label("丹翎肩屏 · 2 枚 · 已拥有"))
	_close_page()
	return true

func _redeem(realm: String, id: String, title: String, token: String, cost: int) -> void:
	_open_wishes(realm)
	assert(game.progress.wish_book.balance(realm) == cost and game.progress.count(id) == 0)
	assert(_has_label("%s · %d 枚可兑换" % [title, cost]) and _has_label("%s ×%d" % [token, cost]))
	_click("WishRedeemButton")
	assert(game.progress.count(id) == 1 and game.progress.wish_book.balance(realm) == 0)
	assert(game.progress.wish_book.target(realm).is_empty() and _button("WishRedeemButton").disabled)
	game.journal.realm_redeem_requested.emit(realm)
	assert(game.progress.count(id) == 1 and game.progress.wish_book.balance(realm) == 0)
	_close_page()

func _check_pledged_rewards() -> bool:
	_open_supported_chest("sand", 0, "star_relic", "sealed")
	assert(game.progress.wish_book.balance("sand") == 2 and game.progress.oath_wins("sand", "sealed") == 1)
	assert(game.progress.count("sealed_mantle") == 1)
	_open_supported_chest("sand", 0, "star_relic", "lantern")
	assert(game.progress.wish_book.balance("sand") == 3 and game.progress.oath_wins("sand", "lantern") == 1)
	assert(game.progress.count("lantern_mantle") == 1)
	return true

func _check_non_wish_realms() -> bool:
	_begin_realm("trial")
	_defeat_all()
	assert(game.progress.realm_clears.trial == 1 and game.oath_chest == null)
	assert(game.progress.wish_book.opened("trial") == 0 and game.progress.wish_book.balance("trial") == 0)
	_exit_trial()
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.active_realm == "practice")
	_defeat_all()
	assert(game.progress.practice_best_ms > 0 and game.oath_chest == null and not game.progress.realm_clears.has("practice"))
	assert(game.progress.wish_book.opened("practice") == 0 and game.progress.wish_book.balance("practice") == 0)
	_exit_trial()
	return true

func _check_outfit_reload() -> bool:
	_press(KEY_B)
	assert(game.journal.active_page == "bag")
	_click("BagFilter_all")
	_click("BagItem_" + Data.FROST_TROPHY)
	_click("Mantle_" + Data.FROST_TROPHY)
	_click("BagItem_frost_crown")
	_click("Cosmetic_frost_crown")
	assert(game.progress.equipped_mantle == Data.FROST_TROPHY and game.progress.wish_outfits.head == "frost_crown")
	_click("BagItem_frost_mantle")
	_click("Cosmetic_frost_mantle")
	assert(game.progress.equipped_mantle.is_empty() and game.progress.wish_outfits.back == "frost_mantle")
	_click("BagItem_crane_plume")
	_click("Cosmetic_crane_plume")
	assert(game.progress.wish_outfits.back == "crane_plume" and game.progress.wish_outfits.head == "frost_crown")
	_click("BagItem_wolf_fang")
	_click("Slot_wolf_fang_0")
	_close_page()
	_press(KEY_Z)
	assert(game.progress.held_weapon() == "wolf_fang")
	_open_wishes("sand")
	_click("WishTarget_fox_mask")
	_close_page()
	var wishes := game.progress.wish_book.snapshot()
	var outfit := game.progress.wish_outfits.duplicate()
	var finished_session := game
	finished_session.queue_free()
	await finished_session.tree_exited
	_open_session()
	for realm: String in Wish.TOKEN_NAMES:
		assert(game.progress.wish_book.balance(realm) == wishes.tokens.get(realm, 0))
		assert(game.progress.wish_book.opened(realm) == wishes.opened.get(realm, 0))
		assert(game.progress.wish_book.target(realm) == wishes.targets.get(realm, ""))
	assert(game.progress.wish_outfits == outfit and game.wish_outfit_views.size() == 2)
	for attachment in game.wish_outfit_views.values():
		assert(is_instance_valid(attachment) and attachment.get_parent() == game.character.skeleton)
	assert(game.progress.held_weapon() == "wolf_fang" and game.progress.equipped_mantle.is_empty())
	assert(int(Profile.read_record(save_path).version) >= 14)
	_press(KEY_B)
	_click("BagItem_frost_crown")
	assert("卸下" in _button("Cosmetic_frost_crown").text)
	_click("BagItem_crane_plume")
	assert("卸下" in _button("Cosmetic_crane_plume").text)
	_close_page()
	return true

func _open_supported_chest(realm: String, chest_seed: int, expected_drop: String, mode := "normal") -> void:
	_begin_realm(realm, mode)
	if realm == Data.PINE_CAMP:
		game._teleport(Data.TRIAL + Data.PINE_CAPTIVE + Vector3.UP * 0.23, 0.0)
		_press(KEY_F)
		assert(game.pine_route == "rescue")
	var clears := int(game.progress.realm_clears.get(realm, 0))
	var balance := game.progress.wish_book.balance(realm)
	var opened := game.progress.wish_book.opened(realm)
	var owned := game.progress.count(expected_drop)
	_defeat_all()
	assert(is_instance_valid(game.oath_chest) and game.realm_chest_seed >= 0)
	assert(int(game.progress.realm_clears.get(realm, 0)) == clears and game.progress.wish_book.balance(realm) == balance)
	assert(game.progress.wish_book.opened(realm) == opened and game.progress.count(expected_drop) == owned)
	game.realm_chest_seed = chest_seed
	game._teleport(game.oath_chest.position + Vector3.UP * 0.23, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game.oath_chest == null and game.progress.realm_clears[realm] == clears + 1)
	assert(game.progress.wish_book.balance(realm) == balance + 1 and game.progress.wish_book.opened(realm) == opened + 1)
	assert(game.progress.count(expected_drop) == maxi(owned, 1))

func _begin_realm(realm: String, mode := "normal") -> void:
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	_click("RealmMode_%s_%s" % [realm, mode])
	assert(game.in_trial and game.active_realm == realm and game.oath_id == ("" if mode == "normal" else mode))

func _open_wishes(realm: String) -> void:
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	_click("RealmWish_" + realm)
	assert(game.journal.active_page == "realm_wishes" and game.journal.wish_realm == realm)

func _open_bag_mark(realm: String) -> void:
	_press(KEY_B)
	assert(game.journal.active_page == "bag")
	_click("BagFilter_token")
	_click("BagItem_RealmMark_" + realm)

func _defeat_all() -> void:
	assert(not game.enemies.is_empty())
	for foe in game.enemies.duplicate():
		game._hit(foe, 9999)
	assert(game.enemies.is_empty())

func _exit_trial() -> void:
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.23, 0.0)
	_press(KEY_F)
	assert(not game.in_trial)

func _close_page() -> void:
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _open_session() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.defaults()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _button(name: String) -> Button:
	return game.journal.page_content.find_child(name, true, false) as Button

func _click(name: String) -> void:
	var control := _button(name)
	assert(control != null and not control.disabled, "No available button " + name)
	control.pressed.emit()

func _has_label(caption: String) -> bool:
	for label: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if caption in label.text:
			return true
	return false

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
