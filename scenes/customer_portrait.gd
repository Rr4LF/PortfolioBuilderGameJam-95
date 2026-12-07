extends Node2D

const PARTS_DIR := "res://assets/customers"

static var _bases: Array[Texture2D] = []
static var _eyes: Array[Texture2D] = []
static var _mouths: Array[Texture2D] = []

@onready var base_sprite: Sprite2D = $base
@onready var eyes_sprite: Sprite2D = $eyes
@onready var mouth_sprite: Sprite2D = $mouth

## Loads the pieces, then gives the customer random eyes and mouth
func _ready() -> void:
	_load_parts()
	randomize_look()

## Picks a random base, eyes, and mouth. Call again for a new face.
func randomize_look() -> void:
	if _bases.is_empty() or _eyes.is_empty() or _mouths.is_empty():
		push_warning("Missing base, eyes, or mouth pieces in: " + PARTS_DIR)
		return

	base_sprite.texture = _bases.pick_random()
	eyes_sprite.texture = _eyes.pick_random()
	mouth_sprite.texture = _mouths.pick_random()


## Loads every base_, eyes_, and mouth_ png from the assets folder (only once).
func _load_parts() -> void:
	if not _bases.is_empty():
		return

	var dir := DirAccess.open(PARTS_DIR)
	if dir == null:
		push_warning("Could not open customer assets folder in " + PARTS_DIR)
		return

	var seen: Dictionary = {}

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		var clean_name := file_name.trim_suffix(".import")
		if not dir.current_is_dir() and clean_name.ends_with(".png") and not seen.has(clean_name):
			seen[clean_name] = true
			var tex := load(PARTS_DIR.path_join(clean_name)) as Texture2D
			if tex != null:
				if clean_name.begins_with("base_"):
					_bases.append(tex)
				elif clean_name.begins_with("eyes_"):
					_eyes.append(tex)
				elif clean_name.begins_with("mouth_"):
					_mouths.append(tex)
		file_name = dir.get_next()
	dir.list_dir_end()
