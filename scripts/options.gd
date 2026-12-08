extends Control

const CLICK_SOUND: AudioStream = preload("res://assets/sfx/click.wav")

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

# Plays click.wav when a slider is released
var _click_player: AudioStreamPlayer

func _ready() -> void:
	_create_click_player()

	bus_index = AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		bus_index = 0
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(default_music_volume))
	var current_db: float = AudioServer.get_bus_volume_db(bus_index)
	var current_linear: float = db_to_linear(current_db)

	music_slider.value = current_linear
	_update_volume_ui(current_linear)

	music_slider.value_changed.connect(_on_music_slider_value_changed)
	music_slider.drag_ended.connect(_on_slider_drag_ended)

	_setup_sfx_slider()

## Creates the click sound player on the SFX bus.
## Always processes so the click still plays while the cafe is paused.
func _create_click_player() -> void:
	_click_player = AudioStreamPlayer.new()
	_click_player.stream = CLICK_SOUND
	_click_player.bus = sfx_bus_name
	_click_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_click_player)

## Plays the click when a slider is let go (also fires for a plain click).
## Played on release so the SFX slider's click uses the new volume.
func _on_slider_drag_ended(_value_changed: bool) -> void:
	if _click_player:
		_click_player.play()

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
	sfx_slider.drag_ended.connect(_on_slider_drag_ended)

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
