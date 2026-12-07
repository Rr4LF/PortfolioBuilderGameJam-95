class_name Options
extends Control

# Set by open_from(). Cleared after Back is pressed so it never goes stale.
static var previous_scene := ""

@onready var music_slider: HSlider = $music_slider
@onready var music_label: Label = get_node_or_null("music_label")


# Optional: call this from any scene to open options and come back to it
static func open_from(current_scene: Node) -> void:
	previous_scene = current_scene.scene_file_path
	current_scene.get_tree().change_scene_to_file("res://scenes/options.tscn")


func _ready() -> void:
	# Show the current saved volume instead of resetting it
	music_slider.value = MusicManager.volume
	_update_volume_ui(MusicManager.volume)
	music_slider.value_changed.connect(_on_music_slider_value_changed)


func _on_back_button_pressed() -> void:
	var target: String = previous_scene
	previous_scene = ""

	# Not set by open_from(): use the scene MusicManager saw before options
	if target == "":
		var tracked = MusicManager.get("previous_scene")
		if tracked != null:
			target = str(tracked)

	# Last resort
	if target == "" or target == scene_file_path:
		target = "res://scenes/main_menu.tscn"

	get_tree().change_scene_to_file(target)


func _on_music_slider_value_changed(value: float) -> void:
	MusicManager.set_volume(value)
	_update_volume_ui(value)


func _update_volume_ui(value: float) -> void:
	if music_label:
		music_label.text = "Music: %d%%" % roundi(value * 100.0)
