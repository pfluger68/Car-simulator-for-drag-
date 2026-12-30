shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Copas de árbol: tarjetas con hojas que se mueven con el viento.
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + w.x * 0.21 + w.z * 0.17;
	VERTEX += vec3(sin(t), 0.35 * sin(t * 1.7 + 1.0), cos(t * 0.8)) * 0.022 * (0.4 + UV.y);
}
void fragment() {
	vec4 c = texture(leaf, UV);
	ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.38;
	vec3 t = COLOR.rgb * COLOR.rgb;
	vec3 g = t * c.rgb * 6.5;
	ALBEDO = mix(vec3(dot(g, vec3(0.3, 0.59, 0.11))), g, 0.72);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = t * 0.45; ROUGHNESS = 0.85; SPECULAR = 0.2;
}
