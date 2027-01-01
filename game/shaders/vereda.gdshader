shader_type spatial;
// Vereda de baldosas con cordón, pintado de amarillo cerca de las esquinas.
uniform sampler2D horm_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp; varying vec3 lp; varying vec3 ln;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lp = VERTEX; ln = NORMAL; }
float line(float v, float w) { float f = fwidth(v); return smoothstep(w + f, w, abs(fract(v + 0.5) - 0.5)) * clamp(1.6 - f * 5.0, 0.0, 1.0); }
void fragment() {
	vec3 c = mix(textureLod(horm_c, wp.xz, 12.0).rgb, texture(horm_c, wp.xz * 0.45).rgb, 0.45); // sin manchones
	vec3 m = texture(mask, wp.xz * 0.06).rgb;
	vec2 t = wp.xz / 0.4;
	vec2 id = floor(t);
	float h = fract(sin(dot(id, vec2(12.98, 78.23))) * 43758.5);
	float edge = 1.5 - lp.z; // metros hasta la calle
	vec3 tile = c * mix(vec3(0.94, 0.90, 0.82), vec3(0.86, 0.72, 0.62), step(0.55, m.g)) * (0.93 + 0.14 * h * clamp(1.4 - fwidth(t.x) * 2.0, 0.0, 1.0));
	tile *= 1.0 - 0.35 * max(line(t.x, 0.03), line(t.y, 0.03));
	tile *= 1.0 - 0.16 * max(line(t.x * 3.0, 0.07), line(t.y * 3.0, 0.07)) * clamp(1.5 - fwidth(t.x) * 9.0, 0.0, 1.0); // surcos de la baldosa
	tile *= 0.86 + 0.24 * m.r;
	float curb = step(edge, 0.17);
	vec3 stone = c * vec3(0.98, 0.97, 0.94) * (1.0 - 0.4 * line(wp.x + wp.z, 0.008));
	float corner = smoothstep(27.0, 27.2, abs(lp.x)) * (0.55 + 0.45 * smoothstep(0.35, 0.6, m.b));
	stone = mix(stone, vec3(0.70, 0.47, 0.07), corner * 0.85);
	c = mix(tile, stone, curb);
	if (ln.y < 0.5) c *= 0.8;
	ALBEDO = c; ROUGHNESS = 0.9; SPECULAR = 0.3;
}
