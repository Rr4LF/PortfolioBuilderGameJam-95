extends Control

const CLICK_SOUND: AudioStream = preload("res://assets/sfx/click.wav")
const DESELECT_SOUND: AudioStream = preload("res://assets/sfx/deselect.wav")
const CONFIRM_SOUND: AudioStream = preload("res://assets/sfx/confirm.wav")

## Name of the audio bus the sounds play on (must match the bus name in the Audio tab).
const SFX_BUS := "SFX"

@export var starting_energy: int = 45
@export var selected_font_size: int = 25
@onready var day_label: Label = $day_label

# Remaining energy as the player picks or removes cheeses
var total_energy: int = 20

var _click_player: AudioStreamPlayer
var _deselect_player: AudioStreamPlayer
var _confirm_player: AudioStreamPlayer

# Stops extra confirm presses from starting a second scene change
var _confirming: bool = false

## Back button that leads back to main menu
func _on_back_button_pressed() -> void:
	print("back pressed")
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	
## Saves the selected cheeses, plays the confirm sound, then starts the main cafe game
func _on_confirm_pressed() -> void:
	if _confirming:
		return
	_confirming = true
	print("conifmr pressed")
	CheeseInventory.set_stock(cheese_menu, selected_counts)
	CheeseInventory.bank_remaining_energy(total_energy)

	# Let the confirm sound finish before the scene (and this player) is removed
	_confirm_player.play()
	await _confirm_player.finished

	get_tree().change_scene_to_file("res://scenes/game.tscn")

const CHEESE_CARD_SCENE = preload("res://scenes/cheese_card.tscn")
const SELECTED_ROW_SCENE = preload("res://scenes/selected_row.tscn")

@onready var card_scroll_container: ScrollContainer = $card_scroll_container
@onready var card_container: GridContainer = $card_scroll_container/card_margin/card_container
@onready var selected_list: VBoxContainer = $selected_scroll_container/selected_list
@onready var selected_scroll_container: ScrollContainer = $selected_scroll_container

var v_scrollbar: VScrollBar
var hide_timer: Timer
var fade_tween: Tween
var scroll_tween: Tween
var target_scroll_y: float = 0.0

# Tracks how many of each cheese have been chosen
var selected_counts: Dictionary = {}
# Keeps references to each spawned card via title
var spawned_cards: Dictionary = {}
# Displays the current remaining energy
@onready var energy_label: Label = $total_energy/energy_label
@onready var day_complete_label: Label = get_node_or_null("day_complete_label")
@onready var continue_day_label: Label = get_node_or_null("continue_day_label")

## Dictionary containing all available cheeses
var cheese_menu: Array[Dictionary] = [
	{
		"title": "American Cheese",
		"cost": 2,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_americancheese.png")
	},
	{
		"title": "Asiago Cheese",
		"cost": 5,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_asiagocheese.png")
	},
	{
		"title": "Blue Cheese",
		"cost": 5,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_bluecheese.png")
	},
	{
		"title": "Brie Cheese",
		"cost": 5,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_briecheese.png")
	},
	{
		"title": "Cottage Cheese",
		"cost": 6,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_cottagecheese.png")
	},
	{
		"title": "Fresh Cheese",
		"cost": 6,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_freshcheese.png")
	},
	{
		"title": "Goat Cheese",
		"cost": 6,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_goatcheese.png")
	},
	{
		"title": "Gouda Cheese",
		"cost": 6,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_goudacheese.png")
	},
	{
		"title": "Mozarella",
		"cost": 9,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_mozarella.png")
	},
	{
		"title": "Pepperjack Cheese",
		"cost": 8,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_pepperjackcheese.png")
	},
	{
		"title": "Swiss Cheese",
		"cost": 8,
		"texture": preload("res://assets/between_shifts (cheesemaking)/Cheeses/mini_swisscheese.png")
	}
]

## Initializes the menu when the scene loads
func _ready() -> void:
	_create_audio_players()
	selected_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_energy = starting_energy + CheeseInventory.carried_energy
	_update_energy_ui()
	_update_day_labels()
	
	populate_menu()
	_setup_auto_hide_scrollbar()
	card_scroll_container.gui_input.connect(_on_scroll_gui_input)
	_update_selected_list()

## Creates the players for the select, deselect and confirm sounds, all on the SFX bus.
func _create_audio_players() -> void:
	_click_player = AudioStreamPlayer.new()
	_click_player.stream = CLICK_SOUND
	_click_player.bus = SFX_BUS
	add_child(_click_player)

	_deselect_player = AudioStreamPlayer.new()
	_deselect_player.stream = DESELECT_SOUND
	_deselect_player.bus = SFX_BUS
	add_child(_deselect_player)

	_confirm_player = AudioStreamPlayer.new()
	_confirm_player.stream = CONFIRM_SOUND
	_confirm_player.bus = SFX_BUS
	add_child(_confirm_player)

## Populates the between_shifts_menu with all available cheeses in the Dictionary
func populate_menu() -> void:
# Remove any old cards before rebuilding the list
	for child in card_container.get_children():
		child.queue_free()
		
	# Reset tracking for a fresh menu
	spawned_cards.clear()
	selected_counts.clear()
	
	# Spawn a card for every cheese entry in cheese_menu
	for cheese_info in cheese_menu:
		var title: String = cheese_info.get("title", "Unknown")
		selected_counts[title] = 0 # Make this cheese's picked count 0
		
		var new_card: cheeseCardUI = CHEESE_CARD_SCENE.instantiate()
		card_container.add_child(new_card)
		new_card.set_card_data(cheese_info)
		
		# Connect card click signals to handler functions in this menu
		new_card.card_selected.connect(_on_card_selected)
		new_card.card_deselected.connect(_on_card_deselected)
		
		spawned_cards[title] = new_card

## Called when a card is left-clicked: increases cheese count and spends energy
func _on_card_selected(cheese_info: Dictionary) -> void:
	var title: String = cheese_info.get("title", "Unknown")
	var cost: int = cheese_info.get("cost", 0)
	
	# Stop if the player doesn't have enough energy left to afford this cheese
	if total_energy < cost:
		return
		
	selected_counts[title] += 1 # Increment count for this specific cheese
	total_energy -= cost # Deduct cheese cost from total energy
	_click_player.play() # Only plays when the cheese was actually selected
	
	# Update both the card's count badge and the energy display
	spawned_cards[title].set_count(selected_counts[title])
	_update_energy_ui()
	_update_selected_list()

## Called when a card is right-clicked: decreases cheese count and refunds energy
func _on_card_deselected(cheese_info: Dictionary) -> void:
	var title: String = cheese_info.get("title", "Unknown")
	var cost: int = cheese_info.get("cost", 0)
	
	# Do nothing if none of this cheese are currently selected
	if selected_counts.get(title, 0) <= 0:
		return
		
	selected_counts[title] -= 1 # Decrement count for this specific cheese
	total_energy += cost # Refund cheese cost back to total energy
	_deselect_player.play() # Only plays when a cheese was actually removed
	
	# Update both the card's count badge and the energy display
	spawned_cards[title].set_count(selected_counts[title])
	_update_energy_ui()
	_update_selected_list()

## Updates the energy label text with the current remaining energy
func _update_energy_ui() -> void:
	if energy_label is Label:
		energy_label.text = str(total_energy)

## Updates the shift summary and next-day prompt labels
func _update_day_labels() -> void:
	var finished_day: int = CheeseInventory.current_day - 1
	var shift_played: bool = finished_day >= 1

	if day_label:
		if shift_played:
			day_label.text = "Day %d finished!" % finished_day
		else:
			day_label.text = "Choose your cheeses!"
	if day_complete_label:
		day_complete_label.visible = shift_played
		day_complete_label.text = "Day %d complete!" % finished_day
	if continue_day_label:
		continue_day_label.visible = shift_played
		continue_day_label.text = "Continue to day %d?" % CheeseInventory.current_day

## Creates a summary list of all selected cheeses
func _update_selected_list() -> void:
	for child in selected_list.get_children():
		child.queue_free()

	for cheese_info in cheese_menu:
		var title: String = cheese_info.get("title", "Unknown")
		var count: int = selected_counts.get(title, 0)

		if count > 0:
			var new_row: SelectedRowUI = SELECTED_ROW_SCENE.instantiate()
			selected_list.add_child(new_row)
			new_row.set_row_data(cheese_info, count)
			_set_row_font_size(new_row)
			_align_row(new_row)
			
## Makes every label inside a selected row use selected_font_size
func _set_row_font_size(row: Node) -> void:
	for node in row.find_children("*", "Label", true, false):
		(node as Label).add_theme_font_size_override("font_size", selected_font_size)

## Keeps cheese name on the left, count and cost at the far right (selected cheeses summary)
func _align_row(row: Node) -> void:
	if row is Control:
		(row as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var labels := row.find_children("*", "Label", true, false)
	if labels.size() >= 2:
		var name_label := labels[0] as Label
		var count_label := labels[labels.size() - 1] as Label
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL # Takes all spare space
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

## Sets a half second timer to hide scrollbar
func _setup_auto_hide_scrollbar() -> void:
	v_scrollbar = card_scroll_container.get_v_scroll_bar()
	v_scrollbar.modulate.a = 0.0
	
	hide_timer = Timer.new()
	hide_timer.wait_time = 0.5
	hide_timer.one_shot = true
	hide_timer.timeout.connect(_on_hide_timer_timeout)
	add_child(hide_timer)
	
	v_scrollbar.value_changed.connect(_on_scrolling)
	card_scroll_container.scroll_started.connect(_on_scrolling)

## Has scrollbarb show while scrolling
func _on_scrolling(_value: float = 0.0) -> void:
	if fade_tween:
		fade_tween.kill()
	
	v_scrollbar.modulate.a = 1.0
	hide_timer.start()

## Has scrollbar fade out if not scrolling
func _on_hide_timer_timeout() -> void:
	fade_tween = create_tween()
	fade_tween.tween_property(v_scrollbar, "modulate:a", 0.0, 0.7)

## Implements smoother scrolling for cheese selection
func _on_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var dir := int(event.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(event.button_index == MOUSE_BUTTON_WHEEL_UP)
		if dir != 0:
			if not scroll_tween or not scroll_tween.is_running():
				target_scroll_y = card_scroll_container.scroll_vertical
			
			var max_y := maxf(0.0, v_scrollbar.max_value - v_scrollbar.page)
			target_scroll_y = clampf(target_scroll_y + dir * 100.0, 0.0, max_y)
			
			if scroll_tween: scroll_tween.kill()
			scroll_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			scroll_tween.tween_property(card_scroll_container, "scroll_vertical", roundi(target_scroll_y), 0.25)
			card_scroll_container.accept_event()
