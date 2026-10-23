"""The look of each interior set, one module an area (`look_<area>.py`), so the areas can be redrawn one at a time, and by several hands
at once, without two of them editing the same lines: a set's skin, stairs, doormat, furniture kit and the names of its pieces all live in
its own module. `interiors.py` builds the skins and doors from them, `tilesets.py` the kit rows, `tools/world_rooms.py` the names.
"""
from forge_art import look_d, look_f, look_g, look_k, look_m, look_o, look_s

# skin key -> its module. The hub tileset serves Startsidan and Fyndtrådar with one sheet each since the sci-fi towns (23 Oct): S is the
# white hologram city, F the space station port.
LOOKS = {"S": look_s, "F": look_f, "M": look_m, "D": look_d, "G": look_g, "K": look_k, "O": look_o}
# a room's area (rooms.csv) -> the skin key of its set
AREA_SKIN = {"S": "S", "F": "F", "M": "M", "D": "D", "G": "G", "K": "K", "O": "O"}
