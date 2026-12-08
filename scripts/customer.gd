extends Node2D

## Emitted when the customer buys cheese.
signal customer_served(customer: Node, cheese_id: String, payout: int, outcome: String)

## Emitted when the customer leaves without buying cheese.
signal customer_left(customer: Node, reason: String)

const DIALOGUE_SOUND: AudioStream = preload("res://assets/sfx/dialogue_blip.wav")
const CLICK_SOUND: AudioStream = preload("res://assets/sfx/click.wav")
const SFX_BUS := "SFX"

## Default portrait used when no other texture is set.
const DEFAULT_TEXTURE: Texture2D = preload("res://assets/customers/random_customer.png")

## Patience bar colors.
const PATIENCE_GREEN := Color("4caf50")
const PATIENCE_YELLOW := Color("f2c94c")
const PATIENCE_RED := Color("e5484d")

## Text box look: white at 60% opacity with rounded corners.
const TEXT_BOX_COLOR := Color(1, 1, 1, 0.6)
const TEXT_BOX_TEXT_COLOR := Color("14213d")
const TEXT_BOX_RADIUS := 12
const TEXT_BOX_PADDING := 10.0

## Text of the button that turns the customer away.
const REJECT_TEXT := "We don't have that. Sorry."

## Pool of 40 names for regular customers.
const REGULAR_NAMES: PackedStringArray = [
	"Maya", "Liam", "Toby", "Chloe", "Noah", "Zoe", "Owen", "Nora",
	"Felix", "Ivy", "Caleb", "Ruby", "Leo", "Hazel", "Miles", "Clara",
	"Sam", "Luna", "Gabe", "Freya", "Theo", "Daisy", "Ethan", "Olive",
	"Jules", "Tessa", "Rory", "Wren", "Cole", "Mina", "Oscar", "Piper",
	"Eli", "Iris", "Hugo", "Sadie", "Arlo", "June", "Finn", "Cleo"
]

## Pool of names for special customers.
const SPECIAL_NAMES: PackedStringArray = [
	"Unpaid Zid",
	"Lychoii",
	"Block of Chiz",
	"Azureie",
	"BlueBoopie",
	"Asterism",
	"Samanduh",
	"Beau G. Invillea"
]

## Tracks the last chosen names across customer instances to prevent back-to-back repeats.
static var _last_regular_name: String = ""
static var _last_special_name: String = ""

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
## How long a patience stage line stays on screen, in seconds.
@export var stage_line_time: float = 3.0

@export_group("Dialogues")
## Moves the dialogue box from where it sits in the scene (negative Y = up).
@export var dialogue_offset: Vector2 = Vector2(0, -30)
## Size of the reject button text compared to the order text (0.8 = 80%).
@export var reject_font_scale: float = 0.8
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
## Said when the player picks "We don't have that. Sorry."
@export var rejected_lines: Array[String] = [
	"Aww, okay. Maybe next time.",
	"Oh no. I'll try somewhere else.",
	"Oh well, thanks anyway."
]
## Said while the patience bar is green (when the customer arrives).
@export var green_lines: Array[String] = [
	"Hello! I'd like some cheese, please.",
	"Hi there! Got something for me?"
]
## Said when the patience bar turns yellow.
@export var yellow_lines: Array[String] = [
	"Um... how long is this going to take?",
	"Hello? I'm still waiting here."
]
## Said when the patience bar turns red.
@export var red_lines: Array[String] = [
	"I'm about to leave!",
	"Hurry up, please!"
]
## Said when the right cheese is given while the bar is yellow.
@export var yellow_right_lines: Array[String] = [
	"Finally. Thanks, I guess.",
	"Took a while, but thank you."
]
## Said when the right cheese is given while the bar is red.
@export var red_right_lines: Array[String] = [
	"Ugh, finally! I almost left!",
	"That was way too slow..."
]
## Said when the wrong cheese is given while the bar is yellow.
@export var yellow_misorder_lines: Array[String] = [
	"That's not what I asked for... fine, I'll take it.",
	"Seriously? Wrong cheese. Ugh."
]
## Said when the wrong cheese is given while the bar is red.
@export var red_misorder_lines: Array[String] = [
	"Wrong cheese AND this slow?! Unbelievable.",
	"Ugh, whatever. Just give me that."
]

## Single picture, used for special customers with their own portrait.
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
## Random face (base, eyes, mouth), used for regular customers.
@onready var portrait: Node2D = get_node_or_null("customer_portrait")
@onready var order_label: Control = get_node_or_null("order_label")
@onready var dialogue_label: Label = get_node_or_null("dialogue_label")
@onready var patience_label: Label = get_node_or_null("patience_label")

var _patience_left: float = 0.0
var _patience_total: float = 0.0
var _resolved: bool = false

# Bar that replaces the patience_label numbers
var _patience_bar: ProgressBar
# Fill style of the bar, recolored as patience runs out
var _patience_fill: StyleBoxFlat

# Current patience stage: 0 green, 1 yellow, 2 red (-1 before setup)
var _patience_stage: int = -1
var _reject_button: Button
var _dialogue_timer: Timer

# Audio players for the reject click and the dialogue blip
var _click_player: AudioStreamPlayer
var _dialogue_player: AudioStreamPlayer


## Sets up the customer's portrait and order display.
func _ready() -> void:
	if sprite and sprite.texture == null:
		sprite.texture = DEFAULT_TEXTURE
	_use_generated_face(true)
	_create_audio_players()
	_create_patience_bar()
	_create_dialogue_timer()
	_create_reject_button()
	_style_text_box(order_label)
	_style_text_box(dialogue_label)
	if order_label is RichTextLabel:
		order_label.bbcode_enabled = true
		order_label.fit_content = true
		order_label.scroll_active = false
	if dialogue_label:
		dialogue_label.position += dialogue_offset
		dialogue_label.grow_vertical = Control.GROW_DIRECTION_BEGIN # Longer lines grow upward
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
		if is_special:
			_last_special_name = npc_name
		else:
			_last_regular_name = npc_name
	elif is_special:
		npc_name = _pick_non_repeating_name(SPECIAL_NAMES, _last_special_name)
		_last_special_name = npc_name
	else:
		npc_name = _pick_non_repeating_name(REGULAR_NAMES, _last_regular_name)
		_last_regular_name = npc_name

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
	_patience_stage = -1
	_resolved = false
	_update_patience_bar()
	_refresh_ui()


## Picks a random name from pool, excluding last_used if other options exist.
static func _pick_non_repeating_name(pool: PackedStringArray, last_used: String) -> String:
	if pool.is_empty():
		return "Customer"
	if pool.size() == 1:
		return pool[0]

	var candidates: Array[String] = []
	for entry in pool:
		if entry != last_used:
			candidates.append(entry)

	return candidates.pick_random() if not candidates.is_empty() else pool[0]


## Creates the players for the click and dialogue sounds, both on the SFX bus.
func _create_audio_players() -> void:
	_click_player = AudioStreamPlayer.new()
	_click_player.stream = CLICK_SOUND
	_click_player.bus = SFX_BUS
	add_child(_click_player)

	_dialogue_player = AudioStreamPlayer.new()
	_dialogue_player.stream = DIALOGUE_SOUND
	_dialogue_player.bus = SFX_BUS
	add_child(_dialogue_player)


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
## Also speaks a new line whenever the stage changes.
func _update_patience_bar() -> void:
	var elapsed := _patience_total - _patience_left

	var stage := 0
	if elapsed >= yellow_until:
		stage = 2
	elif elapsed >= green_until:
		stage = 1

	if _patience_bar:
		_patience_bar.value = _patience_left / maxf(_patience_total, 0.001)
		match stage:
			0:
				_patience_fill.bg_color = PATIENCE_GREEN
			1:
				_patience_fill.bg_color = PATIENCE_YELLOW
			2:
				_patience_fill.bg_color = PATIENCE_RED

	if stage != _patience_stage:
		_patience_stage = stage
		match stage:
			0:
				_show_stage_dialogue(green_lines)
			1:
				_show_stage_dialogue(yellow_lines)
			2:
				_show_stage_dialogue(red_lines)


## Shows a patience stage line, then hides it after
func _show_stage_dialogue(lines: Array[String]) -> void:
	if lines.is_empty():
		return
	_show_dialogue(lines.pick_random())
	_dialogue_timer.start(stage_line_time)


## Hides the patience stage line
func _on_dialogue_timer_timeout() -> void:
	if not _resolved and dialogue_label:
		dialogue_label.hide()


## Creates the timer that hides patience stage lines.
func _create_dialogue_timer() -> void:
	_dialogue_timer = Timer.new()
	_dialogue_timer.one_shot = true
	_dialogue_timer.timeout.connect(_on_dialogue_timer_timeout)
	add_child(_dialogue_timer)


## Makes a white, 60% transparent box with rounded corners.
func _make_text_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(TEXT_BOX_RADIUS)
	box.set_content_margin_all(TEXT_BOX_PADDING)
	return box


## Puts the rounded white box behind a Label or RichTextLabel.
func _style_text_box(control: Control) -> void:
	if not control:
		return
	control.add_theme_stylebox_override("normal", _make_text_box(TEXT_BOX_COLOR))
	if control is RichTextLabel:
		control.add_theme_color_override("default_color", TEXT_BOX_TEXT_COLOR)
	else:
		control.add_theme_color_override("font_color", TEXT_BOX_TEXT_COLOR)


## Makes the "We don't have that. Sorry." button under the order text.
func _create_reject_button() -> void:
	if not order_label:
		return

	_reject_button = Button.new()
	_reject_button.text = REJECT_TEXT

	# Same font as the order text, but scaled down by reject_font_scale
	var font_key := "normal_font" if order_label is RichTextLabel else "font"
	var size_key := "normal_font_size" if order_label is RichTextLabel else "font_size"
	var order_font_size: int = order_label.get_theme_font_size(size_key)
	_reject_button.add_theme_font_override("font", order_label.get_theme_font(font_key))
	_reject_button.add_theme_font_size_override("font_size", roundi(order_font_size * reject_font_scale))
	_reject_button.add_theme_stylebox_override("normal", _make_text_box(Color(0.827, 0.659, 0.475, 0.902)))
	_reject_button.add_theme_stylebox_override("hover", _make_text_box(Color(1, 1, 1, 0.85)))
	_reject_button.add_theme_stylebox_override("pressed", _make_text_box(Color(0.827, 0.659, 0.475, 0.902)))
	_reject_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for font_color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_reject_button.add_theme_color_override(font_color, Color(1, 1, 1, 0.85))
	_reject_button.pressed.connect(_on_reject_pressed)

	# Added last so it sits on top of the drop zone and can be clicked
	add_child(_reject_button)


## Updates the patience timer and handles expired patience.
func _process(delta: float) -> void:
	if _resolved:
		return

	# Keeps the reject button under the order text as it changes size
	if _reject_button and order_label:
		_reject_button.position = order_label.position + Vector2(0.0, order_label.size.y + 8.0)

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
		line = _pick_served_line(favorite_lines, yellow_right_lines, red_right_lines, "My favorite!")
	elif cheese_id == desired_cheese:
		outcome = "right"
		payout = base_payout
		line = _pick_served_line(right_order_lines, yellow_right_lines, red_right_lines, "Thank you!")
	else:
		outcome = "misorder"
		payout = maxi(1, roundi(base_payout * misorder_multiplier))
		line = _pick_served_line(misorder_lines, yellow_misorder_lines, red_misorder_lines, "Not what I asked for, still paying less.")

	_show_dialogue(line)
	customer_served.emit(self, cheese_id, payout, outcome)
	_leave_after_delay()
	return true


## Picks a served line for the current patience stage (green, yellow or red).
## Falls back to the green lines if the stage's list is empty.
func _pick_served_line(green: Array[String], yellow: Array[String], red: Array[String], fallback: String) -> String:
	var pool := green
	if _patience_stage == 1 and not yellow.is_empty():
		pool = yellow
	elif _patience_stage == 2 and not red.is_empty():
		pool = red
	return pool.pick_random() if not pool.is_empty() else fallback


## Handles the customer leaving when their patience runs out.
func _handle_timeout() -> void:
	if _resolved:
		return
	_resolved = true
	var line: String = timeout_lines.pick_random() if not timeout_lines.is_empty() else "Bye!"
	_show_dialogue(line)
	customer_left.emit(self, "timeout")
	_leave_after_delay()


## Turns the customer away when the player says they don't have the cheese.
func _on_reject_pressed() -> void:
	if _click_player:
		_click_player.play()
	if _resolved:
		return
	_resolved = true
	var line: String = rejected_lines.pick_random() if not rejected_lines.is_empty() else "Oh, okay."
	_show_dialogue(line)
	customer_left.emit(self, "rejected")
	_leave_after_delay()


## Shows a dialogue line above the customer and plays the dialogue blip.
func _show_dialogue(text: String) -> void:
	if _dialogue_timer:
		_dialogue_timer.stop() # A new line cancels any pending hide
	if dialogue_label:
		dialogue_label.text = text
		dialogue_label.show()
		if _dialogue_player:
			_dialogue_player.play()


## Updates the label with the customer's bold name and order.
func _refresh_ui() -> void:
	if not order_label:
		return
	if order_label is RichTextLabel:
		if is_special and favorite_cheese != "":
			order_label.text = "[b]★ %s[/b]\nWants: %s | Fav: %s" % [npc_name, desired_cheese, favorite_cheese]
		elif is_special:
			order_label.text = "[b]★ %s[/b]\nWants: %s" % [npc_name, desired_cheese]
		else:
			order_label.text = "[b]%s[/b]\nWants: %s" % [npc_name, desired_cheese]
	else:
		if is_special and favorite_cheese != "":
			order_label.text = "★ %s\nWants: %s | Fav: %s" % [npc_name, desired_cheese, favorite_cheese]
		elif is_special:
			order_label.text = "★ %s\nWants: %s" % [npc_name, desired_cheese]
		else:
			order_label.text = "%s\nWants: %s" % [npc_name, desired_cheese]


## Other movement settings for customer found in game.gd (check code for spawning)
## Fades out and removes the customer.
func _leave_after_delay() -> void:
	if _patience_bar:
		_patience_bar.hide()
	if _reject_button:
		_reject_button.hide()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, exit_delay)
	tween.tween_callback(queue_free)
