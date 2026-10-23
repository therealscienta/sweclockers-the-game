# res://scripts/palette.gd
class_name Palette
extends RefCounted
## The global palette. Source: docs/ART-BIBLE.md section 1. The first 16 are P-05's; the 16 after them (23 Oct) are the world's
## mid-tones, which only tiles and tilesets use (wood, plaster, glass, leaves). No other colour exists.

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
const SLATE := Color("#42476a")
const PEWTER := Color("#7e87a7")
const CLOUD := Color("#d3d9e7")
const WALNUT := Color("#45291f")
const OAK := Color("#9a6a44")
const CREAM := Color("#efd8ad")
const RUST := Color("#a8472f")
const OCHRE := Color("#c08d2c")
const PINE := Color("#163f33")
const LEAF := Color("#4f9a3e")
const TEAL := Color("#237876")
const AQUA := Color("#6cc5b8")
const AZURE := Color("#3b7fd8")
const ICE := Color("#bfe5f7")
const PLUM := Color("#4b2a6b")
const LILAC := Color("#c29ae6")

## Index = the character of the sprite character maps: 0 to 9, a to f, then g to v for the mid-tones.
const ALL: Array[Color] = [
	INK, DUSK, STEEL, MIST, PAPER, BROWN, SAND, MAROON,
	RED, ORANGE, GOLD, FOREST, LIME, NAVY, SKY, VIOLET,
	SLATE, PEWTER, CLOUD, WALNUT, OAK, CREAM, RUST, OCHRE,
	PINE, LEAF, TEAL, AQUA, AZURE, ICE, PLUM, LILAC,
]
