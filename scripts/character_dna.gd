extends RefCounted
## Versioned appearance interchange. Keep the lobby's 0..100 slider units and
## catalog IDs. A packet never contains a path, a mesh, or an ownership grant.

const Profile := preload("res://scripts/character_profile.gd")
const VERSION := 1
const ASSET_VERSION := 1
const TEMPLATES := {"female_01":"female", "male_01":"male"}
const HAIR := Profile.HAIR_STYLE_KEYS + ["hair_color"]
const IDENTITY := ["gender", "name", "preset", "wardrobe", "outfit_color", "male_outfit_version"]

static func encode(appearance: Dictionary, seed_value := 10248) -> Dictionary:
	var data := Profile.validate(appearance)
	var packet := {
		"version":VERSION, "asset_version":ASSET_VERSION, "seed":clampi(seed_value, 0, 2147483647),
		"style":"anime", "name":data.name, "preset":data.preset,
		"body":{"template":data.gender + "_01"}, "face":{}, "hair":{},
		"clothing":data.wardrobe.merged({"outfit_color":data.outfit_color}),
	}
	for key: String in data:
		if key not in IDENTITY:
			packet[_group(key)][key] = data[key]
	return packet

static func _group(key: String) -> String:
	if key == "outfit_base" or key in Profile.BODY_FEATURES: return "body"
	return "hair" if key in HAIR else "face"

static func decode(packet: Dictionary) -> Dictionary:
	# JSON reads whole numbers as floats. Check types before comparing
	# unrelated Variants, which would abort the script on malformed input.
	var version: Variant = packet.get("version")
	var assets: Variant = packet.get("asset_version")
	var style: Variant = packet.get("style")
	if not (version is int or version is float) or version != VERSION:
		return {}
	if not (assets is int or assets is float) or assets != ASSET_VERSION:
		return {}
	if not style is String or style != "anime":
		return {}
	for group: String in ["body", "hair", "face", "clothing"]:
		if not packet.get(group) is Dictionary: return {}
	var template: Variant = packet.body.get("template")
	if not template is String or not TEMPLATES.has(template): return {}
	var seed_value: Variant = packet.get("seed")
	if not (seed_value is int or seed_value is float) or not is_finite(seed_value) or seed_value < 0 or seed_value > 2147483647 or int(seed_value) != seed_value:
		return {}
	var data := Profile.defaults(TEMPLATES[template])
	for key: String in data:
		if key not in IDENTITY:
			data[key] = packet[_group(key)].get(key, data[key])
	if not packet.body.has("outfit_base"):
		data.erase("outfit_base")
	data.name = packet.get("name", data.name)
	data.preset = packet.get("preset", data.preset)
	data.outfit_color = packet.clothing.get("outfit_color", data.outfit_color)
	data.wardrobe = packet.clothing
	return Profile.validate(data)
