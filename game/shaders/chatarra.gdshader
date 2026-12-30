shader_type spatial;
render_mode cull_disabled;
// Autos aplastados: pintura quemada y mucho óxido. El blanco del vértice es pintura.
uniform sampler2D oxi_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 lp; varying vec3 ln; varying float sd;
void vertex() { lp = VERTEX; ln = abs(NORMAL); sd = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].y * 1.7); }
void fragment() {
	vec2 uv = (ln.y > max(ln.x, ln.z) ? lp.xz : ln.x > ln.z ? lp.zy : lp.xy) + sd * 9.0;
	float m = texture(mask, uv * 0.35).r;
	float r = smoothstep(0.46, 0.56, m);
	ALBEDO = mix(COLOR.rgb * COLOR.rgb * (0.7 + 0.5 * texture(mask, uv * 0.11).g), texture(oxi_c, uv * 0.6).rgb, r);
	ROUGHNESS = mix(0.55, 0.95, r); METALLIC = 0.15 * (1.0 - r);
}
