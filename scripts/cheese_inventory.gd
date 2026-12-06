extends Node
## Stays loaded while scenes change and autoloads

var stock: Dictionary = {}
var current_day: int = 1
var money: int = 0
var carried_energy: int = 0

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

## Adds earned money from a sale
func add_money(amount: int) -> void:
	money += maxi(0, amount)

## Stores leftover energy to add onto the next day's starting energy
func bank_remaining_energy(leftover: int) -> void:
	carried_energy = maxi(0, leftover)

## Advances to next day and resets energy for that prep round.
func advance_day() -> void:
	current_day += 1
	carried_energy = 0
