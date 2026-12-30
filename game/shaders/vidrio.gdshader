shader_type spatial;
render_mode depth_draw_opaque;
uniform vec4 tint : source_color = vec4(0.02, 0.035, 0.035, 0.32);
uniform float dirt = 0.0;
uniform float crack = 0.0;
uniform float glow = 0.0;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec2 u = vec2(p.x + p.z, p.y + p.z * 0.35);
	vec3 k = texture(mask, u * 0.8).rgb;
	float f = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float d = dirt * (0.18 + 0.62 * k.g * k.g + 0.25 * k.r);
	float cr = 0.0;
	if (crack > 0.05) { // estrella de rajaduras
		vec2 o = vec2(0.35, 1.15);
		vec2 v = u - o; float a = atan(v.y, v.x); float rr = length(v);
		float ray = abs(fract(a * 1.9 + 0.18 * sin(rr * 21.0)) - 0.5);
		cr = (1.0 - smoothstep(0.0, 0.012 / max(rr, 0.03), ray)) * step(rr, crack * 1.4);
	}
	ALBEDO = mix(mix(tint.rgb, vec3(0.42, 0.37, 0.29), clamp(d * 1.6, 0.0, 1.0)), vec3(0.85), cr);
	ALPHA = clamp(tint.a + pow(f, 4.0) * 0.5 + d + cr * 0.8, 0.0, 0.97);
	ROUGHNESS = mix(0.02, 0.75, clamp(d * 1.8, 0.0, 1.0));
	SPECULAR = 0.65;
	EMISSION = vec3(1.0, 0.72, 0.15) * glow * 0.2;
}
