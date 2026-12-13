extends SceneTree
## Pure data checks. No open sockets or dependence on the developer's LAN.

const Address := preload("res://engine/network/room_address.gd")
const Legacy := preload("res://games/cultivation/cultivation_party_address.gd")


func _initialize() -> void:
	assert(Legacy.parse("localhost").port == 29741)
	for port in [29741, 29762, 29763]:
		for value in ["localhost", "127.0.0.1", "::1", "[::1]", "fe80::3%2", "[fe80::3%2]"]:
			var parsed := Address.parse_endpoint(value, port)
			assert(parsed.port == port and parsed.scope == (2 if "%" in value else 0))
		for value in ["127.0.0.1:30000", " [::1]:30000 ", "my-room.local:30000"]:
			assert(Address.parse_endpoint(value, port).port == 30000)
		for value in ["", "host:0", "host:65536", "[::1]:", "[::1", "[::1]x", "[::1%2]", "fe80::3%0"]:
			assert(Address.parse_endpoint(value, port).is_empty(), value)
		assert(Address.lan_endpoint(port, []) == "127.0.0.1:%d" % port)
		assert(Address.lan_endpoint(port, ["[2001:db8::1]:1", "[fd00::5]:1"]) == "[fd00::5]:%d" % port)
		assert(Address.lan_endpoint(port, ["fd00::5", "192.168.1.8"]) == "192.168.1.8:%d" % port)
	for value in ["::1", "fc00::3", "fdff::9", "FE80::b", "::ffff:10.0.1.2", "172.16.2.3", "172.31.0.5", "169.254.1.1"]:
		assert(Address.is_lan(value), value)
	for value in ["172.15.0.5", "172.32.0.2", "192.0.2.1", "fc::7", "fczz::3", "2001:db8::1", "192.168.0.xyz"]:
		assert(not Address.is_lan(value), value)
	for port in [-1, 0, 65536]:
		assert(Address.parse_endpoint("localhost", port).is_empty())
	print("ROOM_ADDRESS_OK defaults=3 ipv4=true ipv6=true")
	quit()
