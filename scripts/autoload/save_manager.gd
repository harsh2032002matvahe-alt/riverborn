extends Node

## Atomic JSON save/load manager for Riverborn (Autoload: SaveManager).

const SAVE_PATH := "user://riverborn_save.json"
const BACKUP_PATH := "user://riverborn_save.bak"
const TEMP_PATH := "user://riverborn_save.tmp"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)


func save_game() -> bool:
	var payload := GameState.to_save_dict()
	var json_text := JSON.stringify(payload, "\t")

	var tmp := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if tmp == null:
		push_warning("Riverborn SaveManager: failed to open temp save file.")
		return false
	tmp.store_string(json_text)
	tmp.flush()
	tmp.close()

	var dir := DirAccess.open("user://")
	if dir == null:
		return false

	# Keep the last good save as a backup before replacing.
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BACKUP_PATH):
			dir.remove(BACKUP_PATH)
		dir.rename(SAVE_PATH, BACKUP_PATH)

	var err := dir.rename(TEMP_PATH, SAVE_PATH)
	if err != OK:
		push_warning("Riverborn SaveManager: atomic rename failed with code %d." % err)
		return false
	return true


func load_game() -> Dictionary:
	var primary := _try_read_json(SAVE_PATH)
	if not primary.is_empty():
		return primary
	var backup := _try_read_json(BACKUP_PATH)
	if not backup.is_empty():
		push_warning("Riverborn SaveManager: recovered from backup save.")
		return backup
	return {}


func delete_save() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for path in [SAVE_PATH, BACKUP_PATH, TEMP_PATH]:
		if FileAccess.file_exists(path):
			dir.remove(path)


func _try_read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}
