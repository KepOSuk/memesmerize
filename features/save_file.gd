class_name SaveFile
extends RefCounted

const VERSION: int = 1


static func read(config: ConfigFile, path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var error: Error = config.load(path)
	if error == OK:
		var version: Variant = config.get_value("save", "version", 0)
		if version is int and version >= 0 and version <= VERSION:
			return OK
		error = ERR_FILE_UNRECOGNIZED
	push_error("Sauvegarde illisible ou incompatible (%s) : %s." % [path, error_string(error)])
	return error


static func write(config: ConfigFile, path: String) -> bool:
	config.set_value("save", "version", VERSION)
	var temporary: String = path + ".tmp"
	var error: Error = config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK:
		push_error("Impossible d’enregistrer %s : %s." % [path, error_string(error)])
		return false
	return true
