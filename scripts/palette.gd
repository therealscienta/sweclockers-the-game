# res://scripts/palette.gd
class_name Palette
extends RefCounted
## The 16-colour global palette. Source: docs/ART-BIBLE.md section 1 (P-05 draft). No other colour exists.

const INK := Color("#14121f")
const DUSK := Color("#2b2d4a")
const STEEL := Color("#5a6182")
const MIST := Color("#a9b4cf")
const PAPER := Color("#f1efe6")
const BROWN := Color("#6a4332")
const SAND := Color("#d9a877")
const MAROON := Color("#7d1f3a")
const RED := Color("#d6334a")
const ORANGE := Color("#f08a24")
const GOLD := Color("#f6c93b")
const FOREST := Color("#1f6b4a")
const LIME := Color("#a0e860")
const NAVY := Color("#274bb0")
const SKY := Color("#5cb7ee")
const VIOLET := Color("#8a4fc0")

## Index = hex digit used by the sprite character maps.
const ALL: Array[Color] = [
	INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON,
	RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET,
]
