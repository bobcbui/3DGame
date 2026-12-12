extends SceneTree

const DNA := preload("res://scripts/character_dna.gd")
const Profile := preload("res://scripts/character_profile.gd")

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4824
	for gender: String in Profile.GENDERS:
		for cut in 3:
			var data := Profile.randomize_appearance(Profile.defaults(gender), rng)
			data.merge(Profile.hair_choice(gender, cut), true)
			data.wardrobe = {"glasses":"square_ink", "pants":"cargo", "top":"cream_knit"}
			var packet: Dictionary = JSON.parse_string(JSON.stringify(DNA.encode(data, 10248), "", true, true))
			assert(DNA.decode(packet) == Profile.validate(data))
			packet.face.gender = "other"
			packet.body.body_build = 300.0
			packet.clothing.pants = "res://not_a_catalog_item"
			var cleaned := DNA.decode(packet)
			assert(cleaned.gender == gender and cleaned.body_build == 100.0 and not cleaned.wardrobe.has("pants"))
			for invalid: Dictionary in [{"version":0}, {"asset_version":2}, {"seed":-2}, {"seed":1.5}, {"face":null}, {"body":{"template":"unknown"}}]:
				assert(DNA.decode(packet.merged(invalid, true)).is_empty())
	print("Character DNA: 6 JSON round trips, schema and catalog checks passed")
	quit()
