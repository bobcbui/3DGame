extends RefCounted
## Header validation only. Each game owns its payload and migration rules.
## A missing file is handled by its owner before calling this function.

static func check(record: Dictionary, kind: String, latest: int, untagged := false) -> Error:
	if record.is_empty(): return ERR_FILE_CORRUPT
	var tag: Variant = record.get("format", kind if untagged else null)
	if not tag is String: return ERR_FILE_CORRUPT
	if tag != kind: return ERR_FILE_UNRECOGNIZED
	var version: Variant = record.get("version", 1)
	if not is_integer(version): return ERR_FILE_CORRUPT
	if version < 1 or version > latest: return ERR_FILE_UNRECOGNIZED
	return OK


static func is_integer(value: Variant) -> bool:
	# JSON numbers may be floats even for whole values.
	return value is int or (value is float and is_finite(value) and value == floorf(value))
