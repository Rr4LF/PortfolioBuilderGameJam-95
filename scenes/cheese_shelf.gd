extends Control

## --> FOR CHEESES BELOW: there are other assets for these but here muna nyeah
## --> FOR MOVEMENT: will need to be smoother, refining after functionality is done na

## Size of each cheese on the shelf, adjustable in Inspector
@export var cheese_size: Vector2 = Vector2(180, 180)
## where cheeses sit on the top row
@export var row_1_floor: float = 255.0
## where cheeses sit on the bottom row
@export var row_2_floor: float = 445.0
## how much of a cheese another cheese can cover (0.25 = a quarter)
@export var max_overlap: float = 0.25

# Cheese size in this node's own units, after cancelling inherited scale
var local_size: Vector2 = Vector2(150, 150)
# Total scale this node inherits from itself and its parents
var inherited_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	populate_shelf()

## Spawns for every cheese made between shifts
func populate_shelf() -> void:
	# Remove old or placeholder children
	for child in get_children():
		child.queue_free()

	# For cheese sizes
	inherited_scale = get_global_transform().get_scale().abs()
	inherited_scale = Vector2(maxf(inherited_scale.x, 0.001), maxf(inherited_scale.y, 0.001))
	local_size = cheese_size / inherited_scale

	var total := 0
	for entry in CheeseInventory.stock.values():
		total += entry["count"]

	# Half the cheeses go on each row
	var per_row := maxi(1, ceili(total / 2.0))
	var spacing := minf(local_size.x + 10.0 / inherited_scale.x, size.x / per_row)

	var index := 5
	for title in CheeseInventory.stock:
		var entry: Dictionary = CheeseInventory.stock[title]
		var info: Dictionary = entry["info"]

		for i in entry["count"]:
			var icon := TextureRect.new()
			icon.texture = info["texture"]
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon.tooltip_text = title # Shows the name on hover
			icon.size = cheese_size # Real screen size, so the picture keeps its proportions
			icon.scale = Vector2.ONE / inherited_scale # Cancels the squish from parent scale
			icon.mouse_filter = Control.MOUSE_FILTER_PASS # Lets drops reach the shelf
			# Makes this PNG draggable
			icon.set_drag_forwarding(_drag_cheese.bind(icon, title), Callable(), Callable())
			add_child(icon)

			var floor_y := row_1_floor if index < per_row else row_2_floor
			icon.position = Vector2((index % per_row) * spacing, floor_y - local_size.y)
			index += 1

## When the player starts dragging a cheese
func _drag_cheese(at_position: Vector2, icon: TextureRect, title: String) -> Variant:

	# Copy of the cheese that follows the mouse
	var preview := TextureRect.new()
	preview.z_index = 5
	preview.texture = icon.texture
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	preview.size = cheese_size
	preview.position = -at_position # Mouse stays where the cheese was grabbed
	
	var holder := Control.new()
	holder.add_child(preview)
	icon.set_drag_preview(holder)
	
	icon.modulate.a = 0.0 # Hide the original while dragging
	return {"cheese": icon, "title": title, "offset": at_position / inherited_scale}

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
	var bottom := corner.y + local_size.y

	var floor_y := row_1_floor
	if absf(bottom - row_2_floor) < absf(bottom - row_1_floor):
		floor_y = row_2_floor

	var y := floor_y - local_size.y
	var max_x := maxf(0.0, size.x - local_size.x)
	var x := _find_free_x(cheese, clampf(corner.x, 0.0, max_x), y, max_x)

	# Row is too crowded, so the cheese stays where it was
	if x < 0.0:
		return

	cheese.position = Vector2(x, y)
	cheese.move_to_front() # Last moved cheese is drawn on top

## For no overlapping cheeses. Finds the closest spot on a row where no cheese is covered
func _find_free_x(cheese: TextureRect, wanted_x: float, y: float, max_x: float) -> float:
	var min_gap := local_size.x * (1.0 - max_overlap)

	# Other cheeses sitting on the same row
	var neighbours: Array[float] = []
	for child in get_children():
		if child != cheese and absf(child.position.y - y) < 1.0:
			neighbours.append(child.position.x)

	# Try the wanted spot first, then the spots just beside each neighbour
	var candidates: Array[float] = [wanted_x]
	for other_x in neighbours:
		candidates.append(clampf(other_x - min_gap, 0.0, max_x))
		candidates.append(clampf(other_x + min_gap, 0.0, max_x))

	# Pick the closest candidate that doesn't cover anyone too much
	var best_x := -1.0
	var best_distance := INF
	for candidate in candidates:
		var is_free := true
		for other_x in neighbours:
			if absf(candidate - other_x) < min_gap - 0.01:
				is_free = false
				break
		if is_free and absf(candidate - wanted_x) < best_distance:
			best_x = candidate
			best_distance = absf(candidate - wanted_x)

	return best_x # -1 means no room on this row
