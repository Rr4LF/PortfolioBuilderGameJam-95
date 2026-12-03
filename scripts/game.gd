extends Node2D
## Controls the cafe scene and spawns customers.

## Scene used to create customers.
const CUSTOMER_SCENE_PATH := "res://scenes/customer.tscn"

## Folder containing special customer portraits.
const CUSTOMER_ASSETS_DIR := "res://assets/customers"

## Default portrait, excluded from the special customer pool.
const DEFAULT_CUSTOMER_FILE := "random_customer.png"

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

## Container for the cafe room.
@onready var room: Node2D = get_node_or_null("room")

var _customer_scene: PackedScene
var _special_portraits: Array[Dictionary] = []
var _money: int = 0


## Sets up inventory and loads the customer scene and portraits.
func _ready() -> void:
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

	spawn_customer(false)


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
					_special_portraits.append({
						"name": _format_special_name(clean_name),
						"texture": tex
					})
		file_name = dir.get_next()
	dir.list_dir_end()


## Makes a display name from a portrait filename.
func _format_special_name(file_name: String) -> String:
	var base := file_name.get_basename().trim_suffix("_customer")
	var words := base.split("_", false)
	for i in range(words.size()):
		if words[i].length() > 0:
			words[i] = words[i].substr(0, 1).to_upper() + words[i].substr(1)
	return " ".join(words) if not words.is_empty() else "Special Customer"


## Spawns a customer when Space is pressed.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			var make_special := randf() < 0.4
			spawn_customer(make_special)


## Creates and sets up a regular or special customer.
func spawn_customer(special: bool = false) -> void:
	
	if _customer_scene == null:
		return

	var customer := _customer_scene.instantiate()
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
			var portrait_data: Dictionary = _special_portraits.pick_random() if not _special_portraits.is_empty() else {}
			var special_name: String = portrait_data.get("name", "VIP Critic")
			var special_tex: Texture2D = portrait_data.get("texture", null)

			var desired: String = SAMPLE_CHEESES.pick_random()
			var fav_candidates := SAMPLE_CHEESES.filter(func(c: String) -> bool: return c != desired)
			var fav: String = fav_candidates.pick_random() if not fav_candidates.is_empty() else desired

			customer.setup(SAMPLE_CHEESES, true, desired, fav, special_name, special_tex)
		else:
			customer.setup(SAMPLE_CHEESES, false)

	if customer.has_signal("customer_served"):
		customer.customer_served.connect(_on_customer_served)
	if customer.has_signal("customer_left"):
		customer.customer_left.connect(_on_customer_left)


## Adds a customer's payout to the total and logs the sale.
func _on_customer_served(_customer: Node, cheese_id: String, payout: int, outcome: String) -> void:
	_money += payout
	print("Sale [%s] for %s: +$%d | Total: $%d | Remaining stock: %s" % [
		outcome,
		cheese_id,
		payout,
		_money,
		str(CheeseInventory.stock)
	])


## Logs when a customer leaves without buying cheese.
func _on_customer_left(customer: Node, reason: String) -> void:
	print("%s left (%s). Total money: $%d" % [customer.npc_name, reason, _money])


## Opens the options menu.
func _on_options_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/options.tscn")


## Returns to the main menu.
func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
