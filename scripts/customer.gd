extends Node2D

## Emitted when the customer buys cheese.
signal customer_served(customer: Node, cheese_id: String, payout: int, outcome: String)

## Emitted when the customer leaves without buying cheese.
signal customer_left(customer: Node, reason: String)

## Default portrait used when no other texture is set.
const DEFAULT_TEXTURE: Texture2D = preload("res://assets/customers/random_customer.png")

@export var npc_name: String = "Customer"
@export var is_special: bool = false
@export var desired_cheese: String = ""
@export var favorite_cheese: String = ""

@export_group("Payouts")
@export var base_payout: int = 10
@export var favorite_multiplier: float = 1.75
@export var misorder_multiplier: float = 0.5

# vv May replace with a visual indicator rather than a timer
@export_group("Patience & Timing")
@export var patience_duration: float = 18.0
@export var exit_delay: float = 1.2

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
var _resolved: bool = false


## Sets up the customer's portrait and order display.
func _ready() -> void:
	if sprite and sprite.texture == null:
		sprite.texture = DEFAULT_TEXTURE
	_use_generated_face(true)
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
	_resolved = false
	_refresh_ui()


## Shows the random face or the single picture, never both.
## Uses the single picture if there is no customer_portrait node.
func _use_generated_face(use_generated: bool) -> void:
	var show_face: bool = use_generated and portrait != null
	if portrait:
		portrait.visible = show_face
	if sprite:
		sprite.visible = not show_face


## Updates the patience timer and handles expired patience.
func _process(delta: float) -> void:
	if _resolved:
		return

	if _patience_left > 0.0:
		_patience_left = maxf(0.0, _patience_left - delta)
		if patience_label:
			patience_label.text = "%.1fs" % _patience_left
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
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, exit_delay)
	tween.tween_callback(queue_free)
