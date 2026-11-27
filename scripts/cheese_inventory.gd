extends Node
## Autoload. Stays loaded while scenes change.

var stock: Dictionary = {}

## Saves the cheeses chosen in cheesemaking
func set_stock(menu: Array[Dictionary], counts: Dictionary) -> void:
	stock.clear() # Delete this line if leftover cheeses should carry over

	# So that the shelf keeps the same order as the menu
	for cheese_info in menu:
		var title: String = cheese_info.get("title", "Unknown")
		var count: int = counts.get(title, 0)

		if count > 0:
			var old_count: int = stock.get(title, {}).get("count", 0)
			stock[title] = {"info": cheese_info, "count": old_count + count}

## Removes one cheese after it is given to a customer (needs to be tested more)
func remove_cheese(title: String) -> void:
	if not stock.has(title):
		return

	stock[title]["count"] -= 1
	if stock[title]["count"] <= 0:
		stock.erase(title)
