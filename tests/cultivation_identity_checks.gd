extends SceneTree
## Exercise host and guest appearance validation offline, without a world or socket.

const Party := preload("res://games/cultivation/cultivation_party.gd")
const Profile := preload("res://scripts/character_profile.gd")

func _initialize() -> void:
	var party := Party.new()
	var count := 0
	for gender: String in Profile.GENDERS:
		for face in Profile.face_styles(gender).size():
			for cut in Profile.hair_styles(gender).size():
				var data := Profile.defaults(gender)
				data.merge(Profile.face_choice(gender, face), true)
				data.merge(Profile.hair_choice(gender, cut), true)
				data.wardrobe = {"top":"cream_knit", "pants":"denim", "hat":"navy_cap"}
				party.update_identity(data, {"head":"cloud_cap"}, "", [])
				assert(party._local_identity.get("profile") == data)
				var packet: Dictionary = JSON.parse_string(JSON.stringify(party._local_identity))
				assert(party._clean_identity(packet) == party._local_identity)
				count += 1
		var extra := Profile.defaults(gender)
		extra.unknown = 1
		assert(party._clean_identity({"profile":extra}).is_empty())
	var legacy := party._clean_identity({"profile":{"name":"旧档", "bangs":1}})
	assert(legacy.profile.gender == "female" and legacy.profile.hair_style == 1)
	var older_male := Profile.defaults("male")
	older_male.erase("male_outfit_version")
	older_male.wardrobe = {"top":"cream_knit", "pants":"denim", "hat":"navy_cap"}
	var migrated := party._clean_identity({"profile":older_male})
	assert(migrated.profile.gender == "male" and migrated.profile.wardrobe == {"hat":"navy_cap"})
	assert(party._clean_identity(migrated) == migrated)
	for bad in [null, false, 1, [], {}, "unknown"]:
		assert(party._clean_identity({"profile":{"name":"旧档", "gender":bad}}).is_empty())
		assert(party._clean_identity({"profile":bad}).is_empty())
	assert(party._clean_identity({"profile":{"name":[]}}).is_empty())
	assert(party._clean_identity({"profile":{"name":"a".repeat(65)}}).is_empty())
	party.free()
	print("CULTIVATION_IDENTITY_OK combinations=", count)
	quit()
