extends Node2D

@onready var door: AnimatedSprite2D = $bg/door
@onready var start_button: BaseButton = $bg/start
@onready var toggle_sound: BaseButton = $Button_manager/toggle_sound

func _ready() -> void:
	door.animation = "door"
	door.frame = 0
	door.stop()

	toggle_sound.pressed.connect(_on_toggle_sound_pressed)


func _on_toggle_sound_pressed() -> void:
	MusicManager.toggle_mute()


# note to self: if no previous progress/save found, play starting cutscene
func _on_start_pressed() -> void:
	start_button.disabled = true
	door.play("door")
	await door.animation_finished
	get_tree().change_scene_to_file("res://scenes/between_shifts_menu.tscn")


func _on_options_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/options.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
