class_name Typeface
extends RefCounted

const FILE := preload("res://ui/fonts/ubuntu_sans_variable.ttf")

const HEADING_WEIGHT := 800
const BUTTON_WEIGHT := 700
const NARROW := 75


static func poster(weight := HEADING_WEIGHT, width := NARROW, spacing := 0) -> FontVariation:
	var text_server := TextServerManager.get_primary_interface()
	var variation := FontVariation.new()
	variation.base_font = FILE
	variation.variation_opentype = {
		text_server.name_to_tag("wght"): weight,
		text_server.name_to_tag("wdth"): width,
	}
	variation.spacing_glyph = spacing
	return variation
