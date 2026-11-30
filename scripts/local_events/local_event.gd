class_name LocalEvent
extends Modifier

var id := ""
var actions: Array[String] = []
var color := Palette.ROSE


func headline(city: CityGraph) -> String:
	return "%s in %s" % [title, city.locations[location_id].name]


func details(_run: RunState) -> PackedStringArray:
	return PackedStringArray()
