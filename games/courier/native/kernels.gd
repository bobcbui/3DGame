extends RefCounted

const EXTENSION := "res://games/courier/native/street_kernels.gdextension"
const LIBRARY := "res://games/courier/native/bin/street_kernels.windows.x86_64.dll"
static var tried := false

static func available() -> bool:
	if ClassDB.class_exists(&"StreetKernels"):
		return true
	if not tried:
		tried = true
		if OS.has_feature("windows") and OS.has_feature("x86_64") and OS.has_feature("single"):
			# Direct project launches also work before the editor creates extension_list.cfg.
			# Exported libraries can live alongside the executable rather than in res://.
			if FileAccess.file_exists(LIBRARY) or not OS.has_feature("editor"):
				GDExtensionManager.load_extension(EXTENSION)
	return ClassDB.class_exists(&"StreetKernels")
