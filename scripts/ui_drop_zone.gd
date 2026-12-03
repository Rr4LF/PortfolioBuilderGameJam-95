extends Control

## The customer that receives cheese dropped onto this control.
@onready var customer: Node = get_parent()


## Checks whether the dropped item contains the data needed to deliver cheese.
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("cheese") and data.has("title")


## Gives the dropped cheese to the customer and removes it from the inventory if accepted.
## Restores the cheese item's opacity if the customer does not accept it.
func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var cheese_id: String = str(data["title"])
	var cheese_node: Control = data["cheese"]

	if customer and customer.has_method("receive_cheese"):
		if customer.receive_cheese(cheese_id):
			if Engine.has_singleton("CheeseInventory") or has_node("/root/CheeseInventory"):
				CheeseInventory.remove_cheese(cheese_id)
			if is_instance_valid(cheese_node):
				cheese_node.queue_free()
			return

	if is_instance_valid(cheese_node):
		cheese_node.modulate.a = 1.0
