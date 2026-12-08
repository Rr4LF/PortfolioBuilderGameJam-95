extends Node2D

const CLICK_SOUND: AudioStream = preload("res://assets/sfx/click.wav")
const DOOR_SOUND: AudioStream = preload("res://assets/sfx/door.wav")

## Name of the audio bus the sounds play on (must match the bus name in the Audio tab).
const SFX_BUS := "SFX"

@onready var door: AnimatedSprite2D = $bg/door
@onready var start_button: BaseButton = $bg/start
@onready var toggle_sound: BaseButton = $Button_manager/toggle_sound

var _click_player: AudioStreamPlayer
var _door_player: AudioStreamPlayer

# Stops extra clicks from starting a second scene change
var _changing_scene: bool = false


func _ready() -> void:
	_create_audio_players()

	door.animation = "door"
	door.frame = 0
	door.stop()

	toggle_sound.pressed.connect(_on_toggle_sound_pressed)


## Creates the players for the click and door sounds, both on the SFX bus.
func _create_audio_players() -> void:
	_click_player = AudioStreamPlayer.new()
	_click_player.stream = CLICK_SOUND
	_click_player.bus = SFX_BUS
	add_child(_click_player)

	_door_player = AudioStreamPlayer.new()
	_door_player.stream = DOOR_SOUND
	_door_player.bus = SFX_BUS
	add_child(_door_player)


func _on_toggle_sound_pressed() -> void:
	_click_player.play()
	MusicManager.toggle_mute()


# note to self: if no previous progress/save found, play starting cutscene
func _on_start_pressed() -> void:
	if _changing_scene:
		return
	_changing_scene = true
	start_button.disabled = true

	# Door sound and animation start together, then wait for both to finish
	_door_player.play()
	door.play("door")
	await door.animation_finished
	if _door_player.playing:
		await _door_player.finished

	get_tree().change_scene_to_file("res://scenes/between_shifts_menu.tscn")


func _on_options_pressed() -> void:
	if _changing_scene:
		return
	_changing_scene = true

	# Let the click finish before the scene (and this player) is removed
	_click_player.play()
	await _click_player.finished

	get_tree().change_scene_to_file("res://scenes/options.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
