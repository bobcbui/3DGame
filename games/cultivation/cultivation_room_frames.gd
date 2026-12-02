extends RefCounted

const PART_BYTES := 1120
const MAX_PARTS := 16
const MAX_DECODED_BYTES := 65536

var _sequence := 0
var _parts: Dictionary[int, PackedByteArray] = {}

static func pack(frame: Dictionary) -> Array[PackedByteArray]:
	var payload := var_to_bytes(frame).compress(FileAccess.COMPRESSION_DEFLATE)
	var count := ceili(float(payload.size()) / PART_BYTES)
	var parts: Array[PackedByteArray] = []
	if count <= MAX_PARTS:
		for index in count:
			var begin := index * PART_BYTES
			parts.append(payload.slice(begin, begin + PART_BYTES))
	return parts

func receive(sequence: int, index: int, count: int, payload: PackedByteArray) -> Dictionary:
	if sequence < _sequence or count < 1 or count > MAX_PARTS or index < 0 or index >= count or payload.size() > PART_BYTES:
		return {}
	if sequence != _sequence:
		_sequence = sequence
		_parts.clear()
	_parts[index] = payload
	if _parts.size() != count:
		return {}
	var combined := PackedByteArray()
	for part in count:
		if not _parts.has(part):
			return {}
		combined.append_array(_parts[part])
	_parts.clear()
	var decoded := combined.decompress_dynamic(MAX_DECODED_BYTES, FileAccess.COMPRESSION_DEFLATE)
	if decoded.is_empty():
		return {}
	var frame: Variant = bytes_to_var(decoded)
	return frame if frame is Dictionary else {}

func reset() -> void:
	_sequence = 0
	_parts.clear()
