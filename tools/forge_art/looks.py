"""The look of each interior set, one module an area (`look_<area>.py`), so the areas can be redrawn one at a time, and by several hands
at once, without two of them editing the same lines: a set's skin, stairs, doormat, furniture kit and the names of its pieces all live in
its own module. `interiors.py` builds the skins and doors from them, `tilesets.py` the kit rows, `tools/world_rooms.py` the names.
"""
from forge_art import look_d, look_g, look_hub, look_k, look_m, look_o

# skin key -> its module. The hub serves Startsidan and Fyndtrådar (one drawing in slot letters, baked twice).
LOOKS = {"hub": look_hub, "M": look_m, "D": look_d, "G": look_g, "K": look_k, "O": look_o}
# a room's area (rooms.csv) -> the skin key of its set
AREA_SKIN = {"S": "hub", "F": "hub", "M": "M", "D": "D", "G": "G", "K": "K", "O": "O"}
