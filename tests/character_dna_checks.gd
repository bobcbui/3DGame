extends SceneTree

const DNA := preload("res://scripts/character_dna.gd")
const Profile := preload("res://scripts/character_profile.gd")

func _initialize() -> void:
	_check_input_types()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4824
	for gender: String in Profile.GENDERS:
		assert(Profile.hair_styles(gender).size() == 40)
		_check_compact_hair(gender)
		for cut in Profile.hair_styles(gender).size():
			var data := Profile.randomize_appearance(Profile.defaults(gender), rng)
			data.merge(Profile.hair_choice(gender, cut), true)
			data.wardrobe = {"glasses":"square_ink", "pants":"cargo", "top":"cream_knit"}
			var packet: Dictionary = JSON.parse_string(JSON.stringify(DNA.encode(data, 10248), "", true, true))
			var restored := DNA.decode(packet)
			var expected := Profile.validate(data)
			assert(restored.size() == expected.size())
			for key in expected:
				if expected[key] is float:
					assert(is_equal_approx(restored[key], expected[key]))
				else:
					assert(restored[key] == expected[key])
			assert(packet.hair.hair_style == cut and data.bangs in [0, 1, 2])
			var legacy := packet.duplicate(true)
			legacy.body.erase("outfit_base")
			assert(DNA.decode(legacy).outfit_base == int(gender == "male" or data.bangs == 1))
			legacy.hair.erase("hair_style")
			assert(DNA.decode(legacy).hair_style == data.bangs)
			for invalid_id in [-1, 2.5, 8.4, "9", 40, INF, NAN]:
				legacy.hair.hair_style = invalid_id
				assert(DNA.decode(legacy).hair_style == data.bangs)
			packet.face.gender = "other"
			packet.body.body_build = 300.0
			packet.clothing.pants = "res://not_a_catalog_item"
			var cleaned := DNA.decode(packet)
			assert(cleaned.gender == gender and cleaned.body_build == 100.0 and not cleaned.wardrobe.has("pants"))
			for invalid: Dictionary in [{"version":0}, {"asset_version":2}, {"seed":-2}, {"seed":1.5}, {"face":null}, {"body":{"template":"unknown"}}]:
				assert(DNA.decode(packet.merged(invalid, true)).is_empty())
	print("Character DNA: 80 JSON round trips, 80 compact styles, schema and catalog checks passed")
	quit()

func _check_compact_hair(gender: String) -> void:
	var defaults := Profile.defaults(gender)
	var packet := DNA.encode(defaults)
	for cut in Profile.hair_styles(gender).size():
		var choice := Profile.hair_choice(gender, cut)
		packet.hair = {"hair_style":float(cut)}
		var simple := DNA.decode(packet)
		assert(simple == defaults.merged(choice, true))
		assert(packet.hair.size() == 1)
		var raw := {"gender":gender, "hair_style":cut, "outfit_base":defaults.outfit_base}
		assert(DNA.decode(DNA.encode(raw)) == simple and raw.size() == 3)
		packet.hair.merge({"hair_length":0, "hair_sheen":99.5, "hair_color":"#295874"})
		var custom := DNA.decode(packet)
		assert(custom.hair_length == 0 and custom.hair_sheen == 99.5 and custom.hair_color == "#295874")
		assert(custom.hair_volume == choice.hair_volume and custom.bangs == choice.bangs)
		assert(DNA.decode(DNA.encode(custom)) == custom)
	# An explicit fringe overrides a stale base style. An omitted outfit
	# remains linked to the resolved fringe on legacy imports only.
	packet.body.erase("outfit_base")
	packet.hair = {"hair_style":0, "bangs":1, "hair_volume":72.5}
	var base := DNA.decode(packet)
	assert(base.hair_style == 1 and base.bangs == 1 and base.outfit_base == 1)
	assert(base.hair_length == Profile.hair_choice(gender, 1).hair_length and base.hair_volume == 72.5)
	packet.hair = {"bangs":2}
	var legacy := DNA.decode(packet)
	assert(legacy.hair_style == 2 and legacy.hair_length == defaults.hair_length)
	packet.hair = {"hair_style":16, "hair_length":[], "hair_volume":NAN}
	assert(DNA.decode(packet).hair_length == 56.0)
	assert(DNA.decode(packet).hair_volume == Profile.hair_choice(gender, 16).hair_volume)
	for key in ["version", "asset_version"]:
		var future := packet.duplicate()
		future[key] = 999
		assert(DNA.decode(future).is_empty())
		assert(DNA.encode(future).is_empty())
		future.erase(key)
		assert(DNA.decode(future).is_empty())

func _check_input_types() -> void:
	var male := Profile.defaults("male")
	male.merge(Profile.hair_choice("male", 18), true)
	male.merge(Profile.face_choice("male", 1), true)
	male.wardrobe = {"top": "cream_knit", "pants": "denim"}
	var packet: Dictionary = JSON.parse_string(JSON.stringify(DNA.encode(male, 503)))
	assert(DNA.decode(packet) == male)
	# Invalid headers reject the entire packet. Invalid optional fields
	# only discard the bad value, never the rest of the player's appearance.
	var malformed: Array = JSON.parse_string('[null, true, "1", [], {}, 1.5]')
	for value in malformed:
		for key: String in ["version", "asset_version", "style"]:
			var bad := packet.duplicate()
			bad[key] = value
			assert(DNA.decode(bad).is_empty())
		var profile := {"gender":value, "name":[], "hair_style":[], "wardrobe":false}
		assert(Profile.validate(profile) == Profile.defaults())
		assert(Profile.fit_style(profile) == 0)
		assert(Profile.chest_size(profile) == Profile.CHEST_CUPS.C)
	for value in [null, false, "1", [], {}, INF, NAN]:
		var partial := {"gender":"male", "body_height":value, "bangs":value, "hair_style":18, "jaw":59}
		assert(Profile.height_factor(partial) == 1.0)
		assert(Profile.fit_style({"bangs":value}) == 0)
		var cleaned := Profile.validate(partial)
		assert(cleaned.gender == "male" and cleaned.hair_style == 18 and cleaned.jaw == 59)
	var path := "user://dna_input_%d.json" % OS.get_process_id()
	assert(Profile.write_record({"format":[], "character":male}, path) == OK)
	assert(Profile.read(path).is_empty() and Profile.appearances(path).is_empty())
	assert(Profile.write_record({"character":{"bangs":1, "name":"青璃"}}, path) == OK)
	var legacy := Profile.read(path)
	assert(legacy.gender == "female" and legacy.name == "青璃" and legacy.outfit_base == 1 and legacy.hair_style == 1)
	DirAccess.remove_absolute(path)
