extends Sprite2D
## Moves the screen left or right when the mouse is near a screen edge

@export var left_boundary: float = -900.0
@export var right_boundary: float = 770.0

@export var edge_size: float = 80.0 # How close to the edge the mouse must be
@export var scroll_speed: float = 600.0 # Pixels per second
@export var smoothing: float = 8.0 # Higher starts and stops faster

var view_x: float = 0.0 # X position shown at the left edge of the screen
var current_speed: float = 0.0
var mouse_in_window: bool = true


func _ready() -> void:
	view_x = left_boundary
	position.x = -view_x


func _process(delta: float) -> void:
	var screen_width := get_viewport_rect().size.x
	var mouse_x := get_viewport().get_mouse_position().x
	var direction := 0.0

	if mouse_in_window:
		if mouse_x <= edge_size:
			direction = -1.0
		elif mouse_x >= screen_width - edge_size:
			direction = 1.0

	# Ease into and out of the movement
	current_speed = lerpf(current_speed, direction * scroll_speed, minf(1.0, smoothing * delta))

	var max_view_x := maxf(left_boundary, right_boundary - screen_width)
	view_x = clampf(view_x + current_speed * delta, left_boundary, max_view_x)
	position.x = -view_x


# Stops scrolling when the mouse leaves the game window
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		mouse_in_window = false
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		mouse_in_window = true
