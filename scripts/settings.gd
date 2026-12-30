class_name Settings
## Player settings, kept between dives in user://settings.cfg.

const FILE := "user://settings.cfg"
const DEFAULTS := {"manual_po2": false}

static var _file: ConfigFile


static func _load() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(FILE)
	return _file


static func of(key: String) -> Variant:
	return _load().get_value("dive", key, DEFAULTS[key])


static func change(key: String, value: Variant) -> void:
	_load().set_value("dive", key, value)
	_file.save(FILE)
