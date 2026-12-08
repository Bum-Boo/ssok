class_name KitCard
extends PanelContainer


static func create(content: Control = null) -> KitCard:
	var card := KitCard.new()
	card.theme_type_variation = &"Card"
	if content != null:
		card.add_child(content)
	return card
