class_name ProjectBrand
extends RefCounted

const WORDMARK := preload("res://assets/ui/project-g-wordmark.svg")
const PROFILE_FILES := ["preferences.cfg", "controls.json", "combo-trials.cfg", "moves.json"]

static func add_header(parent: Container, height: int) -> void:
	var logo := TextureRect.new()
	logo.texture = WORDMARK
	logo.custom_minimum_size = Vector2(height * WORDMARK.get_width() / float(WORDMARK.get_height()), height)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.accessibility_name = "Project G"
	parent.add_child(logo)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(space)

static func migrate_user_files() -> void:
	var current := OS.get_user_data_dir()
	var legacy := current.get_base_dir().path_join("Fight Guild")
	var marker := current.path_join(".fight-guild-imported")
	if FileAccess.file_exists(marker) or not DirAccess.dir_exists_absolute(legacy):
		return
	for file: String in PROFILE_FILES:
		var source := legacy.path_join(file)
		var target := current.path_join(file)
		if FileAccess.file_exists(source) and not FileAccess.file_exists(target):
			var temporary := target + ".migrating"
			if DirAccess.copy_absolute(source, temporary) != OK or DirAccess.rename_absolute(temporary, target) != OK:
				push_warning("Could not migrate " + file + " from the previous Project G profile.")
				return
	var completed := FileAccess.open(marker, FileAccess.WRITE)
	if completed:
		completed.store_line("Imported previous profile")
