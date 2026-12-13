extends RefCounted
## World identity belongs to the local save, even while visiting another island.

const Inventory := preload("res://scripts/space_inventory.gd")
const KEY := "world_seed"
const FALLBACK := 79483
const MAX_SEED := 0x7fffffff

static func valid(value: Variant) -> bool:
	# JSON numbers can load as floats. Reject fractions instead of truncating them.
	return (value is int or value is float) and value >= 1 and value <= MAX_SEED and value == int(value)

static func for_store(store: Inventory) -> int:
	if store.storage_error != OK:
		return FALLBACK
	var saved: Variant = store.preference(KEY, null)
	if valid(saved):
		return int(saved)
	# The inventory gives each new profile a random ID. Deriving the first seed
	# from it makes migration of the same older save reproducible.
	var digest := ("estate/world/v1/" + store.player_id()).sha256_text()
	var generated := digest.left(8).hex_to_int() % MAX_SEED + 1
	return generated if store.set_preference(KEY, generated) else FALLBACK
