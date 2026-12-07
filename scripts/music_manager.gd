extends Node

const SCENE_TRACKS := {
	"res://scenes/main_menu.tscn": "menu",
	"res://scenes/options.tscn": "menu",
	"res://scenes/between_shifts_menu.tscn": "between_shifts",
	"res://scenes/game.tscn": "game",
}

const TRACKS := {
	"menu": preload("res://assets/music/Warm Milk - 84bpm - Eb major.wav"),
	"between_shifts": preload("res://assets/music/Sidewalk Bossa - 86bpm - Bb major.wav"),
	"game": preload("res://assets/music/Pastry Case - 96bpm - C major.wav"),
}

const FADE_OUT_TIME := 0.8
const FADE_IN_TIME := 1.0
const SILENT_DB := -80.0

# The user's volume (0.0 to 1.0). This is the single source of truth.
# Change this number to change the default starting volume.
var volume := 0.05
var muted := false

var _player: AudioStreamPlayer
var _bus_index := 0
var _tween: Tween
var _current_track := ""
var _last_scene_path := ""


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	# Use a "Music" bus if you created one, otherwise fall back to Master
	if AudioServer.get_bus_index("Music") != -1:
		_player.bus = "Music"
	add_child(_player)
	_bus_index = AudioServer.get_bus_index(_player.bus)
	_apply_volume()


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path == _last_scene_path:
		return
	_last_scene_path = scene.scene_file_path
	if SCENE_TRACKS.has(_last_scene_path):
		play_track(SCENE_TRACKS[_last_scene_path])


func play_track(track_name: String) -> void:
	# Same track already playing: do nothing, so it doesn't cut off
	if track_name == _current_track and _player.playing:
		return
	_current_track = track_name

	# Stop any fade that's still running
	if _tween:
		_tween.kill()

	# Fade out the old track
	if _player.playing:
		_tween = create_tween()
		_tween.tween_property(_player, "volume_db", SILENT_DB, FADE_OUT_TIME)
		await _tween.finished
		# If the scene changed again during the fade, let the newer call win
		if _current_track != track_name:
			return

	# Start the new track silent, then fade it in to full player volume.
	# The user's volume is applied on the bus, so it stays consistent.
	_player.stream = TRACKS[track_name]
	_player.volume_db = SILENT_DB
	_player.play()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", 0.0, FADE_IN_TIME)


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	# Dragging the slider to zero mutes, anything above unmutes
	set_muted(volume <= 0.001)


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(_bus_index, linear_to_db(maxf(volume, 0.0001)))


func set_muted(value: bool) -> void:
	muted = value
	AudioServer.set_bus_mute(_bus_index, muted)


func toggle_mute() -> void:
	set_muted(not muted)
