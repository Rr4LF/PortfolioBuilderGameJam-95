extends Control
## Attach to the Control in game.tscn that acts as the shelf

## --> FOR CHEESES BELOW: there are other assets for these but here muna nyeah
## --> FOR MOVEMENT: will need to be smoother, refining after functionality is done na

## Size of each cheese on the shelf, adjustable in Inspector
@export var cheese_size: Vector2 = Vector2(170, 170)
## where cheeses sit on the top row
@export var row_1_floor: float = 200.0
## where cheeses sit on the bottom row
@export var row_2_floor: float = 360.0

func _ready() -> void:
	populate_shelf()

## Spawns one PNG for every cheese made between shifts
func populate_shelf() -> void:
	# Remove old or placeholder children
	for child in get_children():
		child.queue_free()

	var total := 0
	for entry in CheeseInventory.stock.values():
		total += entry["count"]

	# Half the cheeses go on each row
	var per_row := maxi(1, ceili(total / 2.0))
	var spacing := minf(cheese_size.x + 10.0, size.x / per_row)

	var index := 0
	for title in CheeseInventory.stock:
		var entry: Dictionary = CheeseInventory.stock[title]
		var info: Dictionary = entry["info"]

		for i in entry["count"]:
			var icon := TextureRect.new()
			icon.texture = info["texture"]
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # Keeps pixel art sharp
			icon.tooltip_text = title # Shows the name on hover
			icon.size = cheese_size
			icon.mouse_filter = Control.MOUSE_FILTER_PASS # Lets drops reach the shelf
			# Makes this PNG draggable
			icon.set_drag_forwarding(_drag_cheese.bind(icon, title), Callable(), Callable())
			add_child(icon)

			var floor_y := row_1_floor if index < per_row else row_2_floor
			icon.position = Vector2((index % per_row) * spacing, floor_y - cheese_size.y)
			index += 1

## Runs when the player starts dragging a cheese
func _drag_cheese(at_position: Vector2, icon: TextureRect, title: String) -> Variant:
	# Copy of the cheese that follows the mouse
	var preview: TextureRect = icon.duplicate()
	preview.position = -at_position
	var holder := Control.new()
	holder.add_child(preview)
	icon.set_drag_preview(holder)

	icon.modulate.a = 0.0 # Hide the original while dragging
	return {"cheese": icon, "title": title, "offset": at_position}

## Shows the cheese again after any drag. If the drop failed, it never moved
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		for child in get_children():
			child.modulate.a = 1.0

## The shelf accepts any cheese dropped on it
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("cheese")

## Places the cheese at the dropped X position, on the closest row
func _drop_data(at_position: Vector2, data: Variant) -> void:
	var cheese: TextureRect = data["cheese"]
	var corner: Vector2 = at_position - data["offset"] # Top left of the cheese
	var bottom := corner.y + cheese_size.y

	var floor_y := row_1_floor
	if absf(bottom - row_2_floor) < absf(bottom - row_1_floor):
		floor_y = row_2_floor

	var x := clampf(corner.x, 0.0, maxf(0.0, size.x - cheese_size.x))
	cheese.position = Vector2(x, floor_y - cheese_size.y)
	cheese.move_to_front() # Last moved cheese is drawn on top
