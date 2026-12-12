extends RefCounted
## Capability checks for the existing native/cloth Zig GDExtension.
## Keep the ABI name stable for previously exported Windows builds.

const KERNEL := &"MorphClothKernel"
const EXTENSION := "res://native/cloth/cloth.gdextension"
const LIBRARY := "res://native/cloth/bin/morph_cloth.dll"
static var _attempted := false


static func supports(method: StringName) -> bool:
	if not ClassDB.class_exists(KERNEL) and not _attempted and Thread.is_main_thread():
		_attempted = true
		# The editor may not have indexed the extension on the first source run.
		if OS.has_feature("windows") and OS.has_feature("x86_64") and OS.has_feature("single") \
				and FileAccess.file_exists(LIBRARY) and FileAccess.file_exists(EXTENSION):
			GDExtensionManager.load_extension(EXTENSION)
	return ClassDB.class_exists(KERNEL) and ClassDB.class_has_method(KERNEL, method)


static func cloth_available() -> bool:
	return supports(&"pose") and supports(&"nearby") and supports(&"contact") and supports(&"cuff_push")


static func morph(vertices: PackedVector3Array, coefficients: PackedFloat64Array, role: String) -> PackedVector3Array:
	var flags := int(role.contains("HAIR")) | (int(role.contains("FaceBrow")) << 1)
	if role.contains("Face") or role.contains("Eye"):
		flags |= 4
	var batch: Array = ClassDB.class_call_static(KERNEL, &"morph_vertices", vertices, coefficients, flags)
	if batch.size() == 1 and batch[0] is PackedVector3Array and batch[0].size() == vertices.size():
		return batch[0]
	return PackedVector3Array()
