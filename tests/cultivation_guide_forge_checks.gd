extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")

var game: Session
var save_path := "user://guide_forge_%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.defaults()
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.path = save_path
	var p := game.progress
	var ore := Data.Equipment.ORE
	game.journal.open_page("quest")
	_click("GuideToggle")
	assert(p.guide_skipped and Progress.new(save_path).guide_skipped)
	game.journal.close_page()
	game._talk_to_guide()
	assert(p.stage == Data.Quest.DEWDROPS and p.guide_skipped and p.count(ore) == 0)
	game.journal.open_page("quest")
	_click("GuideToggle")
	assert(not p.guide_skipped)
	game.journal.close_page()
	game._talk_to_guide()
	assert(p.stage == Data.Quest.DEWDROPS)
	game.journal.close_page()
	for i in Data.HERBS.size():
		game._ground_teleport(Data.HERBS[i], 0.0)
		game._interact()
	assert(p.stage == Data.Quest.REPORT)
	game._ground_teleport(Data.GUIDE, 0.0)
	game._interact()
	assert(p.learned(Data.GUIDE_HERB_ART) and p.count(ore) == Data.GUIDE_HERB_ORE)
	game.journal.close_page()
	p.stage = Data.Quest.RETURN # The realm clear and return portal are exercised in cultivation_checks.
	game._interact()
	game.journal.close_page()
	var balance := p.count(ore)
	assert(p.learned(Data.GUIDE_REALM_ART) and balance == 6 and not p.skill_task_complete())
	game.journal.open_page("quest")
	_click("QuestCategory_技能任务")
	_click("GuideOpenForge")
	assert(game.journal.active_page == "bag" and game.journal.selected_bag_item == "blade")
	_click("ForgeWeapon")
	assert(p.skill_task_complete() and p.weapon_upgrades.blade == 1 and p.count(ore) == balance - 2)
	assert(Progress.new(save_path).weapon_upgrades.blade == 1)
	_click("ForgeWeapon")
	assert(p.weapon_upgrades.blade == 2 and p.count(ore) == 0 and _button("ForgeWeapon").disabled)
	assert(not p.forge_weapon("blade") and not p.forge_weapon("bogus"))
	game.journal.close_page()
	p.assign_weapon("blade", 0)
	p.activate_weapon_slot(0)
	var actor := Arena.Fighter.new()
	actor.load_build(game._combat_build())
	assert(is_equal_approx(game._spell_damage_scale(), actor._spell_damage_scale()))
	assert(is_equal_approx(actor._cultivation_damage_scale(), Data.combat_damage_scale(p.rank_index(), p.passive_bonus("mastery", "blade")) * 1.16))
	p.adjust(ore, 30)
	for level in range(3, 6):
		assert(p.forge_weapon("blade") and p.weapon_upgrades.blade == level)
	assert(p.count(ore) == 6 and not p.forge_weapon("blade"))
	game._sprint_burst_left = 0.2
	game.weapon_combat_left = 0.5
	game._physics_process(0.016)
	assert(not game._can_sprint() and game._sprint_burst_left == 0.0)
	assert("战斗中" in game.journal.movement_controls.text)
	game._physics_process(0.6)
	assert(game._can_sprint() and not game._uses_sprint_stamina())
	assert("Shift" in game.journal.movement_controls.text)
	p.adjust("blade", -p.count("blade"))
	assert(not p.weapon_upgrades.has("blade") and p.first_weapon_forged)
	_check_legacy()
	game.progress.path = ""
	game.free()
	DirAccess.remove_absolute(save_path)
	print("MORPH_GUIDE_FORGE_OK skip/resume, lessons, ore, tempering, damage, combat movement, migration")
	quit()

func _check_legacy() -> void:
	var old := {"format": Progress.FORMAT, "version": 23, "stage": Data.Quest.COMPLETE, "items": {"blade": 1}}
	assert(Profile.write_record(old, save_path) == OK)
	var restored := Progress.new(save_path)
	assert(restored.learned(Data.GUIDE_HERB_ART) and restored.learned(Data.GUIDE_REALM_ART))
	assert(restored.count(Data.Equipment.ORE) == 6 and restored.save() == OK)
	assert(Progress.new(save_path).count(Data.Equipment.ORE) == 6)

func _button(id: String) -> Button:
	return game.journal.page_content.find_child(id, true, false) as Button

func _click(id: String) -> void:
	var btn := _button(id)
	assert(is_instance_valid(btn) and not btn.disabled and btn.is_visible_in_tree(), id)
	btn.pressed.emit()

