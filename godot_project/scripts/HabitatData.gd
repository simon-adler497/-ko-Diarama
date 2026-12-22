class_name HabitatData
extends RefCounted

## Lädt und validiert die JSON-Konfigurationen der Lebensräume.

const HABITAT_ORDER := ["wiese", "wald", "stadt", "gewaesser"]


static func get_available_habitats() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for hid in HABITAT_ORDER:
		var path := "res://data/%s.json" % hid
		if FileAccess.file_exists(path):
			var data := load_habitat(hid)
			if not data.is_empty():
				result.append(data)
	return result


static func load_habitat(habitat_id: String) -> Dictionary:
	var path := "res://data/%s.json" % habitat_id
	if not FileAccess.file_exists(path):
		push_warning("HabitatData: Datei nicht gefunden: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("HabitatData: Ungültiges JSON in %s" % path)
		return {}
	return parsed as Dictionary


static func get_species_by_id(habitat: Dictionary, species_id: String) -> Dictionary:
	for sp in habitat.get("species", []):
		if sp.get("id", "") == species_id:
			return sp
	return {}


static func get_event_by_id(habitat: Dictionary, event_id: String) -> Dictionary:
	for ev in habitat.get("events", []):
		if ev.get("id", "") == event_id:
			return ev
	return {}


static func get_localized(dict: Dictionary, base_key: String, is_forscher: bool) -> String:
	var key := base_key + ("_forscher" if is_forscher else "_entdecker")
	if dict.has(key):
		return str(dict[key])
	return str(dict.get(base_key, ""))
