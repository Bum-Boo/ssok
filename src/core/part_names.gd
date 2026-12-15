class_name PartNames
extends RefCounted


static func label(graph: ConnectionGraph, index: int, display_name: String) -> String:
	var caption: String = TranslationServer.translate(display_name)
	if graph == null or index < 0 or index >= graph.parts.size():
		return caption
	var ordinal: int = 0
	var count: int = 0
	for part_index: int in graph.parts.size():
		if graph.parts[part_index].part_def.display_name == display_name:
			count += 1
			if part_index <= index:
				ordinal += 1
	return TranslationServer.translate("%s %d") % [caption, ordinal] if count > 1 else caption
