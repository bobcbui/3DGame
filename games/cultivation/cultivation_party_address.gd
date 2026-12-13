extends "res://engine/network/room_address.gd"
## Cultivation's panel and saved addresses share one default port.

const DEFAULT_PORT := 29741

static func parse(value: String) -> Dictionary:
	return parse_endpoint(value, DEFAULT_PORT)
