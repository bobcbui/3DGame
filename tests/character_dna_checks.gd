extends SceneTree

const DNA := preload("res://scripts/character_dna.gd")
const Profile := preload("res://scripts/character_profile.gd")

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4824
	for gender: String in Profile.GENDERS:
		assert(Profile.hair_styles(gender).size() == 20)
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
			for invalid_id in [-1, 2.5, 8.4, "9", 20, INF, NAN]:
				legacy.hair.hair_style = invalid_id
				assert(DNA.decode(legacy).hair_style == data.bangs)
			packet.face.gender = "other"
			packet.body.body_build = 300.0
			packet.clothing.pants = "res://not_a_catalog_item"
			var cleaned := DNA.decode(packet)
			assert(cleaned.gender == gender and cleaned.body_build == 100.0 and not cleaned.wardrobe.has("pants"))
			for invalid: Dictionary in [{"version":0}, {"asset_version":2}, {"seed":-2}, {"seed":1.5}, {"face":null}, {"body":{"template":"unknown"}}]:
				assert(DNA.decode(packet.merged(invalid, true)).is_empty())
	print("Character DNA: 40 JSON round trips, schema and catalog checks passed")
	quit()
