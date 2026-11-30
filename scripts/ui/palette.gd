class_name Palette
extends RefCounted

const DARK := Color("#18181e")
const BROWN := Color("#453d34")
const ROSE := Color("#8f5b5b")
const SAND := Color("#bdafa8")

const SURFACE := Color("#afa19a")
const SURFACE_STRONG := Color("#9f928b")
const DUST := Color("#81766e")

const GOAL := Color("#657e58")
const WATER := Color("#6c7f8a")
const OCHRE := Color("#7d6122")
const STEEL := Color("#3c4e6c")

const BACKGROUND := SAND
const TEXT := DARK
const TEXT_DIM := Color(DARK, 0.6)
const BORDER := BROWN
const CONSCIOUSNESS := OCHRE
const ANGER := ROSE
const STEALTH := BROWN
const SURVEILLANCE := STEEL
const INFLUENCE := ROSE
const GOVERNMENT := STEEL
const PLAYER := DARK


static func hex(color: Color) -> String:
	return "#" + color.to_html(color.a < 1.0)
