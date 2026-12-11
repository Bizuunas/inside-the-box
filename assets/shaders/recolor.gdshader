// Recolours a sprite: keeps its shading (brightness) and outline, replaces the hue with `tint`.
// Used for Lung town residents (Plep's slime art recoloured pink).
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(clamp(tint.rgb * l * 1.9, 0.0, 1.0), c.a);
}
