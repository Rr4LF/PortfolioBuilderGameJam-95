extends Node2D
## Controls the cafe scene and spawns customers.

## Scene used to create customers.
const CUSTOMER_SCENE_PATH := "res://scenes/customer.tscn"

## Folder containing special customer portraits.
const CUSTOMER_ASSETS_DIR := "res://assets/customers"

## Default portrait, excluded from the special customer pool.
const DEFAULT_CUSTOMER_FILE := "random_customer.png"

## Cha-ching sound played when a sale is made.
const CASH_SOUND: AudioStream = preload("res://assets/sfx/cash_up2.wav")

## Click sound played by the options and main menu buttons.
const CLICK_SOUND: AudioStream = preload("res://assets/sfx/click.wav")

## Options screen, opened on top of the cafe.
const OPTIONS_SCENE: PackedScene = preload("res://scenes/options.tscn")

## Colors of the "+amount" text that floats up from the cashier.
const PAYOUT_TEXT_COLOR := Color("43d65a")
const PAYOUT_TEXT_OUTLINE_COLOR := Color("14213d")

## Cheese names used for customer orders.
const SAMPLE_CHEESES: Array[String] = [
	"American Cheese",
	"Asiago Cheese",
	"Blue Cheese",
	"Brie Cheese",
	"Cottage Cheese",
	"Fresh Cheese",
	"Goat Cheese",
	"Gouda Cheese",
	"Mozarella",
	"Pepperjack Cheese",
	"Swiss Cheese"
]

@export var min_customers_per_day: int = 7
@export var max_customers_per_day: int = 9

## Guaranteed special customers per day (clamped to total daily customers).
@export var min_special_per_day: int = 1
@export var max_special_per_day: int = 2

@export var min_customer_wait: float = 1.0
@export var max_customer_wait: float = 7.0

@export var door_open_time: float = 1.0
@export var walk_time: float = 1.5
@export var bounce_time: float = 0.4
@export var walk_start_offset: Vector2 = Vector2(0, -150)
@export var zoom_start: float = 0.85
@export var end_shift_delay: float = 1.5

@export var cashier_hop_height: float = 30.0
@export var payout_text_offset: Vector2 = Vector2(0, -90)
@export var payout_text_rise: float = 80.0
@export var payout_text_time: float = 1.2

## Container for the cafe room.
@onready var room: Node2D = get_node_or_null("room")

## Door sprites, found anywhere under this scene by name.
@onready var door_opened: Sprite2D = find_child("door_opened", true, false) as Sprite2D
@onready var door_closed: Sprite2D = find_child("door_closed", true, false) as Sprite2D

## Sign animation. Closing.
@onready var sign_closing: AnimatedSprite2D = $room/sign_endshift
@onready var end_shift: BaseButton = $room/sign_endshift/end_shift

## The label displaying the player's money total
@onready var money_counter: Label = get_node_or_null("money_counter")

## The label displaying the current day (starts at "Day 1")
@onready var day_label: Label = get_node_or_null("day_label")

## The cashier sprite, found anywhere under this scene by name.
@onready var cashier: Node2D = find_child("cashier", true, false) as Node2D

var _customer_scene: PackedScene
var _special_portraits: Array[Texture2D] = []

# Shuffled queue of booleans (true = special customer, false = regular customer) for today
var _daily_customer_queue: Array[bool] = []

# How many customers still have to arrive today
var _customers_left_today: int = 0

# True once the shift is ending, so it only happens once
var _shift_ending: bool = false

# True once the player has pressed the main menu button, so it only happens once
var _leaving_to_menu: bool = false

# Where the cashier normally sits, so the hop always returns to it
var _cashier_base_position: Vector2 = Vector2.ZERO
var _cashier_base_scale: Vector2 = Vector2.ONE
# Squash and hop animation of the cashier
var _cashier_tween: Tween

# Plays the cha-ching sound
var _cash_player: AudioStreamPlayer

# Plays the click sound for the options and main menu buttons
var _click_player: AudioStreamPlayer

# Layer holding the options screen while it is open
var _options_layer: CanvasLayer

# Waits between customers
var _customer_timer: Timer
# Closes the door again after door_open_time
var _door_timer: Timer


## Sets up inventory, timers, and loads the customer scene and portraits.
func _ready() -> void:
	sign_closing.animation = "sign_closing"
	sign_closing.frame = 0
	sign_closing.stop()

	if cashier:
		_cashier_base_position = cashier.position
		_cashier_base_scale = cashier.scale

	_setup_cash_sound()
	_setup_click_sound()

	if CheeseInventory.stock.is_empty():
		var demo_menu: Array[Dictionary] = [
			{"title": "Brie Cheese", "cost": 5},
			{"title": "Gouda Cheese", "cost": 6},
			{"title": "Asiago Cheese", "cost": 5}
		]
		CheeseInventory.set_stock(demo_menu, {"Brie Cheese": 2, "Gouda Cheese": 2, "Asiago Cheese": 2})

	_load_special_portraits()

	if ResourceLoader.exists(CUSTOMER_SCENE_PATH):
		_customer_scene = load(CUSTOMER_SCENE_PATH) as PackedScene
	else:
		push_error("Could not find customer scene at: " + CUSTOMER_SCENE_PATH)
		return

	_build_daily_customer_queue()
	print("Customers today: %d" % _customers_left_today)

	_setup_timers()
	_set_door(false)
	_schedule_next_customer() # First customer also waits a random time
	_update_day_ui()
	_update_money_ui()


## Builds and shuffles today's customer queue with a guaranteed number of special customers.
func _build_daily_customer_queue() -> void:
	var total_customers := maxi(1, randi_range(
		mini(min_customers_per_day, max_customers_per_day),
		maxi(min_customers_per_day, max_customers_per_day)
	))

	var min_special := maxi(0, mini(min_special_per_day, max_special_per_day))
	var max_special := maxi(0, maxi(min_special_per_day, max_special_per_day))
	var special_count := mini(total_customers, randi_range(min_special, max_special))

	_daily_customer_queue.clear()
	for _i in range(special_count):
		_daily_customer_queue.append(true)
	for _i in range(total_customers - special_count):
		_daily_customer_queue.append(false)

	_daily_customer_queue.shuffle()
	_customers_left_today = _daily_customer_queue.size()


## Creates the player for the cha-ching sound. Uses the SFX bus if there is one.
func _setup_cash_sound() -> void:
	_cash_player = AudioStreamPlayer.new()
	_cash_player.stream = CASH_SOUND
	_cash_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_cash_player)


## Creates the player for the button click sound. Uses the SFX bus if there is one.
## Always processes so the click isn't cut off when the options screen pauses the game.
func _setup_click_sound() -> void:
	_click_player = AudioStreamPlayer.new()
	_click_player.stream = CLICK_SOUND
	_click_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	_click_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_click_player)


## Creates the timers for customer arrivals and the open door.
func _setup_timers() -> void:
	_customer_timer = Timer.new()
	_customer_timer.one_shot = true
	_customer_timer.timeout.connect(_on_customer_timer_timeout)
	add_child(_customer_timer)

	_door_timer = Timer.new()
	_door_timer.one_shot = true
	_door_timer.wait_time = door_open_time
	_door_timer.timeout.connect(_on_door_timer_timeout)
	add_child(_door_timer)


## Random value, wait duration before the next customer arrives.
func _schedule_next_customer() -> void:
	var shortest := minf(min_customer_wait, max_customer_wait)
	var longest := maxf(min_customer_wait, max_customer_wait)
	_customer_timer.start(randf_range(shortest, longest))


## Spawns the next customer from today's queue, then schedules the next arrival.
## Stops once everyone for the day has arrived.
func _on_customer_timer_timeout() -> void:
	if _daily_customer_queue.is_empty():
		return

	var make_special: bool = _daily_customer_queue[0]
	# Only counts as arrived if the customer actually spawned
	if spawn_customer(make_special):
		_daily_customer_queue.pop_front()
		_customers_left_today = _daily_customer_queue.size()

	if _customers_left_today > 0:
		_schedule_next_customer()


## Shows the open door or the closed door.
func _set_door(opened: bool) -> void:
	if door_opened:
		door_opened.visible = opened
	if door_closed:
		door_closed.visible = not opened


## Opens the door. Restarts the timer if it is already open.
func _open_door() -> void:
	_set_door(true)
	_door_timer.start()


## Closes the door after it has been open long enough.
func _on_door_timer_timeout() -> void:
	_set_door(false)


## Loads special customer portraits from the assets folder.
func _load_special_portraits() -> void:
	_special_portraits.clear()

	var dir := DirAccess.open(CUSTOMER_ASSETS_DIR)
	if dir == null:
		push_warning("Could not open customer assets folder: " + CUSTOMER_ASSETS_DIR)
		return

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean_name := file_name.trim_suffix(".import")
			if clean_name.ends_with("_customer.png") and clean_name != DEFAULT_CUSTOMER_FILE:
				var path := CUSTOMER_ASSETS_DIR.path_join(clean_name)
				var tex := load(path) as Texture2D
				if tex != null:
					_special_portraits.append(tex)
		file_name = dir.get_next()
	dir.list_dir_end()


## Creates and sets up a regular or special customer.
## Returns false if nobody was spawned.
func spawn_customer(special: bool = false) -> bool:
	# Doesn't spawn if a customer already exists in the scene
	if not get_tree().get_nodes_in_group("customers").is_empty():
		return false

	if _customer_scene == null:
		return false

	var customer := _customer_scene.instantiate() as Node2D
	var parent_node: Node = room if room != null else self

	customer.visible = true
	customer.z_index = 2
	customer.position = Vector2(-900, -1000)
	parent_node.add_child(customer)

	var parent_scale: Vector2 = parent_node.get_global_transform().get_scale().abs()
	parent_scale = Vector2(maxf(parent_scale.x, 0.001), maxf(parent_scale.y, 0.001))
	customer.scale = customer.scale / parent_scale

	if customer.has_method("setup"):
		if special:
			var special_tex: Texture2D = _special_portraits.pick_random() if not _special_portraits.is_empty() else null

			var desired: String = SAMPLE_CHEESES.pick_random()
			var fav_candidates := SAMPLE_CHEESES.filter(func(c: String) -> bool: return c != desired)
			var fav: String = fav_candidates.pick_random() if not fav_candidates.is_empty() else desired

			customer.setup(SAMPLE_CHEESES, true, desired, fav, "", special_tex)
		else:
			# Regular customers use customer_portrait.tscn and REGULAR_NAMES from customer.gd
			customer.setup(SAMPLE_CHEESES, false)

	if customer.has_signal("customer_served"):
		customer.customer_served.connect(_on_customer_served)
	if customer.has_signal("customer_left"):
		customer.customer_left.connect(_on_customer_left)

	_open_door()
	_play_entrance(customer)
	return true


## Customer fades in, zooms up and walks forward, then does a small bounce.
func _play_entrance(customer: Node2D) -> void:
	var final_position: Vector2 = customer.position
	var final_scale: Vector2 = customer.scale

	# Start further back, smaller and invisible
	customer.position = final_position + Vector2(-100.0, 0.0)
	customer.scale = final_scale * zoom_start
	customer.modulate.a = 0.0

	var tween := customer.create_tween()

	# Walk forward. Zoom. Fade in.
	tween.set_parallel(true)
	tween.tween_property(customer, "position", final_position, walk_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(customer, "scale", final_scale, walk_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(customer, "modulate:a", 1.0, walk_time * 0.5)

	# Hopping bouncing effect (0.3s inetrval)
	var bounce_height := 20.0 # Pixels to hop upward
	var single_bounce_time := 0.3
	var bounce_count := walk_time / single_bounce_time

	tween.tween_method(
		func(progress: float):
			# abs(sin(...)) creates a smooth upward arc (0 -> 1 -> 0) for every hop
			var hop_offset = abs(sin(progress * PI * bounce_count)) * bounce_height
			customer.position.y -= hop_offset,
		0.0, 1.0, walk_time
	)

	# Small squash, then settle back to normal
	#tween.chain().tween_property(customer, "scale", final_scale * Vector2(1.06, 0.94), bounce_time * 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	#tween.chain().tween_property(customer, "scale", final_scale, bounce_time * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Adds a customer's payout to the total and logs the sale.
func _on_customer_served(_customer: Node, cheese_id: String, payout: int, outcome: String) -> void:
	CheeseInventory.add_money(payout)
	_update_money_ui()
	_play_cashier_reaction(payout)
	print("Sale [%s] for %s: +$%d | Total: $%d | Remaining stock: %s" % [
		outcome,
		cheese_id,
		payout,
		CheeseInventory.money,
		str(CheeseInventory.stock)
	])
	_check_day_done()


## Logs when a customer leaves without buying cheese.
func _on_customer_left(customer: Node, reason: String) -> void:
	print("%s left (%s). Total money: $%d" % [customer.npc_name, reason, CheeseInventory.money])
	_check_day_done()


## Cashier squeezes and hops once, and a green "+amount" floats up from it.
func _play_cashier_reaction(payout: int) -> void:
	_cash_player.play()
	if cashier == null:
		return
	_squash_and_hop_cashier()
	_float_payout_text(payout)


## Cashier squeezes down, hops up once, then lands and settles.
func _squash_and_hop_cashier() -> void:
	# Stops a previous hop and resets, so quick sales don't stack up
	if _cashier_tween and _cashier_tween.is_valid():
		_cashier_tween.kill()
	cashier.position = _cashier_base_position
	cashier.scale = _cashier_base_scale

	var squash := _cashier_base_scale * Vector2(1.15, 0.8)
	var stretch := _cashier_base_scale * Vector2(0.9, 1.15)
	var landing := _cashier_base_scale * Vector2(1.08, 0.92)
	var top := _cashier_base_position + Vector2(0.0, -cashier_hop_height)

	_cashier_tween = create_tween()

	# Squeeze down
	_cashier_tween.tween_property(cashier, "scale", squash, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Hop up while stretching
	_cashier_tween.tween_property(cashier, "scale", stretch, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_cashier_tween.parallel().tween_property(cashier, "position", top, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Fall back down
	_cashier_tween.tween_property(cashier, "position", _cashier_base_position, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_cashier_tween.parallel().tween_property(cashier, "scale", _cashier_base_scale, 0.12)

	# Small squash on landing, then settle back to normal
	_cashier_tween.tween_property(cashier, "scale", landing, 0.06)
	_cashier_tween.tween_property(cashier, "scale", _cashier_base_scale, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A green "+amount" appears above the cashier, then floats up and fades out.
func _float_payout_text(payout: int) -> void:
	var parent_node: Node2D = cashier.get_parent() as Node2D
	if parent_node == null:
		parent_node = self

	# Cancels the squish from the parent's uneven scale
	var parent_scale: Vector2 = parent_node.get_global_transform().get_scale().abs()
	parent_scale = Vector2(maxf(parent_scale.x, 0.001), maxf(parent_scale.y, 0.001))

	var label := Label.new()
	label.text = "+%d" % payout
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(160.0, 0.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 100
	label.scale = Vector2.ONE / parent_scale
	label.add_theme_color_override("font_color", PAYOUT_TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", PAYOUT_TEXT_OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", 8)

	# Same font and size as the money counter, if there is one
	if money_counter:
		label.add_theme_font_override("font", money_counter.get_theme_font("font"))
		label.add_theme_font_size_override("font_size", money_counter.get_theme_font_size("font_size"))

	parent_node.add_child(label)

	var start_position := _cashier_base_position + (Vector2(-80.0, 0.0) + payout_text_offset) / parent_scale
	var end_position := start_position + Vector2(0.0, -payout_text_rise) / parent_scale
	label.position = start_position

	# Floats up the whole time, and starts fading partway through
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", end_position, payout_text_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, payout_text_time * 0.6).set_delay(payout_text_time * 0.4)
	tween.chain().tween_callback(label.queue_free)


## Updates the on-screen day counter label
func _update_day_ui() -> void:
	if day_label:
		day_label.text = "Day %d" % CheeseInventory.current_day

## Updates the on-screen money counter label
func _update_money_ui() -> void:
	if money_counter:
		money_counter.text = "%d" % CheeseInventory.money

## Opens the options menu on top of the cafe and pauses the day.
func _on_options_pressed() -> void:
	if is_instance_valid(_options_layer) or _leaving_to_menu:
		return

	# The click player always processes, so it keeps playing after the pause below
	_click_player.play()

	_options_layer = CanvasLayer.new()
	_options_layer.layer = 100
	_options_layer.process_mode = Node.PROCESS_MODE_ALWAYS # Keeps working while paused

	var options_screen := OPTIONS_SCENE.instantiate()
	options_screen.set("is_overlay", true) # Tells options to close itself instead of leaving
	_options_layer.add_child(options_screen)
	add_child(_options_layer)

	get_tree().paused = true


## Returns to the main menu.
func _on_main_menu_pressed() -> void:
	if _leaving_to_menu:
		return
	_leaving_to_menu = true
	_shift_ending = true # Stops the shift from ending (and changing scene) while the click plays
	_customer_timer.stop() # No new customers while the click plays

	# Let the click finish before the scene (and this player) is removed
	_click_player.play()
	await _click_player.finished

	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

## Ends today's shift.
func _on_end_shift_pressed() -> void:
	_end_shift()


## Ends the shift once everyone for the day has arrived and the last one has left.
func _check_day_done() -> void:
	if _customers_left_today > 0 or _shift_ending:
		return
	# Short wait so the last customer can finish fading out
	await get_tree().create_timer(end_shift_delay).timeout
	_end_shift()


## Closes the sign, moves to the next day and opens the between shifts menu.
func _end_shift() -> void:
	if _shift_ending:
		return
	_shift_ending = true
	end_shift.disabled = true
	_customer_timer.stop() # No new customers while the sign closes; this used to happen lmao
	sign_closing.play("sign_closing")
	await sign_closing.animation_finished
	CheeseInventory.advance_day()
	get_tree().change_scene_to_file("res://scenes/between_shifts_menu.tscn")
