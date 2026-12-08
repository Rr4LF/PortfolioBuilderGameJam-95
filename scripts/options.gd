extends Control

@export var default_music_volume: float = 0.05

func _on_back_button_pressed() -> void:
	# Opened on top of the cafe (inside a CanvasLayer): close and resume
	if get_parent() is CanvasLayer:
		get_tree().paused = false
		get_parent().queue_free()
		return
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

@onready var music_slider: HSlider = $music_slider
@onready var music_label: Label = get_node_or_null("music_label")

## Sound effects slider and label (cha-ching, etc.)
@onready var sfx_slider: HSlider = get_node_or_null("sfx_slider")
@onready var sfx_label: Label = get_node_or_null("sfx_label")

@export var bus_name: String = "Music"
@export var sfx_bus_name: String = "SFX"
var bus_index: int = 0
var sfx_bus_index: int = -1

func _ready() -> void:
	bus_index = AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		bus_index = 0
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(default_music_volume))
	var current_db: float = AudioServer.get_bus_volume_db(bus_index)
	var current_linear: float = db_to_linear(current_db)

	music_slider.value = current_linear
	_update_volume_ui(current_linear)

	music_slider.value_changed.connect(_on_music_slider_value_changed)

	_setup_sfx_slider()

func _on_music_slider_value_changed(value: float) -> void:
	if value <= 0.001:
		AudioServer.set_bus_mute(bus_index, true)
	else:
		AudioServer.set_bus_mute(bus_index, false)
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(value))

	_update_volume_ui(value)

func _update_volume_ui(value: float) -> void:
	if music_label:
		music_label.text = "Music: %d%%" % roundi(value * 100.0)

## Starts the sound effects slider at the SFX bus's current volume
func _setup_sfx_slider() -> void:
	if not sfx_slider:
		return

	sfx_bus_index = AudioServer.get_bus_index(sfx_bus_name)
	if sfx_bus_index == -1:
		push_warning("No audio bus named: " + sfx_bus_name)
		return

	var sfx_linear: float = 0.0
	if not AudioServer.is_bus_mute(sfx_bus_index):
		sfx_linear = db_to_linear(AudioServer.get_bus_volume_db(sfx_bus_index))

	sfx_slider.value = sfx_linear
	_update_sfx_ui(sfx_linear)
	sfx_slider.value_changed.connect(_on_sfx_slider_value_changed)

## Changes the sound effects volume, and mutes it at zero
func _on_sfx_slider_value_changed(value: float) -> void:
	if value <= 0.001:
		AudioServer.set_bus_mute(sfx_bus_index, true)
	else:
		AudioServer.set_bus_mute(sfx_bus_index, false)
		AudioServer.set_bus_volume_db(sfx_bus_index, linear_to_db(value))

	_update_sfx_ui(value)

func _update_sfx_ui(value: float) -> void:
	if sfx_label:
		sfx_label.text = "Sound effects: %d%%" % roundi(value * 100.0)
