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
	# Only a flat appearance can be encoded. Never reinterpret a versioned
	# packet or save file as a fresh default character.
	if appearance.has("version") or appearance.has("asset_version"):
		return {}
	var data := _validate_appearance(appearance)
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

static func _validate_appearance(appearance: Dictionary) -> Dictionary:
	# A legacy fringe alone does not imply a preset. Keep its authored or
	# template dimensions. Only a valid catalog id supplies missing values.
	var cut: Variant = appearance.get("hair_style")
	var gender := "male" if appearance.get("gender") is String and appearance.gender == "male" else "female"
	if not (cut is int or cut is float) or not is_finite(cut) or cut < 0 \
			or cut >= Profile.hair_styles(gender).size() or floorf(cut) != cut:
		return Profile.validate(appearance)
	# Base styles share their id with the editable fringe. Extended styles
	# use the matching cap from the catalog, as in Profile.validate.
	var bangs: Variant = appearance.get("bangs")
	if cut < 3 and (bangs is int or bangs is float) and is_finite(bangs):
		cut = int(clampf(bangs, 0, 2))
	var choice := Profile.hair_choice(gender, int(cut))
	var filled := appearance.duplicate()
	for key: String in choice:
		var value: Variant = appearance.get(key)
		if not (value is int or value is float) or not is_finite(value):
			filled[key] = choice[key]
	return Profile.validate(filled)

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
			# Keep omissions distinguishable from explicitly edited values.
			data[key] = packet[_group(key)].get(key)
	data.name = packet.get("name", data.name)
	data.preset = packet.get("preset", data.preset)
	data.outfit_color = packet.clothing.get("outfit_color", data.outfit_color)
	data.wardrobe = packet.clothing
	return _validate_appearance(data)
