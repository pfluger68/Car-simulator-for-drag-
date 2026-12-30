shader_type spatial;
render_mode cull_disabled;
// Campo: el color de cada lote viene en el vértice, el detalle de las texturas.
uniform sampler2D pas_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pas_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rip_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rip_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec3 base = COLOR.rgb * COLOR.rgb;
	float a = texture(mask, wp.xz * 0.0031).g;
	float b = texture(mask, wp.zx * 0.037 + 0.3).g;
	float c = texture(mask, wp.xz * 0.21).r;
	float v = 0.45 + 0.4 * a + 0.4 * b + 0.3 * c;
	float bare = clamp(smoothstep(1.02, 1.25, base.r / max(base.g, 0.001)) + smoothstep(0.62, 0.8, b) * 0.6, 0.0, 1.0);
	float d = 1.0 - smoothstep(30.0, 110.0, length(VERTEX));
	vec2 q = wp.xz * 0.38;
	vec3 g = texture(pas_c, q).rgb; g /= textureLod(pas_c, q, 12.0).rgb + 0.001;
	vec3 r = texture(rip_c, q * 1.1).rgb; r /= textureLod(rip_c, q, 12.0).rgb + 0.001;
	vec3 det = mix(vec3(1.0), mix(g, r, bare), max(d, 0.25) * 0.72);
	vec3 soil = mix(base, vec3(0.27, 0.20, 0.125), smoothstep(0.62, 0.8, b) * 0.6);
	soil = mix(vec3(dot(soil, vec3(0.3, 0.59, 0.11))), soil, 0.72); // campo menos chillón
	ALBEDO = soil * v * det;
	vec2 n = mix(texture(pas_n, q).rg, texture(rip_n, q * 1.1).rg, bare) * 2.0 - 1.0;
	vec3 view_n = normalize(NORMAL + (VIEW_MATRIX * vec4(n.x, 0.0, n.y, 0.0)).xyz * d * 0.9);
	NORMAL = view_n;
	ROUGHNESS = 0.97; SPECULAR = 0.15;
	AO = mix(1.0, 0.8 + 0.2 * c, d);
}
