extends RefCounted
## Direct ENet endpoints and interface choices for the room panel.

const DEFAULT_PORT := 29741
const MAX_PORT := 65535
const MAX_SCOPE := 4294967295
const DOMAIN_CHARACTERS := "abcdefghijklmnopqrstuvwxyz0123456789-"

static func parse(value: String) -> Dictionary:
	var host := value.strip_edges()
	if host.is_empty() or host.length() > 260:
		return {}
	var port := DEFAULT_PORT
	if host.begins_with("["):
		var closing := host.find("]")
		if closing < 0:
			return {}
		var suffix := host.substr(closing + 1)
		host = host.substr(1, closing - 1)
		if not host.contains(":"):
			return {}
		if not suffix.is_empty():
			if not suffix.begins_with(":"):
				return {}
			port = _positive_decimal(suffix.substr(1), 5, MAX_PORT)
	elif host.count(":") == 1:
		port = _positive_decimal(host.get_slice(":", 1), 5, MAX_PORT)
		host = host.get_slice(":", 0)
	if port == 0:
		return {}

	var scope := 0
	if host.contains("%"):
		if host.count("%") != 1:
			return {}
		scope = _positive_decimal(host.get_slice("%", 1), 10, MAX_SCOPE)
		host = host.get_slice("%", 0)
		if scope == 0 or not is_link_local(host):
			return {}
	if not host.is_valid_ip_address() and not _valid_domain(host):
		return {}
	return {"host": host, "port": port, "scope": scope}

static func format(host: String, port: int) -> String:
	if host.begins_with("[") and host.ends_with("]"):
		host = host.substr(1, host.length() - 2)
	if host.contains(":"):
		return "[%s]:%d" % [host, port]
	return "%s:%d" % [host, port]

static func is_link_local(host: String) -> bool:
	return host.contains(":") and host.is_valid_ip_address() and (host.get_slice(":", 0).hex_to_int() & 0xffc0) == 0xfe80

static func link_interfaces() -> Array[Dictionary]:
	var links: Array[Dictionary] = []
	for interface: Dictionary in IP.get_local_interfaces():
		var index := int(interface.get("index", 0))
		if index <= 0:
			continue
		var label := str(interface.get("friendly", interface.get("name", "")))
		for raw: String in interface.get("addresses", []):
			var host := raw.get_slice("%", 0)
			if is_link_local(host):
				links.append({"ip": host, "index": index, "name": label, "preferred": _preferred_interface(label)})
				break
	links.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.index < b.index if a.preferred == b.preferred else a.preferred)
	return links

static func local_addresses(port: int) -> Array[String]:
	var addresses: Array[String] = []
	if port < 1 or port > MAX_PORT:
		return addresses
	var candidates: Array[Dictionary] = []
	for interface: Dictionary in IP.get_local_interfaces():
		var label := str(interface.get("friendly", interface.get("name", "")))
		var preferred := _preferred_interface(label)
		for raw: String in interface.get("addresses", []):
			var host := raw.get_slice("%", 0).to_lower()
			var priority := _address_priority(host, preferred)
			if priority >= 0:
				candidates.append({"priority": priority, "endpoint": format(host, port)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.priority < b.priority)
	for candidate: Dictionary in candidates:
		var address: String = candidate.endpoint
		if address not in addresses:
			addresses.append(address)
	if addresses.is_empty():
		addresses.append(format("127.0.0.1", port))
	return addresses

static func _positive_decimal(value: String, max_length: int, max_value: int) -> int:
	if value.is_empty() or value.length() > max_length:
		return 0
	for character in value:
		if not "0123456789".contains(character):
			return 0
	var number := int(value)
	return number if number >= 1 and number <= max_value else 0

static func _valid_domain(host: String) -> bool:
	var domain := host.to_lower().trim_suffix(".")
	if domain.is_empty() or domain.length() > 253 or domain.replace(".", "").is_valid_int():
		return false
	for label: String in domain.split("."):
		if label.is_empty() or label.length() > 63 or label.begins_with("-") or label.ends_with("-"):
			return false
		for character in label:
			if not DOMAIN_CHARACTERS.contains(character):
				return false
	return true

static func _preferred_interface(name: String) -> bool:
	var label := name.to_lower()
	for prefix: String in ["eth", "en", "wl", "wi-fi", "以太", "无线"]:
		if label.begins_with(prefix):
			return true
	return false

static func _address_priority(host: String, preferred: bool) -> int:
	if not host.is_valid_ip_address() or host == "0.0.0.0" or host.begins_with("127.") or host.begins_with("169.254."):
		return -1
	if not host.contains(":"):
		return 1 if preferred else 3
	if host.begins_with("2") or host.begins_with("3"):
		return 0
	if is_link_local(host):
		# The receiving player chooses their own outgoing interface.
		return 2 if preferred else 4
	if host.begins_with("fc") or host.begins_with("fd"):
		return 1 if preferred else 3
	return -1
