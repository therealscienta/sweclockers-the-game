# res://scripts/fx/hit_flash.gd
class_name HitFlash
extends RefCounted
## The white-out of a sprite that is hit (juice, M6): for a moment every opaque pixel of it is solid paper, the palette's
## white, and then the sprite is itself again. One tiny canvas shader, written here as text so the export has no file to
## miss; the alpha is not touched, so the 1-bit silhouette stays. The flash is a single short beat (FX_HIT_FLASH_SEC, a
## little over four frames) and never repeats inside a hit, so it is a blink and not a strobe.

const CODE := """shader_type canvas_item;
uniform vec4 paper : source_color = vec4(0.945, 0.937, 0.902, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(mix(c.rgb, paper.rgb, flash), c.a);
}
"""

static var _shader: Shader


static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	return _shader


## The sprite's own flash material, made once.
static func material_of(item: CanvasItem) -> ShaderMaterial:
	var material := item.material as ShaderMaterial
	if material == null or material.shader != shader():
		material = ShaderMaterial.new()
		material.shader = shader()
		material.set_shader_parameter(&"paper", Palette.PAPER)
		item.material = material
	return material


## Solid paper for `seconds`.
static func play(item: CanvasItem, seconds: float) -> void:
	if item == null or seconds <= 0.0 or not item.is_inside_tree():
		return
	var material := material_of(item)
	material.set_shader_parameter(&"flash", 1.0)
	item.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(material):
			material.set_shader_parameter(&"flash", 0.0))
