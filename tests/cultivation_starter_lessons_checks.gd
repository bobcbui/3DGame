extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Weapons := preload("res://games/cultivation/cultivation_weapon_view.gd")

var game: Session
var save_path := "user://lesson_check_%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_check")

func _full_bar(bar: Array) -> bool:
	var seen := {}
	for id: String in bar:
		assert(Data.SKILLS.has(id) and Data.SKILLS[id].effect != "passive" and not seen.has(id))
		seen[id] = true
	return seen.size() == Data.SKILL_KEYS.size()

func _check() -> void:
	assert(_saves())
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.defaults()
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	game.set_physics_process(false)
	assert(_lessons("forge", "ember_shot"))
	assert(_lessons("forest", "wisp_orb"))
	var manual: String = Data.READING_MANUALS.keys()[0]
	var book_art: String = Data.READING_MANUALS[manual].skill
	assert(not game.progress.learned(book_art))
	game.progress.adjust(manual, 1)
	game._use_item(manual)
	assert(game.progress.learned(book_art) and game.journal.skill_selected == book_art)
	game.journal.close_page()
	game._use_item(manual)
	assert(game.progress.count(manual) == 1 and game.progress.skill_level(book_art) == 1)
	game.journal.close_page()
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.practice == null)
	var offset := Vector3(0, 0, 2)
	var dummy := game._spawn_foe({"offset": offset, "guardian": false, "display_name": "试靶",
		"health": 10000, "behavior": "practice"}, Data.TRIAL)
	var active := 0
	for id: String in Data.SKILLS:
		var art: Dictionary = Data.SKILLS[id]
		# Vine pull is a scene interaction, not a combat spell dispatched by SpellRuntime.
		if art.effect == "passive" or art.effect == "vine_pull":
			continue
		game._teleport(Data.TRIAL + Vector3.UP * 0.12, 0.0)
		game.dash_left = 0.0
		game.player.velocity = Vector3.ZERO
		game.health = 1.0
		dummy.position = Data.TRIAL + offset
		var children := game.current_map.get_child_count()
		assert(game.spells.cast(game, art, 1.0, dummy.position, id), id)
		assert(game.current_map.get_child_count() > children, "Missing visual for " + id)
		active += 1
	for family: String in Data.Equipment.LESSON_WEAPONS:
		var data := Data.Equipment.weapon(Data.Equipment.LESSON_WEAPONS[family])
		var held := Weapons.equip(game.character, data)
		game.held_prop = held
		game.character.animate(0.016)
		assert(held.bone_name == "J_Bip_R_Hand" and held.get_node("WeaponModel").mesh == Weapons.model_for(data))
		var start := game.current_map.to_local(Weapons.release_point(held, data.design, Vector3.INF))
		var hp := dummy.health
		game._strike_basic(dummy, data)
		assert(dummy.health < hp)
		var last_flight := game.current_map.find_children("SpellFlight*", "Node3D", false, false).back() as Node3D
		assert(last_flight.get_meta("style") == ("tracer" if family == "firearm" else "orb"))
		assert(last_flight.position.is_equal_approx(start))
		var motif := "FinchWings" if family == "firearm" else "LanternFireflies"
		assert(last_flight.get_node("ProjectileHead").has_node(motif))
		held.free()
	assert(_authority())
	print("MORPH_STARTER_LESSONS_OK active_skills_with_visuals=", active)
	quit()

func _authority() -> bool:
	var arena := Arena.new()
	arena.setup("sand", "", 477)
	root.add_child(arena)
	var locked := {"weapon": "ember_pistol", "slots": ["ember_shot"], "skill_levels": {}}
	assert(arena.join(1, locked) and arena.actors[1].slots == Data.STARTER_ARTS)
	var build := {"weapon": "ember_pistol", "slots": ["scatter_shot"], "skill_levels": {"scatter_shot": 1}}
	assert(arena.join(2, build) and _full_bar(arena.actors[2].slots))
	var target := arena._spawn({"offset": Vector3(0, 0, 2.0), "guardian": false, "health": 800, "behavior": "practice", "display_name": "同游试靶"})
	var fighter := arena.actors[2]
	fighter.position = Data.TRIAL
	var hp := target.health
	assert(arena.attack(2, 0, target.position))
	assert(target.health < hp and arena.snapshot().effects.filter(func(e): return e.get("projectile") == "tracer").size() == 3)
	hp = target.health
	assert(fighter.basic_attack_selected(target) and target.health < hp)
	assert(arena.snapshot().effects.any(func(e): return e.get("sound") == "ember_shot"))
	arena.free()
	return true

func _saves() -> bool:
	var fresh := Progress.new(save_path)
	assert(fresh.slots == Data.STARTER_ARTS and _full_bar(fresh.slots))
	for id in fresh.slots:
		assert(fresh.learned(id) and not Data.SKILLS[id].has("trigger"))
	assert(not fresh.learned("ember_shot") and not fresh.assign("ember_shot", 3))
	assert(not fresh.assign("", 0) and not fresh.change_skill_level("ember_shot", true))
	assert(fresh.learn("ember_shot") and not fresh.learn("ember_shot"))
	assert(fresh.change_skill_level("ember_shot", true) and fresh.change_skill_level("ember_shot", false))
	assert(fresh.assign("ember_shot", 3) and fresh.save() == OK)
	var restored := Progress.new(save_path)
	assert(restored.learned("ember_shot") and restored.slots == fresh.slots and not restored.learned("wisp_orb"))
	var old := ["wave", "barrier", "", "spark", "restore", "seal", ""]
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 22, "slots": old, "skill_levels": {"wave": 2},
		"items": {"blade": 1}, "weapon_art_loadouts": {"blade": old}}, save_path) == OK)
	var legacy := Progress.new(save_path)
	assert(_full_bar(legacy.slots) and legacy.slots[0] == "wave" and legacy.skill_level("wave") == 2)
	assert(legacy.weapon_art_loadouts.blade == legacy.slots and legacy.learned("fold") and not legacy.learned("wisp_orb"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	return true

func _lessons(site: String, art: String) -> bool:
	game._ground_teleport(Data.site(site).point, 0)
	game._interact()
	assert(_choose("请教术法"))
	assert(_choose(Data.SKILLS[art].name))
	assert(_choose("学习" + Data.SKILLS[art].name))
	var family: String = Data.SKILLS[art].family
	var weapon: String = Data.Equipment.LESSON_WEAPONS[family]
	assert(game.progress.count(weapon) == 1 and game.progress.learned(art))
	game._learn_lesson(site, art, 0)
	assert(game.progress.count(weapon) == 1)
	game.journal.close_page()
	game.journal.open_skill_art(art)
	var assign := game.journal.find_child("Slot_%s_0" % art, true, false) as Button
	assert(assign != null and not assign.disabled)
	assign.pressed.emit()
	assert(game.progress.slots[0] == art and _full_bar(game.progress.slots))
	game.journal.close_page()
	return true

func _choose(caption: String) -> bool:
	for button: Button in game.journal.page_content.find_children("*", "Button", true, false):
		if button.text == caption and button.is_visible_in_tree():
			button.pressed.emit()
			return true
	return false
