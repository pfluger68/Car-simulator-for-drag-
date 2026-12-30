shader_type spatial;
// Metales, plásticos y goma: material base con desgaste (óxido, tierra o grasa).
uniform vec3 col : source_color = vec3(0.5);
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float bad = 0.0;
uniform float rusts = 1.0; // 0: junta tierra en vez de óxido
uniform float grain = 0.0;
uniform float grain_scale = 6.0;
uniform float seed = 0.0;
uniform float glow = 0.0;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
varying vec3 n0;
vec3 tri(sampler2D t, vec3 q, vec3 w) { return texture(t, q.zy).rgb * w.x + texture(t, q.xz).rgb * w.y + texture(t, q.xy).rgb * w.z; }
void vertex() { p = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); n0 = NORMAL; }
void fragment() {
	vec3 w = pow(abs(normalize(n0)), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 q = p + seed * 0.61;
	vec3 c = col;
	vec3 n = normalize(NORMAL);
	float m = metal;
	float r = rough;
	if (grain > 0.0) { vec3 g = tri(grain_n, q * grain_scale, w) * 2.0 - 1.0; n = normalize(n + vec3(g.xy, 0.0) * grain); }
	vec3 k = tri(mask, q * 2.3, w);
	r = clamp(r + (k.g - 0.5) * 0.08 + k.b * 0.12 * m, 0.02, 1.0);
	if (bad > 0.02) {
		float e = k.r * 0.75 + tri(mask, q * 7.0, w).r * 0.25;
		float t = 1.0 - bad * 0.95;
		float ox = smoothstep(t, t + 0.05, e);
		vec3 rc = mix(vec3(0.27, 0.22, 0.165), tri(rust_c, q * 4.0, w), rusts);
		vec3 rn = tri(rust_n, q * 4.0, w) * 2.0 - 1.0;
		c = mix(c * (1.0 - bad * 0.25), rc, ox * mix(0.8, 1.0, rusts));
		n = normalize(n + vec3(rn.xy, 0.0) * ox * 0.6);
		m *= 1.0 - ox * 0.9; r = mix(mix(r, 0.6, bad * 0.6), 0.93, ox);
	}
	ALBEDO = c; METALLIC = m; ROUGHNESS = r; NORMAL = n;
	EMISSION = vec3(1.0, 0.72, 0.15) * glow * (0.12 + 0.5 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.0));
}
