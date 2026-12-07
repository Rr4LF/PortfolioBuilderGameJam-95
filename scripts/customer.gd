extends Node2D

## Emitted when the customer buys cheese.
signal customer_served(customer: Node, cheese_id: String, payout: int, outcome: String)

## Emitted when the customer leaves without buying cheese.
signal customer_left(customer: Node, reason: String)

## Default portrait used when no other texture is set.
const DEFAULT_TEXTURE: Texture2D = preload("res://assets/customers/random_customer.png")

## Patience bar colors.
const PATIENCE_GREEN := Color("4caf50")
const PATIENCE_YELLOW := Color("f2c94c")
const PATIENCE_RED := Color("e5484d")

@export var npc_name: String = "Customer"
@export var is_special: bool = false
@export var desired_cheese: String = ""
@export var favorite_cheese: String = ""

@export_group("Payouts")
@export var base_payout: int = 10
@export var favorite_multiplier: float = 1.75
@export var misorder_multiplier: float = 0.5

@export_group("Patience & Timing")
## Total seconds the customer waits before leaving.
@export var patience_duration: float = 30.0
@export var exit_delay: float = 1.2
## Bar is green until this many seconds have passed.
@export var green_until: float = 7.0
## Bar is yellow until this many seconds have passed, then red.
@export var yellow_until: float = 15.0

@export_group("Dialogues")
@export var favorite_lines: Array[String] = [
	"My absolute favorite! You're the best!",
	"Whoa, you remembered my favorite cheese!"
]
@export var right_order_lines: Array[String] = [
	"Thank you!",
	"Just the cheese I wanted!",
	"Zamnnnnn!"
]
@export var misorder_lines: Array[String] = [
	"Not quite what I asked for, but I'll still take it.",
	"Hmm, different from my order. Here's a bit less for the trouble."
]
@export var timeout_lines: Array[String] = [
	"Took too long, I'm heading out!",
	"I can't wait any longer."
]

## Single picture, used for special customers with their own portrait.
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
## Random face (base, eyes, mouth), used for regular customers.
@onready var portrait: Node2D = get_node_or_null("customer_portrait")
@onready var order_label: Label = get_node_or_null("order_label")
@onready var dialogue_label: Label = get_node_or_null("dialogue_label")
@onready var patience_label: Label = get_node_or_null("patience_label")

var _patience_left: float = 0.0
var _patience_total: float = 0.0
var _resolved: bool = false

# Bar that replaces the patience_label numbers
var _patience_bar: ProgressBar
# Fill style of the bar, recolored as patience runs out
var _patience_fill: StyleBoxFlat


## Sets up the customer's portrait and order display.
func _ready() -> void:
	if sprite and sprite.texture == null:
		sprite.texture = DEFAULT_TEXTURE
	_use_generated_face(true)
	_create_patience_bar()
	if dialogue_label:
		dialogue_label.text = ""
		dialogue_label.hide()
	if desired_cheese != "":
		_refresh_ui()


## Sets the customer's order, preferences, portrait, and patience.
func setup(
	cheese_pool: Array[String],
	special: bool = false,
	craved: String = "",
	fav: String = "",
	custom_name: String = "",
	custom_texture: Texture2D = null,
	custom_patience: float = -1.0
) -> void:
	is_special = special
	if custom_name != "":
		npc_name = custom_name
	if custom_texture != null and sprite:
		sprite.texture = custom_texture
		_use_generated_face(false)
	else:
		_use_generated_face(true)
		if sprite and sprite.texture == null:
			sprite.texture = DEFAULT_TEXTURE

	if craved != "":
		desired_cheese = craved
	elif not cheese_pool.is_empty():
		desired_cheese = cheese_pool.pick_random()
	else:
		desired_cheese = "American Cheese"

	if is_special:
		favorite_cheese = fav
		if favorite_cheese == "" and not cheese_pool.is_empty():
			var candidates := cheese_pool.filter(func(c: String) -> bool: return c != desired_cheese)
			favorite_cheese = candidates.pick_random() if not candidates.is_empty() else desired_cheese
	else:
		favorite_cheese = ""

	_patience_left = custom_patience if custom_patience > 0.0 else patience_duration
	_patience_total = _patience_left
	_resolved = false
	_update_patience_bar()
	_refresh_ui()


## Shows the random face or the single picture, never both.
## Uses the single picture if there is no customer_portrait node.
func _use_generated_face(use_generated: bool) -> void:
	var show_face: bool = use_generated and portrait != null
	if portrait:
		portrait.visible = show_face
	if sprite:
		sprite.visible = not show_face


## Makes the patience bar in the same spot as the old patience_label numbers.
func _create_patience_bar() -> void:
	if not patience_label:
		return

	_patience_fill = StyleBoxFlat.new()
	_patience_fill.bg_color = PATIENCE_GREEN
	_patience_fill.set_corner_radius_all(6)

	var bar_background := StyleBoxFlat.new()
	bar_background.bg_color = Color(0, 0, 0, 0.45)
	bar_background.set_corner_radius_all(6)

	# Uses the label's size, with a fallback if the label is tiny
	var bar_size := patience_label.size
	if bar_size.x < 40.0:
		bar_size.x = 150.0
	if bar_size.y < 12.0:
		bar_size.y = 20.0

	_patience_bar = ProgressBar.new()
	_patience_bar.show_percentage = false
	_patience_bar.min_value = 0.0
	_patience_bar.max_value = 1.0
	_patience_bar.step = 0.0
	_patience_bar.value = 1.0
	_patience_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE # Doesn't block cheese drops
	_patience_bar.add_theme_stylebox_override("fill", _patience_fill)
	_patience_bar.add_theme_stylebox_override("background", bar_background)
	_patience_bar.custom_minimum_size = bar_size
	_patience_bar.position = patience_label.position
	_patience_bar.size = bar_size

	patience_label.add_sibling(_patience_bar)
	patience_label.hide()


## Drains the bar as patience runs out and changes its color by stage.
func _update_patience_bar() -> void:
	if not _patience_bar:
		return

	var elapsed := _patience_total - _patience_left
	_patience_bar.value = _patience_left / maxf(_patience_total, 0.001)

	if elapsed < green_until:
		_patience_fill.bg_color = PATIENCE_GREEN
	elif elapsed < yellow_until:
		_patience_fill.bg_color = PATIENCE_YELLOW
	else:
		_patience_fill.bg_color = PATIENCE_RED


## Updates the patience timer and handles expired patience.
func _process(delta: float) -> void:
	if _resolved:
		return

	if _patience_left > 0.0:
		_patience_left = maxf(0.0, _patience_left - delta)
		_update_patience_bar()
		if _patience_left <= 0.0:
			_handle_timeout()


## Processes the cheese offered and returns whether it was accepted.
func receive_cheese(cheese_id: String) -> bool:
	if _resolved or cheese_id == "":
		return false

	_resolved = true
	var outcome := "right"
	var payout := base_payout
	var line := ""

	if is_special and favorite_cheese != "" and cheese_id == favorite_cheese:
		outcome = "favorite"
		payout = maxi(1, roundi(base_payout * favorite_multiplier))
		line = favorite_lines.pick_random() if not favorite_lines.is_empty() else "My favorite!"
	elif cheese_id == desired_cheese:
		outcome = "right"
		payout = base_payout
		line = right_order_lines.pick_random() if not right_order_lines.is_empty() else "Thank you!"
	else:
		outcome = "misorder"
		payout = maxi(1, roundi(base_payout * misorder_multiplier))
		line = misorder_lines.pick_random() if not misorder_lines.is_empty() else "Not what I asked for, still paying less."

	_show_dialogue(line)
	customer_served.emit(self, cheese_id, payout, outcome)
	_leave_after_delay()
	return true


## Handles the customer leaving when their patience runs out.
func _handle_timeout() -> void:
	if _resolved:
		return
	_resolved = true
	var line: String = timeout_lines.pick_random() if not timeout_lines.is_empty() else "Bye!"
	_show_dialogue(line)
	customer_left.emit(self, "timeout")
	_leave_after_delay()


## Shows a dialogue line above the customer.
func _show_dialogue(text: String) -> void:
	if dialogue_label:
		dialogue_label.text = text
		dialogue_label.show()


## Updates the label with the customer's name and order.
func _refresh_ui() -> void:
	if not order_label:
		return
	if is_special and favorite_cheese != "":
		order_label.text = "★ %s\nWants: %s | Fav: %s" % [npc_name, desired_cheese, favorite_cheese]
	elif is_special:
		order_label.text = "★ %s\nWants: %s" % [npc_name, desired_cheese]
	else:
		order_label.text = "Wants: %s" % desired_cheese


## Other movement settings for customer found in game.gd (check code for spawning)
## Fades out and removes the customer.
func _leave_after_delay() -> void:
	if _patience_bar:
		_patience_bar.hide()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, exit_delay)
	tween.tween_callback(queue_free)
