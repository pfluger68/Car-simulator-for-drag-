shader_type spatial;
// Un cartel de la hoja de carteles.webp (3 columnas x 15 filas), elegido por instancia.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform float night = 0.0;
varying flat vec2 cell; varying flat float lit;
void vertex() { float i = INSTANCE_CUSTOM.x; cell = vec2(mod(i, 3.0), floor(i / 3.0 + 0.001)); lit = INSTANCE_CUSTOM.y; }
void fragment() {
	vec3 c = texture(sheet, (cell + clamp(UV, 0.01, 0.99)) / vec2(3.0, 15.0)).rgb;
	ALBEDO = c * 0.85; ROUGHNESS = 0.45; SPECULAR = 0.35;
	EMISSION = c * night * lit * 1.1;
}
